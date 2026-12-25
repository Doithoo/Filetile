import SwiftUI

/// Equal-width cells that wrap into rows; every row is as tall as its tallest cell.
struct WrapGrid: Layout {
    var cellWidth: CGFloat
    var rowSpacing: CGFloat

    private func columns(_ width: CGFloat) -> Int { max(1, Int(width / cellWidth)) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? cellWidth * 4
        let cols = columns(width)
        let rowHeights = rows(subviews, cols: cols, cellW: width / CGFloat(cols))
        let h = rowHeights.reduce(0, +) + rowSpacing * CGFloat(max(rowHeights.count - 1, 0))
        return CGSize(width: width, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cols = columns(bounds.width)
        let cellW = bounds.width / CGFloat(cols)
        let heights = rows(subviews, cols: cols, cellW: cellW)
        var y = bounds.minY
        for (r, rh) in heights.enumerated() {
            for c in 0..<cols {
                let i = r * cols + c
                guard i < subviews.count else { break }
                subviews[i].place(at: CGPoint(x: bounds.minX + CGFloat(c) * cellW, y: y),
                                  anchor: .topLeading,
                                  proposal: ProposedViewSize(width: cellW, height: rh))
            }
            y += rh + rowSpacing
        }
    }

    private func rows(_ subviews: Subviews, cols: Int, cellW: CGFloat) -> [CGFloat] {
        var result: [CGFloat] = []
        var i = 0
        while i < subviews.count {
            let slice = subviews[i..<min(i + cols, subviews.count)]
            result.append(slice.map { $0.sizeThatFits(ProposedViewSize(width: cellW, height: nil)).height }.max() ?? 0)
            i += cols
        }
        return result
    }
}

/// Buttons side by side at their own width; a button that does not fit moves to the next row.
struct ChipFlow: Layout {
    var spacing: CGFloat

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[Int]] {
        var rows: [[Int]] = [[]]
        var x: CGFloat = 0
        for i in subviews.indices {
            let w = subviews[i].sizeThatFits(.unspecified).width
            if x > 0, x + w > width { rows.append([]); x = 0 }
            rows[rows.count - 1].append(i)
            x += w + spacing
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rs = rows(subviews, width: width)
        var height: CGFloat = 0
        var maxW: CGFloat = 0
        for r in rs {
            let hs = r.map { subviews[$0].sizeThatFits(.unspecified).height }
            height += (hs.max() ?? 0)
            maxW = max(maxW, r.map { subviews[$0].sizeThatFits(.unspecified).width }.reduce(0, +) + spacing * CGFloat(max(r.count - 1, 0)))
        }
        height += spacing * CGFloat(max(rs.count - 1, 0))
        return CGSize(width: proposal.width ?? maxW, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for r in rows(subviews, width: bounds.width) {
            var x = bounds.minX
            var rowHeight: CGFloat = 0
            for i in r {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
                rowHeight = max(rowHeight, size.height)
            }
            y += rowHeight + spacing
        }
    }
}
