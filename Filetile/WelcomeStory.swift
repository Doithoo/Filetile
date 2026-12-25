import SwiftUI

enum WelcomePage: Int, CaseIterable {
    case welcome, panes, copy, stack, preview, rename, search

    var title: String {
        switch self {
        case .welcome: L10n.tr("Welcome to Filetile")
        case .panes: L10n.tr("Open two folders side by side")
        case .copy: L10n.tr("Copy a photo, keep the original")
        case .stack: L10n.tr("Collect first, copy together")
        case .preview: L10n.tr("Take a closer look")
        case .rename: L10n.tr("Number a whole set of photos")
        case .search: L10n.tr("Find your folder again")
        }
    }

    var subtitle: String {
        switch self {
        case .welcome:
            L10n.tr("See how to organize a few travel photos in six short demos. Everything here uses sample files.")
        case .panes:
            L10n.tr("Right-click empty space and choose “\(FileMenuCommand.vertical.title)”. In the new pane, double-click the Travel folder.")
        case .copy:
            L10n.tr("Hold ⌥ Option while dragging Lake.jpg into Travel. Release the mouse before letting go of ⌥ to keep both copies.")
        case .stack:
            L10n.tr("Drag a photo from each folder to Drop Stack. Select both there, then hold ⌥ and drag them into Travel.")
        case .preview:
            L10n.tr("Select Lake.jpg and press the Space bar to preview it. Press Space again to close the preview.")
        case .rename:
            L10n.tr("Select the photos and right-click to choose “\(FileMenuCommand.rename.title)”. Set Name to Trip-[C], check the preview, then click Rename.")
        case .search:
            L10n.tr("Press ⌘F to search this Mac. Type “\(TourFrame.travel)” and press Return to open the selected folder.")
        }
    }
}

/// Each beat pairs the instruction with the workspace it describes. The player
/// uses these same snapshots for animation, manual stepping and replay.
struct TourFrame {
    enum Layout { case overview, downloads, twins, paired, pictures, album }
    enum Overlay: Equatable {
        case menu(FileMenuCommand, highlighted: Bool)
        case preview
        case rename(edited: Bool, confirming: Bool)
        case search(String)
    }
    enum Target: Equatable {
        case blank, split, folder, source(Int), destination, stack, collected(Int)
        case pictures, rename, confirm
    }
    static let travel = L10n.tr("Travel")
    static let photos = ["Coast.jpg", "Lake.jpg", "Peak.jpg"]
    static let downloads = [travel, photos[0], photos[1]]
    static let pictures = [photos[2]]
    static let renamed = (1...photos.count).map { "Trip-\($0).jpg" }

    var layout: Layout = .downloads
    var album: [String] = []
    var collected: [String] = []
    var selected: [String] = []
    var stackSelection = 0
    var overlay: Overlay?
    var pointer: Target?
    var drag: [String] = []
    var key = ""
    var instruction = ""
    var milliseconds = 1200
    var motion = 0.32

    var source: [String] {
        switch layout {
        case .album: album
        case .pictures: Self.pictures
        default: Self.downloads
        }
    }

