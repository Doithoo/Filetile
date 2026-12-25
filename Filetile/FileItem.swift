import Foundation

nonisolated struct FileItem: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let isDirectory: Bool
    /// A bundle such as an app: it is a folder on disk but shown as one file.
    let isPackage: Bool
    let isSymbolicLink: Bool
    var size: Int64
    /// True once the total size of a folder has been calculated.
    var sizeCalculated = false
    /// Folder of a recursive search result, relative to the searched folder (empty otherwise).
    var folder = ""
    let modified: Date
    let kind: String
    let created: Date
    let added: Date
    let lastOpened: Date
    /// Finder tag names (standard colour tags and named tags).
    var tags: [String]

    var id: URL { url }

    func displayName(showExtension: Bool) -> String {
        FileNamePresentation.display(name, directory: isDirectory, package: isPackage, showExtension: showExtension)
    }

    /// A folder whose content can be opened in place in the list.
    var expandable: Bool { isDirectory && !isPackage && !isSymbolicLink }

    var isApplicationBundle: Bool {
        isDirectory && !isSymbolicLink && url.pathExtension.caseInsensitiveCompare("app") == .orderedSame
    }

    var canShowPackageContents: Bool { isDirectory && isPackage }

    /// Tag names as one text, used for sorting the Tags column.
    var tagsText: String { tags.joined(separator: " ") }

    // Prefetch file metadata in bulk. A system type description is expensive
    // and unused for folders, links, apps and types with our own translation.
    static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey,
        .creationDateKey, .addedToDirectoryDateKey, .contentAccessDateKey, .tagNamesKey
    ]

    private static let keySet = Set(keys)

    private static let commonKinds: [String: String] = [
        "txt": L10n.tr("Plain text document"), "md": L10n.tr("Markdown document"),
        "pdf": L10n.tr("PDF document"), "zip": L10n.tr("ZIP archive"),
        "7z": L10n.tr("7-Zip archive"), "rar": L10n.tr("RAR archive"),
        "png": L10n.tr("PNG image"), "jpg": L10n.tr("JPEG image"), "jpeg": L10n.tr("JPEG image"),
        "heic": L10n.tr("HEIC image"), "webp": L10n.tr("WebP image"), "gif": L10n.tr("GIF image"),
        "mp4": L10n.tr("MPEG-4 movie"), "mov": L10n.tr("QuickTime movie"),
        "dmg": L10n.tr("Disk image")
    ]

    init(url: URL, listingParent: URL? = nil, presentedName: String? = nil) {
        let v = try? url.resourceValues(forKeys: Self.keySet)
        let name = url.lastPathComponent
        self.name = presentedName ?? name
        // A listed child has a single component. Normalize its parent once per
        // listing, keeping the displayed path even when the parent is a link.
        if let listingParent, v?.isSymbolicLink == false {
            self.url = listingParent.appendingPathComponent(name, isDirectory: url.hasDirectoryPath)
        } else {
            let child = listingParent?.appendingPathComponent(name, isDirectory: url.hasDirectoryPath) ?? url
            self.url = child.standardizedFileURL
        }
        self.isDirectory = v?.isDirectory ?? false
        self.isPackage = v?.isPackage ?? false
        self.isSymbolicLink = v?.isSymbolicLink ?? false
        self.size = Int64(v?.fileSize ?? 0)
        self.modified = v?.contentModificationDate ?? .distantPast
        if isSymbolicLink { kind = L10n.tr("Symbolic link") }
        else if isDirectory && !isPackage { kind = L10n.tr("Folder") }
        else if isPackage && url.pathExtension.lowercased() == "app" { kind = L10n.tr("Application") }
        else if !isDirectory, let known = Self.commonKinds[url.pathExtension.lowercased()] { kind = known }
        else { kind = (try? url.resourceValues(forKeys: [.localizedTypeDescriptionKey]).localizedTypeDescription) ?? "" }
        self.created = v?.creationDate ?? .distantPast
        self.added = v?.addedToDirectoryDate ?? .distantPast
        self.lastOpened = v?.contentAccessDate ?? .distantPast
        self.tags = v?.tagNames ?? []
    }
}

enum FilePresentation {
    static func size(_ bytes: Int64) -> String {
        if L10n.language == "zh-Hans", bytes >= 0, bytes < 1000 { return L10n.tr("\(bytes) bytes") }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func date(_ value: Date, detailed: Bool = false) -> String {
        guard value != .distantPast else { return "—" }
        let calendar = Calendar.current
        let time = value.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        if calendar.isDateInToday(value) { return L10n.tr("Today, ") + time }
        if calendar.isDateInYesterday(value) { return L10n.tr("Yesterday, ") + time }
        let date = value.formatted(.dateTime.day().month(.abbreviated).year())
        return detailed ? date + " " + time : date
    }
}
