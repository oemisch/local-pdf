import AppIntents

struct LocalPDFAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CompressPDFIntent(),
            phrases: [
                "Compress a PDF with \(.applicationName)",
                "Make a PDF smaller with \(.applicationName)"
            ],
            shortTitle: "Compress PDF",
            systemImageName: "arrow.down.doc"
        )
    }

    static var shortcutTileColor: ShortcutTileColor { .blue }
}
