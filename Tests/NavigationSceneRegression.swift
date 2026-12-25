import AppKit
import SwiftUI

/// Uses the production WindowGroup and ContentView composition, including the
/// system toolbar host which is absent from isolated NSHostingView tests.
struct NavigationRegressionScene: App {
    let app: AppModel
    let root: URL
    @State private var started = false

    init() {
        UserDefaults.standard.removePersistentDomain(forName: "FiletileRegression")
        if !CommandLine.arguments.contains("--first-run") {
            UserDefaults.standard.set(true, forKey: "folderAccessAsked")
        }
        GettingStarted.shared.prepareLaunch()
        UserDefaults.standard.set(false, forKey: "showSidebar")
        NSWindow.allowsAutomaticWindowTabbing = false
        root = FileManager.default.temporaryDirectory.appending(path: "FiletileScene-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: root.appending(path: "Projects"), withIntermediateDirectories: true)
        app = AppModel()
        app.sidebarVisibility = .detailOnly
        app.toolbarModel.entries = ["sidebar", "backfwd", "flex", "hidden", "terminal", "trash", "move", "info", "copyPath", "customize", "view", "search"].map { ToolbarEntry(kind: $0) }
        app.toolbarModel.showLabels = true
        app.groups.forEach { $0.current.navigate(to: root) }
    }

    var body: some Scene {
        WindowGroup("Filetile Navigation Regression") {
            ContentView(app: app)
                .focusedSceneValue(\.filetileWorkspace, app)
                .task {
                    guard !started else { return }
                    started = true
                    await verify()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1100, height: 700)
        .commands { WorkspaceCommands(); HelpCommands() }
    }

    private func verify() async {
        func cleanup() {
            app.stop()
            try? FileManager.default.removeItem(at: root)
            UserDefaults.standard.removePersistentDomain(forName: "FiletileRegression")
        }
        do {
            try await Task.sleep(for: .milliseconds(600))
            if CommandLine.arguments.contains("--first-run") {
                try await Regression.firstRunScene(app: app, root: root)
                cleanup()
                NSApp.terminate(nil)
                return
            }
            try Regression.check(GettingStarted.shared.window == nil, "upgrade does not interrupt the workspace")
            guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }) else {
                throw FileOperationSafety.failure("Missing SwiftUI workspace window")
            }
            window.setContentSize(NSSize(width: 1100, height: 700))
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .milliseconds(200))

            if CommandLine.arguments.contains("--rename-scene") {
                try await Regression.renameSceneTests(window: window, app: app, root: root)
                cleanup()
                NSApp.terminate(nil)
                return
            }
            if CommandLine.arguments.contains("--capture-workspace-appearance") {
                try await Regression.captureWorkspaceAppearance(app: app, root: root, window: window)
                cleanup()
                NSApp.terminate(nil)
                return
            }
            let goTitle = L10n.tr("Go")
            func menu(containing title: String) -> NSMenu? {
                NSApp.mainMenu?.items.compactMap(\.submenu).first { $0.item(withTitle: title) != nil }
            }
            guard let go = NSApp.mainMenu?.item(withTitle: goTitle)?.submenu,
                  let file = menu(containing: L10n.tr("New Window")),
                  let appMenu = NSApp.mainMenu?.items.first?.submenu else {
                throw FileOperationSafety.failure("Missing workspace menus")
            }
            SettingsMenuIcon.shared.update()
            // Exercise actual AppKit tracking, including the macOS 27 visibility preference.
            func track(_ menu: NSMenu, in host: NSWindow? = nil) {
                let timer = Timer(timeInterval: 0.2, target: menu, selector: #selector(NSMenu.cancelTrackingWithoutAnimation), userInfo: nil, repeats: false)
                RunLoop.main.add(timer, forMode: .eventTracking)
                menu.popUp(positioning: nil, at: .zero, in: (host ?? window).contentView)
            }
            track(appMenu)
            guard let settingsItem = appMenu.item(withTitle: L10n.tr("Settings…")) else {
                throw FileOperationSafety.failure("Missing Settings menu item")
            }
            try Regression.check(settingsItem.image != nil && settingsItem.keyEquivalent == ",", "tracked Settings item has a gear and its keyboard shortcut")
            if #available(macOS 27, *) {
                try Regression.check((settingsItem.value(forKey: "preferredImageVisibility") as? Int) == 1, "AppKit displays the Settings gear")
            }
            window.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .milliseconds(300))
            track(file)
            track(go)
            try await Regression.toolbarSceneTests(app: app, window: window)
            try await Regression.globalSearchTests(window: window, app: app, root: root)
            try await Regression.fieldFocusTests(window: window, app: app, root: root)
            try await Regression.galleryTests(window: window, app: app, root: root)
            if CommandLine.arguments.contains("--capture-gallery") {
                cleanup()
                NSApp.terminate(nil)
                return
            }
            try Regression.check(file.item(withTitle: L10n.tr("Rename…")) != nil && file.item(withTitle: L10n.tr("Move to…")) != nil
                                 && menu(containing: L10n.tr("Go to Folder…")) === go, "file actions and navigation live in their native menus")
            let pane = app.active
            let other = app.groups.last!.current
            let otherURL = other.currentURL
            pane.navigate(to: root.appending(path: "Projects"))
            try await Regression.until("Back menu enables") { go.update(); return go.item(withTitle: L10n.tr("Back"))?.isEnabled == true }
            go.performActionForItem(at: go.indexOfItem(withTitle: L10n.tr("Back")))
            try await Regression.until("Go Back navigates active pane") { pane.currentURL.path == root.path }
            try Regression.check(other.currentURL == otherURL, "Go leaves the other pane alone")
            let settings = SettingsCenter.shared
            ToolCatalog.def("customize")?.run(app) // Toolbar Settings entry.
            guard let settingsWindow = settings.window, let closeButton = settingsWindow.standardWindowButton(.closeButton) else {
                throw FileOperationSafety.failure("Missing native settings close button")
            }
            let currentFolder = app.active.currentURL
            try await Regression.until("settings window becomes key") { settingsWindow.isKeyWindow }
            try Regression.check(settingsWindow !== window && window.isVisible && window.attachedSheet == nil && closeButton.isEnabled,
                                 "settings opens as a separate nonmodal window")
            try await Task.sleep(for: .milliseconds(150))
            track(go, in: settingsWindow)
            try await Regression.until("Go is disabled in Settings") {
                let current = NSApp.mainMenu?.item(withTitle: goTitle)?.submenu
                current?.update()
                return current?.item(withTitle: L10n.tr("Go to Folder…"))?.isEnabled == false
            }
            settings.show(for: app)
            try Regression.check(settings.window === settingsWindow, "opening settings twice reuses the same window")
            if ProcessInfo.processInfo.environment["FILETILE_CAPTURE_SCREENSHOTS"] == "1" {
                settingsWindow.setContentSize(NSSize(width: 590, height: 400))
                settingsWindow.appearance = NSAppearance(named: .darkAqua)
                settings.show(for: app, page: .appearance)
                try await Task.sleep(for: .milliseconds(300))
                Regression.snapshotLocalization(settingsWindow, name: "preferences-narrow-" + L10n.language)
                settingsWindow.appearance = NSAppearance(named: .aqua)
                settingsWindow.setContentSize(NSSize(width: 770, height: 534))
                try await Task.sleep(for: .milliseconds(100))
            }
            for page in [SettingsView.Page.updates, .access, .window, .access, .browsing, .appearance, .general] {
                try Regression.clickToolbarItem("settings-page-" + page.rawValue, in: settingsWindow, byID: true)
                try await Regression.until("settings sidebar switches to " + page.rawValue) {
                    UserDefaults.standard.string(forKey: SettingsView.pageKey) == page.rawValue
                }
                try await Task.sleep(for: .milliseconds(100))
                if ProcessInfo.processInfo.environment["FILETILE_CAPTURE_SCREENSHOTS"] == "1" {
                    Regression.snapshotLocalization(settingsWindow, name: "preferences-\(page.rawValue)-\(L10n.language)")
                }
            }
            try Regression.check(settingsWindow.isKeyWindow && app.active.currentURL == currentFolder,
                                 "settings stays responsive across repeated Folder Access visits")
            func click(_ target: NSWindow, x: CGFloat, fromTop: CGFloat) {
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: target.frame.height - fromTop), modifierFlags: [],
                                                  timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber, context: nil,
                                                  eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!
                    target.sendEvent(event)
                }
            }
            let find = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: settingsWindow.windowNumber,
                context: nil, characters: "f", charactersIgnoringModifiers: "f", isARepeat: false, keyCode: 3)!
            try Regression.check(settingsWindow.performKeyEquivalent(with: find), "Find targets Settings")
            guard let search = (settingsWindow.firstResponder as? NSTextView)?.delegate as? NSSearchField else {
                throw FileOperationSafety.failure("Find did not focus settings search")
            }
            click(settingsWindow, x: 90, fromTop: settingsWindow.frame.height - 70)
            try Regression.check(search.currentEditor() == nil, "blank sidebar space ends empty settings search editing")
            guard settingsWindow.performKeyEquivalent(with: find), let editor = search.currentEditor() as? NSTextView else {
                throw FileOperationSafety.failure("Find did not restore settings search after clicking away")
            }
            editor.insertText("斑马纹", replacementRange: editor.selectedRange())
            try await Regression.until("settings search accepts Chinese text") { search.stringValue == "斑马纹" }
            try await Task.sleep(for: .milliseconds(150))
            if ProcessInfo.processInfo.environment["FILETILE_CAPTURE_SCREENSHOTS"] == "1" {
                Regression.snapshotLocalization(settingsWindow, name: "preferences-search-\(L10n.language)")
            }
            click(settingsWindow, x: settingsWindow.frame.width / 2, fromTop: settingsWindow.frame.height - 70)
            try Regression.check(search.currentEditor() == nil && search.stringValue == "斑马纹",
                                 "blank detail space dismisses the caret and keeps the settings query")
            try Regression.check(settingsWindow.performKeyEquivalent(with: find) && search.currentEditor()?.selectedRange.length == 3,
                                 "Find reselects the retained settings query")
            let stripesID = "settings-switch-" + SettingsView.Item.stripes.rawValue
            let originalStripes = UserDefaults.standard.object(forKey: "striped") as? Bool ?? true
            try Regression.clickToolbarItem(stripesID, in: settingsWindow, byID: true)
            try await Regression.until("changing a setting from search results persists") {
                UserDefaults.standard.object(forKey: "striped") as? Bool == !originalStripes
            }
            try Regression.check(search.currentEditor() == nil && search.stringValue == "斑马纹",
                                 "clicking a search result operates the switch and releases the caret in one click")
            try Regression.clickToolbarItem(stripesID, in: settingsWindow, byID: true)
            try await Regression.until("restore stripes from the same search") {
                UserDefaults.standard.object(forKey: "striped") as? Bool == originalStripes
            }
            try Regression.check(settingsWindow.performKeyEquivalent(with: find), "Find returns to the search field")
            (settingsWindow.firstResponder as? NSTextView)?.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            try await Regression.until("Escape clears the search") { search.stringValue.isEmpty }
            try Regression.check(UserDefaults.standard.string(forKey: SettingsView.pageKey) == SettingsView.Page.general.rawValue
                                 && !app.globalSearch.isPresented, "search preserves the category and does not search files")
            closeButton.performClick(nil)
            try await Regression.until("red close button dismisses settings only") { !settingsWindow.isVisible && settings.window == nil }
            settings.show(for: nil)
            guard let reopened = settings.window else { throw FileOperationSafety.failure("Settings requires no workspace") }
            try await Regression.until("reopened settings becomes key") { reopened.isKeyWindow }
            let commandW = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: reopened.windowNumber,
                context: nil, characters: "w", charactersIgnoringModifiers: "w", isARepeat: false, keyCode: 13)!
            try Regression.check(reopened.performKeyEquivalent(with: commandW) && !reopened.isVisible
                                 && window.isVisible && app.active.currentURL == currentFolder,
                                 "Command-W closes only settings and leaves the workspace intact")
            window.makeKeyAndOrderFront(nil)
            if L10n.language == "zh-Hans" {
                try await Regression.localizationSceneTests(app: app, window: window)
                try await Regression.renameSceneTests(window: window, app: app, root: root)
                print("All \(Regression.checks) Chinese real-window checks passed.")
                cleanup()
                NSApp.terminate(nil)
                return
            }

            func popover() -> NSWindow? {
                NSApp.windows.first { $0 !== window && $0.isVisible && String(describing: type(of: $0)).contains("Popover") }
            }
            func assertOpen(_ message: String) async throws {
                try await Regression.until(message) { app.showGoToFolder && popover() != nil }
                try await Task.sleep(for: .milliseconds(300))
                try Regression.check(app.showGoToFolder && popover() != nil, message)
            }
            func close() async throws {
                app.showGoToFolder = false
                try await Regression.until("scene popover closes") { popover() == nil }
                try await Task.sleep(for: .milliseconds(100))
            }

            // SwiftUI rebuilds menu items when Settings gives focus back to the workspace.
            func openFolderBrowser() async throws {
                let title = L10n.tr("Go to Folder…")
                try await Regression.until("workspace regains keyboard focus") { window.isKeyWindow }
                guard let current = menu(containing: title) else {
                    throw FileOperationSafety.failure("Missing Go to Folder command")
                }
                track(current)
                try await Regression.until("Go to Folder is enabled in the workspace") {
                    current.update()
                    return current.item(withTitle: title)?.isEnabled == true
                }
                current.performActionForItem(at: current.indexOfItem(withTitle: title))
            }
            try await openFolderBrowser()
            try await assertOpen("real WindowGroup keeps Go to Folder open from the menu")
            if let browser = popover(), let editor = browser.firstResponder as? NSTextView,
               let path = editor.delegate as? NSTextField {
                let value = path.stringValue
                let y = path.convert(path.bounds, to: nil).midY
                try await Regression.clickFieldArea(in: browser, at: NSPoint(x: 12, y: y))
                try Regression.check(path.currentEditor() == nil && path.stringValue == value && app.showGoToFolder,
                                     "Clicking beside the folder path ends editing and preserves the open browser")
            } else { throw FileOperationSafety.failure("Missing Go to Folder editor") }
            try Regression.check(window.toolbar?.isVisible != true, "system toolbar stays hidden while Go To is open")
            try Regression.snapshotNavigationWindow(name: "go-to-scene")
            if let browser = popover() { click(browser, x: 428, fromTop: 40) }
            try await Regression.until("mouse closes scene popover") { !app.showGoToFolder && popover() == nil }
            try await openFolderBrowser()
            try await assertOpen("Go To can reopen after clicking its close button")
            try await close()

            app.sidebarVisibility = .all
            try await Task.sleep(for: .milliseconds(500))
            app.activateGoToFolder()
            try await assertOpen("Go To stays open with the sidebar visible")
            try Regression.check(window.toolbar?.isVisible != true, "showing the sidebar does not restore the system toolbar")
            try await close()

            app.sidebarVisibility = .detailOnly
            app.showInfo = false
            try await Task.sleep(for: .milliseconds(350))
            let savedToolbar = app.toolbarModel.entries
            click(window, x: window.frame.width - 30, fromTop: 42)
            try await Regression.until("trailing info control opens") { app.showInfo }
            try Regression.check(UserDefaults.standard.bool(forKey: "showInfoPanel"), "right-edge info control opens and persists the panel")
            try Regression.check(app.toolbarModel.entries == savedToolbar && app.toolbarModel.entries.contains { $0.kind == "info" }
                                 && ToolCatalog.def("info")?.title == "Get Info" && ToolCatalog.def("info")?.needsSelection == true,
                                 "Get Info keeps its saved position and requires a selection independently of the panel switch")
            try await Task.sleep(for: .milliseconds(200))
            snapshot(window, name: "info-panel-open")
            click(window, x: window.frame.width - 30, fromTop: 42)
            try await Regression.until("trailing info control closes") { !app.showInfo }
            try Regression.check(!UserDefaults.standard.bool(forKey: "showInfoPanel"), "second click closes the info panel and persists its state")

            window.setContentSize(NSSize(width: 800, height: 700))
            try await Task.sleep(for: .milliseconds(350))
            click(window, x: window.frame.width - 30, fromTop: 42)
            try await Regression.until("narrow info control opens") { app.showInfo }
            try Regression.check(app.showInfo, "info control stays clickable when toolbar items overflow")
            try await Task.sleep(for: .milliseconds(250))
            snapshot(window, name: "info-panel-narrow")
            app.toolbarModel.entries = []
            app.toolbarModel.showLabels = false
            try await Task.sleep(for: .milliseconds(250))
            click(window, x: window.frame.width - 30, fromTop: 48)
            try await Regression.until("empty toolbar info control closes") { !app.showInfo }
            try Regression.check(!app.showInfo, "info control stays available with an empty icon-only toolbar")
            app.toolbarModel.entries = savedToolbar
            app.toolbarModel.showLabels = true
            window.setContentSize(NSSize(width: 1100, height: 700))
            try await Regression.addressBarTests(window: window, app: app, root: root)
            try await Regression.helpMenuTests(workspace: window)
            try await Regression.renameSceneTests(window: window, app: app, root: root)
            print("\nAll \(Regression.checks) real-window navigation checks passed.")
        } catch {
            cleanup()
            fputs("\(error.localizedDescription)\n", stderr)
            exit(1)
        }
        cleanup()
        NSApp.terminate(nil)
    }

    private func snapshot(_ window: NSWindow, name: String) {
        guard let view = window.contentView else { return }
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let url = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appending(path: name + ".png")
        try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
