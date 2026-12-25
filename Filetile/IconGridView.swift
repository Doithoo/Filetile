import SwiftUI

/// Icon view: grid of large icons with names under them.
struct IconGridView: View {
    let pane: PaneModel
    let app: AppModel
    let scale: CGFloat
    @FocusState private var fileListFocused: Bool
    @AppStorage("gridIconSize") private var gridIconSize = DisplayPreferences.defaultGrid
    @AppStorage("showExtensions") private var showExtensions = true
    @AppStorage("iconPreviews") private var previews = false
    @AppStorage("foldersFirst") private var foldersFirst = true
    @State private var position = ScrollPosition(idType: URL.self)
    private var iconSide: CGFloat { DisplayPreferences.gridIconSize(gridIconSize) }

    var body: some View {
        let _ = foldersFirst
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: max(96, iconSide + 32)), spacing: 6)], spacing: 10) {
                ForEach(pane.sortedItems) { item in
                    let selected = pane.selection.contains(item.url)
                    VStack(spacing: 4) {
                        FileIcon(item: item, side: iconSide, previews: previews)
                            .frame(width: iconSide, height: iconSide)
                        Text(item.displayName(showExtension: showExtensions))
                            .font(.system(size: UIScale.gridFont(scale)))
                            .multilineTextAlignment(.center)
                            .lineLimit(2).truncationMode(.middle).help(item.name)
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .padding(.horizontal, 4)
                            .background(RoundedRectangle(cornerRadius: 4).fill(selected ? Color.filetile : Color.clear))
                        if pane.savedSearchID != nil {
                            Text(item.folder).font(.caption2).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.middle).help(item.folder)
                        }
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Color.primary.opacity(0.08) : Color.clear))
                    .fileTile(item, pane: pane, app: app)
                    .onTapGesture {
                        fileListFocused = true
                        app.activate(pane)
                        if NSEvent.modifierFlags.contains(.command) {
                            if selected { pane.selection.remove(item.url) } else { pane.selection.insert(item.url) }
                        } else {
                            pane.selection = [item.url]
                        }
                    }
                }
            }
            .scrollTargetLayout()
            .padding(12)
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { max(0, $0.contentOffset.y) } action: { _, y in
            if !pane.loading && !pane.sortedItems.isEmpty { pane.viewport = .init(y: y) }
        }
        .onChange(of: pane.scrollRevision, initial: true) { previous, revision in
            let target = previous == revision ? pane.viewport : pane.scrollTarget
            if let first = target.first { position.scrollTo(id: first, anchor: .top) }
            else { position.scrollTo(y: target.y) }
        }
        .fileDropTargets(pane: pane, app: app) { delta in
            position.scrollTo(y: max(0, pane.viewport.y + delta))
        }
        .fileTileContainer(pane: pane, app: app, focus: $fileListFocused)
        .onChange(of: app.active.id, initial: true) { _, id in
            if id == pane.id && !app.globalSearch.isPresented { fileListFocused = true }
        }
        .onTapGesture {
            app.activate(pane)
            fileListFocused = true
            pane.selection = []
        }
    }
}

// The grid and gallery share drag negotiation, contextual menus and keyboard actions.
extension View {
    func fileTile(_ item: FileItem, pane: PaneModel, app: AppModel) -> some View {
        self
            .contentShape(Rectangle())
            .draggable(containerItemID: item.url)
            .dragConfiguration(.init(operationsWithinApp: .init(allowMove: true),
                                     operationsOutsideApp: .init(allowMove: true)))
            .accessibilityAction(named: Text(L10n.tr("Show actions"))) {
                FileItemMenu(pane: pane, app: app).menu(for: item)
                    .popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
            }
            .onTapGesture(count: 2) { app.openItems([item.url], in: pane) }
            .anchorPreference(key: FileDropFrames.self, value: .bounds) {
                anchor in [item: anchor]
            }
    }

    func fileDropTargets(pane: PaneModel, app: AppModel,
                         scrollBy: @escaping (CGFloat) -> Void = { _ in }) -> some View {
        self
            .overlayPreferenceValue(FileDropFrames.self) { anchors in
                GeometryReader { geometry in
                    IconFileDropSurface(app: app, pane: pane,
                                        frames: anchors.mapValues { geometry[$0] }, scrollBy: scrollBy)
                }
            }
    }

    func fileTileContainer(pane: PaneModel, app: AppModel, focus: FocusState<Bool>.Binding) -> some View {
        self
            .dragContainer(for: URL.self, itemID: \.self) { (ids: [URL]) in
                ids.contains(where: CloudPaths.current.isAppRoot) ? [] : ids
            }
            .dragContainerSelection(Array(pane.selection))
            .focusable()
            .focusEffectDisabled()
            .focused(focus)
            .onCommand(#selector(NSResponder.selectAll(_:))) {
                app.activate(pane); pane.selection = Set(pane.sortedItems.map(\.url))
            }
            .onCommand(#selector(NSText.copy(_:))) {
                app.activate(pane); FileClipboard.shared.write(pane.selection)
            }
            .onCommand(#selector(NSText.cut(_:))) {
                app.activate(pane); FileClipboard.shared.write(pane.selection, cut: true)
            }
            .onCommand(#selector(NSText.paste(_:))) {
                app.activate(pane); FileClipboard.shared.paste(in: pane, app: app)
            }
            .onKeyPress(.return, phases: .down) { press in
                guard press.modifiers.intersection([.command, .option, .control, .shift]).isEmpty,
                      app.active === pane, !pane.selection.isEmpty else { return .ignored }
                app.beginRename(pane.selection)
                return .handled
            }
            .onKeyPress(.space, phases: .down) { press in
                guard press.modifiers.intersection([.command, .option, .control]).isEmpty,
                      !pane.selection.isEmpty else { return .ignored }
                app.activate(pane)
                app.quickLook(pane.selection, toggle: true)
                return .handled
            }
            .background(Color(nsColor: .textBackgroundColor))
            .accessibilityAction(named: Text(L10n.tr("Folder actions"))) {
                FileItemMenu(pane: pane, app: app).menu(for: nil)
                    .popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
            }
    }
}
