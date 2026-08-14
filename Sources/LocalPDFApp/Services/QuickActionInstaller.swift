import AppKit
import Foundation

@MainActor
final class QuickActionInstaller: ObservableObject {
    @Published private(set) var isInstalled = false
    @Published private(set) var lastError: String?

    private let fileManager = FileManager.default

    var helperURL: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/LocalPDF/bin", isDirectory: true)
            .appendingPathComponent("local-pdf")
    }

    var workflowURL: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Services", isDirectory: true)
            .appendingPathComponent("Compress PDF Locally.workflow", isDirectory: true)
    }

    init() {
        refresh()
    }

    func refresh() {
        isInstalled = ownedWorkflowExists() && fileManager.isExecutableFile(atPath: helperURL.path)
    }

    func installHelperIfAvailable() {
        guard let bundledHelper = bundledHelperURL() else { return }
        do {
            try installHelper(from: bundledHelper)
            refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func install() {
        lastError = nil
        do {
            guard let bundledHelper = bundledHelperURL() else {
                throw InstallerError.missingBundledHelper
            }
            guard let bundledWorkflow = bundledWorkflowURL() else {
                throw InstallerError.missingBundledWorkflow
            }

            try installHelper(from: bundledHelper)
            try installWorkflow(from: bundledWorkflow)
            NSUpdateDynamicServices()
            refresh()
        } catch {
            lastError = error.localizedDescription
            refresh()
        }
    }

    func uninstall() {
        lastError = nil
        do {
            guard ownedWorkflowExists() else {
                throw InstallerError.unownedWorkflow
            }
            try fileManager.removeItem(at: workflowURL)
            NSUpdateDynamicServices()
            refresh()
        } catch {
            lastError = error.localizedDescription
            refresh()
        }
    }

    func openFinderSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    private func installHelper(from sourceURL: URL) throws {
        let binDirectory = helperURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: binDirectory, withIntermediateDirectories: true)
        let stagedURL = binDirectory.appendingPathComponent(".local-pdf-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: stagedURL) }

        try fileManager.copyItem(at: sourceURL, to: stagedURL)
        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stagedURL.path)
        if fileManager.fileExists(atPath: helperURL.path) {
            _ = try fileManager.replaceItemAt(helperURL, withItemAt: stagedURL)
        } else {
            try fileManager.moveItem(at: stagedURL, to: helperURL)
        }
    }

    private func installWorkflow(from sourceURL: URL) throws {
        let servicesDirectory = workflowURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: servicesDirectory, withIntermediateDirectories: true)

        if fileManager.fileExists(atPath: workflowURL.path), !ownedWorkflowExists() {
            throw InstallerError.unownedWorkflow
        }

        let stagedURL = servicesDirectory.appendingPathComponent(".LocalPDF-\(UUID().uuidString).workflow")
        defer { try? fileManager.removeItem(at: stagedURL) }
        try fileManager.copyItem(at: sourceURL, to: stagedURL)

        if fileManager.fileExists(atPath: workflowURL.path) {
            _ = try fileManager.replaceItemAt(workflowURL, withItemAt: stagedURL)
        } else {
            try fileManager.moveItem(at: stagedURL, to: workflowURL)
        }
    }

    private func ownedWorkflowExists() -> Bool {
        guard fileManager.fileExists(atPath: workflowURL.path) else { return false }
        let infoURL = workflowURL.appendingPathComponent("Contents/Info.plist")
        let documentURL = workflowURL.appendingPathComponent("Contents/document.wflow")
        guard
            let infoData = try? Data(contentsOf: infoURL),
            let info = try? PropertyListSerialization.propertyList(from: infoData, format: nil) as? [String: Any],
            let services = info["NSServices"] as? [[String: Any]],
            let service = services.first,
            let menu = service["NSMenuItem"] as? [String: String],
            menu["default"] == "Compress PDF Locally",
            service["NSMessage"] as? String == "runWorkflowAsService",
            let document = try? String(contentsOf: documentURL, encoding: .utf8)
        else { return false }

        return document.contains("LocalPDF/bin/local-pdf")
            && document.contains("compress --source finder")
    }

    private func bundledHelperURL() -> URL? {
        Bundle.main.bundleURL
            .appendingPathComponent("Contents/Helpers/local-pdf")
    }

    private func bundledWorkflowURL() -> URL? {
        Bundle.main.resourceURL?
            .appendingPathComponent("Compress PDF Locally.workflow", isDirectory: true)
    }
}

private enum InstallerError: LocalizedError {
    case missingBundledHelper
    case missingBundledWorkflow
    case unownedWorkflow

    var errorDescription: String? {
        switch self {
        case .missingBundledHelper:
            "The app bundle does not contain the local-pdf helper. Rebuild or reinstall Local PDF."
        case .missingBundledWorkflow:
            "The app bundle does not contain the Finder Quick Action. Rebuild or reinstall Local PDF."
        case .unownedWorkflow:
            "A different Quick Action already uses this name, so Local PDF left it untouched."
        }
    }
}
