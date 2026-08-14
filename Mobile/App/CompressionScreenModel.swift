import Foundation
import LocalPDFCore
import Observation

@MainActor
@Observable
final class CompressionScreenModel {
    struct SelectedPDF: Equatable, Sendable {
        let url: URL
        let displayName: String
        let byteCount: Int64?
    }

    enum Phase: Equatable, Sendable {
        case idle
        case compressing(fileName: String, completedPages: Int, totalPages: Int)
        case success(CompressionResult)
        case error(message: String)
    }

    var selectedPDF: SelectedPDF?
    var preset: CompressionPreset
    private(set) var phase: Phase
    private(set) var exportNotice: String?

    @ObservationIgnored
    private let service: MobileCompressionService

    init(
        service: MobileCompressionService = MobileCompressionService(),
        selectedPDF: SelectedPDF? = nil,
        preset: CompressionPreset = .default,
        phase: Phase = .idle
    ) {
        self.service = service
        self.selectedPDF = selectedPDF
        self.preset = preset
        self.phase = phase
    }

    var isCompressing: Bool {
        if case .compressing = phase { return true }
        return false
    }

    var successfulResult: CompressionResult? {
        if case let .success(result) = phase { return result }
        return nil
    }

    func selectPDF(_ url: URL) {
        discardCurrentOutput()
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        selectedPDF = SelectedPDF(
            url: url,
            displayName: url.lastPathComponent,
            byteCount: values?.fileSize.map(Int64.init)
        )
        phase = .idle
        exportNotice = nil
    }

    func reportImportFailure(_ error: Error) {
        phase = .error(message: error.localizedDescription)
    }

    func compressSelectedPDF() async {
        guard let selectedPDF, !isCompressing else { return }

        phase = .compressing(
            fileName: selectedPDF.displayName,
            completedPages: 0,
            totalPages: 0
        )
        exportNotice = nil

        do {
            let result = try await service.compress(
                inputURL: selectedPDF.url,
                originalFilename: selectedPDF.displayName,
                preset: preset
            ) { [weak self] completedPages, totalPages in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.phase = .compressing(
                        fileName: selectedPDF.displayName,
                        completedPages: completedPages,
                        totalPages: totalPages
                    )
                }
            }
            phase = .success(result)
        } catch is CancellationError {
            phase = .idle
        } catch {
            phase = .error(message: error.localizedDescription)
        }
    }

    func markExported(to destinationURL: URL?) {
        if let destinationURL {
            exportNotice = "Saved as \(destinationURL.lastPathComponent)"
        } else {
            exportNotice = "The compressed PDF is ready whenever you are."
        }
    }

    func beginAgain() {
        discardCurrentOutput()
        selectedPDF = nil
        phase = .idle
        exportNotice = nil
    }

    private func discardCurrentOutput() {
        if case let .success(result) = phase {
            service.removeStagedFiles(for: result)
        }
    }
}

extension CompressionScreenModel {
    static func preview(
        phase: Phase,
        selected: Bool = true
    ) -> CompressionScreenModel {
        let inputURL = URL(fileURLWithPath: "/tmp/Camera Scan.pdf")
        return CompressionScreenModel(
            selectedPDF: selected
                ? SelectedPDF(
                    url: inputURL,
                    displayName: "Camera Scan.pdf",
                    byteCount: 18_700_000
                )
                : nil,
            phase: phase
        )
    }

    static var previewResult: CompressionResult {
        CompressionResult(
            inputURL: URL(fileURLWithPath: "/tmp/Camera Scan.pdf"),
            outputURL: URL(fileURLWithPath: "/tmp/Camera Scan [Compressed].pdf"),
            inputBytes: 18_700_000,
            outputBytes: 4_200_000,
            pageCount: 12,
            preset: .balanced
        )
    }
}
