import SwiftUI

struct PermissionView: View {
    let message: String
    let needsFullDiskAccess: Bool
    let openSettings: () -> Void
    let refresh: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: needsFullDiskAccess ? "lock.shield" : "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(needsFullDiskAccess ? .orange : .secondary)

            Text(message)
                .font(.callout)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 460)

            HStack {
                if needsFullDiskAccess {
                    Button {
                        openSettings()
                    } label: {
                        Label("Full Disk Access", systemImage: "gearshape")
                    }
                }

                Button {
                    refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
