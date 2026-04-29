import Foundation

struct EvidenceManifest: Codable, Sendable {
    let generatedAt: String
    let appName: String
    let appVersion: String
    let sourceDatabase: SourceDatabaseManifest
    let chat: ChatManifest
    let participants: [String]
    let counts: ExportCounts
    let outputs: [OutputFileManifest]
    let attachments: [ExportedAttachment]
    let notes: [String]
}

struct SourceDatabaseManifest: Codable, Sendable {
    let originalPath: String
    let snapshotCapturedAt: String
    let snapshotFiles: [SnapshotFileManifest]
}

struct SnapshotFileManifest: Codable, Sendable {
    let filename: String
    let byteCount: UInt64
    let sha256: String
}

struct ChatManifest: Codable, Sendable {
    let rowID: Int64
    let guid: String?
    let title: String
    let chatIdentifier: String?
    let serviceName: String?
    let firstMessageAt: String?
    let lastMessageAt: String?
}

struct ExportCounts: Codable, Sendable {
    let messages: Int
    let attachmentsReferenced: Int
    let attachmentsCopied: Int
    let attachmentCopyFailures: Int
}

struct OutputFileManifest: Codable, Sendable {
    let relativePath: String
    let byteCount: UInt64
    let sha256: String
}

struct ExportResult: Sendable {
    let destinationDirectory: URL
    let messageCount: Int
    let attachmentCount: Int
    let attachmentCopyFailures: Int
}
