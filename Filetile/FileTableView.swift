import SwiftUI
import AppKit

/// AppKit file list with inset alternating rows and native grouped selections.
struct FileTableView: NSViewRepresentable {
    let pane: PaneModel
    let app: AppModel
    let items: [FileItem]
    let selection: Set<URL>
    let sortOrder: [KeyPathComparator<FileItem>]
    let scale: CGFloat
    let striped: Bool
    var columnLocation: String? = nil
    var columnLayout: ListColumnLayout = .initial
    var tagColorRevision = 0
    var showFolder = false
    var rowSize: CGFloat = DisplayPreferences.defaultRow
    var showExtensions = true
    var previews = false
    private var iconSide: CGFloat { DisplayPreferences.iconSize(rowHeight: rowSize) }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let c = context.coordinator
        let table = QLTableView()
        table.qlSource = c
        table.style = .inset
        table.allowsMultipleSelection = true
        table.allowsColumnReordering = true
        table.columnAutoresizingStyle = .noColumnAutoresizing
        table.intercellSpacing = NSSize(width: 0, height: 0)
        table.gridStyleMask = []
        table.dataSource = c
        table.delegate = c
        table.target = c
        table.action = #selector(Coordinator.clicked)
        table.doubleAction = #selector(Coordinator.doubleClicked)
        table.registerForDraggedTypes([.fileURL])
        table.setDraggingSourceOperationMask([.copy, .move], forLocal: true)
        table.setDraggingSourceOperationMask([.copy, .move], forLocal: false)

