import SwiftUI
import AppKit

// MARK: - Window drag area (the window has no title bar, the toolbar moves it)

private final class DragNSView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
}

struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragNSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Button style

private enum ToolButtonLayout {
    case standalone, segment(width: CGFloat), viewMenu
}

private struct ToolButtonFace: ViewModifier {
    let metrics: ToolbarMetrics
    let caption: String?
    var pressed = false
    let layout: ToolButtonLayout
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        let highlight = Color.primary.opacity(isEnabled ? (pressed ? 0.14 : hovered ? 0.065 : 0) : 0)
        Group {
            switch layout {
            case .segment(let width):
                content.font(metrics.symbol)
                    .frame(width: width, height: metrics.diameter)
                    .background { Circle().fill(highlight).padding(3 * metrics.scale) }
            case .viewMenu:
                content
                    .frame(width: metrics.viewWidth, height: metrics.diameter)
                    .background(highlight, in: Capsule())
                    .toolbarFace(metrics, caption: caption, width: metrics.viewSlot)
            case .standalone:
                content.font(metrics.symbol)
                    .frame(width: metrics.diameter, height: metrics.diameter)
                    .background(highlight, in: Capsule())
                    .toolbarFace(metrics, caption: caption, width: metrics.slot)
            }
        }
        .opacity(isEnabled ? 1 : 0.35)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.11), value: hovered)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: pressed)
    }
}

private struct ToolButtonStyle: ButtonStyle {
    let metrics: ToolbarMetrics
    var caption: String? = nil
    var layout: ToolButtonLayout = .standalone

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(ToolButtonFace(metrics: metrics, caption: caption,
                                                     pressed: configuration.isPressed, layout: layout))
    }
}

private struct HistoryDivider: View {
    let metrics: ToolbarMetrics
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(contrast == .increased ? 0.5 : 0.18))
            .frame(width: 1, height: 18 * metrics.scale)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct HistoryButtons: View {
    let pane: PaneModel
    let metrics: ToolbarMetrics
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            Button { pane.goBack() } label: { Image(systemName: "chevron.left") }
                .disabled(!pane.canGoBack)
                .toolbarHelp(pane.canGoBack ? L10n.tr("Back") : L10n.tr("Back — No previous folder"))
                .accessibilityLabel(L10n.tr("Back"))
            Button { pane.goForward() } label: { Image(systemName: "chevron.right") }
                .disabled(!pane.canGoForward)
                .toolbarHelp(pane.canGoForward ? L10n.tr("Forward") : L10n.tr("Forward — No next folder"))
                .accessibilityLabel(L10n.tr("Forward"))
        }
        .foregroundStyle(.primary)
        .buttonStyle(ToolButtonStyle(metrics: metrics, layout: .segment(width: metrics.segment)))
        .overlay {
            HistoryDivider(metrics: metrics)
                .opacity(hovered ? 0 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.11), value: hovered)
        }
        .onHover { hovered = $0 }
    }
}

private struct ViewMenuGlyph: View {
    let mode: PaneViewMode
    let s: CGFloat

    var body: some View {
        HStack(spacing: 5 * s) {
            Image(systemName: mode.symbol)
                .font(.system(size: 14 * s))
                .frame(width: 18 * s)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 9 * s, weight: .semibold))
        }
        .foregroundStyle(.primary.opacity(0.78))
    }
}

// MARK: - Toolbar

/// Use the same geometry for fitting and drawing. When a pair loses one member
/// to overflow, the remaining action goes back to a standalone circular button.
struct ToolbarLayout {
    let visible: [ToolbarRun]
    let hidden: [ToolbarEntry]
    let searchWidth: CGFloat

