import Foundation
import Observation

/// A temporary search belongs to the window, not to a tab or a saved folder.
@MainActor @Observable final class GlobalSearch {
    private(set) var isPresented = false
    private(set) var focusRequest = 0
    private(set) var text = ""
    private(set) var results: [FileItem] = []
    private var keyboardSelection: URL?
    var selected: URL? { keyboardSelection ?? results.first?.url }
    private(set) var searching = false
    private(set) var truncated = false
    private(set) var error: String?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var origin: (id: UUID, location: String)?

    func present(in pane: PaneModel) {
        origin = (pane.id, pane.columnLocation)
        isPresented = true
        focusRequest += 1
    }

    // SwiftUI may deliver the preceding Back/Forward change after a new
    // search has already been opened in the destination.
    func dismissIfMoved(to pane: PaneModel) {
        if !belongs(to: pane) { dismiss() }
    }

    private func belongs(to pane: PaneModel) -> Bool {
        origin?.id == pane.id && origin?.location == pane.columnLocation
    }

    func dismiss() {
        guard isPresented else { return }
        origin = nil
        isPresented = false
        edit("")
    }

    func edit(_ value: String, showHidden: Bool = false) {
        task?.cancel()
        task = nil
        text = value
        results = []
        keyboardSelection = nil
        error = nil
        truncated = false
        let term = value.trimmingCharacters(in: .whitespacesAndNewlines)
        searching = isPresented && !term.isEmpty
        guard searching else { return }
        GettingStarted.shared.learned(.search)
        task = Task { [weak self] in
            let query = SmartFolderQuery()
            defer { query.stop() }
            do {
                try await Task.sleep(for: .milliseconds(200))
                let rule = SavedSearch(nameContains: term, excludeHidden: !showHidden)
                var initial = true
                for await snapshot in try query.start(rule, limit: 600) {
                    try Task.checkCancellation()
                    // A repeated live query can finish empty even for indexed files.
                    // Confirm only its first empty result, never subsequent removals.
                    let confirmEmpty = initial && snapshot.paths.isEmpty
                    initial = false
                    let predicate = confirmEmpty ? rule.makeQuery() : nil
                    let worker = Task.detached(priority: .userInitiated) {
                        if let predicate {
                            try await Task.sleep(for: .milliseconds(200))
                            let second = try await Self.indexedNames(predicate, showHidden: showHidden)
                            return try Self.matches(second, term: term)
                        }
                        return try Self.matches(snapshot, term: term)
                    }
                    let batch = try await withTaskCancellationHandler {
                        try await worker.value
                    } onCancel: { worker.cancel() }
                    guard let self, !Task.isCancelled else { return }
                    self.results = batch.rows
                    if let selected = self.keyboardSelection, !batch.rows.contains(where: { $0.url == selected }) {
                        self.keyboardSelection = nil
                    }
                    self.truncated = batch.truncated
                    self.searching = false
                }
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.error = error.localizedDescription
                self.searching = false
            }
        }
    }

    private nonisolated static func indexedNames(_ predicate: String, showHidden: Bool) async throws -> SmartFolderQuery.Snapshot {
        let candidates = await SpotlightSearch.results(executable: URL(filePath: "/usr/bin/mdfind"),
                                                       arguments: ["-0", predicate], limit: 601)
        var paths: [String] = []
        for url in candidates.prefix(600) {
            try Task.checkCancellation()
            if !showHidden && url.pathComponents.contains(where: { $0.hasPrefix(".") }) { continue }
            guard let flags = try? url.resourceValues(forKeys: [.volumeIsLocalKey, .isHiddenKey]),
                  flags.volumeIsLocal == true, showHidden || flags.isHidden != true else { continue }
            paths.append(url.path)
        }
        return .init(paths: paths, truncated: candidates.count > 600)
    }

    /// Rank names before touching the filesystem. Only load metadata for the short list.
    nonisolated static func matches(_ snapshot: SmartFolderQuery.Snapshot, term: String) throws
        -> (rows: [FileItem], truncated: Bool) {
        func rank(_ path: String) -> Int {
            let name = (path as NSString).lastPathComponent
            let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
            if name.compare(term, options: options) == .orderedSame { return 0 }
            return name.range(of: term, options: options.union(.anchored)) == nil ? 2 : 1
        }
        let ranked = Set(snapshot.paths).map { (path: $0, rank: rank($0)) }.sorted {
            if $0.rank != $1.rank { return $0.rank < $1.rank }
            return $0.path < $1.path
        }
        var rows: [FileItem] = []
        for match in ranked {
            try Task.checkCancellation()
            guard FileManager.default.isReadableFile(atPath: match.path) else { continue }
            if rows.count == 60 { return (rows, true) }
            var row = FileItem(url: URL(fileURLWithPath: match.path))
            row.folder = (row.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
            rows.append(row)
        }
        return (rows, snapshot.truncated)
    }

    func move(_ direction: Int) {
        guard !results.isEmpty else { return }
        let index = results.firstIndex { $0.url == selected } ?? 0
        keyboardSelection = results[min(results.count - 1, max(0, index + direction))].url
    }

    func open(_ url: URL?, in app: AppModel, reveal: Bool = false) {
        let pane = app.active
        guard belongs(to: pane), let url, results.contains(where: { $0.url == url }) else { return }
        dismiss()
        if reveal { pane.navigateSelecting(url) }
        else { app.openItems([url], in: pane) }
    }
}