        func add(_ id: String, _ title: String, _ width: CGFloat, min: CGFloat, right: Bool = false) {
            let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id))
            col.title = L10n.key(title)
            col.width = width
            c.defaultWidths[id] = Double(width)
            col.minWidth = min
            col.sortDescriptorPrototype = NSSortDescriptor(key: id, ascending: true)
            col.headerCell.alignment = right ? .right : .left
            table.addTableColumn(col)
        }
        add("name", "Name", 320, min: 120)
        add("folder", "Folder", 200, min: 80)
        add("tags", "Tags", 150, min: 60)
        add("modified", "Date Modified", 150, min: 100)
        add("created", "Date Created", 150, min: 100)
        add("lastOpened", "Date Last Opened", 160, min: 100)
        add("added", "Date Added", 150, min: 100)
        add("kind", "Kind", 130, min: 80)
        add("size", "Size", 90, min: 60, right: true)
        c.table = table
        c.applyLayout(columnLayout, showFolder: showFolder)
        NotificationCenter.default.addObserver(c, selector: #selector(Coordinator.columnMoved(_:)), name: NSTableView.columnDidMoveNotification, object: table)
        table.allowsColumnResizing = true
        // User resizing only: an autoresizing Name column would absorb every widening and keep the table locked to the visible width.
        for col in table.tableColumns { col.resizingMask = .userResizingMask }

        NotificationCenter.default.addObserver(c, selector: #selector(Coordinator.columnResized(_:)), name: NSTableView.columnDidResizeNotification, object: table)

        let menu = NSMenu()
        menu.delegate = c
        table.menu = menu
        let oldHeader = table.headerView
        table.headerView = SortHeaderView(frame: oldHeader?.frame ?? NSRect(x: 0, y: 0, width: 0, height: 28))
        let headerMenu = NSMenu()
        headerMenu.delegate = c
        table.headerView?.menu = headerMenu
        c.headerMenu = headerMenu

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = true
        table.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(table, selector: #selector(QLTableView.updateRowEdges),
                                               name: NSView.frameDidChangeNotification, object: table)
        // Columns can be widened freely (the list scrolls sideways); Name fills any leftover width.
        scroll.contentView.postsFrameChangedNotifications = true
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(c, selector: #selector(Coordinator.rememberViewport),
                                               name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        NotificationCenter.default.addObserver(c, selector: #selector(Coordinator.fillWidth), name: NSView.frameDidChangeNotification, object: scroll.contentView)
        DispatchQueue.main.async { c.fillWidth() }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let c = context.coordinator
        let colorsChanged = c.parent.tagColorRevision != tagColorRevision
        c.parent = self
        guard let table = c.table else { return }

        let settings: [CGFloat] = [scale, rowSize, showExtensions ? 1 : 0, previews ? 1 : 0, pane.treeActive ? 1 : 0]
        let settingsChanged = settings != c.lastSettings || c.lastInlineTags != columnLayout.showsInlineTags
        c.lastInlineTags = columnLayout.showsInlineTags
        let itemsChanged = items != c.items
        let treeState = pane.expanded.symmetricDifference(pane.loadingFolders)
        let treeChanged = treeState != c.lastTreeState || pane.loadingFolders != c.lastLoadingFolders
        c.lastTreeState = treeState
        c.lastLoadingFolders = pane.loadingFolders
        c.lastSettings = settings
        let oldItems = c.items
        if itemsChanged {
            c.rowByURL.removeAll(keepingCapacity: true)
            for (index, item) in items.enumerated() { c.rowByURL[item.url] = index }
        }
        c.items = items

        if table.usesAlternatingRowBackgroundColors != striped {
            table.usesAlternatingRowBackgroundColors = striped
        }
        if table.rowHeight != rowSize { table.rowHeight = rowSize }

        c.syncing = true
        if let first = sortOrder.first {
            let key = Coordinator.key(for: first)
            let asc = first.order == .forward
            if table.sortDescriptors.first?.key != key || table.sortDescriptors.first?.ascending != asc {
                table.sortDescriptors = [NSSortDescriptor(key: key, ascending: asc)]
            }
        }
        if sortOrder.isEmpty && !table.sortDescriptors.isEmpty { table.sortDescriptors = [] }
        c.applyLayout(columnLayout, showFolder: showFolder)
        if itemsChanged || settingsChanged || treeChanged {
            // Reloading while a name is being edited would end the edit, so it waits until the edit is over.
            if c.renaming {
                c.needsReload = true
            } else if treeChanged, pane.tagFilter == nil, !settingsChanged, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
                      let change = Coordinator.blockChange(from: oldItems, to: items) {
                // Only animate disclosure changes. Animating a newly created sibling can
                // detach its name field just as it becomes the first responder.
                c.animate(change)
            } else {
                table.reloadData()
            }
        }
        if colorsChanged && c.renaming {
            c.needsReload = true
        } else if colorsChanged, let column = table.tableColumn(withIdentifier: .init(c.lastInlineTags ? "name" : "tags")), !column.isHidden {
            let rows = table.rows(in: table.visibleRect)
            if rows.length > 0 {
                table.reloadData(forRowIndexes: IndexSet(integersIn: rows.location..<NSMaxRange(rows)),
                                 columnIndexes: IndexSet(integer: table.column(withIdentifier: column.identifier)))
            }
        }
        if let target = app.renameTarget, !app.renameUsesSheet, app.renamePaneID == pane.id,
           !c.renaming, c.rowByURL[target] != nil {
            DispatchQueue.main.async { c.beginInlineRename(target) }
        }
        let rows = IndexSet(selection.compactMap { c.rowByURL[$0] })
        if table.selectedRowIndexes != rows { table.selectRowIndexes(rows, byExtendingSelection: false) }
        c.restoreViewportIfNeeded()
        c.syncing = false
        if settingsChanged || itemsChanged { table.updateRowEdges() }
        if settingsChanged { c.styleHeaders() }
    }

    // MARK: Coordinator

    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate, NSTextFieldDelegate {
        var parent: FileTableView
        weak var table: QLTableView?
        var items: [FileItem] = []
        var rowByURL: [URL: Int] = [:]
        var lastSettings: [CGFloat] = []
        var syncing = false
        var lastTreeState = Set<URL>()
        var lastLoadingFolders = Set<URL>()

        private var lastScrollRevision: Int?
        @objc func rememberViewport() {
            table?.updateRowEdges()
            guard let table, !syncing, !parent.pane.loading, !items.isEmpty,
                  lastScrollRevision == parent.pane.scrollRevision else { return }
            let y = table.visibleRect.minY
            let row = table.row(at: NSPoint(x: table.visibleRect.midX, y: max(y, table.rect(ofRow: 0).minY)))
            guard items.indices.contains(row) else { return }
            parent.pane.viewport = .init(first: items[row].url, offset: y - table.rect(ofRow: row).minY, y: y)
        }

        func restoreViewportIfNeeded() {
            let pane = parent.pane
            let revision = pane.scrollRevision
            guard revision != lastScrollRevision, !pane.loading, !items.isEmpty, let table else { return }
            let target = lastScrollRevision == nil ? pane.viewport : pane.scrollTarget
            lastScrollRevision = revision
            let anchor = target.first.flatMap { rowByURL[$0] }
            let y = anchor.map { table.rect(ofRow: $0).minY + target.offset } ?? target.y
            table.scroll(NSPoint(x: 0, y: max(0, y)))
            if let first = table.selectedRowIndexes.first, !table.visibleRect.intersects(table.rect(ofRow: first)) {
                table.scrollRowToVisible(first)
            }
        }

        var lastInlineTags = false
        private var lastClipWidth: CGFloat = 0

        var defaultWidths: [String: Double] = [:]
        private var appliedLayout: ListColumnLayout?
        private var appliedShowFolder = false
        private var applyingLayout = false
        private var visibleColumns = Set<String>()

        func applyLayout(_ layout: ListColumnLayout, showFolder: Bool) {
            guard let table, appliedLayout != layout || appliedShowFolder != showFolder else { return }
            applyingLayout = true
            defer { applyingLayout = false }
            visibleColumns = layout.fitting(table.enclosingScrollView?.contentSize.width ?? 0, showFolder: showFolder)
            for col in table.tableColumns {
                let id = col.identifier.rawValue
                guard id != "name" else { continue }
                let hidden = id == "folder" ? !showFolder : !visibleColumns.contains(id)
                if col.isHidden != hidden { col.isHidden = hidden }
                if let width = layout.widths[id] ?? defaultWidths[id], col.width != width { col.width = width }
            }
            for (i, id) in layout.order.enumerated() where i < table.numberOfColumns {
                let from = table.column(withIdentifier: .init(id))
                if from >= 0 && from != i { table.moveColumn(from, toColumn: i) }
            }
            appliedLayout = layout
            appliedShowFolder = showFolder
            fitName(force: true)
        }

        private func editLayout(_ edit: (inout ListColumnLayout) -> Void) {
            guard !applyingLayout, let key = parent.columnLocation, key == parent.pane.columnLocation else { return }
            var layout = parent.pane.columnLayout(at: key)
            layout.visible = visibleColumns
            layout.manual = true
            edit(&layout)
            parent.pane.setColumnLayout(layout, at: key)
            applyLayout(layout, showFolder: parent.showFolder)
        }

        @objc func columnMoved(_ note: Notification) {
            guard let table else { return }
            editLayout { $0.order = table.tableColumns.map(\.identifier.rawValue) }
        }

        /// Name cannot be moved, and nothing can be dropped in front of it.
        func tableView(_ tableView: NSTableView, shouldReorderColumn columnIndex: Int, toColumn newColumnIndex: Int) -> Bool {
            // AppKit first asks with -1 when the drag starts; only a drop in front of Name (0) is refused.
            columnIndex > 0 && newColumnIndex != 0
        }

        @objc func columnResized(_ note: Notification) {
            guard let col = note.userInfo?["NSTableColumn"] as? NSTableColumn, col.identifier.rawValue != "name" else { return }
            let id = col.identifier.rawValue
            editLayout { $0.widths[id] = col.width == defaultWidths[id] ? nil : Double(col.width) }
        }

        /// Notification entry point: only a change of the visible width re-fits Name. A scroller appearing changes the
        /// clip height only, and re-fitting then would snap a widened Name back.
        @objc func fillWidth() {
            fitName(force: false)
            table?.updateRowEdges()
        }

        func fitName(force: Bool) {
            guard let table, let clip = table.enclosingScrollView?.contentView,
                  let name = table.tableColumns.first(where: { $0.identifier.rawValue == "name" }) else { return }
            if !force && abs(clip.bounds.width - lastClipWidth) < 0.5 { return }
            lastClipWidth = clip.bounds.width
            if let layout = appliedLayout {
                let visible = layout.fitting(lastClipWidth, showFolder: appliedShowFolder)
                if visible != visibleColumns {
                    let previous = applyingLayout
                    applyingLayout = true
                    visibleColumns = visible
                    for col in table.tableColumns {
                        let id = col.identifier.rawValue
                        if id != "folder" && id != "name" { col.isHidden = !visible.contains(id) }
                    }
                    applyingLayout = previous
                }
            }
            // Inset tables add gutters and first/last cell padding outside column.width.
            // Measure those even in an empty folder: overflowing by a pixel squares off every row.
            guard let last = table.tableColumns.lastIndex(where: { !$0.isHidden }) else { return }
            let occupied = table.rect(ofColumn: last).maxX + table.rect(ofColumn: 0).minX
            let width = max(name.minWidth, floor(name.width + clip.bounds.width - occupied))
            if name.width != width { name.width = width }
        }
        var headerMenu: NSMenu?

        static let optionalColumns: [(id: String, title: String)] = [
            ("modified", "Date Modified"), ("created", "Date Created"), ("lastOpened", "Date Last Opened"),
            ("added", "Date Added"), ("size", "Size"), ("kind", "Kind"), ("tags", "Tags"),
        ]

        init(_ parent: FileTableView) { self.parent = parent }

        static func key(for c: KeyPathComparator<FileItem>) -> String {
            if c.keyPath == \FileItem.modified as PartialKeyPath<FileItem> { return "modified" }
            if c.keyPath == \FileItem.created as PartialKeyPath<FileItem> { return "created" }
            if c.keyPath == \FileItem.lastOpened as PartialKeyPath<FileItem> { return "lastOpened" }
            if c.keyPath == \FileItem.added as PartialKeyPath<FileItem> { return "added" }
            if c.keyPath == \FileItem.size as PartialKeyPath<FileItem> { return "size" }
            if c.keyPath == \FileItem.kind as PartialKeyPath<FileItem> { return "kind" }
            if c.keyPath == \FileItem.folder as PartialKeyPath<FileItem> { return "folder" }
            if c.keyPath == \FileItem.tagsText as PartialKeyPath<FileItem> { return "tags" }
            return "name"
        }

        func numberOfRows(in tableView: NSTableView) -> Int { items.count }

        // MARK: Copy / paste files (⌘C, ⌘V) and Return to rename

        func copySelection(cut: Bool = false) {
            let urls = previewURLs
            guard !urls.isEmpty else { return }
            parent.app.activate(parent.pane)
            FileClipboard.shared.write(Set(urls), cut: cut)
        }

        func pasteHere() {
            parent.app.activate(parent.pane)
            FileClipboard.shared.paste(in: parent.pane, app: parent.app)
        }

        func renameSelection() {
            let urls = Set(previewURLs)
            if !urls.isEmpty { parent.app.beginRename(urls) }
        }

        // MARK: Rename in the row, like Finder

        var renaming = false
        var needsReload = false
        private var editingURL: URL?
        private var renameShown = ""

        func beginInlineRename(_ url: URL) {
            guard !renaming, let table, parent.app.renameTarget == url,
                  parent.app.renamePaneID == parent.pane.id, !parent.app.renameUsesSheet,
                  parent.pane === parent.app.active, parent.pane.mode == .list,
                  let row = rowByURL[url],
                  let col = table.tableColumns.firstIndex(where: { $0.identifier.rawValue == "name" }) else { return }
            table.scrollRowToVisible(row)
            guard let cell = table.view(atColumn: col, row: row, makeIfNecessary: true) as? NSTableCellView,
                  let field = cell.textField else { return }
            renaming = true
            editingURL = url
            renameShown = items[row].displayName(showExtension: parent.showExtensions)
            field.isEditable = true
            field.isSelectable = true
            field.isBezeled = true
            field.bezelStyle = .squareBezel
            field.drawsBackground = true
            field.backgroundColor = .textBackgroundColor
            field.textColor = .textColor
            (field.cell as? NSTextFieldCell)?.backgroundStyle = .normal
            field.delegate = self
            field.stringValue = parent.app.renameText
            table.window?.makeFirstResponder(field)
            field.currentEditor()?.selectedRange = NSRange(location: 0, length: parent.app.renameStem.utf16.count)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard renaming, !textView.hasMarkedText(), selector == #selector(NSResponder.cancelOperation(_:)),
                  let editingURL, parent.app.renameTarget == editingURL, parent.app.renamePaneID == parent.pane.id else { return false }
            // Clear the request before resigning: AppKit can report this as ordinary focus loss.
            parent.app.renameTarget = nil
            control.window?.makeFirstResponder(table)
            return true
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard renaming, let field = obj.object as? NSTextField else { return }
            renaming = false
            let cancelled = (obj.userInfo?["NSTextMovement"] as? Int) == NSTextMovement.cancel.rawValue
            let newName = field.stringValue
            field.isEditable = false
            field.isSelectable = false
            field.isBezeled = false
            field.drawsBackground = false
            field.stringValue = renameShown
            if cancelled || (obj.userInfo?["NSTextMovement"] as? Int) == NSTextMovement.return.rawValue {
                table?.window?.makeFirstResponder(table)
            }
            if let editingURL, parent.app.renameTarget == editingURL, parent.app.renamePaneID == parent.pane.id {
                if cancelled {
                    parent.app.renameTarget = nil
                } else {
                    parent.app.renameText = newName
                    parent.app.commitRename()
                }
            }
            editingURL = nil
            if needsReload {
                needsReload = false
                DispatchQueue.main.async { [weak self] in self?.table?.reloadData() }
            }
        }

        // MARK: Quick Look (space bar)

        private var previewURLs: [URL] {
            guard let table else { return [] }
            return table.selectedRowIndexes.compactMap { $0 < items.count ? items[$0].url : nil }
        }

        /// Lets files be dragged out of the list (Drop Stack, Finder, other apps).
        func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
            guard row < items.count, !parent.pane.containsAppRoot, !CloudPaths.current.isAppRoot(items[row].url) else { return nil }
            return items[row].url as NSURL
        }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard let col = tableColumn, row < items.count else { return nil }
            let item = items[row]
            let s = parent.scale
            let font = NSFont.systemFont(ofSize: UIScale.listFont(s))
            let id = col.identifier

            if id.rawValue == "tags" {
                let cell = NSTableCellView()
                guard !item.tags.isEmpty else { return cell }
                let badges = TagBadgesView(names: item.tags, scale: s)
                badges.translatesAutoresizingMaskIntoConstraints = false
                cell.addSubview(badges)
                cell.toolTip = badges.toolTip
                NSLayoutConstraint.activate([
                    badges.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                    badges.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                    badges.topAnchor.constraint(equalTo: cell.topAnchor),
                    badges.bottomAnchor.constraint(equalTo: cell.bottomAnchor),
                ])
                return cell
            }

            // Metadata columns have fixed layouts. Reuse their labels and
            // constraints; names and tag badges have row-specific subviews.
            let reused = id.rawValue == "name" ? nil : tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView
            let cell = reused ?? NSTableCellView()
            let text = cell.textField ?? NSTextField(labelWithString: "")
            text.font = font
            if cell.textField == nil {
                text.lineBreakMode = .byTruncatingTail
                text.translatesAutoresizingMaskIntoConstraints = false
                cell.addSubview(text)
                cell.textField = text
                if id.rawValue != "name" {
                    cell.identifier = id
                    pin(text, in: cell)
                }
            }

            switch id.rawValue {
            case "name":
                let icon = FileThumbnailView()
                icon.configure(item, side: parent.iconSide, previews: parent.previews)
                icon.translatesAutoresizingMaskIntoConstraints = false
                cell.addSubview(icon)
                cell.imageView = icon
                text.stringValue = item.displayName(showExtension: parent.showExtensions)
                text.lineBreakMode = .byTruncatingMiddle
                text.toolTip = item.name
                text.setAccessibilityLabel(text.stringValue)
                // AppKit already insets the first cell. Indent only the disclosure and its children.
                var iconLeading: CGFloat = 0
                if parent.pane.treeActive {
                    let x0 = CGFloat(parent.pane.level(of: item.url)) * 18 * s
                    iconLeading = x0 + 16 * s + 2
                    if item.expandable {
                        let open = parent.pane.expanded.contains(item.url)
                        let arrow = NSButton()
                        arrow.isBordered = false
                        arrow.imagePosition = .imageOnly
                        arrow.image = NSImage(systemSymbolName: open ? "chevron.down" : "chevron.right", accessibilityDescription: nil)?
                            .withSymbolConfiguration(.init(pointSize: 9 * s, weight: .semibold))
                        arrow.contentTintColor = .secondaryLabelColor
                        arrow.toolTip = open ? L10n.tr("Collapse folder (Left Arrow)") : L10n.tr("Expand folder (Right Arrow)")
                        arrow.setAccessibilityLabel((open ? L10n.tr("Collapse ") : L10n.tr("Expand ")) + item.name)
                        arrow.setAccessibilityValue(open ? L10n.tr("Expanded") : L10n.tr("Collapsed"))
                        arrow.focusRingType = .none
                        arrow.target = self
                        arrow.action = #selector(arrowClicked(_:))
                        arrow.translatesAutoresizingMaskIntoConstraints = false
                        cell.addSubview(arrow)
                        NSLayoutConstraint.activate([
                            arrow.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: x0),
                            arrow.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                            arrow.widthAnchor.constraint(equalToConstant: 16 * s),
                            arrow.heightAnchor.constraint(equalToConstant: 16 * s),
                        ])
                        if parent.pane.loadingFolders.contains(item.url) {
                            arrow.image = nil
                            let spinner = NSProgressIndicator()
                            spinner.style = .spinning
                            spinner.controlSize = .small
                            spinner.translatesAutoresizingMaskIntoConstraints = false
                            cell.addSubview(spinner)
                            NSLayoutConstraint.activate([
                                spinner.centerXAnchor.constraint(equalTo: arrow.centerXAnchor),
                                spinner.centerYAnchor.constraint(equalTo: arrow.centerYAnchor),
                                spinner.widthAnchor.constraint(equalToConstant: 12),
                                spinner.heightAnchor.constraint(equalToConstant: 12),
                            ])
                            spinner.startAnimation(nil)
                        }
                    }
                }
                var trailing = cell.trailingAnchor
                if parent.columnLayout.showsInlineTags, !item.tags.isEmpty {
                    let badges = TagBadgesView(names: item.tags, scale: s)
                    badges.translatesAutoresizingMaskIntoConstraints = false
                    cell.addSubview(badges)
                    let width = badges.badges.allSatisfy { $0.isDot } && item.tags.count == 1 ? 10 : 76
                    let preferred = badges.widthAnchor.constraint(equalToConstant: CGFloat(width) * s)
                    preferred.priority = .defaultHigh
                    NSLayoutConstraint.activate([
                        badges.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
                        badges.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                        badges.heightAnchor.constraint(equalTo: cell.heightAnchor),
                        badges.widthAnchor.constraint(lessThanOrEqualTo: cell.widthAnchor, multiplier: 0.32),
                        preferred,
                    ])
                    trailing = badges.leadingAnchor
                    cell.toolTip = badges.toolTip
                }
                NSLayoutConstraint.activate([
                    icon.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: iconLeading),
                    icon.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                    icon.widthAnchor.constraint(equalToConstant: parent.iconSide),
                    icon.heightAnchor.constraint(equalToConstant: parent.iconSide),
                    text.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
                    text.trailingAnchor.constraint(equalTo: trailing, constant: -4),
                    text.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                ])
            case "size":
                if item.isDirectory && !item.sizeCalculated {
                    text.stringValue = !item.isApplicationBundle && UserDefaults.standard.bool(forKey: "calculateFolderSizes") ? "…" : "—"
                } else {
                    text.stringValue = FilePresentation.size(item.size)
                }
                text.textColor = .secondaryLabelColor
                text.alignment = .right
            case "folder":
                text.stringValue = item.folder
                text.textColor = .secondaryLabelColor
                text.lineBreakMode = .byTruncatingHead
            case "modified", "created", "lastOpened", "added":
                let d = id.rawValue == "modified" ? item.modified : id.rawValue == "created" ? item.created
                    : id.rawValue == "added" ? item.added : item.lastOpened
                text.stringValue = FilePresentation.date(d)
                text.textColor = .secondaryLabelColor
            default:
                text.stringValue = item.kind
                text.textColor = .secondaryLabelColor
            }
            return cell
        }

        private func pin(_ text: NSTextField, in cell: NSView) {
            NSLayoutConstraint.activate([
                text.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                text.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
                text.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            table?.updateRowEdges()
            guard !syncing, let table else { return }
            let urls = Set(table.selectedRowIndexes.compactMap { items.indices.contains($0) ? items[$0].url : nil })
            parent.pane.selection = urls
            parent.app.activate(parent.pane)
            parent.app.refreshQuickLook()
        }

        /// The column the list is sorted by keeps full contrast, the others are dimmed.
        func styleHeaders() {
            guard let table else { return }
            let active = table.sortDescriptors.first?.key
            for col in table.tableColumns {
                col.headerCell.textColor = col.identifier.rawValue == active ? .labelColor : NSColor.labelColor.withAlphaComponent(0.45)
            }
            table.headerView?.needsDisplay = true
        }

        func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
            styleHeaders()
            guard !syncing, let d = tableView.sortDescriptors.first, let key = d.key else { return }
            let order: SortOrder = d.ascending ? .forward : .reverse
            let comparator: KeyPathComparator<FileItem>
            switch key {
            case "modified": comparator = KeyPathComparator(\FileItem.modified, order: order)
            case "created": comparator = KeyPathComparator(\FileItem.created, order: order)
            case "lastOpened": comparator = KeyPathComparator(\FileItem.lastOpened, order: order)
            case "added": comparator = KeyPathComparator(\FileItem.added, order: order)
            case "size": comparator = KeyPathComparator(\FileItem.size, order: order)
            case "kind": comparator = KeyPathComparator(\FileItem.kind, comparator: .localizedStandard, order: order)
            case "folder": comparator = KeyPathComparator(\FileItem.folder, comparator: .localizedStandard, order: order)
            case "tags": comparator = KeyPathComparator(\FileItem.tagsText, comparator: .localizedStandard, order: order)
            default: comparator = KeyPathComparator(\FileItem.name, comparator: .localizedStandard, order: order)
            }
            if parent.pane.isRecents { parent.pane.recentsSort = [comparator] }
            else { parent.pane.sortOrder = [comparator] }
        }

        // MARK: File drops

        private let fileDrop = FileDropSession()
        func endDrop() { fileDrop.clear(parent.pane) }

        private func rowTarget(row: Int, operation: NSTableView.DropOperation) -> FileDropTarget? {
            guard operation == .on, items.indices.contains(row) else { return nil }
            return FileDropTarget(items[row])
        }

        func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
                       proposedDropOperation op: NSTableView.DropOperation) -> NSDragOperation {
            let hit = rowTarget(row: row, operation: op)
            if hit == nil { tableView.setDropRow(-1, dropOperation: .on) }
            guard let target = hit ?? parent.pane.displayedDirectory.map(FileDropTarget.folder) else {
                fileDrop.preview(nil, operation: [], in: parent.pane, spring: false)
                return []
            }
            let operation = fileDrop.resolve(board: info.draggingPasteboard, target: target,
                                             allowed: info.draggingSourceOperationMask, flags: NSEvent.modifierFlags).operation
            // NSTableView autoscrolls natively. Never spring open rows passing under the cursor.
            let point = tableView.convert(info.draggingLocation, from: nil)
            let visible = tableView.visibleRect
            let inside = (visible.minY <= 0 || point.y > visible.minY + 20)
                && (visible.maxY >= tableView.bounds.maxY || point.y < visible.maxY - 20)
            fileDrop.preview(target, operation: operation, in: parent.pane, spring: hit != nil && inside)
            return operation
        }

        func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
                       dropOperation op: NSTableView.DropOperation) -> Bool {
            defer { endDrop() }
            guard let target = rowTarget(row: row, operation: op) ?? parent.pane.displayedDirectory.map(FileDropTarget.folder) else { return false }
            let drop = fileDrop.resolve(board: info.draggingPasteboard, target: target,
                                        allowed: info.draggingSourceOperationMask, flags: NSEvent.modifierFlags, recheck: true)
            guard !drop.operation.isEmpty else { return false }
            target.perform(drop.urls, operation: drop.operation, sourceAllowsMove: info.draggingSourceOperationMask.contains(.move), app: parent.app, pane: parent.pane)
            return true
        }

        enum BlockChange {
            case inserted(Range<Int>)
            case removed(Range<Int>)
        }

        /// Finds out whether the new list is the old one with one block of rows added or taken away.
        /// The block always sits right below its folder, so it never starts at the first row.
        static func blockChange(from old: [FileItem], to new: [FileItem]) -> BlockChange? {
            guard old.count != new.count else { return nil }
            let grew = old.count < new.count
            let small = grew ? old : new
            let big = grew ? new : old
            let n = big.count - small.count
            var i = 0
            while i < small.count, small[i] == big[i] { i += 1 }
            guard i > 0, small[i...] == big[(i + n)...] else { return nil }
            return grew ? .inserted(i..<(i + n)) : .removed(i..<(i + n))
        }

        func animate(_ change: BlockChange) {
            guard let table else { return }
            let folderRow: Int
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                table.beginUpdates()
                switch change {
                case .inserted(let r):
                    table.insertRows(at: IndexSet(integersIn: r), withAnimation: [.effectFade, .slideDown])
                case .removed(let r):
                    table.removeRows(at: IndexSet(integersIn: r), withAnimation: [.effectFade, .slideUp])
                }
                table.endUpdates()
            }
            switch change {
            case .inserted(let r), .removed(let r): folderRow = r.lowerBound - 1
            }
            // Reload only the disclosure row after the insertion or removal.
            table.reloadData(forRowIndexes: IndexSet(integer: folderRow), columnIndexes: IndexSet(integersIn: 0..<table.numberOfColumns))
            if let arrow = table.view(atColumn: 0, row: folderRow, makeIfNecessary: false)?
                .subviews.compactMap({ $0 as? NSButton }).first {
                arrow.wantsLayer = true
                let fade = CATransition()
                fade.type = .fade
                fade.duration = 0.12
                arrow.layer?.add(fade, forKey: "disclosure")
            }
        }

        @objc func arrowClicked(_ sender: NSButton) {
            guard let table else { return }
            let row = table.row(for: sender)
            guard row >= 0, row < items.count else { return }
            parent.pane.toggleExpanded(items[row].url)
            parent.app.activate(parent.pane)
        }

        /// Right arrow: opens the selected folder in place.
        func expandSelected() -> Bool {
            guard parent.pane.treeActive, let table, table.selectedRowIndexes.count == 1,
                  table.selectedRow < items.count else { return false }
            let item = items[table.selectedRow]
            guard item.expandable else { return false }
            if parent.pane.expanded.contains(item.url) {
                let next = table.selectedRow + 1
                if next < items.count, items[next].url.deletingLastPathComponent() == item.url {
                    parent.pane.selection = [items[next].url]
                }
                return true
            }
            parent.pane.expand(item.url)
            return true
        }

        /// Left arrow: closes the selected folder, or selects the folder that holds the selected item.
        func collapseSelected() -> Bool {
            guard parent.pane.treeActive, let table, table.selectedRowIndexes.count == 1,
                  table.selectedRow < items.count else { return false }
            let item = items[table.selectedRow]
            if item.expandable, parent.pane.expanded.contains(item.url) {
                parent.pane.collapse(item.url)
                return true
            }
            guard parent.pane.level(of: item.url) > 0 else { return false }
            parent.pane.selection = [item.url.deletingLastPathComponent()]
            return true
        }

        @objc func doubleClicked() {
            lastClickRow = -1
            guard let table, table.clickedRow >= 0, table.clickedRow < items.count else { return }
            parent.app.openItems([items[table.clickedRow].url], in: parent.pane)
        }

        // A slow second click on the name of an already selected item starts renaming, as in Finder.
        private var lastClickRow = -1
        private var lastClickTime: TimeInterval = 0

        @objc func clicked() {
            guard let table else { return }
            let row = table.clickedRow, col = table.clickedColumn
            let mods = NSEvent.modifierFlags.intersection([.command, .shift, .option, .control])
            guard row >= 0, row < items.count, col >= 0, mods.isEmpty,
                  table.tableColumns[col].identifier.rawValue == "name",
                  table.selectedRowIndexes.count == 1 else { lastClickRow = -1; return }
            let now = ProcessInfo.processInfo.systemUptime
            let gap = now - lastClickTime
            if row == lastClickRow, gap > NSEvent.doubleClickInterval, gap < 2.0 {
                lastClickRow = -1
                parent.app.beginRename([items[row].url])
            } else {
                lastClickRow = row
                lastClickTime = now
            }
        }

        // MARK: Context menu

        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            guard let table else { return }
            if menu === headerMenu {
                let visible = visibleColumns
                for col in Self.optionalColumns {
                    let mi = NSMenuItem(title: L10n.key(col.title), action: #selector(toggleColumn(_:)), keyEquivalent: "")
                    mi.target = self
                    mi.representedObject = col.id
                    mi.state = visible.contains(col.id) ? .on : .off
                    menu.addItem(mi)
                }
                return
            }
            populateContextMenu(menu, row: table.clickedRow)
        }

        func populateContextMenu(_ menu: NSMenu, row: Int) {
            guard let table else { return }
            if items.indices.contains(row), !table.selectedRowIndexes.contains(row) {
                table.selectRowIndexes([row], byExtendingSelection: false)
            } else if row < 0 {
                table.deselectAll(nil)
            }
            let chosen = table.selectedRowIndexes.compactMap { items.indices.contains($0) ? items[$0] : nil }
            FileItemMenu(pane: parent.pane, app: parent.app).populate(menu, chosen: chosen)
        }

        var selectedURLs: [URL] {
            guard let table else { return [] }
            return table.selectedRowIndexes.compactMap { items.indices.contains($0) ? items[$0].url : nil }
        }

        @objc private func toggleColumn(_ sender: NSMenuItem) {
            guard let id = sender.representedObject as? String else { return }
            editLayout { layout in
                if !layout.visible.insert(id).inserted { layout.visible.remove(id) }
            }
        }

    }
}


