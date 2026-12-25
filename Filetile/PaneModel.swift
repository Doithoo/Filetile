import SwiftUI
import Observation

@Observable
final class PaneModel: Identifiable {
    let id = UUID()
    var columnLayouts: [String: ListColumnLayout] = [:]
    private var privateColumnLayouts: [String: ListColumnLayout] = [:]

    var columnLocation: String {
        if let savedSearchID { return "saved:" + savedSearchID.uuidString }
        if let tagFilter { return "tag:" + tagFilter }
        if !currentURL.isFileURL { return "virtual:" + currentURL.absoluteString }
        return (searchActive ? "search:" : "folder:") + currentURL.path
    }

    func columnLayout(at key: String) -> ListColumnLayout {
        privateColumnLayouts[key] ?? columnLayouts[key] ?? .initial
    }

    func setColumnLayout(_ layout: ListColumnLayout, at key: String) {
        guard key == columnLocation, layout != columnLayout(at: key) else { return }
        let override = layout == .initial ? nil : layout
        if VaultLibrary.shared.owner(of: currentURL) != nil {
            privateColumnLayouts[key] = override
        } else {
            columnLayouts[key] = override
        }
    }

    var currentURL: URL = FileManager.default.homeDirectoryForCurrentUser {
        didSet {
            if oldValue != currentURL && (!oldValue.isFileURL || !currentURL.isFileURL) {
                lastRecordedDirectory = nil
                if oldValue.isFileURL { previousDirectoryExpansions = expanded }
                expanded = currentURL.isFileURL ? previousDirectoryExpansions : []
                if currentURL.isFileURL { previousDirectoryExpansions = [] }
                invalidateRows()
            }
        }
    }
    private var previousDirectoryExpansions = Set<URL>()
    var items: [FileItem] = [] { didSet { invalidateRoots() } }
    var selection = Set<URL>() { didSet { appRootSelected = nil } }
    @ObservationIgnored private var appRootSelected: Bool?
    var containsAppRoot: Bool {
        // Menu validation and drag writers can ask once per selected row.
        _ = selection
        if let appRootSelected { return appRootSelected }
        let result = selection.contains(where: CloudPaths.current.isAppRoot)
        appRootSelected = result
        return result
    }
    var canEditSelection: Bool { !selection.isEmpty && !containsAppRoot }
    private static let nameAscending = KeyPathComparator(\FileItem.name, comparator: .localizedStandard)
    var sortOrder: [KeyPathComparator<FileItem>] = [PaneModel.nameAscending] { didSet { if oldValue != sortOrder { invalidateRoots() } } }
    struct DropHint: Equatable {
        let message: String
        let transfer: Bool
    }
    var dropHint: DropHint?
    var errorMessage: String?
    private(set) var accessDenied = false
    var trashAccessDenied: Bool { accessDenied && TrashLocation.contains(currentURL) }
    var loading = false
    var searchTruncated = false
    private(set) var isVisible = false
    @ObservationIgnored private var visibleOwners = Set<UUID?>()
    @ObservationIgnored private var needsDirectoryRefresh = false
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var loadGeneration = UUID()
    @ObservationIgnored private var lastRecordedDirectory: URL?
    /// A navigation location, never a directory for file operations.
    static let recentsURL = URL(string: "filetile://sidebar/recents")!
    static let allTagsURL = URL(string: "filetile://sidebar/tags")!
    var isAllTags: Bool { tagFilter == nil && currentURL == Self.allTagsURL }
    var isRecents: Bool { tagFilter == nil && currentURL == Self.recentsURL }
    var recentsSort: [KeyPathComparator<FileItem>] = [] { didSet { invalidateRows() } }
    var combinedTrash: Bool { tagFilter == nil && TrashLocation.isCombined(currentURL) }
    var revision = 0
    var criteria = SearchCriteria() { didSet { filtersChanged() } }
    var hasSearchFilters: Bool { !filter.isEmpty || !criteria.isEmpty }
    @ObservationIgnored private var pendingSelection: Set<URL>?
    var filter = "" { didSet { filtersChanged() } }
    /// Search the filter text in all subfolders instead of only filtering the current folder.
    var searchSubfolders = UserDefaults.standard.bool(forKey: "searchSubfolders") {
        didSet {
            invalidateRows()
            if !restoringHistory { UserDefaults.standard.set(searchSubfolders, forKey: "searchSubfolders") }
            restartSearch()
            if !searchActive { retainVisibleSelection() }
        }
    }
    var searchResults: [FileItem] = [] { didSet { invalidateRows() } }
    var searching = false
    var foldersScanned = 0
    /// Name of the tag whose files are shown (a Spotlight search over the whole Mac), nil in a normal folder.
    private(set) var tagFilter: String? { didSet { invalidateRows() } }
    /// Set when the list shows a saved search (tagFilter then holds its name).
    private(set) var savedSearchID: UUID?
    private(set) var smartFolderIssue: String?
    private(set) var smartFolderTruncated = false
    var tagResults: [FileItem] = [] { didSet { invalidateRows() } }
    var tagSearching = false
    @ObservationIgnored private var tagTask: Task<Void, Never>?
    var title: String {
        if tagFilter == nil, let vault = VaultLibrary.shared.owner(of: currentURL), (VaultLibrary.shared.mounted[vault.id] ?? []).contains(where: { $0.path == currentURL.path }) { return vault.name }
        return tagFilter ?? (isAllTags ? L10n.tr("All Tags") : isRecents ? L10n.tr("Recents") : TrashLocation.isRoot(currentURL) ? L10n.tr("Trash") : CloudLocation.title(for: currentURL))
    }
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    var searchActive: Bool { currentURL.isFileURL && tagFilter == nil && searchSubfolders && hasSearchFilters }
    /// Only a real, single-folder listing has an implicit destination. A local
    /// name filter still shows that folder; a recursive or tagged result does not.
    var displayedDirectory: URL? {
        currentURL.isFileURL && tagFilter == nil && !searchActive ? currentURL : nil
    }
    /// Tools must never fall back to the folder behind a virtual listing.
    var toolDirectory: URL? {
        guard let directory = displayedDirectory, !TrashLocation.contains(directory) else { return nil }
        return directory
    }
    var canMoveSelectionToTrash: Bool {
        guard canEditSelection, !combinedTrash else { return false }
        if let directory = displayedDirectory, expanded.isEmpty { return !TrashLocation.contains(directory) }
        return !selection.contains(where: TrashLocation.contains)
    }
    var canCopyPath: Bool { !selection.isEmpty || toolDirectory != nil }
    var canExtractSelection: Bool { !selection.isEmpty && selection.allSatisfy(FileTools.isArchive) }
    var hasImageSelection: Bool {
        !selection.isEmpty && selection.allSatisfy { !$0.hasDirectoryPath && FileTools.isImage($0) }
    }
    var projectSelection: URL? {
        guard !containsAppRoot, selection.count == 1, let url = selection.first, url.hasDirectoryPath,
              sortedItems.first(where: { $0.url == url })?.expandable == true else { return nil }
        return url
    }
    var creationDirectory: URL? {
        displayedDirectory.flatMap { FileCreation.canCreate(in: $0) ? $0 : nil }
    }
    // Share location keys with column layouts. Only explicit, non-default
    // choices are stored; a vault path never belongs in the workspace.
    var viewModes: [String: Int] = [:]
    private var privateViewModes: [String: Int] = [:]
    var mode: PaneViewMode {
        get {
            let key = columnLocation
            return PaneViewMode(rawValue: privateViewModes[key] ?? viewModes[key] ?? 0) ?? .list
        }
        set {
            guard !isAllTags, mode != newValue else { return }
            let key = columnLocation
            let value = newValue == .list ? nil : newValue.rawValue
            if VaultLibrary.shared.owner(of: currentURL) == nil { viewModes[key] = value }
            else { privateViewModes[key] = value }
            invalidateRows()
            if !treeActive { cancelExpandAll() }
            // Never leave an invisible descendant selected in a flat view.
            if !selection.isEmpty {
                selection.formIntersection(sortedItems.lazy.map(\.url))
                requestScroll(Viewport(first: selection.first))
            }
        }
    }
    var showHidden = UserDefaults.standard.bool(forKey: "showHidden") { didSet { cancelExpandAll() } }

