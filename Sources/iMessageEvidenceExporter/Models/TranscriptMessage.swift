import Foundation

struct TranscriptMessage: Identifiable, Hashable, Sendable {
    let id: Int64
    let guid: String?
    let timestamp: Date?
    let readAt: Date?
    let deliveredAt: Date?
    let sender: String
    let senderHandle: String?
    let senderContactName: String?
    let direction: MessageDirection
    let service: String?
    let account: String?
    let text: String
    let subject: String?
    let attachments: [AttachmentInfo]
    let associatedMessageGUID: String?
    let associatedMessageType: Int64?
    let itemType: Int64?
    let groupTitle: String?
    let balloonBundleID: String?
    let hasAttachmentsFlag: Bool?

    var senderDisplayName: String {
        senderContactName ?? sender
    }

    var senderDisplayLabel: String {
        ContactDisplayFormatter.label(name: senderContactName, handle: senderHandle ?? sender)
    }

    func resolvingContactNames(_ namesByHandle: [String: String]) -> TranscriptMessage {
        guard let senderHandle else {
            return self
        }

        return TranscriptMessage(
            id: id,
            guid: guid,
            timestamp: timestamp,
            readAt: readAt,
            deliveredAt: deliveredAt,
            sender: sender,
            senderHandle: senderHandle,
            senderContactName: namesByHandle[senderHandle],
            direction: direction,
            service: service,
            account: account,
            text: text,
            subject: subject,
            attachments: attachments,
            associatedMessageGUID: associatedMessageGUID,
            associatedMessageType: associatedMessageType,
            itemType: itemType,
            groupTitle: groupTitle,
            balloonBundleID: balloonBundleID,
            hasAttachmentsFlag: hasAttachmentsFlag
        )
    }
}

enum MessageDirection: String, Hashable, Sendable {
    case incoming = "Incoming"
    case outgoing = "Outgoing"
    case system = "System"
}
