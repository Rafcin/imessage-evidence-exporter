import Foundation

struct ChatSummary: Identifiable, Hashable, Sendable {
    let id: Int64
    let guid: String?
    let title: String
    let chatIdentifier: String?
    let serviceName: String?
    let participantHandles: [String]
    let contactNamesByHandle: [String: String]
    let messageCount: Int
    let firstMessageDate: Date?
    let lastMessageDate: Date?

    var participantCountIncludingMe: Int {
        participantHandles.count + 1
    }

    var subtitle: String {
        let participants = participantDisplayNames.prefix(3).joined(separator: ", ")
        let remaining = max(participantHandles.count - 3, 0)

        if participants.isEmpty {
            return "\(messageCount.formatted()) messages"
        }

        if remaining > 0 {
            return "\(participants) + \(remaining) more"
        }

        return participants
    }

    var participantDisplayNames: [String] {
        participantHandles.map { handle in
            contactNamesByHandle[handle] ?? handle
        }
    }

    var participantDisplayLabels: [String] {
        participantHandles.map { handle in
            ContactDisplayFormatter.label(name: contactNamesByHandle[handle], handle: handle)
        }
    }

    func resolvingContactNames(_ namesByHandle: [String: String]) -> ChatSummary {
        ChatSummary(
            id: id,
            guid: guid,
            title: ChatTitleResolver.title(rawTitle: title, participants: participantHandles, contactNamesByHandle: namesByHandle),
            chatIdentifier: chatIdentifier,
            serviceName: serviceName,
            participantHandles: participantHandles,
            contactNamesByHandle: namesByHandle,
            messageCount: messageCount,
            firstMessageDate: firstMessageDate,
            lastMessageDate: lastMessageDate
        )
    }

    var dateRangeLabel: String {
        switch (firstMessageDate, lastMessageDate) {
        case let (first?, last?):
            return "\(EvidenceDateFormatter.shortDate.string(from: first)) - \(EvidenceDateFormatter.shortDate.string(from: last))"
        case let (_, last?):
            return "Last: \(EvidenceDateFormatter.shortDate.string(from: last))"
        default:
            return "No dated messages"
        }
    }
}
