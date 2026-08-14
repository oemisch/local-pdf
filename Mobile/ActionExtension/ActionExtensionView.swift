import LocalPDFCore
import SwiftUI

struct ActionExtensionView: View {
    @ObservedObject var model: ActionExtensionModel
    let onExport: (URL) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "arrow.down.doc.fill")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("Compress PDF Locally")
                    .font(.title2.bold())

                phaseContent
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(24)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
            }
        }
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch model.phase {
        case .loading:
            ProgressView("Loading PDF…")
                .controlSize(.large)

        case let .ready(filename):
            Text(filename)
                .font(.headline)
                .lineLimit(2)
                .multilineTextAlignment(.center)

            Picker("Compression", selection: $model.preset) {
                ForEach(CompressionPreset.allCases, id: \.self) { preset in
                    Text(preset.displayName).tag(preset)
                }
            }
            .pickerStyle(.segmented)

            Text(model.preset.detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Compress PDF") {
                model.compress()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

        case let .compressing(filename):
            ProgressView()
                .controlSize(.large)
            Text("Compressing \(filename)…")
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            Button("Stop") {
                model.cancelCompression()
            }
            .buttonStyle(.bordered)

        case let .completed(result):
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Saved \(formattedSize(result.savedBytes))")
                .font(.headline)
            Text("\(formattedSize(result.inputBytes)) → \(formattedSize(result.outputBytes))")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
            Button("Save Compressed PDF") {
                onExport(result.outputURL)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

        case let .failed(message):
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 34))
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text("Couldn’t compress this PDF")
                .font(.headline)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private func formattedSize(_ byteCount: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
    }
}
