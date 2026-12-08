import AppKit

extension Regression {
    static func smartFolderTests(_ root: URL) async throws {
        let app = AppModel()
        defer { app.stop() }
        let left = PaneModel(url: root), right = PaneModel(url: root)
        app.groups = [PaneGroup(tabs: [left]), PaneGroup(tabs: [right])]
        let original = try file(root, "smart-folder-source.txt")
        left.searchSubfolders = false
        left.filter = "source"
        left.criteria = SearchCriteria(kind: "documents", extensions: "txt，md", days: 7, minBytes: 2, maxBytes: 1000)
        var rule = SavedSearch.draft(in: left, importingFilters: true)
        try check(rule.folder == root.path && rule.recursive == false && rule.groups == ["documents"] &&
                  rule.extensionList == ["txt", "md"] && rule.days == 7 && rule.minBytes == 2 && rule.maxBytes == 1000 &&
                  NSPredicate(fromMetadataQueryString: rule.makeQuery()) != nil, "saving the active search preserves scope and all conditions")
        let store = SavedSearchStore.shared
        rule.name = "Review"
        store.save(rule)
        defer { store.remove(rule.id) }
        left.showSaved(rule); right.showSaved(rule)
        left.selection = [original]
        right.viewMode = 1
        rule.name = "Renamed"; store.save(rule)
        try check(left.title == rule.name && right.title == rule.name && left.selection == [original] &&
                  right.selection.isEmpty && left.viewMode != right.viewMode && left.displayedDirectory == nil,
                  "edits reach both panes without sharing selection, layout or a drop destination")
        let restored = try JSONDecoder().decode(PaneSnapshot.self, from: JSONEncoder().encode(PaneSnapshot(right))).makePane()
        defer { restored.stop() }
        try check(restored.savedSearchID == rule.id && restored.viewMode == 1, "workspace reopens the saved rule by stable ID")
        left.navigateSelecting(original)
        left.goBack()
        try check(left.savedSearchID == rule.id, "Back from original location restores the Smart Folder")
        rule.folder = "/Volumes/Filetile-Offline-" + UUID().uuidString
        store.save(rule)
        right.setVisible(true)
        try await until("disconnected volume feedback") { right.smartFolderIssue?.contains("not connected") == true }
        app.volumeDidUnmount(root)
        try check(right.savedSearchID == rule.id, "unmounting never navigates away from an open Smart Folder")
        store.remove(rule.id)
        try check(left.savedSearchID == nil && right.savedSearchID == nil && fm.fileExists(atPath: original.path),
                  "removing a shared rule clears open panes and keeps original files")
    }

    /// Opt-in: Spotlight normally excludes the system temp directory.
    static func liveSmartFolderTest() async throws {
        let root = try folder(fm.urls(for: .downloadsDirectory, in: .userDomainMask)[0], "Filetile-Spotlight-Test-" + UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let nested = try folder(root, "Nested")
        let a = try file(root, "live-one.txt"), _ = try file(nested, "live-nested.txt")
        let pane = PaneModel(url: root)
        let store = SavedSearchStore.shared
        let rule = SavedSearch(name: "Live", folder: root.path, nameContains: "live-", extensions: "txt",
                               recursive: false, minBytes: 1, excludeHidden: true)
        store.save(rule)
        defer { pane.stop(); store.remove(rule.id) }
        pane.setVisible(true); pane.showSaved(rule)
        func expect(_ expected: Set<URL>) async throws {
            for _ in 0..<500 {
                if !pane.tagSearching && Set(pane.tagResults.map(\.url)) == expected { return }
                try await Task.sleep(for: .milliseconds(100))
            }
            throw FileOperationSafety.failure("Spotlight did not deliver the expected live results: " + (pane.smartFolderIssue ?? "no error"))
        }
        try await expect([a])
        pane.selection = [a]
        let b = try file(root, "live-two.txt")
        try await expect([a, b])
        try check(pane.selection == [a] && pane.tagResults.allSatisfy { !$0.folder.isEmpty }, "live insertion preserves selection and shows the original folder")
        try fm.moveItem(at: a, to: root.appending(path: "renamed.txt"))
        try await expect([b])
        try check(pane.selection.isEmpty, "renamed nonmatches disappear without refreshing")
    }
}
