import Foundation

struct WorkspaceSnapshot: Codable {
    let panes: [[PaneSnapshot]]
    let selected: [Int]
    let active: Int
    let dual: Bool
    var groupIDs: [UUID]? = nil
    var layout: PaneLayout? = nil
    var focusedPaneID: UUID? = nil
}

struct PaneSnapshot: Codable {
    var recents: Bool?
    var allTags: Bool?
    var savedID: UUID?
    var catalogTag: String?
    var columnLayouts: [String: ListColumnLayout]?
    var viewModes: [String: Int]?
    let path: String
    let view: Int
    let hidden: Bool
    let expanded: [String]
    let sort: String
    let ascending: Bool

    init(_ pane: PaneModel) {
        recents = pane.currentURL == PaneModel.recentsURL ? true : nil
        allTags = pane.currentURL == PaneModel.allTagsURL ? true : nil
        savedID = pane.savedSearchID
        catalogTag = pane.savedSearchID == nil && VaultLibrary.shared.owner(of: pane.currentURL) == nil ? pane.tagFilter : nil
        path = !pane.currentURL.isFileURL || VaultLibrary.shared.owner(of: pane.currentURL) != nil ? FileManager.default.homeDirectoryForCurrentUser.path : pane.currentURL.path
        columnLayouts = pane.columnLayouts.isEmpty ? nil : pane.columnLayouts
        viewModes = pane.viewModes.isEmpty ? nil : pane.viewModes
        view = pane.viewModes[pane.columnLocation] ?? PaneViewMode.list.rawValue
        hidden = pane.showHidden
        expanded = pane.directoryExpansions.filter { VaultLibrary.shared.owner(of: $0) == nil }.map(\.path)
        sort = pane.sortOrder.first.map { FileTableView.Coordinator.key(for: $0) } ?? "name"
        ascending = pane.sortOrder.first?.order != .reverse
    }

    func makePane() -> PaneModel {
        let pane = PaneModel(url: allTags == true ? PaneModel.allTagsURL : recents == true ? PaneModel.recentsURL : URL(fileURLWithPath: path))
        pane.viewModes = viewModes ?? [:]
        pane.columnLayouts = columnLayouts ?? [:]
        pane.showHidden = hidden
        pane.expanded = Set(expanded.map { URL(fileURLWithPath: $0) })
        let order: SortOrder = ascending ? .forward : .reverse
        switch sort {
        case "size": pane.sortOrder = [KeyPathComparator(\FileItem.size, order: order)]
        case "modified": pane.sortOrder = [KeyPathComparator(\FileItem.modified, order: order)]
        case "created": pane.sortOrder = [KeyPathComparator(\FileItem.created, order: order)]
        case "added": pane.sortOrder = [KeyPathComparator(\FileItem.added, order: order)]
        case "lastOpened": pane.sortOrder = [KeyPathComparator(\FileItem.lastOpened, order: order)]
        case "folder": pane.sortOrder = [KeyPathComparator(\FileItem.folder, comparator: .localizedStandard, order: order)]
        case "kind": pane.sortOrder = [KeyPathComparator(\FileItem.kind, order: order)]
        case "tags": pane.sortOrder = [KeyPathComparator(\FileItem.tagsText, order: order)]
        default: pane.sortOrder = [KeyPathComparator(\FileItem.name, comparator: .localizedStandard, order: order)]
        }
        if let savedID, let rule = SavedSearchStore.shared.item(savedID) { pane.showSaved(rule, remember: false) }
        else if let catalogTag { pane.showTag(catalogTag, remember: false) }
        // Older workspaces only stored a single mode for the current tab.
        if viewModes == nil { pane.mode = PaneViewMode(rawValue: view) ?? .list }
        return pane
    }
}
