import AppKit
import SwiftUI

extension Regression {
    /// Opt-in visual fixtures; only the test host overrides accessibility settings.
    static func captureWorkspaceAppearance(app: AppModel, root: URL, window: NSWindow) async throws {
        let inbox = try folder(root, "Inbox"), library = try folder(root, "Library")
        let note = try file(inbox, "Design review — December.md")
        _ = try file(inbox, "Meeting notes.txt")
        _ = try folder(inbox, "Reference")
        _ = try folder(library, "Design")
        _ = try folder(library, "Photography")
        _ = try file(library, "Reading list.txt")
        app.activeIndex = 0
        app.groups[0].current.navigate(to: inbox)
        app.groups[1].current.navigate(to: library)
        app.favorites.insert([inbox, library], before: nil)
        app.toolbarModel.entries = ["sidebar", "backfwd", "flex", "hidden", "info", "copyPath", "terminal", "move", "trash", "customize", "view", "search"].map { ToolbarEntry(kind: $0) }
        app.toolbarModel.showLabels = false
        app.sidebarVisibility = .all
        app.showInfo = true
        window.setContentSize(NSSize(width: 1240, height: 680))
        try await until("dual-pane appearance fixture loaded") { app.groups[0].current.items.contains { $0.url == note } }
        app.active.selection = [note]
        // Keep the WindowGroup hosting the test task alive while swapping preview environments.
        let preview = NSWindow(contentRect: window.frame, styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                               backing: .buffered, defer: false)
        preview.isReleasedWhenClosed = false
        preview.titleVisibility = .hidden
        preview.titlebarAppearsTransparent = true
        defer { preview.close() }
        let output = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        for (name, appearance, solid, contrast) in [
            ("light", NSAppearance.Name.aqua, false, ColorSchemeContrast.standard),
            ("labels", .aqua, false, .standard), ("dark", .darkAqua, false, .standard), ("reduced", .aqua, true, .standard),
            ("contrast", .accessibilityHighContrastDarkAqua, false, .increased)
        ] {
            app.toolbarModel.showLabels = name == "labels"
            preview.contentView = NSHostingView(rootView: ContentView(app: app)
                .environment(\._accessibilityReduceTransparency, solid)
                .environment(\._colorSchemeContrast, contrast))
            preview.appearance = NSAppearance(named: appearance)
            preview.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .milliseconds(400))
            try capture(name)
            if name == "labels" || name == "light" {
                // Verify hover against the same glass and caption before/after moving the pointer.
                let original = NSEvent.mouseLocation
                func move(to point: NSPoint) {
                    CGWarpMouseCursorPosition(CGPoint(x: point.x, y: NSScreen.screens[0].frame.maxY - point.y))
                }
                defer { move(to: original) }
                preview.acceptsMouseMovedEvents = true
                let targets = name == "light"
                    ? [("back", L10n.tr("Back")), ("path", L10n.tr("Copy Path"))]
                    : [("sidebar", L10n.tr("Hide Sidebar")), ("view", L10n.tr("View") + " — " + PaneViewMode.list.title), ("forward", L10n.tr("Forward"))]
                for (suffix, title) in targets {
                    if suffix == "forward" {
                        try clickToolbarItem(L10n.tr("Back"), in: preview)
                        try await until("Forward available after Back") { app.active.canGoForward && !app.active.loading }
                    }
                    let tip = try toolbarItem(title, in: preview)
                    let point = tip.convert(NSPoint(x: tip.bounds.midX, y: tip.bounds.midY), to: nil)
                    move(to: preview.convertPoint(toScreen: point))
                    preview.sendEvent(NSEvent.mouseEvent(with: .mouseMoved, location: point, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: preview.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!)
                    try await Task.sleep(for: .milliseconds(200))
                    try capture("hover-" + suffix)
                    if suffix == "forward" {
                        try clickToolbarItem(title, in: preview)
                        try await until("Forward restores Inbox") { app.active.currentURL == inbox && !app.active.loading }
                    }
                }
                if name == "light" {
                    for (suffix, label) in [("shared", "Connect to Server"), ("smart", "New Smart Folder…"), ("tags", "New Tag…")] {
                        let add = try toolbarItem(L10n.key(label), in: preview)
                        try await hoverSidebarRow(add, in: preview)
                        try capture("sidebar-" + suffix)
                    }
                    let add = try toolbarItem(L10n.tr("New Tag…"), in: preview)
                    try await hoverSidebarRow(add, in: preview, overButton: true)
                    try capture("sidebar-add")
                }
            }
        }
        // Exercise the shipping defaults, not just the customized visual fixture.
        app.toolbarModel.restoreDefaults()
        app.showInfo = false
        app.dropStack = [note, inbox, library] + (1...5).map { inbox.appending(path: "Sample-\($0).pdf") }
        app.active.selection.removeAll()
        _ = FinderTags.write(["Red", "Review"], to: note)
        app.active.load()
        preview.contentView = NSHostingView(rootView: ContentView(app: app))
        preview.appearance = NSAppearance(named: .aqua)
        preview.setContentSize(NSSize(width: 1100, height: 690))
        preview.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .milliseconds(500))
        try capture("defaults")
        app.activateGlobalSearch()
        try await Task.sleep(for: .milliseconds(360))
        try capture("search-expanded")
        app.globalSearch.edit("TextEdit.app")
        try await Task.sleep(for: .milliseconds(1100))
        try capture("search-results")
        app.globalSearch.dismiss()
        try await Task.sleep(for: .milliseconds(240))
        app.active.filter = "Design"
        preview.setContentSize(NSSize(width: 800, height: 580))
        try await Task.sleep(for: .milliseconds(400))
        try capture("narrow-filter")

