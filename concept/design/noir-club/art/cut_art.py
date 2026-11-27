"""Cut placeholder art for the noir-club HTML prototype from the style-study sketches.

Run from anywhere:  python -I cut_art.py
Needs Python 3 + Pillow. Reads ../../../style-studies/noir-club/*.png, writes *.webp next to this script.
All boxes are in source-pixel coordinates (left, top, right, bottom; right/bottom exclusive).
Crops avoid baked text, buttons and gold frames; frame corners that a crop still touches are
patched by mirroring the neighbouring art over them.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

HERE = Path(__file__).resolve().parent
SRC = (HERE / "../../../style-studies/noir-club").resolve()
OUT = HERE

WEBP = dict(format="WEBP", quality=86, method=6)
SCALE = 2.0  # upscale for 2x DPR phones
PORTRAIT = 192


def load(name):
    return Image.open(SRC / name).convert("RGB")


def sharpen(im):
    return im.filter(ImageFilter.UnsharpMask(radius=1.2, percent=60, threshold=2))


def upscale(im, scale=SCALE):
    size = (round(im.width * scale), round(im.height * scale))
    return sharpen(im.resize(size, Image.LANCZOS))


def save(im, rel):
    path = OUT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, **WEBP)
    print(f"{rel}: {im.width}x{im.height}")


# --- frame-corner patches (work on a copy of the source, inside the crop box only) ---

def mirror_fill(img, box, is_bad, mirror):
    """Replace pixels where is_bad(x, y) with the source pixel at mirror(x, y)."""
    src = img.copy()
    sp, dp = src.load(), img.load()
    l, t, r, b = box
    for y in range(t, b):
        for x in range(l, r):
            if is_bad(x, y):
                mx, my = mirror(x, y)
                mx = min(max(int(round(mx)), l), r - 1)
                my = min(max(int(round(my)), t), b - 1)
                dp[x, y] = sp[mx, my]


def patch_chamfer_tl(img, box, k):
    """Top-left 45-degree chamfer: everything with x + y < k is mirrored across x + y = k."""
    mirror_fill(img, box, lambda x, y: x + y < k, lambda x, y: (k - y, k - x))


def patch_chamfer_bl(img, box, k):
    """Bottom-left 45-degree chamfer: everything with x - y < k is mirrored across x - y = k."""
    mirror_fill(img, box, lambda x, y: x - y < k, lambda x, y: (y + k, x - k))


def patch_round(img, box, cx, cy, rm, sx, sy):
    """Rounded frame corner centred at (cx, cy): pixels in the corner quadrant (sx, sy = -1/+1)
    farther than rm from the centre are mirrored radially inside rm."""
    def bad(x, y):
        dx, dy = x - cx, y - cy
        return dx * sx > 0 and dy * sy > 0 and math.hypot(dx, dy) > rm

    def mirror(x, y):
        dx, dy = x - cx, y - cy
        d = math.hypot(dx, dy)
        f = max(2 * rm - d, 0) / d
        return cx + dx * f, cy + dy * f

    mirror_fill(img, box, bad, mirror)


def round_corner(img, box, corner_x, corner_y, radius, sx, sy, inset=5):
    """Frame lines meet at (corner_x, corner_y) with a rounded corner of `radius`."""
    cx = corner_x - sx * radius
    cy = corner_y - sy * radius
    patch_round(img, box, cx, cy, radius - inset, sx, sy)


def cut(img, box, patches=()):
    work = img.copy() if patches else img
    for patch in patches:
        patch(work, box)
    return work.crop(box)


# --- portraits ---

def portrait(img, box):
    l, t, r, b = box
    side = min(r - l, b - t)
    box = (l, t, l + side, t + side)
    im = img.resize((PORTRAIT, PORTRAIT), Image.LANCZOS, box=box)
    return sharpen(im)


def soften_corners(im, inset=2.0, blur=5, dark=0.6):
    """Hide everything outside the inscribed circle (gold ring, plates): mirror the portrait
    radially over it, then blur and darken. CSS clips avatars to that circle anyway."""
    w, h = im.size
    cx, cy = (w - 1) / 2, (h - 1) / 2
    rad = min(w, h) / 2 - inset
    src = im.load()
    fill = im.copy()
    fp = fill.load()
    for y in range(h):
        for x in range(w):
            dx, dy = x - cx, y - cy
            d = math.hypot(dx, dy)
            if d > rad:
                f = max(2 * rad - d, 0) / d
                fp[x, y] = src[int(round(cx + dx * f)), int(round(cy + dy * f))]
    fill = ImageEnhance.Brightness(fill.filter(ImageFilter.GaussianBlur(blur))).enhance(dark)
    ss = 4  # supersampled, slightly feathered circle mask
    mask = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(mask).ellipse(
        ((cx - rad) * ss, (cy - rad) * ss, (cx + rad + 1) * ss, (cy + rad + 1) * ss), fill=255)
    mask = mask.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8))
    return Image.composite(im, fill, mask)


def ring_portrait(img, ring, face):
    """ring = (cx, cy, r) of the clean area inside the gold ring; face = centre of the avatar.
    The avatar circle (radius r - offset of face) stays inside the ring; corners are softened."""
    cx, cy, r = ring
    fx, fy = face
    rad = r - math.hypot(fx - cx, fy - cy)
    box = (fx - rad, fy - rad, fx + rad, fy + rad)
    im = img.resize((PORTRAIT, PORTRAIT), Image.LANCZOS, box=box)
    return soften_corners(sharpen(im))


def main():
    menu = load("menu-and-tournaments.png")
    game = load("gameplay-39-cards.png")

    # Home menu (left mockup)
    save(upscale(cut(menu, (37, 144, 609, 358))), "hero.webp")
    save(upscale(cut(menu, (48, 548, 314, 795))), "quick-4.webp")
    save(upscale(cut(menu, (331, 548, 601, 795))), "quick-6.webp")
    door = (48, 883, 348, 1090)
    save(upscale(cut(menu, door, (
        lambda im, b: patch_chamfer_tl(im, b, 946),
        lambda im, b: patch_chamfer_bl(im, b, -1025),
    ))), "tournaments-door.webp")

    # Tournaments (right mockup)
    save(upscale(cut(menu, (812, 137, 1062, 265))), "trophy.webp")
    save(upscale(cut(menu, (650, 137, 1223, 265))), "tournaments-hero.webp")
    ko4 = (663, 399, 949, 575)
    save(upscale(cut(menu, ko4, (
        lambda im, b: round_corner(im, b, 659.5, 395.5, 27, -1, -1),
        lambda im, b: round_corner(im, b, 659.5, 577.5, 27, -1, 1),
    ))), "ko-4.webp")
    ko6 = (662, 592, 949, 766)
    save(upscale(cut(menu, ko6, (
        lambda im, b: round_corner(im, b, 659.0, 588.5, 26, -1, -1),
        lambda im, b: round_corner(im, b, 659.0, 772.5, 28, -1, 1),
    ))), "ko-6.webp")

    # Portraits: gameplay avatars, (cx, cy, r) = clean disc inside the gold ring, then face centre
    save(ring_portrait(game, (139.5, 1265.5, 56.0), (138, 1261)), "portraits/p0.webp")  # Vy
    save(ring_portrait(game, (115.8, 365.3, 72.0), (118, 360)), "portraits/p1.webp")    # Ira
    save(ring_portrait(game, (438.8, 259.8, 71.5), (436, 256)), "portraits/p2.webp")    # Maks
    save(ring_portrait(game, (761.0, 365.6, 72.5), (765, 359)), "portraits/p3.webp")    # Masha
    save(ring_portrait(game, (276.9, 307.8, 70.0), (278, 304)), "portraits/p8.webp")    # Oleg
    save(ring_portrait(game, (600.0, 307.8, 70.0), (602, 302)), "portraits/p9.webp")    # Zoya -> Yana
    # Portraits from the menu group illustrations (6-player card)
    save(portrait(menu, (516, 666, 600, 750)), "portraits/p4.webp")   # Gleb: bearded man
    save(portrait(menu, (424, 665, 518, 759)), "portraits/p5.webp")   # Lena: blonde
    save(portrait(menu, (331, 569, 417, 655)), "portraits/p6.webp")   # Sasha: profile man
    save(portrait(menu, (507, 563, 597, 653)), "portraits/p7.webp")   # Nika: woman with updo

    # Lounge backdrop for the top of the table
    band = game.crop((0, 136, game.width, 540)).filter(ImageFilter.GaussianBlur(16))
    band = ImageEnhance.Brightness(band).enhance(0.55)
    r, g, b = band.split()
    band = Image.merge("RGB", (r.point(lambda v: min(255, v * 1.08)), g, b.point(lambda v: v * 0.86)))
    save(band, "lounge.webp")


if __name__ == "__main__":
    main()
