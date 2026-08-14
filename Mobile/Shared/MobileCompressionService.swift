import Foundation
import LocalPDFCore

/// Bridges security-scoped mobile inputs to LocalPDFCore without ever writing
/// beside, replacing, or otherwise mutating the user's original document.
public struct MobileCompressionService: Sendable {
    public typealias ProgressHandler = @Sendable (_ completedPages: Int, _ totalPages: Int) -> Void

    public init() {}

    public func compress(
        inputURL: URL,
        originalFilename: String? = nil,
        preset: CompressionPreset = .default,
        progress: ProgressHandler? = nil
    ) async throws -> CompressionResult {
        let compressionTask = Task.detached(priority: .userInitiated) {
            let fileManager = FileManager.default
            let rootURL = Self.stagingRootURL(fileManager: fileManager)
            try fileManager.createDirectory(
                at: rootURL,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            Self.removeStaleDirectories(in: rootURL, fileManager: fileManager)

            let stagingDirectory = rootURL
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try fileManager.createDirectory(
                at: stagingDirectory,
                withIntermediateDirectories: false,
                attributes: [.posixPermissions: 0o700]
            )

            do {
                let stagedInputURL = stagingDirectory.appendingPathComponent(
                    Self.safePDFName(
                        originalFilename ?? inputURL.lastPathComponent,
                        fallback: "Document.pdf"
                    ),
                    isDirectory: false
                )

                let accessedSecurityScope = inputURL.startAccessingSecurityScopedResource()
                defer {
                    if accessedSecurityScope {
                        inputURL.stopAccessingSecurityScopedResource()
                    }
                }

                try Self.copyCoordinated(
                    from: inputURL,
                    to: stagedInputURL,
                    fileManager: fileManager
                )

                return try PDFCompressor.compress(
                    inputURL: stagedInputURL,
                    preset: preset,
                    progress: progress,
                    isCancelled: { Task.isCancelled }
                )
            } catch {
                try? fileManager.removeItem(at: stagingDirectory)
                throw error
            }
        }

        return try await withTaskCancellationHandler {
            try await compressionTask.value
        } onCancel: {
            compressionTask.cancel()
        }
    }

    /// Removes only the UUID-scoped staging directory created by this service.
    public func removeStagedFiles(for result: CompressionResult) {
        let fileManager = FileManager.default
        let rootURL = Self.stagingRootURL(fileManager: fileManager).standardizedFileURL
        let resultDirectory = result.outputURL
            .deletingLastPathComponent()
            .standardizedFileURL

        guard resultDirectory.deletingLastPathComponent() == rootURL else { return }
        try? fileManager.removeItem(at: resultDirectory)
    }

    private static func stagingRootURL(fileManager: FileManager) -> URL {
        fileManager.temporaryDirectory
            .appendingPathComponent("LocalPDF-Mobile", isDirectory: true)
    }

    private static func safePDFName(_ proposedName: String, fallback: String) -> String {
        let leafName = URL(fileURLWithPath: proposedName).lastPathComponent
        let withoutExtension = (leafName as NSString).deletingPathExtension
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let safeBase = withoutExtension.isEmpty
            ? (fallback as NSString).deletingPathExtension
            : withoutExtension
        return safeBase + ".pdf"
    }

    private static func copyCoordinated(
        from sourceURL: URL,
        to destinationURL: URL,
        fileManager: FileManager
    ) throws {
        let coordinator = NSFileCoordinator()
        var coordinationError: NSError?
        var copyError: Error?

        coordinator.coordinate(
            readingItemAt: sourceURL,
            options: [],
            error: &coordinationError
        ) { coordinatedURL in
            do {
                try fileManager.copyItem(at: coordinatedURL, to: destinationURL)
            } catch {
                copyError = error
            }
        }

        if let copyError { throw copyError }
        if let coordinationError { throw coordinationError }
    }

    private static func removeStaleDirectories(
        in rootURL: URL,
        fileManager: FileManager
    ) {
        let expirationDate = Date().addingTimeInterval(-24 * 60 * 60)
        guard let directories = try? fileManager.contentsOfDirectory(
            at: rootURL,
            includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        for directory in directories {
            guard
                let values = try? directory.resourceValues(
                    forKeys: [.contentModificationDateKey, .isDirectoryKey]
                ),
                values.isDirectory == true,
                let modifiedAt = values.contentModificationDate,
                modifiedAt < expirationDate
            else { continue }

            try? fileManager.removeItem(at: directory)
        }
    }
}
