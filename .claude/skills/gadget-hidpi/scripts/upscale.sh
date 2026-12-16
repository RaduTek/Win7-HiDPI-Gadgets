#!/usr/bin/env bash
# Upscale gadget images for native 120 DPI support.
#
# Usage:  upscale.sh <gadget-dir> <image> [<image> ...]
#         images are relative to the gadget dir, e.g. images/back.png or
#         Resources/images/Green/0.png (PNG or GIF)
#
# For each image:
#   1. a 2x version is made with waifu2x and kept OUT of the gadget, in
#      <gadgets-root>/scratch/<gadget-name>/<same path>@2x.png
#      (an @2x that already exists there is reused, not regenerated, so
#      hand-made or pre-existing 2x sources win)
#   2. the 2x is scaled down to 125% of the 1x size (Lanczos, rounded to whole
#      pixels) and written next to the original as <name>_120.png (always PNG32)
#
# Environment:
#   WAIFU2X  path to waifu2x-ncnn-vulkan.exe  (default C:/tools/waifu2x/waifu2x-ncnn-vulkan.exe)
#   NOISE    waifu2x noise level -1..3          (default 0)
#   MODEL    waifu2x model folder name          (default models-cunet)
#   UPSCALER waifu2x (default) or realesrgan. Real-ESRGAN is sharper on large,
#            photo-like art but invents detail on tiny icons: use it per image.
#   REALESRGAN path to realesrgan-ncnn-vulkan.exe (default C:/tools/realesrgan/realesrgan-ncnn-vulkan.exe)
#   RMODEL   Real-ESRGAN model: realesrgan-x4plus (default), realesrgan-x4plus-anime,
#            realesr-animevideov3 (x4 models are run at 4x and Lanczos-reduced to 2x)
set -euo pipefail

WAIFU2X="${WAIFU2X:-C:/tools/waifu2x/waifu2x-ncnn-vulkan.exe}"
NOISE="${NOISE:-0}"
MODEL="${MODEL:-models-cunet}"
UPSCALER="${UPSCALER:-waifu2x}"
REALESRGAN="${REALESRGAN:-C:/tools/realesrgan/realesrgan-ncnn-vulkan.exe}"
RMODEL="${RMODEL:-realesrgan-x4plus}"

if [ $# -lt 2 ]; then
    echo "usage: $0 <gadget-dir> <image> [<image> ...]" >&2
    exit 1
fi

# ImageMagick and waifu2x are Windows programs: give them C:/... paths.
# (Git Bash does not convert a /c/... path glued to a prefix like PNG32:)
gadget=$(cygpath -m "$(cd "$1" && pwd)")
shift
name=$(basename "$gadget")
scratch=$(cygpath -m "$(cd "$gadget/.." && pwd)")/scratch/$name

work=$(cygpath -m "$(mktemp -d)")
mkdir -p "$work/in" "$work/out"
trap 'rm -rf "$work"' EXIT

# 1. collect the images that still need a 2x (flatten paths: / -> ~)
pending=0
for rel in "$@"; do
    [ -f "$gadget/$rel" ] || { echo "missing: $rel" >&2; exit 1; }
    base="${rel%.*}"
    if [ -f "$scratch/$base@2x.png" ]; then
        echo "reuse   $base@2x.png"
        continue
    fi
    key=$(echo "$base" | sed 's#/#~#g')
    magick "$gadget/$rel[0]" "PNG32:$work/in/$key.png"
    pending=$((pending + 1))
done

# 2. upscale the whole batch at once
if [ "$pending" -gt 0 ]; then
    case "$UPSCALER" in
    waifu2x)
        echo "waifu2x $pending image(s)..."
        "$WAIFU2X" -i "$work/in" -o "$work/out" -s 2 -n "$NOISE" -m "$MODEL" -f png > /dev/null 2>&1
        ;;
    realesrgan)
        rscale=4; [ "$RMODEL" = realesr-animevideov3 ] && rscale=2
        echo "realesrgan ($RMODEL) $pending image(s)..."
        "$REALESRGAN" -i "$work/in" -o "$work/out" -s "$rscale" -n "$RMODEL" -f png > /dev/null 2>&1
        ;;
    *) echo "unknown UPSCALER: $UPSCALER" >&2; exit 1 ;;
    esac
    for f in "$work/out"/*.png; do
        key=$(basename "$f" .png)
        base=$(echo "$key" | sed 's#~#/#g')
        mkdir -p "$(dirname "$scratch/$base")"
        # always store exactly 2x the 1x size
        read -r w h < <(magick identify -format '%w %h\n' "$work/in/$key.png" | tr -d '\r')
        magick "$f" -filter Lanczos -resize "$((w * 2))x$((h * 2))!" "PNG32:$scratch/$base@2x.png"
        echo "made    $base@2x.png"
    done
fi

# waifu2x sometimes drops a few files from a large batch without an error:
# fail loudly so a rerun (which reuses what was made) can fill the gaps
missing=0
for rel in "$@"; do
    [ -f "$scratch/${rel%.*}@2x.png" ] || { echo "no 2x made: $rel" >&2; missing=1; }
done
[ "$missing" -eq 0 ] || { echo "some images were not upscaled - run again" >&2; exit 1; }

# 3. 125% versions next to the originals
for rel in "$@"; do
    base="${rel%.*}"
    read -r w h < <(magick identify -format '%w %h\n' "$gadget/$rel[0]" | head -1 | tr -d '\r')
    nw=$(( (w * 125 + 50) / 100 ))
    nh=$(( (h * 125 + 50) / 100 ))
    magick "$scratch/$base@2x.png" -filter Lanczos -resize "${nw}x${nh}!" "PNG32:$gadget/${base}_120.png"
    echo "wrote   ${base}_120.png (${w}x${h} -> ${nw}x${nh})"
done
