import Foundation
import Observation

/// Commits to the captured pane, even when another pane was active on opening.
@Observable final class FolderNavigationAction {
    private(set) var opening = false
    private(set) var error: String?
    @ObservationIgnored private var task: Task<Void, Never>?

    func open(_ url: URL, app: AppModel, pane: PaneModel, completion: @escaping () -> Void) {
        stop(); error = nil; opening = true
        task = Task { [weak self] in
            let worker = Task.detached(priority: .userInitiated) { try PathCompletion.destination(url) }
            let result = await withTaskCancellationHandler { await worker.result } onCancel: { worker.cancel() }
            guard let self, !Task.isCancelled else { return }
            self.opening = false
            guard app.active === pane, app.groups.contains(where: { $0.tabs.contains(where: { $0 === pane }) }) else { return }
            switch result {
            case .success(let destination):
                pane.clearSearch()
                if destination.directory { pane.navigate(to: destination.url) }
                else { pane.navigateSelecting(destination.url) }
                completion()
            case .failure(let error): self.error = error.localizedDescription
            }
        }
    }

    func stop() { task?.cancel(); task = nil; opening = false; error = nil }
}
