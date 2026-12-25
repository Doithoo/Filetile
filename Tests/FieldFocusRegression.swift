import AppKit

extension Regression {
    // Route clicks through NSApplication, including its local mouse monitors.
    static func clickFieldArea(in window: NSWindow, at point: NSPoint, right: Bool = false) async throws {
        for type: NSEvent.EventType in right ? [.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!
            NSApp.postEvent(event, atStart: false)
        }
        try await Task.sleep(for: .milliseconds(100))
    }

    static func fieldFocusTests(window: NSWindow, app: AppModel, root: URL) async throws {
        func fields(_ view: NSView) -> [NSTextField] {
            if let field = view as? NSTextField, field.isEditable, !field.visibleRect.isEmpty { return [field] }
            return view.subviews.flatMap(fields)
        }
        func position(_ field: NSTextField) -> NSPoint {
            field.convert(NSPoint(x: field.bounds.midX, y: field.bounds.midY), to: nil)
        }
        func edit(_ field: NSTextField, in target: NSWindow, text: String) async throws {
            try await clickFieldArea(in: target, at: position(field))
            guard let editor = field.currentEditor() as? NSTextView else {
                throw FileOperationSafety.failure("Click did not focus the input")
            }
            editor.insertText(text, replacementRange: NSRange(location: 0, length: (editor.string as NSString).length))
            try await until("text reaches the field") { field.stringValue == text }
        }
        let pane = app.active
        guard let workspace = window.contentView else { throw FileOperationSafety.failure("Missing workspace") }
        for tags in [false, true] {
            if tags { pane.navigate(to: PaneModel.allTagsURL) }
            app.activateSearch()
            try await until("search autofocus") { (window.firstResponder as? NSTextView)?.delegate is NSTextField }
            try await Task.sleep(for: .milliseconds(240))
            guard let name = (window.firstResponder as? NSTextView)?.delegate as? NSTextField else {
                throw FileOperationSafety.failure("No search input")
            }
            try await edit(name, in: window, text: "设计")
            let center = position(name)
            let blank = NSPoint(x: center.x + 80, y: center.y + 35)
            try await clickFieldArea(in: window, at: blank)
            try check(name.currentEditor() == nil && name.stringValue == "设计" && app.showSearchPopup && pane.filter.isEmpty,
                      "\(tags ? "Tag filter" : "Criteria search") releases focus without applying or clearing the draft")
            try await clickFieldArea(in: window, at: center)
            try check(name.currentEditor() != nil, "Clicking back into a search preserves editability")
            if !tags {
                try await until("criteria form fields appear") { fields(workspace).count >= 4 }
                let sizes = fields(workspace).sorted { position($0).y < position($1).y }
                try await edit(sizes[0], in: window, text: "24")
                try await clickFieldArea(in: window, at: blank, right: true)
                try check(sizes[0].currentEditor() == nil && sizes[0].stringValue == "24" && app.showSearchPopup,
                          "Right-clicking outside grouped size fields retains their filter")
            }
            app.showSearchPopup = false
            try await Task.sleep(for: .milliseconds(180))
            if tags { pane.goBack() }
        }

        let items = [try file(root, "one.txt"), try file(root, "two.txt")]
        app.batchRename = items
        try await until("batch rename sheet") { window.attachedSheet?.isKeyWindow == true }
        guard let sheet = window.attachedSheet, let content = sheet.contentView else {
            throw FileOperationSafety.failure("No batch rename sheet")
        }
        try await until("batch rename fields") { fields(content).count == 6 }
        let inputs = fields(content).sorted { position($0).y > position($1).y }
        try await edit(inputs[0], in: sheet, text: "设计-[N]")
        try await clickFieldArea(in: sheet, at: NSPoint(x: 10, y: position(inputs[0]).y))
        try check(inputs[0].currentEditor() == nil && inputs[0].stringValue == "设计-[N]",
                  "Batch rename releases its template editor without changing the template")
        try await edit(inputs[2], in: sheet, text: "one")
        try await edit(inputs[3], in: sheet, text: "three")
        try await clickFieldArea(in: sheet, at: NSPoint(x: 10, y: position(inputs[3]).y))
        try check(inputs.allSatisfy { $0.currentEditor() == nil } && inputs[2].stringValue == "one"
                  && inputs[3].stringValue == "three" && items.allSatisfy { fm.fileExists(atPath: $0.path) },
                  "Find and Replace switch in one click and blank space never applies the rename")
        app.batchRename = nil
        try await until("batch sheet closes") { window.attachedSheet == nil }

        app.savedSearchDialog = SavedSearch.draft(in: pane)
        try await Task.sleep(for: .milliseconds(220))
        try await until("smart folder editor") { fields(workspace).count >= 5 }
        let rule = fields(workspace).sorted { position($0).y > position($1).y }[1]
        try await edit(rule, in: window, text: "smart")
        try await clickFieldArea(in: window, at: NSPoint(x: position(rule).x, y: position(rule).y + 19))
        try check(rule.currentEditor() == nil && rule.stringValue == "smart" && app.savedSearchDialog != nil,
                  "A click between smart folder rules keeps the unsaved filter")
        app.savedSearchDialog = nil
        try await Task.sleep(for: .milliseconds(180))

        app.showPalette = true
        try await until("palette autofocus") { (window.firstResponder as? NSTextView)?.delegate is NSTextField }
        try await Task.sleep(for: .milliseconds(210))
        guard let query = (window.firstResponder as? NSTextView)?.delegate as? NSTextField else {
            throw FileOperationSafety.failure("No action search input")
        }
        try await edit(query, in: window, text: "no-such-command-123")
        let prompt = position(query)
        try await clickFieldArea(in: window, at: NSPoint(x: prompt.x, y: prompt.y - 55))
        try check(app.showPalette && query.currentEditor() == nil && query.stringValue == "no-such-command-123",
                  "Blank palette results release the caret without running a command")
        app.showPalette = false
        try await Task.sleep(for: .milliseconds(180))

        let help = HelpCenter.shared
        help.show()
        defer { help.window?.close(); window.makeKeyAndOrderFront(nil) }
        guard let helpWindow = help.window, let host = helpWindow.contentView else {
            throw FileOperationSafety.failure("Missing Help window")
        }
        try await until("Help search available") { !fields(host).isEmpty && helpWindow.isKeyWindow }
        let search = fields(host)[0]
        try await edit(search, in: helpWindow, text: "test")
        try await clickFieldArea(in: helpWindow, at: NSPoint(x: 10, y: position(search).y))
        try check(search.currentEditor() == nil && help.state.query == "test", "Help retains search results after focus leaves")
    }
}
