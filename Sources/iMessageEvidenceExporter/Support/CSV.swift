import Foundation

enum CSV {
    static func row(_ values: [String]) -> String {
        values.map(escape).joined(separator: ",")
    }

    private static func escape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
