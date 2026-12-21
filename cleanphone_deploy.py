import getpass
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DIST_DIR = ROOT / "dist"
WORKFLOW_FILE = "build-ipa.yml"


def run_cmd(args, check=True):
    print(f"> {' '.join(args)}")
    return subprocess.run(args, cwd=ROOT, check=check)


def gh_request(url, token, method="GET", data=None):
    headers = {
        "Accept": "application/vnd.github+json",
        "Authorization": f"Bearer {token}",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "CleanPhone-Deploy-Script",
    }
    body = json.dumps(data).encode("utf-8") if data is not None else None
    if body is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    with urllib.request.urlopen(req) as resp:
        return resp.read()


def ensure_git_push(repo_slug, token):
    remote_url = f"https://{token}@github.com/{repo_slug}.git"
    run_cmd(["git", "branch", "-M", "main"], check=False)
    res = subprocess.run(["git", "remote", "get-url", "origin"], cwd=ROOT, capture_output=True, text=True)
    if res.returncode != 0:
        run_cmd(["git", "remote", "add", "origin", f"https://github.com/{repo_slug}.git"])
    else:
        run_cmd(["git", "remote", "set-url", "origin", f"https://github.com/{repo_slug}.git"])
    print("Wypychanie kodu CleanPhone na GitHub...")
    subprocess.run(["git", "push", "-u", remote_url, "main", "--force"], cwd=ROOT, check=True)


def wait_for_latest_run(repo_slug, token):
    print("Oczekiwanie na uruchomienie GitHub Actions (macOS + Xcode)...")
    time.sleep(5)
    runs_url = f"https://api.github.com/repos/{repo_slug}/actions/workflows/{WORKFLOW_FILE}/runs?per_page=1"
    run_id = None
    for _ in range(30):
        data = json.loads(gh_request(runs_url, token).decode("utf-8"))
        runs = data.get("workflow_runs", [])
        if runs:
            run_id = runs[0]["id"]
            print(f"Znaleziono uruchomienie #{run_id}: {runs[0]['html_url']}")
            break
        time.sleep(4)

    if not run_id:
        raise RuntimeError("Nie znaleziono uruchomienia workflow na GitHub Actions.")

    run_url = f"https://api.github.com/repos/{repo_slug}/actions/runs/{run_id}"
    while True:
        info = json.loads(gh_request(run_url, token).decode("utf-8"))
        status = info.get("status")
        conclusion = info.get("conclusion")
        print(f"  Status kompilacji: {status} (wynik: {conclusion})")
        if status == "completed":
            if conclusion != "success":
                raise RuntimeError(f"Kompilacja zakończyła się niepowodzeniem ({conclusion}). Sprawdź logi: {info.get('html_url')}")
            return run_id
        time.sleep(15)


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def gh_download_artifact(url, token):
    opener = urllib.request.build_opener(_NoRedirect)
    req = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "Authorization": f"Bearer {token}",
            "X-GitHub-Api-Version": "2022-11-28",
            "User-Agent": "CleanPhone-Deploy-Script",
        },
    )
    try:
        with opener.open(req) as resp:
            return resp.read()
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307, 308) and e.headers.get("Location"):
            with urllib.request.urlopen(e.headers["Location"]) as resp:
                return resp.read()
        raise


def download_ipa_artifact(repo_slug, token, run_id):
    DIST_DIR.mkdir(exist_ok=True)
    artifacts_url = f"https://api.github.com/repos/{repo_slug}/actions/runs/{run_id}/artifacts"
    data = json.loads(gh_request(artifacts_url, token).decode("utf-8"))
    artifacts = [a for a in data.get("artifacts", []) if a.get("name") == "CleanPhone-IPA"]
    if not artifacts:
        raise RuntimeError("Nie znaleziono artefaktu CleanPhone-IPA.")

    dl_url = artifacts[0]["archive_download_url"]
    zip_path = DIST_DIR / "CleanPhone-IPA.zip"
    print("Pobieranie artefaktu CleanPhone-IPA...")
    raw = gh_download_artifact(dl_url, token)
    zip_path.write_bytes(raw)

    with zipfile.ZipFile(zip_path, "r") as zf:
        zf.extractall(DIST_DIR)
    zip_path.unlink(missing_ok=True)

    ipa_path = DIST_DIR / "CleanPhone.ipa"
    if not ipa_path.exists():
        raise RuntimeError("Plik CleanPhone.ipa nie został znaleziony po rozpakowaniu artefaktu.")
    print(f"Gotowy plik IPA: {ipa_path} ({ipa_path.stat().st_size / (1024 * 1024):.2f} MB)")
    return ipa_path


def launch_sideloadly(ipa_path):
    candidates = [
        Path(os.environ.get("LOCALAPPDATA", "")) / "Sideloadly" / "Sideloadly.exe",
        Path(r"C:\Program Files\Sideloadly\Sideloadly.exe"),
        Path(r"C:\Program Files (x86)\Sideloadly\Sideloadly.exe"),
    ]
    for exe in candidates:
        if exe.exists():
            print(f"Uruchamianie Sideloadly: {exe}")
            subprocess.Popen([str(exe)])
            subprocess.Popen(["explorer", "/select,", str(ipa_path)])
            return
    print("Nie wykryto zainstalowanego Sideloadly. Pobierz go z https://sideloadly.io/")
    print(f"Następnie przeciągnij plik {ipa_path} do Sideloadly, podłącz iPhone'a przez USB i kliknij Start.")
    subprocess.Popen(["explorer", "/select,", str(ipa_path)])


def main():
    print("=== CleanPhone: Automatyczna kompilacja IPA (GitHub Actions) i przygotowanie Sideloadly ===")
    repo_slug = os.environ.get("GITHUB_REPO") or input("Podaj repozytorium GitHub (np. TwojLogin/CleanPhone): ").strip()
    token = os.environ.get("GITHUB_TOKEN") or getpass.getpass("Podaj GitHub Personal Access Token (scope: repo, workflow): ").strip()

    if not repo_slug or "/" not in repo_slug:
        print("Błąd: podaj poprawny format owner/repo.")
        sys.exit(1)
    if not token:
        print("Błąd: token GitHub jest wymagany.")
        sys.exit(1)

    ensure_git_push(repo_slug, token)
    run_id = wait_for_latest_run(repo_slug, token)
    ipa_path = download_ipa_artifact(repo_slug, token, run_id)
    launch_sideloadly(ipa_path)


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"\nBŁĄD: {exc}")
        sys.exit(1)
