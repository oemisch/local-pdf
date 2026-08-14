import Foundation
import UniformTypeIdentifiers

struct LoadedExtensionPDF: Sendable {
    let url: URL
    let originalFilename: String
    let temporaryDirectory: URL
}

enum PDFExtensionInputError: LocalizedError {
    case missingContext
    case missingPDF
    case unavailableFile

    var errorDescription: String? {
        switch self {
        case .missingContext:
            "Files did not provide any content to Local PDF."
        case .missingPDF:
            "Select one PDF before running Compress with Local PDF."
        case .unavailableFile:
            "The selected PDF could not be copied from its file provider."
        }
    }
}

enum PDFExtensionInputLoader {
    @MainActor
    static func load(from context: NSExtensionContext?) async throws -> LoadedExtensionPDF {
        guard let context else { throw PDFExtensionInputError.missingContext }

        let providers = context.inputItems
            .compactMap { $0 as? NSExtensionItem }
            .flatMap { $0.attachments ?? [] }
        guard let provider = providers.first(where: {
            $0.hasItemConformingToTypeIdentifier(UTType.pdf.identifier)
        }) else {
            throw PDFExtensionInputError.missingPDF
        }

        let suggestedName = normalizedFilename(provider.suggestedName)
        return try await withCheckedThrowingContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: UTType.pdf.identifier) { sourceURL, error in
                do {
                    if let error { throw error }
                    guard let sourceURL else { throw PDFExtensionInputError.unavailableFile }

                    let directory = FileManager.default.temporaryDirectory
                        .appendingPathComponent("local-pdf-action-input-\(UUID().uuidString)", isDirectory: true)
                    try FileManager.default.createDirectory(
                        at: directory,
                        withIntermediateDirectories: true
                    )

                    let filename = suggestedName ?? normalizedFilename(sourceURL.lastPathComponent)
                        ?? "Document.pdf"
                    let destination = directory.appendingPathComponent(filename)
                    try FileManager.default.copyItem(at: sourceURL, to: destination)
                    continuation.resume(returning: LoadedExtensionPDF(
                        url: destination,
                        originalFilename: filename,
                        temporaryDirectory: directory
                    ))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func normalizedFilename(_ proposedName: String?) -> String? {
        guard let proposedName, !proposedName.isEmpty else { return nil }
        let leafName = URL(fileURLWithPath: proposedName).lastPathComponent
        guard !leafName.isEmpty else { return nil }
        if leafName.lowercased().hasSuffix(".pdf") { return leafName }
        return leafName + ".pdf"
    }
}
