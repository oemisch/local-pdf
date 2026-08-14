import SwiftUI
import UIKit

@MainActor
final class ActionViewController: UIViewController, UIDocumentPickerDelegate {
    private let model = ActionExtensionModel()
    private var hostingController: UIHostingController<ActionExtensionView>?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let rootView = ActionExtensionView(
            model: model,
            onExport: { [weak self] outputURL in
                self?.presentExporter(for: outputURL)
            },
            onCancel: { [weak self] in
                self?.cancelExtension()
            }
        )
        let hostingController = UIHostingController(rootView: rootView)
        addChild(hostingController)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hostingController.view)
        NSLayoutConstraint.activate([
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hostingController.view.topAnchor.constraint(equalTo: view.topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        hostingController.didMove(toParent: self)
        self.hostingController = hostingController

        model.load(from: extensionContext)
    }

    private func presentExporter(for outputURL: URL) {
        let picker = UIDocumentPickerViewController(forExporting: [outputURL], asCopy: true)
        picker.delegate = self
        picker.shouldShowFileExtensions = true
        present(picker, animated: true)
    }

    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        finishExtension()
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        // Keep the compressed staging file so the user can choose Save again.
    }

    private func finishExtension() {
        model.cleanUp()
        extensionContext?.completeRequest(returningItems: nil)
    }

    private func cancelExtension() {
        model.cleanUp()
        extensionContext?.cancelRequest(withError: NSError(
            domain: NSCocoaErrorDomain,
            code: NSUserCancelledError
        ))
    }
}
