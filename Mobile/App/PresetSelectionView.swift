import LocalPDFCore
import SwiftUI

struct PresetSelectionView: View {
    @Binding var selection: CompressionPreset
    let isEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Compression")
                .font(.headline)

            Picker("Compression preset", selection: $selection) {
                ForEach(CompressionPreset.allCases, id: \.self) { preset in
                    Text(shortName(for: preset)).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .disabled(!isEnabled)
            .accessibilityIdentifier("mobile.presetPicker")

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: iconName(for: selection))
                    .foregroundStyle(.blue)
                    .accessibilityHidden(true)
                Text(selection.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .animation(.default, value: selection)
        }
    }

    private func shortName(for preset: CompressionPreset) -> String {
        switch preset {
        case .highQuality: "Quality"
        case .balanced: "Balanced"
        case .smallest: "Smallest"
        }
    }

    private func iconName(for preset: CompressionPreset) -> String {
        switch preset {
        case .highQuality: "doc.text.magnifyingglass"
        case .balanced: "checkmark.circle"
        case .smallest: "arrow.down.right.and.arrow.up.left"
        }
    }
}

#Preview {
    @Previewable @State var preset = CompressionPreset.balanced
    PresetSelectionView(selection: $preset, isEnabled: true)
        .padding()
}
