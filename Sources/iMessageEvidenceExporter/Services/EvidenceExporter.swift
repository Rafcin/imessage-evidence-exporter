import CryptoKit
import Foundation

struct EvidenceExporter: Sendable {
    private let repository = MessagesRepository()

    func export(chat: ChatSummary, to destinationDirectory: URL) throws -> ExportResult {
        let fileManager = FileManager.default

        guard !fileManager.fileExists(atPath: destinationDirectory.path) else {
            throw ExportError.destinationAlreadyExists(destinationDirectory)
        }

        try fileManager.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        let attachmentsDirectory = destinationDirectory.appendingPathComponent("Attachments", isDirectory: true)
        try fileManager.createDirectory(at: attachmentsDirectory, withIntermediateDirectories: true)

        let dataSource = try repository.openSnapshot()
        let snapshotFiles = try dataSource.snapshotFileManifest()
        let participants = chat.participantDisplayLabels
        let attachmentMap = try dataSource.attachmentsByMessageID(for: chat.id)

        let htmlURL = destinationDirectory.appendingPathComponent("Transcript.html")
        let csvURL = destinationDirectory.appendingPathComponent("Transcript.csv")
        let manifestURL = destinationDirectory.appendingPathComponent("Manifest.json")

        let html = try TextFileWriter(url: htmlURL)
        let csv = try TextFileWriter(url: csvURL)

        var exportedAttachments: [ExportedAttachment] = []
        var messageCount = 0
        var copiedAttachmentCount = 0
        var failedAttachmentCount = 0

        try writeHTMLHeader(to: html, chat: chat, participants: participants, snapshot: dataSource.snapshot)
        try csv.writeLine(CSV.row([
            "Sequence",
            "Timestamp",
            "Sender",
            "Sender Handle",
            "Direction",
            "Service",
            "Message",
            "Attachments",
            "Message GUID",
            "Message Row ID",
            "Read At",
            "Delivered At",
            "Associated Message GUID",
            "Associated Message Type",
            "Item Type"
        ]))

        try dataSource.forEachMessage(in: chat.id, attachmentMap: attachmentMap) { message in
            let resolvedMessage = message.resolvingContactNames(chat.contactNamesByHandle)
            messageCount += 1
            let attachments = copyAttachments(
                resolvedMessage.attachments,
                messageSequence: messageCount,
                to: attachmentsDirectory
            )

            copiedAttachmentCount += attachments.filter { $0.relativePath != nil }.count
            failedAttachmentCount += attachments.filter { $0.copyError != nil }.count
            exportedAttachments.append(contentsOf: attachments)

            try writeHTMLRow(
                to: html,
                sequence: messageCount,
                message: resolvedMessage,
                attachments: attachments
            )

            try csv.writeLine(CSV.row([
                String(messageCount),
                EvidenceDateFormatter.isoString(resolvedMessage.timestamp),
                resolvedMessage.senderDisplayName,
                resolvedMessage.senderHandle ?? "",
                resolvedMessage.direction.rawValue,
                resolvedMessage.service ?? "",
                resolvedMessage.text,
                attachments.map { $0.relativePath ?? $0.sourceFilename ?? $0.copyError ?? "" }.joined(separator: "; "),
                resolvedMessage.guid ?? "",
                String(resolvedMessage.id),
                EvidenceDateFormatter.isoString(resolvedMessage.readAt),
                EvidenceDateFormatter.isoString(resolvedMessage.deliveredAt),
                resolvedMessage.associatedMessageGUID ?? "",
                resolvedMessage.associatedMessageType.map(String.init) ?? "",
                resolvedMessage.itemType.map(String.init) ?? ""
            ]))
        }

        try html.writeLine("</tbody></table></main></body></html>")
        try html.close()
        try csv.close()

        let outputs = try [
            outputManifest(for: htmlURL, relativePath: "Transcript.html"),
            outputManifest(for: csvURL, relativePath: "Transcript.csv")
        ]

        let manifest = EvidenceManifest(
            generatedAt: EvidenceDateFormatter.isoString(Date()),
            appName: "iMessage Evidence Exporter",
            appVersion: "1.0.0",
            sourceDatabase: SourceDatabaseManifest(
                originalPath: repository.messagesDatabaseURL.path,
                snapshotCapturedAt: EvidenceDateFormatter.isoString(dataSource.snapshot.capturedAt),
                snapshotFiles: snapshotFiles
            ),
            chat: ChatManifest(
                rowID: chat.id,
                guid: chat.guid,
                title: chat.title,
                chatIdentifier: chat.chatIdentifier,
                serviceName: chat.serviceName,
                firstMessageAt: EvidenceDateFormatter.isoStringOrNil(chat.firstMessageDate),
                lastMessageAt: EvidenceDateFormatter.isoStringOrNil(chat.lastMessageDate)
            ),
            participants: ["Me (this Mac account)"] + participants,
            counts: ExportCounts(
                messages: messageCount,
                attachmentsReferenced: exportedAttachments.count,
                attachmentsCopied: copiedAttachmentCount,
                attachmentCopyFailures: failedAttachmentCount
            ),
            outputs: outputs,
            attachments: exportedAttachments,
            notes: [
                "Exported from a read-only temporary snapshot of the local Messages database.",
                "Attachments are copied when the referenced local file is still present and readable.",
                "Review admissibility, authentication, and chain-of-custody requirements with counsel."
            ]
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: manifestURL, options: [.atomic])

        return ExportResult(
            destinationDirectory: destinationDirectory,
            messageCount: messageCount,
            attachmentCount: exportedAttachments.count,
            attachmentCopyFailures: failedAttachmentCount
        )
    }

