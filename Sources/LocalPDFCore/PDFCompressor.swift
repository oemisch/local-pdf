import CoreGraphics
import Darwin
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

public enum PDFCompressor {
    public typealias ProgressHandler = @Sendable (_ completedPages: Int, _ totalPages: Int) -> Void
    public typealias CancellationCheck = @Sendable () -> Bool

    static let maximumRasterDimension = 10_000
    static let maximumRasterPixelCount = 8_000_000

    public static func compress(
        inputURL: URL,
        outputURL requestedOutputURL: URL? = nil,
        preset: CompressionPreset = .default,
        progress: ProgressHandler? = nil,
        isCancelled: CancellationCheck = { false }
    ) throws -> CompressionResult {
        let inputURL = inputURL.standardizedFileURL
        let requestedOutputURL = requestedOutputURL?.standardizedFileURL
        let fileManager = FileManager.default

        guard fileManager.fileExists(atPath: inputURL.path) else {
            throw PDFCompressionError.inputNotFound(inputURL)
        }
        guard inputURL.pathExtension.caseInsensitiveCompare("pdf") == .orderedSame else {
            throw PDFCompressionError.inputIsNotPDF(inputURL)
        }
        guard let document = PDFDocument(url: inputURL) else {
            throw PDFCompressionError.unreadablePDF(inputURL)
        }
        if document.isEncrypted && document.isLocked {
            throw PDFCompressionError.passwordProtected(inputURL)
        }
        guard document.pageCount > 0 else {
            throw PDFCompressionError.emptyDocument(inputURL)
        }
        if requestedOutputURL == inputURL {
            throw PDFCompressionError.outputCreationFailed(inputURL)
        }

        let inputBytes = try fileSize(at: inputURL)
        let outputDirectory = requestedOutputURL?.deletingLastPathComponent()
            ?? inputURL.deletingLastPathComponent()
        let temporaryURL = outputDirectory
            .appendingPathComponent(".local-pdf-\(UUID().uuidString).pdf")
        defer { try? fileManager.removeItem(at: temporaryURL) }

        if preset.flattensDocument {
            try writeRasterized(
                document: document,
                to: temporaryURL,
                sourceName: inputURL.deletingPathExtension().lastPathComponent,
                preset: preset,
                progress: progress,
                isCancelled: isCancelled
            )
        } else {
            if isCancelled() { throw PDFCompressionError.cancelled }
            try writePreservingStructure(document: document, to: temporaryURL, preset: preset)
            progress?(document.pageCount, document.pageCount)
            if isCancelled() { throw PDFCompressionError.cancelled }
        }

        let attemptedBytes = try fileSize(at: temporaryURL)
        guard attemptedBytes < inputBytes else {
            throw PDFCompressionError.notSmaller(
                originalBytes: inputBytes,
                attemptedBytes: attemptedBytes
            )
        }

        #if os(macOS)
        try preservePOSIXPermissions(from: inputURL, to: temporaryURL)
        #endif
        synchronizeFile(at: temporaryURL)
        let outputURL: URL
        if let requestedOutputURL {
            outputURL = try OutputNamer.commitTemporaryFile(temporaryURL, to: requestedOutputURL)
        } else {
            outputURL = try OutputNamer.commitTemporaryFile(temporaryURL, siblingTo: inputURL)
        }

        return CompressionResult(
            inputURL: inputURL,
            outputURL: outputURL,
            inputBytes: inputBytes,
            outputBytes: attemptedBytes,
            pageCount: document.pageCount,
            preset: preset
        )
    }

    private struct RenderedPage {
        let image: CGImage
        let pointSize: CGSize
    }

    private static func writePreservingStructure(
        document: PDFDocument,
        to outputURL: URL,
        preset: CompressionPreset
    ) throws {
        var options: [PDFDocumentWriteOption: Any] = [
            .saveImagesAsJPEGOption: true
        ]
        if preset == .balanced {
            options[.optimizeImagesForScreenOption] = true
        }
        guard document.write(to: outputURL, withOptions: options) else {
            throw PDFCompressionError.outputCreationFailed(outputURL)
        }
    }

    private static func writeRasterized(
        document: PDFDocument,
        to outputURL: URL,
        sourceName: String,
        preset: CompressionPreset,
        progress: ProgressHandler?,
        isCancelled: CancellationCheck
    ) throws {
        let metadata = [
            kCGPDFContextCreator: "Local PDF",
            kCGPDFContextTitle: sourceName
        ] as CFDictionary
        guard let outputContext = CGContext(outputURL as CFURL, mediaBox: nil, metadata) else {
            throw PDFCompressionError.outputCreationFailed(outputURL)
        }

        for pageIndex in 0..<document.pageCount {
            if isCancelled() {
                outputContext.closePDF()
                throw PDFCompressionError.cancelled
            }

            try autoreleasepool {
                guard let page = document.page(at: pageIndex) else {
                    throw PDFCompressionError.pageRenderFailed(page: pageIndex + 1)
                }
                let rendered = try render(page: page, preset: preset, pageNumber: pageIndex + 1)
                let pageRect = CGRect(origin: .zero, size: rendered.pointSize)
                outputContext.beginPDFPage([
                    kCGPDFContextMediaBox: rectData(pageRect)
                ] as CFDictionary)
                outputContext.interpolationQuality = .high
                outputContext.draw(rendered.image, in: pageRect)
                outputContext.endPDFPage()
            }
            progress?(pageIndex + 1, document.pageCount)
        }
        outputContext.closePDF()
    }

