import Foundation

enum AttributedBodyDecoder {
    static func string(from data: Data?) -> String? {
        guard let data, !data.isEmpty else {
            return nil
        }

        if let attributed = try? unarchiveAttributedString(from: data) {
            return clean(attributed.string)
        }

        if let attributed = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSAttributedString.self, from: data) {
            return clean(attributed.string)
        }

        if let string = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSString.self, from: data) {
            return clean(string as String)
        }

        return stringFromArchiveBytes(data)
    }

    private static func unarchiveAttributedString(from data: Data) throws -> NSAttributedString? {
        let unarchiver = try NSKeyedUnarchiver(forReadingFrom: data)
        unarchiver.requiresSecureCoding = false
        defer {
            unarchiver.finishDecoding()
        }

        return unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as? NSAttributedString
    }

    private static func stringFromArchiveBytes(_ data: Data) -> String? {
        let lossy = String(decoding: data, as: UTF8.self)
        let start: String

        if let markerRange = lossy.range(of: "NSString") {
            start = String(lossy[markerRange.upperBound...])
        } else {
            start = lossy
        }

        let classMarkers = [
            "NSDictionary",
            "NSMutableDictionary",
            "NSAttributedString",
            "NSNumber",
            "NSValue",
            "NSObject",
            "NSKeyedArchiver",
            "__kIM",
            "_kIM",
            "bplist"
        ]

        var candidate = start
        for marker in classMarkers {
            if let markerRange = candidate.range(of: marker) {
                candidate = String(candidate[..<markerRange.lowerBound])
            }
        }

        let printable = candidate.unicodeScalars
            .map { scalar -> String in
                if scalar == "\n" || scalar == "\t" || scalar.value >= 32 {
                    return String(scalar)
                }

                return " "
            }
            .joined()

        return cleanLeadingArchiveArtifacts(printable)
    }

    private static func clean(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        return trimmed
    }

    private static func cleanLeadingArchiveArtifacts(_ value: String) -> String? {
        var trimmed = value
            .replacingOccurrences(of: "\u{FFFD}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        while let first = trimmed.first,
              !first.isLetter,
              !first.isNumber,
              first != "#",
              first != "@",
              first != "$",
              first != "(",
              first != "\"" {
            if first == "+", trimmed.dropFirst().first?.isNumber == true {
                break
            }

            trimmed.removeFirst()
        }

        return clean(trimmed)
    }
}
