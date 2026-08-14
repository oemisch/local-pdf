import Combine
import Foundation
import LocalPDFCore

@MainActor
final class ActionExtensionModel: ObservableObject {
    enum Phase {
        case loading
        case ready(filename: String)
        case compressing(filename: String)
        case completed(CompressionResult)
        case failed(String)
    }

    @Published var preset: CompressionPreset = .default
    @Published private(set) var phase: Phase = .loading

    private let compressionService = MobileCompressionService()
    private var loadedPDF: LoadedExtensionPDF?
    private var result: CompressionResult?
    private var operation: Task<Void, Never>?

    func load(from context: NSExtensionContext?) {
        operation?.cancel()
        phase = .loading
        operation = Task {
            do {
                let loadedPDF = try await PDFExtensionInputLoader.load(from: context)
                guard !Task.isCancelled else {
                    try? FileManager.default.removeItem(at: loadedPDF.temporaryDirectory)
                    return
                }
                self.loadedPDF = loadedPDF
                phase = .ready(filename: loadedPDF.originalFilename)
            } catch is CancellationError {
                // Cancellation is handled by the containing view controller.
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    func compress() {
        guard let loadedPDF else { return }
        operation?.cancel()
        phase = .compressing(filename: loadedPDF.originalFilename)
        let selectedPreset = preset

        operation = Task {
            do {
                let result = try await compressionService.compress(
                    inputURL: loadedPDF.url,
                    originalFilename: loadedPDF.originalFilename,
                    preset: selectedPreset
                )
                guard !Task.isCancelled else {
                    compressionService.removeStagedFiles(for: result)
                    return
                }
                self.result = result
                phase = .completed(result)
            } catch is CancellationError {
                phase = .ready(filename: loadedPDF.originalFilename)
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    func cancelCompression() {
        operation?.cancel()
        if let loadedPDF {
            phase = .ready(filename: loadedPDF.originalFilename)
        }
    }

    func cleanUp() {
        operation?.cancel()
        operation = nil
        if let result {
            compressionService.removeStagedFiles(for: result)
        }
        if let loadedPDF {
            try? FileManager.default.removeItem(at: loadedPDF.temporaryDirectory)
        }
        result = nil
        loadedPDF = nil
    }
}
