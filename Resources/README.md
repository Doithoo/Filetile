# Filetile icon

Edit [Filetile.icon](../Filetile/Filetile.icon) in Icon Composer. Four SVG layers share a 1024 × 1024 canvas: Panes, Cabinet, Paper and Index. The blue front cover extends beyond the canvas so that macOS can mask it to the rounded corners without leaving a border. Keep Paper and Index together behind the cover. Define the light and dark blue backgrounds in Icon Composer and let macOS apply the outer mask and lighting.

Xcode and the command-line build both compile this source into the asset catalog and ICNS fallback. `Filetile.webp` is a flattened preview, not an input to the build.

For the website, export the default and dark macOS appearances, convert the colors to sRGB and preserve the transparent corners. Refresh `docs/images/icon.webp` and `icon-dark.webp` (256 px), `filetile.png` and `filetile-dark.png` (128 px, also used by the READMEs) and the two `social-*.png` cards together.

Browser tabs use a simplified [favicon.svg](../docs/images/favicon.svg) with the same blue tile and transparent corners. Keep the pane gaps at least two units wide on its 32-unit grid so they remain distinct at 16 px. Export the SVG at 32 × 32 with a transparent background to update the `favicon.png` fallback.

Filetile is based on David Praznik’s Filetor. Its previous releases used his original Filetor icon; this new artwork replaces it.
