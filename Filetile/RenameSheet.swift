import SwiftUI

/// Grid and Gallery have no table cell editor. Use the same rename transaction,
/// extension policy and undo history as List.
struct RenameSheet: View {
    @Bindable var app: AppModel
    @FocusState private var focused: Bool
    @State private var selection: TextSelection?
    @State private var errorMessage: String?

    private var valid: Bool {
        FileOperationSafety.validName(app.renameText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func submit() {
        guard valid else { return }
        do { try app.submitRename() }
        catch { errorMessage = error.localizedDescription; focused = true }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("Rename")).font(.headline)
            TextField(L10n.tr("Name"), text: $app.renameText, selection: $selection)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(submit)
                .onChange(of: app.renameText) { errorMessage = nil }
            if let errorMessage {
                Text(errorMessage).font(.callout).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button(L10n.tr("Cancel")) { app.renameTarget = nil }
                    .keyboardShortcut(.cancelAction)
                Button(L10n.tr("Rename"), action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!valid)
            }
        }
        .padding(20)
        .frame(width: 388)
        .endsEditingOnOutsideClick()
        .task {
            focused = true
            await Task.yield()
            let name = app.renameText
            guard name.hasPrefix(app.renameStem), !Task.isCancelled else { return }
            selection = TextSelection(range: name.startIndex..<name.prefix(app.renameStem.count).endIndex)
        }
    }
}
