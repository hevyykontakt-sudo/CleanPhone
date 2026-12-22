import SwiftUI
import Contacts

struct ContactsCleanerView: View {
    @EnvironmentObject private var contactsService: ContactsCleanerService
    @State private var selectedIncompleteIDs: Set<String> = []
    @State private var isDeleting: Bool = false

    @State private var confirmDeletion = false

    private var allIncompleteSelected: Bool {
        !contactsService.incompleteContacts.isEmpty &&
        selectedIncompleteIDs.count == contactsService.incompleteContacts.count
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !contactsService.hasAccess {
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

                        Section {
                            if contactsService.incompleteContacts.isEmpty {
                                Text("Wszystkie kontakty są kompletne.")
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(contactsService.incompleteContacts, id: \.identifier) { contact in
                                    let name = "\(contact.givenName) \(contact.familyName)"
                                        .trimmingCharacters(in: .whitespacesAndNewlines)
                                    let isSelected = selectedIncompleteIDs.contains(contact.identifier)
                                    HStack(spacing: 12) {
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                                        Text(name.isEmpty ? "(Bez nazwy)" : name)
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        if isSelected {
                                            selectedIncompleteIDs.remove(contact.identifier)
                                        } else {
                                            selectedIncompleteIDs.insert(contact.identifier)
                                        }
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Text("Niekompletne kontakty (\(contactsService.incompleteContacts.count))")
                                Spacer()
                                if !contactsService.incompleteContacts.isEmpty {
                                    Button(allIncompleteSelected ? "Odznacz wszystko" : "Zaznacz wszystko") {
                                        if allIncompleteSelected {
                                            selectedIncompleteIDs.removeAll()
                                        } else {
                                            selectedIncompleteIDs = Set(contactsService.incompleteContacts.map(\.identifier))
                                        }
                                    }
                                    .font(.caption)
                                    .textCase(nil)
                                }
                            }
                        }
                    }

                    if !selectedIncompleteIDs.isEmpty {
                        Button(role: .destructive) {
                            confirmDeletion = true
                        } label: {
                            HStack {
                                if isDeleting { ProgressView().tint(.white) }
                                Text("Usuń zaznaczone kontakty (\(selectedIncompleteIDs.count))")
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.red)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .padding()
                        .disabled(isDeleting)
                    }
                }
            }
            .navigationTitle("Kontakty")
            .onChange(of: contactsService.incompleteContacts.map(\.identifier)) { ids in
                selectedIncompleteIDs.formIntersection(ids)
            }
            .confirmationDialog("Usunąć wybrane kontakty (\(selectedIncompleteIDs.count))?", isPresented: $confirmDeletion, titleVisibility: .visible) {
                Button("Usuń kontakty", role: .destructive) {
                    let ids = selectedIncompleteIDs
                    isDeleting = true
                    Task {
                        if await contactsService.deleteContacts(withIdentifiers: ids) {
                            selectedIncompleteIDs.removeAll()
                        }
                        isDeleting = false
                    }
                }
                Button("Anuluj", role: .cancel) {}
            }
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
