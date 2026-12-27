# Filetile release workflow

The application updates only from `Doithoo/Filetile`. The feed URL is:

```text
https://github.com/Doithoo/Filetile/releases/latest/download/appcast.xml
```

Sparkle 2.10.1 performs downloading, Ed25519 validation, installation and relaunch using native macOS components. The application uses a single shared updater for all windows. Its standard interface supplies progress, cancellation, release notes and error feedback. A single switch controls automatic checking, downloading and installation on quit. The old check preference (including legacy `autoUpdate`) migrates once to both Sparkle settings, preserving opt-outs and toolbar settings. Changes made in Sparkle’s own update dialog are reflected in the combined switch. Manual checks remain available when automatic updates are off.

The signed feed specifies an increasing numeric build, Apple Silicon hardware and macOS 26 or later. The archive is verified before extraction. Release notes are embedded as plain text. No authentication token or signing private key is shipped in the app.

## Before sharing changes

Run `python3 scripts/check_privacy.py --install` once per clone with a Git
version that supports named hooks. This preserves existing commit hooks.
Use your GitHub noreply email for both author and committer. The hooks check
staged blobs and commit messages locally; CI checks the full index after push.
Run `python3 scripts/check_privacy.py --staged` or omit the flag to check
all indexed files. Remove metadata from PNG, WebP and JPEG screenshots
and review visible filenames, paths and notifications yourself.

Release preparation and publication both check the index, notes, ZIP entries,
mounted read-only DMG contents and feed. Before contacting GitHub to publish,
the script also checks the checksum list and rendered description. Fix the
source of a finding and prepare again; do not edit signed assets in place.

## Publish the next improvement

1. Implement and review the change. Use standard `MAJOR.MINOR.PATCH` versions (for example `0.3.1` or `0.4.0`). Increment `version` and `build` in `scripts/release-config.json`; keep `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `Filetile.xcodeproj/project.xcproj` aligned. The build must be greater than the previous release, even when the visible version changes.
2. Write `docs/releases/<version>.md`. Keep release descriptions suitable for Filetile users.
3. Run `python3 scripts/build.py --test`. For updater changes, also run `python3 scripts/test-updater.py`.
4. Commit the intended source changes with an English Conventional Commit, then push the branch to `origin` (`Doithoo/Filetile`). Do not create an upstream pull request.
5. Run `python3 scripts/release.py`. It requires a clean checkout, runs regression checks, builds, verifies the application signature, creates the signed ZIP and appcast, builds a compressed read-only DMG from that same ZIP, mounts it to verify the application signature, contents and Applications shortcut, and records the source commit plus checksums under `.build/releases/<version>/`.
6. When updating the local installation, quit Filetile normally, keep a backup and install the app from the prepared archive. Verify the signature, version and build, then relaunch it before publishing.
7. Run `python3 scripts/release.py --publish`. It verifies the prepared files, signing key, pushed source commit and increasing build; uploads to a draft release; checks the uploaded assets; then makes the release public and latest. Interrupted uploads leave a draft that can be retried. Published versions are immutable: use a new version for any correction.
8. Check the public downloads against the prepared checksums and confirm the update feed points to the published build. Add the published version to the website history and rebuild the reading pages as described below.

Git commits alone do not create installable updates. Complete the release steps after each improvement that should reach the installed app. Publishing never needs access to the upstream repository and creates no pull request there.

## Website guide and release history

Edit `docs/GUIDE.md` and `docs/GUIDE.zh-CN.md` together. Keep the same stable
`<a id="…"></a>` anchors in the same order under both sets of chapter headings.
Link feature titles on both home pages to the matching guide chapters.
When refreshing workspace images, keep the sidebar, Drop Stack and status
bar visible in all layouts, languages and color schemes. Use demo files
only. Update the stack detail crops, README images, guide illustrations
and social previews together. Check the guide image dimensions in
`scripts/build_reading_pages.py` when changing a crop. For the three homepage
layouts export lossless WebP pairs at 1152 × 648 and 2304 × 1296 (`-2x`).
Check both the responsive preview and the full-size image in the zoom viewer.

Keep the README buttons and previews in `docs/images/readme/`. Both READMEs
use absolute Filetile Pages URLs to avoid GitHub Raw delivery errors.
Publish new images to Pages before linking to them. Use a new filename
when replacing cached artwork and verify both languages and appearances
on GitHub.

Each homepage demo lasts 15 seconds and uses one lossless WebP per language
and appearance. Use sample files and addresses. Keep the inline chapter strip,
`images/demo-icons.svg`, `#demo-…` anchors, feature links and localized step
templates in sync across both home pages. Link each walkthrough to the
corresponding guide chapter. Test all topics in both languages and
appearances. Keep new topic names in
`metrics/worker.mjs` in sync and run `node metrics/test.mjs` before publishing.

