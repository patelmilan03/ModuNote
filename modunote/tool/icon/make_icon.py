"""Generate ModuNote's temporary launcher icon (Tangerine Pop) for Android + web.

Usage (from the `modunote/` folder):  python3 tool/icon/make_icon.py
Needs Pillow only. Writes PNGs straight into android/app/src/main/res and web/.
Design is drawn on a 1024-unit canvas and supersampled 4x for clean edges.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

CORAL = (255, 92, 58, 255)      # #FF5C3A
INK = (33, 27, 46, 255)         # #211B2E
PAPER = (251, 246, 236, 255)    # #FBF6EC
BUTTER = (255, 214, 102, 255)   # accent sparkle
FG_SCALE = 1.25                 # foreground fills the 66/108 adaptive safe zone
SS = 4                          # supersample factor
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")


def rot(points, deg, cx=512, cy=512):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [((x - cx) * c - (y - cy) * s + cx, (x - cx) * s + (y - cy) * c + cy) for x, y in points]


def note_layer(size, mono=False):
    """The foreground: a tilted paper note with a bold ink M and a folded corner.

    Everything lives inside the central ~62% of the canvas (Android adaptive
    safe zone is 66/108).
    """
    k = size * SS / 1024.0 * FG_SCALE
    off = size * SS * (1 - FG_SCALE) / 2  # keep it centred when scaled
    img = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def P(pts):
        return [(x * k + off, y * k + off) for x, y in pts]

    tilt = -7
    # card geometry (before tilt): 380 x 440 centred at (512, 512), fold cut top-right
    l, t, r, b = 512 - 190, 512 - 220, 512 + 190, 512 + 220
    fold = 110
    card = [(l, t), (r - fold, t), (r, t + fold), (r, b), (l, b)]
    flap = [(r - fold, t), (r, t + fold), (r - fold, t + fold)]

    # M glyph: two stems + a V, built from thick polygons (rounded by circles)
    mx0, mx1 = 512 - 112, 512 + 112
    my0, my1 = 512 - 70, 512 + 140
    sw = 56  # stroke width
    mid = ((mx0 + mx1) / 2, my1 - 20)
    segs = [((mx0, my1), (mx0, my0)), ((mx0, my0), mid), (mid, (mx1, my0)), ((mx1, my0), (mx1, my1))]

    def stroke(color, offset=(0, 0)):
        for (x1, y1), (x2, y2) in segs:
            p1 = rot([(x1 + offset[0], y1 + offset[1])], tilt)[0]
            p2 = rot([(x2 + offset[0], y2 + offset[1])], tilt)[0]
            d.line([(p1[0] * k + off, p1[1] * k + off), (p2[0] * k + off, p2[1] * k + off)], fill=color, width=int(sw * k))
        for (x, y) in [segs[0][0], segs[0][1], mid, segs[2][1], segs[3][1]]:
            px, py = rot([(x + offset[0], y + offset[1])], tilt)[0]
            rr = sw / 2 * k
            d.ellipse([px * k + off - rr, py * k + off - rr, px * k + off + rr, py * k + off + rr], fill=color)

    if mono:
        # Themed-icon silhouette: solid note shape with the M punched out.
        d.polygon(P(rot(card, tilt)), fill=(0, 0, 0, 255))
        # punch out M + fold crease
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        saved = d
        d = ImageDraw.Draw(layer)
        stroke((255, 255, 255, 255))
        d.polygon(P(rot(flap, tilt)), fill=(255, 255, 255, 255))
        d = saved
        a = img.getchannel("A")
        cut = layer.getchannel("A")
        a = Image.composite(Image.new("L", img.size, 0), a, cut)
        img.putalpha(a)
    else:
        # hard offset "sticker" shadow, then paper, fold, ink M, sparkle
        shadow = rot([(x + 26, y + 30) for x, y in card], tilt)
        d.polygon(P(shadow), fill=INK)
        d.polygon(P(rot(card, tilt)), fill=PAPER)
        d.polygon(P(rot(flap, tilt)), fill=(236, 224, 200, 255))
        stroke(INK)
        # coral dot under the M, like a cursor / record dot
        cx, cy = rot([(512, my1 + 62)], tilt)[0]
        rr = 17 * k
        d.ellipse([cx * k + off - rr, cy * k + off - rr, cx * k + off + rr, cy * k + off + rr], fill=CORAL)

    return img.resize((size, size), Image.LANCZOS)


def with_bg(fg, bg, rounded=None, circle=False):
    size = fg.size[0]
    base = Image.new("RGBA", fg.size, bg)
    base.alpha_composite(fg)
    if rounded or circle:
        mask = Image.new("L", (size * SS, size * SS), 0)
        md = ImageDraw.Draw(mask)
        rad = size * SS // 2 if circle else int(size * SS * rounded)
        md.rounded_rectangle([0, 0, size * SS - 1, size * SS - 1], radius=rad, fill=255)
        mask = mask.resize((size, size), Image.LANCZOS)
        base.putalpha(mask)
    return base


def zoom_fg(size, scale):
    """Foreground drawn at `size` but scaled about the centre (for legacy/web tiles)."""
    big = note_layer(size)
    s = int(size * scale)
    small = big.resize((s, s), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.alpha_composite(small, ((size - s) // 2, (size - s) // 2))
    return out


def save(img, *parts, rgb=False):
    path = os.path.join(*parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    (img.convert("RGB") if rgb else img).save(path, optimize=True)


def main():
    # Android adaptive: 108dp canvas per density
    adaptive = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    legacy = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for dens, px in adaptive.items():
        save(note_layer(px), RES, f"mipmap-{dens}", "ic_launcher_foreground.png")
        save(note_layer(px, mono=True), RES, f"mipmap-{dens}", "ic_launcher_monochrome.png")
    for dens, px in legacy.items():
        # pre-Android-8 fallback: rounded coral tile; card fills more of the tile
        tile = with_bg(zoom_fg(px, 1.16), CORAL, rounded=0.22)
        save(tile, RES, f"mipmap-{dens}", "ic_launcher.png")

    # web / PWA
    for px in (192, 512):
        save(with_bg(zoom_fg(px, 1.16), CORAL, rounded=0.22), ROOT, "web", "icons", f"Icon-{px}.png")
        save(with_bg(zoom_fg(px, 1.0), CORAL), ROOT, "web", "icons", f"Icon-maskable-{px}.png")
    save(with_bg(zoom_fg(32, 1.2), CORAL, rounded=0.22).resize((32, 32), Image.LANCZOS), ROOT, "web", "favicon.png")

    # preview sheet (not committed): /tmp/iconwork
    if len(sys.argv) > 1:
        out = sys.argv[1]
        os.makedirs(out, exist_ok=True)
        master = with_bg(zoom_fg(1024, 1.16), CORAL, rounded=0.22)
        master.save(os.path.join(out, "master.png"))
        circ = with_bg(note_layer(1024), CORAL, circle=True)
        circ.save(os.path.join(out, "adaptive-circle.png"))
        sq = with_bg(note_layer(1024), CORAL, rounded=0.3)
        sq.save(os.path.join(out, "adaptive-squircle.png"))
        mono = with_bg(note_layer(1024, mono=True), (30, 30, 30, 255), circle=True)
        mono.save(os.path.join(out, "mono.png"))


if __name__ == "__main__":
    main()
