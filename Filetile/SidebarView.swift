import SwiftUI
import UniformTypeIdentifiers

struct Place: Identifiable, Hashable {
    let name: String
    let icon: String
    let url: URL
    var sync: CloudSync = .unknown
    var id: URL { url }
}

private enum SidebarAction {
    case command(String, symbol: String, busy: Bool = false, perform: () -> Void)
    case iCloud(CloudSync)
}

/// Reserve the same trailing slot for cloud, devices and section headings. Keep hover
/// state local so moving between rows never refreshes the mounted volume list.
private struct SidebarActionRow<Content: View>: View {
    let scale: CGFloat
    let action: SidebarAction?
    @ViewBuilder var content: () -> Content

    @State private var hovered = false
    @State private var showingSync = false
    @FocusState private var focused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func button<Label: View>(_ title: String, busy: Bool = false,
                                     perform: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        let visible = hovered || focused || voiceOver || busy || showingSync
        return Button(action: perform) {
            label().frame(width: 24 * scale, height: 24 * scale).contentShape(Rectangle())
        }
        .buttonStyle(AccessoryButtonStyle())
        .focused($focused)
        .disabled(busy)
        .accessibilityLabel(title)
        .toolbarHelp(title)
        .opacity(visible ? 1 : 0)
        .allowsHitTesting(visible)
        .animation(reduceMotion || busy ? nil : .easeOut(duration: 0.1), value: visible)
    }

    var body: some View {
        HStack(spacing: 0) {
            content()
            switch action {
            case let .command(title, symbol, busy, perform):
                button(title, busy: busy, perform: perform) {
                    if busy {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: symbol).font(.system(size: 11 * scale, weight: .medium))
                    }
                }
                .padding(.trailing, 6)
            case let .iCloud(sync):
                button(L10n.tr("Show iCloud sync status"), perform: {
                    showingSync.toggle()
                    if showingSync { CloudSidebar.shared.refresh() }
                }) {
                    Image(systemName: sync.badge?.symbol ?? "questionmark.circle")
                        .font(.system(size: 13 * scale))
                        .foregroundStyle(sync == .problem ? Color.orange : Color.secondary)
                }
                .accessibilityValue(sync.badge?.label ?? L10n.tr("Sync status unavailable"))
                .popover(isPresented: $showingSync, arrowEdge: .trailing) {
                    CloudSyncDetails()
                }
                .padding(.trailing, 6)
            case nil:
                EmptyView()
            }
        }
        .contentShape(Rectangle())
        .onHover { if action != nil { hovered = $0 } }
    }
}

private struct CloudSyncDetails: View {
    var body: some View {
        let store = CloudSidebar.shared
        let sync = store.locations.first { CloudPaths.current.isDrive($0.url) }?.sync ?? .unknown
        VStack(alignment: .leading, spacing: 4) {
            Text(sync.badge?.label ?? L10n.tr("Sync status unavailable"))
                .font(.system(size: 15, weight: .semibold))
            Group {
                if sync == .current || sync == .syncing, let date = store.driveCheckedAt {
                    Text(L10n.tr("Root folder checked at \(date.formatted(date: .omitted, time: .shortened))"))
                } else {
                    Text(L10n.tr("Check iCloud Drive in Finder."))
                }
            }
            .font(.body)
            .foregroundStyle(.secondary)
        }
        .fixedSize()
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
    }
}

struct SidebarView: View {
    let app: AppModel
    let trashURL: URL
    @AppStorage("textSize") private var textSize = 1

    init(app: AppModel, trashURL: URL = TrashLocation.home) {
        self.app = app
        self.trashURL = trashURL
    }

    private var favorites: [Place] {
        app.favorites.urls.filter { $0.standardizedFileURL.path != TrashLocation.home.path }
            .map { app.favorites.place(for: $0) }
    }

    @AppStorage("sidebarCollapsed") private var collapsedRaw = ""

    private func isCollapsed(_ title: String) -> Bool { collapsedRaw.split(separator: ",").contains(Substring(title)) }

