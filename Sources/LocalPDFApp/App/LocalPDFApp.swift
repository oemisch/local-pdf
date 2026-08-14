import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSUpdateDynamicServices()
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct LocalPDFApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store: CompressionStore
    @StateObject private var installer: QuickActionInstaller

    init() {
        let installer = QuickActionInstaller()
        installer.installHelperIfAvailable()
        _installer = StateObject(wrappedValue: installer)
        _store = StateObject(wrappedValue: CompressionStore())
    }

    var body: some Scene {
        WindowGroup("Local PDF", id: "main") {
            ContentView(store: store, installer: installer)
        }
        .defaultSize(width: 640, height: 680)

        MenuBarExtra("Local PDF", systemImage: "arrow.down.doc.fill") {
            MenuBarView(store: store, installer: installer)
        }

        Settings {
            SettingsView(store: store, installer: installer)
        }

        .commands {
            CommandGroup(after: .newItem) {
                Button("Compress PDFs…") {
                    let urls = FilePanelService.choosePDFs()
                    if !urls.isEmpty { store.compress(urls: urls) }
                }
                .keyboardShortcut("o")
            }
        }
    }
}
