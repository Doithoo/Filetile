import SwiftUI

/// An inert illustration. All positions are local to this miniature window,
/// independent of the real window, the screen scale and the language.
struct TourWorkspace: View {
    static let width: CGFloat = 508
    private static let height: CGFloat = 220
    private static let sidebarWidth: CGFloat = 138
    private static let paneWidth = (width - sidebarWidth) / 2
    private static let toolbarHeight: CGFloat = 36
    private static let headerHeight: CGFloat = 34
    private static let rowHeight: CGFloat = 28
    let scene: TourFrame
    private var intro: Bool { scene.layout == .overview }
    private var split: Bool { scene.layout != .downloads && !album }
    private var album: Bool { scene.layout == .album }
    private var pictures: Bool { scene.layout == .pictures }
    private var sourceTitle: String {
        if album { return TourFrame.travel }
        return pictures ? L10n.tr("Pictures") : L10n.tr("Downloads")
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        VStack(spacing: 0) {
            toolbar
            HStack(spacing: 0) {
                sidebar.frame(width: Self.sidebarWidth)
                pane(folder: sourceTitle, items: scene.source, active: scene.layout != .twins)
                    .frame(width: Self.paneWidth * (split ? 1 : 2)).clipped()
                Group {
                    if intro { gallery }
                    else if scene.layout == .twins {
                        pane(folder: L10n.tr("Downloads"), items: TourFrame.downloads, active: true)
                    } else {
                        pane(folder: TourFrame.travel, items: scene.album, active: false)
                    }
                }
                .frame(width: Self.paneWidth)
                .overlay(alignment: .leading) { Divider() }
                .frame(width: split ? Self.paneWidth : 0, alignment: .leading).clipped()
            }
        }
        .frame(width: Self.width, height: Self.height)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(shape)
        .overlay { shape.strokeBorder(.primary.opacity(0.11)) }
        .shadow(color: .black.opacity(0.13), radius: 14, y: 7)
        .overlay(alignment: .topLeading) { overlay }
        .overlay(alignment: .topLeading) { pointer }
        .overlay(alignment: .bottom) {
            if intro {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().interpolation(.high).frame(width: 94, height: 94)
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 4)
                    .offset(y: 38)
            }
        }
        .font(.system(size: 12))
        .lineLimit(1)
        .offset(y: intro ? -12 : 0)
    }

    private var toolbar: some View {
        HStack(spacing: 6) {
            ForEach([Color.red, .yellow, .green], id: \.self) { color in
                Circle().fill(color.opacity(0.83)).frame(width: 8, height: 8)
            }
            Spacer()
            HStack(spacing: 9) {
                Image(systemName: "chevron.left")
                Divider().frame(height: 11)
                Image(systemName: "chevron.right")
            }.padding(.horizontal, 10).frame(height: 24).background(.quaternary.opacity(0.55), in: Capsule())
            Image(systemName: "list.bullet").frame(width: 24, height: 24)
            if case .search(let query) = scene.overlay {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                    Text(query.isEmpty ? L10n.tr("Search This Mac") : query)
                        .foregroundStyle(query.isEmpty ? Color.secondary : .primary)
                    Spacer()
                    Image(systemName: "xmark.circle.fill")
                }
                .padding(.horizontal, 8).frame(width: 188, height: 24)
                .overlay { Capsule().strokeBorder(Color.accentColor, lineWidth: 1.5) }
            } else {
                Image(systemName: "magnifyingglass").frame(width: 24, height: 24)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 13).frame(height: Self.toolbarHeight)
        .background(.primary.opacity(0.025))
        .overlay(alignment: .bottom) { Divider() }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "square.3.layers.3d")
                    Text(L10n.tr("Drop Stack"))
                    Spacer(minLength: 0)
                    if !scene.collected.isEmpty { Text(verbatim: String(scene.collected.count)) }
                }.fontWeight(.medium).padding(.horizontal, 6).frame(height: 28)
                ForEach(Array(scene.collected.enumerated()), id: \.element) { index, name in
                    row(name, selected: index < scene.stackSelection)
                }
                if !scene.collected.isEmpty {
                    Text(L10n.tr("Clear")).font(.system(size: 10)).foregroundStyle(.secondary)
                        .padding(.trailing, 6).frame(maxWidth: .infinity, minHeight: 20, alignment: .trailing)
                } else if scene.pointer == .stack {
                    Image(systemName: "arrow.down.to.line").foregroundStyle(Color.accentColor)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
            }
            .overlay {
                if scene.pointer == .stack && !scene.drag.isEmpty {
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            Divider().padding(.vertical, 7)
            Label(L10n.tr("Downloads"), systemImage: "arrow.down.circle")
                .padding(.leading, 6).frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .background(.primary.opacity(album || pictures ? 0 : 0.07), in: RoundedRectangle(cornerRadius: 6))
            Label(L10n.tr("Pictures"), systemImage: "photo")
                .padding(.leading, 6).frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .background(.primary.opacity(pictures ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 6))
            Spacer(minLength: 0)
        }
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 8).padding(.top, 6)
        .background(.blue.opacity(0.06))
        .overlay(alignment: .trailing) { Divider() }
    }

    private func pane(folder: String, items: [String], active: Bool) -> some View {
        VStack(spacing: 0) {
            header(folder)
            ForEach(Array(items.enumerated()), id: \.element) { index, file in
                row(file, selected: active && scene.selected.contains(file), stripe: index % 2 == 1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .overlay {
            if scene.pointer == .destination && !scene.drag.isEmpty && !active {
                RoundedRectangle(cornerRadius: 9).strokeBorder(Color.accentColor, lineWidth: 2).padding(3)
            }
        }
    }

    private func header(_ folder: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "folder.fill").foregroundStyle(.blue)
            Text(folder).fontWeight(.semibold)
            Spacer(minLength: 0)
            Image(systemName: "chevron.down").font(.system(size: 9)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 7).frame(height: Self.headerHeight)
    }

    private func row(_ name: String, selected: Bool, stripe: Bool = false) -> some View {
        HStack(spacing: 7) {
            if name == TourFrame.travel {
                Image(systemName: "folder.fill").foregroundStyle(selected ? .white : Color.blue)
            } else {
                landscape(name).frame(width: 16, height: 14)
            }
            Text(verbatim: name)
            Spacer(minLength: 0)
        }
        .foregroundStyle(selected ? .white : Color.primary)
        .padding(.horizontal, 6)
        .frame(height: Self.rowHeight)
        .background(selected ? Color(nsColor: .selectedContentBackgroundColor) :
                    Color.primary.opacity(stripe ? 0.045 : 0), in: RoundedRectangle(cornerRadius: 6))
    }

    private var gallery: some View {
        VStack(spacing: 4) {
            header(TourFrame.travel)
            landscape("Lake.jpg").frame(height: 98)
            HStack(spacing: 5) {
                ForEach(TourFrame.photos, id: \.self) { file in
                    landscape(file).frame(width: 37, height: 26)
                        .padding(2).overlay {
                            if file == "Lake.jpg" {
                                RoundedRectangle(cornerRadius: 5).strokeBorder(Color.accentColor, lineWidth: 1.5)
                            }
                        }
                }
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 9)
    }

    private func landscape(_ name: String) -> some View {
        let index = TourFrame.photos.firstIndex(of: name) ?? TourFrame.renamed.firstIndex(of: name) ?? 1
        let tint: Color = [.teal, .blue, .indigo][index]
        return GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                LinearGradient(colors: [tint, .cyan.opacity(0.42)], startPoint: .top, endPoint: .bottom)
                Circle().fill(.white.opacity(0.87)).frame(width: h * 0.21, height: h * 0.21)
                    .offset(x: h * (0.32 - CGFloat(index) * 0.49), y: -h * 0.21)
                Image(systemName: "mountain.2.fill").resizable().scaledToFit()
                    .foregroundStyle(.white.opacity(0.92), .indigo.opacity(0.78))
                    .offset(y: h * 0.22)
            }
            .clipShape(RoundedRectangle(cornerRadius: min(9, h / 5)))
        }
    }

    @ViewBuilder private var overlay: some View {
        switch scene.overlay {
        case .menu(let command, let highlighted):
            let splitMenu = command == .vertical
            let commands: [FileMenuCommand] = splitMenu ? [.horizontal, .vertical] : [.rename, .copyTo, .moveTo]
            VStack(spacing: 0) {
                ForEach(commands, id: \.self) { item in
                    let chosen = item == command && highlighted
                    HStack(spacing: 8) {
                        Image(systemName: item.symbol).frame(width: 16)
                        Text(item.title)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8).frame(height: 26)
                    .foregroundStyle(chosen ? .white : Color.primary)
                    .background(chosen ? Color(nsColor: .selectedContentBackgroundColor) : .clear,
                                in: RoundedRectangle(cornerRadius: 5))
                }
            }
            .frame(width: splitMenu ? 232 : 154).padding(5).tourPanel()
            .offset(x: splitMenu ? 247 : 293, y: splitMenu ? 143 : 107)
        case .preview:
            VStack(spacing: 6) {
                Text(verbatim: "Lake.jpg").fontWeight(.medium)
                landscape("Lake.jpg").frame(width: 266, height: 150)
            }
            .padding(9).tourPanel().frame(width: Self.width, height: Self.height)
            .transition(.scale(scale: 0.86).combined(with: .opacity))
        case .rename(let edited, let confirming):
            renamePanel(edited: edited, confirming: confirming)
                .frame(width: Self.width, height: Self.height)
        case .search(let query):
            if query == TourFrame.travel {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("1 result")).font(.caption).foregroundStyle(.secondary).padding(.leading, 6)
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill").font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(TourFrame.travel).fontWeight(.medium)
                            Text(L10n.tr("Downloads")).font(.caption).opacity(0.9)
                        }
                        Spacer()
                        Image(systemName: FileMenuCommand.showFolder.symbol)
                    }
                    .foregroundStyle(.white).padding(8)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 6))
                }
                .frame(width: 215).padding(7).tourPanel().offset(x: 266, y: 40)
            }
        case nil: EmptyView()
        }
    }

    private func renamePanel(edited: Bool, confirming: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Rename \(TourFrame.photos.count) Items")).font(.headline)
            HStack {
                Text(L10n.tr("Name")).foregroundStyle(.secondary)
                Text(verbatim: edited ? "Trip-[C]" : "[N]")
                    .padding(.horizontal, 7).frame(maxWidth: .infinity, minHeight: 23, alignment: .leading)
                    .background(.background, in: RoundedRectangle(cornerRadius: 5))
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(Color.accentColor) }
            }
            Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 4) {
                GridRow {
                    Text(L10n.tr("Old name"))
                    Text(L10n.tr("New name"))
                }.font(.caption).foregroundStyle(.secondary)
                ForEach(Array(TourFrame.photos.enumerated()), id: \.element) { index, name in
                    GridRow {
                        Text(verbatim: name).frame(width: 118, alignment: .leading)
                        Text(verbatim: edited ? TourFrame.renamed[index] : name).fontWeight(edited ? .medium : .regular)
                    }
                }
            }.padding(.leading, 6)
            HStack {
                Spacer()
                Text(L10n.tr("Cancel")).foregroundStyle(.secondary)
                Text(L10n.tr("Rename")).padding(.horizontal, 14).frame(height: 23)
                    .foregroundStyle(edited ? .white : Color.secondary)
                    .background(edited ? Color.accentColor.opacity(confirming ? 0.8 : 1) : .primary.opacity(0.08), in: Capsule())
            }
        }.frame(width: 284).padding(12)
            .background(Color(nsColor: .windowBackgroundColor).opacity(0.9), in: RoundedRectangle(cornerRadius: 11))
            .tourPanel()
    }

    private func point(_ target: TourFrame.Target) -> CGPoint {
        let y = Self.toolbarHeight + Self.headerHeight + Self.rowHeight / 2
        let source = Self.sidebarWidth + 90
        let destination = source + Self.paneWidth
        switch target {
        case .blank: return CGPoint(x: 215, y: 198)
        case .split: return CGPoint(x: 454, y: 186)
        case .folder: return CGPoint(x: destination, y: y)
        case .source(let i): return CGPoint(x: source, y: y + CGFloat(i) * Self.rowHeight)
        case .pictures: return CGPoint(x: 98, y: 171)
        case .destination: return CGPoint(x: destination - 20, y: 157)
        case .stack: return CGPoint(x: 83, y: 56)
        case .collected(let i): return CGPoint(x: 88, y: 84 + CGFloat(i) * Self.rowHeight)
        case .rename: return CGPoint(x: 414, y: 125)
        case .confirm: return CGPoint(x: 382, y: 179)
        }
    }

    @ViewBuilder private var pointer: some View {
        if let target = scene.pointer {
            let p = point(target)
            ZStack(alignment: .topLeading) {
                Circle().fill(Color.accentColor.opacity(0.17)).frame(width: 26, height: 26)
                    .offset(x: -13, y: -13)
                Image(systemName: "cursorarrow").font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color.black)
                    .shadow(color: .white, radius: 1).shadow(color: .white, radius: 1)
                if let file = scene.drag.first {
                    HStack(spacing: 5) {
                        if scene.key == "⌥" {
                            Image(systemName: "plus.circle.fill").foregroundStyle(.white, .green)
                        }
                        Text(verbatim: scene.drag.count == 1 ? file : L10n.tr("\(scene.drag.count) photos"))
                    }
                    .fontWeight(.medium).padding(.horizontal, 8).frame(height: 24)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                    .offset(x: 9, y: 11)
                }
            }
            .offset(x: p.x, y: p.y)
        }
    }
}

private extension View {
    func tourPanel() -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        return background(.regularMaterial, in: shape)
            .overlay { shape.strokeBorder(.primary.opacity(0.12)) }
            .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
    }
}
