import Foundation

enum ContactDisplayFormatter {
    static func label(name: String?, handle: String) -> String {
        guard let name = name?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty,
              name != handle else {
            return handle
        }

        return "\(name) · \(handle)"
    }
}