For the demos under `docs/images/demos/`, stack 1160 × 680 frames vertically
and center smaller sheets on transparent backgrounds. Name strips
`{en|zh-Hans}[-dark]-{topic}.webp`. Match the zero-based frame numbers,
pointer positions and highlights in `docs/tours.js` to those frames. Start
the three steps at 0, 5 and 10 seconds. Check the sheet bounds in
`docs/story.js` at phone and desktop widths, in both appearances.

The opening guide illustrations show the left and right panes of the
second frame of the files demo. Crop 480 × 344 at (200, 745) and (680, 745)
in each strip for the origin and destination images respectively.

Drop Stack uses a compact sprite instead. Capture five 1160 × 640 states:
empty stack, brief added, photo added, Exports selected, and both files
copied. In the 1640 × 1280 sprite, put the first and last states at
(0, 0) and (0, 640). Place the two 200 px sidebar crops at (1160, 0)
and (1360, 0), and the 480 px right pane before the copy at (1160, 640).
If the layout changes, check pointer positions in `docs/story.js` and
patch offsets in `docs/story.css`. Preview the demo at phone width too.

After publishing, prepend a row to `scripts/site-releases.csv` with the version
without the v prefix, the UTC publication date, an optional guide anchor,
Chinese and English summaries, then short Chinese and English titles.
Describe the actual change in each title. Leave the guide field empty
when no chapter applies. Put the main changes in two or three short
sentences for the homepage. Quote fields containing commas. This index
contains public releases only; the app still uses `docs/releases/<version>.md`.

Run `python3 scripts/build_reading_pages.py` with Pandoc 3 installed after
editing these sources or either home page's navigation or footer. Preview
with `python3 -m http.server --directory docs`. On a new version the generator
uses `gh api` to verify the tag, publication date and DMG against GitHub's latest
release, caching its byte count and SHA-256 in `scripts/site-download.json`.
Commit that file, both homepages and the four generated pages together.
All download buttons are pinned to the displayed release so the hash matches.
GitHub Pages serves them directly, without a runtime API call or a separate publishing service.
Feature only the latest installer on the homepages and in both READMEs.
Keep previous release assets intact for rollbacks, existing links and
historical download counts. Check the stable DMG and appcast links after
GitHub updates its latest-release redirect.

## Signing and settings

The release key is stored in the macOS login Keychain under the Sparkle account `com.doithoo.Filetor.personal`. Only its public key is committed in `scripts/release-config.json` and `Filetile/Info.plist`. Release signing runs on this Mac. To transfer publishing to another machine, use Sparkle's documented Keychain export/import procedure privately; never commit private keys or place them in an app bundle.

The installed bundle identifier stays `com.doithoo.Filetor.personal`. New installations use `/Applications/Filetile.app`; Sparkle may preserve a pre-existing installation filename while changing the visible product name and executable. Keep the bundle ID and signing account stable through branding changes. Repository renames must preserve the old URL redirect and verify updates from an existing installation before retiring the old address. Preferences survive replacement, including the toolbar configuration imported from the original application. The first upgrade from `0.2.0-personal.1` requires one manual replacement because that version contains no installer; subsequent releases use the application updater.

This is an Apple Silicon distribution. From 0.6.2 the application is signed with a persistent local certificate, not Developer ID signed or notarized. Its SHA-1 certificate fingerprint is pinned in `scripts/release-config.json` and the Xcode project. The designated requirement combines the bundle identifier with the exact signing certificate; it no longer depends on a release-specific code hash. `code_signing.py` verifies both the signature and the expected designated requirement, and release preparation records that requirement in its manifest. A missing Keychain identity fails the build; there is no automatic fallback to ad hoc signing. Initial installation on another Mac may require macOS approval. Release signing keys and Apple code signing identities serve different purposes.