    init(entries: [ToolbarEntry], metrics: ToolbarMetrics, available: CGFloat, expanded: Bool) {
        var runs = ToolbarRun.make(entries)
        let gap = metrics.spacing
        let minimum = expanded ? 180 * metrics.scale : metrics.slot
        var used = runs.reduce(CGFloat.zero) { total, run in
            total + (run.first.kind == "search" ? minimum : metrics.width(of: run)) + gap
        }
        for kind in ["title", "space"] where used > available {
            while used > available, let index = runs.lastIndex(where: { $0.first.kind == kind }) {
                used -= metrics.width(of: runs.remove(at: index)) + gap
            }
        }
        var overflow = Set<UUID>()
        while used > available {
            let optional = runs.lastIndex { !["backfwd", "view", "search", "flex"].contains($0.first.kind) }
            guard let index = optional ?? runs.lastIndex(where: { $0.first.kind != "search" }) else { break }
            let run = runs[index]
            used -= metrics.width(of: run) + gap
            if run.entries.count == 1 {
                runs.remove(at: index)
            } else {
                runs[index].removeTrailingAction()
                used += metrics.width(of: runs[index]) + gap
            }
            if run.first.kind != "flex", let last = run.entries.last {
                if overflow.isEmpty { used += metrics.slot + gap }
                overflow.insert(last.id)
            }
        }
        visible = runs
        hidden = overflow.isEmpty ? [] : entries.filter { overflow.contains($0.id) }
        // If even Search + More cannot fit at the preferred width, let the
        // field give up space rather than pushing the inspector offscreen.
        searchWidth = expanded ? min(268 * metrics.scale, max(metrics.slot, minimum + available - used)) : metrics.slot
    }
}

struct CustomToolbar: View {
    let app: AppModel
    var previewEntries: [ToolbarEntry]? = nil
    @AppStorage("textSize") private var textSize = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var temporarySearch = ToolbarEntry(kind: "search")
    private var model: ToolbarModel { previewEntries == nil ? app.toolbarModel : app.toolbarDraft ?? app.toolbarModel }
    private var expanded: Bool { previewEntries == nil && app.globalSearch.isPresented }
    private var s: CGFloat { UIScale.value(textSize) }

    private var metrics: ToolbarMetrics { ToolbarMetrics(scale: s, showsLabels: model.showLabels) }

    private var controls: some View {
        GeometryReader { geo in
            let entries = previewEntries ?? model.entries
            let restoreSidebar = app.sidebarVisibility == .detailOnly && !entries.contains { $0.kind == "sidebar" }
            let extraSlot = metrics.slot + metrics.spacing
            let panelWidth = metrics.slot + 8 * s + 1
            let showUpdate = app.updater.isAvailable || app.updater.state == .readyOnQuit
            let base = geo.size.width - 28 - panelWidth - metrics.spacing
                - (showUpdate ? extraSlot : 0) - (app.transfers.hasActive ? extraSlot : 0) - (restoreSidebar ? extraSlot : 0)
            let needsSearch = expanded && !model.contains("search")
            let parts = ToolbarLayout(entries: needsSearch ? entries + [temporarySearch] : entries,
                                      metrics: metrics, available: base, expanded: expanded)
            let hiddenButtons = parts.hidden

            HStack(alignment: .center, spacing: metrics.spacing) {
                if restoreSidebar, let sidebar = ToolCatalog.def("sidebar") {
                    actionButton(sidebar)
                }
                if entries.isEmpty && !expanded && previewEntries == nil {
                    Spacer(minLength: 0)
                    Button(L10n.tr("Customize Toolbar…")) { app.showCustomize = true }
                }
                ForEach(parts.visible) { runView($0, searchWidth: parts.searchWidth) }
                if !parts.visible.contains(where: { $0.first.kind == "flex" }) { Spacer(minLength: 0) }
                if !hiddenButtons.isEmpty {
                    toolbarMenu(symbol: "chevron.right.2") {
                        ForEach(hiddenButtons) { entry in
                            overflowItem(entry)
                        }
                    }
                    .toolbarHelp(L10n.tr("More Toolbar Actions"))
                }
                if showUpdate {
                    Button { SettingsCenter.shared.show(for: app, page: .updates) } label: {
                        Image(systemName: "arrow.down.circle").foregroundStyle(Color.filetile)
                    }
                    .buttonStyle(ToolButtonStyle(metrics: metrics, caption: L10n.tr("Updates")))
                    .toolbarHelp(app.updater.message)
                    .accessibilityLabel(app.updater.message)
                }
                if app.transfers.hasActive {
                    TransferButton(app: app, metrics: metrics)
                }
                HStack(spacing: 8 * s) {
                    Divider().frame(height: 20 * s)
                        .padding(.bottom, metrics.captionSpace)
                    Button { app.showInfo.toggle() } label: {
                        Image(systemName: "sidebar.right")
                            .foregroundStyle(app.showInfo ? Color.filetile : Color.secondary)
                    }
                    .buttonStyle(ToolButtonStyle(metrics: metrics, caption: L10n.tr("Info Panel")))
                    .toolbarHelp(app.showInfo ? L10n.tr("Hide Info Panel") : L10n.tr("Show Info Panel"))
                    .accessibilityLabel(L10n.tr("Info Panel"))
                    .accessibilityValue(app.showInfo ? L10n.tr("Shown") : L10n.tr("Hidden"))
                    .accessibilityIdentifier("toolbar-info-panel")
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: expanded)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: model.showLabels)
            .padding(.horizontal, 14)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
        }
        .frame(height: 64 * s)
        .focusEffectDisabled()
    }

