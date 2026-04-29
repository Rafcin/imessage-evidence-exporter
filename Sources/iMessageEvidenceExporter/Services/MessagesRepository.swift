import Foundation

struct DatabaseSnapshot {
    let directoryURL: URL
    let databaseURL: URL
    let capturedAt: Date
    let copiedFiles: [URL]
}

struct MessagesRepository: Sendable {
    var messagesDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Messages", isDirectory: true)
    }

    var messagesDatabaseURL: URL {
        messagesDirectoryURL.appendingPathComponent("chat.db")
    }

    func openSnapshot() throws -> MessagesDataSource {
        try MessagesDataSource(snapshot: makeSnapshot())
    }

    private func makeSnapshot() throws -> DatabaseSnapshot {
        let fileManager = FileManager.default

        guard fileManager.fileExists(atPath: messagesDatabaseURL.path) else {
            throw MessagesAccessError.databaseNotFound(messagesDatabaseURL)
        }

        let snapshotRoot = fileManager.temporaryDirectory
            .appendingPathComponent("iMessageEvidenceExporter", isDirectory: true)
        try? fileManager.createDirectory(at: snapshotRoot, withIntermediateDirectories: true)

        let snapshotDirectory = snapshotRoot
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: snapshotDirectory, withIntermediateDirectories: true)

        var copiedFiles: [URL] = []

        do {
            for filename in ["chat.db", "chat.db-wal", "chat.db-shm"] {
                let source = messagesDirectoryURL.appendingPathComponent(filename)
                guard fileManager.fileExists(atPath: source.path) else {
                    continue
                }

                let destination = snapshotDirectory.appendingPathComponent(filename)
                try fileManager.copyItem(at: source, to: destination)
                copiedFiles.append(destination)
            }
        } catch {
            try? fileManager.removeItem(at: snapshotDirectory)

            if error.isFilePermissionFailure {
                throw MessagesAccessError.fullDiskAccessRequired(messagesDatabaseURL)
            }

            throw error
        }

        guard copiedFiles.contains(where: { $0.lastPathComponent == "chat.db" }) else {
            try? fileManager.removeItem(at: snapshotDirectory)
            throw MessagesAccessError.databaseNotFound(messagesDatabaseURL)
        }

        return DatabaseSnapshot(
            directoryURL: snapshotDirectory,
            databaseURL: snapshotDirectory.appendingPathComponent("chat.db"),
            capturedAt: Date(),
            copiedFiles: copiedFiles
        )
    }
}

enum MessagesAccessError: LocalizedError {
    case databaseNotFound(URL)
    case fullDiskAccessRequired(URL)
    case noGroupChats

    var errorDescription: String? {
        switch self {
        case let .databaseNotFound(url):
            return "Messages database was not found at \(url.path)."
        case .fullDiskAccessRequired:
            return "macOS blocked access to Messages. Add this app to Full Disk Access, reopen it, then refresh."
        case .noGroupChats:
            return "No group chats were found in the local Messages database."
        }
    }

    var requiresFullDiskAccess: Bool {
        if case .fullDiskAccessRequired = self {
            return true
        }

        return false
    }
}

private extension Error {
    var isFilePermissionFailure: Bool {
        let nsError = self as NSError

        if nsError.domain == NSCocoaErrorDomain,
           [NSFileReadNoPermissionError, NSFileWriteNoPermissionError].contains(nsError.code) {
            return true
        }

        if nsError.domain == NSPOSIXErrorDomain,
           [Int(EACCES), Int(EPERM)].contains(nsError.code) {
            return true
        }

        return false
    }
}
