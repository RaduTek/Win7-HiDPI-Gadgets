"""Stop magenta halos on HTML overlays at 120 DPI.

The Sidebar blends partly transparent HTML pixels (<img>, CSS backgrounds) against its
magenta colour key wherever the gadget background under them is not fully opaque. The
96 DPI art keeps every overlay inside the background's opaque area; resizing to 125%
softens edges and shifts them by rounding, so _120 overlays spill onto the background's
soft shadow edge and show a magenta halo.

This makes every overlay pixel transparent where the background (all --base images
together) is not fully opaque, at the overlay's 120 DPI position.

Usage:
    python clip_overlays.py --base bg_120.png [--base other_120.png ...]
                            [--offset X,Y] [--hard] overlay_120.png [...]

    --offset  overlay position on the background at 120 DPI (default 0,0)
    --hard    also snap alpha to 0/255 first (for overlays whose 96 DPI art had a
              hard edge, e.g. opaque backing images)
Overlays are rewritten in place (they are generated files; rerun upscale.sh to undo).
"""
import argparse
from PIL import Image


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--base', action='append', required=True)
    ap.add_argument('--offset', default='0,0')
    ap.add_argument('--hard', action='store_true')
    ap.add_argument('overlays', nargs='+')
    a = ap.parse_args()
    ox, oy = (int(v) for v in a.offset.split(','))

    bases = [Image.open(p).convert('RGBA') for p in a.base]
    size = bases[0].size
    if any(b.size != size for b in bases):
        raise SystemExit('bases differ in size')
    pixels = [b.load() for b in bases]

    def opaque(x, y):
        if not (0 <= x < size[0] and 0 <= y < size[1]):
            return False
        return all(p[x, y][3] == 255 for p in pixels)

    for path in a.overlays:
        im = Image.open(path).convert('RGBA')
        px = im.load()
        cut = 0
        for y in range(im.size[1]):
            for x in range(im.size[0]):
                r, g, b, al = px[x, y]
                if a.hard:
                    al = 255 if al >= 128 else 0
                if al and not opaque(x + ox, y + oy):
                    al = 0
                    cut += 1
                px[x, y] = (r, g, b, al)
        im.save(path)
        print('%-40s cut %d px' % (path.replace('\\', '/').split('/')[-1], cut))


if __name__ == '__main__':
    main()
