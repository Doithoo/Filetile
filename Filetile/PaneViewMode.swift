import SwiftUI

/// Raw values are workspace identifiers. 2 belonged to the retired column view.
enum PaneViewMode: Int, CaseIterable {
    case icons = 1, list = 0, gallery = 3

    var title: String {
        switch self {
        case .icons: L10n.tr("Icon View")
        case .list: L10n.tr("List View")
        case .gallery: L10n.tr("Gallery View")
        }
    }

    var symbol: String {
        switch self {
        case .icons: "square.grid.2x2"
        case .list: "list.bullet"
        case .gallery: "rectangle.bottomthird.inset.filled"
        }
    }

    var key: Character {
        switch self {
        case .icons: "1"
        case .list: "2"
        case .gallery: "4"
        }
    }

    func binding(for pane: PaneModel) -> Binding<Bool> {
        Binding(get: { pane.mode == self }, set: { _ in pane.mode = self })
    }
}

/// One set of choices for View, the toolbar and its overflow menu.
struct PaneViewChoices: View {
    let pane: PaneModel
    var body: some View {
        ForEach(PaneViewMode.allCases, id: \.self) { mode in
            Toggle(isOn: mode.binding(for: pane)) {
                Label(mode.title, systemImage: mode.symbol)
            }
            .keyboardShortcut(KeyEquivalent(mode.key), modifiers: .command)
            .disabled(pane.isAllTags)
        }
    }
}
