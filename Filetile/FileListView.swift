import SwiftUI

struct FileListView: View {
    @Bindable var pane: PaneModel
    let app: AppModel

    @AppStorage("textSize") private var textSize = UIScale.defaultIndex
    @AppStorage("listRowHeight") private var rowHeight = DisplayPreferences.defaultRow
    @AppStorage("showExtensions") private var showExtensions = true
    @AppStorage("iconPreviews") private var previews = false
    @AppStorage("foldersFirst") private var foldersFirst = true
    @AppStorage("striped") private var striped = true
    @AppStorage("statusBar") private var statusBar = true
    @State private var visibilityOwner = UUID()
    private struct CapacityRequest: Equatable {
        let directory: URL
        let revision: Int
    }
    @State private var measuredCapacity: (directory: URL, value: VolumeCapacity)?

    private var scale: CGFloat { UIScale.value(textSize) }

    var body: some View {
        let _ = foldersFirst
        VStack(spacing: 0) {
            if pane.tagFilter == nil && TrashLocation.contains(pane.currentURL) {
                HStack(spacing: 8) {
                    if let job = app.trashDeletionJob {
                        ProgressView(value: job.fraction).frame(width: 50)
                        Text(job.currentName).lineLimit(1)
                        Button(L10n.tr("Stop")) { app.transfers.cancel(job) }
                            .help(L10n.tr("Stop before the next item; completed deletions cannot be undone"))
                    } else if app.preparingTrashDeletion {
                        Text(L10n.tr("Preparing…"))
                    }
                    Spacer(minLength: 0)
                    Button(L10n.tr("Move Out…")) {
                        app.activate(pane)
                        app.chooseFolderAndTransfer(pane.selection, move: true)
                    }
                    .disabled(pane.selection.isEmpty)
                    .help(L10n.tr("Move selected items out of Trash to a folder you choose"))
                    EmptyTrashButton(app: app)
                }
                .font(.caption).foregroundStyle(.secondary).padding(8)
                Divider()
            }
            if pane.hasSearchFilters {
                searchSummary
                Divider()
            }
            table
                .safeAreaInset(edge: .bottom) {
                    if let error = pane.errorMessage, pane.tagFilter != nil || !pane.items.isEmpty {
                        HStack {
                            Text(error).font(.caption).foregroundStyle(.orange)
                            Spacer()
                            Button(L10n.tr("Dismiss")) { pane.errorMessage = nil }
                        }.padding(8)
                    }
                }
                .overlay {
                    if pane.savedSearchID != nil && pane.tagResults.isEmpty {
                        if let issue = pane.smartFolderIssue {
                            ContentUnavailableView {
                                Label(issue, systemImage: "exclamationmark.circle")
                            } description: { EmptyView() } actions: { Button(L10n.tr("Retry")) { pane.refreshSmartFolder() } }
                        } else if pane.tagSearching {
                            ProgressView(L10n.tr("Searching…"))
                        } else {
                            ContentUnavailableView(L10n.tr("No matching items"), systemImage: "folder.badge.gearshape",
                                description: Text(L10n.tr("Results come from locations indexed by Spotlight.")))
                        }
                    } else if pane.isRecents && !pane.loading && pane.items.isEmpty {
                        ContentUnavailableView(L10n.tr("Recents"), systemImage: "clock", description: Text(L10n.tr("Files and folders you open in Filetile appear here.")))
                    } else if pane.tagFilter == nil && pane.loading && pane.items.isEmpty {
                        ProgressView(L10n.tr("Loading folder…"))
                    } else if let message = pane.errorMessage, pane.tagFilter == nil && pane.items.isEmpty {
                        ContentUnavailableView {
                            Label(pane.trashAccessDenied ? L10n.tr("Allow access to Trash") : L10n.tr("Cannot open folder"), systemImage: "lock")
                        } description: {
                            Text(pane.trashAccessDenied
                                 ? (pane.combinedTrash ? message + "\n" : "") + FolderAccess.trashAccessExplanation
                                 : pane.accessDenied ? message + "\n" + FolderAccess.folderAccessExplanation : message)
                        } actions: {
                            if pane.trashAccessDenied {
                                Button(L10n.tr("Open Privacy Settings")) { FolderAccess.openPrivacySettings() }
                                Button(L10n.tr("Reveal Current App")) { FolderAccess.revealCurrentApplication() }
                            } else if pane.accessDenied {
                                Button(L10n.tr("Open Files and Folders")) { FolderAccess.openFilesAndFolders() }
                            }
                            Button(L10n.tr("Retry")) { pane.refreshListing() }
                        }
                    } else if !pane.isAllTags && pane.sortedItems.isEmpty && !pane.loading {
                        emptyState.allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .bottom) {
                    if let hint = pane.dropHint {
                        Text(hint.message).font(.callout).lineLimit(1).truncationMode(.middle)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.regularMaterial, in: Capsule()).padding(10).allowsHitTesting(false)
                    }
                }
            if statusBar || pane.searchActive {
                Divider()
                HStack(spacing: 10) {
                    if pane.searching { ProgressView().controlSize(.small) }
                    statusLabel
                    if pane.searching {
                        Button(L10n.tr("Stop")) { pane.stopSearch() }.controlSize(.small)
                    }
                }
                .font(.system(size: 13 * scale))
                .foregroundStyle(Color.primary.opacity(0.55))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7 * scale)
                .background(Color(nsColor: .windowBackgroundColor))
                .task(id: capacityRequest) { [request = capacityRequest] in
                    guard let request else { measuredCapacity = nil; return }
                    let value = await Task.detached(priority: .utility) {
                        VolumeCapacity.read(at: request.directory)
                    }.value
                    guard !Task.isCancelled else { return }
                    measuredCapacity = value.map { (request.directory, $0) }
                }
            }
        }
        .onAppear { pane.setVisible(true, owner: visibilityOwner) }
        .task(id: pane.combinedTrash) {
            if pane.combinedTrash { FolderAccess.recordDiagnostics() }
        }
        .onChange(of: pane.isRecents ? RecentItems.shared.items : []) { _, _ in
            if pane.isRecents { pane.refreshVisibleDirectory() }
        }
        .onDisappear { pane.setVisible(false, owner: visibilityOwner) }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            if let id = pane.savedSearchID, let rule = SavedSearchStore.shared.item(id), rule.days > 0 { pane.refreshSmartFolder() }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in
            pane.refreshSmartFolder()
            if pane.combinedTrash || pane.isRecents { pane.refreshVisibleDirectory() }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in
            pane.refreshSmartFolder()
            if pane.combinedTrash || pane.isRecents { pane.refreshVisibleDirectory() }
        }
    }

    private var searchSummary: some View {
        let query = [pane.filter, pane.criteria.summary].filter { !$0.isEmpty }.joined(separator: " · ")
        let scope = pane.tagFilter != nil || !pane.currentURL.isFileURL
            ? pane.title : (pane.searchSubfolders ? L10n.tr("Subfolders") : L10n.tr("This folder"))
        return ViewThatFits(in: .horizontal) {
            searchRow(query: query, scope: scope, compact: false)
            searchRow(query: query, scope: scope, compact: true)
        }
        .font(.caption).padding(8)
    }

    private func searchRow(query: String, scope: String, compact: Bool) -> some View {
        HStack(spacing: 6) {
            Text(query).lineLimit(1).truncationMode(.middle).help(query)
            Spacer(minLength: 0)
            Text(scope).lineLimit(1).foregroundStyle(.secondary).help(scope)
            if pane.currentURL.isFileURL && pane.tagFilter == nil && !pane.combinedTrash && VaultLibrary.shared.owner(of: pane.currentURL) == nil {
                Button {
                    app.activate(pane)
                    app.savedSearchDialog = SavedSearch.draft(in: pane, importingFilters: true)
                } label: {
                    if compact { Image(systemName: "folder.badge.gearshape") }
                    else { Text(L10n.tr("Save as Smart Folder…")) }
                }
                .help(L10n.tr("Save as Smart Folder…"))
                .accessibilityLabel(L10n.tr("Save as Smart Folder…"))
                .fixedSize()
            }
            Button(L10n.tr("Edit…")) { app.activate(pane); app.activateSearch() }
                .fixedSize()
            Button(L10n.tr("Clear")) { pane.clearSearch() }
                .fixedSize()
        }
    }

    @ViewBuilder
    private var table: some View {
        if pane.isAllTags {
            TagCatalogView(pane: pane, app: app, scale: scale)
        } else {
            switch pane.mode {
            case .list: listTable
            case .icons: IconGridView(pane: pane, app: app, scale: scale)
            case .gallery: GalleryView(pane: pane, app: app, scale: scale).id(pane.columnLocation)
            }
        }
    }

    private var emptyState: some View {
        let state: (String, String)
        if pane.tagSearching || pane.searching { state = ("magnifyingglass", L10n.tr("Searching…")) }
        else if pane.hasSearchFilters { state = ("magnifyingglass", L10n.tr("No matching items")) }
        else if pane.tagFilter != nil { state = ("tag", L10n.tr("No items with this tag")) }
        else if pane.combinedTrash { state = ("trash", L10n.tr("Trash is empty")) }
        else { state = ("folder", L10n.tr("This folder is empty")) }
        return VStack(spacing: 8) {
            Image(systemName: state.0).font(.title2).accessibilityHidden(true)
            Text(state.1).font(.callout).multilineTextAlignment(.center)
        }.foregroundStyle(.secondary)
    }

    private var listTable: some View {
        let request = pane.applicationSizeRequest
        let location = pane.columnLocation
        return FileTableView(
            pane: pane, app: app,
            items: pane.sortedItems,
            selection: pane.selection,
            sortOrder: pane.isRecents ? pane.recentsSort : pane.sortOrder,
            scale: scale,
            striped: striped,
            columnLocation: location, columnLayout: pane.columnLayout(at: location),
            tagColorRevision: TagStore.shared.colorRevision,
            showFolder: pane.isRecents || pane.searchActive || pane.tagFilter != nil,
            rowSize: DisplayPreferences.rowHeight(rowHeight),
            showExtensions: showExtensions, previews: previews
        )
        .task(id: request) { await pane.loadApplicationSizes(request) }
    }

    private var capacityRequest: CapacityRequest? {
        guard statusBar, pane.currentURL.isFileURL, pane.tagFilter == nil, !pane.searchActive, !pane.combinedTrash else { return nil }
        return CapacityRequest(directory: pane.currentURL, revision: pane.revision)
    }

    @ViewBuilder private var statusLabel: some View {
        let summary = statusText
        if let measuredCapacity, measuredCapacity.directory == pane.currentURL, capacityRequest != nil {
            let capacity = measuredCapacity.value
            let full = summary + " · " + capacity.statusText
            let free = L10n.tr("\(FilePresentation.size(capacity.available)) available")
            ViewThatFits(in: .horizontal) {
                Text(full)
                Text(summary + " · " + free)
                Text(summary)
            }
            .lineLimit(1).help(full).accessibilityLabel(full)
        } else {
            Text(summary).lineLimit(1).help(summary)
        }
    }

    private var statusText: String {
        if pane.isAllTags { return L10n.tr("\(TagStore.shared.catalog(matching: pane.filter).count) tags") }
        if let tag = pane.tagFilter {
            let n = pane.hasSearchFilters ? pane.sortedItems.count : pane.tagResults.count
            let count = n == 1 ? L10n.tr("1 item") : L10n.tr("\(n) items")
            return (pane.tagSearching ? L10n.tr("Searching, ") : "") + (pane.savedSearchID != nil ? L10n.tr("\(count) in \(tag)") : L10n.tr("\(count) tagged \(tag)")) + (pane.smartFolderTruncated ? L10n.tr(" · Limit reached; narrow your search") : "")
        }
        if pane.searchActive {
            let n = pane.searchResults.count
            let results = n == 1 ? L10n.tr("1 result") : L10n.tr("\(n) results")
            let folders = pane.foldersScanned.formatted()
            return pane.searching ? L10n.tr("\(results), searching (\(folders) folders)") : L10n.tr("\(results) in \(folders) folders") + (pane.searchTruncated ? L10n.tr(" · Limit reached; narrow your search") : "")
        }
        let total = pane.sortedItems.count
        let selected = pane.selection.count
        let items = total == 1 ? L10n.tr("1 item") : L10n.tr("\(total) items")
        return selected > 0 ? L10n.tr("\(selected) of \(items) selected") : items
    }
}
