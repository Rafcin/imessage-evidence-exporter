import SwiftUI

struct PreviewMessageRow: View {
    let message: TranscriptMessage

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(message.senderDisplayName)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)

                if let handle = message.senderHandle, handle != message.senderDisplayName {
                    Text(handle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(message.direction.rawValue)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())

                Spacer()

                Text(timestampLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(message.text)
                .font(.system(size: 13.5))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(2)

            if !message.attachments.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "paperclip")
                    Text(message.attachments.map(\.displayName).joined(separator: ", "))
                        .lineLimit(2)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }

    private var timestampLabel: String {
        guard let timestamp = message.timestamp else {
            return "No timestamp"
        }

        return EvidenceDateFormatter.fullDate.string(from: timestamp)
    }
}
