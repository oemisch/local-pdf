import SwiftUI

struct QuickActionCard: View {
    @ObservedObject var installer: QuickActionInstaller

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: installer.isInstalled ? "checkmark.shield.fill" : "cursorarrow.click.2")
                .font(.title2)
                .foregroundStyle(installer.isInstalled ? .green : .teal)

            VStack(alignment: .leading, spacing: 2) {
                Text(installer.isInstalled ? "Finder Quick Action installed" : "Compress from Finder")
                    .font(.callout.weight(.semibold))
                Text(installer.isInstalled
                     ? "Right-click PDFs → Quick Actions → Compress PDF Locally"
                     : "Add a local right-click action and the agent CLI.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if installer.isInstalled {
                Button("Finder Settings", action: installer.openFinderSettings)
                Button("Remove", role: .destructive, action: installer.uninstall)
            } else {
                Button("Install", action: installer.install)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(alignment: .bottomLeading) {
            if let error = installer.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 14)
                    .offset(y: 18)
            }
        }
    }
}
