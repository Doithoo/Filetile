import Foundation

enum DisplayPreferences {
    static let defaultRow = 26.0
    static let defaultGrid = 64.0
    static let rowRange = 24.0...32.0
    static let gridRange = 32.0...128.0
    static let gridStep = 4.0

    /// A missing legacy preference is a fresh install, not a choice of the old 25 pt layout.
    static func migrate(_ defaults: UserDefaults = .standard) {
        if let saved = defaults.object(forKey: "listRowHeight") as? NSNumber {
            let height = rowHeight(saved.doubleValue)
            if saved.doubleValue != height { defaults.set(Double(height), forKey: "listRowHeight") }
        } else if defaults.object(forKey: "compactRows") != nil {
            defaults.set(defaults.bool(forKey: "compactRows") ? rowRange.lowerBound : 25, forKey: "listRowHeight")
        }
        if let saved = defaults.object(forKey: "gridIconSize") as? NSNumber {
            let size = gridIconSize(saved.doubleValue)
            if saved.doubleValue != size { defaults.set(Double(size), forKey: "gridIconSize") }
        }
    }

    static func rowHeight(_ value: Double) -> CGFloat {
        CGFloat(value.isFinite ? min(max(value.rounded(), rowRange.lowerBound), rowRange.upperBound) : defaultRow)
    }

    static func gridIconSize(_ value: Double) -> CGFloat {
        guard value.isFinite else { return CGFloat(defaultGrid) }
        let rounded = (value / gridStep).rounded() * gridStep
        return CGFloat(min(max(rounded, gridRange.lowerBound), gridRange.upperBound))
    }

    static func iconSize(rowHeight: CGFloat) -> CGFloat { rowHeight - 8 }
}

nonisolated enum FileNamePresentation {
    static func display(_ name: String, directory: Bool, package: Bool, showExtension: Bool) -> String {
        guard !showExtension, !directory || package, !name.hasPrefix(".") else { return name }
        let base = (name as NSString).deletingPathExtension
        return base.isEmpty ? name : base
    }

    static func preservingExtension(_ edited: String, original: String, hidden: Bool) -> String {
        guard hidden, FileOperationSafety.validName(edited) else { return edited }
        let suffix = (original as NSString).pathExtension
        guard !suffix.isEmpty, !edited.lowercased().hasSuffix("." + suffix.lowercased()) else { return edited }
        return edited + "." + suffix
    }
}
