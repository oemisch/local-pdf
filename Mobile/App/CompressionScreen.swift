import LocalPDFCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct CompressionScreen: View {
    @State private var model: CompressionScreenModel
    @State private var isImporting = false
    @State private var exportRequest: ExportRequest?

    init(model: CompressionScreenModel = CompressionScreenModel()) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    hero
                    privacyCard
                    fileCard

                    if model.selectedPDF != nil {
                        PresetSelectionView(
                            selection: $model.preset,
                            isEnabled: !model.isCompressing
                        )
                        .padding(.horizontal, 4)
                    }

                    if model.selectedPDF != nil || isShowingImportError {
                        phaseContent
                    }

                    disclosure
                }
                .frame(maxWidth: 640)
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Local PDF")
            .navigationBarTitleDisplayMode(.inline)
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case let .success(urls):
                if let url = urls.first { model.selectPDF(url) }
            case let .failure(error):
                model.reportImportFailure(error)
            }
        }
        .sheet(item: $exportRequest) { request in
            SystemDocumentExporter(fileURL: request.fileURL) { destinationURL in
                exportRequest = nil
                model.markExported(to: destinationURL)
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 10) {
            Image(systemName: "arrow.down.doc.fill")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 88, height: 88)
                .background(.blue.gradient, in: RoundedRectangle(cornerRadius: 24))
                .accessibilityHidden(true)

            Text("Make scanned PDFs smaller")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text("Choose a PDF, keep the recommended preset, and save a separate compressed copy.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private var privacyCard: some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text("Private and offline")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text("Compression runs on this iPhone. Local PDF never sends your file to a server or requires an account.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "lock.shield.fill")
                .font(.title2)
                .foregroundStyle(.green)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("mobile.privacyMessage")
    }

    private var fileCard: some View {
        VStack(spacing: 14) {
            if let selectedPDF = model.selectedPDF {
                HStack(spacing: 12) {
                    Image(systemName: "doc.richtext.fill")
                        .font(.title2)
                        .foregroundStyle(.red)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(selectedPDF.displayName)
                            .font(.headline)
                            .lineLimit(2)
                        if let byteCount = selectedPDF.byteCount {
                            Text(ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()
                }

                Button("Choose a Different PDF") {
                    isImporting = true
                }
                .buttonStyle(.bordered)
                .disabled(model.isCompressing)
                .accessibilityIdentifier("mobile.chooseDifferentPDFButton")
            } else {
                Image(systemName: "doc.badge.plus")
                    .font(.system(size: 34))
                    .foregroundStyle(.blue)
                    .accessibilityHidden(true)
                Text("Choose a PDF from Files")
                    .font(.headline)
                Text("The original will never be overwritten.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button("Choose PDF") {
                    isImporting = true
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("mobile.importPDFButton")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch model.phase {
        case .idle:
            Button {
                Task { await model.compressSelectedPDF() }
            } label: {
                Label("Compress PDF", systemImage: "arrow.down.doc")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("mobile.compressButton")

        case let .compressing(fileName, completedPages, totalPages):
            VStack(spacing: 12) {
                if totalPages > 0 {
                    ProgressView(value: Double(completedPages), total: Double(totalPages))
                    Text("Page \(completedPages) of \(totalPages)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView()
                }
                Text("Compressing \(fileName)…")
                    .font(.headline)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(.background, in: RoundedRectangle(cornerRadius: 18))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("mobile.compressionProgress")

        case let .success(result):
            successCard(result)

        case let .error(message):
            errorCard(message)
        }
    }

    private func successCard(_ result: CompressionResult) -> some View {
        VStack(spacing: 14) {
            Label("Compressed successfully", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(.green)

            Text(
                "\(formattedBytes(result.inputBytes)) → \(formattedBytes(result.outputBytes))"
            )
            .font(.title3.monospacedDigit().bold())

            Text("Saved \(formattedPercent(result)) across \(result.pageCount) \(result.pageCount == 1 ? "page" : "pages").")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                exportRequest = ExportRequest(fileURL: result.outputURL)
            } label: {
                Label("Save Compressed PDF", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("mobile.exportButton")

            if let notice = model.exportNotice {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button("Compress Another PDF") {
                model.beginAgain()
            }
            .accessibilityIdentifier("mobile.resetButton")
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mobile.successSummary")
    }

    private func errorCard(_ message: String) -> some View {
        VStack(spacing: 12) {
            Label("Couldn’t compress this PDF", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(model.selectedPDF == nil ? "Choose PDF Again" : "Try Again") {
                if model.selectedPDF == nil {
                    isImporting = true
                } else {
                    Task { await model.compressSelectedPDF() }
                }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("mobile.retryButton")
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mobile.errorMessage")
    }

    private var disclosure: some View {
        Text("Smallest creates image-only pages. Rewriting a signed PDF can invalidate its digital signature.")
            .font(.caption)
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .padding(.horizontal)
    }

    private var isShowingImportError: Bool {
        if case .error = model.phase { return true }
        return false
    }

    private func formattedBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func formattedPercent(_ result: CompressionResult) -> String {
        let fraction = result.inputBytes > 0
            ? Double(result.savedBytes) / Double(result.inputBytes)
            : 0
        return fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}

#Preview("Idle") {
    CompressionScreen(
        model: .preview(phase: .idle, selected: false)
    )
}

#Preview("Compressing") {
    CompressionScreen(
        model: .preview(
            phase: .compressing(
                fileName: "Camera Scan.pdf",
                completedPages: 4,
                totalPages: 12
            )
        )
    )
}

#Preview("Success") {
    CompressionScreen(
        model: .preview(phase: .success(CompressionScreenModel.previewResult))
    )
}

#Preview("Error") {
    CompressionScreen(
        model: .preview(
            phase: .error(message: "This PDF is password protected.")
        )
    )
}
