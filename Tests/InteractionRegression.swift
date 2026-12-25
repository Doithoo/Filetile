import AppKit

extension Regression {
    static func interactionTests(_ root: URL) async throws {
        let directory = try folder(root, "Interaction checks").resolvingSymlinksInPath()
        let nested = try folder(directory, "Nested")
        let item = try file(directory, "Document.txt")
        let photo = try file(directory, "Photo.png")
        let fileInChild = try file(nested, "Document.txt")
        let app = AppModel()
        let pane = PaneModel(url: directory), other = PaneModel(url: directory)
        app.groups[0].tabs = [pane]; app.groups[1].tabs = [other]
        app.activate(pane)
        defer { app.stop() }
        let recursive = pane.searchSubfolders
        defer { pane.searchSubfolders = recursive }
        pane.searchSubfolders = false
        pane.load()
        try await until("interaction fixtures") { !pane.loading }
        func enabled(_ id: String) -> Bool { CommandCatalog.all.first { $0.id == id }?.isEnabled(app) == true }
        pane.selection = [item]
        try check(!enabled("archiveProject") && !enabled("decompress") && ToolCatalog.def("decompress")?.isEnabled?(app) == false,
                  "a text file cannot start extraction or project archiving")
        pane.selection = [photo, item]
        try check(!enabled("optimize") && ImageOutputFormat.choices(for: pane.selection).isEmpty &&
                  ToolCatalog.def("stripMeta")?.isEnabled?(app) == false,
                  "mixed selections cannot silently process only some images")
        pane.selection = [nested]
        try check(enabled("archiveProject") && enabled("moveOther"), "folder commands remain available for a real folder")
        app.projectDialog = true
        app.activate(other)
        app.createProject(name: "Wrong pane", folders: [])
        try check(app.alert != nil && !FileTools.exists(directory.appending(path: "Wrong pane")),
                  "changing the pane never redirects a project while its form is open")
        app.alert = nil; app.projectDialog = false
        app.activate(pane)
        pane.selection = [item]
        ToolCatalog.def("reload")?.run(app)
        try await until("toolbar refresh") { !pane.loading }
        try check(pane.selection == [item], "manual refresh retains visible selection")
        pane.filter = "Photo"
        try check(pane.selection.isEmpty, "filters discard hidden targets")
        app.newFile(.text)
        try await until("new item in a filtered folder") { !pane.loading }
        try check(!pane.hasSearchFilters && pane.sortedItems.contains { $0.url == app.renameTarget },
                  "new items are visible for rename even when the previous filter hid the default name")
        let newFile = app.renameTarget!
        app.renameText = item.lastPathComponent
        let conflict = Result { try app.submitRename() }
        guard case .failure = conflict else { throw FileOperationSafety.failure("unexpected successful rename") }
        try check(app.renameTarget == newFile && FileTools.exists(newFile) && contents(item) == "fixture",
                  "a name conflict leaves both files and the editable rename request intact")
        app.renameTarget = nil
        pane.selection = [item]
        pane.showTag("fixture-" + UUID().uuidString)
        try check(!pane.canGoUp && !enabled("dupes") && !enabled("largeFiles") && !enabled("compare") &&
                  !enabled("sync") && !enabled("copyPath") && ToolCatalog.def("terminal")?.isEnabled?(app) == false,
                  "tag views cannot act on the directory underneath")
        app.findDuplicates()
        try check(app.report == nil && app.alert != nil, "direct tool invocation also rejects the hidden directory")
        app.alert = nil
        pane.showTagResults([item, photo], finished: true)
        pane.selection = [item, photo]
        pane.applyTagChanges([item: []])
        try check(pane.selection == [photo] && enabled("copyPath"), "untagging drops only the vanished selection")
        pane.showTagResults([], finished: true)
        try check(pane.selection.isEmpty, "empty tag results leave no hidden selection")
        app.newTab()
        try check(app.active.tagFilter == pane.tagFilter, "a new tab preserves its sidebar tag")
        app.closeTab()
        pane.goBack()
        try await until("Back from tag returns to selection") { !pane.loading && pane.selection == [item] }
        other.showTag("fixture-" + UUID().uuidString)
        try check(!enabled("copyOther") && !enabled("sync") && app.otherPaneDestinations(from: pane).isEmpty,
                  "virtual panes cannot become implicit copy or sync targets")
        pane.searchSubfolders = true
        pane.filter = "Document"
        try await until("first recursive results") { !pane.searching && pane.sortedItems.count == 2 }
        pane.selection = [fileInChild]
        pane.refreshListing()
        try await until("refresh recursive results") { !pane.searching && !pane.loading }
        try check(pane.selection == [fileInChild], "refresh keeps a surviving search match")
        try fm.removeItem(at: fileInChild)
        pane.refreshListing()
        try await until("refresh after removal") { !pane.searching && !pane.loading }
        try check(pane.selection.isEmpty && pane.sortedItems.count == 1, "missing search matches are no longer selectable")
        app.showLargeFile(LargeFile(url: item, folder: "", size: 7, date: Date()))
        try await until("reveal report item") { !pane.loading && pane.selection == [item] }
        try check(!pane.hasSearchFilters && pane.scrollTarget.first == item, "Show in Folder selects and scrolls to a report result")
        app.touch([fileInChild])
        try await until("modification date failure") { app.alert != nil }
        try check(app.alert?.contains(fileInChild.lastPathComponent) == true, "failed date changes identify the file")
        try fm.removeItem(at: directory)
        pane.refreshListing()
        try await until("refresh a missing directory") { !pane.loading }
        try check(pane.errorMessage != nil && pane.selection.isEmpty, "a failed read clears stale file actions")
    }
}