    // Only lightweight navigation state lives in this tab. Never retain listings,
    // thumbnails or file contents, or write search terms to the workspace file.
    struct Viewport: Equatable {
        var first: URL?
        var offset: CGFloat = 0
        var y: CGFloat = 0
    }
    @ObservationIgnored var viewport = Viewport()
    private(set) var scrollRevision = 0
    private(set) var scrollTarget = Viewport()
    private func requestScroll(_ target: Viewport) {
        viewport = target
        scrollTarget = target
        scrollRevision &+= 1
    }

    private struct Location {
        let url: URL
        let savedID: UUID?
        let catalogTag: String?
        var selection: Set<URL>
        let expanded: Set<URL>
        let filter: String
        let criteria: SearchCriteria
        let recursive: Bool
        let order: [KeyPathComparator<FileItem>]
        let recentOrder: [KeyPathComparator<FileItem>]
        let viewport: Viewport
    }
    private var location: Location {
        Location(url: currentURL, savedID: savedSearchID, catalogTag: savedSearchID == nil ? tagFilter : nil,
                 selection: selection, expanded: expanded, filter: filter, criteria: criteria,
                 recursive: searchSubfolders, order: sortOrder, recentOrder: recentsSort, viewport: viewport)
    }
    @ObservationIgnored private var restoringHistory = false
    @ObservationIgnored private var pendingHistory: Location?
    private var backStack: [Location] = [] {
        didSet { if backStack.count > 64 { backStack.removeFirst() } }
    }
    private var forwardStack: [Location] = []

