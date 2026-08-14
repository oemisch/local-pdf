import LocalPDFCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: CompressionStore
    @ObservedObject var installer: QuickActionInstaller

    var body: some View {
        Form {
            Section("Defaults") {
                Picker("Compression", selection: $store.preset) {
                    ForEach(CompressionPreset.allCases, id: \.self) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                Text(store.preset.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Finder and agents") {
                HStack {
                    Text("Finder Quick Action")
                    Spacer()
                    if installer.isInstalled {
                        Button("Finder Settings", action: installer.openFinderSettings)
                        Button("Remove", role: .destructive, action: installer.uninstall)
                    } else {
                        Button("Install", action: installer.install)
                    }
                }
                Text("If the action is hidden, open Finder Settings and switch on “Compress PDF Locally” under Extensions → Finder.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                LabeledContent("CLI path") {
                    Text(installer.helperURL.path)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
            }

            Section {
                Text("Balanced and High Quality preserve searchable text and document structure where PDFKit supports it. Smallest rasterizes pages. Rewriting a digitally signed PDF can invalidate its signature.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding(12)
        .frame(width: 520, height: 360)
    }
}
