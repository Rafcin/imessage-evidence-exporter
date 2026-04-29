import Foundation

enum EvidenceDateFormatter {
    static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    static let fullDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        return formatter
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static func isoString(_ date: Date?) -> String {
        guard let date else {
            return ""
        }

        return isoFormatter.string(from: date)
    }

    static func isoString(_ date: Date) -> String {
        isoFormatter.string(from: date)
    }

    static func isoStringOrNil(_ date: Date?) -> String? {
        guard let date else {
            return nil
        }

        return isoFormatter.string(from: date)
    }
}

enum MessagesDateConverter {
    static func date(from value: Int64?) -> Date? {
        guard let value, value > 0 else {
            return nil
        }

        let seconds: TimeInterval
        if value > 10_000_000_000_000 {
            seconds = TimeInterval(value) / 1_000_000_000
        } else if value > 10_000_000_000 {
            seconds = TimeInterval(value) / 1_000
        } else {
            seconds = TimeInterval(value)
        }

        return Date(timeIntervalSinceReferenceDate: seconds)
    }
}