    private func finishHistory() {
        guard let state = pendingHistory, currentURL == state.url, !loading, !searching, !tagSearching else { return }
        pendingHistory = nil
        guard selection.isEmpty, filter == state.filter, criteria == state.criteria else { return }
        selection = Set(sortedItems.lazy.map(\.url).filter(state.selection.contains))
        requestScroll(state.viewport)
    }

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }
    var canGoUp: Bool { tagFilter == nil && currentURL.isFileURL && currentURL.path != "/" && !CloudPaths.current.isRoot(currentURL) }

    // Views must observe row changes even on a cache hit. Selection is independent.
    private var rowRevision = 0
    @ObservationIgnored private var cachedRoots: (foldersFirst: Bool, items: [FileItem])?
    @ObservationIgnored private var cachedApplications: Set<URL>?
    @ObservationIgnored private var cachedRows: (foldersFirst: Bool, items: [FileItem])?
    @ObservationIgnored private var cachedFolderURLs: Set<URL>?
    func folders(in targets: Set<URL>) -> Set<URL> {
        guard !targets.isEmpty else { return [] }
        _ = rowRevision
        if cachedFolderURLs == nil {
            cachedFolderURLs = Set(sortedItems.lazy.filter(\.isDirectory).map(\.url))
        }
        return cachedFolderURLs?.intersection(targets) ?? []
    }

    private func invalidateRoots() {
        cachedRoots = nil
        invalidateRows()
    }

    private func invalidateRows() {
        cachedApplications = nil
        cachedFolderURLs = nil
        cachedRows = nil
        rowRevision &+= 1
    }

    private func filtersChanged() {
        invalidateRows()
        if !treeActive { cancelExpandAll() }
        if searchSubfolders { restartSearch() }
        if !searchActive { retainVisibleSelection() }
    }

    private func retainVisibleSelection() {
        guard !selection.isEmpty else { return }
        selection.formIntersection(sortedItems.lazy.map(\.url))
    }

    var sortedItems: [FileItem] {
        _ = rowRevision
        let foldersFirst = UserDefaults.standard.object(forKey: "foldersFirst") as? Bool ?? true
        if let cachedRows, cachedRows.foldersFirst == foldersFirst { return cachedRows.items }
        let top: [FileItem]
        let normal = !isRecents && tagFilter == nil && !searchActive
        if normal, let cachedRoots, cachedRoots.foldersFirst == foldersFirst {
            // Filtering an already ordered listing preserves its stable order.
            // Expansion and selection also leave the top-level ordering intact.
            if hasSearchFilters {
                let matcher = criteria.matcher(name: filter)
                top = cachedRoots.items.filter { matcher.matches($0) }
            } else { top = cachedRoots.items }
        } else {
            let source = tagFilter != nil ? tagResults : searchActive ? searchResults : items
            let visible: [FileItem]
            if !searchActive && hasSearchFilters {
                let matcher = criteria.matcher(name: filter)
                visible = source.filter { matcher.matches(withApplicationSize($0)) }
            } else { visible = source }
            top = isRecents ? (recentsSort.isEmpty ? visible : visible.sorted(using: recentsSort)) : ordered(visible, foldersFirst: foldersFirst)
            if normal && !hasSearchFilters { cachedRoots = (foldersFirst, top) }
        }
        var result = top
        tagDepths.removeAll(keepingCapacity: true)
        if treeActive && !expanded.isEmpty {
            if tagFilter != nil || isRecents {
                result = flattenTagResults(top, foldersFirst: foldersFirst)
            } else {
                result = flatten(top, foldersFirst: foldersFirst)
            }
        }
        cachedRows = (foldersFirst, result)
        return result
    }

    private func ordered(_ list: [FileItem], foldersFirst: Bool) -> [FileItem] {
        if list.isEmpty { return [] }
        let sized = applicationSizes.isEmpty ? list : list.map(withApplicationSize)
        guard sized.count > 1 else { return sized }
        if let order = FileRowOrder(sortOrder, foldersFirst: foldersFirst) { return order.sorted(sized) }
        let sorted = sized.sorted(using: sortOrder)
        guard foldersFirst else { return sorted }
        return sorted.filter { $0.isDirectory } + sorted.filter { !$0.isDirectory }
    }

    // MARK: Folders opened in place (list view)

    /// Folders that are open in the list. Kept while moving between folders, cleared only by closing them.
    var expanded = Set<URL>() { didSet { invalidateRows() } }
    private var children: [URL: [FileItem]] = [:] { didSet { invalidateRows() } }
    var loadingFolders = Set<URL>()
    var expansionErrors: [URL: String] = [:]
    @ObservationIgnored private var expansionTasks: [URL: Task<Void, Never>] = [:]

    private(set) var expandingAll = false
    @ObservationIgnored private var expandAllTask: Task<Void, Never>?
    @ObservationIgnored private var expandAllGeneration = UUID()

    @ObservationIgnored private var tagDepths: [URL: Int] = [:]
    private var directoryTree: (open: Set<URL>, children: [URL: [FileItem]])?
    var directoryExpansions: Set<URL> { directoryTree?.open ?? expanded }
    private var treeRoots: [FileItem] { tagFilter == nil ? items : tagResults }

    var canExpandAll: Bool { treeActive && !loading && treeRoots.contains(where: \.expandable) }
    var canCollapseAll: Bool { treeActive && (expandingAll || !expanded.isEmpty) }

    func cancelExpandAll() {
        expandAllTask?.cancel()
        expandAllTask = nil
        expandAllGeneration = UUID()
        expandingAll = false
    }

    func toggleExpandAll() {
        if expandingAll { cancelExpandAll() } else { expandAll() }
    }

    /// Read off the main thread and apply a single bounded tree update. Cancelling
    /// preserves the tree as it was before the request; stale workers cannot reopen it.
    func expandAll(limits: FolderExpansion.Limits = .init()) {
        guard canExpandAll, !expandingAll else { return }
        cancelExpansions()
        let generation = UUID()
        expandAllGeneration = generation
        expandingAll = true
        let root = currentURL, hidden = showHidden, roots = treeRoots
        expandAllTask = Task { [weak self] in
            let worker = Task.detached(priority: .userInitiated) {
                try FolderExpansion.read(roots: roots, hidden: hidden, limits: limits)
            }
            let result = await withTaskCancellationHandler { await worker.result } onCancel: { worker.cancel() }
            guard let self, !Task.isCancelled, self.expandAllGeneration == generation,
                  self.currentURL == root, self.treeActive, self.showHidden == hidden else { return }
            self.expandingAll = false
            self.expandAllTask = nil
            if case .success(let tree) = result {
                self.children.merge(tree.children) { _, new in new }
                self.expanded.formUnion(tree.children.keys)
                for url in tree.children.keys { self.expansionErrors[url] = nil }
                self.expansionErrors.merge(tree.errors) { _, new in new }
                self.observeTags(tree.children.values.flatMap { $0 })
                if tree.limited {
                    self.errorMessage = L10n.tr("Expansion stopped at the display limit (\(limits.folders) folders, \(limits.items) items, or \(limits.depth) levels). Open a subfolder to continue.")
                } else if !tree.errors.isEmpty {
                    self.errorMessage = L10n.tr("Could not expand \(tree.errors.count) folder(s). Other accessible folders were expanded.")
                }
            }
        }
    }

    /// Both directory and tag lists can be browsed in place; search results stay flat.
    var treeActive: Bool { !isAllTags && mode == .list && savedSearchID == nil && !hasSearchFilters }

    /// How deep a row is below the folder that is shown (0 = directly inside it).
    func level(of url: URL) -> Int {
        guard treeActive else { return 0 }
        if tagFilter != nil || isRecents { return tagDepths[url] ?? 0 }
        let base = combinedTrash ? TrashLocation.root(containing: url) ?? currentURL : currentURL
        return max(0, url.pathComponents.count - base.pathComponents.count - 1)
    }

    private func flatten(_ list: [FileItem], foldersFirst: Bool) -> [FileItem] {
        var out: [FileItem] = []
        for item in list {
            out.append(item)
            if item.expandable, expanded.contains(item.url), let kids = children[item.url] {
                out += flatten(ordered(kids, foldersFirst: foldersFirst), foldersFirst: foldersFirst)
            }
        }
        return out
    }

    // A tag match is a root unless an open, reachable folder already displays it.
    // Discover these edges first: the child can sort before its tagged parent.
    private func flattenTagResults(_ roots: [FileItem], foldersFirst: Bool) -> [FileItem] {
        var nested = Set<URL>(), visited = Set<URL>()
        func discover(_ folder: FileItem) {
            guard folder.expandable, expanded.contains(folder.url),
                  visited.insert(folder.url).inserted, let list = children[folder.url] else { return }
            for item in list {
                nested.insert(item.url)
                discover(item)
            }
        }
        roots.forEach(discover)
        var rows = [FileItem]()
        func append(_ item: FileItem, depth: Int) {
            guard tagDepths[item.url] == nil else { return }
            tagDepths[item.url] = depth
            rows.append(depth == 0 ? item : Self.withParentFolder(item))
            if item.expandable, expanded.contains(item.url), let list = children[item.url] {
                for child in ordered(list, foldersFirst: foldersFirst) { append(child, depth: depth + 1) }
            }
        }
        for root in roots where !nested.contains(root.url) { append(root, depth: 0) }
        return rows
    }

    nonisolated static func readDirectory(_ dir: URL, hidden: Bool, explicitRoot: Bool = false,
                                          paths: CloudPaths = .current, limit: Int = .max) throws -> [FileItem] {
        let physical = dir.resolvingSymlinksInPath()
        let linked = physical.path != dir.path
        let urls = try FileManager.default.contentsOfDirectory(
            at: explicitRoot && linked ? physical : dir, includingPropertiesForKeys: FileItem.keys, options: hidden ? [] : [.skipsHiddenFiles])
        // Never display a partial directory as though it were complete.
        guard urls.count <= limit else { throw FolderExpansion.LimitReached() }
        let parent = dir.standardizedFileURL
        let cloud = paths.isDrive(parent)
        var rows = try urls.map { url in
            try Task.checkCancellation()
            let name = cloud && url.hasDirectoryPath ? paths.standardName(url) : nil
            return FileItem(url: url, listingParent: parent, presentedName: name)
        }
        if cloud {
            rows += paths.publicFolders()
            guard rows.count <= limit else { throw FolderExpansion.LimitReached() }
        }
        return rows
    }

    func toggleExpanded(_ url: URL) {
        let url = url.standardizedFileURL
        if expanded.contains(url) { collapse(url) } else { expand(url) }
    }

    func expand(_ url: URL) {
        let url = url.standardizedFileURL
        guard treeActive, !loadingFolders.contains(url), FileItem(url: url).expandable,
              (tagFilter != nil || combinedTrash || isRecents || CloudPaths.current.isDrive(currentURL) ? sortedItems.contains { $0.url == url }
                                : url.path.hasPrefix(currentURL.path == "/" ? "/" : currentURL.path + "/")) else { return }
        expanded.insert(url)
        loadingFolders.insert(url)
        expansionErrors[url] = nil
        let hidden = showHidden
        let root = currentURL
        expansionTasks[url]?.cancel()
        expansionTasks[url] = Task { [weak self] in
            let worker = Task.detached(priority: .userInitiated) { try Self.readDirectory(url, hidden: hidden) }
            let result = await withTaskCancellationHandler { await worker.result } onCancel: { worker.cancel() }
            guard let self, !Task.isCancelled, self.currentURL == root, self.expanded.contains(url) else { return }
            self.loadingFolders.remove(url)
            self.expansionTasks[url] = nil
            switch result {
            case .success(let items):
                self.children[url] = items
                self.observeTags(items)
            case .failure(let error):
                self.expanded.remove(url)
                self.expansionErrors[url] = error.localizedDescription
                self.errorMessage = L10n.tr("Could not expand \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
    }

    func collapse(_ url: URL) {
        cancelExpandAll()
        let url = url.standardizedFileURL
        let prefix = url.path + "/"
        for key in Array(expansionTasks.keys) where key == url || key.path.hasPrefix(prefix) {
            expansionTasks.removeValue(forKey: key)?.cancel()
            loadingFolders.remove(key)
        }
        expanded = expanded.filter { $0 != url && !$0.path.hasPrefix(prefix) }
        children = children.filter { $0.key != url && !$0.key.path.hasPrefix(prefix) }
        if tagFilter == nil && !isRecents { selection = selection.filter { !$0.path.hasPrefix(prefix) } }
        else if !selection.isEmpty { selection.formIntersection(sortedItems.map(\.url)) }
    }

    func collapseAll() {
        cancelExpandAll()
        expansionTasks.values.forEach { $0.cancel() }
        expansionTasks.removeAll()
        loadingFolders.removeAll()
        expanded.removeAll()
        children.removeAll()
        if combinedTrash || isRecents || CloudPaths.current.isDrive(currentURL) { selection.formIntersection(items.map(\.url)) }
        else if tagFilter == nil { selection = selection.filter { $0.deletingLastPathComponent() == currentURL } }
        else { selection.formIntersection(tagResults.map(\.url)) }
    }

    func setVisible(_ value: Bool, owner: UUID? = nil) {
        // During a split or drag SwiftUI can mount the new view before retiring its predecessor.
        if value { visibleOwners.insert(owner) } else { visibleOwners.remove(owner) }
        let visible = !visibleOwners.isEmpty
        guard visible != isVisible else { return }
        isVisible = visible
        if visible {
            lastRecordedDirectory = nil
            reload(keepSelection: true)
            if searchActive { restartSearch(refresh: true) }
            if tagFilter != nil { startTagQuery() }
        }
        else { stop() }
    }

    func stop() {
        visibleOwners.removeAll()
        isVisible = false
        needsDirectoryRefresh = false
        dropHint = nil
        stopWatching()
        loadTask?.cancel()
        loadGeneration = UUID()
        loading = false
        searchTask?.cancel()
        searching = false
        sizeTask?.cancel()
        tagTask?.cancel()
        cancelExpansions()
        // Background tabs keep navigation state but need no derived row arrays.
        invalidateRoots()
        tagDepths.removeAll()
    }

    private func cancelExpansions() {
        cancelExpandAll()
        expansionTasks.values.forEach { $0.cancel() }
        expansionTasks.removeAll()
        loadingFolders.removeAll()
    }

    init(url: URL? = nil) {
        if let url { currentURL = url.standardizedFileURL }
    }

    func navigate(to url: URL) {
        navigate(to: url, inferSelection: true)
    }

    private func navigate(to url: URL, inferSelection: Bool) {
        pendingSelection = nil
        let target = url.standardizedFileURL
        guard target != currentURL || tagFilter != nil else { return }
        var old = location
        // Only infer a selection from a visible row. Revealing a search
        // result navigates to its parent, which may itself be a hidden row.
        if inferSelection, !old.selection.contains(target) {
            let rows = tagFilter != nil || hasSearchFilters || !expanded.isEmpty ? sortedItems : items
            if rows.contains(where: { $0.url == target }) { old.selection = [target] }
        }
        clearTag()
        backStack.append(old)
        forwardStack.removeAll()
        currentURL = target
        requestScroll(Viewport())
        clearSearch()
        load()
    }

    func navigateSelecting(_ url: URL) {
        navigateSelecting([url])
    }

    func navigateSelecting(_ urls: Set<URL>) {
        let targets = Set(urls.map(\.standardizedFileURL))
        guard let first = targets.first else { return }
        let parent = CloudPaths.current.parent(of: first)
        guard targets.allSatisfy({ CloudPaths.current.parent(of: $0).path == parent.path }) else { return }
        let revealHidden = !showHidden && targets.contains { $0.lastPathComponent.hasPrefix(".") }
        let sameFolder = currentURL.path == parent.path
        if revealHidden { showHidden = true }
        let leavingQuery = tagFilter != nil || hasSearchFilters
        if sameFolder && leavingQuery && tagFilter == nil {
            backStack.append(location)
            forwardStack.removeAll()
            clearSearch()
        } else {
            navigate(to: parent, inferSelection: false)
        }
        if revealHidden && sameFolder { load() }
        if !loading, targets.isSubset(of: Set(items.map(\.url))) {
            selection = targets
            requestScroll(Viewport(first: targets.first))
        } else {
            if !loading { load() }
            pendingSelection = targets
        }
    }

    func clearSearch() {
        pendingHistory = nil
        pendingSelection = nil
        filter = ""
        criteria = SearchCriteria()
        stopSearch()
        searchResults = []
        selection.removeAll()
    }

    func leaveVault(_ root: URL) {
        privateViewModes.removeAll()
        let tree = FileOperationSafety.RelativeRoot(root)
        func inside(_ url: URL) -> Bool { url.isFileURL && tree.relative(url) != nil }
        if inside(currentURL) { navigate(to: FileManager.default.homeDirectoryForCurrentUser) }
        func referencesVault(_ state: Location) -> Bool {
            inside(state.url) || state.selection.contains(where: inside) || state.expanded.contains(where: inside)
                || state.viewport.first.map(inside) == true
        }
        backStack.removeAll(where: referencesVault)
        forwardStack.removeAll(where: referencesVault)
        if let pendingHistory, referencesVault(pendingHistory) { self.pendingHistory = nil }
        if viewport.first.map(inside) == true || scrollTarget.first.map(inside) == true { requestScroll(Viewport()) }
        if let tree = directoryTree {
            directoryTree = (tree.open.filter { !inside($0) }, tree.children.filter { !inside($0.key) })
        }
        previousDirectoryExpansions = previousDirectoryExpansions.filter { !inside($0) }
        expanded = expanded.filter { !inside($0) }
        children = children.filter { !inside($0.key) }
        items.removeAll { inside($0.url) }; searchResults.removeAll { inside($0.url) }
        tagResults.removeAll { inside($0.url) }; selection = selection.filter { !inside($0) }
    }

    func goBack() {
        guard let prev = backStack.popLast() else { return }
        forwardStack.append(location)
        restore(prev)
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(location)
        restore(next)
    }

    private func restore(_ destination: Location) {
        restoringHistory = true
        defer { restoringHistory = false }
        clearTag()
        clearSearch()
        currentURL = destination.url
        sortOrder = destination.order
        recentsSort = destination.recentOrder
        searchSubfolders = destination.recursive
        if let id = destination.savedID, let rule = SavedSearchStore.shared.item(id) {
            showSaved(rule, remember: false)
        } else if let name = destination.catalogTag {
            beginTag(name)
        }
        expanded = destination.expanded
        criteria = destination.criteria
        filter = destination.filter
        pendingHistory = destination
        if savedSearchID == nil { load() }
        if isAllTags { finishHistory() }
    }

    func goUp() {
        guard canGoUp else { return }
        let child = currentURL
        let parent = CloudPaths.current.parent(of: child)
        if let previous = backStack.last, previous.url.path == parent.path,
           previous.catalogTag == nil, previous.savedID == nil,
           previous.selection.contains(child) {
            goBack()
        } else {
            navigateSelecting(child)
        }
    }

    /// Explicitly browse a package while ordinary Open keeps launching it.
    func showPackageContents(_ url: URL) {
        guard FileItem(url: url).canShowPackageContents else { return }
        navigate(to: url)
    }

    func open(_ urls: Set<URL>) {
        for url in urls {
            let item = FileItem(url: url)
            if item.isDirectory && (!item.isPackage || (isRecents && RecentItems.shared.items.contains { $0.path == url.path && $0.directory })) {
                navigate(to: url)
                return
            } else {
                if NSWorkspace.shared.open(url) { RecentItems.shared.record(url, directory: false) }
                else if isRecents {
                    errorMessage = L10n.tr("Could not open “\(url.lastPathComponent)”. It may have moved or its disk may be disconnected.")
                }
            }
        }
    }

    func toggleHidden() {
        showHidden.toggle()
        refreshListing()
    }

    /// Manual refresh should also rerun a healthy live smart folder query.
    func refreshListing() {
        if CloudPaths.current.isDrive(currentURL) { CloudSidebar.shared.refresh() }
        if savedSearchID != nil { refreshSmartFolder() }
        else { reloadKeepingSelection() }
    }

    func load() {
        cancelExpansions()
        sizeTask?.cancel()
        expansionErrors.removeAll()
        reload(keepSelection: false)
    }

    /// Let the current read publish, then take one fresh snapshot for any events that arrived during it.
    func refreshVisibleDirectory() {
        guard isVisible else { return }
        if loading { needsDirectoryRefresh = true }
        else { reloadKeepingSelection() }
    }

    /// Re-reads the folder (and the tag view) after a change made in the app, keeping the selection.
    func reloadKeepingSelection() {
        reload(keepSelection: true)
        if tagFilter != nil && (savedSearchID == nil || smartFolderIssue != nil) { startTagQuery() }
        if searchActive { restartSearch(refresh: true) }
    }

    // MARK: Tags

    func urlsTagged(_ name: String) -> [URL] {
        func matches(_ rows: [FileItem]) -> [URL] {
            rows.compactMap { row in row.tags.contains { $0.caseInsensitiveCompare(name) == .orderedSame } ? row.url : nil }
        }
        return matches(items) + matches(searchResults) + matches(tagResults) + children.values.flatMap(matches)
    }

    /// Also handles volumes without a Spotlight index when their folders are browsed.
    private func observeTags(_ rows: [FileItem]) {
        let store = TagStore.shared
        store.remember(rows.flatMap(\.tags))
        guard !store.deleted.isEmpty else { return }
        var urls: [URL] = [], names = Set<String>()
        for row in rows {
            let matches = row.tags.filter(store.isDeleted)
            if !matches.isEmpty {
                urls.append(row.url)
                names.formUnion(matches.map { $0.folding(options: .caseInsensitive, locale: nil) })
            }
        }
        guard !urls.isEmpty else { return }
        Task { [weak self] in
            let result = await store.clean(names, urls: urls)
            AppModel.updateCleanedTags(result)
            if let error = result.failed.first { self?.errorMessage = error }
        }
    }

    /// Shows new tags on files without re-reading the folder.
    func applyTagChanges(_ map: [URL: [String]]) {
        for i in items.indices { if let t = map[items[i].url] { items[i].tags = t } }
        for key in Array(children.keys) {
            guard var list = children[key] else { continue }
            for i in list.indices { if let t = map[list[i].url] { list[i].tags = t } }
            children[key] = list
        }
        for i in searchResults.indices { if let t = map[searchResults[i].url] { searchResults[i].tags = t } }
        if tagFilter != nil {
            for i in tagResults.indices { if let t = map[tagResults[i].url] { tagResults[i].tags = t } }
        }
        if let f = tagFilter, savedSearchID == nil {
            let store = TagStore.shared
            tagResults.removeAll { item in map[item.url] != nil && !item.tags.contains { store.matches($0, f) } }
            retainVisibleSelection()
        }
    }

    private func switchQueryTree(entering: Bool) {
        cancelExpansions()
        loadTask?.cancel()
        loadGeneration = UUID()
        loading = false
        expansionErrors.removeAll()
        errorMessage = nil
        smartFolderIssue = nil
        smartFolderTruncated = false
        if entering {
            if tagFilter == nil { directoryTree = (expanded, children) }
            expanded = []
            children = [:]
        } else if let tree = directoryTree {
            expanded = tree.open
            children = tree.children
            directoryTree = nil
        }
    }

    func showSaved(_ search: SavedSearch, remember: Bool = true) {
        guard savedSearchID != search.id else { return }
        if remember { backStack.append(location); forwardStack.removeAll() }
        pendingHistory = nil
        requestScroll(Viewport())
        stopWatching()
        switchQueryTree(entering: true)
        savedSearchID = search.id
        tagFilter = search.name
        tagResults = []
        selection.removeAll()
        filter = ""
        criteria = SearchCriteria()
        startTagQuery()
    }

    func showTag(_ name: String, remember: Bool = true) {
        if remember && (savedSearchID != nil || tagFilter != name) {
            backStack.append(location)
            forwardStack.removeAll()
        }
        beginTag(name)
    }

    private func beginTag(_ name: String) {
        pendingHistory = nil
        requestScroll(Viewport())
        switchQueryTree(entering: true)
        savedSearchID = nil
        let onNetwork = currentURL.isFileURL && (try? currentURL.resourceValues(forKeys: [.volumeIsLocalKey]))?.volumeIsLocal == false
        tagScanRoot = onNetwork ? currentURL : nil
        tagFilter = name
        tagResults = []
        selection.removeAll()
        filter = ""
        criteria = SearchCriteria()
        startTagQuery()
    }

    func clearTag() {
        guard tagFilter != nil else { return }
        pendingHistory = nil
        switchQueryTree(entering: false)
        tagTask?.cancel()
        selection.removeAll()
        if hasSearchFilters { clearSearch() }
        tagFilter = nil
        savedSearchID = nil
        tagResults = []
        tagSearching = false
    }

    /// Folder to scan by hand when the tag view was opened on a network disk (Spotlight does not index those).
    @ObservationIgnored private var tagScanRoot: URL?

    private func startTagQuery() {
        tagTask?.cancel()
        guard let name = tagFilter else { return }
        tagSearching = true
        if let id = savedSearchID {
            guard let rule = SavedSearchStore.shared.item(id) else { clearTag(); return }
            runSmartFolder(rule)
            return
        }
        let scanRoot = tagScanRoot
        tagTask = Task { [weak self] in
            var urls = await TagQuery.run(name)
            guard let self, !Task.isCancelled, self.tagFilter == name else { return }
            self.showTagResults(urls, finished: scanRoot == nil)
            guard let scanRoot else { return }
            let extra = await TagQuery.scan(name, root: scanRoot)
            guard !Task.isCancelled, self.tagFilter == name else { return }
            let known = Set(urls)
            urls += extra.filter { !known.contains($0) }
            self.showTagResults(urls, finished: true)
        }
    }

    func refreshSmartFolder() {
        guard isVisible, savedSearchID != nil else { return }
        startTagQuery()
    }

    func smartFolderChanged(_ rule: SavedSearch?) {
        guard let rule else {
            clearTag()
            if isVisible { load() }
            return
        }
        tagFilter = rule.name
        refreshSmartFolder()
    }

    private func runSmartFolder(_ rule: SavedSearch) {
        guard isVisible else { tagSearching = false; return }
        smartFolderIssue = nil
        tagTask = Task { [weak self] in
            let query = SmartFolderQuery()
            defer { query.stop() }
            do {
                for await batch in try query.start(rule) {
                    guard !Task.isCancelled else { return }
                    let worker = Task.detached(priority: .utility) {
                        var rows: [FileItem] = []
                        for path in batch.paths {
                            try Task.checkCancellation()
                            rows.append(Self.withParentFolder(FileItem(url: URL(fileURLWithPath: path))))
                        }
                        return rows
                    }
                    let rows = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                    guard let self, !Task.isCancelled, self.savedSearchID == rule.id else { return }
                    self.tagResults = rows
                    self.retainVisibleSelection()
                    self.smartFolderTruncated = batch.truncated
                    self.tagSearching = false
                    self.observeTags(rows)
                    self.finishHistory()
                }
            } catch {
                guard let self, !Task.isCancelled, self.savedSearchID == rule.id else { return }
                self.tagResults = []
                self.selection.removeAll()
                self.smartFolderIssue = error.localizedDescription
                self.smartFolderTruncated = false
                self.tagSearching = false
            }
        }
    }

    nonisolated private static func withParentFolder(_ item: FileItem) -> FileItem {
        var row = item
        row.folder = (item.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
        return row
    }

    func showTagResults(_ urls: [URL], finished: Bool) {
        var seen = Set<URL>()
        tagResults = urls.compactMap { url in
            // Spotlight emits paths without a directory hint. Match the URL identity
            // returned by directory enumeration, including its trailing slash.
            let canonical = URL(fileURLWithPath: url.path)
            guard seen.insert(canonical.standardizedFileURL).inserted else { return nil }
            return Self.withParentFolder(FileItem(url: canonical))
        }
        observeTags(tagResults)
        retainVisibleSelection()
        if finished { tagSearching = false; finishHistory() }
    }

    private func reload(keepSelection: Bool) {
        if savedSearchID != nil { return }
        startWatching()
        needsDirectoryRefresh = false
        cancelExpandAll()
        loadTask?.cancel()
        sizeTask?.cancel()
        let generation = UUID()
        loadGeneration = generation
        if isAllTags {
            loading = false
            errorMessage = nil
            accessDenied = false
            items = []
            children = [:]
            selection.removeAll()
            return
        }
        let root = currentURL
        let hidden = showHidden
        let base = root.path == "/" ? "/" : root.path + "/"
        let isQuery = tagFilter != nil
        let combined = combinedTrash
        let recent = isRecents ? RecentItems.shared.items : nil
        let foldersFirst = UserDefaults.standard.object(forKey: "foldersFirst") as? Bool ?? true
        let order = recent == nil && !isQuery && !hasSearchFilters && applicationSizes.isEmpty
            ? FileRowOrder(sortOrder, foldersFirst: foldersFirst) : nil
        let cloud = CloudPaths.current.isDrive(root)
        let openFolders = expanded.filter { recent != nil || isQuery || (combined ? TrashLocation.contains($0) :
            $0.path.hasPrefix(base) || (cloud && CloudPaths.current.appRoot(containing: $0) != nil)) }
        if !keepSelection {
            selection.removeAll()
            if !isQuery { items = [] }
            children = [:]
        }
        loading = true
        errorMessage = nil
        accessDenied = false
        loadTask = Task { [weak self] in
            let worker = Task.detached(priority: .userInitiated) {
                let listing = combined ? try TrashLocation.read(roots: TrashLocation.mountedRoots(), hidden: hidden) : nil
                let items: [FileItem]?
                if let recent {
                    items = try recent.compactMap { entry in
                        try Task.checkCancellation()
                        let url = entry.url
                        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
                        return Self.withParentFolder(FileItem(url: url))
                    }
                } else {
                    items = isQuery ? nil : try listing?.items ?? Self.readDirectory(root, hidden: hidden, explicitRoot: true)
                }
                var descendants: [URL: [FileItem]] = [:]
                for url in openFolders {
                    try Task.checkCancellation()
                    if let list = try? Self.readDirectory(url, hidden: hidden) { descendants[url] = list }
                }
                try Task.checkCancellation()
                let sorted = items.flatMap { rows in rows.count >= 512 ? order?.sorted(rows) : nil }
                return (items, descendants, listing, sorted)
            }
            let result = await withTaskCancellationHandler { await worker.result } onCancel: { worker.cancel() }
            guard let self, !Task.isCancelled, self.loadGeneration == generation, self.currentURL == root else { return }
            self.loading = false
            defer { self.finishHistory(); if self.needsDirectoryRefresh { self.refreshVisibleDirectory() } }
            switch result {
            case .success(let (items, descendants, listing, sorted)):
                if let listing {
                    self.syncTrashWatches(listing.roots)
                    self.accessDenied = listing.denied
                    if !listing.issues.isEmpty { self.errorMessage = listing.issues.joined(separator: "\n") }
                }
                if let items { self.items = items }
                // Sort preferences or bundle sizes can change while the disk is busy.
                if let sorted, self.applicationSizes.isEmpty,
                   order == FileRowOrder(self.sortOrder, foldersFirst: foldersFirst) {
                    self.cachedRoots = (foldersFirst, sorted)
                }
                if recent == nil, !isQuery, self.isVisible && self.lastRecordedDirectory != root {
                    RecentItems.shared.record(root, directory: true)
                    self.lastRecordedDirectory = root
                }
                // Preserve expansions completed while the root was being refreshed.
                let completedMeanwhile = self.children.filter { !openFolders.contains($0.key) && self.expanded.contains($0.key) }
                self.observeTags(descendants.values.flatMap { $0 })
                self.children = descendants.filter { self.expanded.contains($0.key) }
                    .merging(completedMeanwhile) { _, newer in newer }
                for url in Array(self.expanded) where openFolders.contains(url) && self.children[url] == nil && !self.loadingFolders.contains(url) {
                    self.expand(url)
                }
                guard let items else { self.retainVisibleSelection(); self.revision += 1; return }
                self.observeTags(items)
                let pending = self.pendingSelection.flatMap { targets in
                    targets.first.map { CloudPaths.current.parent(of: $0).path == root.path } == true ? targets : nil
                }
                if pending != nil || (!self.selection.isEmpty && !isQuery && !self.searchActive) {
                    let wanted = pending ?? self.selection
                    var found = Set(items.lazy.map(\.url).filter(wanted.contains))
                    if self.hasSearchFilters || (!self.expanded.isEmpty && found.count < wanted.count) {
                        found = Set(self.sortedItems.lazy.map(\.url).filter(wanted.contains))
                    }
                    self.selection = found
                    if pending != nil {
                        self.pendingSelection = nil
                        self.requestScroll(Viewport(first: found.first))
                    }
                }
                self.revision += 1
                if recent == nil { self.startFolderSizes() }
            case .failure(let error):
                self.items = []
                self.children = [:]
                self.pendingSelection = nil
                self.selection.removeAll()
                self.errorMessage = error.localizedDescription
                self.accessDenied = FolderAccess.isReadDenied(error)
            }
        }
        if !keepSelection && searchActive { restartSearch() }
    }

    // MARK: Search in subfolders

    func stopSearch() {
        searchTask?.cancel()
        searching = false
    }

    func restartSearch(refresh: Bool = false) {
        searchTask?.cancel()
        // A refresh of the same query keeps the old rows selectable until
        // the replacement is ready. A new query must drop hidden targets.
        let replacing = refresh && searchActive && !searchResults.isEmpty
        if !replacing {
            searchResults = []
            if searchActive { selection.removeAll() }
        }
        foldersScanned = 0
        searchTruncated = false
        guard searchActive else { searching = false; return }
        searching = true
        let root = currentURL.standardizedFileURL
        let query = filter, criteria = criteria
        let hidden = showHidden
        searchTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
            let stream = AsyncStream<SearchBatch> { cont in
                let worker = Task.detached(priority: .userInitiated) {
                    let roots = TrashLocation.isCombined(root) ? TrashLocation.mountedRoots().filter { $0.resolvingSymlinksInPath().path == $0.path } : [root]
                    Self.scan(roots: roots, base: root, query: query, criteria: criteria, hidden: hidden, into: cont)
                    cont.finish()
                }
                cont.onTermination = { _ in worker.cancel() }
            }
            var replacement: [FileItem] = []
            for await batch in stream {
                guard let self, !Task.isCancelled else { return }
                if !batch.items.isEmpty {
                    self.observeTags(batch.items)
                    if replacing { replacement.append(contentsOf: batch.items) }
                    else { self.searchResults.append(contentsOf: batch.items) }
                }
                self.foldersScanned = batch.folders
                self.searchTruncated = batch.truncated
            }
            guard !Task.isCancelled else { return }
            if replacing {
                self?.searchResults = replacement
                self?.retainVisibleSelection()
            }
            self?.searching = false
            self?.finishHistory()
        }
    }

    nonisolated private static func scan(roots: [URL], base: URL, query: String, criteria: SearchCriteria, hidden: Bool, into cont: AsyncStream<SearchBatch>.Continuation) {
        var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
        if !hidden { options.insert(.skipsHiddenFiles) }
        let matcher = criteria.matcher(name: query)
        let relativeRoot = FileOperationSafety.RelativeRoot(base)
        let drive = CloudPaths.current.isDrive(base)
        let apps = drive ? CloudPaths.current.publicFolders() : []
        var batch = apps.filter { matcher.matches($0) }
        var folders = apps.count
        var found = batch.count
        var last = Date()
        traversal: for root in roots + apps.map(\.url) {
            let app = apps.first { $0.url == root }
            let appBase = app.map { FileOperationSafety.RelativeRoot($0.url) }
            guard let en = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey], options: options) else { continue }
            while let url = en.nextObject() as? URL {
                if Task.isCancelled { return }
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey])
                let directory = values?.isDirectory == true && values?.isPackage != true
                if directory { folders += 1 }
                let name = drive && directory && url.deletingLastPathComponent().path == base.path
                    ? CloudPaths.current.standardName(url) : nil
                if matcher.matches(url: url, directory: directory, size: values?.fileSize.map(Int64.init),
                                   modified: values?.contentModificationDate, fileName: name) {
                    let parent = url.deletingLastPathComponent()
                    var item = FileItem(url: url, presentedName: name)
                    if let app, let relative = appBase?.relative(parent) {
                        item.folder = relative.isEmpty ? app.name : "\(app.name)/\(relative)"
                    } else {
                        item.folder = relativeRoot.relative(parent) ?? parent.path
                    }
                    batch.append(item)
                    found += 1
                    if found >= 5000 { break traversal }
                }
                if Date().timeIntervalSince(last) > 0.15 {
                    cont.yield(SearchBatch(items: batch, folders: folders))
                    batch = []
                    last = Date()
                }
            }
        }
        cont.yield(SearchBatch(items: batch, folders: folders, truncated: found >= 5000))
    }

    // MARK: Watching the folder for changes made outside the app

    @ObservationIgnored private var watchID: UUID?
    @ObservationIgnored private var watchedURL: URL?

    @ObservationIgnored private var extraTrashWatches: [URL: UUID] = [:]

    private func syncTrashWatches(_ roots: [URL]) {
        guard isVisible && combinedTrash else { return }
        let external = Set(roots.filter { !TrashLocation.isCombined($0) })
        for old in extraTrashWatches.keys.filter({ !external.contains($0) }) {
            if let id = extraTrashWatches.removeValue(forKey: old) { DirectoryMonitor.shared.remove(id) }
        }
        for root in external where extraTrashWatches[root] == nil {
            // The user's trash may not exist until the first deletion on this disk.
            let volume = root.deletingLastPathComponent().deletingLastPathComponent()
            let path = root.path, prefix = path + "/"
            extraTrashWatches[root] = DirectoryMonitor.shared.observe(volume) { [weak self] paths in
                guard let self, self.combinedTrash, paths.isEmpty || paths.contains(where: {
                    $0 == path || $0.hasPrefix(prefix) || $0 == root.deletingLastPathComponent().path
                }) else { return }
                self.refreshVisibleDirectory()
            }
        }
    }

    private func stopWatching() {
        extraTrashWatches.values.forEach { DirectoryMonitor.shared.remove($0) }
        extraTrashWatches.removeAll()
        if let watchID { DirectoryMonitor.shared.remove(watchID) }
        watchID = nil
        watchedURL = nil
    }

    private func startWatching() {
        let root = currentURL
        guard root.isFileURL else { stopWatching(); return }
        guard isVisible, root != watchedURL else { return }
        stopWatching()
        watchedURL = root
        let cloud = CloudPaths.current
        let watchingDrive = cloud.isDrive(root)
        watchID = DirectoryMonitor.shared.observe(watchingDrive ? cloud.mobile : root) { [weak self] paths in
            guard let self, self.isVisible, self.currentURL == root else { return }
            // Ignore unrelated changes deep inside collapsed folders (especially Home/Library).
            if !self.searchActive && !paths.isEmpty && !UserDefaults.standard.bool(forKey: "calculateFolderSizes") {
                let visible = Set(([root] + Array(self.expanded)).map { $0.resolvingSymlinksInPath().path })
                var resolved = [String: String]()
                guard paths.contains(where: { path in
                    if visible.contains(path) { return true }
                    let entry = path as NSString
                    let parent = entry.deletingLastPathComponent
                    if visible.contains(parent) { return true }
                    if watchingDrive && (parent == cloud.mobile.path ||
                        (entry.lastPathComponent == "Documents" && (parent as NSString).deletingLastPathComponent == cloud.mobile.path)) {
                        return true
                    }
                    // A build or download can change thousands of siblings.
                    // Resolve each parent only once, including /var aliases.
                    let physical = resolved[parent] ?? URL(fileURLWithPath: parent, isDirectory: true).resolvingSymlinksInPath().path
                    resolved[parent] = physical
                    return visible.contains(physical) || (physical != parent &&
                        visible.contains((physical as NSString).appendingPathComponent(entry.lastPathComponent)))
                }) else { return }
            }
            self.refreshVisibleDirectory()
        }
    }

    struct ApplicationSizeRequest: Equatable, Sendable {
        let urls: Set<URL>
        let revision: Int
    }

    @ObservationIgnored private var applicationSizes = [URL: Int64]() { didSet { invalidateRoots() } }

    private func withApplicationSize(_ item: FileItem) -> FileItem {
        guard let size = applicationSizes[item.url], item.isApplicationBundle else { return item }
        var row = item
        row.size = size
        row.sizeCalculated = true
        return row
    }

    var applicationSizeRequest: ApplicationSizeRequest? {
        _ = rowRevision
        if let urls = cachedApplications {
            return urls.isEmpty ? nil : .init(urls: urls, revision: revision)
        }
        let roots = tagFilter != nil ? tagResults : searchActive ? searchResults : items
        var urls = Set(roots.lazy.filter(\.isApplicationBundle).map(\.url))
        if treeActive {
            for folder in expanded {
                if let list = children[folder] { urls.formUnion(list.lazy.filter(\.isApplicationBundle).map(\.url)) }
            }
        }
        cachedApplications = urls
        return urls.isEmpty ? nil : .init(urls: urls, revision: revision)
    }

    /// Bound to the lifetime of the list, so navigating away also cancels a slow volume scan.
    func loadApplicationSizes(_ request: ApplicationSizeRequest?) async {
        guard let request else {
            if !applicationSizes.isEmpty { applicationSizes = [:] }
            return
        }
        let worker = Task.detached(priority: .utility) { [weak self] in
            var indexed = [URL: Int64](), missing = [URL]()
            for url in request.urls {
                guard !Task.isCancelled else { return }
                if let size = ApplicationBundleSize.indexed(url) { indexed[url] = size }
                else { missing.append(url) }
            }
            await self?.setApplicationSizes(indexed)
            var lastUpdate = Date()
            for url in missing {
                guard !Task.isCancelled else { return }
                if let size = ApplicationBundleSize.measure(url) {
                    indexed[url] = size
                    if Date().timeIntervalSince(lastUpdate) >= 0.15 {
                        await self?.setApplicationSizes(indexed)
                        lastUpdate = Date()
                    }
                }
            }
            await self?.setApplicationSizes(indexed)
        }
        await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
    }

    private func setApplicationSizes(_ sizes: [URL: Int64]) {
        if !Task.isCancelled && sizes != applicationSizes { applicationSizes = sizes }
    }

    @ObservationIgnored private var sizeTask: Task<Void, Never>?

    /// Calculates the total size of every folder in the background when "Calculate all folder sizes" is on.
    private func startFolderSizes() {
        sizeTask?.cancel()
        guard isVisible, UserDefaults.standard.bool(forKey: "calculateFolderSizes") else { return }
        let folders = items.enumerated().compactMap { index, item in
            item.isDirectory && !item.isApplicationBundle ? (index, item.url) : nil
        }
        guard !folders.isEmpty else { return }
        let generation = loadGeneration
        sizeTask = Task.detached(priority: .utility) { [weak self] in
            var pending: [(Int, URL, Int64)] = []
            var lastUpdate = Date()
            for (index, url) in folders {
                guard !Task.isCancelled else { return }
                let size = autoreleasepool { FileTools.size(of: url) }
                pending.append((index, url, size))
                if Date().timeIntervalSince(lastUpdate) >= 0.15 {
                    await self?.applyFolderSizes(pending, generation: generation)
                    pending.removeAll(keepingCapacity: true)
                    lastUpdate = Date()
                }
            }
            await self?.applyFolderSizes(pending, generation: generation)
        }
    }

    private func applyFolderSizes(_ updates: [(Int, URL, Int64)], generation: UUID) {
        guard !Task.isCancelled, generation == loadGeneration, !updates.isEmpty else { return }
        // Apply to the live listing, preserving tag edits made during the walk.
        var rows = items
        for (index, url, size) in updates where rows.indices.contains(index) && rows[index].url == url {
            rows[index].size = size
            rows[index].sizeCalculated = true
        }
        items = rows
    }
}

nonisolated struct SearchBatch: Sendable {
    var items: [FileItem]
    var folders: Int
    var truncated = false
}