        // A saved five-column layout must fit without losing the rounded edges
        // to an unintended horizontal scroll range. Then exercise actual overflow.
        app.active.filter = ""
        app.toolbarModel.showLabels = false
        app.dropStack = []
        let columns = ListColumnLayout(visible: ["tags", "modified", "kind", "size"],
            order: ListColumnLayout.standardOrder, widths: ["modified": 121, "kind": 80, "size": 73], manual: true)
        for group in app.groups {
            group.current.setColumnLayout(columns, at: group.current.columnLocation)
        }
        preview.setContentSize(NSSize(width: 1400, height: 640))
        try await Task.sleep(for: .milliseconds(350))
        func tables(in view: NSView) -> [QLTableView] {
            if let table = view as? QLTableView { return [table] }
            return view.subviews.flatMap(tables)
        }
        let lists = tables(in: preview.contentView!)
        guard let left = lists.first(where: { $0.qlSource?.parent.pane === app.active }) else {
            throw FileOperationSafety.failure("Missing file list")
        }
        try check(lists.count == 2 && lists.allSatisfy { $0.bounds.width <= $0.visibleRect.width + 0.5 },
                  "saved columns and native insets fit both panes")
        preview.makeFirstResponder(left)
        left.selectRowIndexes([1], byExtendingSelection: false)
        try await Task.sleep(for: .milliseconds(250))
        try capture("five-columns")
        preview.setContentSize(NSSize(width: 1050, height: 640))
        try await Task.sleep(for: .milliseconds(300))
        left.selectRowIndexes([1, 2], byExtendingSelection: false)
        left.scroll(NSPoint(x: 65, y: 0))
        try await Task.sleep(for: .milliseconds(250))
        try check(left.visibleRect.minX > 0 && left.selectedRowIndexes.count == 2,
                  "wide columns still scroll horizontally with a contiguous selection")
        try capture("wide-columns")
        UserDefaults.standard.set(false, forKey: "striped")
        try await until("alternating backgrounds switched off") { lists.allSatisfy { !$0.usesAlternatingRowBackgroundColors } }
        try capture("unstriped")
        UserDefaults.standard.removeObject(forKey: "striped")

        // Capture mixed single/multi-tab headers, including their native popover.
        preview.setContentSize(NSSize(width: 1280, height: 600))
        let group = app.groups[0]
        group.newTab(at: library)
        group.newTab(at: URL(fileURLWithPath: "/"))
        try await Task.sleep(for: .milliseconds(400))
        let headers = tables(in: preview.contentView!).map { $0.convert($0.bounds, to: nil).maxY }
        try check(headers.count == 2 && abs(headers[0] - headers[1]) < 1, "mixed headers align the lists")
        try capture("tabs")
        try clickToolbarItem("tab-title-" + group.current.id.uuidString, in: preview, byID: true)
        try await Task.sleep(for: .milliseconds(200))
        try check((try? toolbarItem("breadcrumb-" + group.current.id.uuidString + ":/", in: preview, byID: true)) == nil &&
                  !NSApp.windows.contains { $0.isVisible && String(describing: type(of: $0)).contains("Popover") },
                  "a volume root has no arrow or empty title menu")
        try clickToolbarItem("tab-title-" + group.tabs[1].id.uuidString, in: preview, byID: true)
        try await until("mixed header tab clicked") { group.selected == 1 }
        try await Task.sleep(for: .milliseconds(200))
        try check(!NSApp.windows.contains { $0.isVisible && String(describing: type(of: $0)).contains("Popover") },
                  "selecting a tab leaves its folder menu closed")
        try clickToolbarItem("tab-title-" + group.current.id.uuidString, in: preview, byID: true)
        try await until("active tab presents folder menu") {
            NSApp.windows.contains { $0.isVisible && String(describing: type(of: $0)).contains("Popover") }
        }
        try await Task.sleep(for: .milliseconds(400))
        guard let popup = NSApp.windows.first(where: { $0.isVisible && String(describing: type(of: $0)).contains("Popover") }) else {
            throw FileOperationSafety.failure("Missing folder menu")
        }
        try capture("folder-menu", target: popup)

        func capture(_ name: String, target: NSWindow = preview) throws {
            let url = output.appendingPathComponent("workspace-glass-" + name + ".png")
            // WindowServer includes composited glass and vibrancy omitted from view.cacheDisplay.
            let capture = Process()
            capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-x", "-o", "-l", String(target.windowNumber), url.path]
            try capture.run(); capture.waitUntilExit()
            try check(capture.terminationStatus == 0 && NSImage(contentsOf: url) != nil,
                      "captured real workspace in " + name + " appearance")
        }
    }
}