    private func writeHTMLHeader(
        to writer: TextFileWriter,
        chat: ChatSummary,
        participants: [String],
        snapshot: DatabaseSnapshot
    ) throws {
        try writer.writeLine("""
        <!doctype html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <title>\(HTML.escape(chat.title))</title>
        <style>
        :root { color-scheme: light dark; }
        body { font: 13px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; margin: 28px; line-height: 1.35; }
        header { margin-bottom: 24px; }
        h1 { font-size: 24px; margin: 0 0 8px; }
        dl { display: grid; grid-template-columns: max-content 1fr; gap: 5px 12px; margin: 14px 0; }
        dt { font-weight: 650; color: #555; }
        dd { margin: 0; }
        table { border-collapse: collapse; width: 100%; }
        th, td { border: 1px solid #bbb; padding: 7px 8px; vertical-align: top; }
        th { background: rgba(120, 120, 120, 0.14); text-align: left; position: sticky; top: 0; }
        .message { white-space: pre-wrap; overflow-wrap: anywhere; }
        .meta { color: #666; font-size: 12px; }
        @media print {
          body { margin: 16mm; }
          th { position: static; }
          tr { break-inside: avoid; }
        }
        </style>
        </head>
        <body>
        <main>
        <header>
        <h1>iMessage Group Chat Transcript</h1>
        <dl>
        <dt>Chat</dt><dd>\(HTML.escape(chat.title))</dd>
        <dt>Service</dt><dd>\(HTML.escape(chat.serviceName ?? "Unknown"))</dd>
        <dt>Messages</dt><dd>\(chat.messageCount.formatted()) in local database</dd>
        <dt>Date Range</dt><dd>\(HTML.escape(chat.dateRangeLabel))</dd>
        <dt>Participants</dt><dd>\(HTML.escape((["Me (this Mac account)"] + participants).joined(separator: ", ")))</dd>
        <dt>Exported At</dt><dd>\(HTML.escape(EvidenceDateFormatter.isoString(Date())))</dd>
        <dt>Database Snapshot</dt><dd>\(HTML.escape(EvidenceDateFormatter.isoString(snapshot.capturedAt)))</dd>
        </dl>
        </header>
        <table>
        <thead>
        <tr>
        <th>#</th><th>Timestamp</th><th>Sender</th><th>Direction</th><th>Message</th><th>Attachments</th><th>Message GUID</th>
        </tr>
        </thead>
        <tbody>
        """)
    }