    private static func render(
        page: PDFPage,
        preset: CompressionPreset,
        pageNumber: Int
    ) throws -> RenderedPage {
        var bounds = page.bounds(for: .cropBox).standardized
        if bounds.isEmpty || bounds.width <= 0 || bounds.height <= 0 {
            bounds = page.bounds(for: .mediaBox).standardized
        }
        guard bounds.width > 0, bounds.height > 0 else {
            throw PDFCompressionError.pageRenderFailed(page: pageNumber)
        }

        let normalizedRotation = ((page.rotation % 360) + 360) % 360
        let pointSize = (normalizedRotation == 90 || normalizedRotation == 270)
            ? CGSize(width: bounds.height, height: bounds.width)
            : bounds.size
        let pixelSize = rasterPixelSize(for: pointSize, dotsPerInch: preset.dotsPerInch)
        let pixelWidth = pixelSize.width
        let pixelHeight = pixelSize.height

        guard
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
            let bitmap = CGContext(
                data: nil,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
                    | CGBitmapInfo.byteOrder32Big.rawValue
            )
        else {
            throw PDFCompressionError.pageRenderFailed(page: pageNumber)
        }

        bitmap.setFillColor(CGColor(gray: 1, alpha: 1))
        bitmap.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
        bitmap.interpolationQuality = .high
        bitmap.setShouldAntialias(true)
        bitmap.scaleBy(
            x: CGFloat(pixelWidth) / pointSize.width,
            y: CGFloat(pixelHeight) / pointSize.height
        )
        page.displaysAnnotations = true
        page.draw(with: .cropBox, to: bitmap)

        guard let rasterImage = bitmap.makeImage() else {
            throw PDFCompressionError.pageRenderFailed(page: pageNumber)
        }

        let jpegData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            jpegData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw PDFCompressionError.jpegEncodingFailed(page: pageNumber)
        }
        CGImageDestinationAddImage(
            destination,
            rasterImage,
            [kCGImageDestinationLossyCompressionQuality: preset.jpegQuality] as CFDictionary
        )
        guard CGImageDestinationFinalize(destination) else {
            throw PDFCompressionError.jpegEncodingFailed(page: pageNumber)
        }
        guard
            let source = CGImageSourceCreateWithData(jpegData as CFData, nil),
            let jpegBackedImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            throw PDFCompressionError.jpegEncodingFailed(page: pageNumber)
        }

        return RenderedPage(image: jpegBackedImage, pointSize: pointSize)
    }

    static func rasterPixelSize(for pointSize: CGSize, dotsPerInch: CGFloat) -> (width: Int, height: Int) {
        let requestedScale = max(0, dotsPerInch / 72)
        let dimensionScale = CGFloat(maximumRasterDimension) / max(pointSize.width, pointSize.height)
        let pixelScale = sqrt(CGFloat(maximumRasterPixelCount) / (pointSize.width * pointSize.height))
        let cappedScale = min(requestedScale, dimensionScale, pixelScale)

        return (
            width: max(1, Int(floor(pointSize.width * cappedScale))),
            height: max(1, Int(floor(pointSize.height * cappedScale)))
        )
    }

    private static func fileSize(at url: URL) throws -> Int64 {
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        guard let size = values.fileSize else {
            throw PDFCompressionError.outputCreationFailed(url)
        }
        return Int64(size)
    }

    #if os(macOS)
    private static func preservePOSIXPermissions(from inputURL: URL, to outputURL: URL) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: inputURL.path)
        guard let permissions = attributes[.posixPermissions] else { return }
        try FileManager.default.setAttributes(
            [.posixPermissions: permissions],
            ofItemAtPath: outputURL.path
        )
    }
    #endif

    private static func synchronizeFile(at url: URL) {
        let descriptor = url.withUnsafeFileSystemRepresentation { path -> Int32 in
            guard let path else { return -1 }
            return Darwin.open(path, O_RDONLY)
        }
        guard descriptor >= 0 else { return }
        _ = Darwin.fsync(descriptor)
        Darwin.close(descriptor)
    }

    private static func rectData(_ rect: CGRect) -> NSData {
        var rect = rect
        return NSData(bytes: &rect, length: MemoryLayout<CGRect>.size)
    }
}
