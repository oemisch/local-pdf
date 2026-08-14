import Foundation

public enum LocalPDFConfiguration {
    private struct StoredSettings: Codable {
        var defaultPreset: CompressionPreset
    }

    public static var settingsURL: URL {
        let fileManager = FileManager.default
        let applicationSupport = (try? fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )) ?? fileManager.temporaryDirectory

        return applicationSupport
            .appendingPathComponent("LocalPDF", isDirectory: true)
            .appendingPathComponent("settings.json")
    }

    public static func loadDefaultPreset() -> CompressionPreset {
        guard
            let data = try? Data(contentsOf: settingsURL),
            let settings = try? JSONDecoder().decode(StoredSettings.self, from: data)
        else {
            return .default
        }
        return settings.defaultPreset
    }

    public static func saveDefaultPreset(_ preset: CompressionPreset) throws {
        let url = settingsURL
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(StoredSettings(defaultPreset: preset))
        try data.write(to: url, options: .atomic)
    }
}