    private func toggleCollapsed(_ title: String) {
        var set = Set(collapsedRaw.split(separator: ",").map(String.init))
        if set.contains(title) { set.remove(title) } else { set.insert(title) }
        collapsedRaw = set.joined(separator: ",")
    }

    @AppStorage("sidebarOrder") private var orderRaw = "Favorites,Devices,Cloud,Shared,Searches,Tags"
    @State private var draggingSection: String?
    /// Order while dragging; a plain @State so moves animate (the saved order follows).
    @State private var liveOrder: [String]?
    @State private var draggingFavorite: URL?

    private static let allSections = ["Devices", "Cloud", "Shared", "Favorites", "Searches", "Tags"]

    /// Saved section order; unknown names are dropped and missing ones appended.
    private var order: [String] {
        if let liveOrder { return liveOrder }
        var out: [String] = []
        for t in orderRaw.split(separator: ",").map(String.init) where Self.allSections.contains(t) && !out.contains(t) { out.append(t) }
        for t in Self.allSections where !out.contains(t) { out.append(t) }
        return out
    }

    /// Moves a section to the position of `target` (below it when dragged downwards, above it when dragged upwards).
    private func moveSection(_ title: String, onto target: String) {
        var o = order
        guard let from = o.firstIndex(of: title), let to = o.firstIndex(of: target), from != to else { return }
        o.remove(at: from)
        o.insert(title, at: to)
        liveOrder = o
        orderRaw = o.joined(separator: ",")
    }

    /// Clears the drag state once the mouse button is released, also when the drag is cancelled.
    private func watchDragEnd() {
        Task { @MainActor in
            while NSEvent.pressedMouseButtons != 0 { try? await Task.sleep(for: .milliseconds(100)) }
            try? await Task.sleep(for: .milliseconds(150))
            draggingSection = nil
            draggingFavorite = nil
        }
    }

