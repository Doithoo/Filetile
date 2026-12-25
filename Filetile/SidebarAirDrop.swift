import SwiftUI

/// A small monochrome mark that uses the same tint as adjacent sidebar icons.
struct AirDropGlyph: View {
    let size: CGFloat
    var body: some View {
        ZStack {
            Circle().frame(width: size * 0.22, height: size * 0.22)
            ForEach(1...3, id: \.self) { ring in
                let width = size * (0.17 + 0.25 * CGFloat(ring))
                Circle().trim(from: 0.11, to: 0.89)
                    .stroke(style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round))
                    .rotationEffect(.degrees(90))
                    .frame(width: width, height: width)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct SidebarAirDrop: View {
    let app: AppModel
    let scale: CGFloat
    @AppStorage(AirDropController.sidebarKey) private var visible = true
    @State private var targeted = false

    var body: some View {
        if visible {
            let empty = app.active.selection.isEmpty
            Button { app.airDrop.open() } label: {
                HStack(spacing: 8 * scale) {
                    AirDropGlyph(size: 15 * scale)
                        .foregroundStyle(Color.filetile).frame(width: 20 * scale)
                    Text(L10n.tr("AirDrop")).font(.system(size: 13 * scale)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8).padding(.vertical, 5 * scale)
                .background { SidebarSelection(selected: targeted) }
                .overlay {
                    if targeted { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.filetile, lineWidth: 1.5) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tr("AirDrop"))
            .toolbarHelp(empty ? L10n.tr("See nearby devices in Finder or drop files here to share.")
                               : L10n.tr("Share selected items via AirDrop…"), identifier: .init("sidebar-airdrop"))
            .contextMenu {
                if !empty {
                    Button(L10n.tr("Share selected items via AirDrop…")) { app.airDrop.open() }
                }
                Button(L10n.tr("Choose Files or Folders…")) { app.airDrop.chooseItems() }
                Button(L10n.tr("Show Nearby Devices in Finder")) { app.airDrop.showNearbyDevices() }
                Divider()
                Button(L10n.tr("Remove from Sidebar")) { visible = false }
            }
            .overlay { AirDropDestination(targeted: $targeted, send: app.airDrop.send) }
        }
    }
}

/// Accept only a copy of the actual dragged URLs. Other sidebar drops can
/// reorder sections or create favorites, neither of which applies here.
struct AirDropDestination: NSViewRepresentable {
    @Binding var targeted: Bool
    let send: ([URL]) -> Void

    func makeNSView(context: Context) -> Destination { Destination() }
    func updateNSView(_ view: Destination, context: Context) { view.destination = self }

    final class Destination: NSView {
        var destination: AirDropDestination?
        override init(frame: NSRect) {
            super.init(frame: frame)
            registerForDraggedTypes([.fileURL])
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }
        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
            let allowed = sender.draggingSourceOperationMask.contains(.copy)
                && sender.draggingPasteboard.availableType(from: [.fileURL]) != nil
            if destination?.targeted != allowed { destination?.targeted = allowed }
            return allowed ? .copy : []
        }
        override func draggingExited(_ sender: NSDraggingInfo?) { destination?.targeted = false }
        override func draggingEnded(_ sender: NSDraggingInfo) { destination?.targeted = false }
        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            defer { destination?.targeted = false }
            let board = sender.draggingPasteboard
            guard let destination, sender.draggingSourceOperationMask.contains(.copy),
                  let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
                  !urls.isEmpty, urls.count == board.pasteboardItems?.count else { return false }
            destination.send(urls)
            return true
        }
    }
}