/// Table that handles the space bar as Quick Look, like Finder.
final class QLTableView: NSTableView {
    weak var qlSource: FileTableView.Coordinator?
    private let edges = OverflowRowEdges()

    @objc func updateRowEdges() {
        guard let clip = enclosingScrollView?.contentView, bounds.width > clip.bounds.width,
              clip.bounds.width > 0 else {
            if edges.superview != nil { edges.removeFromSuperview() }
            return
        }
        if edges.superview !== clip { clip.addSubview(edges) }
        edges.frame = clip.bounds
        edges.bounds = clip.bounds
        edges.needsDisplay = true
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        super.draggingExited(sender)
        qlSource?.endDrop()
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        // draggingEnded is optional; NSTableView implements draggingExited but not this callback.
        qlSource?.endDrop()
    }

    @objc func copy(_ sender: Any?) { qlSource?.copySelection() }
    @objc func cut(_ sender: Any?) { qlSource?.copySelection(cut: true) }
    @objc func paste(_ sender: Any?) { qlSource?.pasteHere() }

    // Lets the Services submenu of the context menu act on the selected files.
    override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Any? {
        if returnType == nil, selectedRow >= 0, let t = sendType,
           [NSPasteboard.PasteboardType.fileURL, .URL, .string, NSPasteboard.PasteboardType("NSFilenamesPboardType")].contains(t) {
            return self
        }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    @objc func writeSelection(to pboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        let urls = qlSource?.selectedURLs ?? []
        guard !urls.isEmpty else { return false }
        pboard.clearContents()
        return pboard.writeObjects(urls.map { $0 as NSURL })
    }

    override func keyDown(with event: NSEvent) {
        if let source = qlSource { source.parent.app.activate(source.parent.pane) }
        if event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty {
            if event.keyCode == 124, qlSource?.expandSelected() == true { return }
            if event.keyCode == 123, qlSource?.collapseSelected() == true { return }
        }
        if event.keyCode == 36, event.modifierFlags.intersection([.command, .option, .control]).isEmpty {
            qlSource?.renameSelection()
            return
        }
        if event.charactersIgnoringModifiers == " ", event.modifierFlags.intersection([.command, .option, .control]).isEmpty {
            guard !event.isARepeat else { return }
            if let source = qlSource {
                source.parent.app.quickLook(Set(source.selectedURLs), toggle: true)
            }
            return
        }
        super.keyDown(with: event)
    }
}

/// AppKit squares off inset rows when the document scrolls sideways. Keep the
/// native selection and stripe colors, trimming just the visible ends below the header.
private final class OverflowRowEdges: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let table = (superview as? NSClipView)?.documentView as? NSTableView else { return }
        let first = table.numberOfRows > 0 ? table.rect(ofRow: 0) : .zero
        let origin = first.isEmpty ? 5 : first.minY
        let height = first.isEmpty ? table.rowHeight : first.height
        let inset = table.rect(ofColumn: 0).minX
        guard height > 0, bounds.width > inset * 2 else { return }

