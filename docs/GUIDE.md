# Filetile file management guide

[Project home](../README.md) · [简体中文](GUIDE.zh-CN.md)

## Try a two-pane workflow

| What you want to do | How to do it |
| --- | --- |
| See a folder and its contents together | In **List View**, click the triangle beside a folder. Use **View → Expand All Folders** to open the tree in the active pane. |
| Customize list columns | Right-click the header to choose columns such as Tags. Each tab remembers visibility, order and widths separately for each folder; other panes keep their own layout, even for the same folder. |
| Put another folder alongside it | Right-click empty space and choose **Split Vertically (Left / Right)**. Choose **Split Horizontally (Top / Bottom)** to stack panes instead. Each pane has its own tabs. |
| Rearrange your workspace | Drag the grip at the start of a tab bar. Drop in another pane’s center to swap, or at its edge to move there. Closing a pane’s last tab closes that pane. |
| Go to a path or find a file | Click the blank area of the path bar to edit the full path; Tab completes a suggestion. The magnifying glass searches by name, kind, extension, date and size, optionally including subfolders. |
| Inspect an item without opening it | Select it and press **Space**. Press Space again to close. For details that stay visible as you browse, use the information panel button at the right edge of the toolbar. |

A window supports up to 16 panes. Tabs, folder locations and split proportions restore across launches. Open a separate window with **⌘N** or another tab in the current pane with **⌘T**.

Use **Go** to move back (⌘[), forward (⌘]), up to the enclosing folder (⌘↑), or directly to a path (⇧⌘G). Navigation affects only the active pane. Use **File** for actions on selected items, such as renaming, moving or compressing them. Pane splits are in **View**.

## Pick up where you left off

**Back** and **Forward** restore the tab’s selection, scroll position, expanded folders, sorting and search filters. Each tab keeps up to 64 back steps in memory. These steps disappear when the tab closes. In a deep folder, click **…** in the path bar to jump to a hidden ancestor.

In smaller panes the default list progressively hides columns to keep room for names. Long names shorten in the middle. Right-click the header to choose the columns yourself. A saved layout takes precedence over automatic sizing.

While dragging files, pause over a folder to open it or over a tab to switch to it. Hold near the top or bottom to scroll. Check the destination hint before releasing. To collect items from different locations first, drag them to **Drop Stack** in the sidebar. Hide it in **Settings → Window & Toolbar**.

A short message follows a successful file transfer or archive operation. **Undo** applies only to the indicated operation, while **Show** selects the first archive result. Right-clicking an item in either view offers the same actions for its type.

## Settings and new windows

Click the toolbar gear or choose **Filetile → Settings…** (⌘,) to open a separate window. The red close button and **⌘W** close only Settings. Reopening it restores the last category. Changes are saved immediately; a language change takes effect after relaunch.

Under **Window & Toolbar → New windows → Starting folder**, choose Home or another folder. The two-pane option also applies to new windows. Restoring a workspace or explicitly opening a folder in a new window uses that location instead. If the starting folder is missing or its disk is offline, Filetile uses Home without forgetting your choice. **Show hidden files** is under **Browsing → Files**.

## Set up the toolbar

Right-click an empty part of the toolbar to switch between **Icon Only** and **Icon and Text**, or choose **Customize Toolbar…** to add, remove or reorder actions. Captions sit below the glass controls. At a given window width, toggling captions keeps buttons in place and leaves the same actions in the overflow menu. Back/Forward and the list/icon view switch stay paired.

The **Info Panel** button at the far right keeps details visible as you browse. **Get Info** opens a separate Finder information window for the selection. Reduce Transparency and Increase Contrast use solid toolbar backgrounds.

## Smart Folders

If you review downloaded PDFs every week, save the search once:

1. Open Downloads and click the magnifying glass in the path bar. Enter `pdf` as the extension, select a modification-date range and decide whether to include subfolders.
2. Choose **Save as Smart Folder…** above the results, give it a name and save. You can also start with **New Smart Folder…** in the sidebar.
3. Open the saved name in the sidebar to see matches indexed by Spotlight in the current pane. Choose **Show in Folder** to find an original. If the search is scoped to an external disk, it resumes when the disk reconnects.

Two panes can use the same rule with independent sorting, columns and selections. **Remove Smart Folder** deletes the rule; moving a result to **Trash** moves the original file.

## File operations and format support

