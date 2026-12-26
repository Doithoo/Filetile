# Filetile icon

Edit [Filetile.icon](../Filetile/Filetile.icon) in Icon Composer. The blue file organizer carries a three-pane mark for Filetile’s split views. Its six SVG layers share a 1024 × 1024 canvas. Keep Paper, Index and File in one group to stay within the asset compiler’s four-group limit. Define the light and dark backgrounds in Icon Composer and let macOS apply the outer mask and lighting.

Xcode and the command-line build both compile this source into the asset catalog and ICNS fallback. `Filetile.webp` is a flattened preview, not an input to the build.

For the website, export the default and dark macOS appearances, convert the colors to sRGB and preserve the transparent corners. Refresh `docs/images/icon.webp` and `icon-dark.webp` (256 px), `filetile.png` and `filetile-dark.png` (128 px, also used by the READMEs) and the two `social-*.png` cards together.

Browser tabs use [favicon.svg](../docs/images/favicon.svg) without the macOS tile. Keep the pane gaps at least two units wide on its 32-unit grid so they remain distinct at 16 px. Export the SVG at 32 × 32 with a transparent background to update the `favicon.png` fallback.

Filetile is based on David Praznik’s Filetor. Its previous releases used his original Filetor icon; this new artwork replaces it.
