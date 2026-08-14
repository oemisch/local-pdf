import SwiftUI
import UniformTypeIdentifiers

struct DropZoneView: View {
    let isCompressing: Bool
    let currentFileName: String?
    let chooseFiles: () -> Void
    let handleDrop: ([URL]) -> Void
    let cancel: () -> Void

    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: isCompressing ? "arrow.down.doc.fill" : "doc.badge.arrow.up")
                .font(.system(size: 38, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.teal)

            if isCompressing {
                Text("Compressing locally…")
                    .font(.title3.weight(.semibold))
                Text(currentFileName ?? "Preparing PDF")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                ProgressView()
                    .controlSize(.small)
                Button("Cancel", role: .cancel, action: cancel)
            } else {
                Text("Drop PDFs here")
                    .font(.title3.weight(.semibold))
                Text("Nothing is uploaded. Your original files stay untouched.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Choose PDFs…", action: chooseFiles)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 205)
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isTargeted ? Color.teal.opacity(0.12) : Color.secondary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    isTargeted ? Color.teal : Color.secondary.opacity(0.28),
                    style: StrokeStyle(lineWidth: isTargeted ? 2 : 1, dash: [7, 5])
                )
        )
        .dropDestination(for: URL.self) { urls, _ in
            handleDrop(urls)
            return urls.contains { $0.pathExtension.caseInsensitiveCompare("pdf") == .orderedSame }
        } isTargeted: { targeted in
            isTargeted = targeted
        }
        .animation(.easeOut(duration: 0.15), value: isTargeted)
    }
}
