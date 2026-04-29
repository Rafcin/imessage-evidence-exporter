import Contacts
import Foundation

actor ContactNameResolver {
    private let store = CNContactStore()
    private var contactIndex: ContactIndex?
    private var cache: [String: String] = [:]
    private var misses = Set<String>()
    private var didRequestAccess = false

    func names(for handles: [String], promptIfNeeded: Bool) async -> [String: String] {
        let uniqueHandles = Array(Set(handles.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }))
        guard !uniqueHandles.isEmpty else {
            return [:]
        }

        guard await ensureAccess(promptIfNeeded: promptIfNeeded) else {
            return [:]
        }

        let index: ContactIndex
        do {
            index = try loadContactIndex()
        } catch {
            return [:]
        }

        for handle in uniqueHandles where cache[handle] == nil && !misses.contains(handle) {
            if let name = index.name(for: handle) {
                cache[handle] = name
            } else {
                misses.insert(handle)
            }
        }

        return cache.filter { uniqueHandles.contains($0.key) }
    }

    private func ensureAccess(promptIfNeeded: Bool) async -> Bool {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized:
            return true
        case .notDetermined:
            guard promptIfNeeded, !didRequestAccess else {
                return false
            }

            didRequestAccess = true
            return await withCheckedContinuation { continuation in
                store.requestAccess(for: .contacts) { granted, _ in
                    continuation.resume(returning: granted)
                }
            }
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    private func loadContactIndex() throws -> ContactIndex {
        if let contactIndex {
            return contactIndex
        }
        
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactMiddleNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactNicknameKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor
        ]

        let request = CNContactFetchRequest(keysToFetch: keys)
        var index = ContactIndex()

        try store.enumerateContacts(with: request) { contact, _ in
            guard let name = self.displayName(for: contact) else {
                return
            }

            for email in contact.emailAddresses {
                let key = String(email.value).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !key.isEmpty {
                    index.emailNames[key] = index.emailNames[key] ?? name
                }
            }

            for phone in contact.phoneNumbers {
                let digits = phone.value.stringValue.filter(\.isNumber)
                guard !digits.isEmpty else {
                    continue
                }

                for key in PhoneNormalizer.keys(forDigits: digits) {
                    index.phoneNames[key] = index.phoneNames[key] ?? name
                }
            }
        }

        contactIndex = index
        return index
    }

    private func displayName(for contact: CNContact) -> String? {
        let personName = [
            contact.givenName,
            contact.middleName,
            contact.familyName
        ]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        if !personName.isEmpty {
            return personName
        }

        if !contact.organizationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return contact.organizationName
        }

        if !contact.nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return contact.nickname
        }

        return nil
    }
}

private struct ContactIndex {
    var emailNames: [String: String] = [:]
    var phoneNames: [String: String] = [:]

    func name(for handle: String) -> String? {
        let trimmed = handle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        if trimmed.contains("@") {
            return emailNames[trimmed.lowercased()]
        }

        let digits = trimmed.filter(\.isNumber)
        for key in PhoneNormalizer.keys(forDigits: digits) {
            if let name = phoneNames[key] {
                return name
            }
        }

        return nil
    }
}

private enum PhoneNormalizer {
    static func keys(forDigits digits: String) -> [String] {
        guard !digits.isEmpty else {
            return []
        }

        var keys = [digits]

        if digits.count == 11, digits.first == "1" {
            keys.append(String(digits.dropFirst()))
        }

        if digits.count >= 10 {
            keys.append(String(digits.suffix(10)))
        }

        return Array(Set(keys))
    }
}
