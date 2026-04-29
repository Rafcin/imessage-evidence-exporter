import Foundation

enum ChatTitleResolver {
    static func title(
        rawTitle: String,
        participants: [String],
        contactNamesByHandle: [String: String] = [:]
    ) -> String {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty || looksLikeInternalIdentifier(trimmed) {
            let participantTitle = participants
                .prefix(5)
                .map { contactNamesByHandle[$0] ?? $0 }
                .joined(separator: ", ")
            if !participantTitle.isEmpty {
                let remaining = max(participants.count - 5, 0)
                return remaining > 0 ? "\(participantTitle) + \(remaining) more" : participantTitle
            }
        }

        return trimmed.isEmpty ? "Group Chat" : trimmed
    }

    private static func looksLikeInternalIdentifier(_ value: String) -> Bool {
        let lowercased = value.lowercased()
        return lowercased.hasPrefix("chat")
            || lowercased.hasPrefix("imessage;+;")
            || lowercased.hasPrefix("sms;-;")
    }
}
