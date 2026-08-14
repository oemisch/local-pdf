import AppKit
import Foundation
import LocalPDFCore

@MainActor
final class CompressionStore: ObservableObject {
    @Published var preset: CompressionPreset {
        didSet { try? LocalPDFConfiguration.saveDefaultPreset(preset) }
    }
    @Published private(set) var isCompressing = false
    @Published private(set) var currentFileName: String?
    @Published private(set) var results: [CompressionResult] = []
    @Published private(set) var failures: [CompressionFailure] = []

    private var compressionTask: Task<Void, Never>?

    init() {
        preset = LocalPDFConfiguration.loadDefaultPreset()
    }

    func compress(urls: [URL]) {
        let pdfs = urls.filter { $0.pathExtension.caseInsensitiveCompare("pdf") == .orderedSame }
        guard !pdfs.isEmpty, !isCompressing else { return }

        results = []
        failures = []
        isCompressing = true
        let selectedPreset = preset

        compressionTask = Task {
            for inputURL in pdfs {
                guard !Task.isCancelled else { break }
                currentFileName = inputURL.lastPathComponent

                do {
                    let result = try await Task.detached(priority: .userInitiated) {
                        try PDFCompressor.compress(
                            inputURL: inputURL,
                            preset: selectedPreset,
                            isCancelled: { Task.isCancelled }
                        )
                    }.value
                    results.append(result)
                } catch {
                    failures.append(CompressionFailure(
                        inputURL: inputURL,
                        message: error.localizedDescription
                    ))
                }
            }
            currentFileName = nil
            isCompressing = false
            compressionTask = nil
        }
    }

    func cancel() {
        compressionTask?.cancel()
    }

    func reveal(_ result: CompressionResult) {
        NSWorkspace.shared.activateFileViewerSelecting([result.outputURL])
    }

    func clearResults() {
        results = []
        failures = []
    }
}
