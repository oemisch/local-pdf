import CoreGraphics
import CoreText
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers
import XCTest
@testable import LocalPDFCore

final class LocalPDFCoreTests: XCTestCase {
    private var temporaryDirectory: URL!

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("LocalPDFTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let temporaryDirectory {
            try? FileManager.default.removeItem(at: temporaryDirectory)
        }
    }

    func testDefaultPresetIsBalanced() {
        XCTAssertEqual(CompressionPreset.default, .balanced)
        XCTAssertFalse(CompressionPreset.balanced.flattensDocument)
        XCTAssertTrue(CompressionPreset.smallest.flattensDocument)
    }

    func testPresetParametersAreOrdered() {
        XCTAssertLessThan(CompressionPreset.smallest.dotsPerInch, CompressionPreset.balanced.dotsPerInch)
        XCTAssertLessThan(CompressionPreset.balanced.dotsPerInch, CompressionPreset.highQuality.dotsPerInch)
        XCTAssertLessThan(CompressionPreset.smallest.jpegQuality, CompressionPreset.balanced.jpegQuality)
        XCTAssertLessThan(CompressionPreset.balanced.jpegQuality, CompressionPreset.highQuality.jpegQuality)
    }

    func testOutputNamingIsCollisionSafeAndDoesNotDuplicateMarker() throws {
        let input = temporaryDirectory.appendingPathComponent("Report.pdf")
        try Data("source".utf8).write(to: input)

        let first = try OutputNamer.reserveSibling(for: input)
        XCTAssertEqual(first.lastPathComponent, "Report [Compressed].pdf")
        try Data("sentinel".utf8).write(to: first)

        let second = try OutputNamer.reserveSibling(for: input)
        XCTAssertEqual(second.lastPathComponent, "Report [Compressed] 2.pdf")
        XCTAssertEqual(try Data(contentsOf: first), Data("sentinel".utf8))

        let markedInput = temporaryDirectory.appendingPathComponent("Invoice [Compressed].pdf")
        try Data("source".utf8).write(to: markedInput)
        let markedOutput = try OutputNamer.reserveSibling(for: markedInput)
        XCTAssertEqual(markedOutput.lastPathComponent, "Invoice [Compressed] 2.pdf")
    }

    func testConcurrentReservationsAreUnique() async throws {
        let input = temporaryDirectory.appendingPathComponent("Concurrent.pdf")
        try Data("source".utf8).write(to: input)

        let paths = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<8 {
                group.addTask {
                    try OutputNamer.reserveSibling(for: input).path
                }
            }
            var values: [String] = []
            for try await value in group { values.append(value) }
            return values
        }
        XCTAssertEqual(Set(paths).count, 8)
    }

    func testSettingsURLUsesCrossPlatformApplicationSupportDirectory() throws {
        let applicationSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )
        XCTAssertEqual(
            LocalPDFConfiguration.settingsURL.deletingLastPathComponent(),
            applicationSupport.appendingPathComponent("LocalPDF", isDirectory: true)
        )
    }

    func testExplicitOutputCommitDoesNotReplaceExistingFile() throws {
        let temporary = temporaryDirectory.appendingPathComponent("candidate.pdf")
        let output = temporaryDirectory.appendingPathComponent("Exported.pdf")
        try Data("candidate".utf8).write(to: temporary)
        try Data("sentinel".utf8).write(to: output)

        XCTAssertThrowsError(try OutputNamer.commitTemporaryFile(temporary, to: output)) { error in
            XCTAssertEqual((error as? PDFCompressionError)?.code, "output_creation_failed")
        }
        XCTAssertEqual(try Data(contentsOf: output), Data("sentinel".utf8))
        XCTAssertEqual(try Data(contentsOf: temporary), Data("candidate".utf8))
    }

    func testRasterSizingCapsTotalAllocationForExtensionSafety() {
        let size = PDFCompressor.rasterPixelSize(
            for: CGSize(width: 10_000, height: 10_000),
            dotsPerInch: 600
        )

        XCTAssertLessThanOrEqual(size.width, PDFCompressor.maximumRasterDimension)
        XCTAssertLessThanOrEqual(size.height, PDFCompressor.maximumRasterDimension)
        XCTAssertLessThanOrEqual(
            size.width * size.height,
            PDFCompressor.maximumRasterPixelCount
        )
    }

    func testRasterSizingKeepsRequestedResolutionForOrdinaryPages() {
        let size = PDFCompressor.rasterPixelSize(
            for: CGSize(width: 595, height: 842),
            dotsPerInch: 144
        )

        XCTAssertEqual(size.width, 1_190)
        XCTAssertEqual(size.height, 1_684)
    }

    func testBalancedCompressionReducesScanAndPreservesTextAndGeometry() throws {
        let input = temporaryDirectory.appendingPathComponent("Camera Scan.pdf")
        try makeScanPDF(at: input)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: input.path)
        let sentinel = temporaryDirectory.appendingPathComponent("Camera Scan [Compressed].pdf")
        try Data("do not overwrite".utf8).write(to: sentinel)
        let originalData = try Data(contentsOf: input)

        let result = try PDFCompressor.compress(inputURL: input, preset: .balanced)

        XCTAssertEqual(try Data(contentsOf: input), originalData, "Input must never change")
        XCTAssertEqual(try Data(contentsOf: sentinel), Data("do not overwrite".utf8))
        XCTAssertEqual(result.outputURL.lastPathComponent, "Camera Scan [Compressed] 2.pdf")
        let outputPermissions = try FileManager.default.attributesOfItem(atPath: result.outputURL.path)[.posixPermissions] as? NSNumber
        XCTAssertEqual(outputPermissions?.intValue, 0o600)
        XCTAssertLessThan(result.outputBytes, result.inputBytes)
        XCTAssertLessThan(Double(result.outputBytes), Double(result.inputBytes) * 0.8)
        XCTAssertEqual(result.pageCount, 2)

        let source = try XCTUnwrap(PDFDocument(url: input))
        let output = try XCTUnwrap(PDFDocument(url: result.outputURL))
        XCTAssertEqual(output.pageCount, source.pageCount)
        XCTAssertTrue(output.string?.contains("SEARCHABLE_SECRET") == true)

        for index in 0..<source.pageCount {
            let sourceBounds = try XCTUnwrap(source.page(at: index)).bounds(for: .mediaBox)
            let outputBounds = try XCTUnwrap(output.page(at: index)).bounds(for: .mediaBox)
            XCTAssertEqual(outputBounds.width, sourceBounds.width, accuracy: 0.5)
            XCTAssertEqual(outputBounds.height, sourceBounds.height, accuracy: 0.5)
        }
    }

    func testSmallestCompressionProducesReadablePDF() throws {
        let input = temporaryDirectory.appendingPathComponent("Strong Scan.pdf")
        try makeScanPDF(at: input)

        let result = try PDFCompressor.compress(inputURL: input, preset: .smallest)
        let output = try XCTUnwrap(PDFDocument(url: result.outputURL))

        XCTAssertEqual(output.pageCount, 2)
        XCTAssertLessThan(result.outputBytes, result.inputBytes)
        XCTAssertFalse(output.string?.contains("SEARCHABLE_SECRET") == true)
        XCTAssertNotNil(output.page(at: 0)?.thumbnail(of: CGSize(width: 160, height: 220), for: .mediaBox))
    }

    func testCompressionCanWriteToExplicitStagedOutputDirectory() throws {
        let inputDirectory = temporaryDirectory.appendingPathComponent("Imported", isDirectory: true)
        let outputDirectory = temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
        try FileManager.default.createDirectory(at: inputDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let input = inputDirectory.appendingPathComponent("Camera Scan.pdf")
        let output = outputDirectory.appendingPathComponent("Ready to Export.pdf")
        try makeScanPDF(at: input)

        let result = try PDFCompressor.compress(
            inputURL: input,
            outputURL: output,
            preset: .smallest
        )

        XCTAssertEqual(result.outputURL, output.standardizedFileURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: output.path))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: inputDirectory.appendingPathComponent("Camera Scan [Compressed].pdf").path
        ))
        XCTAssertEqual(PDFDocument(url: output)?.pageCount, 2)
    }

    func testInvalidPDFLeavesNoCompressedCopy() throws {
        let input = temporaryDirectory.appendingPathComponent("Broken.pdf")
        try Data("%PDF-truncated".utf8).write(to: input)

        XCTAssertThrowsError(try PDFCompressor.compress(inputURL: input)) { error in
            XCTAssertEqual((error as? PDFCompressionError)?.code, "unreadable_pdf")
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: temporaryDirectory.path)
        XCTAssertFalse(names.contains { $0.contains("[Compressed]") })
        XCTAssertFalse(names.contains { $0.hasPrefix(".local-pdf-") })
    }

    private func makeScanPDF(at url: URL) throws {
        let portrait = CGSize(width: 595, height: 842)
        let landscape = CGSize(width: 792, height: 612)
        let context = try XCTUnwrap(CGContext(url as CFURL, mediaBox: nil, nil))

        for (index, size) in [portrait, landscape].enumerated() {
            let scan = try makeNoisyJPEG(
                width: 2_200,
                height: 3_000,
                seed: 0xA11CE &+ UInt32(index * 9_973)
            )
            let source = try XCTUnwrap(CGImageSourceCreateWithData(scan as CFData, nil))
            let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
            let pageRect = CGRect(origin: .zero, size: size)
            context.beginPDFPage([kCGPDFContextMediaBox: rectData(pageRect)] as CFDictionary)
            context.draw(image, in: pageRect)
            drawSearchableText("SEARCHABLE_SECRET PAGE \(index + 1)", in: context, pageSize: size)
            context.endPDFPage()
        }
        context.closePDF()
    }

    private func makeNoisyJPEG(width: Int, height: Int, seed: UInt32) throws -> Data {
        var pixels = Data(count: width * height * 4)
        pixels.withUnsafeMutableBytes { rawBuffer in
            guard let bytes = rawBuffer.bindMemory(to: UInt8.self).baseAddress else { return }
            var state = seed
            for y in 0..<height {
                for x in 0..<width {
                    state = state &* 1_664_525 &+ 1_013_904_223
                    let noise = Int((state >> 24) & 0x1F) - 16
                    let line = (y % 115) < 8 && x > 160 && x < width - 120
                    let base = line ? 62 : 235
                    let offset = (y * width + x) * 4
                    bytes[offset] = UInt8(clamping: base + noise)
                    bytes[offset + 1] = UInt8(clamping: base + noise + 2)
                    bytes[offset + 2] = UInt8(clamping: base + noise - 3)
                    bytes[offset + 3] = 255
                }
            }
        }

        let provider = try XCTUnwrap(CGDataProvider(data: pixels as CFData))
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let image = try XCTUnwrap(CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        ))

        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(
            data,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ))
        CGImageDestinationAddImage(
            destination,
            image,
            [kCGImageDestinationLossyCompressionQuality: 0.96] as CFDictionary
        )
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func drawSearchableText(_ text: String, in context: CGContext, pageSize: CGSize) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: CTFontCreateWithName("Helvetica-Bold" as CFString, 12, nil),
            .foregroundColor: CGColor(gray: 0.1, alpha: 1)
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        context.textPosition = CGPoint(x: 36, y: pageSize.height - 44)
        CTLineDraw(line, context)
    }

    private func rectData(_ rect: CGRect) -> NSData {
        var rect = rect
        return NSData(bytes: &rect, length: MemoryLayout<CGRect>.size)
    }
}
