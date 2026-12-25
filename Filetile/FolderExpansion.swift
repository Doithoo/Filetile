import Foundation

/// Bounded recursive enumeration for the inline list. Packages and links remain leaves.
nonisolated enum FolderExpansion {
    struct LimitReached: Error {}
    struct Limits: Sendable {
        var folders = 2_000
        var items = 20_000
        var depth = 64
    }

    struct Result: Sendable {
        var children: [URL: [FileItem]] = [:]
        var errors: [URL: String] = [:]
        var limited = false
    }

    static func read(roots: [FileItem], hidden: Bool, limits: Limits) throws -> Result {
        var result = Result()
        var scheduled = Set<URL>()
        func enqueue(_ items: [FileItem], depth: Int) -> [(URL, Int)] {
            items.compactMap { $0.expandable && scheduled.insert($0.url).inserted ? ($0.url, depth) : nil }
        }
        var queue = enqueue(roots, depth: 1)
        var index = 0
        var count = roots.count
        while index < queue.count {
            try Task.checkCancellation()
            guard index < limits.folders, count < limits.items else {
                result.limited = true
                break
            }
            let (url, depth) = queue[index]
            index += 1
            guard depth <= limits.depth else { result.limited = true; continue }
            do {
                let children = try PaneModel.readDirectory(url, hidden: hidden, limit: limits.items - count)
                count += children.count
                result.children[url] = children
                queue += enqueue(children, depth: depth + 1)
            } catch is LimitReached {
                result.limited = true
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                result.errors[url] = error.localizedDescription
            }
        }
        return result
    }
}