    private func dragCard(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13 * s, weight: .semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8 * s)
            .frame(width: 200 * s, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(.regularMaterial))
    }

    private func sectionDelegate(_ title: String, urls: Bool = false) -> SectionDropDelegate {
        SectionDropDelegate(
            title: title,
            dragging: $draggingSection,
            draggingFavorite: draggingFavorite,
            acceptsURLs: urls,
            move: { from, to in moveSection(from, onto: to) },
            favorites: app.favorites
        )
    }

    @ViewBuilder private func sectionView(_ title: String) -> some View {
        switch title {
        case "Devices":
            section("Devices", devices, ejectable: true)
                .onDrop(of: [.text], delegate: sectionDelegate("Devices"))
        case "Cloud":
            if !CloudSidebar.shared.locations.isEmpty {
                section("Cloud", cloud)
                    .onDrop(of: [.text], delegate: sectionDelegate("Cloud"))
            }
        case "Shared":
            shared
                .onDrop(of: [.text], delegate: sectionDelegate("Shared"))
        case "Searches":
            searchesSection
                .onDrop(of: [.text], delegate: sectionDelegate("Searches"))
        case "Tags":
            tagsSection
                .onDrop(of: [.text], delegate: sectionDelegate("Tags"))
        default:
            section("Favorites", favorites, isFavorites: true)
                .onDrop(of: [.text, .fileURL], delegate: sectionDelegate("Favorites", urls: true))
        }
    }

    @State private var tick = 0

    private var devices: [Place] {
        _ = tick
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsInternalKey, .volumeIsLocalKey]
        let vols = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        return vols.map { url in
            let v = try? url.resourceValues(forKeys: Set(keys))
            let name = url.path == "/" ? FileManager.default.displayName(atPath: "/") : (v?.volumeName ?? url.lastPathComponent)
            return Place(name: name, icon: v?.volumeIsLocal == false ? "network" : ((v?.volumeIsInternal ?? true) ? "internaldrive" : "externaldrive"), url: url)
        }
    }

    /// iCloud Drive and cloud providers (Google Drive, Dropbox, OneDrive) that exist on this Mac.
    private var cloud: [Place] {
        CloudSidebar.shared.visible.map { Place(name: $0.name, icon: $0.icon, url: $0.url, sync: $0.sync) }
    }

    private var s: CGFloat { UIScale.value(textSize) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14 * s) {
                if showDropStack { dropStack }
                VaultSidebar(app: app)
                ForEach(order, id: \.self) { title in
                    sectionView(title)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollContentBackground(.hidden)
        .onAppear { CloudSidebar.shared.start() }
        .onDisappear { CloudSidebar.shared.stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in CloudSidebar.shared.refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in tick += 1; CloudSidebar.shared.refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in tick += 1; CloudSidebar.shared.refresh() }
    }

    private func sectionHeader(_ title: String, addTitle: String? = nil,
                               add: @escaping () -> Void = {}) -> some View {
        let label = title == "Searches" ? L10n.tr("Smart Folders") : L10n.key(title)
        let collapsed = isCollapsed(title)
        return SidebarActionRow(scale: s, action: addTitle.map { .command($0, symbol: "plus", perform: add) }) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) { toggleCollapsed(title) }
            } label: {
                HStack(spacing: 4) {
                    Text(label).font(.system(size: 11.5 * s, weight: .semibold))
                    Image(systemName: collapsed ? "chevron.right" : "chevron.down")
                        .font(.system(size: 8 * s, weight: .bold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.secondary)
                .frame(minHeight: 20 * s)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityValue(collapsed ? L10n.tr("Collapsed") : L10n.tr("Expanded"))
            .onDrag {
                draggingSection = title
                watchDragEnd()
                return NSItemProvider(object: title as NSString)
            } preview: { dragCard(label) }
            .padding(.leading, 8)
        }
        .padding(.bottom, 2 * s)
    }

    @ViewBuilder private var cloudMenu: some View {
        let store = CloudSidebar.shared
        ForEach(store.locations, id: \.url) { location in
            Toggle(location.name, isOn: Binding(
                get: { !store.hidden.contains(location.url.path) },
                set: { visible in
                    if visible { store.restore(location.url) }
                    else { store.hide(location.url) }
                }))
        }
        Divider()
        Button(L10n.tr("Refresh")) { store.refresh() }
    }

    private func section(_ title: String, _ places: [Place], ejectable: Bool = false, isFavorites: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2 * s) {
            if title == "Cloud" {
                sectionHeader(title)
                    .contextMenu { cloudMenu }
                    .help(L10n.tr("Right-click to show or hide cloud drives"))
                if places.isEmpty && !isCollapsed(title) {
                    Menu { cloudMenu } label: {
                        Text(L10n.tr("Show Cloud Drives…")).font(.system(size: 12 * s))
                    }
                    .menuStyle(.borderlessButton)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                }
            } else {
                sectionHeader(title)
            }
            if isFavorites && !isCollapsed(title) {
                SidebarRecents(app: app, scale: s)
                SidebarAirDrop(app: app, scale: s)
            }
            ForEach(isCollapsed(title) ? [] : places) { p in
                let pane = app.active
                let on = pane.currentURL.isFileURL && pane.tagFilter == nil
                    && pane.currentURL.standardizedFileURL.path == p.url.standardizedFileURL.path
                SidebarActionRow(scale: s, action: sidebarAction(for: p, in: title, ejectable: ejectable)) {
                    Button { app.active.navigate(to: p.url) } label: {
                        HStack(spacing: 8 * s) {
                            Image(systemName: p.icon)
                                .font(.system(size: 12.5 * s))
                                .foregroundStyle(Color.filetile)
                                .frame(width: 20 * s)
                            Text(p.name)
                                .font(.system(size: 13 * s))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .toolbarHelp(p.name)
                            Spacer(minLength: 0)
                        }
                        .padding(.leading, 8)
                        .padding(.vertical, 5 * s)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .background { SidebarSelection(selected: on) }
                .modifier(FavoriteRowModifier(enabled: isFavorites, url: p.url, app: app, dragging: $draggingFavorite,
                                              card: dragCard(p.name), onDragStart: watchDragEnd))
                .contextMenu {
                    FolderActions(app: app, pane: pane, url: p.url,
                                  origin: isFavorites ? .favorite : ejectable ? .device : .cloud)
                }
            }
            if isFavorites && !isCollapsed(title) { trashRow }
        }
    }

    private func sidebarAction(for place: Place, in section: String, ejectable: Bool) -> SidebarAction? {
        if section == "Cloud", CloudPaths.current.isDrive(place.url) { return .iCloud(place.sync) }
        guard ejectable, place.url.path != "/" else { return nil }
        return .command(L10n.tr("Eject \(place.name)"), symbol: "eject.fill",
                        busy: VolumeEjection.shared.isPending(place.url), perform: { app.eject(place.url) })
    }

    private var trashRow: some View {
        let on = app.active.tagFilter == nil && TrashLocation.contains(app.active.currentURL)
        return Button { app.openTrash(at: trashURL) } label: {
            HStack(spacing: 8 * s) {
                Image(systemName: "trash")
                    .font(.system(size: 12.5 * s)).foregroundStyle(Color.filetile)
                    .frame(width: 20 * s)
                Text(L10n.tr("Trash")).font(.system(size: 13 * s)).foregroundStyle(Color.primary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 5 * s)
            .background { SidebarSelection(selected: on) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .toolbarHelp(L10n.tr("Open Trash from this Mac and connected disks in the selected pane."))
        .accessibilityLabel(L10n.tr("Trash"))
        .accessibilityIdentifier("sidebar-trash")
        .contextMenu {
            Button(L10n.tr("Open Trash")) { app.openTrash(at: trashURL) }
            Button(L10n.tr("Open in New Tab")) { app.activeGroup.newTab(at: trashURL) }
            Button(L10n.tr("Open in New Window")) { app.openWindow?(trashURL) }
            Divider()
            EmptyTrashButton(app: app)
        }
    }

    private func tagCircle(_ color: NSColor?) -> some View {
        Group {
            if let color {
                Circle().fill(Color(nsColor: color))
            } else {
                Circle().strokeBorder(Color.primary.opacity(0.45), lineWidth: 1.4)
            }
        }
        .frame(width: 10.5 * s, height: 10.5 * s)
    }

    private var searchesSection: some View {
        let store = SavedSearchStore.shared
        return VStack(alignment: .leading, spacing: 2 * s) {
            sectionHeader("Searches", addTitle: L10n.tr("New Smart Folder…")) {
                app.savedSearchDialog = SavedSearch.draft(in: app.active)
            }
            if !isCollapsed("Searches") {
                ForEach(store.items) { search in
                    let on = app.active.savedSearchID == search.id
                    HStack(spacing: 8 * s) {
                        Image(systemName: "folder.badge.gearshape")
                            .font(.system(size: 12.5 * s))
                            .foregroundStyle(Color.filetile)
                            .frame(width: 20 * s)
                        Text(search.name)
                            .font(.system(size: 13 * s))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5 * s)
                    .background { SidebarSelection(selected: on) }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        app.active.showSaved(search)
                    }
                    .contextMenu {
                        Button(L10n.tr("Open in New Tab")) {
                            app.activeGroup.newTab(at: app.active.currentURL)
                            app.active.showSaved(search, remember: false)
                        }
                        Divider()
                        Button(L10n.tr("Edit Smart Folder")) { app.savedSearchDialog = search }
                        Button(L10n.tr("Remove Smart Folder")) {
                            store.remove(search.id)
                        }
                    }
                }
            }
        }
    }

    @State private var creatingTag = false
    @State private var editingTag: TagInfo?

    private var tagsSection: some View {
        let store = TagStore.shared
        return VStack(alignment: .leading, spacing: 2 * s) {
            sectionHeader("Tags", addTitle: L10n.tr("New Tag…")) { creatingTag = true }
            if !isCollapsed("Tags") {
                ForEach(store.sidebar) { tag in
                    let on = app.active.tagFilter == tag.name && app.active.savedSearchID == nil
                    HStack(spacing: 8 * s) {
                        tagCircle(tag.color)
                            .frame(width: 20 * s)
                        Text(tag.name)
                            .font(.system(size: 13 * s))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5 * s)
                    .background { SidebarSelection(selected: on) }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if on {
                            // Second click on the selected tag leaves the tag view.
                            app.active.clearTag()
                            app.active.load()
                        } else {
                            app.active.showTag(tag.name)
                        }
                    }
                    .contextMenu {
                        Button(L10n.tr("Open in New Tab")) {
                            app.activeGroup.newTab(at: app.active.currentURL)
                            app.active.showTag(tag.name, remember: false)
                        }
                        if !store.isStandard(tag.name) {
                            Divider()
                            Button(L10n.tr("Tag Color…")) { editingTag = tag }
                            Button(L10n.tr("Delete Tag…"), role: .destructive) { app.pendingTagDeletion = tag.name }
                        }
                    }
                }
                tagAction(L10n.tr("All Tags"), icon: "tag", selected: app.active.isAllTags) {
                    app.active.navigate(to: PaneModel.allTagsURL)
                }
                .contextMenu {
                    Button(L10n.tr("Open in New Tab")) { app.activeGroup.newTab(at: PaneModel.allTagsURL) }
                    Button(L10n.tr("Open in New Window")) { app.openWindow?(PaneModel.allTagsURL) }
                    Divider()
                    Button(L10n.tr("New Tag…")) { creatingTag = true }
                }
            }
        }
        .sheet(item: $editingTag) { EditTagColorSheet(tag: $0) }
        .sheet(isPresented: $creatingTag) { NewSidebarTagSheet() }
    }

    private func tagAction(_ title: String, icon: String, selected: Bool = false,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8 * s) {
                Image(systemName: icon).foregroundStyle(.secondary).frame(width: 20 * s)
                Text(title).lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.system(size: 13 * s))
            .padding(.horizontal, 8).padding(.vertical, 5 * s)
            .background { SidebarSelection(selected: selected) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .toolbarHelp(title)
    }

    @AppStorage("showDropStack") private var showDropStack = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropTargeted = false

    private var shared: some View {
        VStack(alignment: .leading, spacing: 2 * s) {
            sectionHeader("Shared", addTitle: L10n.tr("Connect to Server")) { app.showConnect = true }
                .task(id: isCollapsed("Shared")) {
                    if !isCollapsed("Shared") { app.network.start() }
                }
            if !isCollapsed("Shared") {
                ForEach(app.network.servers) { server in
                    HStack(spacing: 8 * s) {
                        Image(systemName: "desktopcomputer")
                            .font(.system(size: 12.5 * s))
                            .foregroundStyle(Color.filetile)
                            .frame(width: 20 * s)
                        Text(server.name).font(.system(size: 13 * s)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5 * s)
                    .contentShape(Rectangle())
                    .help(L10n.tr("Connect to \(server.name)"))
                    .onTapGesture { app.network.connect(server) }
                    .contextMenu {
                        Button(L10n.tr("Connect to \(server.name)")) { app.network.connect(server) }
                        Button(L10n.tr("Connect to Server")) { app.showConnect = true }
                    }
                }
            }
        }
    }

    private var dropStack: some View {
        VStack(alignment: .leading, spacing: 6 * s) {
            HStack(spacing: 8 * s) {
                Image(systemName: "square.3.layers.3d").frame(width: 20 * s)
                Text(L10n.tr("Drop Stack")).lineLimit(1)
                Spacer(minLength: 0)
                if !app.dropStack.isEmpty {
                    Text(app.dropStack.count.formatted()).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 13 * s))
            .foregroundStyle(dropTargeted ? Color.filetile : Color.secondary)
            .padding(.horizontal, 8).padding(.vertical, 5 * s)
            .help(L10n.tr("Drag files here to collect them"))
            if app.dropStack.isEmpty && dropTargeted {
                VStack(spacing: 4 * s) {
                    Text(L10n.tr("Drag files here to collect them"))
                        .font(.system(size: 13 * s))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Color.primary.opacity(0.5))
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12 * s)
            } else if !app.dropStack.isEmpty {
                VStack(spacing: 0) {
                    DropStackList(urls: app.dropStack, scale: s) { removed in
                        app.dropStack.removeAll { removed.contains($0) }
                    }
                    .frame(height: DropStackList.rowHeight(s) * CGFloat(min(app.dropStack.count, 5)))
                    Button(L10n.tr("Clear")) { app.dropStack.removeAll() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5 * s))
                        .foregroundStyle(Color.primary.opacity(0.5))
                        .padding(.top, 4 * s)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 8)
                }
                .padding(.vertical, 6 * s)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(dropTargeted ? Color.filetile : Color.clear)
                .allowsHitTesting(false)
        )
        .contentShape(Rectangle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: dropTargeted)
        .dropDestination(for: URL.self) { urls, _ in
            let before = app.dropStack.count
            for u in urls where !app.dropStack.contains(u) { app.dropStack.append(u) }
            if app.dropStack.count > before { UsageCounts.shared.use(.stack) }
            return true
        } isTargeted: { dropTargeted = $0 }
    }
}

/// Drag to reorder (live, with animation), drop folders to add (Favorites only).
struct FavoriteRowModifier<Card: View>: ViewModifier {
    let enabled: Bool
    let url: URL
    let app: AppModel
    @Binding var dragging: URL?
    let card: Card
    let onDragStart: () -> Void

    func body(content: Content) -> some View {
        if enabled {
            content
                .onDrag {
                    dragging = url
                    onDragStart()
                    return NSItemProvider(object: url as NSURL)
                } preview: {
                    card
                }
                .onDrop(of: [.fileURL], delegate: FavoriteRowDropDelegate(url: url, dragging: $dragging, app: app))
        } else {
            content
        }
    }
}

/// Reads file URLs from a drop and hands each one over on the main actor.
@MainActor
func addDroppedURLs(_ info: DropInfo, to store: FavoritesStore, before: URL?) {
    for provider in info.itemProviders(for: [.fileURL]) {
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in store.insert([url], before: before) }
        }
    }
}

