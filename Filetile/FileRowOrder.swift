import Foundation

/// A value snapshot for the common list orders. Only exact system comparators
/// qualify: custom and compound orders still go through Foundation unchanged.
nonisolated struct FileRowOrder: Equatable, Sendable {
    private enum Column: Sendable { case name, modified, created, added, lastOpened, size }
    private let column: Column
    private let ascending: Bool
    let foldersFirst: Bool

    init?(_ order: [KeyPathComparator<FileItem>], foldersFirst: Bool) {
        guard order.count == 1, let first = order.first else { return nil }
        let direction = first.order
        self.foldersFirst = foldersFirst
        ascending = direction == .forward
        if first == KeyPathComparator(\FileItem.name, comparator: .localizedStandard, order: direction) { column = .name }
        else if first == KeyPathComparator(\FileItem.modified, order: direction) { column = .modified }
        else if first == KeyPathComparator(\FileItem.size, order: direction) { column = .size }
        else if first == KeyPathComparator(\FileItem.created, order: direction) { column = .created }
        else if first == KeyPathComparator(\FileItem.added, order: direction) { column = .added }
        else if first == KeyPathComparator(\FileItem.lastOpened, order: direction) { column = .lastOpened }
        else { return nil }
    }

    func sorted(_ rows: [FileItem]) -> [FileItem] {
        // Move indices while sorting, not whole FileItems and their strings.
        let indices = rows.indices.sorted { lhs, rhs in
            if foldersFirst && rows[lhs].isDirectory != rows[rhs].isDirectory { return rows[lhs].isDirectory }
            let a = ascending ? lhs : rhs
            let b = ascending ? rhs : lhs
            switch column {
            case .name: return rows[a].name.localizedStandardCompare(rows[b].name) == .orderedAscending
            case .modified: return rows[a].modified < rows[b].modified
            case .created: return rows[a].created < rows[b].created
            case .added: return rows[a].added < rows[b].added
            case .lastOpened: return rows[a].lastOpened < rows[b].lastOpened
            case .size: return rows[a].size < rows[b].size
            }
        }
        return indices.map { rows[$0] }
    }
}
