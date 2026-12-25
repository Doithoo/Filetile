import SwiftUI
import AppKit

/// The editor belongs to one pane. Typing and completion never change its location.
struct AddressBarEditor: View {
    let pane: PaneModel
    let app: AppModel
    let scale: CGFloat
    let close: () -> Void
    @State private var model: PathCompletion
    @State private var action = FolderNavigationAction()
    @State private var selected: Int?
    @State private var pathError: String?

    init(pane: PaneModel, app: AppModel, scale: CGFloat, close: @escaping () -> Void) {
        self.pane = pane; self.app = app; self.scale = scale; self.close = close
        let model = PathCompletion(base: pane.currentURL)
        model.text = pane.currentURL.path + (pane.currentURL.path == "/" ? "" : "/")
        _model = State(initialValue: model)
    }

    private func edit(_ text: String) {
        action.stop(); pathError = nil; selected = nil
        model.text = text
        model.update(showHidden: pane.showHidden)
    }

    private func open(_ url: URL) {
        action.open(url, app: app, pane: pane, completion: close)
    }

    private func submit() {
        if let selected, model.candidates.indices.contains(selected) {
            open(model.candidates[selected].url)
        } else {
            do { open(try PathCompletion.url(for: model.text, base: model.base)) }
            catch { pathError = error.localizedDescription }
        }
    }

    private func move(_ delta: Int) {
        guard !model.candidates.isEmpty else { return }
        selected = min(model.candidates.count - 1, max(0, (selected ?? (delta > 0 ? -1 : model.candidates.count)) + delta))
    }

    private func complete() {
        let index = selected ?? 0
        guard model.candidates.indices.contains(index) else { return }
        let candidate = model.candidates[index]
        edit(candidate.url.path + (candidate.directory && candidate.url.path != "/" ? "/" : ""))
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "folder").foregroundStyle(.secondary)
            CompletionTextField(identifier: "breadcrumb-address", label: L10n.tr("Folder path"),
                             text: model.text, scale: scale, edit: edit, submit: submit,
                             cancel: close, move: move, complete: complete, endEditing: {
                if !action.opening { close() }
            })
            .frame(minWidth: 20)
            Button(action: close) { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                .buttonStyle(.borderless).help(L10n.tr("Cancel path editing")).accessibilityLabel(L10n.tr("Cancel path editing"))
        }
        .padding(.horizontal, 8)
        .frame(height: 30 * scale)
        .background(.background, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.accentColor, lineWidth: 1))
        .fieldAccessory()
        .overlay(alignment: .topLeading) {
            suggestions.fieldAccessory().offset(y: 34 * scale)
        }
        .endsEditingOnOutsideClick()
        .padding(.horizontal, 10 * scale)
        .onAppear { model.update(showHidden: pane.showHidden) }
        .onChange(of: pane.showHidden) { _, _ in selected = nil; model.update(showHidden: pane.showHidden) }
        .onDisappear { model.stop(); action.stop() }
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let error = pathError ?? action.error ?? model.error {
                Text(error).foregroundStyle(.secondary).padding(10)
            } else if model.loading || action.opening {
                HStack { ProgressView().controlSize(.small); Text(action.opening ? L10n.tr("Opening…") : L10n.tr("Finding matches…")) }
                    .foregroundStyle(.secondary).padding(10)
            } else if model.candidates.isEmpty {
                Text(L10n.tr("No matching files or folders")).foregroundStyle(.secondary).padding(10)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(model.candidates.enumerated()), id: \.element.id) { index, candidate in
                                Button { open(candidate.url) } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: candidate.directory ? "folder" : "doc")
                                            .foregroundStyle(selected == index ? Color.white : Color.secondary)
                                        Text(candidate.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                                        Spacer(minLength: 0)
                                        if selected == index { Image(systemName: "return").font(.caption) }
                                    }
                                    .padding(.horizontal, 8).frame(height: 28 * scale)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(selected == index ? Color.white : Color.primary)
                                .background(selected == index ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 4))
                                .id(index)
                            }
                        }.padding(4)
                    }
                    .frame(height: min(CGFloat(model.candidates.count) * (28 * scale + 2) + 8, 248 * scale))
                    .onChange(of: selected) { _, index in if let index { proxy.scrollTo(index) } }
                }
            }
        }
        .font(.system(size: 13 * scale))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.primary.opacity(0.12)))
        .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
    }
}
