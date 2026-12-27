<h1 align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="https://doithoo.github.io/Filetile/images/filetile-dark.png?v=blue-folder"><img src="https://doithoo.github.io/Filetile/images/filetile.png?v=blue-folder" width="54" height="54" align="absmiddle" alt=""></picture> Filetile</h1>

<p align="center">
  A free, open-source multi-pane file manager for Mac.<br>
  <sub>macOS 26+ &nbsp;·&nbsp; Apple silicon</sub>
</p>

<p align="center">
  <a href="https://github.com/Doithoo/Filetile/releases/latest/download/Filetile-arm64.dmg"><img src="https://doithoo.github.io/Filetile/images/readme/en-download.svg" alt="Download Filetile for Mac (DMG)"></a>&nbsp;
  <a href="https://doithoo.github.io/Filetile/#demo-drop-stack"><img src="https://doithoo.github.io/Filetile/images/readme/en-demos.svg" alt="Watch Filetile demos"></a>
</p>

<p align="center">
  <a href="https://doithoo.github.io/Filetile/">Website</a> ·
  <a href="https://doithoo.github.io/Filetile/guide/">Guide</a> ·
  <a href="#privacy-and-data-collection">Privacy</a> ·
  <a href="https://doithoo.github.io/Filetile/changelog/">Updates</a> ·
  <a href="README.zh-CN.md" lang="zh-CN">中文</a>
</p>

<a href="https://doithoo.github.io/Filetile/#features">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://doithoo.github.io/Filetile/images/readme/en-dark-workspace.webp">
    <img src="https://doithoo.github.io/Filetile/images/readme/en-workspace.webp" alt="Filetile with Projects and Landscapes open side by side, two files in Drop Stack and a preview of Alpine.jpg on the right.">
  </picture>
</a>

## Install on your Mac

**Apple silicon · macOS 26 or later.** The published build doesn’t run on Intel Macs. You can use Filetile alongside Finder.

