import SwiftUI
import Observation

/// One introduction per installation, shared by all of the user's windows.
/// Only a preference and the names of tips are stored, never the selection or search.
@Observable
final class GettingStarted: NSObject, NSWindowDelegate {
    static let shared = GettingStarted()
    private let defaults: UserDefaults
    private static let enabledKey = "onboarding.showTips"
    private static let seenKey = "onboarding.seen"
    private static let launchedKey = "onboarding.launched"
    private(set) var welcomePending = false
    private(set) var window: NSWindow?
    private(set) var tour = WelcomePlayback(.welcome)
    var page: WelcomePage { tour.page }
    private var seen: Set<String>
    private(set) var tip: WorkspaceTip?
    private(set) var owner: UUID?

    var tipsEnabled: Bool {
        didSet {
            defaults.set(tipsEnabled, forKey: Self.enabledKey)
            if !tipsEnabled { dismissTip() }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        tipsEnabled = defaults.bool(forKey: Self.enabledKey)
        seen = Set(defaults.stringArray(forKey: Self.seenKey) ?? [])
        super.init()
    }

    /// Run before restoring a workspace or starting the updater, which both write defaults.
    func prepareLaunch() {
        guard !defaults.bool(forKey: Self.launchedKey) else { return }
        let previousKeys = ["workspace.last", "session", "folderAccessAsked", "hadFullDiskAccess",
                            "actionsHintShown", "SUHasLaunchedBefore", "favorites.v1",
                            "toolbar.entries.v1", "recentItems.v1", "sidebarCollapsed"]
        let returning = previousKeys.contains { defaults.object(forKey: $0) != nil }
        defaults.set(true, forKey: Self.launchedKey)
        guard !returning else { return }

        welcomePending = true
        if defaults.object(forKey: Self.enabledKey) == nil { tipsEnabled = true }
        // Let new users choose when the app first discovers local servers.
        defaults.set("Shared", forKey: "sidebarCollapsed")
    }

    func showIfNeeded() {
        if welcomePending { show() }
    }

    func show() {
        if let window { window.makeKeyAndOrderFront(nil); return }
        dismissTip()
        select(.welcome)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: WelcomeView.size),
                              styleMask: [.titled, .closable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = L10n.tr("Quick Start")
        window.identifier = NSUserInterfaceItemIdentifier("filetile-quick-start")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.delegate = self
        window.contentView = NSHostingView(rootView: WelcomeView(guide: self))
        window.center()
        self.window = window
        welcomePending = false
        window.makeKeyAndOrderFront(nil)
    }

    func select(_ newPage: WelcomePage) { tour = WelcomePlayback(newPage) }

    func back() {
        if let previous = WelcomePage(rawValue: page.rawValue - 1) { select(previous) }
    }

    func advance() {
        if let next = WelcomePage(rawValue: page.rawValue + 1) { select(next) }
        else { close() }
    }

    func close() { window?.close() }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }

    func learned(_ topic: WorkspaceTip) {
        if tip == topic { dismissTip() }
        guard !seen.contains(topic.rawValue) else { return }
        seen.insert(topic.rawValue)
        defaults.set(seen.sorted(), forKey: Self.seenKey)
    }

    func needsTip(_ topic: WorkspaceTip) -> Bool {
        tipsEnabled && !seen.contains(topic.rawValue)
    }

    /// Claim only when the bubble can actually be shown, after the interaction settles.
    func offer(_ topic: WorkspaceTip, in workspace: UUID) {
        guard needsTip(topic), window == nil, !welcomePending, tip == nil else { return }
        learned(topic)
        owner = workspace
        tip = topic
    }

    func dismissTip(in workspace: UUID? = nil) {
        guard workspace == nil || workspace == owner else { return }
        tip = nil
        owner = nil
    }
}

enum WorkspaceTip: String {
    case split, drag, rename, stack, search, preview

    var symbol: String {
        switch self {
        case .split: "rectangle.split.2x1"
        case .drag: "doc.on.doc"
        case .rename: "pencil"
        case .stack: "square.3.layers.3d"
        case .search: "magnifyingglass"
        case .preview: "eye"
        }
    }

