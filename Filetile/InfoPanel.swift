import SwiftUI
import QuickLookThumbnailing

/// Right-hand info panel: details of the selected item, or of the current folder when nothing is selected.
struct InfoPanel: View {
    let app: AppModel
    @AppStorage("textSize") private var textSize = 1
    @State private var totalSize: Int64?
    @State private var thumbnail: NSImage?

    private var s: CGFloat { UIScale.value(textSize) }

    var body: some View {
        let pane = app.active
        let urls = pane.selection
        let targets: Set<URL> = urls.isEmpty ? (pane.toolDirectory.map { [$0] } ?? []) : urls
        ScrollView {
            VStack(alignment: .leading, spacing: 14 * s) {
                if targets.isEmpty {
                    let symbol = pane.isRecents ? "clock" : pane.savedSearchID != nil ? "folder.badge.gearshape"
                        : pane.searchActive ? "magnifyingglass" : pane.tagFilter != nil || pane.isAllTags ? "tag" : "trash"
                    Label(pane.title, systemImage: symbol)
                }
                else if urls.count > 1 {
                    multiple(urls.count)
                } else {
                    single(urls.first ?? pane.currentURL, isFolderView: urls.isEmpty)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 270 * s)
        .background(Color(nsColor: .windowBackgroundColor))
        .task(id: urls) {
            thumbnail = nil
            if urls.count == 1, let url = urls.first {
                do { try await Task.sleep(for: .milliseconds(60)) } catch { return }
                let request = QLThumbnailGenerator.Request(
                    fileAt: url,
                    size: CGSize(width: 240 * s, height: 220 * s),
                    scale: NSScreen.main?.backingScaleFactor ?? 2,
                    representationTypes: .thumbnail
                )
                let cancel: @MainActor @Sendable () -> Void = { QLThumbnailGenerator.shared.cancel(request) }
                let rep = await withTaskCancellationHandler {
                    try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
                } onCancel: { Task { @MainActor in cancel() } }
                if !Task.isCancelled, let rep {
                    thumbnail = rep.nsImage
                }
            }
        }
        .task(id: targets) {
            totalSize = nil
            guard !targets.isEmpty else { return }
            // Avoid starting a recursive walk for every transient selection.
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            if let size = await Self.selectionSize(Array(targets)), !Task.isCancelled { totalSize = size }
        }
    }

    nonisolated static func selectionSize(_ urls: [URL], measure: @escaping @Sendable (URL) -> Int64 = { FileTools.size(of: $0) }) async -> Int64? {
        let worker = Task.detached(priority: .userInitiated) {
            var size: Int64 = 0
            for url in urls {
                if Task.isCancelled { break }
                size += measure(url)
            }
            return size
        }
        let size = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
        return Task.isCancelled ? nil : size
    }

    private func single(_ url: URL, isFolderView: Bool) -> some View {
        let item = FileItem(url: url)
        return VStack(alignment: .leading, spacing: 14 * s) {
            HStack {
                Spacer()
                if let thumbnail, !isFolderView {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 238 * s, maxHeight: 220 * s)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                } else {
                    Image(nsImage: FileIcon.image(for: url))
                        .resizable()
                        .frame(width: 84 * s, height: 84 * s)
                }
                Spacer()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(CloudLocation.title(for: url))
                    .font(.system(size: 15 * s, weight: .semibold))
                    .textSelection(.enabled)
                if isFolderView {
                    Text(L10n.tr("Current folder")).foregroundStyle(.secondary)
                }
            }
            Divider()
            row(L10n.tr("Kind"), item.kind)
            row(L10n.tr("Size"), sizeText)
            row(L10n.tr("Where"), url.deletingLastPathComponent().path)
            Divider()
            row(L10n.tr("Created"), date(item.created))
            row(L10n.tr("Modified"), date(item.modified))
            row(L10n.tr("Last opened"), date(item.lastOpened))
        }
        .font(.system(size: 12.5 * s))
    }

    private func multiple(_ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 14 * s) {
            Text(L10n.tr("\(count) items selected"))
                .font(.system(size: 15 * s, weight: .semibold))
            Divider()
            row(L10n.tr("Total size"), sizeText)
        }
        .font(.system(size: 12.5 * s))
    }

    private var sizeText: String {
        guard let totalSize else { return L10n.tr("Calculating…") }
        return FilePresentation.size(totalSize)
    }

    private func date(_ d: Date) -> String {
        FilePresentation.date(d, detailed: true)
    }

    private func row(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 11 * s)).foregroundStyle(Color.primary.opacity(0.45))
            Text(value).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
    }
}
