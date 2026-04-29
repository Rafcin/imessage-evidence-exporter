import SwiftUI

struct ChatSidebarRow: View {
    let chat: ChatSummary

    var body: some View {
        HStack(spacing: 12) {
            ParticipantBubbleStack(
                participants: chat.participantDisplayNames,
                fallback: chat.title
            )
            .frame(width: 42, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(chat.title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)

                Text(chat.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(chat.messageCount.formatted())
                    .font(.caption.weight(.medium))

                Text(chat.serviceName ?? "")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
    }
}

private struct ParticipantBubbleStack: View {
    let participants: [String]
    let fallback: String

    var body: some View {
        ZStack {
            ForEach(Array(bubbles.enumerated()), id: \.offset) { index, bubble in
                ParticipantBubble(label: bubble.label, isCount: bubble.isCount)
                    .frame(width: bubbleSize, height: bubbleSize)
                    .offset(offset(for: index, count: bubbles.count))
                    .zIndex(Double(index))
            }
        }
        .accessibilityHidden(true)
    }

    private var bubbles: [AvatarBubble] {
        let labels = participants.isEmpty ? [fallback] : participants

        if labels.count > 3 {
            return [
                AvatarBubble(label: labels[0], isCount: false),
                AvatarBubble(label: labels[1], isCount: false),
                AvatarBubble(label: "+\(labels.count - 2)", isCount: true)
            ]
        }

        return labels.prefix(3).map {
            AvatarBubble(label: $0, isCount: false)
        }
    }

    private var bubbleSize: CGFloat {
        bubbles.count == 1 ? 32 : 24
    }

    private func offset(for index: Int, count: Int) -> CGSize {
        switch count {
        case 1:
            return .zero
        case 2:
            return index == 0
                ? CGSize(width: -7, height: -5)
                : CGSize(width: 7, height: 6)
        default:
            switch index {
            case 0:
                return CGSize(width: 0, height: -9)
            case 1:
                return CGSize(width: -8, height: 8)
            default:
                return CGSize(width: 8, height: 8)
            }
        }
    }
}

private struct AvatarBubble {
    let label: String
    let isCount: Bool
}

private struct ParticipantBubble: View {
    let label: String
    let isCount: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(background)

            Text(initials)
                .font(.system(size: isCount ? 9 : 10, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .overlay {
            Circle()
                .stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 1.5)
        }
        .shadow(color: .black.opacity(0.12), radius: 1, y: 0.5)
    }

    private var background: LinearGradient {
        let colors = isCount ? [Color.gray, Color.secondary] : palette[colorIndex]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var initials: String {
        if isCount {
            return label
        }

        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return "?"
        }

        let words = trimmed
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)

        let letterWords = words.filter { $0.first?.isLetter == true }
        if letterWords.count >= 2 {
            return String(letterWords[0].prefix(1) + letterWords[1].prefix(1)).uppercased()
        }

        if let first = letterWords.first {
            return String(first.prefix(2)).uppercased()
        }

        let digits = trimmed.filter(\.isNumber)
        if digits.count >= 2 {
            return String(digits.suffix(2))
        }

        return String(trimmed.prefix(1)).uppercased()
    }

    private var colorIndex: Int {
        let value = label.unicodeScalars.reduce(0) { partial, scalar in
            ((partial * 31) + Int(scalar.value)) & 0x7fffffff
        }

        return value % palette.count
    }

    private var palette: [[Color]] {
        [
            [Color(red: 0.20, green: 0.55, blue: 0.95), Color(red: 0.20, green: 0.73, blue: 0.95)],
            [Color(red: 0.18, green: 0.64, blue: 0.42), Color(red: 0.36, green: 0.78, blue: 0.45)],
            [Color(red: 0.93, green: 0.36, blue: 0.38), Color(red: 0.96, green: 0.58, blue: 0.36)],
            [Color(red: 0.55, green: 0.40, blue: 0.95), Color(red: 0.70, green: 0.45, blue: 0.90)],
            [Color(red: 0.95, green: 0.55, blue: 0.18), Color(red: 0.96, green: 0.72, blue: 0.28)],
            [Color(red: 0.14, green: 0.62, blue: 0.70), Color(red: 0.22, green: 0.78, blue: 0.76)]
        ]
    }
}
