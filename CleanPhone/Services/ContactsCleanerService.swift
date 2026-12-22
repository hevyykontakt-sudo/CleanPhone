import Foundation
import Contacts

@MainActor
final class ContactsCleanerService: ObservableObject {
    @Published var authorizationStatus: CNAuthorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
    @Published var duplicateGroups: [DuplicateContactGroup] = []
    @Published var incompleteContacts: [CNContact] = []
    @Published var isScanning: Bool = false
    @Published var lastError: String?

    private let store = CNContactStore()

    var hasAccess: Bool {
        if #available(iOS 18.0, *), authorizationStatus == .limited { return true }
        return authorizationStatus == .authorized
    }

    func requestAccessAndScan() async {
        do {
            let granted = try await store.requestAccess(for: .contacts)
            authorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
            if granted || hasAccess {
                await scanContacts()
            } else {
                duplicateGroups = []
                incompleteContacts = []
            }
        } catch {
            lastError = "Brak dostępu do kontaktów: \(error.localizedDescription)"
        }
    }

    func scanContacts() async {
        guard !isScanning else { return }
        isScanning = true
        lastError = nil

        let result = await Task.detached(priority: .userInitiated) { () -> ([DuplicateContactGroup], [CNContact], String?) in
            let store = CNContactStore()
            let keys: [CNKeyDescriptor] = [
                CNContactIdentifierKey as CNKeyDescriptor,
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor,
                CNContactEmailAddressesKey as CNKeyDescriptor
            ]
            let request = CNContactFetchRequest(keysToFetch: keys)
            var allContacts: [CNContact] = []

            do {
                try store.enumerateContacts(with: request) { contact, _ in
                    allContacts.append(contact)
                }
            } catch {
                return ([], [], error.localizedDescription)
            }

            var groupedByName: [String: [CNContact]] = [:]
            var incomplete: [CNContact] = []

            for contact in allContacts {
                let fullName = "\(contact.givenName) \(contact.familyName)"
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let hasPhoneOrEmail = !contact.phoneNumbers.isEmpty || !contact.emailAddresses.isEmpty

                if fullName.isEmpty || !hasPhoneOrEmail {
                    incomplete.append(contact)
                }

                if !fullName.isEmpty {
                    let key = fullName.lowercased()
                    groupedByName[key, default: []].append(contact)
                }
            }

            let duplicates = groupedByName
                .filter { $0.value.count > 1 }
                .map { key, contacts in
                    let sample = contacts[0]
                    let name = "\(sample.givenName) \(sample.familyName)".trimmingCharacters(in: .whitespacesAndNewlines)
                    return DuplicateContactGroup(id: key, displayName: name, contacts: contacts)
                }
                .sorted { $0.displayName < $1.displayName }

            return (duplicates, incomplete, nil)
        }.value

        duplicateGroups = result.0
        incompleteContacts = result.1
        lastError = result.2
        isScanning = false
    }

    func deleteContacts(withIdentifiers ids: Set<String>) async -> Bool {
        guard !ids.isEmpty else { return true }
        let saveRequest = CNSaveRequest()
        let toDelete = incompleteContacts.filter { ids.contains($0.identifier) }
        for contact in toDelete {
            if let mutable = contact.mutableCopy() as? CNMutableContact {
                saveRequest.delete(mutable)
            }
        }
        do {
            try store.execute(saveRequest)
            await scanContacts()
            return true
        } catch {
            lastError = "Nie udało się usunąć kontaktów: \(error.localizedDescription)"
            return false
        }
    }
}