        let selected = table.selectedRowIndexes
        let end = Int(ceil((bounds.maxY - origin) / height))
        var row = max(0, Int(floor((bounds.minY - origin) / height)) - 1)
        let margins = NSBezierPath()
        margins.windingRule = .evenOdd
        while row < end {
            let start = row
            row += 1
            if selected.contains(start) {
                // Round the outside of a continuous selection, including runs crossing the viewport.
                while row <= end && selected.contains(row) { row += 1 }
            }
            let band = NSRect(x: bounds.minX, y: origin + CGFloat(start) * height,
                              width: bounds.width, height: CGFloat(row - start) * height)
            margins.appendRect(band)
            margins.append(NSBezierPath(roundedRect: band.insetBy(dx: inset, dy: 0), xRadius: 8, yRadius: 8))
        }
        table.backgroundColor.setFill()
        margins.fill()
    }
}


/// Column header where a quick second click sorts again. AppKit counts it as a double-click and skips the sort.
final class SortHeaderView: NSTableHeaderView {
    override func mouseDown(with event: NSEvent) {
        guard event.clickCount > 1, let table = tableView else { super.mouseDown(with: event); return }
        let point = convert(event.locationInWindow, from: nil)
        let index = column(at: point)
        guard index >= 0, index < table.tableColumns.count,
              let proto = table.tableColumns[index].sortDescriptorPrototype else { super.mouseDown(with: event); return }
        // Near a column edge a double-click auto-sizes the column; leave that to AppKit.
        let rect = headerRect(ofColumn: index)
        if point.x < rect.minX + 5 || point.x > rect.maxX - 5 { super.mouseDown(with: event); return }
        let current = table.sortDescriptors.first
        let ascending = current?.key == proto.key ? !(current?.ascending ?? true) : proto.ascending
        table.sortDescriptors = [NSSortDescriptor(key: proto.key, ascending: ascending)]
    }
}
