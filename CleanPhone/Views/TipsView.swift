import SwiftUI

struct TipsView: View {
    @EnvironmentObject private var storageService: DeviceStorageService

    private let tips: [(String, String, String)] = [
        ("Ostatnio usunięte zdjęcia", "Po usunięciu zdjęć w CleanPhone opróżnij album „Ostatnio usunięte” w aplikacji Zdjęcia, aby natychmiast zwolnić pamięć.", "trash"),
        ("Odinstaluj nieużywane aplikacje", "W Ustawienia → Ogólne → Miejsce na iPhonie możesz włączyć automatyczne usuwanie nieużywanych aplikacji bez utraty danych.", "app.badge.checkmark"),
        ("Pamięć podręczna Safari", "W Ustawienia → Safari → Wymaż historię i dane witryn zwolnisz miejsce zajmowane przez cache przeglądarki.", "safari"),
        ("Załączniki w Wiadomościach", "Przejrzyj duże załączniki i wideo w Ustawienia → Ogólne → Miejsce na iPhonie → Wiadomości.", "message")
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("Urządzenie") {
                    LabeledContent("Nazwa", value: storageService.deviceName)
                    LabeledContent("System", value: storageService.systemVersion)
                    LabeledContent("Pojemność", value: StorageSnapshot.formatBytes(storageService.snapshot.totalBytes))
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
}