    var body: some View {
        if previewEntries != nil {
            controls.allowsHitTesting(false).accessibilityHidden(true)
        } else {
            liveToolbar
        }
    }

    private var liveToolbar: some View {
        controls
        .modifier(GlobalSearchOverlay(app: app, scale: s))
        .background(WindowDragArea())
        .background(Color(nsColor: .windowBackgroundColor))
        .popover(isPresented: Binding(get: { app.showGoToFolder }, set: { app.showGoToFolder = $0 }), arrowEdge: .bottom) {
            GoToFolderPopup(app: app, pane: app.active)
        }
        .contextMenu {
            Button(L10n.tr("Customize Toolbar…")) { app.showCustomize = true }
            Button(model.showLabels ? L10n.tr("Icon Only") : L10n.tr("Icon and Text")) {
                model.showLabels.toggle()
                model.save()
            }
        }
    }

    @ViewBuilder
    private func overflowItem(_ entry: ToolbarEntry) -> some View {
        if entry.kind == "backfwd" {
            Button(L10n.tr("Back")) { app.active.goBack() }.disabled(!app.active.canGoBack)
            Button(L10n.tr("Forward")) { app.active.goForward() }.disabled(!app.active.canGoForward)
        } else if entry.kind == "convert" {
            Menu(L10n.tr("Convert To")) { conversionButtons }
                .disabled(ImageOutputFormat.choices(for: app.active.selection).isEmpty)
        } else if entry.kind == "view" {
            Menu(L10n.tr("View")) { PaneViewChoices(pane: app.active) }
                .disabled(app.active.isAllTags)
        } else if let def = ToolCatalog.def(entry.kind) {
            Button(actionTitle(def)) { def.run(app) }
                .disabled(isDisabled(def))
        }
    }

    private var conversionButtons: some View {
        ImageFormatButtons(urls: app.active.selection) { app.convertImages(app.active.selection, to: $0) }
    }

    private func actionTitle(_ def: ToolDef) -> String {
        def.id == "expandAll" && app.active.expandingAll ? L10n.tr("Stop Expanding") : def.title
    }

    private func actionCaption(_ def: ToolDef) -> String {
        switch def.id {
        case "hidden": return L10n.tr("Hidden")
        case "trash": return L10n.tr("Trash")
        default: return actionTitle(def)
        }
    }

    private func isDisabled(_ def: ToolDef) -> Bool {
        (def.needsSelection && app.active.selection.isEmpty) || (def.needsDual && !app.dual) || !(def.isEnabled?(app) ?? true)
    }

