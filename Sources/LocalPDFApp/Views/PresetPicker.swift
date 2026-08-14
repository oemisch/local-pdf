import LocalPDFCore
import SwiftUI

struct PresetPicker: View {
    @Binding var selection: CompressionPreset

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Compression")
                .font(.headline)

            Picker("Compression", selection: $selection) {
                ForEach(CompressionPreset.allCases, id: \.self) { preset in
                    Text(preset.displayName).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: 6) {
                Image(systemName: selection.flattensDocument ? "doc.fill" : "text.magnifyingglass")
                Text(selection.detail)
                Spacer()
                if selection == .balanced {
                    Text("Recommended")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.teal.opacity(0.14), in: Capsule())
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