| Tool | What it does |
| --- | --- |
| Drag files into folders | Drag within the same volume to move, or onto a different volume to copy. Hold Option to copy or Command to move when the source allows it. |
| Organize files | Copy, cut, paste, move to a chosen folder, batch rename or create a text file from the context menu. Right-click an item or empty space and choose **Undo** to reverse the window’s last undoable file operation. Click **Recents** in the sidebar to browse recently opened files and folders in the active pane, in list or icon view. The sidebar also provides favorites, mounted volumes and Trash. Choose **New Tag…** to create a named tag without selecting a file. **All Tags** lists the seven standard tags and named tags created or encountered in Filetile, including tags hidden from the sidebar. It also discovers tags on files indexed locally by Spotlight. |
| Tag colors | Choose a swatch, use the macOS color picker, or enter a six-digit hex value such as `#28A58D`. To recolor an existing custom tag, right-click it in the sidebar or All Tags and choose **Tag Color…**. Colors are local to Filetile. Choose **Delete Tag…** to remove a custom tag from files, folders and menus. For a tag hidden in an older version, open **All Tags** to delete it. Offline or unindexed items are cleaned when Filetile finds them. Create the same tag again in Filetile to use its name again and stop this cleanup. |
| Encrypted copies | Right-click files or folders and choose **Create Encrypted Copy…**. The portable 7z archive protects contents and internal names; its own name is public. Double-click inside Filetile to decrypt beside it, or choose another folder. Existing files are kept. For daily editing or full Mac metadata, use a vault instead. |
| Encrypted vaults | Choose **File → New Vault…** to create a password-protected sparse bundle on a local or external disk. Open it from the sidebar and lock it across all windows from the path bar. Lost passwords cannot be recovered. |
| Network shares | Choose **Shared → Connect to Server**. Mount SMB, WebDAV (HTTPS or HTTP), NFS or read-only FTP, then browse the share in the current pane or under **Devices**. Paste a full address or choose a type and enter a host and path. SFTP opens a registered external client; it does not mount a volume. |
| Batch rename | Select multiple items and choose **Rename…**. Use **+** to combine the original name, parent folder, date or counter; optionally apply find and replace and change letter case. For example, use `Photo-[C]`, keep `[E]` and set the counter to three digits to preview names such as `Photo-001.jpg`. Undo restores the entire batch. |
| Add to an existing archive | In list or icon view, drop files and folders onto a ZIP, 7z, TAR.GZ, TAR.XZ or TAR to add them at the archive root. Originals remain in place. A name conflict stops the whole batch. A successful drop plays the file transfer sound once. |
| Remove from an archive | After a mistaken drop, press **⌘Z** to undo the whole batch. To remove specific files or folders instead, right-click one supported archive, choose **Manage Archive Contents…**, select entries and choose **Remove from Archive…**. Removal can also be undone during the session. |
| Compare and synchronize | Compare visible regular files by relative path, size and modification date. Review the proposed copy direction before syncing; a two-way sync is one undo step. Hidden files, package contents and empty folders are excluded. This is not a content-verified backup. |
| Crop and resize | Right-click one image and choose **Crop and Resize…**. Drag the corners, choose an aspect ratio or set the output dimensions. **Save Copy** writes a sibling file and keeps the original. |
| Convert images | Right-click images and choose **Convert To → format** to save copies beside the originals. Output formats include PNG, JPEG, HEIC, WebP, AVIF, TIFF, GIF and BMP when their encoders are available. Animated and multipage inputs export as a single still. |
| Preview | Built-in previews cover folders, ZIP listings, common text and source files, Markdown, JSON and property lists. Images, PDFs and other supported media use macOS Quick Look. A ZIP preview lists entries without extracting them. |
| Compress and extract | Choose **Compress To → ZIP, 7z, TAR.GZ, TAR.XZ or TAR** to create one archive beside the selected items, including rows inside an expanded folder. If items come from different folders, choose where to save it. Choose **Extract → Extract Here** to unpack directly beside each archive, or **Extract to Folder…** to pick one destination. Internal folders are preserved; colliding items receive a numbered name. Extract these formats, bzip2-compressed TARs and individual gzip or bzip2 files. For other encrypted formats, RAR or split archives, use **Open With** to choose a compatible installed app, or **Other…** to select one manually. |

For more tools, including duplicate detection, open **Help → Filetile Help**. The guide and keyboard shortcut reference work offline.

## First launch and folder access

**Why might macOS block the first launch?** Filetile uses the maintainer’s signing certificate and is not Developer ID signed or notarized by Apple. The **Open Anyway** exception applies to this app and appears after you try to open it. If the alert says the app is damaged or will damage your computer, do not override it. See [Apple’s guidance](https://support.apple.com/en-us/102445).

**Trash or a protected folder won’t open.** In **Filetile → Settings → Folder Access**, use **Reveal Current App** to identify the installed copy. If the location requires Full Disk Access, add that copy in **System Settings → Privacy & Security → Full Disk Access**, then quit and reopen Filetile. macOS controls these permissions.

File operations run locally. Update checks contact GitHub; the updater does not upload file contents or send a system profile. **Help → Report an Issue…** opens an editable GitHub draft with app and macOS versions. Nothing is submitted until you send it.
