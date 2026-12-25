import AppKit

/// One live Spotlight subscription, owned by a visible pane (or a short-lived preview).
@MainActor final class SmartFolderQuery {
    struct Snapshot: Sendable { let paths: [String]; let truncated: Bool }
    private let query = NSMetadataQuery()
    private var tokens: [NSObjectProtocol] = []
    private var sink: AsyncStream<Snapshot>.Continuation?

    func start(_ rule: SavedSearch, limit: Int = 3000) throws -> AsyncStream<Snapshot> {
        let scope = rule.folder
        if !scope.isEmpty {
            let parts = (scope as NSString).pathComponents
            if parts.count >= 3, parts[1] == "Volumes", !FileManager.default.fileExists(atPath: "/Volumes/" + parts[2]) {
                throw FileOperationSafety.failure(L10n.tr("“\(parts[2])” is not connected."))
            }
            guard FileManager.default.isReadableFile(atPath: scope) else {
                throw FileOperationSafety.failure(L10n.tr("The search folder is missing or cannot be read."))
            }
        }
        guard !rule.isEmpty, let predicate = NSPredicate(fromMetadataQueryString: rule.makeQuery()) else {
            throw FileOperationSafety.failure(L10n.tr("Spotlight could not start this search."))
        }
        query.predicate = predicate
        query.searchScopes = scope.isEmpty ? [NSMetadataQueryLocalComputerScope] : [URL(fileURLWithPath: scope)]
        query.notificationBatchingInterval = 0.35
        query.operationQueue = .main
        let (stream, continuation) = AsyncStream<Snapshot>.makeStream(bufferingPolicy: .bufferingNewest(1))
        sink = continuation
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            tokens.append(NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.publish(rule, limit: limit) }
            })
        }
        guard query.start() else { stop(); throw FileOperationSafety.failure(L10n.tr("Spotlight could not start this search.")) }
        return stream
    }

    private func publish(_ rule: SavedSearch, limit: Int) {
        query.disableUpdates()
        defer { query.enableUpdates() }
        var paths: [String] = [], truncated = false
        let direct = !rule.folder.isEmpty && rule.recursive == false
        let prefix = rule.folder == "/" ? "/" : rule.folder + "/"
        for index in 0..<query.resultCount {
            guard let item = query.result(at: index) as? NSMetadataItem,
                  let path = item.value(forAttribute: NSMetadataItemPathKey) as? String else { continue }
            if direct && (path as NSString).deletingLastPathComponent != rule.folder { continue }
            if rule.excludeHidden == true, (item.value(forAttribute: "kMDItemFSInvisible") as? NSNumber)?.boolValue == true { continue }
            if rule.excludeHidden == true, path.hasPrefix(prefix),
               path.dropFirst(prefix.count).split(separator: "/").contains(where: { $0.hasPrefix(".") }) { continue }
            if paths.count == limit { truncated = true; break }
            paths.append(path)
        }
        sink?.yield(Snapshot(paths: paths, truncated: truncated))
    }

    func stop() {
        tokens.forEach(NotificationCenter.default.removeObserver)
        tokens.removeAll()
        if query.isStarted { query.stop() }
        sink?.finish()
        sink = nil
    }
}
