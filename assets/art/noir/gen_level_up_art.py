"""Art of the window «Новый уровень» (src/ui/dialogs/level_up): python -I gen_level_up_art.py [this folder [names of the parts…]]
Every layer is drawn from numbers, in px of the approved mock (852 wide), at the place it has there; `save` cuts out
the box of the file at SCALE px per mock px. The boxes are repeated in the scene (1 mock px = 0.8451 design px).
frame / fill = 9-slices · grain = tile · shell_* = faint engraving of the cloth · glow, rays, sparks, flash =
light, added to what is under it (black = nothing) · rim + stone = the emblem · wings · divider(_small) ·
haze (still) + city (moves behind the person, margin CITY_MARGIN) · portrait_mask, scene_mask = soft edges."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent) / "level_up"
SCALE = 1.4
CITY_MARGIN = (20, 12)
RNG = np.random.default_rng(10)


class Box:
    """A cut of the mock: pixel centres in mock px."""

    def __init__(self, x0, y0, x1, y1, scale=SCALE):
        self.at, self.scale = (x0, y0, x1, y1), scale
        self.w, self.h = round((x1 - x0) * scale), round((y1 - y0) * scale)
        self.y, self.x = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
        self.x = x0 + (self.x + .5) / scale
        self.y = y0 + (self.y + .5) / scale

    def cover(self, d):
        """Signed distance in mock px (inside > 0) → soft edge one pixel wide."""
        return np.clip(d * self.scale + .5, 0, 1)

    def line(self, a, b, half_a, half_b=None):
        """Coverage of a tapering stroke and the way along it, 0..1."""
        half_b = half_a if half_b is None else half_b
        ax, ay, bx, by = *a, *b
        dx, dy = bx - ax, by - ay
        length = np.hypot(dx, dy)
        t = ((self.x - ax) * dx + (self.y - ay) * dy) / length ** 2
        across = np.abs((self.x - ax) * dy - (self.y - ay) * dx) / length
        half = half_a + (half_b - half_a) * np.clip(t, 0, 1)
        ends = np.minimum(t, 1 - t) * length
        return self.cover(half - across) * self.cover(ends) * np.minimum(1, half * 2 * self.scale), np.clip(t, 0, 1)


def poly(box, points):
    """Inside distance of a convex polygon (clockwise on screen) and the nearest edge."""
    ds = []
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        n = np.hypot(bx - ax, by - ay)
        ds.append(((bx - ax) * (box.y - ay) - (by - ay) * (box.x - ax)) / n)
    ds = np.stack(ds)
    return ds.min(0), ds.argmin(0), ds


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    at = [s[0] for s in stops]
    return np.stack([np.interp(t, at, [s[1][i] for s in stops]) for i in range(3)], -1)


def noise(w, h, cell, octaves=1, seed=0):
    rng, out, total = np.random.default_rng(seed), np.zeros((h, w), np.float32), 0
    for o in range(octaves):
        c = max(1.0, cell / 2 ** o)
        small = rng.random((int(h / c) + 3, int(w / c) + 3), np.float32)
        big = Image.fromarray(small).resize((int(small.shape[1] * c), int(small.shape[0] * c)), Image.BICUBIC)
        out += np.asarray(big)[:h, :w] / 2 ** o
        total += 1 / 2 ** o
    return out / total


def save(name, rgb, alpha=None, quality=92):
    data = np.clip(rgb, 0, 255)
    if alpha is not None:
        data = np.dstack([data, np.clip(alpha, 0, 1) * 255])
    image = Image.fromarray((data + .5).astype(np.uint8), "RGB" if alpha is None else "RGBA")
    image.save(OUT / name, quality=quality, method=6, **({} if alpha is None else {"alpha_quality": 100}))
    print(f"{name:22} {image.size} {(OUT / name).stat().st_size // 1024} KB")


def over(rgb, alpha, colour, cover):
    """`colour` laid on a picture with alpha."""
    colour = np.broadcast_to(np.asarray(colour, np.float32), rgb.shape)
    a = cover + alpha * (1 - cover)
    out = (colour * cover[..., None] + rgb * (alpha * (1 - cover))[..., None]) / np.maximum(a, 1e-4)[..., None]
    return out, a


# ------------------------------------------------------------------ window: 17..835 × 312..1529
def outline(x0, y0, x1, y1, inset=0.0):
    """Corner cut at 45° in two parts with an upright step between them."""
    k = inset * .4142
    def corner(sx, sy, cx, cy):
        # From the horizontal edge down to the vertical one.
        pts = [(81 + k, 0), (36 + k * .9, 45 - k * .1), (36 + k * .9, 60 + k * .4), (0, 93 + k)]
        return [(cx + sx * (px + (inset if i == 3 else 0) + (inset if i in (1, 2) else 0) * .55 + (0 if i else 0)),
                 cy + sy * (py + (inset if i == 0 else 0) + (inset if i in (1, 2) else 0) * .55)) for i, (px, py) in enumerate(pts)]
    tl, tr = corner(1, 1, x0, y0), corner(-1, 1, x1, y0)
    br, bl = corner(-1, -1, x1, y1), corner(1, -1, x0, y1)
    return tl[::-1] + tr + br[::-1] + bl


def shape(box, points, blur=0.0, over_sample=4):
    s = box.scale * over_sample
    image = Image.new("L", (box.w * over_sample, box.h * over_sample))
    ImageDraw.Draw(image).polygon([((x - box.at[0]) * s, (y - box.at[1]) * s) for x, y in points], fill=255)
    if blur:
        image = image.filter(ImageFilter.GaussianBlur(blur * s))
    return np.asarray(image.resize((box.w, box.h), Image.BOX), np.float32) / 255


def window():
    # A short window: the middle of a 9-slice is stretched anyway. Margins 104 px of the mock.
    w, h, pad = 260, 260, 4
    b = Box(-pad, -pad, w + pad, h + pad)
    ring = lambda inset, size: np.clip(shape(b, outline(0, 0, w, h, inset)) - shape(b, outline(0, 0, w, h, inset + size)), 0, 1)
    rgb, a = np.zeros((b.h, b.w, 3), np.float32), np.zeros((b.h, b.w), np.float32)
    lit = step(0, 1, 1 - (b.y / h) * .55 - np.abs(b.x / w - .5) * .55)
    rgb, a = over(rgb, a, (0, 8, 8), ring(-1.2, 10.4) * .9)
    body = ramp(lit, [(0, (206, 146, 62)), (.45, (218, 158, 76)), (1, (238, 208, 136))])
    rgb, a = over(rgb, a, body, ring(0, 7.4))
    rgb, a = over(rgb, a, (253, 236, 178), ring(0, 1.9) * .92)
    rgb, a = over(rgb, a, (246, 200, 116), ring(5.6, 1.6) * .75)
    rgb, a = over(rgb, a, (0, 10, 9), ring(7.4, 8.0) * .42)
    rgb, a = over(rgb, a, (0, 8, 7), ring(14.6, 5.0) * .55)
    rgb, a = over(rgb, a, (238, 204, 130), ring(15.8, 2.5))
    save("frame.webp", rgb, a)
    fill = shape(b, outline(0, 0, w, h, 3))
    save("fill.webp", np.full((b.h, b.w, 3), 255.0), fill)
    # The shadow under the window: wide and soft, drawn small.
    s = Box(-60, -60, w + 60, h + 60, .5)
    save("shadow.webp", np.zeros((s.h, s.w, 3)), shape(s, outline(0, 6, w, h + 6), 15) * .85)


def grain():
    n = 256
    rng = np.random.default_rng(3)
    base = rng.normal(0, 1, (n, n)).astype(np.float32)
    f = np.fft.fft2(base)
    ky, kx = np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n), indexing="ij")
    k = np.hypot(kx, ky)
    leather = np.real(np.fft.ifft2(f * np.exp(-((k - .16) / .07) ** 2)))
    clouds = np.real(np.fft.ifft2(f * np.exp(-(k / .02) ** 2)))
    v = leather / leather.std() * .6 + clouds / clouds.std() * .16
    save("grain.webp", np.where(v[..., None] > 0, 150.0, 0.0) * np.array([.35, 1, .85]), np.abs(v) * .055)


def curves(b, strokes, half=.85, over_sample=3):
    """Quadratic curves (start, bend, end, power) as thin soft lines."""
    out, k = np.zeros((b.h, b.w), np.float32), b.scale * over_sample
    for (p0, p1, p2, power) in strokes:
        image = Image.new("L", (b.w * over_sample, b.h * over_sample))
        t = np.linspace(0, 1, 40)[:, None]
        line = (1 - t) ** 2 * np.array(p0) + 2 * t * (1 - t) * np.array(p1) + t * t * np.array(p2)
        ImageDraw.Draw(image).line([((x - b.at[0]) * k, (y - b.at[1]) * k) for x, y in line], fill=255, width=round(half * 2 * k), joint="curve")
        out = np.maximum(out, np.asarray(image.resize((b.w, b.h), Image.BOX), np.float32) / 255 * power)
    return out


def shells():
    """Faint art-deco shells engraved in the cloth, the left ones; the scene mirrors them."""
    side = [((156, 690), (66, 698), (42, 786), 1), ((156, 716), (78, 726), (50, 802), .9), ((150, 700), (74, 712), (48, 792), .5),
            ((80, 768), (142, 800), (156, 870), 1), ((66, 786), (126, 812), (142, 876), .9), ((40, 804), (82, 798), (126, 812), .8),
            ((42, 808), (50, 860), (66, 920), .6), ((56, 806), (72, 850), (74, 898), .8), ((78, 804), (92, 836), (90, 884), .8), ((100, 808), (116, 836), (112, 876), .7),
            ((157, 872), (74, 886), (40, 962), 1), ((157, 893), (84, 910), (54, 968), .9), ((62, 932), (58, 960), (62, 985), .5)]
    low = [((813, 1150), (730, 1176), (700, 1262), 1), ((813, 1172), (742, 1194), (715, 1264), .9), ((800, 1166), (736, 1188), (708, 1263), .4),
           ((744, 1208), (752, 1236), (770, 1262), .7), ((764, 1192), (770, 1230), (790, 1262), .7), ((786, 1180), (790, 1220), (806, 1258), .6), ((802, 1176), (806, 1200), (815, 1226), .5)]
    foot = [((191, 1421), (246, 1446), (259, 1508), 1), ((166, 1435), (222, 1452), (236, 1508), .9), ((36, 1420), (110, 1398), (191, 1424), .8), ((36, 1444), (112, 1462), (174, 1438), .8),
            ((182, 1415), (166, 1424), (156, 1456), .8), ((60, 1430), (110, 1420), (160, 1438), .5), ((44, 1452), (84, 1474), (92, 1500), .4)]
    for name, at, strokes in (("shell_side.webp", (36, 680, 166, 990), side), ("shell_low.webp", (692, 1144, 818, 1270), low), ("shell_foot.webp", (34, 1400, 270, 1512), foot)):
        b = Box(*at)
        a = curves(b, strokes)
        save(name, np.broadcast_to(np.array([20, 104, 82], np.float32), (b.h, b.w, 3)), a * .42)


# ------------------------------------------------------------------ emblem: 254..596 × 509..823
CX, CY, HW, HH, CUT_X, CUT_Y = 425.0, 666.0, 171.0, 157.0, 91.0, 86.0


def octagon(grow=0.0):
    w, h = HW + grow, HH + grow
    cx, cy = CUT_X + grow * .4142, CUT_Y + grow * .4142
    return [(CX - w + cx, CY - h), (CX + w - cx, CY - h), (CX + w, CY - h + cy), (CX + w, CY + h - cy),
            (CX + w - cx, CY + h), (CX - w + cx, CY + h), (CX - w, CY + h - cy), (CX - w, CY - h + cy)]


def rim():
    b = Box(246, 501, 604, 831)
    d, edge, ds = poly(b, octagon())
    # Light from above and a little from the right. (outer facet, inner facet) by edge: top, top right, right, …
    outer = [(253, 222, 118), (227, 159, 54), (158, 92, 10), (112, 60, 2), (138, 76, 3), (114, 60, 2), (183, 118, 31), (251, 193, 82)]
    inner = [(130, 73, 4), (98, 53, 1), (176, 112, 21), (249, 194, 84), (248, 236, 142), (234, 168, 60), (155, 88, 6), (116, 64, 2)]
    out_c, in_c = np.array(outer, np.float32)[edge], np.array(inner, np.float32)[edge]
    ridge, end = 15.6, 27.6
    # Brushed metal: fine streaks along each edge.
    pts = octagon()
    along = np.zeros_like(d)
    for i, ((ax, ay), (bx, by)) in enumerate(zip(pts, pts[1:] + pts[:1])):
        n = np.hypot(bx - ax, by - ay)
        along = np.where(edge == i, ((b.x - ax) * (bx - ax) + (b.y - ay) * (by - ay)) / n / n, along)
    streak = (noise(1024, 9, 18, 2, 5)[edge, np.clip(along * 1023, 0, 1023).astype(int)] - .5)
    across = np.clip(d / ridge, 0, 1)
    c_out = out_c * (1 + .10 * across[..., None]) + np.array([0, 8, 14]) * (across[..., None] ** 1.3) * (edge[..., None] == 0)
    inside = np.clip((d - ridge) / (end - ridge), 0, 1)
    c_in = in_c * (1.03 - .08 * inside[..., None])
    rgb = np.where((d < ridge)[..., None], c_out, c_in) * (1 + streak[..., None] * .09)
    # A sheen in the middle of the long facets, light gathering towards the corners.
    near = np.minimum(along, 1 - along)
    rgb = rgb * (.97 + .10 * np.exp(-(near / .16) ** 2))[..., None]
    lower = step(CY - 40, CY + HH, b.y)
    a = b.cover(d)
    # Edges: the ridge is almost white, the mitres are thin bright lines.
    second = np.sort(ds, 0)[1]
    mitre = np.exp(-((second - d) / 1.5) ** 2) * step(2, 6, d) * (1 - step(25, 27.6, d))
    rgb += (np.array([255, 236, 176]) - rgb) * (mitre * .75)[..., None]
    line = lambda at, half: np.clip((half - np.abs(d - at)) * b.scale + .5, 0, 1)
    rgb += (np.array([255, 250, 226]) - rgb) * (line(ridge, 1.15) * .97)[..., None]
    rgb += (np.array([255, 214, 120]) - rgb) * (line(1.2, 1.1) * (.95 - .35 * lower))[..., None]
    rgb += (np.array([226, 152, 40]) - rgb) * (line(end - 1.0, .9) * .8)[..., None]
    # Glints where the light meets a corner.
    for (gx, gy), size, power in [((CX - 78, CY - HH + 5), 13, .8), ((CX + 78, CY - HH + 5), 13, .8), ((CX - HW + 5, CY - 70), 13, .75), ((CX + HW - 5, CY - 70), 16, .7),
                                  ((CX - 70, CY + HH - 21), 13, .8), ((CX + 70, CY + HH - 21), 13, .9), ((CX, CY + HH - 22), 34, .4)]:
        g = np.exp(-(((b.x - gx) ** 2 + (b.y - gy) ** 2) / size ** 2)) * power * (d > 0)
        lum = rgb.mean(-1) / 255
        rgb += (np.array([255, 252, 232]) - rgb) * (g * (.35 + .65 * lum))[..., None]
    rgb, a = np.clip(rgb, 0, 255), a * (1 - np.clip((d - end) * b.scale + .5, 0, 1))
    # The bed of the stone: dark, with a thin cream line. Under the rim a soft contact shadow.
    base, base_a = over(np.zeros_like(rgb), np.zeros_like(a), (0, 9, 6), b.cover(d - end + 1) * (1 - np.clip((d - 37) / 6, 0, 1)) * .92)
    base, base_a = over(base, base_a, (252, 244, 186), line(33.0, 1.15))
    keep = a
    out = (rgb * keep[..., None] + base * (base_a * (1 - keep))[..., None])
    alpha = keep + base_a * (1 - keep)
    save("rim.webp", out / np.maximum(alpha, 1e-4)[..., None], alpha, 95)
    # Shadow the emblem throws on the cloth.
    s = Box(214, 480, 636, 880, .5)
    save("emblem_shadow.webp", np.zeros((s.h, s.w, 3)), shape(s, [(x, y + 9) for x, y in octagon(2)], 10) * .8)


def stone():
    """Malachite: sheaves of fine strands that sweep from the lower left to the upper right, over dark folds."""
    b = Box(280, 535, 570, 797)
    d, _, _ = poly(b, octagon())
    rng, k = np.random.default_rng(12), b.scale * 2
    size = (b.w * 2, b.h * 2)
    fold, hair = np.zeros((b.h * 2, b.w * 2), np.float32), np.zeros((b.h * 2, b.w * 2), np.float32)
    for _ in range(64):
        x, y = rng.uniform(270, 580), rng.uniform(530, 805)
        turn = np.radians(-38 + 34 * np.sin(x / 47 + 1) + rng.normal(0, 13))
        length, bow, wide = rng.uniform(55, 130), rng.uniform(-26, 26), rng.uniform(9, 26)
        ux, uy = np.cos(turn), np.sin(turn)
        t = np.linspace(0, 1, 26)
        def strand(at):
            along, across = (t - .5) * length, bow * 4 * t * (1 - t) + at * wide * np.sin(np.pi * np.clip(t * .82 + .12, 0, 1))
            return [((x + a * ux - c * uy - b.at[0]) * k, (y + a * uy + c * ux - b.at[1]) * k) for a, c in zip(along, across)]
        leaf = Image.new("L", size)
        ImageDraw.Draw(leaf).polygon(strand(-.5) + strand(.5)[::-1], fill=255)
        fold = fold * .86 + np.asarray(leaf.filter(ImageFilter.GaussianBlur(5 * k / 2)), np.float32) / 255 * rng.uniform(.05, .34)
        layer = Image.new("L", size)
        draw = ImageDraw.Draw(layer)
        for at in np.linspace(-.5, .5, rng.integers(4, 9)):
            draw.line(strand(at + rng.normal(0, .03)), fill=int(rng.uniform(40, 200)), width=2, joint="curve")
        hair = np.maximum(hair, np.asarray(layer.filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255 * rng.uniform(.35, 1))
    small = lambda v: np.asarray(Image.fromarray(v).resize((b.w, b.h), Image.BOX))
    value = .22 + small(fold) * 1.45 + small(hair) * .8
    edge = np.hypot((b.x - CX) / 150, (b.y - CY) / 140)
    value *= .72 + .5 * step(.35, .95, edge)
    rgb = ramp(value, [(0, (0, 16, 10)), (.25, (0, 38, 25)), (.5, (4, 68, 47)), (1, (30, 132, 94))])
    rgb *= (.45 + .55 * step(32, 54, d))[..., None]
    save("stone.webp", rgb, b.cover(d - 27.6), 90)


GLOW_BOX = (77, 372, 773, 960)


def glow():
    b = Box(*GLOW_BOX, .5)
    d, _, _ = poly(b, octagon())
    # Real distance outside the octagon (half planes alone would make sharp corners).
    mask = Image.fromarray((d < 0).astype(np.uint8))
    import cv2
    out = cv2.distanceTransform(np.asarray(mask), cv2.DIST_L2, 5) / b.scale
    up = step(CY + 120, CY - 110, b.y)
    light = ramp(out / 170, [(0, (95, 190, 135)), (.05, (48, 142, 106)), (.10, (24, 98, 75)), (.17, (10, 58, 45)), (.27, (4, 32, 25)), (.42, (2, 16, 13)), (.65, (1, 9, 7)), (1, (0, 0, 0))])
    rgb = light * (.10 + .90 * up)[..., None]
    for (gx, gy), power in [((CX - 80, CY - 157), 1), ((CX + 80, CY - 157), 1), ((CX - 171, CY - 72), .8), ((CX + 171, CY - 72), .8), ((CX, CY - 160), .35)]:
        g = np.exp(-((b.x - gx) ** 2 + (b.y - gy) ** 2) / 26 ** 2) * power
        rgb += np.array([56, 60, 44]) * g[..., None]
    side = step(0, 60, np.minimum(np.minimum(b.x - b.at[0], b.at[2] - b.x), np.minimum(b.y - b.at[1], b.at[3] - b.y)))
    save("glow.webp", rgb * side[..., None], None, 95)


# (inner end, outer end, half width inside, power), px of the mock ×2 from the top part (x, y - 290).
RAYS = [((690, 437), (634, 300), 2.2, .9), ((768, 437), (742, 308), 2.0, .85), ((847, 437), (847, 335), 3.4, 1.15), ((926, 437), (947, 330), 2.0, .8),
        ((1010, 437), (1064, 300), 2.2, .9), ((625, 490), (512, 296), 1.8, .85), ((575, 537), (368, 294), 2.3, 1), ((1070, 490), (1182, 305), 1.9, .85),
        ((1125, 543), (1350, 288), 2.6, 1.05), ((527, 580), (300, 370), 2.3, .95), ((503, 640), (160, 350), 1.8, .8), ((1172, 580), (1395, 366), 2.4, .95),
        ((1197, 640), (1530, 366), 1.8, .8), ((487, 688), (122, 478), 2.2, .9), ((1205, 690), (1535, 494), 2.2, .9), ((410, 735), (135, 616), 1.7, .75),
        ((1280, 735), (1590, 602), 1.7, .75), ((425, 693), (205, 588), 1.2, .45), ((1270, 690), (1490, 586), 1.2, .45)]
LIGHT_BOX = (55, 425, 795, 845)


def rays():
    b = Box(*LIGHT_BOX)
    rgb = np.zeros((b.h, b.w, 3), np.float32)
    for (ax, ay), (bx, by), half, power in RAYS:
        a, z = (ax / 2, 290 + ay / 2), (bx / 2, 290 + by / 2)
        c, t = b.line(a, z, half * .62, .3)
        colour = ramp(t, [(0, (255, 176, 66)), (.25, (232, 150, 50)), (.7, (158, 100, 34)), (1, (40, 26, 8))])
        rgb = np.maximum(rgb, colour * (c * power)[..., None])
        wide, t = b.line(a, z, half * 2.6, 1.0)
        rgb += np.array([46, 24, 4]) * (wide * (1 - t) * power * .5)[..., None]
    # Thin cool streaks between them.
    for angle in np.radians([-158, -141, -128, -113, -99, -84, -70, -56, -44, -25]):
        a = (CX + np.cos(angle) * 165, CY + np.sin(angle) * 158)
        z = (CX + np.cos(angle) * 245, CY + np.sin(angle) * 225)
        c, t = b.line(a, z, 1.0, .3)
        rgb += np.array([18, 78, 58]) * (c * (1 - t) * .7)[..., None]
    save("rays.webp", rgb, None, 95)


SPARKS = [(352, 416, 7), (388, 454, 6), (433, 487, 4), (342, 513, 4), (502, 375, 2), (599, 379, 3), (707, 373, 2), (799, 370, 2), (872, 373, 2), (978, 373, 2),
          (1092, 383, 3), (1190, 378, 2), (1357, 403, 5), (1325, 441, 4), (1296, 473, 6), (1335, 461, 2), (1330, 539, 8), (1290, 522, 2), (1394, 531, 2), (1482, 586, 3),
          (1519, 728, 3), (1470, 752, 6), (220, 593, 3), (287, 626, 3), (328, 648, 2), (183, 729, 4), (223, 752, 6), (482, 983, 7), (508, 1026, 8), (544, 1051, 5),
          (511, 1071, 4), (413, 959, 5), (430, 1034, 2), (1211, 983, 7), (1182, 1028, 8), (1147, 1066, 6), (1192, 1049, 3), (1266, 1034, 2), (1288, 936, 3)]


def sparks():
    b = Box(*LIGHT_BOX)
    rgb = np.zeros((b.h, b.w, 3), np.float32)
    for x, y, r in SPARKS:
        cx, cy, r = x / 2, 290 + y / 2, r / 2 * .95
        n, turn = 5 + RNG.integers(0, 3), RNG.random() * 6
        pts = [(cx + np.cos(turn + i * 2 * np.pi / n) * r * RNG.uniform(.75, 1.15), cy + np.sin(turn + i * 2 * np.pi / n) * r * RNG.uniform(.7, 1.1)) for i in range(n)]
        d, _, _ = poly(b, pts)
        light = .72 + .5 * np.clip(-((b.x - cx) * .5 + (b.y - cy)) / max(r, 1), -.6, 1)
        rgb = np.maximum(rgb, np.array([255, 158, 48]) * (b.cover(d) * light)[..., None])
        rgb += np.array([64, 34, 6]) * (np.exp(-((b.x - cx) ** 2 + (b.y - cy) ** 2) / (r * 2.1) ** 2) * .5)[..., None]
    save("sparks.webp", rgb, None, 95)


def flash():
    b = Box(0, 0, 256, 256, 1)
    r = np.hypot(b.x - 128, b.y - 128) / 128
    save("flash.webp", ramp(r, [(0, (255, 226, 176)), (.25, (240, 160, 76)), (.55, (122, 64, 20)), (.8, (28, 14, 4)), (1, (0, 0, 0))]))


def wings():
    """The left one, the right one is its mirror (axis 424.5)."""
    b = Box(148, 622, 258, 832)
    rgb, a = np.zeros((b.h, b.w, 3), np.float32), np.zeros((b.h, b.w), np.float32)
    y2 = lambda y: 290 + y / 2
    fade = 1 - step(735, 826, b.y)
    bars = [(157, 694), (187.5, 663), (221.5, 632)]
    for i, (x, top) in enumerate(bars):
        right = bars[i + 1][0] - 1 if i < 2 else 262
        body = b.cover(b.x - x) * b.cover(right - b.x) * b.cover(b.y - top - (0 if i < 2 else -0) - np.clip(b.x - x, 0, 99) * (0 if i < 2 else .42))
        shade = ramp((b.x - x) / max(1, right - x), [(0, (0, 30, 22)), (.5, (2, 62, 46)), (1, (0, 24, 18))])
        rgb, a = over(rgb, a, shade, body * fade * .75)
    for x, top, bottom, colour in [(207, 672, 772, (190, 170, 84)), (174, 706, 800, (24, 128, 92)), (239, 662, 780, (10, 84, 62)), (193.6, 676, 800, (10, 84, 62))]:
        c, t = b.line((x, top), (x, bottom), .85, .5)
        rgb, a = over(rgb, a, colour, c * (1 - t ** 2) * .9)
    for x, top in ((207, 671), (174, 706)):
        for sx in (-1, 1):
            c, _ = b.line((x, top + 5), (x + sx * 6.5, top - 2), .8, .4)
            rgb, a = over(rgb, a, (60, 130, 88), c * .8)
    gold = lambda t: ramp(t, [(0, (255, 214, 124)), (.35, (226, 160, 66)), (1, (150, 98, 34))])
    for i, (x, top) in enumerate(bars):
        shade, t = b.line((x + 5, top + 5), (x + 5, 826), 2.2)
        rgb, a = over(rgb, a, (0, 10, 7), shade * fade * .6)
        c, t = b.line((x, top - 2.5), (x, 826), 2.6)
        side = np.clip((b.x - x) / 2.6 * .5 + .5, 0, 1)
        rgb, a = over(rgb, a, gold(t) * (1.12 - .42 * side)[..., None], c * fade)
        end = (bars[i + 1][0] - 2, top) if i < 2 else (259, top + 15)
        c, t = b.line((x - 2.5, top), end, 2.9)
        rgb, a = over(rgb, a, gold(.1 + t * .4) * (1.1 - .3 * np.clip((b.y - top) / 5, 0, 1))[..., None], c)
    save("wings.webp", rgb, a)


def fan(b, rgb, a, cx, foot, tall, blades, spread, width):
    for i in range(blades):
        k = i - (blades - 1) / 2
        angle = np.radians(k * spread)
        far = tall * (1 - .055 * abs(k) - .05 * k * k * .5)
        ux, uy = np.sin(angle), -np.cos(angle)
        t = (b.x - cx) * ux + (b.y - foot) * uy
        side = (b.x - cx) * -uy + (b.y - foot) * ux
        half = width * np.clip(t / far, 0, 1) ** 1.05 - .4
        d = np.minimum(np.minimum(half - np.abs(side), (far - t - np.abs(side) * .8)), t - tall * .10)
        body = ramp(np.clip(t / far, 0, 1), [(0, (214, 148, 56)), (.6, (238, 182, 88)), (1, (255, 226, 150))])
        body = body * (1.06 - .22 * step(-.4, .8, side / np.maximum(half, .5)))[..., None]
        rgb, a = over(rgb, a, body, b.cover(d))
    return rgb, a


def dividers():
    b = Box(170, 836, 682, 902)
    rgb, a = np.zeros((b.h, b.w, 3), np.float32), np.zeros((b.h, b.w), np.float32)
    for x0, x1 in ((174, 394), (458, 676)):
        d = np.minimum(np.minimum(b.x - x0, x1 - b.x), 1.6 - np.abs(b.y - 870))
        soft = np.exp(-((b.y - 872.5) / 2.2) ** 2) * b.cover(np.minimum(b.x - x0, x1 - b.x))
        rgb, a = over(rgb, a, (0, 10, 9), soft * .5)
        rgb, a = over(rgb, a, ramp((b.y - 868.4) / 3.2, [(0, (250, 204, 118)), (1, (206, 146, 58))]), b.cover(d))
    rgb, a = fan(b, rgb, a, 425.5, 896.5, 55, 5, 25, 7.6)
    save("divider.webp", rgb, a)
    b = Box(524, 1130, 746, 1174)
    rgb, a = np.zeros((b.h, b.w, 3), np.float32), np.zeros((b.h, b.w), np.float32)
    for near, far in ((613, 528), (658, 742)):
        c, t = b.line((near, 1152), (far, 1152), 2.0, 1.1)
        rgb, a = over(rgb, a, ramp(t, [(0, (240, 188, 96)), (1, (200, 142, 62))]), c)
    rgb, a = fan(b, rgb, a, 635, 1168, 33, 5, 26, 4.7)
    save("divider_small.webp", rgb, a)


def emblem_fan():
    """In place of the number when rewards come without a new level."""
    b = Box(330, 580, 520, 750)
    rgb, a = fan(b, np.zeros((b.h, b.w, 3), np.float32), np.zeros((b.h, b.w), np.float32), 425, 742, 150, 7, 19, 17)
    save("emblem_fan.webp", rgb, a)


def token():
    """The emblem as a small button of the choice; needs rim.webp and stone.webp."""
    whole = Image.new("RGBA", (round(358 * SCALE), round(330 * SCALE)))
    under = Image.open(OUT / "stone.webp").convert("RGBA")
    whole.alpha_composite(under, (round(34 * SCALE), round(34 * SCALE)))
    whole.alpha_composite(Image.open(OUT / "rim.webp").convert("RGBA").resize(whole.size))
    small = np.asarray(whole.resize((136, 125), Image.LANCZOS), np.float32)
    save("token_on.webp", small[..., :3] * 1.08, small[..., 3] / 255, 95)
    grey = small[..., :3].mean(-1, keepdims=True)
    save("token.webp", (small[..., :3] * .55 + grey * .15) * .75, small[..., 3] / 255 * .95, 95)


# ------------------------------------------------------------------ reward scene: 34..560 × 880..1262
SCENE = (34, 880, 560, 1262)


def scene():
    b = Box(*SCENE, .5)
    n = noise(b.w, b.h, 46, 3, 31) - .5
    # Warm smoke behind the person, brightest at the shoulder of the city.
    g = lambda x, y, rx, ry: np.exp(-(((b.x - x) / rx) ** 2 + ((b.y - y) / ry) ** 2))
    a = .78 * g(368, 1030, 118, 125) + .45 * g(190, 1000, 150, 130) + .30 * g(430, 1160, 140, 80)
    a = np.clip(a * (1 + n * .7), 0, .92)
    save("haze.webp", ramp(a / .8, [(0, (32, 42, 34)), (.35, (66, 58, 42)), (.7, (112, 90, 60)), (1, (138, 108, 70))]), a, 92)
    b = Box(*SCENE, .5)
    side = np.minimum(b.x - b.at[0], b.at[2] - b.x)
    mask = step(0, 46, side) * step(0, 26, b.y - b.at[1]) * step(0, 60, b.at[3] - b.y)
    save("scene_mask.webp", np.full((b.h, b.w, 3), 255.0), mask)

    mx, my = CITY_MARGIN
    b = Box(SCENE[0] - mx, SCENE[1] - my, SCENE[2] + mx, SCENE[3] + my, 1.2)
    lx, ly = lambda x: x / 2, lambda y: 850 + y / 2
    rgb, a = np.zeros((b.h, b.w, 3), np.float32), np.zeros((b.h, b.w), np.float32)
    fade = 1 - step(1120, 1205, b.y + (noise(b.w, b.h, 60, 2, 41) - .5) * 50)
    rough = (noise(b.w, b.h, 5, 2, 42) - .5)
    def house(x0, x1, top, colour, power=1.0):
        nonlocal rgb, a
        d = np.minimum(np.minimum(b.x - x0, x1 - b.x), b.y - top) + rough * .8
        shade = np.array(colour, np.float32) * (1 + .25 * step(x1, x0, b.x) + rough * .16)[..., None]
        rgb, a = over(rgb, a, shade, b.cover(d) * fade * power)
    far, mid, near = (50, 50, 40), (33, 39, 33), (20, 29, 27)
    for x0, x1, top in [(300, 326, 1086), (326, 350, 1068), (374, 402, 1078), (446, 470, 1098), (486, 500, 1108), (500, 516, 1122), (516, 590, 1140),
                        (14, 44, 1168), (44, 70, 1150), (70, 96, 1132), (96, 124, 1146), (124, 160, 1160)]:
        house(x0, x1, top, far, .62)
    for x0, x1, top in [(350, 375, 1090), (374.5, 403, 1070), (452, 475, 1082), (474, 489, 1095), (489, 506, 1108), (395, 413, 1104)]:
        house(x0, x1, top, mid, .92)
    house(385, 387, 1056, mid, .9)
    for x0, x1, top in [(412.5, 446, 1039), (419, 440, 1022.5), (423, 435, 1005), (426, 432, 994)]:
        house(x0, x1, top, near, .97)
    c, _ = b.line((429, 996), (429, 957), 1.7, .4)
    rgb, a = over(rgb, a, near, c * .97)
    # Lit side of the tower, windows.
    rgb, a = over(rgb, a, (52, 56, 44), b.cover(np.minimum(np.minimum(b.x - 438, 445.5 - b.x), b.y - 1040)) * fade * .35)
    lights = [(416, 419.5, 1052, 1075, 1), (420.5, 422.6, 1052, 1075, .9), (416, 419, 1085, 1098, .9), (420, 422, 1085, 1098, .7), (415.5, 420, 1110, 1118, .75),
              (424, 427.5, 1012, 1021, .6), (430, 433, 1012, 1021, .4), (381, 390.5, 1108, 1120.5, 1), (396, 401, 1109, 1120, .9), (381, 390, 1126, 1138.5, .95),
              (396, 400.5, 1128, 1135, .8), (456, 459.5, 1116, 1130, .8), (461, 465, 1117, 1130, .75), (406, 410, 1161, 1170, .55), (357, 361, 1112, 1118, .5),
              (364, 367, 1128, 1134, .5), (480, 482.5, 1112, 1118, .4), (428, 431, 1128, 1134, .35), (435, 437.5, 1070, 1076, .35), (435, 437.5, 1096, 1102, .3)]
    for x0, x1, y0, y1, power in lights:
        d = np.minimum(np.minimum(b.x - x0, x1 - b.x), np.minimum(b.y - y0, y1 - b.y))
        bars = 1 - .55 * b.cover(.45 - np.abs((b.y - y0) % 7 - 6.4))
        rgb, a = over(rgb, a, ramp((b.y - y0) / (y1 - y0), [(0, (252, 190, 84)), (1, (206, 132, 44))]), b.cover(d) * bars * power)
        halo = np.exp(-(((b.x - (x0 + x1) / 2) / 9) ** 2 + ((b.y - (y0 + y1) / 2) / 11) ** 2)) * .16 * power
        rgb, a = over(rgb, a, (214, 146, 62), halo * (a > .3))
    save("city.webp", rgb, a)


def portrait_mask():
    """Over the whole atlas cell (192 × 240): the cut edges and the foot of the picture melt into the cloth."""
    h, w = 240, 192
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    low = step(150, 225, y)
    foot = 1 - step(186, 238, y + 10 * np.abs(x / w - .45) * 2)
    right = 1 - step(w - 5 - 26 * low, w - 1, x)
    left = step(0, 3 + 20 * low, x)
    save("portrait_mask.webp", np.full((h, w, 3), 255.0), foot * right * left)


def button():
    # The whole button: its grain and light must not be stretched.
    w, h, pad = 652, 109, 3
    b = Box(-pad, -pad, w + pad, h + pad)
    cut, rnd = 17.0, 6.0
    def inside(inset):
        dx, dy = np.minimum(b.x, w - b.x) - inset, np.minimum(b.y, h - b.y) - inset
        diagonal = (dx + dy - cut + inset * .41) / np.sqrt(2)
        q = np.stack([dx, dy, diagonal])
        return -np.log(np.exp(-q / rnd * 3.2).sum(0)) * rnd / 3.2 + .8
    d = inside(0)
    tx, ty = np.abs(b.x / w - .5) * 2, b.y / h
    speck = noise(b.w, b.h, 2.2, 2, 51) - .5
    for name, low, high, lift in (("button.webp", (222, 160, 62), (250, 204, 114), 1.0), ("button_pressed.webp", (196, 136, 48), (224, 172, 84), .97)):
        body = ramp(1 - np.clip(tx ** 1.5 * .72 + ty * .32, 0, 1), [(0, low), (.45, (236, 180, 84)), (1, high)]) * (1 + speck * .10)[..., None] * lift
        rgb, a = over(np.zeros_like(body), np.zeros_like(d), body, b.cover(d))
        edge = lambda at, half: np.clip((half - np.abs(d - at)) * b.scale + .5, 0, 1)
        top = 1 - step(.15, .6, ty)
        rgb += (np.array([206, 146, 56]) - rgb) * (edge(5.6, .8) * .5)[..., None]
        rgb += (ramp(top, [(0, (246, 204, 112)), (1, (255, 246, 196))]) - rgb) * (edge(2.6, 2.2) * (.75 + .2 * top))[..., None]
        save(name, rgb, a, 95)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    names = sys.argv[2:]
    for draw in (window, grain, shells, rim, stone, glow, rays, sparks, flash, wings, dividers, emblem_fan, token, scene, portrait_mask, button):
        if not names or draw.__name__ in names:
            draw()
