"""Art of «Мой профиль» (src/game/scenes/lobby/account_window): python assets/art/noir/gen_profile_art.py
Drawn from numbers in px of the approved mock (852 wide, plans/progress/refs/my-profile.png), saved at K px per
mock px (1 mock px = 0.8451 design px). The portraits and the city beside these files are paintings, not made here.
emblem = octagon of the level: bevelled gold rim, cut emerald, shadow (the number is a label) · panel = double gold
frame of the path card, 9-slice · engraving = faint strands on its cloth · line = rows, 9-slice · cut =
sign-in buttons with cut corners, 9-slice · back = round button · waves = strands of the corner."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).parent / "profile"
K = 1.6
S = 5


class Sheet:
    def __init__(self, w, h):
        self.w, self.h = round(w * K), round(h * K)
        self.rgb, self.a = np.zeros((self.h, self.w, 3)), np.zeros((self.h, self.w))
        self.y, self.x = (np.mgrid[0:self.h, 0:self.w] + .5) / K

    def poly(self, points, blur=0.0):
        """Signed distance of a convex polygon → cover, soft by one pixel."""
        d = distance(self, points)[0]
        m = np.clip(d * K + .5, 0, 1)
        return gaussian_filter(m, blur * K) if blur else m

    def round(self, x0, y0, x1, y1, r):
        dx = np.maximum(np.maximum(x0 + r - self.x, self.x - x1 + r), 0)
        dy = np.maximum(np.maximum(y0 + r - self.y, self.y - y1 + r), 0)
        inner = np.minimum(np.minimum(self.x - x0, x1 - self.x), np.minimum(self.y - y0, y1 - self.y))
        return np.clip(np.where((dx > 0) & (dy > 0), r - np.hypot(dx, dy), np.minimum(inner, r)) * K + .5, 0, 1)

    def disc(self, cx, cy, r):
        return np.clip((r - np.hypot(self.x - cx, self.y - cy)) * K + .5, 0, 1)

    def strokes(self, lines, width):
        image = Image.new("L", (self.w * S, self.h * S))
        draw = ImageDraw.Draw(image)
        for points in lines:
            draw.line([(x * K * S, y * K * S) for x, y in points], fill=255, width=max(1, round(width * K * S)), joint="curve")
            r = width * K * S / 2
            for x, y in (points[0], points[-1]):
                draw.ellipse([x * K * S - r, y * K * S - r, x * K * S + r, y * K * S + r], fill=255)
        return np.array(image.resize((self.w, self.h), Image.LANCZOS)) / 255.

    def paint(self, mask, colour, alpha=1.0):
        a = np.clip(mask * alpha, 0, 1)
        out = a + self.a * (1 - a)
        c = np.broadcast_to(np.asarray(colour, float), self.rgb.shape)
        self.rgb = np.where(out[..., None] > 0, (c * a[..., None] + self.rgb * (self.a * (1 - a))[..., None]) / np.maximum(out, 1e-6)[..., None], c)
        self.a = out

    def save(self, name, quality=94):
        sheet = np.dstack([self.rgb, self.a * 255]).clip(0, 255).astype(np.uint8)
        Image.fromarray(sheet, "RGBA").save(OUT / name, quality=quality, method=6, exact=True)
        print(name, sheet.shape[1], sheet.shape[0])


def distance(s, points):
    """Inside distance of a convex clockwise polygon, the nearest edge, all of them."""
    ds = []
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        ds.append(((bx - ax) * (s.y - ay) - (by - ay) * (s.x - ax)) / np.hypot(bx - ax, by - ay))
    ds = np.stack(ds)
    return ds.min(0), ds.argmin(0), ds


def chamfer(x0, y0, x1, y1, c, d=0.0):
    x0, y0, x1, y1, c = x0 + d, y0 + d, x1 - d, y1 - d, c - d * .586
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(s, cell, seed):
    """Soft clouds 0..1."""
    raw = np.random.default_rng(seed).random((s.h, s.w))
    n = gaussian_filter(raw, cell * K, mode="reflect")
    return (n - n.min()) / (n.max() - n.min())


# Edges clockwise from the top: top, top right, right, bottom right, bottom, bottom left, left, top left.
OUTER = np.array([(250, 208, 128), (226, 168, 82), (190, 126, 48), (156, 98, 34), (214, 156, 72), (178, 116, 44), (214, 158, 78), (252, 214, 140)], float)
INNER = np.array([(150, 94, 32), (122, 74, 24), (228, 172, 88), (244, 196, 112), (252, 212, 132), (232, 178, 92), (136, 84, 28), (128, 78, 26)], float)


def emblem():
    pad, size, cut, wide = 14, 154, 43, 12.0
    s = Sheet(size + pad * 2, size + pad * 2)
    box = (pad, pad, pad + size, pad + size)
    ring = chamfer(*box, cut)
    c = pad + size / 2
    s.paint(s.poly([(x + 1, y + 5) for x, y in ring], 5), (0, 5, 4), .9)
    d, edge, ds = distance(s, ring)
    # The cut emerald: a table in the middle, eight facets around it, light from the upper left.
    clouds, veins = noise(s, 9, 4), noise(s, 3.2, 9)
    stone = np.array([3, 58, 44.]) * (.62 + .75 * clouds)[..., None]
    toward = np.array([.95, .5, .16, .1, .3, .2, .38, 1.35])
    inside, side, _ = distance(s, chamfer(*box, cut, wide))
    table_d, _, table_all = distance(s, chamfer(*box, cut, wide + 23))
    facet = np.clip(-table_d / 2.0 + .5, 0, 1)
    lit = toward[side]
    stone = stone * (1 - facet[..., None]) + (np.array([4, 66, 50.]) * (.45 + 1.05 * lit)[..., None]) * (.75 + .5 * clouds[..., None]) * facet[..., None]
    # Broken planes inside the stone, as light walks in a crystal.
    rng = np.random.default_rng(7)
    for _ in range(13):
        a, r, turn = rng.uniform(0, 6.283), rng.uniform(4, 44), rng.uniform(0, 6.283)
        px, py = c + np.cos(a) * r, c + np.sin(a) * r
        half = (s.x - px) * np.cos(turn) + (s.y - py) * np.sin(turn)
        plane = step(-.5, .5, half) * np.exp(-np.clip(half, 0, None) / rng.uniform(9, 24)) * np.exp(-np.hypot(s.x - px, s.y - py) / rng.uniform(18, 34))
        stone += np.array([26, 112, 84.]) * (plane * rng.uniform(.2, .58))[..., None]
    crack = np.exp(-(np.abs(veins - .5) / .013) ** 2) * step(.42, .8, clouds)
    stone += np.array([34, 118, 90.]) * (crack * .32)[..., None]
    # Bright arrises: between the facets and around the table.
    order = np.sort(distance(s, chamfer(*box, cut, wide))[2], 0)
    mitre = np.exp(-((order[1] - order[0]) / 1.3) ** 2) * facet
    stone += np.array([64, 158, 124.]) * (mitre * (.2 + .34 * lit))[..., None]
    stone += np.array([60, 150, 118.]) * (np.exp(-(table_d / .8) ** 2) * (.12 + .3 * lit))[..., None]
    # The lamp in the upper left corner; the light that went through comes out below on the right.
    lamp = np.hypot((s.x - (pad + 38)), (s.y - (pad + 38)) * 1.05)
    stone += np.array([112, 178, 128.]) * (np.exp(-(lamp / 20) ** 2) * .62)[..., None] + np.array([34, 116, 84.]) * (np.exp(-(lamp / 52) ** 2) * .5)[..., None]
    stone += np.array([8, 88, 64.]) * (np.exp(-(np.hypot(s.x - c - 36, s.y - c - 42) / 32) ** 2) * .55)[..., None]
    # A thin polished edge, then the shade of the rim.
    stone += np.array([64, 176, 138.]) * (np.exp(-((inside - 4.6) / .8) ** 2) * (.2 + .34 * toward[side] + .3 * (side == 4) + .16 * (side == 3)))[..., None]
    stone *= (.24 + .76 * step(0, 6.5, inside + 1.6 * (s.y - c) / 77))[..., None]
    stone *= np.array([.5, .58, .56])
    stone += np.array([120, 128, 84.]) * (np.exp(-(lamp / 17) ** 2) * .5 * step(0, 5, inside))[..., None]
    # Quiet behind the number.
    stone *= (1 - .34 * np.exp(-((s.x - c) / 40) ** 2 - ((s.y - c) / 25) ** 2))[..., None]
    s.paint(s.poly(chamfer(*box, cut, 1)), np.clip(stone, 0, 255))
    # The rim: an outer slope, a bright ridge, an inner slope.
    ridge = 7.0
    along = np.zeros_like(d)
    for i, ((ax, ay), (bx, by)) in enumerate(zip(ring, ring[1:] + ring[:1])):
        n = (bx - ax) ** 2 + (by - ay) ** 2
        along = np.where(edge == i, ((s.x - ax) * (bx - ax) + (s.y - ay) * (by - ay)) / n, along)
    brush = np.random.default_rng(3).random((8, 700))
    brush = gaussian_filter(brush, (0, 7))
    brush = ((brush - brush.mean()) / brush.std())[edge, np.clip(along * 699, 0, 699).astype(int)]
    metal = np.where((d < ridge)[..., None], OUTER[edge], INNER[edge]) * (1 + .012 * brush)[..., None]
    metal *= (.93 + .14 * np.exp(-((along - .4) / .3) ** 2))[..., None]
    two = np.sort(ds, 0)
    metal += (np.array([255, 236, 184]) - metal) * (np.exp(-((two[1] - two[0]) / 1.0) ** 2) * .42)[..., None]
    for at, half, colour, power in ((ridge, .85, (255, 238, 188), .88), (.8, .8, (255, 226, 156), .62), (wide - .9, .8, (255, 214, 134), .62)):
        metal += (np.array(colour) - metal) * (np.clip((half - np.abs(d - at)) * K + .5, 0, 1) * power)[..., None]
    for gx, gy, r, p in ((pad + cut, pad + 5, 11, .75), (pad + 5, pad + cut, 10, .7), (pad + size - cut, pad + size - 8, 13, .6), (pad + size - 6, pad + cut, 8, .45)):
        metal += (np.array([255, 248, 220]) - metal) * (np.exp(-((s.x - gx) ** 2 + (s.y - gy) ** 2) / r ** 2) * p)[..., None]
    s.paint(s.poly(ring) * (1 - np.clip((d - wide) * K + .5, 0, 1)), metal)
    s.save("emblem.webp", 97)


def gold_across(s, x0, y0, x1, y1):
    """Gold of a thin line: light above, honey below, a slow shimmer along it."""
    down = np.clip((s.y - y0) / (y1 - y0), 0, 1)[..., None]
    base = np.array([246, 200, 118.]) * (1 - down) + np.array([206, 146, 66.]) * down
    return base * (1 + .06 * np.sin((s.x - x0) / (x1 - x0) * 9))[..., None]


def panel():
    pad, w, h, cut = 14, 240, 228, 39
    s = Sheet(w + pad * 2, h + pad * 2)
    box = (pad, pad, pad + w, pad + h)
    ring = chamfer(*box, cut)
    s.paint(s.poly([(x, y + 6) for x, y in ring], 6), (0, 5, 4), .85)
    down = (s.y - pad) / h
    cloth = np.array([2, 31, 27.]) * (1.12 - .42 * down)[..., None]
    s.paint(s.poly(ring), cloth)
    d, edge, ds = distance(s, ring)
    band = 6.4
    outer = np.array([(255, 216, 138), (224, 166, 82), (204, 144, 62), (188, 126, 50), (232, 176, 92), (192, 132, 54), (232, 176, 92), (244, 196, 116)], float)[edge]
    slope = np.clip(d / band, 0, 1)[..., None]
    metal = outer * (1.06 - .3 * slope) + np.array([255, 240, 196]) * (np.exp(-((d - 1.1) / .75) ** 2) * .34)[..., None]
    metal = metal + (np.array([120, 74, 24]) - metal) * (step(4.3, 6.4, d) * .62)[..., None]
    two = np.sort(ds, 0)
    metal += (np.array([255, 236, 184]) - metal) * (np.exp(-((two[1] - two[0]) / 1.0) ** 2) * .35)[..., None]
    # Shade the frame throws on the cloth, then the thin inner line with its own.
    s.paint(s.poly(ring) * np.exp(-np.clip(d - band, 0, None) / 3.4), (0, 9, 8), .85)
    s.paint(s.poly(ring) * (1 - np.clip((d - band) * K + .5, 0, 1)), metal)
    line = lambda at, half: np.clip((half - np.abs(d - at)) * K + .5, 0, 1)
    s.paint(line(12.9, 1.0), (0, 8, 7), .8)
    s.paint(line(11.4, .95), gold_across(s, *box) * 1.02)
    s.save("panel.webp", 97)


def strands(s, paths, colour, power, width=.62):
    m = s.strokes(paths, width)
    s.paint(m, colour, power)


def engraving():
    """Two sheaves of strands, as if pressed into the cloth: under the arrow and around the emblem."""
    s = Sheet(798, 204)
    paths = []
    for i in range(38):
        t = np.linspace(0, 1, 60)
        u = i / 37
        angle = -2.45 + 3.7 * t + .12 * np.sin(t * 9 + i)
        r = 46 + 118 * u + 9 * np.sin(t * 7 + i * .55)
        paths.append(list(zip(604 + np.cos(angle) * r * 1.12, 96 + np.sin(angle) * r)))
    for i in range(20):
        t = np.linspace(0, 1, 50)
        paths.append(list(zip(-20 + t * 330, 196 - i * 5.4 * (1 - t * .7) - 46 * np.sin(t * 3.1 + i * .09) * (.4 + i / 26))))
    fade = np.clip(.35 + .65 * step(330, 600, s.x) + .4 * (1 - step(60, 260, s.x)), 0, 1)
    m = s.strokes(paths, .6)
    s.paint(np.roll(m, 1, 0) * fade, (0, 6, 6), .55)
    s.paint(m * fade, (26, 98, 82), .42)
    s.save("engraving.webp", 90)


def row(name, w, h, corner, cut):
    pad = 5
    s = Sheet(w + pad * 2, h + pad * 2)
    box = (pad, pad, pad + w, pad + h)
    if cut:
        outer = s.poly(chamfer(*box, corner))
        inner, deep = s.poly(chamfer(*box, corner, 1.9)), s.poly(chamfer(*box, corner, 3.6))
        shade = s.poly([(x, y + 2) for x, y in chamfer(*box, corner)], 2)
    else:
        x0, y0, x1, y1 = box
        outer = s.round(*box, corner)
        inner = s.round(x0 + 1.9, y0 + 1.9, x1 - 1.9, y1 - 1.9, corner - 1.9)
        deep = s.round(x0 + 3.6, y0 + 3.6, x1 - 3.6, y1 - 3.6, corner - 3.6)
        shade = gaussian_filter(s.round(x0, y0 + 2, x1, y1 + 2, corner), 2 * K)
    s.paint(shade, (0, 4, 4), .55)
    down = np.clip((s.y - pad) / h, 0, 1)[..., None]
    body = np.array([2, 27, 24.]) * (1.12 - .5 * down)
    s.paint(outer, body)
    s.paint(inner - deep, (0, 8, 7), .7)
    s.paint(outer - inner, gold_across(s, *box) * .98)
    s.save(name, 97)


def disc(name):
    s = Sheet(84, 84)
    c, r = 42, 34.5
    s.paint(gaussian_filter(s.disc(c, c + 2, r), 3 * K), (0, 4, 4), .75)
    s.paint(s.disc(c, c, r), (1, 19, 17))
    slope = np.clip(.5 + (c - s.y) / r * .4 + (c - s.x) / r * .16, 0, 1)[..., None]
    gold = np.array([194, 134, 58.]) * (1 - slope) + np.array([255, 216, 138.]) * slope
    s.paint(s.disc(c, c, r) - s.disc(c, c, r - 2.5), gold)
    s.paint(s.disc(c, c, r - 2.5) - s.disc(c, c, r - 4), (0, 8, 7), .7)
    mark = [[(47.6, 28.6), (34.6, 42), (47.6, 55.4)]]
    s.paint(gaussian_filter(np.roll(s.strokes(mark, 4.6), 2, 0), 1.2 * K), (0, 4, 4), .8)
    s.paint(s.strokes(mark, 4.6), np.array([250, 208, 128.]) * (1.06 - .18 * np.clip((s.y - 28) / 28, 0, 1))[..., None])
    s.save(name, 97)


def waves():
    """Strands that flow from the lower left corner; turned around for the other corners."""
    s = Sheet(220, 190)
    paths = []
    for i in range(24):
        t = np.linspace(0, 1, 70)
        x = -6 + t * (222 - i * 1.5)
        y = 20 + i * 5.2 + (150 - i * 4.1) * step(.02, .95, t) + 7 * np.sin(t * 8 + i * .33) * (1 - t)
        paths.append(list(zip(x, y)))
    fade = (1 - step(90, 214, s.x)) * step(8, 60, s.y) * (1 - step(140, 186, s.y))
    s.paint(s.strokes(paths, .8) * fade, (34, 108, 92), .46)
    s.save("waves.webp", 90)


if __name__ == "__main__":
    emblem()
    panel()
    engraving()
    row("line.webp", 90, 87, 15, False)
    row("cut.webp", 90, 103, 14, True)
    disc("back.webp")
    waves()
