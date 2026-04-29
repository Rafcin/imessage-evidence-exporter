import Foundation

final class MessagesDataSource: @unchecked Sendable {
    let snapshot: DatabaseSnapshot

    private let database: SQLiteDatabase

    init(snapshot: DatabaseSnapshot) throws {
        self.snapshot = snapshot
        self.database = try SQLiteDatabase(path: snapshot.databaseURL.path)
    }

    deinit {
        try? FileManager.default.removeItem(at: snapshot.directoryURL)
    }

    func loadChats() throws -> [ChatSummary] {
        let chatColumns = try database.tableColumns("chat")
        let participantsByChatID = try participantHandlesByChatID()
        let displayNameExpression = chatColumns.contains("display_name") ? "NULLIF(c.display_name, '')" : "NULL"
        let chatIdentifierExpression = chatColumns.contains("chat_identifier") ? "NULLIF(c.chat_identifier, '')" : "NULL"
        let roomNameExpression = chatColumns.contains("room_name") ? "NULLIF(c.room_name, '')" : "NULL"
        let guidExpression = chatColumns.contains("guid") ? "c.guid" : "NULL"
        let serviceNameExpression = chatColumns.contains("service_name") ? "c.service_name" : "NULL"

        let sql = """
        WITH participant_stats AS (
          SELECT chat_id, COUNT(*) AS participant_count
          FROM chat_handle_join
          GROUP BY chat_id
        ),
        message_stats AS (
          SELECT
            cmj.chat_id AS chat_id,
            COUNT(*) AS message_count,
            MIN(m.date) AS first_message_date,
            MAX(m.date) AS last_message_date
          FROM chat_message_join cmj
          INNER JOIN message m ON m.ROWID = cmj.message_id
          GROUP BY cmj.chat_id
        )
        SELECT
          c.ROWID AS chat_id,
          \(guidExpression) AS chat_guid,
          COALESCE(\(displayNameExpression), \(chatIdentifierExpression), \(roomNameExpression), \(guidExpression), 'Chat ' || c.ROWID) AS title,
          \(chatIdentifierExpression) AS chat_identifier,
          \(serviceNameExpression) AS service_name,
          COALESCE(ps.participant_count, 0) AS participant_count,
          COALESCE(ms.message_count, 0) AS message_count,
          ms.first_message_date AS first_message_date,
          ms.last_message_date AS last_message_date
        FROM chat c
        LEFT JOIN participant_stats ps ON ps.chat_id = c.ROWID
        LEFT JOIN message_stats ms ON ms.chat_id = c.ROWID
        WHERE COALESCE(ps.participant_count, 0) >= 2
        ORDER BY last_message_date DESC, c.ROWID DESC
        """

        return try database.query(sql).map { row in
            let chatID = row.int64("chat_id") ?? 0
            let participants = participantsByChatID[chatID] ?? []
            let rawTitle = row.string("title") ?? "Chat \(chatID)"

            return ChatSummary(
                id: chatID,
                guid: row.string("chat_guid"),
                title: ChatTitleResolver.title(rawTitle: rawTitle, participants: participants),
                chatIdentifier: row.string("chat_identifier"),
                serviceName: row.string("service_name"),
                participantHandles: participants,
                contactNamesByHandle: [:],
                messageCount: Int(row.int64("message_count") ?? 0),
                firstMessageDate: MessagesDateConverter.date(from: row.int64("first_message_date")),
                lastMessageDate: MessagesDateConverter.date(from: row.int64("last_message_date"))
            )
        }
    }

    func participants(for chatID: Int64) throws -> [String] {
        let sql = """
        SELECT h.id AS handle
        FROM handle h
        INNER JOIN chat_handle_join chj ON chj.handle_id = h.ROWID
        WHERE chj.chat_id = ?
        ORDER BY h.id COLLATE NOCASE
        """

        return try database.query(sql, bindings: [.int(chatID)])
            .compactMap { $0.string("handle") }
            .filter { !$0.isEmpty }
    }

