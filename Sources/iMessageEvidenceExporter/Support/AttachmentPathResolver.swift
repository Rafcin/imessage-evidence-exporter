import Foundation

enum AttachmentPathResolver {
    static func fileURL(from databaseValue: String?) -> URL? {
        guard var value = databaseValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return nil
        }

        if value.hasPrefix("file://"),
           let url = URL(string: value) {
            return url
        }

        if value.hasPrefix("~/") {
            value = FileManager.default.homeDirectoryForCurrentUser.path + String(value.dropFirst())
        } else if value.hasPrefix("Library/Messages/") {
            value = FileManager.default.homeDirectoryForCurrentUser.path + "/" + value
        }

        return URL(fileURLWithPath: value)
    }
}
