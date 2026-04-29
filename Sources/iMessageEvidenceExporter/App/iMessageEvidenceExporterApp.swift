import AppKit
import SwiftUI

@main
struct IMessageEvidenceExporterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = MessagesStore()

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
                .frame(minWidth: 1080, minHeight: 680)
                .task {
                    await store.loadChats()
                }
        }
        .commands {
            CommandMenu("Evidence") {
                Button("Refresh Chats") {
                    Task {
                        await store.loadChats()
                    }
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
