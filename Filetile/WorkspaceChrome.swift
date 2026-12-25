import SwiftUI

/// The visible glass is narrower than the slot that accepts clicks and holds the caption.
struct ToolbarMetrics {
    let scale: CGFloat
    let showsLabels: Bool

    var diameter: CGFloat { 32 * scale }
    // Standalone buttons and captioned actions keep their original pitch.
    var slot: CGFloat { 50 * scale }
    var spacing: CGFloat { 2 * scale }
    var segment: CGFloat { 34 * scale }
    var actionSegment: CGFloat { 36 * scale }
    var groupInset: CGFloat { 5 * scale }
    var viewWidth: CGFloat { 48 * scale }
    var viewSlot: CGFloat { viewWidth + 8 * scale }
    var symbol: Font { .system(size: 16 * scale, weight: .regular) }
    var captionGap: CGFloat { 3 * scale }
    var captionHeight: CGFloat { 14 * scale }
    var captionSpace: CGFloat { showsLabels ? captionGap + captionHeight : 0 }

    func width(of run: ToolbarRun) -> CGFloat {
        let count = CGFloat(run.entries.count)
        if count > 1 {
            return showsLabels ? count * slot + (count - 1) * spacing
                               : count * actionSegment + 2 * groupInset
        }
        switch run.first.kind {
        case "backfwd": return 80 * scale
        case "title": return 190 * scale
        case "view": return viewSlot
        case "space": return 18 * scale
        case "flex": return 0
        default: return slot
        }
    }
}

extension View {
    /// A square frame produces a circle; wider controls share the same end radius.
    func toolbarFace(_ metrics: ToolbarMetrics, caption: String?, width: CGFloat) -> some View {
        let scale = metrics.scale
        return VStack(spacing: metrics.captionGap) {
            self.frame(height: metrics.diameter)
                .background { ToolbarSurface(shape: Capsule()) }
                .frame(minHeight: 36 * scale)
            if metrics.showsLabels {
                if let caption {
                    Text(verbatim: caption)
                        .font(.system(size: 10 * scale))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .allowsTightening(true)
                        .minimumScaleFactor(0.9)
                        .frame(width: width, height: metrics.captionHeight)
                } else {
                    Color.clear.frame(width: 0, height: metrics.captionHeight).accessibilityHidden(true)
                }
            }
        }
        .frame(width: width)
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

/// Quiet inline actions share a hover target. Only a persistent state (e.g. an
/// active filter) uses the accent; pointer movement never turns an action on.
struct AccessoryButtonStyle: ButtonStyle {
    var highlighted = false
    var destructive = false
    @State private var hovered = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        let engaged = enabled && (hovered || configuration.isPressed)
        let foreground: Color
        if highlighted { foreground = .filetile }
        else if engaged && destructive { foreground = .red }
        else { foreground = engaged || contrast == .increased ? .primary : .secondary }
        let opacity = (configuration.isPressed ? 0.14 : 0.065) * (contrast == .increased ? 2 : 1)
        return configuration.label
            .foregroundStyle(foreground)
            .background(Color.primary.opacity(engaged ? opacity : 0), in: Capsule())
            .opacity(enabled ? 1 : 0.45)
            .onHover { hovered = $0 }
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
