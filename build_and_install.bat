@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo Uruchamianie skryptu CleanPhone Deploy (Python)...
where python >nul 2>&1
if %errorlevel% neq 0 (
    echo [BLAD] Nie znaleziono Pythona w PATH. Zainstaluj Python 3 z https://www.python.org/
    pause
    exit /b 1
)
python "%~dp0cleanphone_deploy.py"
echo.
pause
