import Foundation

struct AttachmentInfo: Identifiable, Hashable, Sendable {
    let id: Int64
    let guid: String?
    let filename: String?
    let transferName: String?
    let mimeType: String?
    let totalBytes: Int64?
    let createdDate: Date?

    var displayName: String {
        if let transferName, !transferName.isEmpty {
            return transferName
        }

        if let filename, !filename.isEmpty {
            return URL(fileURLWithPath: filename).lastPathComponent
        }

        if let guid, !guid.isEmpty {
            return guid
        }

        return "Attachment \(id)"
    }
}

struct ExportedAttachment: Codable, Hashable, Sendable {
    let sourceFilename: String?
    let transferName: String?
    let mimeType: String?
    let byteCount: Int64?
    let relativePath: String?
    let sha256: String?
    let copyError: String?
}