    static func story(_ page: WelcomePage) -> [Self] {
        var scene = Self()
        var frames: [Self] = []
        func show(_ text: String, key: String = "", at pointer: Target? = nil,
                  for ms: Int = 1200, motion: Double = 0.32) {
            scene.instruction = text
            scene.key = key
            scene.pointer = pointer
            scene.milliseconds = ms
            scene.motion = motion
            frames.append(scene)
        }
        let coast = photos[0], lake = photos[1], peak = photos[2]
        switch page {
        case .welcome:
            scene.layout = .overview
            show("")
        case .panes:
            show(L10n.tr("Right-click below the files"), at: .blank)
            scene.overlay = .menu(.vertical, highlighted: false)
            show(L10n.tr("Open the shortcut menu"), at: .blank, for: 850)
            scene.overlay = .menu(.vertical, highlighted: true)
            show(FileMenuCommand.vertical.title, at: .split, for: 1450, motion: 0.55)
            scene.overlay = nil
            scene.layout = .twins
            show(L10n.tr("Both panes show Downloads"), at: .split, for: 1400, motion: 0.48)
            scene.selected = [travel]
            show(L10n.tr("Double-click Travel on the right"), at: .folder, for: 1450, motion: 0.55)
            scene.layout = .paired
            scene.selected = []
            show(L10n.tr("Downloads on the left, Travel on the right"))
        case .copy:
            scene.layout = .paired
            scene.selected = [lake]
            show(L10n.tr("Select Lake.jpg"), at: .source(2))
            scene.drag = [lake]
            show(L10n.tr("Hold Option and start dragging"), key: "⌥", at: .source(2))
            show(L10n.tr("Drag into the right pane"), key: "⌥", at: .destination, for: 1650, motion: 1.05)
            scene.drag = []
            scene.album = [lake]
            show(L10n.tr("Release the mouse"), key: "⌥", at: .destination, for: 950)
            show(L10n.tr("Lake.jpg is in both folders"))
        case .stack:
            scene.layout = .paired
            scene.album = [lake]
            for file in [coast, peak] {
                if file == peak {
                    scene.selected = []
                    show(L10n.tr("Click Pictures in the sidebar"), at: .pictures)
                    scene.layout = .pictures
                    show(L10n.tr("Pictures opens on the left"), at: .pictures, for: 1000)
                }
                guard let index = scene.source.firstIndex(of: file) else { continue }
                scene.selected = [file]
                show(L10n.tr("Drag \(file) to Drop Stack"), at: .source(index), for: 1050, motion: 0.5)
                scene.drag = [file]
                show(L10n.tr("Drag \(file) to Drop Stack"), at: .source(index), for: 400, motion: 0.18)
                show(L10n.tr("Drag \(file) to Drop Stack"), at: .stack, for: 1350, motion: 0.85)
                scene.drag = []
                scene.collected.append(file)
                show(L10n.tr("The original stays in place"), at: .stack, for: 950)
            }
            scene.selected = []
            scene.stackSelection = 1
            show(L10n.tr("Click the first photo in Drop Stack"), at: .collected(0))
            scene.stackSelection = 2
            show(L10n.tr("Command-click the second photo"), key: "⌘", at: .collected(1), for: 1450)
            scene.drag = scene.collected
            show(L10n.tr("Hold Option and start dragging"), key: "⌥", at: .collected(1))
            show(L10n.tr("Copy both photos into Travel"), key: "⌥", at: .destination, for: 1900, motion: 1.25)
            scene.drag = []
            scene.album = photos
            show(L10n.tr("Three photos in Travel"))
        case .preview:
            scene.layout = .album
            scene.album = photos
            scene.selected = [lake]
            show(L10n.tr("Select Lake.jpg"), at: .source(1))
            scene.overlay = .preview
            show(L10n.tr("Open Quick Look"), key: L10n.tr("Space bar"), for: 2600)
            scene.overlay = nil
            show(L10n.tr("Close Quick Look"), key: L10n.tr("Space bar"))
            show(L10n.tr("Back to the file list"))
        case .rename:
            scene.layout = .album
            scene.album = photos
            scene.selected = photos
            show(FileMenuCommand.selectAll.title, key: "⌘A", at: .source(1))
            scene.overlay = .menu(.rename, highlighted: false)
            show(L10n.tr("Right-click the selection"), at: .source(1))
            scene.overlay = .menu(.rename, highlighted: true)
            show(FileMenuCommand.rename.title, at: .rename, motion: 0.55)
            scene.overlay = .rename(edited: false, confirming: false)
            show(L10n.tr("Replace [N] in the Name field"), for: 1550)
            scene.overlay = .rename(edited: true, confirming: false)
            show(L10n.tr("Trip-[C] numbers each photo"), for: 2400)
            scene.overlay = .rename(edited: true, confirming: true)
            show(L10n.tr("Check the new names, then click Rename"), at: .confirm, for: 1450)
            scene.overlay = nil
            scene.album = renamed
            scene.selected = renamed
            show(L10n.tr("The extensions stay the same"))
        case .search:
            scene.album = renamed
            scene.overlay = .search("")
            show(L10n.tr("Search This Mac"), key: "⌘F", for: 1450)
            for count in 1...travel.count {
                scene.overlay = .search(String(travel.prefix(count)))
                show(L10n.tr("Type the folder name"), for: count == travel.count ? 1600 : 240, motion: 0.12)
            }
            show(L10n.tr("Open the selected folder"), key: "↩", for: 1400)
            scene.layout = .album
            scene.overlay = nil
            show(L10n.tr("Your photos are ready"))
        }
        return frames
    }
}
