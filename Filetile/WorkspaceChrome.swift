import SwiftUI

extension View {
    func toolbarBezel(scale: CGFloat) -> some View {
        frame(height: 36 * scale)
            .background { ToolbarSurface(shape: RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)) }
    }

    /// The caption participates in layout and hit testing, but never in the glass shape.
    @ViewBuilder
    func toolbarFace(scale: CGFloat, showsLabels: Bool, caption: String? = nil,
                     captionWidth: CGFloat? = nil, grouped: Bool = false) -> some View {
        if showsLabels {
            VStack(spacing: 3 * scale) {
                toolbarBezel(scale: scale)
                if let caption {
                    Text(verbatim: caption)
                        .font(.system(size: 10.5 * scale))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(width: captionWidth, height: 14 * scale)
                } else {
                    Color.clear.frame(width: 0, height: 14 * scale).accessibilityHidden(true)
                }
            }
        } else if grouped {
            self
        } else {
            toolbarBezel(scale: scale)
        }
    }
}

/// Draws behind the controls so native help, menus and popovers retain their hit targets.
struct ToolbarSurface<S: InsettableShape>: View {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Group {
            if reduceTransparency || contrast == .increased {
                shape.fill(Color(nsColor: .controlBackgroundColor))
                    .overlay { shape.strokeBorder(Color.primary.opacity(contrast == .increased ? 0.55 : 0.18), lineWidth: 1) }
            } else {
                Color.clear.glassEffect(.regular, in: shape)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// NavigationSplitView supplies the sidebar glass. Cover it only when a solid surface is needed.
struct SidebarSurface: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if reduceTransparency || contrast == .increased { Color(nsColor: .windowBackgroundColor) }
    }
}

struct SidebarSelection: View {
    let selected: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if selected {
            RoundedRectangle(cornerRadius: 7)
                .fill(Color.primary.opacity(contrast == .increased ? 0.16 : 0.09))
                .overlay {
                    if contrast == .increased {
                        RoundedRectangle(cornerRadius: 7).strokeBorder(.primary, lineWidth: 1)
                    }
                }
                .allowsHitTesting(false)
        }
    }
}
