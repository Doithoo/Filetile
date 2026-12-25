import Foundation

/// A destination refers to the original layout. Removing the source first would
/// shift the insertion point, especially when dropping at the end of its own run.
enum ToolbarPlacement: Equatable {
    case join(UUID, before: Bool)
    case beside(UUID, after: Bool)
    case end, remove, dissolve

    func applying(_ item: ToolbarEntry, to entries: [ToolbarEntry]) -> [ToolbarEntry]? {
        guard ToolCatalog.palette.contains(item.kind) else { return nil }
        var groups = ToolbarRun.make(entries).map(\.entries)
        let source = groups.firstIndex { $0.contains(item) }
        guard source != nil || (!entries.contains { $0.id == item.id }
            && (["space", "flex"].contains(item.kind) || !entries.contains { $0.kind == item.kind }))
        else { return nil }

        var standalone = item
        standalone.groupID = item.canGroup ? UUID() : nil
        switch self {
        case .remove:
            guard source != nil else { return nil }
            return entries.filter { $0.id != item.id }
        case .dissolve:
            guard let source, groups[source].count > 1 else { return nil }
            for i in groups[source].indices { groups[source][i].groupID = UUID() }
        case let .join(id, before):
            guard item.canGroup, item.id != id,
                  let target = groups.firstIndex(where: { $0.contains { $0.id == id } }),
                  groups[target][0].canGroup,
                  target == source || groups[target].count < ToolbarRun.limit else { return nil }
            if let source { groups[source].removeAll { $0.id == item.id } }
            guard let slot = groups[target].firstIndex(where: { $0.id == id }) else { return nil }
            groups[target].insert(item, at: slot + (before ? 0 : 1))
            let groupID = UUID()
            for i in groups[target].indices { groups[target][i].groupID = groupID }
        case .beside, .end:
            let position: Int
            if case let .beside(id, after) = self {
                guard let target = groups.firstIndex(where: { $0[0].id == id }) else { return nil }
                position = target + (after ? 1 : 0)
            } else {
                position = groups.count
            }
            if let source { groups[source].removeAll { $0.id == item.id } }
            groups.insert([standalone], at: position)
        }
        let next = groups.flatMap { $0 }
        // A drag back to the same slot must not freeze an automatic group.
        if next.map(\.id) == entries.map(\.id),
           ToolbarRun.make(next).map(\.id) == ToolbarRun.make(entries).map(\.id) { return nil }
        return next
    }
}

extension ToolbarRun {
    /// Center: combine (or swap sides inside a run). Outer padding: a separate run.
    func destination(for source: ToolbarEntry, over target: ToolbarEntry, x: CGFloat,
                     width: CGFloat, edge: CGFloat) -> ToolbarPlacement? {
        let left = target.id == id && x < edge
        let right = target.id == entries.last?.id && x >= width - edge
        if left || right || !source.canGroup || !target.canGroup {
            return .beside(id, after: right || (!left && x >= width / 2))
        }
        guard target.id != source.id else { return nil }
        if let i = entries.firstIndex(of: source), let j = entries.firstIndex(of: target) {
            return .join(target.id, before: i > j)
        }
        return .join(target.id, before: x < width * 0.28)
    }
}
