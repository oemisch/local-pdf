import Foundation

public struct CompressionResult: Codable, Sendable, Equatable {
    public let inputURL: URL
    public let outputURL: URL
    public let inputBytes: Int64
    public let outputBytes: Int64
    public let pageCount: Int
    public let preset: CompressionPreset

    public init(
        inputURL: URL,
        outputURL: URL,
        inputBytes: Int64,
        outputBytes: Int64,
        pageCount: Int,
        preset: CompressionPreset
    ) {
        self.inputURL = inputURL
        self.outputURL = outputURL
        self.inputBytes = inputBytes
        self.outputBytes = outputBytes
        self.pageCount = pageCount
        self.preset = preset
    }

    public var savedBytes: Int64 { max(0, inputBytes - outputBytes) }
    public var compressionRatio: Double {
        guard inputBytes > 0 else { return 0 }
        return Double(outputBytes) / Double(inputBytes)
    }
}
