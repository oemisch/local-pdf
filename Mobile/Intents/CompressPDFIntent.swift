import AppIntents
import Foundation
import LocalPDFCore
import UniformTypeIdentifiers

enum IntentCompressionPreset: String, AppEnum {
    case highQuality
    case balanced
    case smallest

    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Compression Preset"
    )

    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .highQuality: "High Quality",
        .balanced: "Balanced",
        .smallest: "Smallest"
    ]

    var corePreset: CompressionPreset {
        switch self {
        case .highQuality: .highQuality
        case .balanced: .balanced
        case .smallest: .smallest
        }
    }
}

struct CompressPDFIntent: AppIntent {
    static let title: LocalizedStringResource = "Compress PDF"
    static let description = IntentDescription(
        "Creates a smaller copy of a PDF entirely on this device. The original is never overwritten."
    )
    static let openAppWhenRun = false

    @Parameter(
        title: "PDF",
        description: "The PDF to compress",
        supportedTypeIdentifiers: ["com.adobe.pdf"]
    )
    var pdf: IntentFile

    @Parameter(
        title: "Compression",
        description: "How strongly to reduce the PDF",
        default: .balanced
    )
    var preset: IntentCompressionPreset

    static var parameterSummary: some ParameterSummary {
        Summary("Compress \(\.$pdf) using \(\.$preset)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let materializedInput = try materializeInputIfNeeded()
        defer {
            if let ownedDirectory = materializedInput.ownedDirectory {
                try? FileManager.default.removeItem(at: ownedDirectory)
            }
        }

        let result = try await MobileCompressionService().compress(
            inputURL: materializedInput.url,
            originalFilename: pdf.filename,
            preset: preset.corePreset
        )

        var output = IntentFile(
            fileURL: result.outputURL,
            filename: result.outputURL.lastPathComponent,
            type: .pdf
        )
        output.removedOnCompletion = true
        return .result(value: output)
    }

    private func materializeInputIfNeeded() throws -> (
        url: URL,
        ownedDirectory: URL?
    ) {
        if let fileURL = pdf.fileURL {
            return (fileURL, nil)
        }

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("LocalPDF-Intent-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700]
        )

        let proposedName = URL(fileURLWithPath: pdf.filename).lastPathComponent
        let baseName = (proposedName as NSString).deletingPathExtension
        let fileName = (baseName.isEmpty ? "Document" : baseName) + ".pdf"
        let inputURL = directory.appendingPathComponent(fileName)

        do {
            try pdf.data.write(to: inputURL, options: .atomic)
            return (inputURL, directory)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }
}
