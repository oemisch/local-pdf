import AppKit
import LocalPDFCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var store: CompressionStore
    @ObservedObject var installer: QuickActionInstaller
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Compress PDFs…") {
            NSApp.activate(ignoringOtherApps: true)
            let urls = FilePanelService.choosePDFs()
            if !urls.isEmpty { store.compress(urls: urls) }
        }
        .keyboardShortcut("o")

        Button("Open Local PDF") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }

        Divider()

        Picker("Default Compression", selection: $store.preset) {
            ForEach(CompressionPreset.allCases, id: \.self) { preset in
                Text(preset.displayName).tag(preset)
            }
        }

        if store.isCompressing {
            Divider()
            Text("Compressing locally…")
            Button("Cancel", role: .cancel, action: store.cancel)
        } else if let result = store.results.last {
            Divider()
            Button("Show Last Compressed PDF") {
                store.reveal(result)
            }
        }

        Divider()

        Button(installer.isInstalled ? "Finder Action Installed" : "Install Finder Action") {
            if !installer.isInstalled { installer.install() }
        }
        .disabled(installer.isInstalled)

        SettingsLink {
            Text("Settings…")
        }

        Divider()

        Button("Quit Local PDF") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
