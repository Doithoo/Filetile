import AppKit

extension Regression {
    static func renameSceneTests(window: NSWindow, app: AppModel, root: URL) async throws {
        let directory = try folder(root, "Rename Scene")
        let source = try file(directory, "这份报告.txt", "data")
        let renamed = directory.appending(path: "Edited.txt")
        let pane = app.active, other = app.groups.first { $0.current !== pane }!.current
        pane.navigate(to: directory)
        other.navigate(to: directory)
        window.makeKeyAndOrderFront(nil)
        try await until("same folder open twice") { !pane.loading && !other.loading && pane.items.count == 1 }
        func key(_ host: NSWindow, _ text: String, _ code: UInt16) {
            NSApp.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: host.windowNumber, context: nil,
                characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)!)
        }
        func clickTile() async throws {
            func tile(_ view: NSView) -> NSPoint? {
                if let surface = view as? IconFileDropView,
                   let rect = surface.menuFrames.first(where: { $0.key.url == source })?.value {
                    return surface.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
                }
                return view.subviews.lazy.compactMap(tile).first
            }
            guard let point = tile(window.contentView!) else { throw FileOperationSafety.failure("Missing file tile") }
            try await clickFieldArea(in: window, at: point)
            try check(pane.selection == [source] && app.active === pane, "clicked tile is selected in the active pane")
        }
        pane.mode = .gallery
        pane.selection = [source]
        try await Task.sleep(for: .milliseconds(400))
        try await clickTile()
        key(window, "\r", 36)
        try await until("Return sends rename command in " + pane.mode.title) { app.renameTarget == source }
        try await until("gallery Return opens single rename") { window.attachedSheet?.isKeyWindow == true && window.attachedSheet?.firstResponder is NSTextView }
        let sheet = window.attachedSheet!
        let editor = sheet.firstResponder as! NSTextView
        try await Task.sleep(for: .milliseconds(150))
        try check((editor.string as NSString).substring(with: editor.selectedRange()) == "这份报告",
                  "single rename initially selects the basename only")
        key(sheet, "\u{1b}", 53)
        try await until("Escape cancels gallery rename") { app.renameTarget == nil && window.attachedSheet == nil }
        try check(contents(source) == "data" && other.selection.isEmpty, "cancel keeps both panes intact")
        pane.mode = .icons
        try await Task.sleep(for: .milliseconds(400))
        try await clickTile()
        key(window, "\r", 36)
        try await until("Return sends rename command in " + pane.mode.title) { app.renameTarget == source }
        try await until("icon Return opens single rename") { window.attachedSheet?.isKeyWindow == true && window.attachedSheet?.firstResponder is NSTextView }
        let second = window.attachedSheet!
        let field = second.firstResponder as! NSTextView
        try await Task.sleep(for: .milliseconds(200))
        field.selectAll(nil)
        field.insertText("Edited.txt", replacementRange: field.selectedRange())
        try await until("typed a new name") { app.renameText == "Edited.txt" }
        key(second, "\r", 36)
        try await until("Return dismisses rename sheet") { window.attachedSheet == nil }
        try check(contents(renamed) == "data", "Return commits the edited name")
        try await until("refresh and reselect renamed item") {
            window.attachedSheet == nil && pane.selection == [renamed] && pane.sortedItems.first?.url == renamed
        }
        try check(contents(renamed) == "data" && other.selection.isEmpty, "the other list showing the file never takes over the rename")
        app.undo()
        try await until("undo single rename") { !app.historyBusy && contents(source) == "data" && !pane.loading }
        pane.mode = .list
        pane.selection = [source]
        try await Task.sleep(for: .milliseconds(240))
        app.beginRename([source])
        try await until("list editor in original pane") { window.firstResponder is NSTextView }
        try check(window.attachedSheet == nil && app.renamePaneID == pane.id, "list still renames in place")
        let inline = window.firstResponder as! NSTextView
        inline.insertText("Discarded", replacementRange: inline.selectedRange())
        key(window, "\u{1b}", 53)
        try await until("cancel inline rename") { app.renameTarget == nil }
        try check(contents(source) == "data", "cancel inline rename preserves original")
    }
}
