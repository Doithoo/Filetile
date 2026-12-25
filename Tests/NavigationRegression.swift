import Foundation
import AppKit
import SwiftUI

extension Regression {
    static func toolbarItem(_ title: String, in window: NSWindow, byID: Bool = false) throws -> ToolbarHelpView {
        func find(_ view: NSView) -> ToolbarHelpView? {
            if let tip = view as? ToolbarHelpView, (byID ? tip.identifier?.rawValue : tip.toolTip) == title, !tip.visibleRect.isEmpty { return tip }
            return view.subviews.lazy.compactMap(find).first
        }
        guard let host = window.contentView, let tip = find(host) else {
            throw FileOperationSafety.failure("Missing toolbar control: " + title)
        }
        return tip
    }

    /// Use the control's actual position, independent of button spacing and sidebar width.
    static func clickToolbarItem(_ title: String, in window: NSWindow, byID: Bool = false) throws {
        let tip = try toolbarItem(title, in: window, byID: byID)
        let point = tip.convert(NSPoint(x: tip.bounds.midX, y: tip.bounds.midY), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!)
        }
    }

    static func navigationTests(_ root: URL) async throws {
        let suite = "FiletileNavigationTest." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let entries = ["sidebar", "backfwd", "title", "space", "copy", "view"].map { ToolbarEntry(kind: $0) }
        defaults.set(try JSONEncoder().encode(entries), forKey: "toolbar.entries.v1")
        defaults.set(false, forKey: "toolbar.showLabels.v1")
        let live = ToolbarModel(defaults: defaults)
        let draft = ToolbarModel(draftOf: live)
        draft.restoreDefaults()
        try check(!draft.contains("sidebar") && !draft.contains("goTo") && draft.contains("search") && live.entries == entries
                  && ToolbarModel(defaults: defaults).entries == entries && !live.showLabels,
                  "resetting a toolbar draft cannot overwrite the saved custom layout")
        draft.toggle("sidebar")
        live.apply(draft)
        try check(ToolbarModel(defaults: defaults).entries == draft.entries && live.showLabels,
                  "committing the draft persists the edited layout and captions together")

        let dir = try folder(root, "Navigation 中文")
        let nested = try folder(dir, "Projects")
        let target = try folder(nested, "设计 资料")
        for i in 0..<18 { _ = try folder(dir, "Folder \(i)") }
        _ = try folder(dir, ".private")
        _ = try folder(dir, "Example.app")
        let file = try file(dir, "report.txt")
        let model = FolderNavigationModel(base: dir, showHidden: false)
        model.refresh()
        try await until("folder dropdown load") { !model.loading }
        try check(model.entries.count == 19 && model.entries.allSatisfy(\.directory), "folder dropdown lists all subfolders beyond twelve and excludes packages, files and hidden folders")
        let recent = RecentItems(defaults: defaults)
        model.browse(nested)
        try await until("nested folder dropdown") { !model.loading }
        try check(model.directory == nested && model.entries.map(\.url) == [target] && recent.folders.isEmpty, "browsing inside a dropdown does not record a visited folder")
        model.back()
        try await until("folder browser back") { !model.loading }
        try check(model.directory == dir && !model.canGoBack, "folder browser back restores its previous browsing location")
        model.edit(dir.path + "/report")
        try await until("typed file completion") { !model.loading }
        try check(model.entries.map(\.url) == [file], "typing a path still offers matching files")
        model.browse(nested); model.browse(dir)
        try await until("latest browsed directory") { !model.loading }
        try check(model.entries.contains { $0.url == nested } && !model.entries.contains { $0.url == target }, "rapid mouse browsing discards superseded directory results")
        model.browse(dir.appending(path: "Missing"))
        try await until("missing folder") { !model.loading }
        try check(model.error != nil && model.entries.isEmpty, "unavailable folders show an error without stale entries")
        model.browse(dir); model.stop()
        try await Task.sleep(for: .milliseconds(140))
        try check(!model.loading && model.entries.isEmpty, "closing folder navigation cancels pending reads")
        recent.record(dir, directory: true); recent.record(nested, directory: true); recent.record(dir, directory: true)
        try check(recent.folders == [dir, nested] && RecentItems(defaults: defaults).folders == [dir, nested], "recent folders deduplicate and persist in most-recent order")
        for i in 0..<25 { recent.record(dir.appending(path: "Folder \(i)"), directory: true) }
        try check(recent.folders.count == 20, "recent folder history has a bounded size")
        recent.clear()
        try check(RecentItems(defaults: defaults).folders.isEmpty, "clearing recent folders persists")

        defaults.set([nested.path, dir.path, nested.path], forKey: "recentFolders.v1")
        defaults.removeObject(forKey: "recentItems.v1")
        let mixed = RecentItems(defaults: defaults)
        try check(mixed.folders == [nested, dir], "upgrading imports existing recent folders in order without duplicates")
        mixed.record(file, directory: false); mixed.record(dir, directory: true)
        mixed.record(TrashLocation.home.appending(path: "private.txt"), directory: false)
        try check(mixed.items.map(\.path) == [dir.path, file.path, nested.path]
                  && RecentItems(defaults: defaults).items == mixed.items, "file and folder opens share a persistent history, excluding Trash")
        mixed.clearFolders()
        try check(mixed.items.map(\.path) == [file.path], "clearing Go To folders preserves recent files")
        for i in 0..<60 { mixed.record(dir.appending(path: "file-\(i)"), directory: false) }
        try check(mixed.items.count == 50, "sidebar history stays bounded")
        mixed.clear()
        try check(RecentItems(defaults: defaults).items.isEmpty && fm.fileExists(atPath: file.path),
                  "clearing mixed history never deletes files or resurrects old folders")

        let app = AppModel()
        defer { app.stop() }
        let left = PaneModel(url: dir), right = PaneModel(url: nested)
        app.groups[0].tabs = [left]; app.groups[1].tabs = [right]
        app.activeIndex = 1
        let action = FolderNavigationAction()
        var completed = false
        action.open(target, app: app, pane: right) { completed = true }
        try await until("right pane navigation") { !action.opening }
        try check(completed && right.currentURL == target && left.currentURL == dir, "opening a dropdown result navigates only its captured pane")
        completed = false
        action.open(dir, app: app, pane: right) { completed = true }
        app.activeIndex = 0
        try await until("changed active pane") { !action.opening }
        try check(!completed && right.currentURL == target && left.currentURL == dir, "switching panes cancels a pending dropdown destination")
        action.open(nested, app: app, pane: left) { completed = true }; action.stop()
        try await Task.sleep(for: .milliseconds(100))
        try check(!completed && left.currentURL == dir, "closing a dropdown prevents pending navigation")
        try await navigationUITests(app, root: dir, nested: nested, target: target)
        try await navigationWorkspaceUITests(root)
    }

    static func navigationWorkspaceUITests(_ root: URL) async throws {
        UserDefaults.standard.set(true, forKey: "folderAccessAsked")
        UserDefaults.standard.set(false, forKey: "showSidebar")
        let app = AppModel()
        app.sidebarVisibility = .detailOnly
        app.toolbarModel.entries = ["sidebar", "backfwd", "flex", "hidden", "terminal", "trash", "move", "info", "copyPath", "customize", "view", "search"].map { ToolbarEntry(kind: $0) }
        app.toolbarModel.showLabels = true
        app.active.navigate(to: root)
        let window = NSWindow(contentRect: NSRect(x: 150, y: 150, width: 1100, height: 700),
                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: ContentView(app: app))
        window.contentView = host
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        defer { app.showGoToFolder = false; window.orderOut(nil); window.contentView = nil; window.close(); app.stop() }
        try await Task.sleep(for: .milliseconds(600))
        host.layoutSubtreeIfNeeded()
        if let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appending(path: "navigation-workspace.png"))
        }
        app.activateGoToFolder()
        try await Task.sleep(for: .milliseconds(400))
        try check(app.showGoToFolder && NSApp.windows.contains { $0 !== window && $0.isVisible && String(describing: type(of: $0)).contains("Popover") },
                  "Go To opens from the complete workspace with a customized toolbar")
    }

    static func navigationUITests(_ app: AppModel, root: URL, nested: URL, target: URL) async throws {
        app.toolbarModel.entries = ["backfwd", "title", "flex", "view"].map { ToolbarEntry(kind: $0) }
        app.toolbarModel.showLabels = true
        let left = app.groups[0].current, right = app.groups[1].current
        left.navigate(to: nested); right.navigate(to: nested); app.activeIndex = 0
        let window = NSWindow(contentRect: NSRect(x: 150, y: 250, width: 1000, height: 500),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: VStack(spacing: 0) {
            CustomToolbar(app: app)
            HStack(spacing: 0) { PaneHeader(group: app.groups[0], app: app); PaneHeader(group: app.groups[1], app: app) }
            Spacer()
        }.background(Color(nsColor: .windowBackgroundColor)))
        window.contentView = host
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        defer { app.showGoToFolder = false; window.orderOut(nil); window.contentView = nil; window.close() }
        func click(_ window: NSWindow, x: CGFloat, fromTop: CGFloat) {
            let location = NSPoint(x: x, y: window.contentLayoutRect.height - fromTop)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = NSEvent.mouseEvent(with: type, location: location, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                              windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!
                window.sendEvent(event)
            }
        }
        func popover() -> NSWindow? {
            NSApp.windows.first { $0 !== window && $0.isVisible && String(describing: type(of: $0)).contains("Popover") }
        }
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(350))
        app.activateGoToFolder()
        try await until("folder browser opens") { app.showGoToFolder && popover() != nil }
        try check(app.showGoToFolder, "Go to Folder works without a dedicated button")
        try await Task.sleep(for: .milliseconds(350))
        try snapshotNavigationWindow(name: "go-to-popover")
        guard let browser = popover() else { throw FileOperationSafety.failure("Missing folder popover") }
        click(browser, x: 142, fromTop: 109)
        try await Task.sleep(for: .milliseconds(150))
        try snapshotNavigationWindow(name: "go-to-favorites")
        click(browser, x: 223, fromTop: 109)
        try await Task.sleep(for: .milliseconds(150))
        try snapshotNavigationWindow(name: "go-to-recent")
        click(browser, x: 65, fromTop: 109)
        // The fixture has one child; the right-hand disclosure browses without opening it.
        click(browser, x: 410, fromTop: 201)
        try await Task.sleep(for: .milliseconds(300))
        try check(left.currentURL == nested, "mouse disclosure leaves the current pane location unchanged")
        try snapshotNavigationWindow(name: "go-to-browsed")
        NSApp.appearance = NSAppearance(named: .darkAqua)
        try await Task.sleep(for: .milliseconds(100))
        try snapshotNavigationWindow(name: "go-to-dark")
        NSApp.appearance = NSAppearance(named: .aqua)
        app.showGoToFolder = false
        try await until("toolbar popover closed") { popover() == nil }
        // The location of a disclosure depends on which ancestors fit.
        let id = NSUserInterfaceItemIdentifier("breadcrumb-" + right.id.uuidString + ":" + nested.path)
        func disclosure(_ view: NSView) -> ToolbarHelpView? {
            if let tip = view as? ToolbarHelpView, tip.identifier == id, !tip.visibleRect.isEmpty { return tip }
            return view.subviews.lazy.compactMap(disclosure).first
        }
        try await until("right disclosure layout after popover closes") {
            host.layoutSubtreeIfNeeded()
            guard let tip = disclosure(host) else { return false }
            let frame = tip.convert(tip.bounds, to: nil)
            return frame.midX > window.contentLayoutRect.midX && frame.width > 0 && frame.width < 50
        }
        let tip = disclosure(host)!
        let rect = tip.convert(tip.bounds, to: nil)
        click(window, x: rect.midX, fromTop: window.contentLayoutRect.height - rect.midY)
        try await until("right breadcrumb popover") { app.active === right && popover() != nil }
        try await Task.sleep(for: .milliseconds(300))
        try check(app.active === right && popover() != nil, "mouse click on the right breadcrumb activates its pane and keeps its popover open")
        try snapshotNavigationWindow(name: "breadcrumb-popover")
        guard let breadcrumb = popover() else { throw FileOperationSafety.failure("Missing breadcrumb popover") }
        try check((try? toolbarItem("folder-open:" + target.path, in: breadcrumb, byID: true)) == nil &&
                  (try? toolbarItem("folder-browse:" + root.path, in: breadcrumb, byID: true)) == nil,
                  "the title menu omits children and subfolder disclosures")
        try clickToolbarItem("folder-open:" + root.path, in: breadcrumb, byID: true)
        try await until("mouse opens right parent folder") { right.currentURL.path == root.path && popover() == nil }
        try check(left.currentURL == nested, "opening a parent through the right title leaves the left pane unchanged")
    }

    static func snapshotNavigationWindow(name: String) throws {
        for window in NSApp.windows where window.isVisible && window.contentView != nil {
            guard let view = window.contentView, window.frame.width < 700 else { continue }
            view.layoutSubtreeIfNeeded()
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let url = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appending(path: name + ".png")
            try bitmap.representation(using: .png, properties: [:])!.write(to: url)
        }
    }
}
