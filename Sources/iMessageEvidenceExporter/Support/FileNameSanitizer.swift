import Foundation

enum FileNameSanitizer {
    static func safeName(_ value: String?, fallback: String) -> String {
        let raw = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = raw?.isEmpty == false ? raw! : fallback
        let disallowed = CharacterSet(charactersIn: "/\\:?%*|\"<>")
            .union(.controlCharacters)

        let sanitized = base
            .components(separatedBy: disallowed)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return sanitized.isEmpty ? fallback : String(sanitized.prefix(180))
    }
}