The private key is in the maintainer’s login Keychain under **Filetor Pro Local Code Signing**. Keep this identity for future builds; back it up privately using Keychain Access before moving Macs. Do not regenerate the certificate for each version, export private keys into the repository, add broad trusted roots, or weaken the designated requirement to a bundle identifier alone. Changing signing identities requires a deliberate migration and may require new privacy consent. This certificate is intended for the current personal distribution; Developer ID and notarization remain a separate future migration.

After upgrading from 0.6.1 or earlier, remove the stale Filetile entry from Full Disk Access and add the exact installed app shown by **Reveal Current App**, then quit and reopen it. A checked switch can refer to an obsolete signature. The app does not write or reset TCC grants. When you open the combined Trash, the running GUI process records a small local report at `~/Library/Application Support/Filetile/Diagnostics/folder-access.json`: version, application path, process ID, access probe results and error codes only. No Trash filenames or contents are saved. This distinguishes real permission errors from a terminal process with different grants.

## Verification

`scripts/test-signing.py` builds two different executables with one code identity, verifies requirement continuity and rejects ad hoc replacements and tampering. This proves code identity continuity, not by itself TCC grant persistence; live macOS authorization is checked separately. The updater integration suite additionally checks ad hoc-to-certificate migration and certificate-signed updates.

`Tests/Regression.swift` covers preference migration without toolbar resets, a shared updater across windows, and restart protection for active file operations. `scripts/test-updater.py` runs disposable applications with unique bundle identifiers and a loopback feed in the macOS user temporary directory. The probes and their updater do not need access to the checkout, even if it lives in Downloads. Every launch checks the name macOS reports: **Filetile**.

The suite verifies real upgrades and relaunches with preserved preferences. Two cases exercise changes to the bundle and executable filenames: a simulated previous name and the case-only FileTile → Filetile change. It also checks silent installation on quit, rejects tampered archives and feeds, and exercises no-update and HTTP failure responses. It never replaces the installed Filetile app or writes its preference domain.

The release preparation command uses `scripts/build.py`, which embeds the full verified Sparkle framework. The Xcode project also declares the pinned package; the scripted macOS build is used to prepare releases. GitHub’s Linux preflight checks translations and release configuration; the native build, UI regression tests, signing and installer verification run separately on macOS.

## Branding and continuity

Product name and executable are defined in `scripts/release-config.json`. The native interface uses `Filetile/ProductInfo.swift`; keep Xcode product settings aligned. Published releases are titled `Filetile <version>` and offer `Filetile-arm64.dmg` for first-time installation and `Filetile-<version>-arm64.zip` for Sparkle. Keep the DMG filename stable for the README’s latest-download link; release notes link to the specific tag. For releases after 0.29.5, both downloads are listed in `SHA256SUMS`. For 0.29.5 the DMG was added after publication; its checksum is in the release description. Historical release tags and notes are retained unchanged. Use `scripts/build.py` and `scripts/release.py`; the obsolete personal-build wrappers have been removed.

Version `0.3.0` / build `3` follows `0.2.0-personal.2` / build `2`. Sparkle compares numeric builds, so the branding change does not interrupt upgrading.

Version `0.3.3` / build `6` adopts the independent repository's new name, `Doithoo/Filetor-Pro`. Versions through `0.3.2` contain the old `Doithoo/Filetor` update address and rely on GitHub's rename redirect to reach the same signed feed. Keep the old repository name unused: creating another repository at `Doithoo/Filetor` would break that redirect. Historical signed feeds and archives are retained byte-for-byte; their embedded old download URLs also use the redirect. Verify the old client's Sparkle update check as well as the new feed when changing this routing.

Version `0.17.0` / build `43` renamed Filetor Pro to FileTile. Version `0.29.5` / build `74` standardizes the spelling to Filetile. Both previous repository names must stay unused so older feeds and release downloads redirect to `Doithoo/Filetile`. Existing signed archives are not repackaged. Historical GitHub asset filenames are case-sensitive and keep their original spelling.
