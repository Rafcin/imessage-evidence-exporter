import AppKit
import SwiftUI

struct ChatDetailView: View {
    let chat: ChatSummary
    let previewMessages: [TranscriptMessage]
    let isLoadingPreview: Bool
    let isExporting: Bool
    let isResolvingContacts: Bool
    let onExport: (URL) -> Void

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            if isLoadingPreview {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(previewMessages) { message in
                            PreviewMessageRow(message: message)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(Color(nsColor: .textBackgroundColor).opacity(0.28))
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    chooseDestination()
                } label: {
                    Label("Export Evidence Folder", systemImage: "square.and.arrow.down")
                }
                .disabled(isExporting)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(chat.title)
                        .font(.title2.weight(.semibold))
                        .lineLimit(2)

                    participantStrip
                }

                Spacer()

                if isExporting {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            if isResolvingContacts {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Matching Contacts")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 22) {
                MetricView(label: "Messages", value: chat.messageCount.formatted())
                MetricView(label: "Participants", value: chat.participantCountIncludingMe.formatted())
                MetricView(label: "Range", value: chat.dateRangeLabel)
                MetricView(label: "Service", value: chat.serviceName ?? "Unknown")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var participantStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(chat.participantDisplayLabels, id: \.self) { participant in
                    Text(participant)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.quaternary, in: Capsule())
                }
            }
        }
    }

    private func chooseDestination() {
        let panel = NSSavePanel()
        panel.title = "Export Evidence Folder"
        panel.prompt = "Export"
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = defaultExportName

        if panel.runModal() == .OK, let url = panel.url {
            onExport(url)
        }
    }

    private var defaultExportName: String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd-HHmm"
        let title = FileNameSanitizer.safeName(chat.title, fallback: "Group Chat")
        return "\(title) Evidence Export \(dateFormatter.string(from: Date()))"
    }
}

private struct MetricView: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout)
                .lineLimit(1)
        }
        .frame(minWidth: 100, alignment: .leading)
    }
}
