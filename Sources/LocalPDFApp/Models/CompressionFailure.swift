import Foundation

struct CompressionFailure: Identifiable, Sendable {
    let id = UUID()
    let inputURL: URL
    let message: String
}
