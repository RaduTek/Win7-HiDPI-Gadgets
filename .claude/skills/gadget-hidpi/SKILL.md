---
name: gadget-hidpi
description: Add native 120 DPI (125%) HiDPI support to a Windows Sidebar gadget in this folder - upscale its images with waifu2x into 125% "_120" assets, turn off the host's autoscaleDPI, and make the gadget scale its own layout (JS positions, CSS, settings dialog, locale copies). Use when asked to add HiDPI / 120 DPI / upscale support to a gadget, or to "do the same upscaling process" for another gadget.
---

# Native 120 DPI support for a Sidebar gadget

The gadgets in this folder are Windows Sidebar gadgets (MSHTML/JScript). With
`<autoscaleDPI>true</autoscaleDPI>` the host zooms the 96 DPI gadget and it looks
blurry. Native support means: the host does no scaling, the gadget reads the system
DPI itself, scales its layout by `DPI / 96`, and above 96 DPI loads sharp `_120` images
(125% of the 1x size) made from 2x waifu2x upscales.

Gadgets already done, to copy from: `CPU.Gadget`, `Clock.gadget`, `iBattery.Gadget`
(JS-positioned layouts), `Calendar.Gadget`, `MediaPlayer.Gadget`, `Currency.Gadget`,
`MSNWeather.Gadget` (CSS layouts; MSNWeather also has a flyout and a zoomed settings page).

## Conventions

| What | Where |
|---|---|
| 1x original | unchanged, e.g. `images/back.png` |
| 125% image | next to it: `images/back_120.png`, always PNG32, size `round(w*1.25) x round(h*1.25)` |
| 2x source (waifu2x) | **not bundled**: `scratch/<Gadget>/<same relative path>@2x.png` (gadgets root) |
| DPI | `HKCU\Software\8GadgetPack\ForceDPI`, else `HKCU\Control Panel\Desktop\LogPixels`, else 96 |

Layout scales by the exact `dpi / 96` for any DPI; images switch to `_120` for any DPI
above 96 (stretched by the browser if DPI is not 120).

Tools: waifu2x-ncnn-vulkan at `C:\tools\waifu2x`, ImageMagick 7 (`magick`), Python with
Pillow, Node (syntax checks only).

## Step 1 - Survey the gadget

1. List all files, **including locale folders** (`de/ fr/ ja/ ru/ zh/ pt/ ...`). On those
   Windows languages the Sidebar loads the locale copy of `gadget.xml`, HTML and JS
   *instead of* the root file, so every change must reach them too (step 5).
2. Check encodings with `file`: these gadgets mix UTF-16 LE, UTF-16 BE, UTF-8 with BOM
   and ASCII, mostly CRLF. Keep each file's encoding, BOM and line endings.
3. Find which images are referenced (grep each file name over the `.html/.js/.css`).
   Skip: unused images, `icon.png`/`logo.png`/`drag.png` (gallery only), and settings
   dialog images unless the user wants them (the settings page is zoomed instead).
4. Check `images/` and `scratch/<Gadget>/` for existing 2x sources (`*@2x.png`, or an
   image that is already 2x its usual size) - ask how to treat oddities.
5. Decide the layout pattern (step 4): positions set in JS, or laid out in CSS.

## Step 2 - Make the images

```bash
bash .claude/skills/gadget-hidpi/scripts/upscale.sh <Gadget-dir> images/a.png images/b.png ...
```

The script waifu2x-es (2x, `models-cunet`, noise 0) every image that has no
`scratch/<Gadget>/...@2x.png` yet, stores the 2x there, then writes `<name>_120.png`
next to each original. It accepts subfolders and GIF sources (GIF -> `_120.png`).
Set `NOISE=-1..3` or `MODEL=` to change waifu2x settings.

`UPSCALER=realesrgan` (optional `RMODEL=realesrgan-x4plus|realesrgan-x4plus-anime|realesr-animevideov3`)
uses Real-ESRGAN-ncnn-vulkan at `C:\tools\realesrgan` instead. Keep waifu2x as the default:
in a test on MediaPlayer, Real-ESRGAN changed the colors and shapes of tiny icons (mute went
yellow or dark red, glyphs lost contrast) and the anime models flattened gradients. Use
`realesrgan-x4plus` only for large, photo-like images (e.g. `noalbumart.png`), where its edges
are crisper, and check the contact sheet.