/// Dropping on a Favorites row: a favorite being moved slides into place (move cursor, no plus);
/// folders from a file list are added before the row (plus cursor).
struct FavoriteRowDropDelegate: DropDelegate {
    let url: URL
    @Binding var dragging: URL?
    let app: AppModel

    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: [.fileURL]) }

    func dropEntered(info: DropInfo) {
        guard let d = dragging, d != url else { return }
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeInOut(duration: 0.16)) { app.favorites.move(d, onto: url) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: dragging != nil ? .move : .copy)
    }

    func performDrop(info: DropInfo) -> Bool {
        if dragging != nil { dragging = nil; return true }
        addDroppedURLs(info, to: app.favorites, before: url)
        return true
    }
}

/// Dropping on a sidebar section: a dragged section slides into place (move cursor);
/// on Favorites, folders from a file list are added at the end.
struct SectionDropDelegate: DropDelegate {
    let title: String
    @Binding var dragging: String?
    let draggingFavorite: URL?
    let acceptsURLs: Bool
    let move: (String, String) -> Void
    let favorites: FavoritesStore

    func validateDrop(info: DropInfo) -> Bool {
        dragging != nil || (acceptsURLs && info.hasItemsConforming(to: [.fileURL]))
    }

    func dropEntered(info: DropInfo) {
        guard let d = dragging, d != title else { return }
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeInOut(duration: 0.16)) { move(d, title) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: (dragging != nil || draggingFavorite != nil) ? .move : .copy)
    }

    func performDrop(info: DropInfo) -> Bool {
        if dragging != nil { dragging = nil; return true }
        if draggingFavorite != nil { return true }
        guard acceptsURLs else { return false }
        addDroppedURLs(info, to: favorites, before: nil)
        return true
    }
}
