import SwiftUI

struct WorkspaceCommands: Commands {
    @FocusedValue(\.filetileWorkspace) private var focusedWorkspace
    @Environment(\.openWindow) private var openWindow
    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button { SettingsCenter.shared.show(for: focusedWorkspace) } label: {
                Label(L10n.tr("Settings…"), systemImage: SettingsMenuIcon.symbolName)
            }
            .keyboardShortcut(",", modifiers: .command)
            Button(L10n.tr("Check for Updates…")) { UpdateChecker.shared.check() }
                .disabled(!UpdateChecker.shared.canCheck)
        }
        CommandGroup(replacing: .newItem) {
            Button(L10n.tr("New Window")) { openWindow(id: "workspace", value: UUID()) }
                .keyboardShortcut("n", modifiers: .command)
            if let app = focusedWorkspace {
                Button(L10n.tr("New Tab")) { app.newTab() }
                    .keyboardShortcut("t", modifiers: .command)
                Button(L10n.tr("Reopen Closed Tab")) { app.activeGroup.reopen() }
                    .keyboardShortcut("t", modifiers: [.command, .shift])
                    .disabled(!app.activeGroup.canReopen)
                Divider()
                Button(L10n.tr("New Vault…")) { app.chooseVault(create: true) }.disabled(VaultLibrary.shared.busy)
                Button(L10n.tr("Open Vault…")) { app.chooseVault(create: false) }.disabled(VaultLibrary.shared.busy)
            }
        }
        CommandMenu(L10n.tr("Go")) {
            Button(L10n.tr("Back")) { focusedWorkspace?.active.goBack() }
                .keyboardShortcut("[")
                .disabled(focusedWorkspace?.active.canGoBack != true)
            Button(L10n.tr("Forward")) { focusedWorkspace?.active.goForward() }
                .keyboardShortcut("]")
                .disabled(focusedWorkspace?.active.canGoForward != true)
            Button(L10n.tr("Enclosing Folder")) { focusedWorkspace?.active.goUp() }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(focusedWorkspace?.active.canGoUp != true)
            Divider()
            Button(L10n.tr("Go to Folder…")) { focusedWorkspace?.activateGoToFolder() }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(focusedWorkspace == nil)
            Button(L10n.tr("AirDrop")) { focusedWorkspace?.airDrop.showNearbyDevices() }
                .disabled(focusedWorkspace == nil)
            Divider()
            Button(L10n.tr("Search This Mac")) { focusedWorkspace?.activateGlobalSearch() }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(focusedWorkspace == nil)
            Button(L10n.tr("Search by Criteria…")) { focusedWorkspace?.activateSearch() }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .disabled(focusedWorkspace == nil)
        }
        CommandGroup(replacing: .appInfo) {
            Button(L10n.tr("About \(ProductInfo.name)")) {
                let link = "https://github.com/\(UpdateChecker.repo)"
                let credits = NSMutableAttributedString(
                    string: "github.com/\(UpdateChecker.repo)",
                    attributes: [
                        .link: URL(string: link)!,
                        .font: NSFont.systemFont(ofSize: 11),
                    ]
                )
                credits.append(NSAttributedString(string: "\n"))
                credits.append(NSAttributedString(string: L10n.tr("Original project by David Praznik"), attributes: [
                    .link: URL(string: "https://github.com/davidpraznik/Filetor")!,
                    .font: NSFont.systemFont(ofSize: 11)
                ]))
                let center = NSMutableParagraphStyle()
                center.alignment = .center
                credits.addAttribute(.paragraphStyle, value: center, range: NSRange(location: 0, length: credits.length))
                NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
            }
        }
        CommandGroup(before: .toolbar) {
            Button(PaneViewMode.icons.title) { focusedWorkspace?.active.mode = .icons }
                .keyboardShortcut(KeyEquivalent(PaneViewMode.icons.key))
                .disabled(focusedWorkspace?.active.isAllTags != false)
            Button(PaneViewMode.list.title) { focusedWorkspace?.active.mode = .list }
                .keyboardShortcut(KeyEquivalent(PaneViewMode.list.key))
                .disabled(focusedWorkspace?.active.isAllTags != false)
            Button(PaneViewMode.gallery.title) { focusedWorkspace?.active.mode = .gallery }
                .keyboardShortcut(KeyEquivalent(PaneViewMode.gallery.key))
                .disabled(focusedWorkspace?.active.isAllTags != false)
            Divider()
        }
        if let app = focusedWorkspace {
            CommandGroup(replacing: .undoRedo) {
                Button(app.showCustomize ? L10n.tr("Undo") : app.undoTitle ?? L10n.tr("Undo")) { app.undo() }
                    .keyboardShortcut(FileMenuCommand.undo.shortcut)
                    .disabled(!app.showCustomize && app.historyBusy)
                Button(app.showCustomize ? L10n.tr("Redo") : app.redoTitle ?? L10n.tr("Redo")) { app.redo() }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!app.showCustomize && app.historyBusy)
            }
            CommandGroup(after: .windowList) {
                Button(L10n.tr("Next Tab")) { app.activeGroup.cycle(1) }
                    .keyboardShortcut("]", modifiers: [.command, .shift])
                Button(L10n.tr("Previous Tab")) { app.activeGroup.cycle(-1) }
                    .keyboardShortcut("[", modifiers: [.command, .shift])
            }
            CommandGroup(after: .toolbar) {
                ForEach(PaneSplitAxis.allCases, id: \.self) { axis in
                    axis.menuCommand.button { app.splitPane(app.active, axis: axis) }.disabled(!app.canSplitPane)
                }
                if app.focusedPaneID != nil {
                    Button(L10n.tr("Show All Panes")) { app.dual = true }
                }
                Button(app.sidebarVisibility == .detailOnly ? L10n.tr("Show Sidebar") : L10n.tr("Hide Sidebar")) {
                    app.sidebarVisibility = app.sidebarVisibility == .detailOnly ? .all : .detailOnly
                }
                Button(app.showInfo ? L10n.tr("Hide Info Panel") : L10n.tr("Show Info Panel")) { app.showInfo.toggle() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
                Button(app.showShortcuts ? L10n.tr("Hide Keyboard Shortcuts") : L10n.tr("Show Keyboard Shortcuts")) { app.showShortcuts.toggle() }
                    .keyboardShortcut("k", modifiers: [.command, .option])
                Button(L10n.tr("Actions…")) { app.showPalette.toggle() }
                    .keyboardShortcut("k", modifiers: .command)
                Button(L10n.tr("Expand Selected Folders")) {
                    for url in app.active.selection where FileItem(url: url).expandable { app.active.expand(url) }
                }.disabled(!app.active.treeActive)
                Button(app.active.expandingAll ? L10n.tr("Stop Expanding Folders") : L10n.tr("Expand All Folders")) {
                    app.active.toggleExpandAll()
                }.disabled(!app.active.expandingAll && !app.active.canExpandAll)
                Button(L10n.tr("Collapse All Folders")) { app.active.collapseAll() }
                    .disabled(!app.active.canCollapseAll)
                Button(L10n.tr("Customize Toolbar…")) { app.showCustomize = true }
            }
            CommandGroup(after: .newItem) {
                Button(L10n.tr("New Folder")) { app.newFolder() }
                    .keyboardShortcut(FileMenuCommand.folder.shortcut)
                    .disabled(app.active.creationDirectory == nil)
                Menu(L10n.tr("New File")) {
                    ForEach(NewFileKind.allCases) { kind in
                        Button(kind.title) { app.newFile(kind) }
                    }
                }
                .disabled(app.active.creationDirectory == nil)
                Button(L10n.tr("New Project Folder…")) { app.projectDialog = true }
                    .disabled(app.active.creationDirectory == nil)
                Divider()
                FileSelectionCommands(app: app)
                OpenWithContextMenu(urls: app.active.selection, app: app)
                    .disabled(app.active.selection.isEmpty)
                Button(L10n.tr("Rename…")) { app.beginRename(app.active.selection) }
                    .keyboardShortcut(FileMenuCommand.rename.shortcut)
                    .disabled(!app.active.canEditSelection)
                Divider()
                Button(L10n.tr("Duplicate")) { app.duplicate(app.active.selection) }
                    .keyboardShortcut(FileMenuCommand.duplicate.shortcut)
                    .disabled(!app.active.canEditSelection)
                Button(L10n.tr("Copy to…")) { app.chooseFolderAndTransfer(app.active.selection, move: false) }
                    .disabled(app.active.selection.isEmpty)
                Button(L10n.tr("Move to…")) { app.chooseFolderAndTransfer(app.active.selection, move: true) }
                    .keyboardShortcut(FileMenuCommand.moveTo.shortcut)
                    .disabled(!app.active.canEditSelection)
                Button(L10n.tr("Move to Trash")) { app.trash(app.active.selection, from: app.active) }
                    .keyboardShortcut(FileMenuCommand.trash.shortcut)
                    .disabled(!app.active.canMoveSelectionToTrash)
                Button(L10n.tr("Delete Immediately…")) { app.deleteImmediately(app.active.selection) }
                    .keyboardShortcut(FileMenuCommand.deleteNow.shortcut)
                    .disabled(!app.active.canEditSelection)
                Divider()
                Button(L10n.tr("Copy to Other Pane")) { app.transfer(app.active.selection, move: false) }
                    .keyboardShortcut(FileMenuCommand.copyPane.shortcut)
                    .disabled(!app.canTransferSelection)
                Button(L10n.tr("Move to Other Pane")) { app.transfer(app.active.selection, move: true) }
                    .keyboardShortcut(FileMenuCommand.movePane.shortcut)
                    .disabled(!app.canTransferSelection || app.active.containsAppRoot)
                Divider()
                Button(L10n.tr("Get Info")) { app.getInfo(app.active.selection) }
                    .keyboardShortcut(FileMenuCommand.info.shortcut)
                    .disabled(app.active.selection.isEmpty)
                CompressionFormatMenu { app.compress(app.active.selection, as: $0) }
                    .disabled(!app.active.canEditSelection)
                Button(L10n.tr("Create Encrypted Copy…")) { app.encryptionDialog(app.active.selection, in: app.active) }
                    .keyboardShortcut(FileMenuCommand.encrypt.shortcut)
                    .disabled(!app.active.canEditSelection)
                ExtractionMenu { app.decompress(app.active.selection, choice: $0) }
                    .disabled(!app.active.canExtractSelection)
                Divider()
                ImageToolsMenu(app: app)
                Divider()
                Menu(L10n.tr("Tools")) {
                    Button(L10n.tr("Find Duplicates…")) { app.findDuplicates() }.disabled(app.active.toolDirectory == nil)
                    Button(L10n.tr("Large Files…")) { app.findLargeFiles() }.disabled(app.active.toolDirectory == nil)
                    Button(L10n.tr("Compare Folders…")) { app.compareFolders() }.disabled(!app.canCompareFolders)
                    Button(L10n.tr("Synchronize…")) { app.synchronize() }.disabled(!app.canCompareFolders)
                }
            }
            CommandGroup(replacing: .saveItem) {
                Button(L10n.tr("Close Tab")) {
                    if let settings = SettingsCenter.shared.window, settings.isKeyWindow { settings.performClose(nil) }
                    else { app.closeTab() }
                }
                    .keyboardShortcut("w", modifiers: .command)
            }
        }
    }
}