    private func toolbarMenu<Items: View>(symbol: String, caption: String? = nil,
                                          @ViewBuilder items: () -> Items) -> some View {
        Menu { items() } label: {
            Image(systemName: symbol).foregroundStyle(.secondary)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(ToolButtonStyle(metrics: metrics, caption: caption))
    }

    private func actionButton(_ def: ToolDef, grouped: Bool = false) -> some View {
        Button { def.run(app) } label: {
            Group {
                if def.id == "airdrop" {
                    AirDropGlyph(size: 17 * s)
                } else {
                    Image(systemName: def.id == "expandAll" && app.active.expandingAll ? "stop.circle" : def.symbol)
                }
            }
            .foregroundStyle((def.isOn?(app) ?? false) ? Color.filetile : Color.secondary)
        }
        .buttonStyle(ToolButtonStyle(metrics: metrics, caption: actionCaption(def),
                                     layout: grouped ? .segment(width: metrics.actionSegment) : .standalone))
        .disabled(isDisabled(def))
        .toolbarHelp(ToolCatalog.help(def, app: app))
        .accessibilityLabel(actionTitle(def))
    }

    @ViewBuilder
    private func runView(_ run: ToolbarRun, searchWidth: CGFloat) -> some View {
        if run.entries.count > 1 {
            let compact = !metrics.showsLabels
            HStack(spacing: compact ? 0 : metrics.spacing) {
                ForEach(run.entries) { entry in
                    if let def = ToolCatalog.def(entry.kind) {
                        actionButton(def, grouped: compact)
                    }
                }
            }
            .background {
                if compact { ToolbarSurface(shape: Capsule()) }
            }
            .padding(.horizontal, compact ? metrics.groupInset : 0)
        } else {
            entryView(run.first, width: metrics.width(of: run), searchWidth: searchWidth)
        }
    }

    @ViewBuilder
    private func entryView(_ entry: ToolbarEntry, width: CGFloat, searchWidth: CGFloat) -> some View {
        switch entry.kind {
        case "convert":
            toolbarMenu(symbol: ToolCatalog.symbol("convert"), caption: L10n.tr("Convert")) {
                conversionButtons
            }
            .disabled(ImageOutputFormat.choices(for: app.active.selection).isEmpty)
            .toolbarHelp(L10n.tr("Convert To")).accessibilityLabel(L10n.tr("Convert To"))
        case "flex":
            Spacer(minLength: 0)
        case "space":
            Spacer().frame(width: width)
        case "backfwd":
            HistoryButtons(pane: app.active, metrics: metrics)
                .toolbarFace(metrics, caption: L10n.tr("Back/Forward"), width: width)
        case "title":
            Text(app.active.title)
                .font(.system(size: 18 * s, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: width, alignment: .leading)
                .toolbarHelp(app.active.toolDirectory?.path ?? app.active.title)
        case "view":
            let pane = app.active
            Menu { PaneViewChoices(pane: pane) } label: {
                ViewMenuGlyph(mode: pane.mode, s: s)
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(ToolButtonStyle(metrics: metrics, caption: L10n.tr("View"), layout: .viewMenu))
            .disabled(pane.isAllTags)
            .toolbarHelp(L10n.tr("View") + " — " + pane.mode.title)
            .accessibilityLabel(L10n.tr("View"))
            .accessibilityValue(pane.mode.title)
        case "search":
            GlobalSearchControl(app: app, metrics: metrics, width: searchWidth)
        default:
            if let def = ToolCatalog.def(entry.kind) {
                actionButton(def)
            }
        }
    }
}

struct TransferButton: View {
    let app: AppModel
    let metrics: ToolbarMetrics
    @State private var show = false

    var body: some View {
        let s = metrics.scale
        Button { show.toggle() } label: {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.18), lineWidth: 1.2 * s)
                Circle()
                    .trim(from: 0, to: max(0.04, min(1, app.transfers.overall)))
                    .stroke(Color.filetile, style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.25), value: app.transfers.overall)
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 8.5 * s, weight: .regular))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .frame(width: 21 * s, height: 21 * s)
        }
        .buttonStyle(ToolButtonStyle(metrics: metrics, caption: "\(Int(app.transfers.overall * 100))%"))
        .toolbarHelp(L10n.tr("Show File Transfers"))
        .popover(isPresented: $show) { TransferList(manager: app.transfers) }
    }
}

// MARK: - Customize sheet

struct CustomizeSheet: View {
    let app: AppModel
    let model: ToolbarModel
    @AppStorage("textSize") private var textSize = 1

    var body: some View {
        let scale = UIScale.value(textSize)
        GeometryReader { box in
            // Keep all five targets reachable in a narrow, large-type window.
            let fit = min(scale, (box.size.width - 70) / 290, (box.size.height - 120) / 225)
            ToolbarEditorContent(app: app, model: model, s: max(0.9, fit),
                                 showsPreview: box.size.height >= 320 * scale + 125 && box.size.width >= 360 * scale)
        }
        .frame(maxWidth: min(880 * scale, 1180), maxHeight: 680 * scale)
        .background(ToolbarEditorShortcuts(app: app))
    }
}

