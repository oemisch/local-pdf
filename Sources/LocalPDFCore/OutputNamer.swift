import Darwin
import Foundation

public enum OutputNamer {
    private static let marker = " [Compressed]"

    public static func reserveSibling(for inputURL: URL) throws -> URL {
        let directory = inputURL.deletingLastPathComponent()
        let originalBase = inputURL.deletingPathExtension().lastPathComponent
        let base = originalBase.hasSuffix(marker)
            ? String(originalBase.dropLast(marker.count))
            : originalBase

        for number in 1...10_000 {
            let suffix = number == 1 ? marker : " [Compressed] \(number)"
            let candidate = directory
                .appendingPathComponent(base + suffix)
                .appendingPathExtension("pdf")

            let descriptor = candidate.withUnsafeFileSystemRepresentation { path -> Int32 in
                guard let path else { return -1 }
                return Darwin.open(path, O_CREAT | O_EXCL | O_WRONLY, S_IRUSR | S_IWUSR)
            }

            if descriptor >= 0 {
                Darwin.close(descriptor)
                return candidate
            }

            if errno != EEXIST {
                throw PDFCompressionError.outputCreationFailed(candidate)
            }
        }

        throw PDFCompressionError.outputCreationFailed(inputURL)
    }

    public static func commitTemporaryFile(_ temporaryURL: URL, siblingTo inputURL: URL) throws -> URL {
        let directory = inputURL.deletingLastPathComponent()
        let originalBase = inputURL.deletingPathExtension().lastPathComponent
        let base = originalBase.hasSuffix(marker)
            ? String(originalBase.dropLast(marker.count))
            : originalBase

        for number in 1...10_000 {
            let suffix = number == 1 ? marker : " [Compressed] \(number)"
            let candidate = directory
                .appendingPathComponent(base + suffix)
                .appendingPathExtension("pdf")

            let status = exclusiveRename(temporaryURL, to: candidate)
            if status == 0 { return candidate }
            if errno != EEXIST {
                throw PDFCompressionError.outputCreationFailed(candidate)
            }
        }

        throw PDFCompressionError.outputCreationFailed(inputURL)
    }

    public static func commitTemporaryFile(_ temporaryURL: URL, to outputURL: URL) throws -> URL {
        let outputURL = outputURL.standardizedFileURL
        let status = exclusiveRename(temporaryURL, to: outputURL)
        guard status == 0 else {
            throw PDFCompressionError.outputCreationFailed(outputURL)
        }
        return outputURL
    }

    private static func exclusiveRename(_ sourceURL: URL, to destinationURL: URL) -> Int32 {
        sourceURL.withUnsafeFileSystemRepresentation { sourcePath in
            destinationURL.withUnsafeFileSystemRepresentation { destinationPath -> Int32 in
                guard let sourcePath, let destinationPath else { return -1 }
                return Darwin.renamex_np(sourcePath, destinationPath, UInt32(RENAME_EXCL))
            }
        }
    }
}