struct ImageToolsMenu: View {
    let app: AppModel
    var body: some View {
        Menu(L10n.tr("Image Tools")) {
            Button(L10n.tr("Rotate Left")) { app.rotateImages(app.active.selection, degrees: 270) }
            Button(L10n.tr("Rotate Right")) { app.rotateImages(app.active.selection, degrees: 90) }
            Menu(L10n.tr("Convert To")) {
                ImageFormatButtons(urls: app.active.selection) { app.convertImages(app.active.selection, to: $0) }
            }
            .disabled(ImageOutputFormat.choices(for: app.active.selection).isEmpty)
            Button(L10n.tr("Optimize…")) { app.optimizeImages(app.active.selection) }
            Button(L10n.tr("Strip Metadata")) { app.stripMetadata(app.active.selection) }
        }
        .disabled(!app.active.hasImageSelection)
    }
}

/// SwiftUI can rebuild the application menu when focus changes. Apply AppKit's
/// image preference to the current Settings item when menu tracking starts.
final class SettingsMenuIcon: NSObject {
    static let shared = SettingsMenuIcon()
    static let symbolName = "gear"

    private weak var observedMenu: NSMenu?

    private override init() {
        super.init()
        let center = NotificationCenter.default
        for name in [NSMenu.didBeginTrackingNotification, NSWindow.didBecomeKeyNotification] {
            center.addObserver(self, selector: #selector(refresh(_:)), name: name, object: nil)
        }
    }

    @objc private func refresh(_ notification: Notification) { update() }

    func update() {
        guard let menu = NSApp.mainMenu?.items.first?.submenu else { return }
        if menu !== observedMenu {
            let center = NotificationCenter.default
            for name in [NSMenu.didAddItemNotification, NSMenu.didChangeItemNotification] {
                if let observedMenu { center.removeObserver(self, name: name, object: observedMenu) }
                center.addObserver(self, selector: #selector(refresh(_:)), name: name, object: menu)
            }
            observedMenu = menu
        }
        guard let item = menu.item(withTitle: L10n.tr("Settings…")) else { return }
        if item.image == nil { item.image = NSImage(systemSymbolName: Self.symbolName, accessibilityDescription: nil) }
        FileMenuImages.show(item)
    }
}
