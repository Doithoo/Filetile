import SwiftUI
import AppKit

extension Regression {
    static func hoverSidebarRow(_ button: NSView, in window: NSWindow, overButton: Bool = false) async throws {
        window.acceptsMouseMovedEvents = true
        let row = button.convert(button.bounds, to: nil)
        let point = NSPoint(x: overButton ? row.midX : 42, y: row.midY)
        let screen = window.convertPoint(toScreen: point)
        CGWarpMouseCursorPosition(CGPoint(x: screen.x, y: NSScreen.screens[0].frame.maxY - screen.y))
        window.sendEvent(NSEvent.mouseEvent(with: .mouseMoved, location: point, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!)
        try await Task.sleep(for: .milliseconds(180))
    }

    static func sidebarToolbarTests(_ root: URL) async throws {
        try toolbarGroupingTests()
        try await toolbarEditorTests()
        let custom = ["info", "hidden", "terminal", "copyPath", "move", "trash", "customize", "view", "search"]
            .map { ToolbarEntry(kind: $0) }
        let compact = ToolbarMetrics(scale: 1, showsLabels: false)
        let wide = ToolbarLayout(entries: custom, metrics: compact, available: 800, expanded: false)
        try check(wide.visible.map { $0.entries.map(\.kind) } == [
            ["info", "hidden"], ["terminal", "copyPath"], ["move", "trash"], ["customize"], ["view"], ["search"]
        ], "custom order, including reversed pairs, keeps settings, view and search separate")
        let separated = ["hidden", "space", "info", "terminal", "flex", "copyPath"].map { ToolbarEntry(kind: $0) }
        let tight = ToolbarLayout(entries: separated, metrics: compact, available: 212, expanded: false)
        try check(tight.hidden.isEmpty && tight.visible.allSatisfy { $0.entries.count == 1 }
                  && !tight.visible.contains { $0.first.kind == "space" },
                  "even a collapsed spacer prevents unrelated regrouping")
        let partial = ToolbarLayout(entries: custom, metrics: compact, available: 385, expanded: false)
        try check(partial.visible.flatMap(\.entries) == Array(custom.prefix(5) + custom.suffix(2))
                  && partial.hidden == Array(custom[5...6]),
                  "overflow keeps a lone action usable and returns hidden actions in saved order")
        let narrowSearch = ToolbarLayout(entries: custom, metrics: compact, available: 200, expanded: true)
        try check(narrowSearch.visible.flatMap(\.entries) == [custom.last!] && narrowSearch.hidden == custom.dropLast()
                  && (140...146).contains(narrowSearch.searchWidth),
                  "on small panes the search field leaves space for the overflow button and panel")
        for scale in UIScale.factors {
            let metrics = ToolbarMetrics(scale: scale, showsLabels: false)
            let search = ToolbarLayout(entries: custom, metrics: metrics, available: 500 * scale, expanded: true)
            try check(search.visible.last?.first.kind == "search" && search.searchWidth >= 180 * scale
                      && search.visible.flatMap(\.entries).count + search.hidden.count == custom.count
                      && Set(search.visible.flatMap(\.entries) + search.hidden) == Set(custom),
                      "expanded search leaves every custom command reachable at scale \(scale)")
        }
        UserDefaults.standard.set("Favorites,Devices,Cloud,Shared,Searches,Tags", forKey: "sidebarOrder")
        UserDefaults.standard.set("Devices,Cloud,Shared,Searches,Tags", forKey: "sidebarCollapsed")
        let folder = try folder(root, "Sidebar toolbar")
        let trash = try self.folder(folder, "Trash fixture")
        let item = try file(trash, "Recovered document.txt")
        let app = AppModel()
        defer { app.stop() }
        // This host always shows its 210 pt sidebar. A prior navigation test
        // may have hidden it, which would reserve an extra restore button.
        app.sidebarVisibility = .all
        app.groups.forEach { $0.current.navigate(to: folder) }
        app.toolbarModel.entries = ["backfwd", "hidden", "info", "trash", "view", "search"].map { ToolbarEntry(kind: $0) }
        app.toolbarModel.showLabels = false
        let toolbar = app.toolbarModel.entries
        let favorites = app.favorites.urls
        let home = FileManager.default.homeDirectoryForCurrentUser
        let specialFolders = [
            "Applications": "square.grid.2x2", "Desktop": "menubar.dock.rectangle",
            "Documents": "doc", "Downloads": "arrow.down.circle", "Library": "books.vertical",
            "Movies": "film", "Music": "music.note", "Pictures": "photo", "Public": "person.2"
        ]
        for (name, symbol) in specialFolders.sorted(by: { $0.key < $1.key }) {
            let url = home.appending(path: name)
            let place = app.favorites.place(for: url)
            try check(place.icon == symbol && place.url == url && NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil,
                      "\(name) favorite uses an available dedicated native symbol without changing its destination")
            let ordinary = folder.appending(path: name)
            try check(app.favorites.place(for: ordinary).icon == "folder",
                      "ordinary folders named \(name) retain the regular folder symbol")
        }
        try check(app.favorites.place(for: URL(fileURLWithPath: "/Applications")).icon == "square.grid.2x2"
                  && app.favorites.place(for: home.appending(path: "Pictures/../Music")).icon == "music.note"
                  && app.favorites.urls == favorites,
                  "special icons recognize system Applications and normalized paths without rewriting favorites")
        app.activeIndex = 1
        let left = app.groups[0].current, right = app.groups[1].current
        let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 1200, height: 700),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: HStack(spacing: 0) {
            SidebarView(app: app, trashURL: trash).frame(width: 210)
            VStack(spacing: 0) {
                CustomToolbar(app: app)
                FileListView(pane: right, app: app)
            }
        }.background(Color(nsColor: .windowBackgroundColor)))
        window.contentView = host
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil; window.close() }
        func helpViews(_ view: NSView) -> [ToolbarHelpView] {
            (view as? ToolbarHelpView).map { [$0] } ?? view.subviews.flatMap(helpViews)
        }
        func help(_ prefix: String) -> ToolbarHelpView? {
            helpViews(host).first { $0.toolTip?.hasPrefix(prefix) == true }
        }
        func click(_ view: NSView) {
            guard let window = view.window else { return }
            let point = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!)
            }
        }
        try await Task.sleep(for: .milliseconds(500))
        func toolbarCenters() -> [String: CGFloat] {
            let tips = ["Back", "Show Hidden Files", "Get Info", "Move to Trash",
                        "View — ", "Search This Mac", "More Toolbar Actions", "Show Info Panel", "Hide Info Panel"]
            return Dictionary(uniqueKeysWithValues: tips.compactMap { label in
                guard let view = help(label) else { return nil }
                return (label, view.convert(view.bounds, to: host).midX)
            })
        }
        for width: CGFloat in [1200, 640, 620] {
            window.setContentSize(NSSize(width: width, height: 700))
            try await Task.sleep(for: .milliseconds(250))
            let before = toolbarCenters()
            app.toolbarModel.showLabels = true
            try await Task.sleep(for: .milliseconds(250))
            let after = toolbarCenters()
            let panel = app.showInfo ? "Hide Info Panel" : "Show Info Panel"
            try check(before["Search This Mac"] != nil && after["Search This Mac"] != nil
                      && ["Back", panel].allSatisfy { abs((before[$0] ?? -1) - (after[$0] ?? -2)) < 1 }
                      && (before["More Toolbar Actions"] != nil) == (width == 620)
                      && (after["More Toolbar Actions"] != nil) == (width != 1200),
                      "caption changes keep the navigation and inspector anchored and use compact space at width \(width)")
            if width == 1200 {
                guard let hidden = before["Show Hidden Files"], let info = before["Get Info"],
                      let trash = before["Move to Trash"], let labeledHidden = after["Show Hidden Files"],
                      let labeledInfo = after["Get Info"] else {
                    throw FileOperationSafety.failure("Missing toolbar action in a wide window")
                }
                try check(info - hidden >= 32 && info - hidden < trash - info && info - hidden < labeledInfo - labeledHidden,
                          "only related icons move closer, with individual hit targets and room for captions")
            }
            app.toolbarModel.showLabels = false
            try await Task.sleep(for: .milliseconds(250))
            let restored = toolbarCenters()
            try check(before.keys == restored.keys && before.allSatisfy { abs($0.value - restored[$0.key]!) < 1 }
                      && app.toolbarModel.entries == toolbar, "icon-only layout restores exact positions and saved identities")
        }
        window.setContentSize(NSSize(width: 1200, height: 700))
        try await Task.sleep(for: .milliseconds(120))
        try check(help("Get Info — Select") != nil && help("Move to Trash — Select") != nil,
                  "disabled icon-only toolbar actions expose native tooltips with selection guidance")
        try check(help("View — List View") != nil && help("Column View") == nil &&
                  PaneViewMode.allCases.allSatisfy { NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil },
                  "one view menu shows the active mode and every mode has a native symbol")
        try check(helpViews(host).allSatisfy { $0.hitTest(.zero) == nil },
                  "native tooltip views never intercept toolbar or sidebar clicks")
        try check(help("New Smart Folder…") != nil && help("New Tag…") != nil && help("Connect to Server") != nil,
                  "collapsed sidebar groups keep their add commands reachable")
        if let add = help("New Smart Folder…") {
            let original = NSEvent.mouseLocation
            defer { CGWarpMouseCursorPosition(CGPoint(x: original.x, y: NSScreen.screens[0].frame.maxY - original.y)) }
            let before = add.convert(add.bounds, to: host)
            try await hoverSidebarRow(add, in: window)
            try await hoverSidebarRow(add, in: window, overButton: true)
            click(add)
            try await until("hovered sidebar action opens its editor") { app.savedSearchDialog != nil }
            try check(before == add.convert(add.bounds, to: host) &&
                      UserDefaults.standard.string(forKey: "sidebarCollapsed")?.contains("Searches") == true,
                      "moving from a collapsed heading to its add button keeps the layout and disclosure stable")
            app.savedSearchDialog = nil
        }
        app.sidebarVisibility = .detailOnly
        try await until("restore button appears when a custom toolbar omits Sidebar") { help("Show Sidebar") != nil }
        click(help("Show Sidebar")!)
        try await until("restore button leaves a visible sidebar uncluttered") {
            app.sidebarVisibility == .all && help("Show Sidebar") == nil && help("Hide Sidebar") == nil
        }
        try check(app.toolbarModel.entries == toolbar, "restoring a hidden sidebar does not insert a saved toolbar item")
        guard let row = help("Open Trash from") else { throw FileOperationSafety.failure("Missing sidebar Trash button") }
        click(row)
        try await until("sidebar Trash opens") { right.currentURL == trash && !right.loading }
        try check(right.items.map(\.url) == [item] && left.currentURL == folder,
                  "sidebar Trash mouse click lists its contents in only the active pane")
        try check(app.favorites.urls == favorites && app.toolbarModel.entries == toolbar && !app.toolbarModel.showLabels,
                  "adding Trash and hover help preserves favorites and icon-only toolbar IDs and order")
        right.selection = [item]
        try await Task.sleep(for: .milliseconds(120))
        try check(help("Get Info")?.toolTip == "Get Info" && help("Move to Trash")?.toolTip == "Move to Trash",
                  "hover explanations update when a selection enables actions")
        guard let back = help("Back") else { throw FileOperationSafety.failure("Missing Back button") }
        click(back)
        try await until("Trash back navigation") { right.currentURL == folder }
        try check(right.currentURL == folder && left.currentURL == folder,
                  "leaving Trash through Back restores the previous folder")
        guard let hidden = help("Show Hidden Files") else { throw FileOperationSafety.failure("Missing hidden-files button") }
        click(hidden)
        try await until("dynamic hidden tooltip") { help("Hide Hidden Files") != nil }
        try check(right.showHidden, "a tooltip-bearing toggle remains clickable and describes its next action")
        @MainActor final class MenuProbe {
            var tracked: NSMenu?
        }
        func choose(_ mode: PaneViewMode) async throws {
            try await Task.sleep(for: .milliseconds(400))
            let previous = right.mode
            let button = try toolbarItem("View — " + previous.title, in: window)
            let probe = MenuProbe()
            let observation = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification,
                object: nil, queue: .main) { notification in
                MainActor.assumeIsolated {
                    guard let menu = notification.object as? NSMenu else { return }
                    probe.tracked = menu
                    let cancel = Timer(timeInterval: 0.16, target: menu,
                        selector: #selector(NSMenu.cancelTrackingWithoutAnimation), userInfo: nil, repeats: false)
                    RunLoop.main.add(cancel, forMode: .eventTracking)
                }
            }
            defer { NotificationCenter.default.removeObserver(observation) }
            click(button)
            try await until("view menu opens on click from " + previous.title) { probe.tracked != nil }
            guard let menu = probe.tracked, let option = menu.item(withTitle: mode.title) else {
                throw FileOperationSafety.failure("Missing view option: " + (probe.tracked?.items.map(\.title).joined(separator: ", ") ?? ""))
            }
            try check(menu.item(withTitle: previous.title)?.state == .on && menu.items.filter { $0.state == .on }.count == 1
                      && option.keyEquivalent == String(mode.key), "view menu marks the previous choice and shows the shortcut for " + mode.title)
            menu.performActionForItem(at: menu.index(of: option))
            try await until("switch via toolbar to " + mode.title) { right.mode == mode && help("View — " + mode.title) != nil }
            try check(left.mode == .list, "changing the toolbar view leaves the sibling pane alone")
        }
        try await choose(.icons)
        try await choose(.gallery)
        try await choose(.list)
        try check(right.treeActive, "returning to list restores folder expansion")
        try check(TrashLocation.isRoot(TrashLocation.home)
                  && TrashLocation.contains(TrashLocation.home.appending(path: "Nested/file.txt"))
                  && !TrashLocation.contains(TrashLocation.home.deletingLastPathComponent().appending(path: ".Trash-other")),
                  "Trash detection respects folder boundaries and descendants")
        let external = URL(fileURLWithPath: "/Volumes/Fixture/.Trashes/\(getuid())")
        try check(TrashLocation.isRoot(external) && !TrashLocation.isRoot(URL(fileURLWithPath: "/Volumes/Fixture/.Trashes/\(getuid() + 1)")),
                  "external-disk Trash detection is limited to the current user")
        let titled = PaneModel(url: TrashLocation.home)
        defer { titled.stop() }
        try check(titled.title == "Trash", "Trash tabs use a readable title instead of a hidden-folder name")

        let revisited = try self.folder(folder, "revisit")
        RecentItems.shared.record(revisited, directory: true)
        guard let recents = help("Show files and folders recently opened") else { throw FileOperationSafety.failure("Missing Recents button") }
        click(recents)
        try await until("sidebar opens Recents in the pane") { right.isRecents && !right.loading && right.items.contains { $0.url == revisited } }
        try check(!NSApp.windows.contains { $0.isVisible && String(describing: type(of: $0)).contains("Popover") }
                  && left.currentURL == folder && right.title == "Recents", "Recents uses the active pane without opening a popover")
        RecentItems.shared.record(item, directory: false)
        try await until("visible Recents responds to a file open") { right.sortedItems.first?.url == item }
        try check(right.sortedItems.first?.folder.isEmpty == false && right.sortedItems.contains { $0.url == revisited },
                  "files and folders share one table in visit order with real parent paths")
        try check(PaneSnapshot(right).makePane().isRecents && !FileCreation.canCreate(in: right.currentURL),
                  "Recents restores as a virtual location and cannot receive background file creation")
        right.open([revisited])
        try await until("recent folder opens in active pane") { right.currentURL == revisited && !right.loading }
        try check(left.currentURL == folder, "opening a recent folder affects only the active pane")
        right.goBack()
        try await until("return to Recents") { right.isRecents && !right.loading }
        right.goBack()
        try check(right.currentURL == folder, "Back through Recents returns to the original directory")
        right.goForward()
        try await until("forward to Recents") { right.isRecents && !right.loading }
        RecentItems.shared.clear()
        try await until("cleared Recents pane empties") { right.sortedItems.isEmpty && !right.loading }
        try check(fm.fileExists(atPath: revisited.path) && fm.fileExists(atPath: item.path), "clearing the pane preserves real items")
        right.goBack()

        let domain = "Filetile.TagLibraryTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.set(["项目 alpha": 2], forKey: "tags.colors.v1")
        let store = TagStore(defaults: defaults)
        store.add("  项目 Alpha  ")
        store.add("项目 ALPHA")
        store.add("Red")
        store.add("  ")
        store.remember(["项目 Alpha", "合同"])
        try check(store.custom == ["项目 Alpha", "合同"] && TagStore.validName("a\nb") == nil,
                  "named tags accept Chinese, trim whitespace and reject duplicate or invalid names")
        try check(TagRGB(store.color(for: "项目 ALPHA")!)?.hex == "#34C759", "migrate existing named tag colours from palette indexes")
        store.setColor(TagRGB(hex: "12ABEF"), for: "Red")
        try check(store.sidebar.first { $0.name == "项目 Alpha" }?.color == TagStore.swatch(2)
                  && store.color(for: "Red") == TagStore.swatch(6), "custom colours do not redefine standard labels")
        let badgeView = TagBadgesView(names: ["Red", "项目 Alpha", "合同"], scale: 1, store: store)
        try check(badgeView.badges.map(\.isDot) == [true, false, false]
                  && badgeView.badges[1].tint == TagStore.swatch(2) && badgeView.badges[2].tint == nil,
                  "coloured and neutral custom tags retain their names alongside standard dots")
        // A prior release hid this tag. Upgrading must not turn that choice into a file edit.
        defaults.set(["合同"], forKey: "tags.custom")
        defaults.set(["项目 Alpha"], forKey: "tags.removed")
        let taggedFile = try file(folder, "tagged fixture.txt")
        try check(FinderTags.read(taggedFile).isEmpty, "creating a catalog entry does not tag files")
        let applied = FinderTags.apply(.add(aliases: ["项目 Alpha"], name: "项目 Alpha"), to: [taggedFile])
        try check(applied.failed.isEmpty && FinderTags.read(taggedFile).contains("项目 Alpha"),
                  "custom tag assignments are readable as native Finder metadata")
        let restored = TagStore(defaults: defaults)
        restored.remember(["项目 alpha"])
        try check(restored.sidebar.count == 8 && restored.catalog(matching: "alpha").map(\.name) == ["项目 Alpha"],
                  "hidden tags survive relaunch and remain searchable without reappearing in the sidebar")
        try check(restored.catalog(matching: "alpha").first?.color == TagStore.swatch(2),
                  "colour persists for hidden tags across relaunch")
        let teal = TagRGB(hex: "  #1a9f85  ")
        restored.setColor(teal, for: "项目 ALPHA")
        let reopened = TagStore(defaults: defaults)
        try check(teal?.hex == "#1A9F85" && reopened.catalog(matching: "alpha").first?.color.flatMap(TagRGB.init) == teal
                  && TagRGB(hex: "#000000")?.value == 0 && TagRGB(hex: "FFFFFF")?.value == 0xffffff
                  && ["+", "#1a9", "0x1234", "#zzzzzz", "#12345678"].allSatisfy { TagRGB(hex: $0) == nil },
                  "arbitrary sRGB colours round-trip across launches, validate input and support black and white")
        restored.setColor(nil, for: "项目 alpha")
        try check(TagStore(defaults: defaults).color(for: "项目 Alpha") == nil && FinderTags.read(taggedFile).contains("项目 Alpha"),
                  "clearing a colour leaves the file tag in place")
        restored.add("项目 alpha")
        try check(restored.sidebar.count == 9 && restored.all.count == 9, "a hidden tag can be pinned again without duplication")
        let deleteName = "Filetile-delete-" + UUID().uuidString
        let taggedFolder = try self.folder(folder, "tag deletion fixture")
        let untouched = try file(folder, "other tag only.txt")
        restored.add(deleteName)
        restored.setColor(teal, for: deleteName)
        for url in [taggedFile, taggedFolder, untouched] {
            _ = FinderTags.apply(.add(aliases: ["Keep"], name: "Keep"), to: [url])
        }
        let marked = FinderTags.apply(.add(aliases: [deleteName], name: deleteName), to: [taggedFile, taggedFolder])
        restored.recordAssignments(marked)
        let known = restored.beginDeletion(deleteName.uppercased()) ?? []
        try check(Set(known.map(\.path)) == Set([taggedFile.path, taggedFolder.path]) &&
                  restored.existingName(deleteName) == nil && restored.catalog(matching: deleteName).isEmpty &&
                  restored.color(for: deleteName) == nil && restored.beginDeletion("Red") == nil,
                  "confirming deletion retires only the custom name and includes explicitly tagged non-indexed items")
        let failures = await restored.indexedCleanup(deleteName, known: known + [untouched])
        let afterDelete = TagStore(defaults: defaults)
        afterDelete.remember([deleteName.uppercased()])
        try check(failures.isEmpty && afterDelete.existingName(deleteName) == nil &&
                  FinderTags.read(taggedFile).sorted() == ["Keep", "项目 Alpha"].sorted() &&
                  FinderTags.read(taggedFolder) == ["Keep"] && FinderTags.read(untouched) == ["Keep"],
                  "deleting a tag updates real folder and file metadata without touching unrelated tags or items")
        _ = FinderTags.write(["Keep", deleteName], to: taggedFolder)
        let retry = await afterDelete.clean(afterDelete.deleted, urls: [taggedFolder])
        try check(retry.failed.isEmpty && FinderTags.read(taggedFolder) == ["Keep"],
                  "a previously unavailable item's deleted tag is cleaned after relaunch")
        afterDelete.add(deleteName)
        _ = FinderTags.write([deleteName], to: taggedFolder)
        _ = await afterDelete.clean([deleteName.lowercased()], urls: [taggedFolder])
        try check(afterDelete.existingName(deleteName) == deleteName && FinderTags.read(taggedFolder) == [deleteName],
                  "explicit recreation ends deferred cleanup for the name")
        UserDefaults.standard.set("Tags,Favorites,Devices,Cloud,Shared,Searches", forKey: "sidebarOrder")
        UserDefaults.standard.set("Devices,Cloud,Shared,Searches", forKey: "sidebarCollapsed")
        try await until("sidebar exposes catalog and creation actions") { help("All Tags") != nil && help("New Tag…") != nil }
        click(help("All Tags")!)
        try await until("open tag catalog") { right.isAllTags }
        try check(right.title == "All Tags" && !right.loading && right.items.isEmpty && right.selection.isEmpty
                  && !FileCreation.canCreate(in: right.currentURL) && left.currentURL == folder,
                  "All Tags is a virtual location in the active pane only")
        right.showTag("项目 Alpha")
        let snapshot = PaneSnapshot(right).makePane()
        defer { snapshot.stop() }
        try check(snapshot.tagFilter == "项目 Alpha" && snapshot.currentURL == PaneModel.allTagsURL,
                  "a tag opened from the catalog survives workspace restoration")
        right.goBack()
        try check(right.isAllTags && PaneSnapshot(right).makePane().isAllTags, "Back and session restore preserve the catalog")
        right.goForward()
        try check(right.tagFilter == "项目 Alpha", "Forward restores tag results")
        right.goBack()
        right.goBack()
        try check(right.currentURL == folder && right.tagFilter == nil, "Back leaves the catalog for the original folder")

        // Render the real sidebar with the new symbols using only the test app's preferences.
        app.favorites.insert(specialFolders.keys.sorted().map { home.appending(path: $0) }, before: nil)
        try await Task.sleep(for: .milliseconds(150))
        host.layoutSubtreeIfNeeded()
        if let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appending(path: "sidebar-trash-toolbar.png"))
        }
    }
}
