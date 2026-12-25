import SwiftUI

/// Local cursor for a multi-selection. The actual selection always belongs to
/// the pane, so commands, Quick Look and the inspector see the same files.
struct GalleryView: View {
    let pane: PaneModel
    let app: AppModel
    let scale: CGFloat
    @AppStorage("showExtensions") private var showExtensions = true
    @FocusState private var focused: Bool
    @State private var lead: URL?
    @State private var anchor: URL?
    @State private var initialSelection = true

    var body: some View {
        let items = pane.sortedItems
        let current = currentIndex(in: items)
        GeometryReader { geometry in
            let compact = geometry.size.height < 280 * scale
            let side = min((compact ? 42 : 64) * scale, geometry.size.height * 0.28)
            VStack(spacing: 0) {
                if let current {
                    let item = items[current]
                    GalleryPreview(item: item, scale: scale, compact: compact, showExtensions: showExtensions)
                        .id(item)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .fileTile(item, pane: pane, app: app)
                        .onTapGesture { focusPane() }
                        .fileDropTargets(pane: pane, app: app)
                } else {
                    Color.clear.overlay {
                        if !items.isEmpty {
                            Text(L10n.tr("Select an item to preview"))
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { focusPane() }
                    .fileDropTargets(pane: pane, app: app)
                }
                if !items.isEmpty {
                    filmstrip(items, current: current, side: side, width: geometry.size.width)
                }
            }
        }
        .fileTileContainer(pane: pane, app: app, focus: $focused)
        .onChange(of: items.first?.url, initial: true) { _, first in
            guard let first, initialSelection else { return }
            initialSelection = false
            if pane.selection.isEmpty { pane.selection = [first] }
        }
        .onChange(of: app.active.id, initial: true) { _, id in
            if id == pane.id && !app.globalSearch.isPresented { focused = true }
        }
        .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { key in
            guard app.active === pane, !items.isEmpty,
                  key.modifiers.intersection([.command, .option, .control]).isEmpty else { return .ignored }
            let delta = key.key == .leftArrow ? -1 : 1
            let next = currentIndex(in: items).map { $0 + delta } ?? (delta > 0 ? 0 : items.count - 1)
            if items.indices.contains(next) {
                select(items[next], in: items, extending: key.modifiers.contains(.shift))
            }
            return .handled
        }
    }

    private func focusPane() {
        app.activate(pane)
        focused = true
    }

    private func currentIndex(in items: [FileItem]) -> Int? {
        guard !pane.selection.isEmpty else { return nil }
        if let lead, pane.selection.contains(lead), let i = items.firstIndex(where: { $0.url == lead }) { return i }
        return items.firstIndex { pane.selection.contains($0.url) }
    }

    private func select(_ item: FileItem, in items: [FileItem], extending: Bool, toggling: Bool = false) {
        focusPane()
        if extending, let start = anchor.flatMap({ url in
            pane.selection.contains(url) ? items.firstIndex { $0.url == url } : nil
        }) ?? currentIndex(in: items), let end = items.firstIndex(where: { $0.url == item.url }) {
            anchor = items[start].url
            pane.selection = Set(items[min(start, end)...max(start, end)].map(\.url))
        } else if toggling {
            if !pane.selection.insert(item.url).inserted { pane.selection.remove(item.url) }
            anchor = item.url
        } else {
            pane.selection = [item.url]
            anchor = item.url
        }
        lead = item.url
    }

    private func filmstrip(_ items: [FileItem], current: Int?, side: CGFloat, width: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 6 * scale) {
                    ForEach(items) { item in
                        let selected = pane.selection.contains(item.url)
                        let frame = RoundedRectangle(cornerRadius: 7 * scale, style: .continuous)
                        FileIcon(item: item, side: side, previews: true)
                            .frame(width: side, height: side)
                            .padding(4 * scale)
                            .background(selected ? Color.accentColor.opacity(0.1) : .clear, in: frame)
                            .overlay {
                                if selected { frame.strokeBorder(Color.accentColor, lineWidth: 2) }
                            }
                            .help(item.name)
                            .accessibilityLabel(item.name)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .fileTile(item, pane: pane, app: app)
                            .gesture(selectionGesture(item, in: items))
                    }
                }
                .padding(.horizontal, 12 * scale)
                .padding(.vertical, 9 * scale)
                .frame(minWidth: width)
            }
            .frame(height: side + 26 * scale)
            .onChange(of: current.map { items[$0].url }, initial: true) { _, url in
                if let url { proxy.scrollTo(url, anchor: .center) }
            }
        }
        .fileDropTargets(pane: pane, app: app)
        .onTapGesture { focusPane(); pane.selection.removeAll() }
    }

    private func selectionGesture(_ item: FileItem, in items: [FileItem]) -> some Gesture {
        let toggle = TapGesture().modifiers(.command).onEnded { _ in
            select(item, in: items, extending: false, toggling: true)
        }
        let range = TapGesture().modifiers(.shift).onEnded { _ in
            select(item, in: items, extending: true)
        }
        let single = TapGesture().onEnded { select(item, in: items, extending: false) }
        return toggle.exclusively(before: range).exclusively(before: single)
    }
}

// Serialize large decodes across panes. Scrubbing the strip cancels waiting
// requests before they touch the file and never publishes an obsolete frame.
private actor GalleryDecoder {
    static let shared = GalleryDecoder()

    func load(_ url: URL) -> ImageCrop.Preview? {
        guard !Task.isCancelled else { return nil }
        return try? ImageCrop.preview(url)
    }
}

private struct GalleryPreview: View {
    let item: FileItem
    let scale: CGFloat
    let compact: Bool
    let showExtensions: Bool
    @State private var preview: ImageCrop.Preview?
    @State private var fallback = false

    var body: some View {
        VStack(spacing: 6 * scale) {
            GeometryReader { geometry in
                let side = max(0, min(geometry.size.width, geometry.size.height))
                ZStack {
                    if let preview {
                        Image(decorative: preview.image, scale: 1)
                            .resizable().scaledToFit()
                    } else if fallback || item.isDirectory {
                        let size = min(side, item.isDirectory ? 112 * scale : 768)
                        FileIcon(item: item, side: size, previews: true)
                            .frame(width: size, height: size)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
            Text(verbatim: item.displayName(showExtension: showExtensions))
                .font(.system(size: 13 * scale, weight: .medium))
                .lineLimit(1).truncationMode(.middle).help(item.name)
            if !compact {
                Text(verbatim: details)
                    .font(.system(size: 11 * scale)).monospacedDigit()
                    .foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.horizontal, 14 * scale)
        .padding(.top, (compact ? 6 : 14) * scale)
        .task(id: item) {
            guard !item.isDirectory else { return }
            if !item.isSymbolicLink, FileTools.isImage(item.url), VaultLibrary.shared.owner(of: item.url) == nil {
                try? await Task.sleep(for: .milliseconds(55))
                guard !Task.isCancelled else { return }
                let result = await GalleryDecoder.shared.load(item.url)
                guard !Task.isCancelled else { return }
                if let result { preview = result; return }
            }
            fallback = true
        }
    }

    private var details: String {
        var parts = [String]()
        if let preview {
            let size = preview.source.size
            parts.append("\(Int(size.width)) × \(Int(size.height)) px")
        } else if !item.kind.isEmpty { parts.append(item.kind) }
        if !item.isDirectory || item.sizeCalculated { parts.append(FilePresentation.size(item.size)) }
        if !item.folder.isEmpty { parts.append(item.folder) }
        return parts.joined(separator: "  ·  ")
    }
}