    var message: String {
        switch self {
        case .split: L10n.tr("Need another pane? Right-click empty space in a pane to split it.")
        case .drag: L10n.tr("Dragging normally moves files on the same volume and copies across volumes. Hold ⌥ to copy.")
        case .rename: L10n.tr("Right-click the selection and choose Rename to rename these items together.")
        case .stack: L10n.tr("Add files from other folders, then select and drag them out together. Clearing the stack keeps the originals.")
        case .search: L10n.tr("Search this Mac by name. Use ↑ and ↓ to pick a result, Return to open it, or Esc to close.")
        case .preview: L10n.tr("Press Space to preview the selection. Press it again to close.")
        }
    }
}

struct WorkspaceTips: View {
    let app: AppModel
    private let guide = GettingStarted.shared
    @Environment(\.appearsActive) private var active
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false
    @State private var collected = false

    private var context: WorkspaceTip? {
        guard active, guide.tipsEnabled, !guide.welcomePending, guide.window == nil,
              !app.showPalette, !app.showShortcuts, !app.showSearchPopup, !app.showCustomize,
              !app.showGoToFolder, app.report == nil, app.largeFiles == nil, app.sync == nil,
              app.pendingPaneChoice == nil, app.paneDrag == nil, app.renameTarget == nil,
              app.alert == nil, app.notice == nil else { return nil }
        let targets = app.visibleGroups.compactMap { $0.current.dropHint }
        if !targets.isEmpty { return targets.contains(where: \.transfer) ? .drag : nil }
        if app.globalSearch.isPresented { return app.globalSearch.text.isEmpty ? .search : nil }
        if collected && !app.dropStack.isEmpty && app.sidebarVisibility != .detailOnly { return .stack }
        let pane = app.active
        guard !pane.isAllTags, pane.errorMessage == nil, !pane.loading else { return nil }
        if pane.selection.count > 1 { return pane.combinedTrash ? nil : .rename }
        if !pane.selection.isEmpty && pane.mode != .gallery { return .preview }
        return app.dual && app.canSplitPane && pane.mode != .gallery ? .split : nil
    }

    var body: some View {
        let topic = context
        let visible = guide.owner == app.workspaceID && guide.tip == topic ? topic : nil
        ZStack {
            if let visible {
                HStack(spacing: 10) {
                    Image(systemName: visible.symbol).foregroundStyle(.secondary).accessibilityHidden(true)
                    Text(visible.message).fixedSize(horizontal: false, vertical: true)
                    if visible != .drag {
                        Button { guide.dismissTip(in: app.workspaceID) } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                .frame(width: 24, height: 24).contentShape(Circle())
                        }
                        .buttonStyle(.plain).accessibilityLabel(L10n.tr("Dismiss"))
                    }
                }
                .font(.callout)
                .padding(.leading, 14).padding(.trailing, visible == .drag ? 14 : 8).padding(.vertical, 7)
                .background { ToolbarSurface(shape: RoundedRectangle(cornerRadius: 18)) }
                .frame(maxWidth: 420)
                .padding(.horizontal, 16)
                .padding(.bottom, visible == .drag ? 88 : 46)
                .allowsHitTesting(visible != .drag)
                .onHover { hovered = $0 }
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: visible)
        .onChange(of: app.dropStack.isEmpty) { _, empty in collected = !empty }
        .onChange(of: app.active.selection.count) { _, _ in collected = false }
        .onChange(of: app.active.id) { _, _ in collected = false }
        .task(id: topic) {
            guide.dismissTip(in: app.workspaceID)
            hovered = false
            guard let topic, guide.needsTip(topic) else { return }
            if topic != .drag {
                do { try await Task.sleep(for: .milliseconds(topic == .split ? 3000 : 550)) }
                catch { return }
            }
            guard !Task.isCancelled, NSApp.keyWindow?.attachedSheet == nil,
                  NSApp.modalWindow == nil, !SystemQuickLook.shared.isVisible else { return }
            guide.offer(topic, in: app.workspaceID)
        }
        .task(id: hovered ? nil : visible) {
            guard !hovered, let visible else { return }
            do { try await Task.sleep(for: .seconds(voiceOver ? 18 : 8)) } catch { return }
            if guide.tip == visible { guide.dismissTip(in: app.workspaceID) }
        }
        .onDisappear { guide.dismissTip(in: app.workspaceID) }
    }
}
