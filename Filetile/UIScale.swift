import SwiftUI

/// Keep the stored index, but advance the list's 13 pt body face one point at a time.
enum UIScale {
    static let textPoints = 12...16
    static let standard = 13
    static let defaultIndex = standard - textPoints.lowerBound
    static let factors = textPoints.map { CGFloat($0) / CGFloat(standard) }

    static func value(_ index: Int) -> CGFloat {
        factors[min(max(index, 0), factors.count - 1)]
    }

    static func listFont(_ scale: CGFloat) -> CGFloat { (CGFloat(standard) * scale).rounded() }
    static func gridFont(_ scale: CGFloat) -> CGFloat { listFont(scale) - 1 }
}