    private func participantHandlesByChatID() throws -> [Int64: [String]] {
        let sql = """
        SELECT chj.chat_id AS chat_id, h.id AS handle
        FROM chat_handle_join chj
        INNER JOIN handle h ON h.ROWID = chj.handle_id
        ORDER BY chj.chat_id ASC, h.id COLLATE NOCASE
        """

        var participants: [Int64: [String]] = [:]

        try database.forEachRow(sql) { row in
            guard let chatID = row.int64("chat_id"),
                  let handle = row.string("handle"),
                  !handle.isEmpty else {
                return
            }

            participants[chatID, default: []].append(handle)
        }

        return participants
    }

    func previewMessages(in chatID: Int64, limit: Int = 40) throws -> [TranscriptMessage] {
        let attachmentMap = try attachmentsByMessageID(for: chatID)
        var messages: [TranscriptMessage] = []

        try forEachMessage(
            in: chatID,
            attachmentMap: attachmentMap,
            order: .newestFirst,
            limit: limit
        ) { message in
            messages.append(message)
        }

        return messages.reversed()
    }

    func attachmentsByMessageID(for chatID: Int64) throws -> [Int64: [AttachmentInfo]] {
        let attachmentColumns = try database.tableColumns("attachment")
        let guidExpression = attachmentColumns.contains("guid") ? "a.guid" : "NULL"
        let filenameExpression = attachmentColumns.contains("filename") ? "a.filename" : "NULL"
        let transferNameExpression = attachmentColumns.contains("transfer_name") ? "a.transfer_name" : "NULL"
        let mimeTypeExpression = attachmentColumns.contains("mime_type") ? "a.mime_type" : "NULL"
        let totalBytesExpression = attachmentColumns.contains("total_bytes") ? "a.total_bytes" : "NULL"
        let createdDateExpression = attachmentColumns.contains("created_date") ? "a.created_date" : "NULL"

        let sql = """
        SELECT
          maj.message_id AS message_id,
          a.ROWID AS attachment_id,
          \(guidExpression) AS attachment_guid,
          \(filenameExpression) AS filename,
          \(transferNameExpression) AS transfer_name,
          \(mimeTypeExpression) AS mime_type,
          \(totalBytesExpression) AS total_bytes,
          \(createdDateExpression) AS created_date
        FROM message_attachment_join maj
        INNER JOIN attachment a ON a.ROWID = maj.attachment_id
        INNER JOIN chat_message_join cmj ON cmj.message_id = maj.message_id
        WHERE cmj.chat_id = ?
        ORDER BY maj.message_id ASC, a.ROWID ASC
        """

        var attachments: [Int64: [AttachmentInfo]] = [:]

        try database.forEachRow(sql, bindings: [.int(chatID)]) { row in
            guard let messageID = row.int64("message_id"), let attachmentID = row.int64("attachment_id") else {
                return
            }

            let attachment = AttachmentInfo(
                id: attachmentID,
                guid: row.string("attachment_guid"),
                filename: row.string("filename"),
                transferName: row.string("transfer_name"),
                mimeType: row.string("mime_type"),
                totalBytes: row.int64("total_bytes"),
                createdDate: MessagesDateConverter.date(from: row.int64("created_date"))
            )

            attachments[messageID, default: []].append(attachment)
        }

        return attachments
    }

