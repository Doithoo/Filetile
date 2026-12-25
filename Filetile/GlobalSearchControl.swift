import SwiftUI
import AppKit

private struct SearchBounds: PreferenceKey {
    enum Part { case field, results }
    static let defaultValue: [Part: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Part: Anchor<CGRect>], nextValue: () -> [Part: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, newer in newer }
    }
}

struct GlobalSearchControl: View {
    let app: AppModel
    let metrics: ToolbarMetrics
    let width: CGFloat
    @State private var hovered = false
    private var search: GlobalSearch { app.globalSearch }

    var body: some View {
        let s = metrics.scale
        let expanded = search.isPresented
        let title = L10n.tr("Search This Mac")
        HStack(spacing: 5 * s) {
            Button { app.activateGlobalSearch() } label: {
                Image(systemName: "magnifyingglass")
                    .font(expanded ? .system(size: 14 * s) : metrics.symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: metrics.diameter, height: metrics.diameter)
                    .background(Color.primary.opacity(hovered && !expanded ? 0.065 : 0), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { hovered = $0 }
            .toolbarHelp(title + " (⌘F)", identifier: .init("toolbar-global-search"))
            .accessibilityLabel(title)
            if expanded {
                CompletionTextField(identifier: "global-search", label: title, placeholder: title,
                    focusRequest: search.focusRequest, text: search.text, scale: s,
                    edit: { search.edit($0, showHidden: app.active.showHidden) },
                    submit: { search.open(search.selected, in: app) },
                    cancel: search.dismiss, move: search.move,
                    endEditing: { [request = search.focusRequest] in
                        if request == search.focusRequest { search.dismiss() }
                    })
                    .padding(.leading, -5 * s)
                let clear = search.text.isEmpty ? L10n.tr("Close") : L10n.tr("Clear Search")
                Button {
                    if search.text.isEmpty { search.dismiss() }
                    else { search.edit(""); search.present(in: app.active) }
                } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 14 * s))
                        .foregroundStyle(.secondary).frame(width: 26 * s, height: metrics.diameter)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 3 * s)
                .toolbarHelp(clear)
                .accessibilityLabel(clear)
            }
        }
        .frame(width: max(metrics.diameter, width - (metrics.slot - metrics.diameter)))
        .clipShape(Capsule())
        .overlay { if expanded { Capsule().strokeBorder(Color.accentColor.opacity(0.8), lineWidth: 1.5 * s) } }
        .anchorPreference(key: SearchBounds.self, value: .bounds) { expanded ? [.field: $0] : [:] }
        .toolbarFace(metrics, caption: L10n.tr("Search"), width: width)
    }
}

/// Anchor the list to the user's actual toolbar layout, including custom item order.
struct GlobalSearchOverlay: ViewModifier {
    let app: AppModel
    let scale: CGFloat
    private var search: GlobalSearch { app.globalSearch }

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(SearchBounds.self) { bounds in
                if let anchor = bounds[.field], search.isPresented {
                    GeometryReader { geo in
                        let field = geo[anchor]
                        let width = min(386 * scale, max(0, geo.size.width - 24))
                        let x = max(12, min(field.maxX - width, geo.size.width - width - 12))
                        if !search.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            GlobalSearchResults(search: search, app: app, scale: scale)
                                .frame(width: width)
                                .fixedSize(horizontal: false, vertical: true)
                                .anchorPreference(key: SearchBounds.self, value: .bounds) { [.results: $0] }
                                .offset(x: x, y: max(geo.size.height, field.maxY + 7))
                        }
                    }
                }
            }
            .overlayPreferenceValue(SearchBounds.self) { bounds in
                if search.isPresented, bounds[.field] != nil {
                    GeometryReader { geo in
                        let regions = bounds.values.map { geo[$0] }
                        WindowMouseDown { view, window, event in
                            let point = view.convert(event.locationInWindow, from: nil)
                            guard !regions.contains(where: { $0.contains(point) }) else { return }
                            // The field remains mounted during the collapse animation.
                            window.endFieldEditingIfOutside(event, in: view)
                            search.dismiss()
                        }.allowsHitTesting(false)
                    }
                }
            }
            .onChange(of: app.active.id) { _, _ in search.dismissIfMoved(to: app.active) }
            .onChange(of: app.active.columnLocation) { _, _ in search.dismissIfMoved(to: app.active) }
            .onChange(of: app.showPalette || app.showCustomize || app.showShortcuts) { _, shown in
                if shown { search.dismiss() }
            }
            .onDisappear { search.dismiss() }
    }
}

private struct GlobalSearchResults: View {
    let search: GlobalSearch
    let app: AppModel
    let scale: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14 * scale, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            if search.searching {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(L10n.tr("Searching…"))
                }.foregroundStyle(.secondary).padding(14)
            } else if search.results.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(search.error ?? L10n.tr("No matching files or folders"))
                    Text(L10n.tr("Results come from locations indexed by Spotlight."))
                        .font(.system(size: 12 * scale)).foregroundStyle(.secondary)
                }.padding(14)
            } else {
                let count = search.results.count
                let summary = count == 1 ? L10n.tr("1 result") : L10n.tr("\(count) results")
                Text(summary + (search.truncated ? L10n.tr(" · Limit reached; narrow your search") : ""))
                    .font(.system(size: 11 * scale, weight: .medium)).foregroundStyle(.secondary)
                    .padding(.horizontal, 14 * scale).padding(.top, 10 * scale).padding(.bottom, 6 * scale)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(search.results) { item in
                                row(item).id(item.url)
                            }
                        }
                    }
                    .frame(height: CGFloat(min(count, 6)) * 46 * scale)
                    .onChange(of: search.selected) { _, value in
                        if let value { proxy.scrollTo(value) }
                    }
                }
                .padding(.horizontal, 6 * scale).padding(.bottom, 6 * scale)
            }
        }
        .font(.system(size: 13 * scale))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if solid { shape.fill(Color(nsColor: .windowBackgroundColor)) }
            else { shape.fill(.regularMaterial) }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.primary.opacity(0.14)))
        .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
    }

    private func row(_ item: FileItem) -> some View {
        let selected = search.selected == item.url
        return HStack(spacing: 0) {
            Button { search.open(item.url, in: app) } label: {
                HStack(spacing: 9 * scale) {
                    FileIcon(item: item, side: 26 * scale, previews: false)
                        .frame(width: 26 * scale, height: 26 * scale)
                    VStack(alignment: .leading, spacing: 2 * scale) {
                        Text(verbatim: item.name).lineLimit(1).truncationMode(.middle)
                        Text(verbatim: item.folder)
                            .font(.system(size: 11 * scale)).lineLimit(1).truncationMode(.middle)
                            .foregroundStyle(selected ? Color.white.opacity(0.9) : Color.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 9 * scale)
                .frame(height: 46 * scale).contentShape(Rectangle())
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
            .help(item.url.path)
            Button { search.open(item.url, in: app, reveal: true) } label: {
                Image(systemName: "folder").frame(width: 38 * scale, height: 38 * scale)
                    .contentShape(Rectangle())
            }
            .toolbarHelp(L10n.tr("Show in Folder"))
            .accessibilityLabel(L10n.tr("Show in Folder"))
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? Color.white : Color.primary)
        .background(selected ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 8 * scale))
    }
}
