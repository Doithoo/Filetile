import AppKit

extension Regression {
    static func globalSearchTests(window: NSWindow, app: AppModel, root: URL) async throws {
        let search = app.globalSearch
        let pane = app.active
        let toolbar = app.toolbarModel.entries
        let labels = app.toolbarModel.showLabels
        let folders = app.groups.map { $0.current.currentURL }
        defer {
            search.dismiss()
            app.toolbarModel.entries = toolbar
            app.toolbarModel.showLabels = labels
            pane.clearSearch()
        }

        func editor() -> NSTextView? {
            guard let text = window.firstResponder as? NSTextView,
                  let field = text.delegate as? NSTextField, field.identifier?.rawValue == "global-search" else { return nil }
            return text
        }
        func key(_ code: UInt16, _ characters: String) {
            window.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!)
        }
        let title = L10n.tr("Search This Mac")
        guard let menu = NSApp.mainMenu?.items.compactMap(\.submenu).first(where: { $0.item(withTitle: title) != nil }) else {
            throw FileOperationSafety.failure("Missing global search command")
        }
        try check(menu.item(withTitle: title)?.keyEquivalent == "f"
                  && menu.item(withTitle: L10n.tr("Search by Criteria…"))?.keyEquivalent.lowercased() == "f",
                  "workspace menu distinguishes global and pane search")
        pane.filter = "Projects"
        try clickToolbarItem("toolbar-global-search", in: window, byID: true)
        try await until("toolbar search expands and focuses") { editor() != nil }
        guard let input = editor() else { throw FileOperationSafety.failure("No global editor") }
        let term = "测试-" + UUID().uuidString
        input.insertText(term, replacementRange: input.selectedRange())
        try await until("composition reaches global search") { search.text == term }
        try check(pane.filter == "Projects" && app.groups.map { $0.current.currentURL } == folders && !app.showSearchPopup,
                  "typing in global search leaves local filters and folders untouched")
        try await Task.sleep(for: .milliseconds(350))
        try clickToolbarItem(L10n.tr("Clear Search"), in: window)
        try await until("clear leaves editor focused") { search.text.isEmpty && editor() != nil && !search.searching }
        key(53, "\u{1b}")
        try await until("escape collapses global search") { !search.isPresented && editor() == nil }
        try check(pane.filter == "Projects" && search.results.isEmpty && search.selected == nil,
                  "dismissal clears transient matches only")
        try await Task.sleep(for: .milliseconds(240))
        app.activateGlobalSearch()
        try await until("global search reopens") { editor() != nil }
        try await Task.sleep(for: .milliseconds(240))
        try await clickFieldArea(in: window, at: NSPoint(x: 300, y: 12))
        try check(editor() == nil, "A blank click releases the global editor during the collapse animation")
        try check(!search.isPresented && pane.filter == "Projects", "Dismissing global search keeps pane filters")
        try await Task.sleep(for: .milliseconds(200))
        app.toolbarModel.showLabels = false
        app.toolbarModel.entries.removeAll { $0.kind == "search" }
        window.setContentSize(NSSize(width: 760, height: 600))
        try await Task.sleep(for: .milliseconds(200))
        let shortcut = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: "f", charactersIgnoringModifiers: "f", isARepeat: false, keyCode: 3)!
        try check(NSApp.mainMenu?.performKeyEquivalent(with: shortcut) == true, "the menu handles Command-F")
        try await until("Command-F targets the focused workspace") { search.isPresented }
        try await until("keyboard command reveals a temporary search field") { editor() != nil }
        try await Task.sleep(for: .milliseconds(320))
        try check(!app.toolbarModel.contains("search") && (editor()?.visibleRect.width ?? 0) > 85,
                  "narrow toolbar provides room for search without changing saved items")
        try clickToolbarItem("magnifyingglass-" + pane.id.uuidString, in: window, byID: true)
        try await until("switch to pane criteria") { app.showSearchPopup && !search.isPresented }
        app.showSearchPopup = false
        app.toolbarModel.entries = toolbar
        app.toolbarModel.showLabels = labels
        window.setContentSize(NSSize(width: 1100, height: 700))
        try await Task.sleep(for: .milliseconds(300))
        let exact = try folder(root, "搜索样本")
        let prefix = try file(root, "搜索样本.pdf")
        let other = try file(root, "其他搜索样本.pdf")
        let batch = try GlobalSearch.matches(.init(paths: [other.path, prefix.path, exact.path, prefix.path],
                                                   truncated: false), term: "搜索样本")
        try check(batch.rows.map(\.url) == [exact, prefix, other] && batch.rows.allSatisfy { !$0.folder.isEmpty },
                  "toolbar matches rank exact names before prefixes and substrings with unique paths")
        if CommandLine.arguments.contains("--global-search-live") {
            try await liveGlobalSearch(window: window, app: app)
        }
    }

    /// Opt in on an indexed Mac. Both matches are outside the test window's panes.
    static func liveGlobalSearch(window: NSWindow, app: AppModel) async throws {
        let term = "星河计划-" + String(UUID().uuidString.prefix(8))
        let downloads = fm.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        let folder = try folder(downloads, term)
        defer { try? fm.removeItem(at: folder) }
        let document = try file(folder, term + " 会议纪要.txt")
        let search = app.globalSearch
        let pane = app.active
        let other = app.groups.last!.current.currentURL
        app.activateGlobalSearch()
        search.edit("Filetile-" + UUID().uuidString)
        search.edit(term)
        let expected = [folder.path, document.path]
        for _ in 0..<250 {
            if search.results.map({ $0.url.path }) == expected { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        try check(search.results.map { $0.url.path } == expected && search.selected?.path == folder.path && pane.filter == "Projects",
                  "live global search finds an indexed folder and a document outside both panes")
        try await Task.sleep(for: .milliseconds(400))
        window.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: "\u{f701}", charactersIgnoringModifiers: "\u{f701}", isARepeat: false, keyCode: 125)!)
        try check(search.selected?.path == document.path, "Down moves through global results")
        let button = try toolbarItem(L10n.tr("Show in Folder"), in: window)
        let point = button.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            NSApp.sendEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!)
        }
        try await until("clicking global result reveals item") { !search.isPresented && !pane.selection.isEmpty }
        try check((pane.selection.count == 1 && expected.contains(pane.selection.first!.path)) && app.groups.last!.current.currentURL == other,
                  "show in folder reveals the original only in the active pane")
        pane.goBack()
        try await until("Back restores pane search after revealing a global match") { pane.filter == "Projects" }
        app.activateGlobalSearch()
        try await until("open a fresh search field immediately after Back") {
            guard let editor = window.firstResponder as? NSTextView else { return false }
            return (editor.delegate as? NSTextField)?.identifier?.rawValue == "global-search" && editor.string.isEmpty
        }
        let editor = window.firstResponder as! NSTextView
        editor.insertText(term, replacementRange: editor.selectedRange())
        try await until("reopened editor accepts input") { search.text == term }
        for _ in 0..<250 {
            if search.selected?.path == folder.path || !search.isPresented || search.error != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        try check(search.isPresented && search.text == term, "the previous editor cannot close a new search after Back")
        try check(search.selected?.path == folder.path,
                  "reopened search finds the indexed folder (results: \(search.results.count), searching: \(search.searching))")
        window.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)!)
        try await until("open indexed folder with Return") { !search.isPresented && pane.currentURL.path == folder.path }
        try check(app.groups.last!.current.currentURL == other, "opening a global result only navigates the initiating pane")
        pane.goBack()
        try await until("restore filter after opening a match") { !pane.loading && pane.filter == "Projects" }
    }
}
