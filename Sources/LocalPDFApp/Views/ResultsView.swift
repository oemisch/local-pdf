import LocalPDFCore
import SwiftUI

struct ResultsView: View {
    let results: [CompressionResult]
    let failures: [CompressionFailure]
    let reveal: (CompressionResult) -> Void
    let clear: () -> Void

    var body: some View {
        if !results.isEmpty || !failures.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Latest run")
                        .font(.headline)
                    Spacer()
                    Button("Clear", action: clear)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }

                ForEach(results, id: \.outputURL) { result in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(result.outputURL.lastPathComponent)
                                .lineLimit(1)
                            Text(ByteFormatting.savings(result))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Show", action: { reveal(result) })
                    }
                    .padding(10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                }

                ForEach(failures) { failure in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(failure.inputURL.lastPathComponent)
                                .lineLimit(1)
                            Text(failure.message)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }
}
