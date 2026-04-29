import SwiftUI

struct ContentView: View {
    @ObservedObject var store: MessagesStore

    @State private var selectedChatID: ChatSummary.ID?
    @State private var searchText = ""

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .alert("Export Complete", isPresented: exportCompleteBinding) {
            Button("Reveal in Finder") {
                store.revealLastExport()
                store.clearLastExportResult()
            }
            Button("OK", role: .cancel) {}
        } message: {
            if let result = store.lastExportResult {
                Text("\(result.messageCount.formatted()) messages exported. \(result.attachmentCopyFailures.formatted()) attachment copy failures.")
            }
        }
        .alert("Error", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) {
                store.clearError()
            }
        } message: {
            Text(store.errorMessage ?? "")
        }
        .onChange(of: selectedChatID) { _, newValue in
            Task {
                await store.loadPreview(for: newValue)
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            if store.isLoadingChats {
                VStack(spacing: 8) {
                    ProgressView()
                    Text(store.loadingStatus ?? "Loading")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }

            if store.errorMessage != nil, store.chats.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: store.needsFullDiskAccess ? "lock.shield" : "exclamationmark.triangle")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text(store.needsFullDiskAccess ? "Messages Locked" : "No Chats")
                        .font(.callout.weight(.medium))
                    Button {
                        Task {
                            await store.loadChats()
                        }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $selectedChatID) {
                    ForEach(filteredChats) { chat in
                        ChatSidebarRow(chat: chat)
                            .tag(chat.id)
                    }
                }
                .listStyle(.sidebar)
                .searchable(text: $searchText, placement: .sidebar)
            }
        }
        .navigationTitle("Group Chats")
        .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 430)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    Task {
                        await store.loadChats()
                    }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
        }
        .onChange(of: store.chats) { _, chats in
            if selectedChatID == nil || !chats.contains(where: { $0.id == selectedChatID }) {
                selectedChatID = chats.first?.id
                Task {
                    await store.loadPreview(for: selectedChatID)
                }
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let error = store.errorMessage, store.chats.isEmpty {
            PermissionView(
                message: error,
                needsFullDiskAccess: store.needsFullDiskAccess,
                openSettings: store.openFullDiskAccessSettings,
                refresh: {
                    Task {
                        await store.loadChats()
                    }
                }
            )
        } else if let selectedChat {
            ChatDetailView(
                chat: selectedChat,
                previewMessages: store.previewMessages,
                isLoadingPreview: store.isLoadingPreview,
                isExporting: store.isExporting,
                isResolvingContacts: store.isResolvingContacts,
                onExport: { url in
                    Task {
                        await store.export(chat: selectedChat, to: url)
                    }
                }
            )
        } else if store.isLoadingChats {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView(
                "No Chat Selected",
                systemImage: "message",
                description: Text("Select a group chat from the sidebar.")
            )
        }
    }

    private var selectedChat: ChatSummary? {
        guard let selectedChatID else {
            return nil
        }

        return store.chats.first { $0.id == selectedChatID }
    }

    private var filteredChats: [ChatSummary] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return store.chats
        }

        return store.chats.filter { chat in
            chat.title.localizedCaseInsensitiveContains(query)
                || chat.subtitle.localizedCaseInsensitiveContains(query)
                || chat.participantHandles.contains { $0.localizedCaseInsensitiveContains(query) }
                || chat.participantDisplayLabels.contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    private var exportCompleteBinding: Binding<Bool> {
        Binding(
            get: { store.lastExportResult != nil },
            set: { isPresented in
                if !isPresented {
                    store.clearLastExportResult()
                }
            }
        )
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil && !store.chats.isEmpty },
            set: { isPresented in
                if !isPresented {
                    store.clearError()
                }
            }
        )
    }
}
