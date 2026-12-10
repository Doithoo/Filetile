import SwiftUI

extension View {
    /// Measure the entire group before drawing its glass, including in icon-only mode.
    func toolbarBezel(scale: CGFloat, showsLabels: Bool) -> some View {
        let outline = RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)
        return frame(height: (showsLabels ? 52 : 36) * scale)
            .background { ToolbarSurface(shape: outline) }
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
