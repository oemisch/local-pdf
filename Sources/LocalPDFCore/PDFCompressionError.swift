import Foundation

public enum PDFCompressionError: Error, Sendable {
    case inputNotFound(URL)
    case inputIsNotPDF(URL)
    case unreadablePDF(URL)
    case passwordProtected(URL)
    case emptyDocument(URL)
    case pageRenderFailed(page: Int)
    case jpegEncodingFailed(page: Int)
    case outputCreationFailed(URL)
    case notSmaller(originalBytes: Int64, attemptedBytes: Int64)
    case cancelled

    public var code: String {
        switch self {
        case .inputNotFound: "input_not_found"
        case .inputIsNotPDF: "not_a_pdf"
        case .unreadablePDF: "unreadable_pdf"
        case .passwordProtected: "password_protected"
        case .emptyDocument: "empty_document"
        case .pageRenderFailed: "page_render_failed"
        case .jpegEncodingFailed: "jpeg_encoding_failed"
        case .outputCreationFailed: "output_creation_failed"
        case .notSmaller: "already_optimized"
        case .cancelled: "cancelled"
        }
    }
}

extension PDFCompressionError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .inputNotFound(url):
            "The file does not exist: \(url.lastPathComponent)"
        case let .inputIsNotPDF(url):
            "The selected file is not a PDF: \(url.lastPathComponent)"
        case let .unreadablePDF(url):
            "The PDF could not be read: \(url.lastPathComponent)"
        case let .passwordProtected(url):
            "The PDF is password protected: \(url.lastPathComponent)"
        case let .emptyDocument(url):
            "The PDF has no pages: \(url.lastPathComponent)"
        case let .pageRenderFailed(page):
            "Page \(page) could not be rendered."
        case let .jpegEncodingFailed(page):
            "Page \(page) could not be encoded."
        case let .outputCreationFailed(url):
            "The compressed copy could not be written next to \(url.lastPathComponent)."
        case let .notSmaller(originalBytes, attemptedBytes):
            "This PDF is already efficient. The attempted copy was \(ByteCountFormatter.string(fromByteCount: attemptedBytes, countStyle: .file)) instead of \(ByteCountFormatter.string(fromByteCount: originalBytes, countStyle: .file)), so no copy was kept."
        case .cancelled:
            "Compression was cancelled."
        }
    }
}