    private func writeHTMLRow(
        to writer: TextFileWriter,
        sequence: Int,
        message: TranscriptMessage,
        attachments: [ExportedAttachment]
    ) throws {
        let attachmentHTML: String
        if attachments.isEmpty {
            attachmentHTML = ""
        } else {
            attachmentHTML = attachments.map { attachment in
                if let relativePath = attachment.relativePath {
                    return "<div><a href=\"\(HTML.attribute(relativePath))\">\(HTML.escape(relativePath))</a></div>"
                }

                if let error = attachment.copyError {
                    return "<div class=\"meta\">\(HTML.escape(error))</div>"
                }

                return "<div>\(HTML.escape(attachment.sourceFilename ?? attachment.transferName ?? "Attachment"))</div>"
            }.joined()
        }

        let metadata = [
            message.associatedMessageGUID.map { "Associated GUID: \($0)" },
            message.associatedMessageType.map { "Associated Type: \($0)" },
            message.itemType.map { "Item Type: \($0)" },
            message.balloonBundleID.map { "Balloon: \($0)" }
        ]
        .compactMap { $0 }
        .joined(separator: " | ")

        try writer.writeLine("""
        <tr>
        <td>\(sequence)</td>
        <td>\(HTML.escape(EvidenceDateFormatter.isoString(message.timestamp)))</td>
        <td>\(HTML.escape(message.senderDisplayLabel))</td>
        <td>\(HTML.escape(message.direction.rawValue))</td>
        <td><div class="message">\(HTML.escape(message.text))</div><div class="meta">\(HTML.escape(metadata))</div></td>
        <td>\(attachmentHTML)</td>
        <td class="meta">\(HTML.escape(message.guid ?? ""))</td>
        </tr>
        """)
    }

    private func copyAttachments(
        _ attachments: [AttachmentInfo],
        messageSequence: Int,
        to attachmentsDirectory: URL
    ) -> [ExportedAttachment] {
        attachments.enumerated().map { offset, attachment in
            guard let sourceURL = AttachmentPathResolver.fileURL(from: attachment.filename) else {
                return ExportedAttachment(
                    sourceFilename: attachment.filename,
                    transferName: attachment.transferName,
                    mimeType: attachment.mimeType,
                    byteCount: attachment.totalBytes,
                    relativePath: nil,
                    sha256: nil,
                    copyError: "Attachment path is missing from Messages database"
                )
            }

            let baseName = FileNameSanitizer.safeName(
                attachment.transferName ?? sourceURL.lastPathComponent,
                fallback: "attachment-\(attachment.id)"
            )
            let destinationName = "\(String(format: "%06d", messageSequence))-\(offset + 1)-\(baseName)"
            let destinationURL = attachmentsDirectory.appendingPathComponent(destinationName)

            do {
                try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
                return ExportedAttachment(
                    sourceFilename: attachment.filename,
                    transferName: attachment.transferName,
                    mimeType: attachment.mimeType,
                    byteCount: Int64(fileSize(destinationURL)),
                    relativePath: "Attachments/\(destinationName)",
                    sha256: try Hashing.sha256Hex(fileURL: destinationURL),
                    copyError: nil
                )
            } catch {
                return ExportedAttachment(
                    sourceFilename: attachment.filename,
                    transferName: attachment.transferName,
                    mimeType: attachment.mimeType,
                    byteCount: attachment.totalBytes,
                    relativePath: nil,
                    sha256: nil,
                    copyError: "Could not copy \(sourceURL.path): \(error.localizedDescription)"
                )
            }
        }
    }

    private func outputManifest(for url: URL, relativePath: String) throws -> OutputFileManifest {
        OutputFileManifest(
            relativePath: relativePath,
            byteCount: fileSize(url),
            sha256: try Hashing.sha256Hex(fileURL: url)
        )
    }

    private func fileSize(_ url: URL) -> UInt64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return UInt64(values?.fileSize ?? 0)
    }
}

enum ExportError: LocalizedError {
    case destinationAlreadyExists(URL)

    var errorDescription: String? {
        switch self {
        case let .destinationAlreadyExists(url):
            return "The export destination already exists: \(url.path). Choose a new folder name."
        }
    }
}
