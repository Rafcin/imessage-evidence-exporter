import AppKit
import Foundation

@MainActor
final class MessagesStore: ObservableObject {
    @Published private(set) var chats: [ChatSummary] = []
    @Published private(set) var previewMessages: [TranscriptMessage] = []
    @Published private(set) var isLoadingChats = false
    @Published private(set) var isLoadingPreview = false
    @Published private(set) var isExporting = false
    @Published private(set) var isResolvingContacts = false
    @Published private(set) var loadingStatus: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var needsFullDiskAccess = false
    @Published private(set) var lastExportResult: ExportResult?

    private let repository = MessagesRepository()
    private let contactNameResolver = ContactNameResolver()
    private var dataSource: MessagesDataSource?

    func loadChats() async {
        isLoadingChats = true
        loadingStatus = "Opening Messages"
        errorMessage = nil
        needsFullDiskAccess = false
        previewMessages = []

        do {
            await Task.yield()

            loadingStatus = "Reading group chats"
            let repository = repository
            let (source, loadedChats) = try await Task.detached(priority: .userInitiated) {
                let source = try repository.openSnapshot()
                let loadedChats = try source.loadChats()
                return (source, loadedChats)
            }.value

            guard !loadedChats.isEmpty else {
                throw MessagesAccessError.noGroupChats
            }

            dataSource = source
            chats = loadedChats
            isLoadingChats = false
            loadingStatus = nil

            await resolveContactNamesForChats(promptIfNeeded: true)
            return
        } catch {
            dataSource = nil
            chats = []
            handle(error)
        }

        isLoadingChats = false
        loadingStatus = nil
    }

    func loadPreview(for chatID: Int64?) async {
        guard let chatID, let dataSource else {
            previewMessages = []
            return
        }

        isLoadingPreview = true
        errorMessage = nil

        do {
            let rawMessages = try dataSource.previewMessages(in: chatID)
            previewMessages = rawMessages
            isLoadingPreview = false

            await resolveContactNamesForPreview(promptIfNeeded: false)
            return
        } catch {
            previewMessages = []
            handle(error)
        }

        isLoadingPreview = false
    }

    func export(chat: ChatSummary, to destinationURL: URL) async {
        isExporting = true
        errorMessage = nil
        lastExportResult = nil

        do {
            let result = try await Task.detached(priority: .userInitiated) {
                try EvidenceExporter().export(chat: chat, to: destinationURL)
            }.value

            lastExportResult = result
        } catch {
            handle(error)
        }

        isExporting = false
    }

    func openFullDiskAccessSettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
        ]

        for value in urls {
            guard let url = URL(string: value), NSWorkspace.shared.open(url) else {
                continue
            }
            return
        }
    }

    func revealLastExport() {
        guard let result = lastExportResult else {
            return
        }

        NSWorkspace.shared.activateFileViewerSelecting([result.destinationDirectory])
    }

    func clearLastExportResult() {
        lastExportResult = nil
    }

    func clearError() {
        errorMessage = nil
        needsFullDiskAccess = false
    }

    private func resolveContactNamesForChats(promptIfNeeded: Bool) async {
        let currentChats = chats
        guard !currentChats.isEmpty else {
            return
        }

        isResolvingContacts = true
        let contactNames = await contactNameResolver.names(
            for: currentChats.flatMap(\.participantHandles),
            promptIfNeeded: promptIfNeeded
        )

        if !contactNames.isEmpty {
            chats = chats.map { $0.resolvingContactNames(contactNames) }
            previewMessages = previewMessages.map { $0.resolvingContactNames(contactNames) }
        }

        isResolvingContacts = false
    }

    private func resolveContactNamesForPreview(promptIfNeeded: Bool) async {
        let handles = previewMessages.compactMap(\.senderHandle)
        guard !handles.isEmpty else {
            return
        }

        isResolvingContacts = true
        let contactNames = await contactNameResolver.names(
            for: handles,
            promptIfNeeded: promptIfNeeded
        )

        if !contactNames.isEmpty {
            previewMessages = previewMessages.map { $0.resolvingContactNames(contactNames) }
        }

        isResolvingContacts = false
    }

    private func handle(_ error: Error) {
        errorMessage = error.localizedDescription

        if let accessError = error as? MessagesAccessError,
           accessError.requiresFullDiskAccess {
            needsFullDiskAccess = true
        } else {
            needsFullDiskAccess = false
        }
    }
}
