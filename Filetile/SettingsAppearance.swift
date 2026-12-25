import SwiftUI

/// Use the same point sizes as the panes without loading any of the user's files.
struct SettingsSizePreview: View {
    let scale: CGFloat
    let row: CGFloat
    let grid: CGFloat
    let striped: Bool
    let items: [SettingsView.Item]
    private static let folder = NSImage(named: NSImage.folderName) ?? NSImage()

    var body: some View {
        let showList = items.contains(.text) || items.contains(.rowHeight)
        let showGrid = items.contains(.iconSize)
        VStack(spacing: 0) {
            if showList {
                VStack(spacing: 0) {
                    listItem(L10n.tr("Documents"))
                    listItem(L10n.tr("Pictures"))
                        .background(Color.primary.opacity(striped ? 0.055 : 0), in: RoundedRectangle(cornerRadius: 8))
                }
                .padding(.horizontal, 6)
                .frame(height: DisplayPreferences.rowRange.upperBound * 2 + 12)
            }
            if showList && showGrid { Divider() }
            if showGrid {
                VStack(spacing: 4) {
                    folder(side: grid)
                    Text(L10n.tr("Travel")).font(.system(size: UIScale.gridFont(scale)))
                }
                .frame(maxWidth: .infinity)
                .frame(height: DisplayPreferences.gridRange.upperBound + 27)
            }
        }
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.primary.opacity(0.1)) }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func listItem(_ name: String) -> some View {
        HStack(spacing: 6) {
            folder(side: DisplayPreferences.iconSize(rowHeight: row))
            Text(name).font(.system(size: UIScale.listFont(scale))).lineLimit(1)
        }
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: row)
    }

    private func folder(side: CGFloat) -> some View {
        Image(nsImage: Self.folder).resizable().scaledToFit().frame(width: side, height: side)
    }
}

/// A miniature workspace shows the result before changing the default layout or theme.
struct SettingsPreviewPicker: View {
    let label: String
    let choices: [String]
    @Binding var selection: Int
    var isLayout = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: 14) {
            ForEach(choices.indices, id: \.self) { i in
                let selected = selection == i
                Button { selection = i } label: {
                    VStack(spacing: 8) {
                        ZStack {
                            if isLayout {
                                preview(dark: scheme == .dark, split: i == 1)
                            } else {
                                preview(dark: i == 1, split: false)
                                if i == 2 {
                                    preview(dark: true, split: false)
                                        .mask { HStack(spacing: 0) { Color.clear; Color.black } }
                                }
                            }
                        }
                        .aspectRatio(1.64, contentMode: .fit)
                        .frame(maxWidth: isLayout ? 142 : 120)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(.primary.opacity(contrast == .increased ? 0.55 : 0.12))
                        }
                        .padding(3)
                        .overlay {
                            if selected {
                                RoundedRectangle(cornerRadius: 11).strokeBorder(.tint, lineWidth: 2.5)
                            }
                        }
                        Text(choices[i])
                            .font(.system(size: 12, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? .primary : .secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(choices[i])
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func preview(dark: Bool, split: Bool) -> some View {
        GeometryReader { geo in
            let unit = geo.size.width / 120
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 5 * unit) {
                    HStack(spacing: 2 * unit) {
                        ForEach([Color.red, .yellow, .green], id: \.self) { color in
                            Circle().fill(color).frame(width: 4 * unit, height: 4 * unit)
                        }
                    }
                    Capsule().fill(.tint).frame(height: 6 * unit)
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule().fill(.primary.opacity(0.15)).frame(height: 3 * unit)
                    }
                    Spacer(minLength: 0)
                }
                .padding(6 * unit)
                .frame(width: 32 * unit)
                .background(.tint.opacity(dark ? 0.22 : 0.14))
                VStack(spacing: 0) {
                    HStack {
                        Capsule().fill(.primary.opacity(0.14)).frame(width: 20 * unit, height: 5 * unit)
                        Spacer()
                        Capsule().fill(.primary.opacity(0.09)).frame(width: 25 * unit, height: 5 * unit)
                    }
                    .padding(.horizontal, 6 * unit)
                    .frame(height: 16 * unit)
                    Divider()
                    HStack(spacing: 0) {
                        list(unit)
                        if split { Divider(); list(unit) }
                    }
                }
            }
            .background(dark ? Color(white: 0.17) : .white)
            .environment(\.colorScheme, dark ? .dark : .light)
        }
        .accessibilityHidden(true)
    }

    private func list(_ unit: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 4 * unit) {
                    Image(systemName: "folder.fill").font(.system(size: 8 * unit)).foregroundStyle(.tint)
                    Capsule().fill(.primary.opacity(0.18)).frame(height: 3 * unit)
                        .padding(.trailing, CGFloat([6, 0, 9, 3][row]) * unit)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .padding(5 * unit)
    }
}
