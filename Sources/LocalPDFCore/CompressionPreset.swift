import Foundation

public enum CompressionPreset: String, CaseIterable, Codable, Sendable {
    case highQuality = "high-quality"
    case balanced
    case smallest

    public static let `default`: CompressionPreset = .balanced

    public var displayName: String {
        switch self {
        case .highQuality: "High Quality"
        case .balanced: "Balanced"
        case .smallest: "Smallest"
        }
    }

    public var detail: String {
        switch self {
        case .highQuality: "Gentle; preserves document structure"
        case .balanced: "Recommended; preserves searchable text"
        case .smallest: "Strongest; flattens each page"
        }
    }

    public var flattensDocument: Bool { self == .smallest }

    public var dotsPerInch: CGFloat {
        switch self {
        case .highQuality: 200
        case .balanced: 144
        case .smallest: 96
        }
    }

    public var jpegQuality: CGFloat {
        switch self {
        case .highQuality: 0.78
        case .balanced: 0.68
        case .smallest: 0.42
        }
    }
}