Then look at the results: build a contact sheet and Read it.

```bash
magick montage <scratch>/a@2x.png <scratch>/b@2x.png -background '#606060' -geometry +4+4 -tile 4x sheet.png
```

### Clip overlays (magenta halo)

The Sidebar blends partly transparent HTML pixels against its magenta colour key wherever
the `g:background` / `System.Gadget.background` under them is not fully opaque. The 96 DPI
art keeps every `<img>`/CSS overlay inside the background's opaque area, but the resized
`_120` overlays spill onto its soft shadow edge -> a magenta halo inside the border. After
upscaling, clip every overlay that sits on the background (highlights, weather/state art,
opaque backing images) at its **120 DPI** position:

```bash
python .claude/skills/gadget-hidpi/scripts/clip_overlays.py --base images/bg_120.png \
    [--base images/bg-other-theme_120.png] [--offset X,Y] [--hard] images/overlay_120.png ...
```

`--offset` is the overlay's scaled position (each CSS length rounded on its own: `left:12`
+ `left:1` -> 15 + 1 = 16). `--hard` snaps alpha to 0/255 first, for overlays whose 96 DPI
art had a hard edge (Currency's opaque `base-*_.png` backing). Rerun it whenever the
`_120` overlays are regenerated.

## Step 3 - Manifest

In `gadget.xml` **and every locale `gadget.xml`**: set `<autoscaleDPI>` to `false`, or
add `<autoscaleDPI>false</autoscaleDPI>` after `<base .../>` if missing. Keep any
`<!--_locComment_text="{Locked}"-->` comment.

## Step 4 - Scale the layout

Every pixel value authored for 96 DPI must be multiplied by the scale and every image
path must pick the `_120` variant. Pick the pattern that fits.

### A. Layout set in JS (CPU, Clock, iBattery)

Add helpers (in the gadget's main JS, or a page-specific copy):

```js
var dpiScale = 1, isHD = false;
function getSystemDpi() { /* see templates/dpi.js */ }
function scalePx(n) { return Math.round(n * dpiScale); }
function px(n)      { return scalePx(n) + "px"; }
function img(name)  { return "images/" + name + (isHD ? "_120" : "") + ".png"; }
```

Compute `dpiScale = getSystemDpi() / 96; isHD = dpi > 96;` first thing at load, then
go through **every** of these:

- `document.body.style.width/height`, `g:background` `style.width/height` and `src`
  (`"url(" + img("back") + ")"`)
- every `style.left/top/width/height` literal -> `px(n)`; unitless numbers too
  (`style.left = 33` is px in quirks mode)
- every image `src` -> `img(...)`, including hover/state swaps and paths built from
  theme names; elements with fixed sizes in HTML that JS never sets (overlays,
  highlights) need sizes set in JS too
- font sizes: `px(n)`; convert `pt` to px (`n * 4/3 * dpiScale`) so they scale
- `g:image.addShadow(color, radius, alpha, x, y)`: scale radius and offsets
- `addImageObject(src, x, y)` / `addTextObject(text, font, size, color, x, y)` and
  text `width`: scale coordinates and size
- `<map><area coords>`: scale all coords once at load
- centring/adjustment constants and offsets mixed with measured values: scale the
  constant, never a value read from `offsetWidth/offsetHeight` (already device px)

### B. Layout in CSS (Calendar, MediaPlayer)

Copy `templates/dpi.js` into the gadget and load it in each page. `initDpi()` walks
every CSS rule and inline style, multiplies lengths by `dpiScale` (only changed
properties are assigned, so DXImageTransform filters stay intact), swaps
`url(images/x.png)` to `_120`, and swaps `<img src="images/...">` attributes, and scales `width`/`height` attributes on
`img/table/td/th/col` (`<img width="264">`, `<col width="44">`; not `%` or `0*`). Call it
first in `onload` (or at the top of a script placed after `<body>`). Then fix what CSS
cannot see:

- image paths in event handlers and JS strings -> `hd("images/x.png")` (or `img()`).
  Rewrite them with a regex, but never wrap a line twice (`hd(hd(...))`) - add new
  code after the regex pass, or check for it.
- JS constants: animation distances, offsets (e.g. half a thumb width), body sizes,
  inline styles in generated HTML, ActiveX `width/height` attributes, virtual-list row
  heights - wrap in `scalePx()`/`px()`.
- `g:background` attribute sizes -> inline `style` so the scaler sees them; set `src`
  from JS with `hd()`.
- **Rounding overflow**: rows of fixed-width cells can overflow after rounding (Calendar
  month grid: 7 x (19+3) = 154 > 150). Keep the cell pitch at `floor(pitch * scale)`.
- IE cannot stretch CSS background images (no `background-size` in quirks mode). At
  exactly 120 DPI the `_120` image matches; if a background must stretch, replace it
  with an absolutely positioned `<img>` with explicit size.
- CSS `zoom` on the content would blur CSS background images - don't use it for the
  main gadget surface.

### C. Settings dialogs and other secondary pages

Settings images may stay at 100%. Wrap the body content in
`<div id="settingsRoot" style="width:<body width>px">` (add `position:relative` if
there is absolutely positioned content) and at load, above 96 DPI:

```js
document.body.style.width  = Math.round(W * scale) + "px";
document.body.style.height = Math.round(H * scale) + "px";
settingsRoot.style.zoom = scale;
```

Where the page already uses the CSS scaler (pattern B), just call `initDpi()` instead.

## Step 5 - Locale copies

Diff each locale file against the root (decode with the right encoding). Usually the
locale JS is the old root file with translated `L_...` string variables:

- JS: copy the updated root file over the locale file, then put back the locale's
  `var L_... = "...";` lines. Check the result differs from root only in those lines.
- HTML: apply the same anchored edits as the root (wrapper div, handler rewrites).
- A locale file with no translated content can simply become a copy of the root.

## Step 6 - Verify

- Syntax: write a UTF-8 copy of each edited JS (and inline `<script>` blocks) to the
  scratchpad and run `node --check` on it.
- `file` every edited file: encoding, BOM and CRLF unchanged.
- grep for leftover `"images/...png"` literals and unscaled `"NNpx"` literals.
- Tell the user what to test (you cannot run the Sidebar): set
  `HKCU\Software\8GadgetPack\ForceDPI` = 120 (or use 125% scaling), reload the gadget,
  check docked/undocked, every theme/skin, hover states, rotating hands/dials pivot,
  text alignment, hit areas, settings dialog size, and at 96 DPI that nothing changed.

## Pitfalls seen so far

- **Editing files**: use Python with `encoding=` and `newline=''` (keep `\r\n`), or the
  Edit tool. `sed -i` in Git Bash silently converts CRLF to LF.
- **ImageMagick paths**: `magick in.png "PNG32:/c/Dev/..."` fails - Git Bash does not
  convert a path glued to a prefix. Use `C:/...` paths. On Windows `magick identify`
  output ends in `\r`; strip it before arithmetic.
- Palette (`P` mode) PNGs and GIFs: convert to PNG32 before waifu2x and for outputs.
- waifu2x can silently drop a few files from a big batch; `upscale.sh` now stops with
  "no 2x made" - just run it again (made 2x files are reused).
- `activity16v.png` spinners (16x288, 18 frames) have a chunk ImageMagick rejects: split
  the frames with Pillow, waifu2x each, resize each to 20x20 and stack them (20x360), and
  step `backgroundPositionY` by `scalePx(16)`.
- Flyouts: the gadget page fills the flyout document from `Flyout.onShow`; give the flyout
  page `dpi.js` and an `initDpi()` script at the end of `<body>`, and wrap every `src` the
  gadget sets on `fDoc` elements in `hd()`.
- `g:background` only redraws a new `src` if its style size goes through 0 first
  (`style.width = 0; style.height = 0; src = ...;` then the real size).
- `g:image` rotation pivots on the element centre: odd scaled sizes shift the pivot by
  up to half a pixel - acceptable.
- Hidden (`display:none`) elements report 0 for `offsetWidth`; use known sizes.
- Settings stored by users keep their values; changing a default only affects new
  installs.
