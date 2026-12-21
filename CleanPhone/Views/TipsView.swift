import SwiftUI

struct TipsView: View {
    @EnvironmentObject private var storageService: DeviceStorageService
    @EnvironmentObject private var photoService: PhotoCleanerService
    @EnvironmentObject private var contactsService: ContactsCleanerService

    @State private var isOptimizing: Bool = false
    @State private var optimizationMessage: String?
    @State private var lastOptimizedAt: Date?

    private let tips: [(String, String, String)] = [
        ("Ostatnio usunięte zdjęcia", "Po usunięciu zdjęć w CleanPhone opróżnij album „Ostatnio usunięte” w aplikacji Zdjęcia, aby natychmiast zwolnić pamięć.", "trash"),
        ("Odinstaluj nieużywane aplikacje", "W Ustawienia → Ogólne → Miejsce na iPhonie możesz włączyć automatyczne usuwanie nieużywanych aplikacji bez utraty danych.", "app.badge.checkmark"),
        ("Pamięć podręczna Safari", "W Ustawienia → Safari → Wymaż historię i dane witryn zwolnisz miejsce zajmowane przez cache przeglądarki.", "safari"),
        ("Załączniki w Wiadomościach", "Przejrzyj duże załączniki i wideo w Ustawienia → Ogólne → Miejsce na iPhonie → Wiadomości.", "message")
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("Natychmiastowa optymalizacja") {
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            Task { await runInstantOptimization() }
                        } label: {
                            HStack {
                                if isOptimizing {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "bolt.circle.fill")
                                        .font(.title3)
                                }
                                Text(isOptimizing ? "Optymalizowanie telefonu..." : "Optymalizuj telefon teraz")
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(
                                    colors: [.blue, .indigo],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(isOptimizing)

                        if let message = optimizationMessage {
                            Label(message, systemImage: "checkmark.seal.fill")
                                .font(.subheadline)
                                .foregroundStyle(.green)
                        }

                        if let lastOptimizedAt {
                            Text("Ostatnia optymalizacja: \(lastOptimizedAt.formatted(date: .omitted, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Urządzenie") {
                    LabeledContent("Nazwa", value: storageService.deviceName)
                    LabeledContent("System", value: storageService.systemVersion)
                    LabeledContent("Pojemność", value: StorageSnapshot.formatBytes(storageService.snapshot.totalBytes))
                    LabeledContent("Wolne miejsce", value: StorageSnapshot.formatBytes(storageService.snapshot.availableBytes))
                }

                Section("Porady optymalizacji iOS") {
                    ForEach(tips, id: \.0) { tip in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: tip.2)
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(tip.0)
                                    .font(.headline)
                                Text(tip.1)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Optymalizacja")
        }
    }

    private func runInstantOptimization() async {
        isOptimizing = true
        optimizationMessage = nil

        URLCache.shared.removeAllCachedResponses()
        clearTemporaryDirectory()

        storageService.refresh()
        if photoService.authorizationStatus == .authorized || photoService.authorizationStatus == .limited {
            await photoService.scanLibrary()
        }
        if contactsService.authorizationStatus == .authorized {
            await contactsService.scanContacts()
        }
        storageService.refresh()

        let reclaimable = StorageSnapshot.formatBytes(photoService.totalReclaimableBytes)
        optimizationMessage = "Zoptymalizowano pamięć podręczną i odświeżono indeksy. Do odzyskania w mediach: \(reclaimable)."
        lastOptimizedAt = Date()
        isOptimizing = false
    }

    private func clearTemporaryDirectory() {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory
        if let files = try? fm.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
            for url in files {
                try? fm.removeItem(at: url)
            }
        }
    }
}
