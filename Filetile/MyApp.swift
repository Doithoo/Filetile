import SwiftUI

@main struct FiletileApp: App {
    @NSApplicationDelegateAdaptor(FiletileApplicationDelegate.self) private var applicationDelegate
    init() {
        _ = L10n.launchSelection
        _ = L10n.language
        DisplayPreferences.migrate()
        ToolbarModel.migrateNavigationButton()
        // Filetile has its own tabs; the system tab bar would draw over the toolbar.
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    var body: some Scene {
        WindowGroup(ProductInfo.name, id: "workspace", for: UUID.self) { $workspaceID in
            WorkspaceRoot(workspaceID: workspaceID)
        } defaultValue: {
            UUID()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1100, height: 700)
        .commands { WorkspaceCommands(); HelpCommands() }
    }
}

final class FiletileApplicationDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        SettingsMenuIcon.shared.update()
        UpdateChecker.shared.start()
        FolderAccess.recordDiagnostics()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        UsageCounts.shared.recordActivation()
        FolderAccess.recordDiagnostics()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !AppModel.hasActiveFileOperations else {
            let alert = NSAlert()
            alert.messageText = L10n.tr("File operations are still running")
            alert.informativeText = L10n.tr("Finish or cancel the file operations before quitting or restarting \(ProductInfo.name).")
            alert.addButton(withTitle: L10n.tr("Keep \(ProductInfo.name) Open"))
            alert.runModal()
            return .terminateCancel
        }
        if !VaultLibrary.shared.entries.isEmpty {
            Task {
                let locked = await VaultLibrary.shared.lockAll()
                if locked { AppModel.saveAllWorkspaces() }
                else {
                    let notice = NSAlert()
                    notice.messageText = L10n.tr("Quit cancelled: vault lock could not be confirmed.")
                    notice.informativeText = L10n.tr("Close files using the vault and try again.")
                    notice.runModal()
                }
                sender.reply(toApplicationShouldTerminate: locked)
            }
            return .terminateLater
        }
        AppModel.saveAllWorkspaces()
        return .terminateNow
    }
}
