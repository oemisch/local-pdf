import Foundation
import LocalPDFCore

enum ByteFormatting {
    static func fileSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func savings(_ result: CompressionResult) -> String {
        let percent = Int((1 - result.compressionRatio) * 100)
        return "\(fileSize(result.inputBytes)) → \(fileSize(result.outputBytes)) · \(percent)% smaller"
    }
}
