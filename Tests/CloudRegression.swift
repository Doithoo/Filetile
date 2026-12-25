import AppKit
import SwiftUI

extension Regression {
    /// Explicit opt-in only. Never open a developer's cloud drive in CI.
    static func localCloudTests() async throws {
        let paths = CloudPaths.current
        let app = AppModel()
        defer { app.stop() }
        let pane = app.active
        let startingURL = pane.currentURL
        let window = NSWindow(contentRect: NSRect(x: 70, y: 70, width: 920, height: 620),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: HStack(spacing: 0) {
            SidebarView(app: app).frame(width: 218)
            VStack(spacing: 0) {
                PaneHeader(group: app.activeGroup, app: app)
                FileListView(pane: pane, app: app)
            }
        }.background(Color(nsColor: .windowBackgroundColor)))
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil; window.close() }
        let store = CloudSidebar.shared
        try await until("iCloud sidebar") { !pane.loading && store.visible.contains { paths.isDrive($0.url) } }
        try await Task.sleep(for: .milliseconds(400))
        let title = L10n.tr("iCloud Drive")
        let status = L10n.tr("Show iCloud sync status")
        let tip = try toolbarItem(title, in: window)
        let original = NSEvent.mouseLocation
        defer { CGWarpMouseCursorPosition(CGPoint(x: original.x, y: NSScreen.screens[0].frame.maxY - original.y)) }
        func popover() -> NSWindow? {
            NSApp.windows.first { $0.isVisible && String(describing: type(of: $0)).contains("Popover") }
        }
        let before = tip.convert(tip.bounds, to: nil)
        try await hoverSidebarRow(tip, in: window)
        let action = try toolbarItem(status, in: window)
        try await hoverSidebarRow(action, in: window, overButton: true)
        let clicked = Date()
        try clickToolbarItem(status, in: window)
        try await until("sync popover refreshes metadata") {
            popover() != nil && (store.driveCheckedAt ?? .distantPast) >= clicked
        }
        try await Task.sleep(for: .milliseconds(300))
        try check(before == tip.convert(tip.bounds, to: nil) && pane.currentURL == startingURL,
                  "hovering and clicking sync keeps the iCloud title and current pane in place")
        guard let details = popover() else { throw FileOperationSafety.failure("Missing iCloud status") }
        let anchor = window.convertToScreen(action.convert(action.bounds, to: nil))
        try check(details.frame.minX >= anchor.midX && abs(details.frame.midY - anchor.midY) < 8,
                  "status opens beside the sync button")
        try await clickFieldArea(in: window, at: NSPoint(x: 4, y: 10))
        try await until("outside click dismisses iCloud status") { popover() == nil }
        try clickToolbarItem(title, in: window)
        try await until("iCloud row still opens the drive") { paths.isDrive(pane.currentURL) && !pane.loading }
        try await hoverSidebarRow(action, in: window, overButton: true)
        try clickToolbarItem(status, in: window)
        try await until("reopen status on selected drive") { popover() != nil }
        try await Task.sleep(for: .milliseconds(350))
        if let details = popover(), ProcessInfo.processInfo.environment["FILETILE_CAPTURE_SCREENSHOTS"] == "1" {
            snapshotLocalization(details, name: "cloud-status-\(L10n.language)")
        }
        let trash = try toolbarItem(L10n.tr("Open Trash from this Mac and connected disks in the selected pane."), in: window)
        try await hoverSidebarRow(trash, in: window)
        guard let opened = popover() else { throw FileOperationSafety.failure("Moving off the row closed the popover") }
        let escape = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: opened.windowNumber,
            context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)!
        NSApp.postEvent(escape, atStart: false)
        try await until("Escape dismisses status") { popover() == nil }
        try await Task.sleep(for: .milliseconds(200))
        try clickToolbarItem(status, in: window)
        try await Task.sleep(for: .milliseconds(600))
        try check(popover() == nil && before == tip.convert(tip.bounds, to: nil),
                  "after leaving the row and pressing Escape, the hidden button stops receiving clicks without shifting the title")
        let folders = pane.items.filter { paths.isAppRoot($0.url) }
        print("Cloud locations: \(store.visible.count), root items: \(pane.items.count), public app folders: \(folders.count), sync: \(store.visible.first?.sync ?? .unknown)")
        try check(pane.errorMessage == nil && pane.items.count == Set(pane.items.map(\.url)).count, "cloud listing has distinct file identities")
        if ProcessInfo.processInfo.environment["FILETILE_CAPTURE_SCREENSHOTS"] == "1" {
            snapshotLocalization(window, name: "cloud-local-\(L10n.language)")
        }
        @MainActor final class Probe { var menu: NSMenu? }
        let probe = Probe()
        let observer = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { notification in
            MainActor.assumeIsolated {
                guard let menu = notification.object as? NSMenu else { return }
                probe.menu = menu
                let timer = Timer(timeInterval: 0.15, target: menu, selector: #selector(NSMenu.cancelTrackingWithoutAnimation), userInfo: nil, repeats: false)
                RunLoop.main.add(timer, forMode: .eventTracking)
            }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        try await clickFieldArea(in: window, at: tip.convert(NSPoint(x: tip.bounds.midX, y: tip.bounds.midY), to: nil), right: true)
        try await until("right-click cloud menu") { probe.menu != nil }
        let titles = probe.menu?.items.map(\.title) ?? []
        try check([L10n.tr("Get Info"), L10n.tr("Remove from Sidebar"), L10n.tr("Open in New Tab"),
                   L10n.tr("Open in New Window"), L10n.tr("Copy Path"), L10n.tr("Reveal in Finder")].allSatisfy(titles.contains),
                  "native right-click on iCloud provides navigation, inspection and visibility commands")
        if let menu = probe.menu, let hide = menu.item(withTitle: L10n.tr("Remove from Sidebar")) {
            menu.performActionForItem(at: menu.index(of: hide))
            try await until("remove cloud row") { !store.visible.contains { paths.isDrive($0.url) } }
            try check(paths.isDrive(pane.currentURL) && !pane.items.isEmpty, "hiding the current cloud leaves its pane open")
            store.restore(paths.drive)
        }
        if let first = folders.first {
            pane.expand(first.url)
            try await until("app root expansion") { pane.loadingFolders.isEmpty }
            try check(pane.expanded.contains(first.url), "projected app folder expands inline")
            pane.selection = [first.url]
            pane.collapseAll()
            try check(pane.selection == [first.url] && !pane.canMoveSelectionToTrash, "collapse preserves a protected app-root selection")
            try check(!pane.canEditSelection && ToolCatalog.def("rename")?.isEnabled?(app) == false
                && CommandCatalog.all.first { $0.id == "moveTo" }?.isEnabled(app) == false,
                "toolbars and palette do not move or rename an app container")
            pane.open([first.url])
            try await until("open real documents folder") { pane.currentURL == first.url && !pane.loading }
            try check(pane.title == first.name, "app folder keeps its name on navigation")
            pane.goUp()
            try await until("up restores iCloud selection") { paths.isDrive(pane.currentURL) && !pane.loading && pane.selection.contains(first.url) }
            try check(!pane.canGoUp, "Up returns to iCloud, not a private app container")
            pane.selection = []
            try check(!pane.containsAppRoot, "changing the selection clears app folder restrictions")
        }
    }

    static func cloudTests(_ root: URL) async throws {
        let paths = CloudPaths(library: try folder(root, "Library"))
        let drive = try folder(paths.mobile, paths.drive.lastPathComponent)
        let desktop = try folder(drive, "Desktop")
        let docs = try folder(drive, "Documents")
        let regular = try folder(drive, "Photos")
        let projected = try folder(paths.mobile, "iCloud~example~Notes/Documents")
        let child = try file(projected, "Notes.txt")
        _ = try folder(paths.mobile, ".private~app/Documents")
        _ = try folder(paths.mobile, "iCloud~example~NoDocuments/Data")
        _ = try folder(paths.mobile, "iCloud~example~Link")
        try fm.createSymbolicLink(at: paths.mobile.appending(path: "iCloud~example~Link/Documents"), withDestinationURL: regular)
        let rows = try PaneModel.readDirectory(drive, hidden: true, paths: paths)
        try check(rows.count == 4 && Set(rows.map(\.url)) == [desktop, docs, regular, projected],
                  "cloud view combines only visible app containers and ordinary drive items, even with hidden files on")
        try check(rows.first { $0.url == desktop }?.name == L10n.tr("Desktop")
            && rows.first { $0.url == docs }?.name == L10n.tr("Documents")
            && rows.first { $0.url == projected }?.name == "iCloud~example~Notes",
            "drive presentation uses localized labels without substituting file paths")
        try check(paths.parent(of: projected).path == drive.path && paths.parent(of: child) == projected
            && paths.appRoot(containing: child) == projected && !paths.isAppRoot(docs) && !paths.isAppRoot(child),
            "only a projected document root has a virtual parent")
        let tree = try FolderExpansion.read(roots: rows, hidden: false, limits: .init())
        try check(tree.children[projected]?.map(\.url) == [child], "app documents expand from the original URL")

        let stub = try folder(paths.storage, "iCloud云盘-iCloudDrive (old)")
        _ = try file(stub, ".DS_Store")
        let mobile = try folder(paths.storage, "MacDroid-Phone")
        let personal = try folder(paths.storage, "OneDrive-Personal")
        let work = try folder(paths.storage, "OneDrive-Work")
        _ = try file(paths.storage, "unrelated")
        try fm.createSymbolicLink(at: paths.storage.appending(path: "iCloudDrive"), withDestinationURL: drive)
        let locations = CloudLocation.all(in: paths)
        try check(locations.first?.url == drive && locations.count == 4
            && Set(locations.map(\.url)) == [drive, mobile, personal, work],
            "cloud discovery skips mount stubs, links and non-folders without losing accounts")
        try check(Set(locations.map(\.name)).count == 4 && Set(locations.map(\.icon)).count == 3
            && locations.allSatisfy { NSImage(systemSymbolName: $0.icon, accessibilityDescription: nil) != nil },
            "cloud provider icons are available and multiple accounts remain distinguishable")
        let preserved = try file(stub, "Keep.txt")
        try check(CloudLocation.all(in: paths).contains { $0.url == stub }, "a populated iCloud archive is not mistaken for a stale mount")
        let store = CloudSidebar(paths: paths)
        store.start()
        defer { store.stop() }
        try await until("cloud discovery arrives") { store.visible.count == 5 }
        store.hide(stub)
        try check(store.visible.count == 4 && CloudSidebar(paths: paths).hidden.contains(stub.path)
            && contents(preserved) == "fixture", "hiding a sidebar location persists and leaves its files untouched")
        for drive in store.visible { store.hide(drive.url) }
        try check(store.visible.isEmpty && store.locations.count == 5, "all hidden locations remain available for restoration")
        for drive in store.locations { store.restore(drive.url) }
        try check(store.visible.count == 5 && CloudSidebar(paths: paths).hidden.isEmpty, "cloud visibility restores across windows and launches")
        let extra = try folder(paths.storage, "Dropbox")
        try await until("new cloud account appears without relaunch") { store.visible.contains { $0.url == extra } }
        try check(store.visible.count == 6, "new provider is discovered by filesystem notifications")
        try check(CloudSync(uploaded: true, current: true, active: false, problem: false) == .current
            && CloudSync(uploaded: true, current: true, active: true, problem: false) == .syncing
            && CloudSync(uploaded: true, current: true, active: false, problem: false, paused: true) == .paused
            && CloudSync(uploaded: true, current: true, active: true, problem: true) == .problem
            && CloudSync(uploaded: nil, current: true, active: false, problem: false).badge == nil
            && CloudSync(uploaded: true, current: false, active: false, problem: false).badge == nil,
            "a sync checkmark requires explicit cloud evidence and never overrides an error or active transfer")
    }
}
