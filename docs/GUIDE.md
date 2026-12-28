# Filetile User Guide

[Read online](https://doithoo.github.io/Filetile/guide/) · [简体中文](GUIDE.zh-CN.md)

## <a id="start"></a>Organize your first folder

Try copying one file without moving the original. Use any two folders on your Mac. Here, we’ll copy **Brief.pdf** from **Atlas** to **Exports**.

![Source on the left: Brief.pdf selected in Atlas](images/en-origin.webp)

![Destination on the right: empty space below the files in Exports](images/en-destination.webp)

1. **Open both folders.** If you have one pane, right-click empty space and choose **Split Vertically (Left / Right)**. Open the source folder on the left and the destination on the right.
2. **Check the original.** Select a file on the left. Press <kbd>Space</kbd> to preview it, then press it again to close.
3. **Copy it across.** Hold <kbd>⌥</kbd> and drag the file to empty space below the list on the right. Check for the copy indicator, then release the mouse before releasing the key. The file should now appear on both sides.

[Watch the copy and undo demo](https://doithoo.github.io/Filetile/#demo-files) · [Install Filetile](#install)

## <a id="install"></a>Install and open Filetile

Choose **About This Mac** in the Apple menu. You need a Mac with Apple silicon and macOS 26 or later. There’s no Intel build.

1. [Download the disk image](https://github.com/Doithoo/Filetile/releases/latest/download/Filetile-arm64.dmg) and double-click the DMG.
2. Drag Filetile to Applications. Once the copy finishes, eject the disk image. Open Filetile from Applications.
3. If macOS can’t verify the developer and you trust the download, go to **System Settings → Privacy & Security**. Find Filetile and click **Open Anyway**, then confirm. This option appears only after you try to open the app.

> Filetile uses the maintainer’s signing certificate. It isn’t signed with an Apple Developer ID or notarized by Apple. If macOS says the app is damaged or will damage your computer, stop and read [Apple’s guidance](https://support.apple.com/en-us/102445).

**First launch.** Quick Start uses a set of sample photos to show how to split panes, copy without moving originals, use Drop Stack, preview with Space, number photos in a batch and search this Mac. The demos never read or change your files.

Use the controls below each demo to pause, step through it or replay it. With Reduce Motion enabled, click **Next step** to advance manually. Click a dot to jump to a topic, press Return for the next page, or press Esc or click **Skip** to start working. Replay the tour from **Help → Quick Start…** anytime. Updates won’t repeat it.

**Tips.** A short tip may appear the first time you select, drag or search for files. Click × to dismiss it. Use **Settings → General → Show tips while working** to turn tips off or on. Replaying Quick Start doesn’t reset the tips you’ve seen.

You can use Filetile alongside Finder. Grant access to individual folders as you need them. If a location stays unavailable, see [folder access](#permissions).

## <a id="panes"></a>Panes, tabs and windows

**Use panes to see folders together.** Right-click empty space and choose **Split Vertically (Left / Right)** or **Split Horizontally (Top / Bottom)**. You can also split the active pane from the View menu. Each window holds up to 16 panes.

![One wide pane alongside two stacked panes](images/en-three.webp)

- **Resize:** Drag a divider, or double-click it to give both sides equal space.
- **Rearrange:** Drag the icon at the left edge of a pane’s header. Drop in another pane’s center to swap, or at an edge to move there. Look for the highlighted area before releasing. Press <kbd>Esc</kbd> to cancel.
- **Choose where to work:** The active pane’s icon uses your accent color. Click a pane before using the sidebar or Go menu.

**Use tabs to hold your place.** Click **+** at the right end of the header or press <kbd>⌘T</kbd> to add a tab. Drag tabs to reorder them. Hover over a tab to reveal its close button. Closing the last tab removes that pane. Closing the last pane closes the window.

Press <kbd>⇧⌘T</kbd> to reopen a tab you closed by mistake. Use <kbd>⌘N</kbd> for a separate window. Your workspace restores tabs, folders and split proportions across launches.

## <a id="sidebar"></a>Favorites, Recents and cloud drives

**Keep a folder handy.** Drag a folder into Favorites, or right-click it and choose **Add to Favorites**. Drag a favorite to reorder it. **Remove from Favorites** removes the shortcut and leaves the folder on disk.

**Find yesterday’s work.** Recents shows up to 50 files and folders opened in Filetile. Right-click a single result and choose **Show in Folder** to locate the original. **Clear History** above the list clears the record without deleting files. Paths inside vaults and Trash stay out of Recents.

**Send to a nearby device.** Drag files or folders onto **AirDrop** below Recents, then choose a recipient in the system window. With nothing selected, click AirDrop to see nearby devices in Finder.

**Open cloud folders.** Cloud lists iCloud Drive and local folders supplied by providers such as Dropbox, OneDrive and Google Drive. iCloud Drive includes visible app folders alongside your own files. Open an app folder to work with its documents. Go Up takes you back to iCloud Drive.

**Check iCloud sync.** Hover over **iCloud Drive** and click the status icon on the right. Filetile checks the root folder without changing your current folder. A checkmark means the root is up to date, arrows mean a transfer is in progress, and a pause or warning icon indicates a pause or a problem. A question mark means the status is unavailable. The time shown is when Filetile checked the root folder, not when the entire drive last synced. Check Finder for individual files.

**Manage sidebar locations.** Right-click a favorite, device or cloud drive to open it in a new tab or window, copy its path or get info. On a cloud drive, **Remove from Sidebar** hides only the shortcut. Right-click the **Cloud** heading to restore it or refresh the list. If a provider is missing, check that its folder appears in Finder.

Click a section heading to collapse or expand it. Drag headings such as Favorites, Devices and Tags to change their order. The [temporary collection area](#drop-stack) stays at the top when enabled.

## <a id="browse"></a>Paths and folder views

**Choose a view.** Click the view icon with the two small chevrons in the toolbar, or open **View** in the menu bar. Choose **Icon View** (<kbd>⌘1</kbd>), **List View** (<kbd>⌘2</kbd>) or **Gallery View** (<kbd>⌘4</kbd>). The checkmark follows the active pane. Each tab remembers your choice for each folder, so you can use a list and a gallery side by side, even for the same folder.

**Pick a set of photos.** Select a photo and press <kbd>⌘4</kbd>. Click a thumbnail or use <kbd>←</kbd> and <kbd>→</kbd> to compare images. The large preview fits the whole image. When space allows, you’ll see the original pixel dimensions and file size for supported photos. Hold Shift to select a range, or ⌘-click individual thumbnails. Drag the selection into another pane or Drop Stack. Press Space for Quick Look, including supported documents and videos.

![Bay.jpg in Gallery with the project list on the left](images/en-gallery.webp)

[Watch the Gallery demo](https://doithoo.github.io/Filetile/#demo-gallery)

**Go straight to a path.** Click empty space in the pane header to copy or edit the full path. Spaces, Chinese characters and relative paths work too. Use the arrow keys to select a suggestion, <kbd>Tab</kbd> to complete it and Return to go. You can also right-click the current folder name and choose **Edit path**.

**Browse a folder tree.** In List View, click a folder’s triangle or use the left and right arrow keys. Choose **View → Expand All Folders** for the active pane. You can stop expansion in a large tree. To inspect an app’s internal files, right-click it and choose **Show Package Contents**.

**Choose columns for this folder.** Tags appear next to names by default. Right-click a heading to show Tags or hide other columns. Drag headings to reorder them and edges to resize. Each tab remembers a layout for each folder, even with the same folder open in two panes. Without a saved layout, narrow panes give names priority.

**Go → Back** restores your selection, scroll position, sort order, expanded folders and filters. Each tab keeps up to 64 back steps in memory until you close it. For recently opened files and folders, choose **Recents** in the sidebar.

### Browse without typing

Click the current folder name to jump to any parent folder. With multiple tabs, click once to select a tab and again to see its parent folders. Right-click a folder in the file list to open it in a new tab or window.

Use **View → Expand Selected Folders** for just a few folders, or **Collapse All Folders** to start over. If triangles are missing, switch to List View and clear the search filters. Apps and symbolic links don’t expand like regular folders. In a very large tree, open a subfolder to continue past the display limit.

## <a id="preview"></a>Previews and file info

Select an item and press <kbd>Space</kbd>. Change your selection to preview the next item, then press Space again to close.

- **Folders and ZIPs:** Expand directories to check names, sizes and dates. No need to extract a ZIP to see what’s inside.
- **Text and code:** Read common source files, Markdown, JSON and property lists (plist). Switch between rendered Markdown and source.
- **Images, PDFs and other media:** Preview support depends on macOS Quick Look.

For details that follow your selection, toggle **Info Panel** at the far right of the toolbar. To keep one item’s details on screen, press <kbd>⌘I</kbd> to open a separate Finder info window.

The panel shows the current folder when nothing is selected. Select a file to see its location, size and dates, or several items to see the count and combined size.

## <a id="files"></a>Copy, move and undo

Right-click an item to copy, cut or choose **Move to…** for a specific destination. If another pane can accept transfers, look under **More Actions** for the folder chooser. To paste or create a file or folder, open the destination folder and right-click empty space. Recents, tags and recursive searches can combine many locations, so you can’t paste directly into those views.

**Name a new folder.** In List View, right-click empty space and choose **New Folder**, or press <kbd>⇧⌘N</kbd>. The default name is selected in that pane. Type a name and press <kbd>Return</kbd> to save it, or press <kbd>Esc</kbd> to keep the default name.

### What happens when you drag?

- Drag within a volume to **move**. Drag across volumes, such as from your Mac to an external drive, to **copy**. Mixed or unknown source volumes also default to copying.
- When the source allows it, hold <kbd>⌥</kbd> to copy or <kbd>⌘</kbd> to move. Check the destination and action hint before releasing.
- Pause over a folder or tab to open it, or near the top or bottom to scroll. For files scattered across folders, [collect them in the sidebar](#drop-stack) first.

**Wrong destination?** Click Undo in the notice at the bottom of the window. Or right-click in that window and check the operation named next to Undo before pressing <kbd>⌘Z</kbd>. Press <kbd>⇧⌘Z</kbd> to redo.

### Send files straight to another pane

With one eligible destination, the menu shows its name, for example **Copy to “T9”**. For a different folder, choose **More Actions → Copy to…** or **Move to…**. If it’s already open in another pane, select the files and press <kbd>F5</kbd> to copy or <kbd>F6</kbd> to move. With one other eligible pane, the transfer starts directly. With several, choose a destination from the list.

### Handle a name conflict

Compare the dates and sizes in the prompt. **Keep Both** gives the incoming item a new name. **Skip** leaves this pair alone. **Replace** substitutes the incoming item for the one at the destination. **Merge** combines two folders and checks their contents for conflicts. Use **Apply to all** only when you want the same choice for later conflicts in this transfer.

Click the transfer indicator in the toolbar to see progress and the current filename. Click the × next to a cancellable job to stop it. Check what already arrived: stopping a transfer doesn’t undo completed items.

## <a id="drop-stack"></a>Drop Stack

Think of Drop Stack as a temporary list for this window. It holds references to files and folders from different places. Adding something to the list leaves it where it is.

![Drop Stack in the top left with Brief.pdf and Alpine.jpg, a count of two and the Clear button](images/en-stack.webp)

### Collect a brief and a cover photo

1. Drag `Brief.pdf` from the project folder onto **Drop Stack** above Favorites. Then open your photos and drag `Alpine.jpg` there. The count is now 2. Adding the same path again won’t create a second entry.
2. Open the delivery folder in a pane. In the stack, click one item and <kbd>⌘</kbd>-click the other. Use <kbd>⇧</kbd>-click for a range.
3. Drag the **selected rows** together into the delivery folder. To keep both originals, hold <kbd>⌥</kbd> and check the Copy hint before releasing. A normal drop can [move the originals on the same volume](#files).
4. Check the destination. Click **Clear** under the list when you’re finished. To remove just one entry, click its ×. For several entries, select them in the stack and press <kbd>Delete</kbd> or choose **Remove from Drop Stack**.

> Removing entries or clearing the stack only changes the list. It doesn’t delete files or undo an earlier transfer. Finish your collection before closing the window. If an original moved or was renamed, add it again from its new location.

**Can’t see Drop Stack?** In **Filetile → Settings → Window & Toolbar**, enable **Show sidebar** and **Show Drop Stack in sidebar**, then scroll to the top of the sidebar.

## <a id="rename"></a>Batch rename

Turn camera filenames into Trip-001.jpg, Trip-002.jpg and so on while keeping each photo’s extension.

1. Select the files, right-click and choose **Rename…**.
2. Set the name to `Trip-[C]` and leave the extension as `[E]`. The **+** menu inserts the original name, parent folder, date or counter.
3. Start the counter at 1 and choose three digits. Add a find-and-replace or letter case rule if needed.
4. Compare the old and new names in the preview. Check the order and extensions before confirming. Press <kbd>⌘Z</kbd> to undo the batch in one step.

## <a id="projects"></a>Project templates and archiving

For a one-off note, right-click empty space in a folder and choose **New File**. Start with TXT, Markdown, CSV, JSON or an empty file. To work from an existing file, select it and press <kbd>⌘D</kbd> to make a duplicate.

### Set up a recurring project

1. Open the parent folder and choose **File → New Project Folder…**. Pick **Design project**, **Web project** or **Empty**, or use **+ New** to make a reusable template.
2. Replace the client and project placeholders in the name. The suggested name includes the current month.
3. Choose the folders to create. Click a name to edit it, drag to reorder, or indent a folder under its parent. For example, put `Exports` inside `03 Design`. Check the location before creating the project.

Template edits are saved. **Reset template** restores a built-in layout without changing project folders already on disk.

### Wrap up a finished project

Right-click one folder and choose **More Actions → Archive Project…**. Check the dated ZIP name and choose a destination outside the project. Filetile tests the ZIP before moving the original to Trash.

> To keep working in the original folder, uncheck **Move the original folder to Trash**. For a simple copy in a different format, use [Compress To](#archives) instead.

## <a id="smart-folders"></a>Search and Smart Folders

**Search This Mac.** Click the toolbar magnifying glass or press <kbd>⌘F</kbd> and type part of a file or folder name. Matches come from locations indexed by Spotlight, even outside your open folders. Each match shows its parent path. Click a match or use <kbd>↑</kbd> / <kbd>↓</kbd> and <kbd>Return</kbd> to open it. Click the folder icon beside a match to select the original in the active pane. Press <kbd>Esc</kbd> or click outside to close the search without changing your panes.

![Atlas in the toolbar search results with its parent path](images/en-search.webp)

[Watch the Search This Mac demo](https://doithoo.github.io/Filetile/#demo-search)

**Search one pane.** Click the magnifying glass in the pane header or press <kbd>⇧⌘F</kbd> to filter by name, kind, extension, date or size. You can include subfolders and save the search in the sidebar.

### Example: keep track of downloaded PDFs

1. In Downloads, click the magnifying glass in the pane header. Enter `pdf` as the extension, choose a modification date range and decide whether to include subfolders.
2. Choose **Save as Smart Folder…** above the results and name it Downloaded PDFs. You can also hover over **Smart Folders** in the sidebar and click **+**.
3. Open the saved name in the sidebar. Results follow Spotlight’s index. Right-click a match and choose **Show in Folder** to go to the original.

> Removing a Smart Folder deletes the rule and keeps your files. Moving a result to Trash moves the original file.

Missing a match? Check the scope, dates and subfolder setting, then check that Spotlight indexes the location. Searches on disconnected drives resume when you reconnect them.

**Change a saved search.** Right-click its name in the sidebar and choose **Edit Smart Folder**. For example, widen the date range from 7 to 30 days. Multiple panes use the same rule but keep their own sorting, columns and selections.

## <a id="tags"></a>Tags and custom colors

Use a Smart Folder when a rule can find the files. Use a tag when you want to choose them yourself. For example, group documents from several projects under Needs Review.

1. Hover over **Tags** in the sidebar and click **+**. Enter Needs Review. Pick a swatch, open the system color picker or enter a six-digit color such as `#28A58D`.
2. Select files or folders, right-click and choose the new name under **Tags**. Click the sidebar tag to see matches. To give tags a separate column in List View, right-click the column header and enable Tags.
3. To change a custom color, right-click the tag in the sidebar or All Tags and choose **Tag Color…**. Custom colors affect Filetile only.

**All Tags** also lists the seven standard tags, tags found while browsing, tags hidden in older versions and local tags discovered by Spotlight.

**Before deleting a tag:** **Delete Tag…** removes it from menus and tagged items. Files and other tags stay intact. Filetile cleans up offline or unindexed items when it encounters them. Recreating the same name in Filetile stops further cleanup.

To clear tags on **only the selected items**, choose **Tags → Remove All Tags** in their context menu. The tags remain available on other files. If a custom tag is missing from the sidebar, find it in All Tags, right-click and choose **Add to Sidebar**.

## <a id="archives"></a>Compress and extract

**Create an archive.** Select files or folders, right-click and choose **Compress To**, then ZIP, 7z, TAR.GZ, TAR.XZ or TAR. The archive appears beside the originals, even inside an expanded subfolder. If the items come from different folders, choose where to save it.

**Extract in place.** Right-click and choose **Extract → Extract Here**. Contents appear beside each archive, with internal folders intact. Conflicting items get numbered names instead of overwriting or merging with existing ones. Use **Extract to Folder…** for a different destination. Click Show in the completion notice to locate the first result.

### Forgot a file or added the wrong one?

- Drop files or folders onto an existing archive in one of the five formats above. They go at the top level. Originals stay put. A name conflict stops the whole batch.
- Press <kbd>⌘Z</kbd> to undo the last batch. To remove only certain entries, right-click one archive, choose **Manage Archive Contents…**, select entries and click **Remove from Archive…**. You can undo removal during the session.

Filetile also extracts TAR.BZ2 and individual gzip and bzip2 files. For RAR, split archives or other encrypted formats, use **Open With** to find a compatible app or **Other…** to select one manually. For private files, see [encrypted copies](#privacy).

## <a id="images"></a>Crop, convert and optimize images

**Make a square cover.** Right-click one photo and choose **Crop and Resize…**. Choose 1:1, drag the selection and its corners to frame the photo, then set the output dimensions in pixels. Click **Save Copy** to save beside the original.

**Convert a batch.** Select one or more images, right-click **Convert To** and pick a format. Depending on available encoders, choices include PNG, JPEG, HEIC, WebP, AVIF, TIFF, GIF and BMP. Non-images and files already in the target format are skipped.

Originals stay intact. Animated and multipage images produce a single still, so keep the original if you need the animation.

### Prepare a smaller copy for the web

Right-click one or more images and choose **More Actions → Optimize…**. Set the longest side to 1920, 1280 or a custom pixel value. Smaller images won’t be enlarged. The quality slider applies to JPEG, HEIC and WebP. You can also convert to sRGB and remove metadata.

Choose **Next to original** for a separate `-web` copy. **Replace** moves the originals to Trash and supports <kbd>⌘Z</kbd>. If all you want is to remove metadata, the separate **More Actions → Strip Metadata** command creates a `-clean` copy.

**Rotate Left** and **Rotate Right** under **File → Image Tools** change the selected images in place. Duplicate them first if you need the original orientation.

## <a id="cleanup"></a>Duplicates and large files

Open the folder you want to tidy. Press <kbd>⌘K</kbd> to search Actions for one of the tools below. Start with a familiar folder like Downloads so it’s easier to tell which copies you need.

- **Find Duplicates…** groups nonempty files by size, then compares their SHA-256 hashes. Names can differ. Check each path and keep the copy your other apps use before moving extras to Trash.
- **Large Files…** shows which files take up space. Sort by name, date or size. Click the magnifying glass to reveal an item in its folder before using the Trash button.

You can [move items out of Trash](#trash). Check that the copies you’ve kept open correctly before emptying it.

## <a id="sharing"></a>Share, open and copy paths

### Send photos to your iPhone with AirDrop

Select the photos in the active pane and click **AirDrop** in Favorites. To send items from several folders together, collect them in Drop Stack, select them there and drag them onto AirDrop. Only the dragged items are shared. Choose your iPhone in the macOS window. Cancelling leaves the originals and Drop Stack untouched.

![Two files selected in Drop Stack above the AirDrop shortcut](images/en-airdrop.webp)

[Watch the AirDrop demo](https://doithoo.github.io/Filetile/#demo-airdrop)

Choose **Go → AirDrop** to browse nearby devices in Finder. To share from the toolbar, add AirDrop in **Customize Toolbar**. You can also press <kbd>⌘K</kbd> and search for AirDrop.

Right-click **AirDrop** to choose other files or view nearby devices in Finder without clearing your selection. If a device is missing, check Wi-Fi, Bluetooth and the receiving device’s AirDrop settings. To bring back a hidden shortcut, turn on **Show AirDrop in sidebar** in **Settings → Window & Toolbar**.

### Other ways to share and open items

- **Send a file.** Right-click your selection and open **Share**. Available services depend on the selection and can include AirDrop, Mail and Messages.
- **Choose an app.** Use **Open With** to see compatible apps, or **Other…** to choose one manually. Use **More Actions → Reveal in Finder** to select the same items in Finder.
- **Share a location.** Press <kbd>⌥⌘C</kbd> to copy paths as plain text, one per line. With nothing selected in a regular folder, it copies the folder path.
- **Work in Terminal.** Right-click a folder and choose **More Actions → Open in Terminal**. For a file, this opens its enclosing folder.
- **Update a timestamp.** **More Actions → Touch — Set Modified Date to Now** changes the modification date without editing file contents. Date filters and folder comparisons can change as a result.

## <a id="sync"></a>Compare and sync folders

To update a project on an external drive, open the project on your Mac in one pane and the destination folder on the drive in another.

1. Click the source pane, press <kbd>⌘K</kbd> and find **Compare Folders…**. Choose the destination if prompted. Review files unique to each side and those that differ.
2. Open **Synchronize…**. Check the paths and proposed copy direction for each item before proceeding. Choose a direction or **Both ways**. Click a row’s arrow to change the action or skip the file. If dates match but sizes differ, choose the direction yourself.
3. Compare again when the transfer finishes. A two-way sync can be undone in one step.

> Comparison uses relative paths, sizes and modification dates. It skips hidden files, package contents and empty folders. A clean comparison doesn’t verify a backup byte for byte.

## <a id="privacy"></a>Vaults and encrypted copies

### For ongoing work, use a vault

Choose **File → New Vault…** to create an AES-256 encrypted disk image. Choose a location on your Mac or an external drive and set a maximum size. Use **Open Vault…** to add an existing encrypted sparse bundle.

Click the vault in the sidebar to unlock it. Drag files in to copy them or move them after verification. Dragging out to a regular folder creates an unencrypted copy. Other apps can access files while the vault is unlocked.

Click the lock in the pane header to lock the vault across all windows. Filetile also tries to lock it when your screen locks. If files are busy, close them in other apps and lock the vault again. To back it up, copy the entire locked disk image.

### To share files, create an encrypted copy

Right-click ordinary files or folders and choose **More Actions → Create Encrypted Copy…**. The 7z archive protects contents and internal filenames with AES-256. The archive’s own name is visible. Originals are kept by default and remain readable even in Trash.

Double-click the copy in Filetile and enter the password. Decrypt beside the archive or into another folder. Existing items are kept. Recipients can also use a compatible 7z app. For full Mac metadata, use a vault.

> Neither option can recover a lost password. Store it safely and check you can unlock and open the files before deleting any originals.

## <a id="servers"></a>Drives and servers

**External drives.** Open a drive under Devices in the sidebar. Each pane shows available space and total capacity for its volume. After transfers finish, hover over the drive in the sidebar and click the eject button. Wait for the drive to disappear before unplugging it. If it’s busy, close open files and check transfers and vaults before retrying.

**Shared folders.** Hover over **Shared** in the sidebar and click **+**. Paste an address such as `smb://nas.local/Photos`, or choose a type and enter the host and path. Sign in when prompted. Browse mounted shares in the current pane or under Devices.

- SMB, WebDAV (HTTPS or HTTP) and NFS can mount as volumes. FTP is read-only.
- SFTP opens a registered external client. It won’t appear as a drive in the sidebar.

### Reconnect to a share

Expand **Shared** in the sidebar to discover computers on the local network, or open **Connect to Server** and pick from **Recent servers**. This menu keeps the last five addresses. **Clear History** here clears the server list separately from recently opened files.

Windows paths such as `\\nas\Photos` are recognized as SMB. For WebDAV, include the endpoint path. For NFS, include the exported directory. Leave login details out of the address and sign in when prompted. Use **Connect as guest** only for shares that allow it. AFP appears only on Macs with system support.

## <a id="trash"></a>Trash and recovery

Press <kbd>⌘⌫</kbd> to move selected items to Trash. The list selects the next item, or the previous one if you were at the end.

**Recover a file.** Click Trash in the sidebar. Select the item, choose **Move Out…** and pick a recovery folder. For files from an external drive, reconnect that drive first. Still missing items? Check [folder access](#permissions).

**Before emptying Trash**, remember that the list combines your Trash on this Mac and connected local drives. Confirming **Empty Trash…** permanently deletes all of those items and cannot be undone. To recover an item, use Move Out instead.

In regular folders, the context menu only offers **Move to Trash**. **File → Delete Immediately…** bypasses Trash. After confirmation, the selected items can’t be recovered through Move Out or Undo. For routine cleanup use Move to Trash instead.

## <a id="toolbar"></a>Settings and toolbar

Press <kbd>⌘,</kbd> or choose **Filetile → Settings…**. Changes save automatically. Press <kbd>⌘W</kbd> to close just this window. Settings remembers your last category.

**Find a setting:** With Settings open, press <kbd>⌘F</kbd> or click **Search Settings**. Try “thumbnails”, “dark” or “Drop Stack”. Change a control directly in the results. Clear the search or press <kbd>Esc</kbd> in the search field to return to the previous category. This search only covers settings, not files.

![Appearance settings with the default sizes and live preview](images/en-appearance.webp)

- **Starting folder:** Under **General → New windows → Starting folder**, choose a location. You can also enable two panes. Restoring a workspace or opening a specific folder takes priority. If a drive is offline, new windows temporarily use Home.
- **List appearance:** Manage hidden files and extensions under Browsing. Toggle **Striped rows** under Appearance. Press <kbd>⇧⌘.</kbd> to toggle hidden files.
- **Language:** In General, choose the system language, Simplified Chinese or English. Quit and reopen Filetile to apply it.
- **Toolbar:** Right-click empty space to switch between **Icon Only** and **Icon and Text**. In Icon Only, related neighbors such as Copy Path and Terminal share a background. Hover for a button’s name. A narrow window moves extra actions to the overflow menu without changing your layout.

### Group toolbar buttons

Right-click the toolbar and choose **Customize Toolbar…**. The preview shows how your buttons will look. Click an available item to add or remove it.

![Quick Look and AirDrop grouped in the toolbar preview](images/en-toolbar.webp)

[Watch the toolbar grouping demo](https://doithoo.github.io/Filetile/#demo-toolbar)

- Drag one button onto another to share a background. Each group holds up to five actions. Drag within a group to reorder it, or drop in a gap to keep a button separate.
- Click or right-click a button in the editing strip to join a neighboring group, show it separately or ungroup a whole set. Back/Forward, menus, Search, the title and spacers stay separate. The info panel button stays on the right.
- **Icon and Text** shows individual buttons. Switch back to **Icon Only** to see your groups. **Restore Automatic Grouping** keeps your order and button choices.
- Use <kbd>⌘Z</kbd> and <kbd>⇧⌘Z</kbd> to undo and redo layout edits. Click **Done** to save, or **Cancel** to discard changes.

### Make the workspace your own

- Under **General**, turn on **Launch at login** to have Filetile ready when you sign in. Under **Appearance**, choose Light, Dark or Auto and an accent color.
- **Size and spacing:** Drag a slider to preview changes on the right. List text starts at 13 pt and adjusts one point at a time from 12 to 16 pt. List rows start at 26 pt and range from 24 to 32 pt. Icons beside file names resize with the rows.
- **Grid icon size** applies only to Icon View (<kbd>⌘1</kbd>) and starts at 64 pt. **Restore Default Sizes** resets all three sliders without changing the theme, accent color or striped rows.
- In **Browsing**, toggle file thumbnails and **Keep folders on top**. App bundles show their size by default. Turn on **Calculate all folder sizes** to measure regular folders too. Large trees can take time to scan.
- In **Window & Toolbar**, show or hide the sidebar, Drop Stack, AirDrop, info panel and the status bar with item count, free space and capacity. Use the **View** menu to toggle the sidebar. The toolbar offers a way back when it is hidden.

Right-click the toolbar, choose **Customize Toolbar… → Restore Defaults**, then click **Done** to save. **Cancel** or a click outside the editor discards changes. The default toolbar includes Back/Forward, New Folder, View, Search and the Info Panel. A separate button appears when an update is available.

### Find an action by name

Press <kbd>⌘K</kbd> and type part of an action, such as `optimize`. Available commands come first. If an action is dimmed, check what’s selected: for example, select photos before looking up Optimize Images. Use the arrow keys and Return to run a command or <kbd>Esc</kbd> to close.

To find **files**, press <kbd>⌘F</kbd> to search this Mac or <kbd>⇧⌘F</kbd> to [filter the active pane](#smart-folders).

## <a id="shortcuts"></a>Keyboard shortcuts

Press <kbd>⌥⌘K</kbd> for the complete shortcut reference. If you forget a shortcut, press <kbd>⌘K</kbd> and type the action’s name.

| Action | Shortcut |
| --- | --- |
| New window / tab | <kbd>⌘N</kbd> / <kbd>⌘T</kbd> |
| Split left and right / top and bottom | <kbd>⌃⌘V</kbd> / <kbd>⌃⌘H</kbd> |
| Close / reopen tab | <kbd>⌘W</kbd> / <kbd>⇧⌘T</kbd> |
| Back / forward / enclosing folder | <kbd>⌘[</kbd> / <kbd>⌘]</kbd> / <kbd>⌘↑</kbd> |
| Search This Mac / Search by Criteria in a pane | <kbd>⌘F</kbd> / <kbd>⇧⌘F</kbd> |
| Copy path / reload | <kbd>⌥⌘C</kbd> / <kbd>⌥⌘R</kbd> |
| New folder / rename | <kbd>⇧⌘N</kbd> / <kbd>Return</kbd> |
| Copy / paste / move to | <kbd>⌘C</kbd> / <kbd>⌘V</kbd> / <kbd>⌃⌘M</kbd> |
| Icons / list / gallery | <kbd>⌘1</kbd> / <kbd>⌘2</kbd> / <kbd>⌘4</kbd> |
| Preview / info panel | <kbd>Space</kbd> / <kbd>⌥⌘I</kbd> |
| Undo / redo | <kbd>⌘Z</kbd> / <kbd>⇧⌘Z</kbd> |
| Cut / duplicate / select all | <kbd>⌘X</kbd> / <kbd>⌘D</kbd> / <kbd>⌘A</kbd> |
| Copy / move to another pane | <kbd>F5</kbd> / <kbd>F6</kbd> |
| Add to Favorites / reveal in Finder | <kbd>⌃⌘T</kbd> / <kbd>⇧⌘R</kbd> |
| Open in Terminal / Get Info | <kbd>⌃⇧T</kbd> / <kbd>⌘I</kbd> |
| Crop and resize / encrypted copy | <kbd>⌃⌘C</kbd> / <kbd>⌃⌘E</kbd> |
| Move to Trash / delete immediately | <kbd>⌘⌫</kbd> / <kbd>⌥⌘⌫</kbd> |
| Settings / Actions / shortcuts | <kbd>⌘,</kbd> / <kbd>⌘K</kbd> / <kbd>⌥⌘K</kbd> |

## <a id="permissions"></a>Access and troubleshooting

**Can’t open Downloads or Desktop?** macOS manages access by location. In **System Settings → Privacy & Security → Files & Folders**, check Filetile’s access to the location you need.

**Already granted access, but Trash won’t open?**

1. In **Filetile → Settings → Privacy & Access**, click **Reveal Current App**. Check that you’re running the copy in Applications.
2. Only if the protected location requires it, add and enable that copy under **System Settings → Privacy & Security → Full Disk Access**.
3. Quit with <kbd>⌘Q</kbd> and reopen Filetile. Closing a window doesn’t quit the app.

**Can’t see a new download?** Check where it was saved, clear any filters and press <kbd>⌥⌘R</kbd> to reload. If it’s only missing in a Smart Folder, check [search scope and indexing](#smart-folders).

## <a id="updates"></a>Updates and help

Choose **Filetile → Check for Updates…** to check now. In **Settings → About & Updates**, enable **Automatically check for and install updates** for background downloads. Installation takes place when you quit. See [what’s new](https://doithoo.github.io/Filetile/changelog/) for changes in each version.

File operations run locally. Update checks contact GitHub. The updater doesn’t upload file contents or send a system profile.

Offline? Open **Help → Filetile Help**. To report a reproducible problem, choose **Help → Report an Issue…** and describe the view, steps, expected result and actual result. The editable draft includes app and macOS versions. Nothing is sent until you submit it.

### Reviews and anonymous counts

Choose **Help → Review Filetile…** to [share your experience](https://doithoo.github.io/Filetile/#feedback). Expand **Share your experience**, optionally select a rating, then choose **Write a review** to open an editable GitHub draft. Submitting it publishes your GitHub profile and review. Remove private details first. The separate checkbox allows a quotation on this site.

**Settings → Privacy & Access → Share anonymous usage counts** is off by default. Filetile asks once after Quick Start. A previous refusal is respected, and earlier consent does not cover the new counts. If enabled, the developer’s Products Insights counts first participation, activity per UTC day, Monday-based week and calendar month, returns on days 1, 3, 7, 14 and 30, app version and macOS major version. Counts cover splitting panes, Drop Stack, preview, creating smart folders, duplicate scans, batch rename, server mounts, update downloads and outcomes, and system-reported crashes and hangs. Up to 100 events per feature per day. Local dates and counters prevent duplicates. No paths, file names, server addresses, device IDs, logs or crash reports are sent. Turning this off stops requests.

The website counts page loads by language, broad referrer categories, demo selections and download or feedback clicks. It sends neither the referring URL nor your rating to the counter. Use **Site counts** in the footer to opt out in this browser. Do Not Track and Global Privacy Control also disable counting. The site and app settings are independent. The browser stores the UTC date, first source or campaign category and download flag for daily deduplication. No visitor ID is used.

Cloudflare processes network requests, including IP addresses. Filetile stores only UTC dates, event names and totals in D1 for up to 400 days. Aggregate snapshots may be retained longer for trends. Counts cannot identify individual users or confirm installations.
