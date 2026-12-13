# Filetile User Guide

[Read online](https://doithoo.github.io/Filetile/guide/) · [简体中文](GUIDE.zh-CN.md)

## <a id="start"></a>Organize your first folder

Pick a few photos in Downloads and copy them into an album. With both folders open side by side, you can check the copies against the originals as you go.

![Project files and photos open side by side in Filetile](images/en-two.webp)

1. **Find the originals.** Click the left pane, then Downloads in the sidebar. Select a photo and press <kbd>Space</kbd> to preview it. Press again to close.
2. **Make room for the album.** Click the right pane and open Pictures. Right-click empty space, create a folder called Trip Picks and double-click it. If you only have one pane, right-click empty space first and choose **Split Vertically (Left / Right)**.
3. **Keep the originals.** Hold <kbd>⌘</kbd> and click a few photos on the left. Hold <kbd>⌥</kbd> while dragging them to the right. Check that the hint says Copy, then release the mouse before releasing the key.

Try [renaming the copies](#rename) or [cropping a cover photo](#images). Still need to install Filetile? Start with [installation](#install).

## <a id="install"></a>Install and open Filetile

Choose **About This Mac** in the Apple menu. You need a Mac with Apple silicon and macOS 26 or later. There’s no Intel build.

1. [Download the disk image](https://github.com/Doithoo/Filetile/releases/latest/download/Filetile-arm64.dmg) and double-click the DMG.
2. Drag Filetile to Applications. Once the copy finishes, eject the disk image. Open Filetile from Applications.
3. If macOS can’t verify the developer and you trust the download, go to **System Settings → Privacy & Security**. Find Filetile and click **Open Anyway**, then confirm. This option appears only after you try to open the app.

> Filetile uses the maintainer’s signing certificate. It isn’t signed with an Apple Developer ID or notarized by Apple. If macOS says the app is damaged or will damage your computer, stop and read [Apple’s guidance](https://support.apple.com/en-us/102445).

You can use Filetile alongside Finder. Grant access to individual folders as you need them. If a location stays unavailable, see [folder access](#permissions).

## <a id="panes"></a>Panes, tabs and windows

**Use panes to see folders together.** Right-click empty space and choose **Split Vertically (Left / Right)** or **Split Horizontally (Top / Bottom)**. You can also split the active pane from the View menu. Each window holds up to 16 panes.

![One wide pane alongside two stacked panes](images/en-three.webp)

- **Resize:** Drag a divider, or double-click it to give both sides equal space.
- **Rearrange:** Drag the grip at the start of a tab bar. Drop in another pane’s center to swap, or at an edge to move there. Look for the highlighted area before releasing. Press <kbd>Esc</kbd> to cancel.
- **Choose where to work:** A short underline marks the active pane’s tab. Click a pane before using the sidebar or Go menu.

**Use tabs to hold your place.** Press <kbd>⌘T</kbd> to add a tab. Drag tabs to reorder them. Hover over a tab to reveal its close button. Closing the last tab removes that pane. Closing the last pane closes the window.

Press <kbd>⇧⌘T</kbd> to reopen a tab you closed by mistake. Use <kbd>⌘N</kbd> for a separate window. Your workspace restores tabs, folders and split proportions across launches.

## <a id="browse"></a>Paths and list view

**Go straight to a path.** Click empty space in the path bar to copy or edit the full path. Spaces, Chinese characters and relative paths work too. Use the arrow keys to select a suggestion, <kbd>Tab</kbd> to complete it and Return to go. Click the ellipsis in a long path to jump to a parent folder.

**Browse a folder tree.** In List View, click a folder’s triangle or use the left and right arrow keys. Choose **View → Expand All Folders** for the active pane. You can stop expansion in a large tree. To inspect an app’s internal files, right-click it and choose **Show Package Contents**.

**Choose columns for this folder.** Right-click a heading to show Tags or hide other columns. Drag headings to reorder them and edges to resize. Each tab remembers a layout for each folder, even with the same folder open in two panes. Without a saved layout, narrow panes give names priority.

**Go → Back** restores your selection, scroll position, sort order, expanded folders and filters. Each tab keeps up to 64 back steps in memory until you close it. For recently opened files and folders, choose **Recents** in the sidebar.

## <a id="preview"></a>Previews and file info

Select an item and press <kbd>Space</kbd>. Change your selection to preview the next item, then press Space again to close.

- **Folders and ZIPs:** Expand directories to check names, sizes and dates. No need to extract a ZIP to see what’s inside.
- **Text and code:** Read common source files, Markdown, JSON and property lists (plist). Switch between rendered Markdown and source.
- **Images, PDFs and other media:** Preview support depends on macOS Quick Look.

For details that follow your selection, toggle **Info Panel** at the far right of the toolbar. To keep one item’s details on screen, press <kbd>⌘I</kbd> to open a separate Finder info window.

## <a id="files"></a>Copy, move and undo

Right-click an item to copy, cut or choose **Move to…** for a specific destination. To paste or create a file or folder, open the destination folder and right-click empty space. Recents, tags and recursive searches can combine many locations, so you can’t paste directly into those views.

### What happens when you drag?

- Drag within a volume to **move**. Drag across volumes, such as from your Mac to an external drive, to **copy**. Mixed or unknown source volumes also default to copying.
- When the source allows it, hold <kbd>⌥</kbd> to copy or <kbd>⌘</kbd> to move. Check the destination and action hint before releasing.
- Pause over a folder or tab to open it, or near the top or bottom to scroll. Collect items from several folders in **Drop Stack** in the sidebar, then drag them to the destination together.

**Wrong destination?** Click Undo in the notice at the bottom of the window. Or right-click in that window and check the operation named next to Undo before pressing <kbd>⌘Z</kbd>. Press <kbd>⇧⌘Z</kbd> to redo.

## <a id="rename"></a>Batch rename

Turn camera filenames into Trip-001.jpg, Trip-002.jpg and so on while keeping each photo’s extension.

1. Select the files, right-click and choose **Rename…**.
2. Set the name to `Trip-[C]` and leave the extension as `[E]`. The **+** menu inserts the original name, parent folder, date or counter.
3. Start the counter at 1 and choose three digits. Add a find-and-replace or letter case rule if needed.
4. Compare the old and new names in the preview. Check the order and extensions before confirming. Press <kbd>⌘Z</kbd> to undo the batch in one step.

## <a id="smart-folders"></a>Search and Smart Folders

Press <kbd>⌘F</kbd> or click the magnifying glass in the path bar to filter by name, kind, extension, date or size. If you often make the same search, save it in the sidebar.

### Example: keep track of downloaded PDFs

1. In Downloads, click the magnifying glass. Enter `pdf` as the extension, choose a modification date range and decide whether to include subfolders.
2. Choose **Save as Smart Folder…** above the results and name it Downloaded PDFs. You can also start with **New Smart Folder…** in the sidebar.
3. Open the saved name in the sidebar. Results follow Spotlight’s index. Right-click a match and choose **Show in Folder** to go to the original.

> Removing a Smart Folder deletes the rule and keeps your files. Moving a result to Trash moves the original file.

Missing a match? Check the scope, dates and subfolder setting, then check that Spotlight indexes the location. Searches on disconnected drives resume when you reconnect them.

## <a id="tags"></a>Tags and custom colors

Use a Smart Folder when a rule can find the files. Use a tag when you want to choose them yourself. For example, group documents from several projects under Needs Review.

1. Click **New Tag…** in the sidebar. Enter Needs Review. Pick a swatch, open the system color picker or enter a six-digit color such as `#28A58D`.
2. Select files or folders, right-click and choose the new name under **Tag**. Click the sidebar tag to see matches. To see tags in List View, right-click the column header and enable Tags.
3. To change a custom color, right-click the tag in the sidebar or All Tags and choose **Tag Color…**. Custom colors affect Filetile only.

**All Tags** also lists the seven standard tags, tags found while browsing, tags hidden in older versions and local tags discovered by Spotlight.

**Before deleting a tag:** **Delete Tag…** removes it from menus and tagged items. Files and other tags stay intact. Filetile cleans up offline or unindexed items when it encounters them. Recreating the same name in Filetile stops further cleanup.

## <a id="archives"></a>Compress and extract

**Create an archive.** Select files or folders, right-click and choose **Compress To**, then ZIP, 7z, TAR.GZ, TAR.XZ or TAR. The archive appears beside the originals, even inside an expanded subfolder. If the items come from different folders, choose where to save it.

**Extract in place.** Right-click and choose **Extract → Extract Here**. Contents appear beside each archive, with internal folders intact. Conflicting items get numbered names instead of overwriting or merging with existing ones. Use **Extract to Folder…** for a different destination. Click Show in the completion notice to locate the first result.

### Forgot a file or added the wrong one?

- Drop files or folders onto an existing archive in one of the five formats above. They go at the top level. Originals stay put. A name conflict stops the whole batch.
- Press <kbd>⌘Z</kbd> to undo the last batch. To remove only certain entries, right-click one archive, choose **Manage Archive Contents…**, select entries and click **Remove from Archive…**. You can undo removal during the session.

Filetile also extracts TAR.BZ2 and individual gzip and bzip2 files. For RAR, split archives or other encrypted formats, use **Open With** to find a compatible app or **Other…** to select one manually. For private files, see [encrypted copies](#privacy).

## <a id="images"></a>Crop and convert images

**Make a square cover.** Right-click one photo and choose **Crop and Resize…**. Choose 1:1, drag the selection and its corners to frame the photo, then set the output dimensions in pixels. Click **Save Copy** to save beside the original.

**Convert a batch.** Select one or more images, right-click **Convert To** and pick a format. Depending on available encoders, choices include PNG, JPEG, HEIC, WebP, AVIF, TIFF, GIF and BMP. Non-images and files already in the target format are skipped.

Originals stay intact. Animated and multipage images produce a single still, so keep the original if you need the animation.

## <a id="cleanup"></a>Duplicates and large files

Open the folder you want to tidy. Press <kbd>⌘K</kbd> to search Actions for one of the tools below. Start with a familiar folder like Downloads so it’s easier to tell which copies you need.

- **Find Duplicates…** groups nonempty files by size, then compares their SHA-256 hashes. Names can differ. Check each path and keep the copy your other apps use before moving extras to Trash.
- **Large Files…** shows which files take up space. A large file might be your only copy. Check its location and purpose first.

You can [move items out of Trash](#trash). Check that the copies you’ve kept open correctly before emptying it.

## <a id="sync"></a>Compare and sync folders

To update a project on an external drive, open the project on your Mac in one pane and the destination folder on the drive in another.

1. Click the source pane, press <kbd>⌘K</kbd> and find **Compare Folders…**. Choose the destination if prompted. Review files unique to each side and those that differ.
2. Open **Synchronize…**. Check the paths and proposed copy direction for each item before proceeding. Pay special attention to files edited on both sides.
3. Compare again when the transfer finishes. A two-way sync can be undone in one step.

> Comparison uses relative paths, sizes and modification dates. It skips hidden files, package contents and empty folders. A clean comparison doesn’t verify a backup byte for byte.

## <a id="privacy"></a>Vaults and encrypted copies

### For ongoing work, use a vault

Choose **File → New Vault…** to create an AES-256 encrypted disk image. Choose a location on your Mac or an external drive and set a maximum size. Use **Open Vault…** to add an existing encrypted sparse bundle.

Click the vault in the sidebar to unlock it. Drag files in to copy them or move them after verification. Dragging out to a regular folder creates an unencrypted copy. Other apps can access files while the vault is unlocked.

Click the lock in the path bar to lock the vault across all windows. Filetile also tries to lock it when your screen locks. If files are busy, close them in other apps and lock the vault again. To back it up, copy the entire locked disk image.

### To share files, create an encrypted copy

Right-click ordinary files or folders and choose **Create Encrypted Copy…**. The 7z archive protects contents and internal filenames with AES-256. The archive’s own name is visible. Originals are kept by default and remain readable even in Trash.

Double-click the copy in Filetile and enter the password. Decrypt beside the archive or into another folder. Existing items are kept. Recipients can also use a compatible 7z app. For full Mac metadata, use a vault.

> Neither option can recover a lost password. Store it safely and check you can unlock and open the files before deleting any originals.

## <a id="servers"></a>Drives and servers

**External drives.** Open a drive under Devices in the sidebar. Each pane shows available space and total capacity for its volume. After transfers finish, click the eject button and wait for the drive to disappear before unplugging it. If it’s busy, close open files and check transfers and vaults before retrying.

**Shared folders.** Choose **Shared → Connect to Server** in the sidebar. Paste an address such as `smb://nas.local/Photos`, or choose a type and enter the host and path. Sign in when prompted. Browse mounted shares in the current pane or under Devices.

- SMB, WebDAV (HTTPS or HTTP) and NFS can mount as volumes. FTP is read-only.
- SFTP opens a registered external client. It won’t appear as a drive in the sidebar.

## <a id="trash"></a>Trash and recovery

Press <kbd>⌘⌫</kbd> to move selected items to Trash. The list selects the next item, or the previous one if you were at the end.

**Recover a file.** Click Trash in the sidebar. Select the item, choose **Move Out…** and pick a recovery folder. For files from an external drive, reconnect that drive first. Still missing items? Check [folder access](#permissions).

**Before emptying Trash**, remember that the list combines your Trash on this Mac and connected local drives. Confirming **Empty Trash…** permanently deletes all of those items and cannot be undone. To recover an item, use Move Out instead.

## <a id="toolbar"></a>Settings and toolbar

Press <kbd>⌘,</kbd> or choose **Filetile → Settings…**. Changes save automatically. Press <kbd>⌘W</kbd> to close just this window. Settings remembers your last category.

- **Starting folder:** Under **Window & Toolbar → New windows → Starting folder**, choose a location. You can also enable two panes. Restoring a workspace or opening a specific folder takes priority. If a drive is offline, new windows temporarily use Home.
- **List appearance:** Adjust hidden files, extensions and alternating row backgrounds under Browsing. Press <kbd>⇧⌘.</kbd> to toggle hidden files.
- **Language:** In General, choose the system language, Simplified Chinese or English. Quit and reopen Filetile to apply it.
- **Toolbar:** Right-click empty space to switch between Icon Only and Icon and Text. Choose **Customize Toolbar…** to reorder, add or remove actions. Hover over an icon for its name. In narrow windows, look for hidden actions in the overflow menu.

## <a id="shortcuts"></a>Keyboard shortcuts

Press <kbd>⌥⌘K</kbd> for the complete shortcut reference. If you forget a shortcut, press <kbd>⌘K</kbd> and type the action’s name.

| Action | Shortcut |
| --- | --- |
| New window / tab | <kbd>⌘N</kbd> / <kbd>⌘T</kbd> |
| Split left and right / top and bottom | <kbd>⌃⌘V</kbd> / <kbd>⌃⌘H</kbd> |
| Close / reopen tab | <kbd>⌘W</kbd> / <kbd>⇧⌘T</kbd> |
| Back / forward / enclosing folder | <kbd>⌘[</kbd> / <kbd>⌘]</kbd> / <kbd>⌘↑</kbd> |
| Go to folder / search | <kbd>⇧⌘G</kbd> / <kbd>⌘F</kbd> |
| Copy path / reload | <kbd>⌥⌘C</kbd> / <kbd>⌥⌘R</kbd> |
| New folder / rename | <kbd>⇧⌘N</kbd> / <kbd>Return</kbd> |
| Copy / paste / move to | <kbd>⌘C</kbd> / <kbd>⌘V</kbd> / <kbd>⌃⌘M</kbd> |
| Preview / info panel | <kbd>Space</kbd> / <kbd>⌥⌘I</kbd> |
| Undo / redo | <kbd>⌘Z</kbd> / <kbd>⇧⌘Z</kbd> |

## <a id="permissions"></a>Access and troubleshooting

**Can’t open Downloads or Desktop?** macOS manages access by location. In **System Settings → Privacy & Security → Files & Folders**, check Filetile’s access to the location you need.

**Already granted access, but Trash won’t open?**

1. In **Filetile → Settings → Folder Access**, click **Reveal Current App**. Check that you’re running the copy in Applications.
2. Only if the protected location requires it, add and enable that copy under **System Settings → Privacy & Security → Full Disk Access**.
3. Quit with <kbd>⌘Q</kbd> and reopen Filetile. Closing a window doesn’t quit the app.

**Can’t see a new download?** Check where it was saved, clear any filters and press <kbd>⌥⌘R</kbd> to reload. If it’s only missing in a Smart Folder, check [search scope and indexing](#smart-folders).

## <a id="updates"></a>Updates and help

Choose **Filetile → Check for Updates…** to check now. In **Settings → Updates**, enable **Automatically check for and install updates** for background downloads. Installation takes place when you quit. See [what’s new](https://doithoo.github.io/Filetile/changelog/) for changes in each version.

File operations run locally. Update checks contact GitHub. The updater doesn’t upload file contents or send a system profile.

Offline? Open **Help → Filetile Help**. To report a reproducible problem, choose **Help → Report an Issue…** and describe the view, steps, expected result and actual result. The editable draft includes app and macOS versions. Nothing is sent until you submit it.
