import AppKit

/// All file views use the same native menu and capture the same
/// concrete selection. The menu items retain their actions, not the view.
struct FileItemMenu {
    let pane: PaneModel
    let app: AppModel
    var clipboard: FileClipboard = .shared

    func menu(for clicked: FileItem?) -> NSMenu {
        let menu = NSMenu()
        let chosen: [FileItem]
        if let clicked {
            if !pane.selection.contains(clicked.url) { pane.selection = [clicked.url] }
            chosen = pane.selection.count == 1 ? [clicked] : pane.sortedItems.filter { pane.selection.contains($0.url) }
        } else {
            pane.selection.removeAll()
            chosen = []
        }
        populate(menu, chosen: chosen)
        return menu
    }

    func populate(_ menu: NSMenu, chosen: [FileItem]) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        defer { FileMenuImages.show(in: menu) }
        app.activate(pane)
        let canCreate = pane.creationDirectory != nil
        if chosen.isEmpty {
            if canCreate {
                menu.addItem(item(.folder) { app.newFolder(in: pane) })
                let file = heading(.file)
                let types = NSMenu()
                for kind in NewFileKind.allCases {
                    types.addItem(item(kind.title) { app.newFile(kind, in: pane) })
                }
                file.submenu = types
                menu.addItem(file)
                menu.addItem(item(.project) { app.projectDialog = true })
                menu.addItem(.separator())
                let paste = item(.paste) { clipboard.paste(in: pane, app: app) }
                paste.isEnabled = clipboard.canPaste
                menu.addItem(paste)
            }
            menu.addItem(undoFileItem(app))
            menu.addItem(.separator())
            let select = item(.selectAll) { pane.selection = Set(pane.sortedItems.map(\.url)) }
            select.isEnabled = !pane.sortedItems.isEmpty
            menu.addItem(select)
            menu.addItem(item(.refresh) { pane.refreshListing() })
            menu.addItem(.separator())
            for axis in PaneSplitAxis.allCases {
                let split = item(axis.menuCommand) { app.splitPane(pane, axis: axis) }
                split.isEnabled = app.canSplitPane
                split.toolTip = app.canSplitPane ? nil : L10n.tr("Up to 16 panes per window")
                menu.addItem(split)
            }
            return
        }
        let urls = Set(chosen.map(\.url))
        if urls.count == 1, let url = urls.first, chosen.first?.expandable == true {
            menu.addItem(item(.openTab) { app.activeGroup.newTab(at: url) })
            menu.addItem(item(.openWindow) { app.openWindow?(url) })
            menu.addItem(.separator())
        }
        menu.addItem(item(.open) { app.openItems(urls, in: pane) })
        if urls.contains(where: CloudPaths.current.isAppRoot) {
            menu.addItem(.separator())
            menu.addItem(item(.copyPath) { app.copyPath(urls) })
            menu.addItem(item(.info) { app.getInfo(urls) })
            menu.addItem(item(.finder) { NSWorkspace.shared.activateFileViewerSelecting(Array(urls)) })
            if urls.count == 1 { menu.addItem(item(.favorite) { app.favorites.insert(Array(urls), before: nil) }) }
            return
        }
        if urls.count == 1, let url = urls.first, chosen.first?.canShowPackageContents == true {
            menu.addItem(item(.package) {
                app.activate(pane)
                pane.showPackageContents(url)
            })
        }
        menu.addItem(item(.preview) { app.quickLook(urls) })
        let apps = app.openApps(for: urls)
        do {
            let with = heading(.openWith)
            let sub = NSMenu()
            for appURL in apps {
                let mi = item(FileManager.default.displayName(atPath: appURL.path)) {
                    app.open(urls, with: appURL)
                }
                let icon = NSWorkspace.shared.icon(forFile: appURL.path)
                icon.size = NSSize(width: 16, height: 16)
                mi.image = icon
                sub.addItem(mi)
            }
            if !apps.isEmpty { sub.addItem(.separator()) }
            sub.addItem(item(.other) { app.chooseApplication(for: urls) })
            with.submenu = sub
            menu.addItem(with)
        }
        menu.addItem(.separator())
        menu.addItem(item(.cut) { clipboard.write(urls, cut: true) })
        menu.addItem(item(.copy) { clipboard.write(urls) })
        let paste = item(.paste) { clipboard.paste(in: pane, app: app) }
        paste.isEnabled = canCreate && clipboard.canPaste
        menu.addItem(paste)
        menu.addItem(undoFileItem(app))
        menu.addItem(.separator())
        menu.addItem(item(.rename) { app.beginRename(urls) })
        let more = NSMenu()
        more.autoenablesItems = false
        let destinations = app.otherPaneDestinations(from: pane, forTransfer: true)
        if !destinations.isEmpty {
            for move in [false, true] {
                let command: FileMenuCommand = move ? .movePane : .copyPane
                let target = destinations.count == 1 ? destinations.first?.directory : nil
                let title = target.map { url in
                    let name = CloudLocation.title(for: url)
                    return move ? L10n.tr("Move to “\(name)”") : L10n.tr("Copy to “\(name)”")
                }
                let transfer = item(command, title: title) {
                    app.transfer(urls, move: move, matching: destinations)
                }
                transfer.toolTip = target?.path
                menu.addItem(transfer)
            }
        }
        // Use these same two slots for a folder chooser when no other pane
        // can accept a transfer. Keep it available in More otherwise.
        let chooser = destinations.isEmpty ? menu : more
        chooser.addItem(item(.copyTo) { app.chooseFolderAndTransfer(urls, move: false) })
        chooser.addItem(item(.moveTo) { app.chooseFolderAndTransfer(urls, move: true) })
        more.addItem(item(.duplicate) { app.duplicate(urls) })
        menu.addItem(.separator())
        menu.addItem(tagsItem(urls, chosen: chosen))
        menu.addItem(.separator())
        for action in ArchiveMenuAction.available(for: urls) {
            let entry: NSMenuItem
            switch action {
            case .compress:
                entry = heading(action.menuCommand)
                let formats = NSMenu()
                for format in ArchiveOutputFormat.allCases {
                    formats.addItem(item(format.rawValue) { app.compress(urls, as: format) })
                }
                entry.submenu = formats
            case .encrypt, .decrypt:
                entry = item(action.menuCommand) {
                        app.encryptionDialog(urls, in: pane, decrypt: action == .decrypt)
                }
            case .manage:
                entry = item(action.menuCommand) { app.managedArchive = urls.first }
            case .extract:
                entry = heading(action.menuCommand)
                let destinations = NSMenu()
                for choice in ArchiveExtractionChoice.allCases {
                    let option = item(choice.title) { app.decompress(urls, choice: choice) }
                    option.image = NSImage(systemSymbolName: choice.symbol, accessibilityDescription: nil)
                    destinations.addItem(option)
                }
                entry.submenu = destinations
            }
            entry.toolTip = action.help
            (action == .encrypt ? more : menu).addItem(entry)
        }
        if urls.count == 1, let only = urls.first, chosen.first?.expandable == true {
            more.addItem(item(.archiveProject) { app.archiveFolder = only })
        }
        if chosen.allSatisfy({ !$0.isDirectory && FileTools.isImage($0.url) }) {
            menu.addItem(.separator())
            let formats = ImageOutputFormat.choices(for: urls)
            if !formats.isEmpty {
                let convert = heading(.convert)
                let submenu = NSMenu()
                for format in formats {
                    submenu.addItem(item(format.rawValue) { app.convertImages(urls, to: format) })
                }
                convert.submenu = submenu
                menu.addItem(convert)
            }
            if let url = ImageCrop.target(urls) {
                menu.addItem(item(.crop) { app.cropURL = url })
            }
            more.addItem(.separator())
            more.addItem(item(.optimize) { app.optimizeImages(urls) })
            more.addItem(item(.strip) { app.stripMetadata(urls) })
        }
        menu.addItem(.separator())
        menu.addItem(item(.copyPath) { app.copyPath(urls) })
        more.addItem(.separator())
        more.addItem(item(.touch) { app.touch(urls) })
        menu.addItem(item(.info) { app.getInfo(urls) })
        let shareItems = urls.sorted { $0.path < $1.path }
        let shareMenu = NSMenu()
        for name in [NSSharingService.Name.sendViaAirDrop, .composeEmail, .composeMessage] {
            guard let service = NSSharingService(named: name), service.canPerform(withItems: shareItems) else { continue }
            let mi = item(name == .sendViaAirDrop ? L10n.tr("AirDrop") : service.menuItemTitle) {
                if name == .sendViaAirDrop { app.airDrop.send(shareItems) }
                else { service.perform(withItems: shareItems) }
            }
            let img = service.image.copy() as? NSImage
            img?.size = NSSize(width: 16, height: 16)
            mi.image = img
            shareMenu.addItem(mi)
        }
        if shareMenu.items.isEmpty == false {
            let shareItem = heading(.share)
            shareItem.submenu = shareMenu
            menu.addItem(shareItem)
        }
        more.addItem(item(.finder) { NSWorkspace.shared.activateFileViewerSelecting(Array(urls)) })
        more.addItem(item(.terminal) { app.openTerminal(for: urls) })
        let folders = chosen.filter(\.isDirectory).map(\.url)
        if !folders.isEmpty {
            menu.addItem(.separator())
            menu.addItem(item(.favorite) {
                app.favorites.insert(Array(folders), before: nil)
            })
        }
        if pane.isRecents || pane.searchActive || pane.tagFilter != nil, urls.count == 1, let url = urls.first {
            menu.addItem(.separator())
            menu.addItem(item(.showFolder) {
                pane.navigateSelecting(url)
            })
        }
        let additional = heading(.more)
        additional.submenu = more
        menu.addItem(additional)
        menu.addItem(.separator())
        if urls.allSatisfy({ TrashLocation.contains($0) }) {
            menu.addItem(item(.deleteNow) { app.deleteImmediately(urls) })
        } else {
            let trash = item(.trash) { app.trash(urls, from: pane) }
            trash.isEnabled = !urls.contains(where: TrashLocation.contains)
            menu.addItem(trash)
        }
    }

    private func tagsItem(_ urls: Set<URL>, chosen: [FileItem]) -> NSMenuItem {
        let store = TagStore.shared
        let top = heading(.tags)
        let sub = NSMenu()
        for tag in store.sidebar {
            let n = chosen.filter { f in f.tags.contains { store.matches($0, tag.name) } }.count
            let mi = item(tag.name) { app.toggleTag(tag.name, on: urls) }
            mi.state = n == 0 ? .off : (n == chosen.count ? .on : .mixed)
            mi.attributedTitle = FinderTags.menuTitle(tag.name, color: tag.color)
            sub.addItem(mi)
        }
        sub.addItem(.separator())
        sub.addItem(item(.newTag) { app.newTag(for: urls) })
        if chosen.contains(where: { !$0.tags.isEmpty }) {
            sub.addItem(item(.removeTags) { app.removeAllTags(urls) })
        }
        top.submenu = sub
        return top
    }

    private func undoFileItem(_ app: AppModel) -> NSMenuItem {
        let id = app.undoSteps.last?.id
        let entry = item(.undo, title: app.undoTitle) { app.undoFileOperation(ifCurrent: id) }
        entry.isEnabled = app.canUndoFileOperation
        return entry
    }

    private func heading(_ command: FileMenuCommand) -> NSMenuItem {
        let heading = NSMenuItem(title: command.title, action: nil, keyEquivalent: "")
        command.decorate(heading)
        return heading
    }

    private func item(_ command: FileMenuCommand, title: String? = nil, _ action: @escaping () -> Void) -> NSMenuItem {
        let entry = item(title ?? command.title, action)
        command.decorate(entry)
        return entry
    }

    private func item(_ title: String, _ action: @escaping () -> Void) -> NSMenuItem {
        let box = ActionBox {
            app.activate(pane)
            action()
        }
        let mi = NSMenuItem(title: title, action: #selector(ActionBox.run), keyEquivalent: "")
        mi.target = box
        mi.representedObject = box
        return mi
    }

    private final class ActionBox: NSObject {
        let action: () -> Void
        init(_ action: @escaping () -> Void) { self.action = action }
        @objc func run() { action() }
    }
}
