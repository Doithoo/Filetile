import Foundation

/// A value owned by one tab and location. Old global preferences seed untouched locations.
struct ListColumnLayout: Codable, Equatable {
    var visible: Set<String>
    var order: [String]
    var widths: [String: Double]
    // Older snapshots lack this field. Even a manual choice of all default
    // columns should stay pinned when the pane is narrowed again.
    var manual: Bool? = nil

    static let standardOrder = ["name", "folder", "tags", "modified", "created", "lastOpened", "added", "kind", "size"]
    static let initial = initial(from: .standard)
    static let hasLegacyCustomization = ["fileColumns", "columnWidths", "columnOrder"].contains {
        UserDefaults.standard.object(forKey: $0) != nil
    }

    // Keep tags on the rows that have them, without dedicating a column to
    // every folder. Explicit column choices (including legacy ones) win.
    var showsInlineTags: Bool {
        self == Self.initial && !Self.hasLegacyCustomization && !visible.contains("tags")
    }

    /// Only adapt untouched defaults. The header menu reflects the actual
    /// visible columns; the first explicit edit pins that layout to this folder.
    func fitting(_ width: CGFloat, showFolder: Bool) -> Set<String> {
        guard self == Self.initial, !Self.hasLegacyCustomization, width > 0 else { return visible }
        let available = width - (showFolder ? 200 : 0)
        if available >= 460 { return visible.intersection(["modified", "size"]) }
        if available >= 310 { return visible.intersection(["size"]) }
        return []
    }

    static func initial(from defaults: UserDefaults) -> Self {
        let optional = Set(standardOrder.dropFirst(2))
        var order = ["name"]
        for id in (defaults.stringArray(forKey: "columnOrder") ?? []) + standardOrder
        where standardOrder.contains(id) && !order.contains(id) { order.append(id) }
        let visible = Set(defaults.stringArray(forKey: "fileColumns") ?? ["modified", "size"])
        let widths = (defaults.dictionary(forKey: "columnWidths") as? [String: Double] ?? [:])
            .filter { $0.key != "name" && standardOrder.contains($0.key) && $0.value.isFinite && $0.value > 0 }
        return Self(visible: optional.intersection(visible), order: order, widths: widths)
    }
}
