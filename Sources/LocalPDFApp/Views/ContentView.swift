import AppKit
import LocalPDFCore
import SwiftUI

struct ContentView: View {
    @ObservedObject var store: CompressionStore
    @ObservedObject var installer: QuickActionInstaller

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                PresetPicker(selection: $store.preset)

                if store.preset.flattensDocument {
                    Label(
                        "Smallest flattens pages and can remove OCR, links, forms, and signatures. Keep the original for reference.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(10)
                    .background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                }

                DropZoneView(
                    isCompressing: store.isCompressing,
                    currentFileName: store.currentFileName,
                    chooseFiles: chooseFiles,
                    handleDrop: store.compress,
                    cancel: store.cancel
                )

                QuickActionCard(installer: installer)

                ResultsView(
                    results: store.results,
                    failures: store.failures,
                    reveal: store.reveal,
                    clear: store.clearResults
                )
            }
            .padding(26)
        }
        .frame(minWidth: 600, idealWidth: 640, minHeight: 560, idealHeight: 680)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Local PDF")
                    .font(.largeTitle.weight(.bold))
                Label("Offline by design", systemImage: "lock.fill")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.teal)
            }
            Spacer()
        }
    }

    private func chooseFiles() {
        let urls = FilePanelService.choosePDFs()
        if !urls.isEmpty { store.compress(urls: urls) }
    }
}
