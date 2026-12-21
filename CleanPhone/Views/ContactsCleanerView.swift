import SwiftUI
import Contacts

struct ContactsCleanerView: View {
    @EnvironmentObject private var contactsService: ContactsCleanerService

    var body: some View {
        NavigationStack {
            Group {
                if contactsService.authorizationStatus != .authorized {
                    VStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.badge.questionmark")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("Przyznaj dostęp do kontaktów, aby wykryć duplikaty i niekompletne wpisy.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                        Button("Skanuj kontakty") {
                            Task { await contactsService.requestAccessAndScan() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(32)
                } else if contactsService.isScanning {
                    ProgressView("Analiza kontaktów...")
                } else {
                    List {
                        Section("Duplikaty (\(contactsService.duplicateGroups.count))") {
                            if contactsService.duplicateGroups.isEmpty {
                                Text("Nie znaleziono zduplikowanych kontaktów.")
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(contactsService.duplicateGroups) { group in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(group.displayName)
                                            .font(.headline)
                                        Text("Liczba wpisów: \(group.contacts.count)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }

                        Section("Niekompletne kontakty (\(contactsService.incompleteContacts.count))") {
                            if contactsService.incompleteContacts.isEmpty {
                                Text("Wszystkie kontakty są kompletne.")
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(contactsService.incompleteContacts, id: \.identifier) { contact in
                                    let name = "\(contact.givenName) \(contact.familyName)"
                                        .trimmingCharacters(in: .whitespacesAndNewlines)
                                    Text(name.isEmpty ? "(Bez nazwy)" : name)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Kontakty")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await contactsService.requestAccessAndScan() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
    }
}