private struct ToolbarEditorContent: View {
    let app: AppModel
    let model: ToolbarModel
    let s: CGFloat
    let showsPreview: Bool
    @State private var preview = ToolbarDropPreview()
    @Environment(\.closePanel) private var dismiss
    private var edge: CGFloat { 10 * s }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack { heading; Spacer(); modes }
                VStack(alignment: .leading) { heading; modes }
            }
            if showsPreview {
                CustomToolbar(app: app, previewEntries: preview.entries ?? model.entries)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L10n.tr("Toolbar")).fontWeight(.semibold)
                    Spacer()
                    Button(L10n.tr("Restore Automatic Grouping")) { model.restoreAutomaticGroups() }
                        .disabled(!model.entries.contains { $0.groupID != nil })
                }
                ViewThatFits(in: .horizontal) {
                    Text(instruction)
                    Text(L10n.tr("Drop onto a button to group, into a gap to separate."))
                }
                .foregroundStyle(.secondary)
                .font(.system(size: 12 * s))
                ViewThatFits(in: .vertical) {
                    strip.fixedSize(horizontal: false, vertical: true)
                    ScrollView { strip }.frame(minHeight: 82 * s, maxHeight: 162 * s)
                }
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.09)).allowsHitTesting(false) }
            }
            HStack {
                Text(L10n.tr("Available Items")).fontWeight(.semibold)
                ViewThatFits(in: .horizontal) {
                    Text(L10n.tr("Click to add or remove, or drag to the toolbar."))
                    Text(L10n.tr("Click to add or remove."))
                }
                .foregroundStyle(.secondary).font(.system(size: 12 * s))
            }
            ScrollView {
                WrapGrid(cellWidth: 90 * s, rowSpacing: 12 * s) {
                    ForEach(ToolCatalog.palette, id: \.self) { kind in
                        paletteCell(kind, s)
                    }
                }
                .padding(.vertical, 5)
                .background(area(.remove))
            }
            .frame(minHeight: 65 * s)
            Divider()
            HStack(spacing: 10) {
                Button(L10n.tr("Restore Defaults")) { model.restoreDefaults() }
                Button { model.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                    .disabled(!model.canUndo).help(L10n.tr("Undo") + " (⌘Z)").accessibilityLabel(L10n.tr("Undo"))
                Button { model.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                    .disabled(!model.canRedo).help(L10n.tr("Redo") + " (⇧⌘Z)").accessibilityLabel(L10n.tr("Redo"))
                Spacer()
                Button(L10n.tr("Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(L10n.tr("Done")) {
                    app.toolbarModel.apply(model)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .toolbarHelp(L10n.tr("Done"), identifier: .init("toolbar-editor-done"))
            }
        }
        .font(.system(size: 13 * s))
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var heading: some View {
        Text(L10n.tr("Customize Toolbar")).font(.system(size: 18 * s, weight: .semibold))
    }

    private var modes: some View {
        Picker(L10n.tr("Show"), selection: Binding(
            get: { model.showLabels }, set: { model.replace(model.entries, labels: $0) }
        )) {
            Text(L10n.tr("Icon Only")).tag(false)
            Text(L10n.tr("Icon and Text")).tag(true)
        }
        .labelsHidden().pickerStyle(.segmented).fixedSize()
    }

    private var instruction: String {
        if preview.full { return L10n.tr("This group already has five buttons. Drop between groups instead.") }
        if preview.destination == .remove { return L10n.tr("Release to remove this item from the toolbar.") }
        if model.showLabels { return L10n.tr("Groups are saved and appear in Icon Only. Click a button below for options.") }
        return L10n.tr("Drag onto a button to group, or between groups to separate. Click a button for options.")
    }

    private func area(_ zone: ToolbarEditorHitArea.Zone) -> some View {
        ToolbarEditorHitArea(zone: zone, model: model, preview: preview)
    }

    private var strip: some View {
        ChipFlow(spacing: 0) {
            ForEach(ToolbarRun.make(model.entries)) { run in
                editorRun(run)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, minHeight: 78 * s, alignment: .leading)
        .background(area(.end))
        .overlay {
            if model.entries.isEmpty {
                Text(L10n.tr("Drag items here")).foregroundStyle(.secondary).allowsHitTesting(false)
            }
        }
    }

    private func editorRun(_ run: ToolbarRun) -> some View {
        let joining = run.entries.contains { item in
            if case let .join(id, _) = preview.destination { return id == item.id }
            return false
        }
        let gap: Bool? = {
            if case let .beside(id, after) = preview.destination, id == run.id { return after }
            if preview.destination == .end, run.entries.last?.id == model.entries.last?.id { return true }
            return nil
        }()
        return HStack(spacing: 0) {
            ForEach(run.entries) { item in
                member(item, run)
            }
        }
        .background(alignment: .top) {
            if run.first.canGroup {
                Capsule()
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay { Capsule().strokeBorder(.primary.opacity(0.14)) }
                    .padding(.horizontal, edge + 3 * s)
                    .frame(height: 40 * s)
            }
        }
        .overlay(alignment: .top) {
            if joining {
                Capsule().strokeBorder(preview.full ? Color.secondary : Color.filetile, lineWidth: 2)
                    .padding(.horizontal, edge + 3 * s).frame(height: 40 * s).allowsHitTesting(false)
            }
        }
        .overlay(alignment: gap == true ? .trailing : .leading) {
            if gap != nil, preview.entries != nil {
                Capsule().fill(Color.filetile).frame(width: 3, height: 44 * s)
                    .offset(x: gap == true ? -2 : 2).allowsHitTesting(false)
            }
        }
        .padding(.vertical, 6 * s)
    }

    private func member(_ item: ToolbarEntry, _ run: ToolbarRun) -> some View {
        let width: CGFloat = item.kind == "backfwd" ? 78 : item.canGroup ? 54 : 62
        return VStack(spacing: 4 * s) {
            Group {
                if item.kind == "airdrop" {
                    AirDropGlyph(size: 18 * s)
                } else if item.canGroup {
                    Image(systemName: ToolCatalog.symbol(item.kind)).font(.system(size: 18 * s))
                } else {
                    bubble(item.kind, s)
                }
            }
            .frame(height: 40 * s)
            Text(ToolCatalog.title(item.kind))
                .font(.system(size: 11 * s)).foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.86)
        }
        .frame(width: width * s)
        .padding(.leading, item.id == run.id ? edge : 0)
        .padding(.trailing, item.id == run.entries.last?.id ? edge : 0)
        .accessibilityHidden(true)
        .overlay(area(.member(run, item, edge)))
    }

    private func bubble(_ kind: String, _ s: CGFloat) -> some View {
        let line = Color.primary.opacity(0.18)
        let metrics = ToolbarMetrics(scale: s, showsLabels: true)
        let h = metrics.diameter
        return ZStack {
            switch kind {
            case "view":
                Capsule().fill(Color(nsColor: .controlBackgroundColor)).overlay(Capsule().strokeBorder(line))
                    .frame(width: metrics.viewWidth, height: h)
                ViewMenuGlyph(mode: app.active.mode, s: s)
            case "backfwd":
                Capsule().fill(Color(nsColor: .controlBackgroundColor)).overlay(Capsule().strokeBorder(line))
                    .frame(width: metrics.segment * 2, height: h)
                HStack(spacing: 0) {
                    Image(systemName: "chevron.left").frame(width: metrics.segment)
                    Image(systemName: "chevron.right").frame(width: metrics.segment)
                }
                .font(metrics.symbol)
                HistoryDivider(metrics: metrics)
            case "title":
                Circle().fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(Circle().strokeBorder(line))
                    .frame(width: h, height: h)
                Image(systemName: "folder").font(.system(size: 14 * s))
            case "flex":
                RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(line))
                    .frame(width: 50 * s, height: h * 0.75)
                Rectangle().fill(Color.primary.opacity(0.45)).frame(width: 30 * s, height: 1)
            case "space":
                RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(line))
                    .frame(width: 30 * s, height: 30 * s)
            default:
                Circle().fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(Circle().strokeBorder(line))
                    .frame(width: h, height: h)
                if kind == "airdrop" {
                    AirDropGlyph(size: 17 * s)
                } else {
                    Image(systemName: ToolCatalog.symbol(kind)).font(metrics.symbol)
                }
            }
        }
        .frame(height: h)
    }

    private func cell(_ kind: String, _ s: CGFloat) -> some View {
        VStack(spacing: 6 * s) {
            bubble(kind, s)
            Text(ToolCatalog.title(kind))
                .font(.system(size: 11.5 * s))
                .foregroundStyle(.secondary)
                .minimumScaleFactor(0.88)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func paletteCell(_ kind: String, _ s: CGFloat) -> some View {
        let present = model.contains(kind) && kind != "space" && kind != "flex"
        return cell(kind, s)
            .opacity(present ? 0.35 : 1)
            .accessibilityHidden(true)
            .overlay(area(.palette(kind)))
    }
}
