import AppKit
import UniformTypeIdentifiers

@MainActor
enum FilePanelService {
    static func choosePDFs() -> [URL] {
        let panel = NSOpenPanel()
        panel.title = "Choose PDFs to Compress"
        panel.prompt = "Compress"
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        return panel.runModal() == .OK ? panel.urls : []
    }
}