    func forEachMessage(
        in chatID: Int64,
        attachmentMap: [Int64: [AttachmentInfo]],
        order: MessageOrder = .oldestFirst,
        limit: Int? = nil,
        _ block: (TranscriptMessage) throws -> Void
    ) throws {
        let messageColumns = try database.tableColumns("message")
        let selectList = [
            "m.ROWID AS message_id",
            selectExpression("m", "guid", alias: "message_guid", columns: messageColumns),
            selectExpression("m", "text", alias: "message_text", columns: messageColumns),
            selectExpression("m", "attributedBody", alias: "attributed_body", columns: messageColumns),
            selectExpression("m", "handle_id", alias: "handle_id", columns: messageColumns),
            selectExpression("m", "is_from_me", alias: "is_from_me", columns: messageColumns),
            selectExpression("m", "date", alias: "message_date", columns: messageColumns),
            selectExpression("m", "date_read", alias: "date_read", columns: messageColumns),
            selectExpression("m", "date_delivered", alias: "date_delivered", columns: messageColumns),
            selectExpression("m", "service", alias: "service", columns: messageColumns),
            selectExpression("m", "account", alias: "account", columns: messageColumns),
            selectExpression("m", "subject", alias: "subject", columns: messageColumns),
            selectExpression("m", "associated_message_guid", alias: "associated_message_guid", columns: messageColumns),
            selectExpression("m", "associated_message_type", alias: "associated_message_type", columns: messageColumns),
            selectExpression("m", "item_type", alias: "item_type", columns: messageColumns),
            selectExpression("m", "group_title", alias: "group_title", columns: messageColumns),
            selectExpression("m", "balloon_bundle_id", alias: "balloon_bundle_id", columns: messageColumns),
            selectExpression("m", "cache_has_attachments", alias: "cache_has_attachments", columns: messageColumns)
        ].joined(separator: ",\n          ")

        let sort = order == .oldestFirst ? "ASC" : "DESC"
        let limitClause = limit.map { "LIMIT \($0)" } ?? ""
        let sql = """
        SELECT
          \(selectList)
        FROM message m
        INNER JOIN chat_message_join cmj ON cmj.message_id = m.ROWID
        WHERE cmj.chat_id = ?
        ORDER BY m.date \(sort), m.ROWID \(sort)
        \(limitClause)
        """

        let handleMap = try handlesByRowID()

        try database.forEachRow(sql, bindings: [.int(chatID)]) { row in
            guard let messageID = row.int64("message_id") else {
                return
            }

            let isFromMe = row.int64("is_from_me") == 1
            let handleID = row.int64("handle_id")
            let sender: String
            let senderHandle: String?
            let direction: MessageDirection

            if isFromMe {
                sender = "Me"
                senderHandle = nil
                direction = .outgoing
            } else if let handleID, let handle = handleMap[handleID], !handle.isEmpty {
                sender = handle
                senderHandle = handle
                direction = .incoming
            } else {
                sender = "System / Group Event"
                senderHandle = nil
                direction = .system
            }

            let rawText = row.string("message_text")?.trimmingCharacters(in: .whitespacesAndNewlines)
            let decodedBody = AttributedBodyDecoder.string(from: row.blob("attributed_body"))
            let groupTitle = row.string("group_title")
            let text = [rawText, decodedBody, groupTitle]
                .compactMap { value -> String? in
                    guard let value, !value.isEmpty else { return nil }
                    return value
                }
                .first ?? "[No plain-text body in Messages database]"

            let message = TranscriptMessage(
                id: messageID,
                guid: row.string("message_guid"),
                timestamp: MessagesDateConverter.date(from: row.int64("message_date")),
                readAt: MessagesDateConverter.date(from: row.int64("date_read")),
                deliveredAt: MessagesDateConverter.date(from: row.int64("date_delivered")),
                sender: sender,
                senderHandle: senderHandle,
                senderContactName: nil,
                direction: direction,
                service: row.string("service"),
                account: row.string("account"),
                text: text,
                subject: row.string("subject"),
                attachments: attachmentMap[messageID] ?? [],
                associatedMessageGUID: row.string("associated_message_guid"),
                associatedMessageType: row.int64("associated_message_type"),
                itemType: row.int64("item_type"),
                groupTitle: groupTitle,
                balloonBundleID: row.string("balloon_bundle_id"),
                hasAttachmentsFlag: row.int64("cache_has_attachments").map { $0 == 1 }
            )

            try block(message)
        }
    }

    func snapshotFileManifest() throws -> [SnapshotFileManifest] {
        try snapshot.copiedFiles.map { copiedFile in
            SnapshotFileManifest(
                filename: copiedFile.lastPathComponent,
                byteCount: UInt64((try copiedFile.resourceValues(forKeys: [.fileSizeKey])).fileSize ?? 0),
                sha256: try Hashing.sha256Hex(fileURL: copiedFile)
            )
        }
    }

    private func handlesByRowID() throws -> [Int64: String] {
        var handles: [Int64: String] = [:]

        try database.forEachRow("SELECT ROWID AS handle_id, id AS handle FROM handle") { row in
            if let rowID = row.int64("handle_id"), let handle = row.string("handle") {
                handles[rowID] = handle
            }
        }

        return handles
    }

    private func selectExpression(_ tableAlias: String, _ column: String, alias: String, columns: Set<String>) -> String {
        if columns.contains(column) {
            return "\(tableAlias).\(column) AS \(alias)"
        }

        return "NULL AS \(alias)"
    }
}

enum MessageOrder {
    case oldestFirst
    case newestFirst
}