[Download the latest DMG](https://github.com/Doithoo/Filetile/releases/latest/download/Filetile-arm64.dmg), open it and drag **Filetile** into **Applications**. Eject the disk image, then launch Filetile from Applications.

> [!NOTE]
> Filetile is signed by the maintainer but isn’t notarized by Apple. If macOS can’t verify the developer on first launch, choose **System Settings → Privacy & Security → Open Anyway** only if you trust the download. [First launch and troubleshooting](https://doithoo.github.io/Filetile/guide/#install)

Choose **Filetile → Check for Updates…** or turn on automatic updates in **Settings → About & Updates**. Sparkle verifies the signature and installs the update when you quit.

## Explore Filetile

Split a window into up to [**16 panes**](https://doithoo.github.io/Filetile/#demo-panes), each with its own tabs. Drag the dividers to resize them. Filetile restores your folders, tabs and split proportions when you return.

- **[Search this Mac](https://doithoo.github.io/Filetile/#demo-search)** — Use <kbd>⌘F</kbd> to find a name or <kbd>⇧⌘F</kbd> to filter one pane. Save recurring searches as [Smart Folders](https://doithoo.github.io/Filetile/#demo-smart-folders).
- **[Pick photos in Gallery](https://doithoo.github.io/Filetile/#demo-gallery)** — Compare previews with the arrow keys. Command-click thumbnails to select a set.
- **[Browse iCloud Drive](https://doithoo.github.io/Filetile/guide/#sidebar)** — Open app folders and hover over the drive to check its root folder’s sync status.
- **[Rename a batch](https://doithoo.github.io/Filetile/#demo-rename)** — Preview names like `Trip-001.jpg` before applying them. Undo the whole batch with <kbd>⌘Z</kbd>.
- **[Prepare images](https://doithoo.github.io/Filetile/#demo-images)** — Crop a cover to a square, resize a copy or convert several images at once.
- **[Edit an archive](https://doithoo.github.io/Filetile/#demo-archives)** — Drop a missing file onto a ZIP, 7z or TAR archive. Remove a single entry if you change your mind.
- **[Compare folders](https://doithoo.github.io/Filetile/#demo-sync)** — Review differences between your Mac and an external drive, then pick a copy direction for each file.
- **[Connect to a server](https://doithoo.github.io/Filetile/#demo-servers)** — Browse mounted SMB, WebDAV and NFS shares alongside local folders.
- **[Protect files](https://doithoo.github.io/Filetile/#demo-vault)** — Work in an encrypted vault or create a password-protected 7z copy to share.

Replay **Help → Quick Start** or press <kbd>⌘K</kbd> to find an action by name.

[All 19 demos](https://doithoo.github.io/Filetile/#tour) · [Group toolbar buttons](https://doithoo.github.io/Filetile/#demo-toolbar) · [Keyboard shortcuts](https://doithoo.github.io/Filetile/guide/#shortcuts)

## Privacy and data collection

You can organize local files offline without an account. Recent file history stays on your Mac. Update checks contact GitHub. Cloud folders and network shares use the provider or server you choose.

**Anonymous app usage counts are off by default.** Filetile sends counts to the developer’s Products Insights service only if you opt in. These counts help improve features and reliability. Turn them off anytime in **Settings → Privacy & Access → Share anonymous usage counts**.

- **What’s counted** — Activity, return visits, the app version and macOS major version, feature use, operation results, crashes and hangs. For example, Filetile counts how often a batch rename succeeds or fails.
- **What’s excluded** — File contents, file names, paths, folder history, server addresses, device IDs, logs and crash reports.
- **Website** — The site separately counts page views, broad traffic sources, demo selections and clicks on download and feedback links. These counts are on by default. Turn off **Site counts** in the footer for this browser.

[Details and retention](docs/GUIDE.md#reviews-and-anonymous-counts) · [App events](Filetile/UsageCounts.swift) · [App reporting code](Filetile/Insights.swift) · [Website counting code](docs/metrics.js)

## Common questions

<details>
<summary>Does Filetile need Full Disk Access?</summary>

Not for ordinary folders. Grant access to specific locations when macOS asks. Some protected locations, such as the Trash, may require Full Disk Access. [Check folder permissions](https://doithoo.github.io/Filetile/guide/#permissions)

</details>

<details>
<summary>Can I change the language or toolbar?</summary>

Choose English, Simplified Chinese or the system language in **Settings → General**, then quit and reopen Filetile. Right-click the toolbar to group or separate buttons and choose whether to show labels. [Workspace settings](https://doithoo.github.io/Filetile/guide/#toolbar)

</details>

## Build and contribute

Filetile is built with **SwiftUI and AppKit**. On a Mac with Python 3 and Xcode 26 or later selected as the active developer directory:

```sh
git clone https://github.com/Doithoo/Filetile.git
cd Filetile
FILETILE_ADHOC_BUILD=1 python3 scripts/build.py
open .build/pro/Filetile.app
```

The first build downloads and verifies a pinned version of Sparkle. This command signs the app locally without the maintainer’s certificate. The development build shares preferences with the installed release.

Run `python3 scripts/build.py --test` for the regression suite. For bugs, include your Filetile and macOS versions, steps to reproduce, and expected and actual results. When opening a pull request against **Doithoo/Filetile**, describe the change and how you tested it.

[Report a bug or request a feature](https://github.com/Doithoo/Filetile/issues) · [Development guide (中文)](docs/DEVELOPMENT.md) · [Stability and benchmarks](docs/STABILITY.md) · [Release process](docs/UPDATES.md)

## License and credits

Filetile is an independent project maintained by [Doithoo](https://github.com/Doithoo) under the [MIT License](LICENSE). It builds on [Filetor](https://github.com/davidpraznik/Filetor) by David Praznik, who also designed the original Filetor icon. Filetile uses its own artwork.

Sparkle and optional libwebp retain their own licenses. Encrypted copies use the bundled standalone 7-Zip executable by Igor Pavlov. [7-Zip notices](Filetile/SevenZip.bundle/Contents/Resources/LICENSE.txt) · [Corresponding source](https://github.com/ip7z/7zip/releases/tag/26.06)
