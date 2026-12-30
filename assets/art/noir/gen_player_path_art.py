"""Art of the screen «Путь игрока» (src/game/scenes/lobby/path): python assets/art/noir/gen_player_path_art.py
Drawn from numbers in px of the approved mock (934 wide), saved at K px per mock px (1 mock px = 0.7709 design px).
panel, card_<height>, preview_<height>, range, row, button = frames of fixed sizes, never stretched · octagon, round = marks of levels · now + now_glow = «Вы здесь» · axis = the
gold line of the path (stretched) · divider = an empty level · column = between two prizes · lock, tick, chevron, go =
states · fan = under the title · rule = lines beside the goal · shell = engraving of the cloth · glow = light behind a prize ·
scene_mask, portrait_mask = soft edges of the city and the person."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).parent / "player_path"
K = 1.5
S = 6  # supersampling of the shapes
DARK, MID, LIGHT = np.array([146, 92, 32.]), np.array([222, 164, 72.]), np.array([255, 236, 172.])
INK = np.array([0, 17, 15.])


class Sheet:
    """A picture of w × h mock px, painted by masks."""

    def __init__(self, w, h):
        self.w, self.h = round(w * K), round(h * K)
        self.rgb, self.a = np.zeros((self.h, self.w, 3)), np.zeros((self.h, self.w))
        self.y, self.x = np.mgrid[0:self.h, 0:self.w] / K

    def poly(self, points, blur=0.0):
        image = Image.new("L", (self.w * S, self.h * S))
        ImageDraw.Draw(image).polygon([(x * K * S, y * K * S) for x, y in points], fill=255)
        return self._mask(image, blur)

    def disc(self, cx, cy, r):
        return np.clip((r - np.hypot(self.x - cx, self.y - cy)) * K + .5, 0, 1)

    def round(self, x0, y0, x1, y1, r):
        dx = np.maximum(np.maximum(x0 + r - self.x, self.x - x1 + r), 0)
        dy = np.maximum(np.maximum(y0 + r - self.y, self.y - y1 + r), 0)
        inner = np.minimum(np.minimum(self.x - x0, x1 - self.x), np.minimum(self.y - y0, y1 - self.y))
        return np.clip(np.where((dx > 0) & (dy > 0), r - np.hypot(dx, dy), inner) * K + .5, 0, 1)

    def line(self, points, width):
        image = Image.new("L", (self.w * S, self.h * S))
        ImageDraw.Draw(image).line([(x * K * S, y * K * S) for x, y in points], fill=255, width=round(width * K * S), joint="curve")
        return self._mask(image, 0)

    def _mask(self, image, blur):
        m = np.array(image.resize((self.w, self.h), Image.LANCZOS)) / 255.
        return gaussian_filter(m, blur * K) if blur else m

    def paint(self, mask, colour, alpha=1.0):
        """`colour` over what is there."""
        a = np.clip(mask * alpha, 0, 1)
        out = a + self.a * (1 - a)
        c = np.broadcast_to(colour, self.rgb.shape)
        self.rgb = np.where(out[..., None] > 0, (c * a[..., None] + self.rgb * (self.a * (1 - a))[..., None]) / np.maximum(out, 1e-6)[..., None], c)
        self.a = out

    def save(self, name):
        sheet = np.dstack([self.rgb, self.a * 255]).clip(0, 255).astype(np.uint8)
        Image.fromarray(sheet, "RGBA").save(OUT / name, quality=94, method=6, exact=True)
        print(name, sheet.shape[1], sheet.shape[0])


def metal(t):
    """0 = shade, .5 = gold, 1 = light."""
    t = np.clip(t, 0, 1)[..., None]
    return np.where(t < .5, DARK + (MID - DARK) * t * 2, MID + (LIGHT - MID) * (t - .5) * 2)


def chamfer(x0, y0, x1, y1, c, d=0.0):
    """Cut-corner outline, `d` inwards."""
    x0, y0, x1, y1, c = x0 + d, y0 + d, x1 - d, y1 - d, c - d * .586
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def frame(name, w, h, cut, line, glow, pad=10):
    s = Sheet(w + pad * 2, h + pad * 2)
    x0, y0, x1, y1 = pad, pad, pad + w, pad + h
    s.paint(s.poly(chamfer(x0, y0 + 3, x1, y1 + 3, cut), 4), (0, 6, 5), .55)
    body = s.poly(chamfer(x0, y0, x1, y1, cut))
    light = np.exp(-(((s.x - x0 - w * .55) / (w * .24)) ** 2 + ((s.y - y0) / min(h * .5, 80)) ** 2))[..., None]
    s.paint(body, np.array([1, 27, 23.]) + glow * light, .94)
    u = (s.x - x0) / w
    shine = .56 + .42 * np.exp(-((u - .55) / .26) ** 2) + .05 * np.sin(u * 23)
    s.paint(body - s.poly(chamfer(x0, y0, x1, y1, cut, line)), metal(shine))
    # The line shines onto the cloth.
    s.paint(np.clip(gaussian_filter(body - s.poly(chamfer(x0, y0, x1, y1, cut, line)), 3 * K), 0, 1), (226, 150, 52), .22)
    s.save(name)


def octagon(name, size, line, glow=False):
    pad = 6
    s = Sheet(size + pad * 2, size + pad * 2)
    c, half = pad + size / 2, size / 2
    cut = size * .3
    ring = chamfer(pad, pad, pad + size, pad + size, cut)
    s.paint(s.poly([(x, y + 3) for x, y in ring], 3), (0, 4, 4), .7)
    s.paint(s.poly(ring), INK * .6)
    # Facets: the light comes from above on the left.
    slope = ((c - s.y) * .8 + (c - s.x) * .35) / half
    s.paint(s.poly(ring) - s.poly(chamfer(pad, pad, pad + size, pad + size, cut, line)), metal(.62 + .34 * slope))
    s.paint(s.poly(chamfer(pad, pad, pad + size, pad + size, cut, .1)) - s.poly(chamfer(pad, pad, pad + size, pad + size, cut, 1.0)), metal(.86 + .3 * slope))
    r = np.hypot(s.x - c, s.y - c) / half
    s.paint(s.poly(chamfer(pad, pad, pad + size, pad + size, cut, line)), np.array([2, 34, 29.]) * np.clip(1.1 - r, 0, 1)[..., None] + INK * .75)
    s.save(name)


def marks():
    octagon("octagon.webp", 88, 4)
    s = Sheet(68, 68)
    s.paint(gaussian_filter(s.disc(34, 36, 28), 4), (0, 4, 4), .7)
    s.paint(s.disc(34, 34, 28.5), metal(.6 + .35 * (34 - s.y) / 28))
    s.paint(s.disc(34, 34, 26), INK)
    s.save("round.webp")
    s = Sheet(187, 85)
    ring = (10, 10, 177, 75, 20)
    s.paint(s.poly([(x, y + 3) for x, y in chamfer(*ring)], 3), (0, 4, 4), .7)
    s.paint(s.poly(chamfer(*ring)), metal(.62 + .34 * (42 - s.y) / 32))
    s.paint(s.poly(chamfer(*ring, 3.2)), INK)
    s.save("range.webp")
    # «Вы здесь»: a strip of turquoise light leaving the mark, and the light around the mark.
    s = Sheet(760, 72)
    u = np.clip(s.x / 760, 0, 1)
    fade = np.clip(1 - u, 0, 1) ** .95 * (.72 + .28 * np.clip(u / .25, 0, 1))
    inside = np.clip((s.y - 8) * K, 0, 1) * np.clip((64 - s.y) * K, 0, 1)
    s.paint(inside * fade, np.array([2, 112, 98.]) + np.array([4, 40, 34.]) * np.exp(-((u - .12) / .16) ** 2)[..., None], .95)
    for y in (8.6, 63.4):
        s.paint(np.clip((.9 - np.abs(s.y - y)) * K + .5, 0, 1) * np.clip(1 - u * 1.12, 0, 1) ** .7, (24, 196, 172), .9)
    s.save("now.webp")
    s = Sheet(168, 168)
    ring = chamfer(40, 40, 128, 128, 26)
    s.paint(np.clip(s.poly(ring, 14) * 1.15 + s.poly(ring, 5) * .5, 0, 1), (10, 214, 178), .85)
    s.save("now_glow.webp")


def lines():
    s = Sheet(8, 48)
    s.paint(np.clip((4 - np.abs(s.x - 4)) * K, 0, 1), (0, 8, 7), .7)
    s.paint(np.clip((3.1 - np.abs(s.x - 4)) * K + .3, 0, 1), metal(.82 - np.abs(s.x - 3.4) * .14))
    s.save("axis.webp")
    s = Sheet(740, 18)
    away = np.abs(s.x - 370)
    s.paint(np.clip((.95 - np.abs(s.y - 9)) * K + .4, 0, 1) * (away > 23) * np.clip((370 - away) / 200, 0, 1), metal(.95 - away / 700))
    s.paint(s.disc(370, 9, 6.6), metal(.78 - .3 * (s.y - 9) / 6 - .1 * (s.x - 370) / 6))
    s.save("divider.webp")
    s = Sheet(220, 6)
    s.paint(np.clip((.95 - np.abs(s.y - 3)) * K + .4, 0, 1) * np.clip(s.x / 150, 0, 1), metal(.35 + .55 * s.x / 220))
    s.save("rule.webp")
    s = Sheet(40, 184)
    s.paint(np.clip((.85 - np.abs(s.x - 20)) * K + .4, 0, 1) * np.clip(np.minimum(s.y, 184 - s.y) / 50, 0, 1), metal(np.full_like(s.x, .6)))
    blades(s, 20, 102, 46, [(0, 7, 1), (-15, 6, .82), (15, 6, .82), (-31, 5.4, .62), (31, 5.4, .62)])
    s.save("column.webp")
    s = Sheet(56, 46)
    blades(s, 28, 43, 41, [(0, 9, 1), (-23, 8.4, .93), (23, 8.4, .93), (-46, 7.8, .86), (46, 7.8, .86)])
    s.save("fan.webp")


def blades(s, cx, foot, tall, rows):
    for angle, width, share in sorted(rows, key=lambda r: -abs(r[0])):
        a = np.radians(angle)
        up, side = np.array([np.sin(a), -np.cos(a)]), np.array([np.cos(a), np.sin(a)])
        root = np.array([cx, foot])
        t = tall * share
        points = [root + up * t * .06, root + up * t * .84 + side * width / 2, root + up * t, root + up * t * .84 - side * width / 2]
        s.paint(s.poly([tuple(p + [0, .8]) for p in points], .8), (0, 6, 5), .7)
        s.paint(s.poly([tuple(p) for p in points]), metal(.98 - .55 * (s.y - foot + tall) / tall))


def states():
    s = Sheet(56, 66)
    s.paint(np.roll(gaussian_filter(s.round(4, 26, 52, 60, 5), 3), 3, 0), (0, 5, 4), .7)
    gold = metal(.86 - .32 * s.y / 62)
    s.paint(np.clip(s.round(10, 4, 46, 46, 18) - s.round(17, 11, 39, 60, 11), 0, 1) * (s.y < 30), gold)
    s.paint(s.round(4, 26, 52, 60, 5), gold)
    s.paint(s.round(4, 26, 52, 27.4, .6), LIGHT, .7)
    s.paint(np.maximum(s.disc(28, 39.5, 5), s.poly([(26, 41), (30, 41), (32.4, 51), (23.6, 51)])), (3, 30, 24))
    s.save("lock.webp")
    s = Sheet(70, 70)
    s.paint(gaussian_filter(s.disc(35, 37, 29), 3), (0, 5, 4), .5)
    s.paint(s.disc(35, 35, 29.6) - s.disc(35, 35, 26.6), (150, 222, 128))
    s.paint(s.disc(35, 35, 26.6), (1, 24, 19), .8)
    s.paint(s.line([(21.5, 34.5), (31, 44.5), (49.5, 25)], 5), (248, 234, 206))
    s.save("tick.webp")
    s = Sheet(92, 92)
    s.paint(gaussian_filter(s.disc(46, 48, 38), 3), (0, 5, 4), .5)
    s.paint(s.disc(46, 46, 39.4), metal(.52 + .3 * (46 - s.y) / 40))
    s.paint(s.disc(46, 46, 37.2), (0, 20, 17))
    s.paint(s.line([(51, 33), (38.5, 46), (51, 59)], 4), (250, 238, 212))
    s.save("back.webp")
    s = Sheet(44, 34)
    s.paint(s.line([(7, 9), (22, 24), (37, 9)], 4.6), metal(.88 - s.y / 70))
    s.save("chevron.webp")
    s = Sheet(34, 44)
    s.paint(s.line([(9, 7), (24, 22), (9, 37)], 4.6), metal(.88 - s.y / 90))
    s.save("go.webp")


def rows():
    # A run of empty levels: a thin outline, open under its mark on the left, round on the right.
    s = Sheet(722, 82)
    out = s.round(-60, 10, 712, 72, 24)
    s.paint(out, np.array([1, 27, 23.]), .7)
    s.paint(out - s.round(-60, 11.9, 710.1, 70.1, 22.4), metal(.42 + .2 * s.x / 722))
    s.save("row.webp")
    w, h, pad = 858, 130, 14
    for name, dim in (("button.webp", 1.0), ("button_pressed.webp", .86)):
        s = Sheet(w + pad * 2, h + pad * 2)
        box = (pad, pad, pad + w, pad + h)
        s.paint(gaussian_filter(s.round(*box, 24), 7), (120, 74, 16), .5)
        s.paint(s.round(*box, 24), metal(.34 + .1 * (s.y < 70)) * dim)
        s.paint(s.round(pad + 1, pad + .6, pad + w - 1, pad + h - 4.5, 23), metal(np.clip(.95 - (s.y - pad) / h * .55, 0, 1)) * dim)
        u, v = (s.x - pad) / w, (s.y - pad) / h
        sheen = .42 + .4 * np.exp(-((u + v * .22 - .62) / .1) ** 2) + .2 * np.exp(-((u + v * .22 - .23) / .13) ** 2) + .18 * np.exp(-((v - .1) / .3) ** 2)
        r = np.random.default_rng(3)
        brushed = gaussian_filter(r.standard_normal((s.h, s.w)), (.8, 34)) * .28
        face = np.array([204, 146, 48.]) + (np.array([255, 216, 122.]) - np.array([204, 146, 48.])) * np.clip(sheen + brushed, 0, 1)[..., None]
        s.paint(s.round(pad + 3.6, pad + 3.4, pad + w - 3.6, pad + h - 7, 20.5), face * dim)
        s.paint(np.clip((1.2 - np.abs(s.y - pad - h + 5.5)) * K, 0, 1) * np.clip(1 - np.abs(u - .43) / .3, 0, 1), (255, 246, 206), .9 * dim)
        s.save(name)


def halo():
    # Turquoise light around the card of the current level.
    s = Sheet(832, 225)
    ring = chamfer(40, 40, 792, 185, 20)
    s.paint(np.clip(s.poly(ring, 13) * .9 + s.poly(ring, 4) * .4, 0, 1) * (1 - s.poly(chamfer(40, 40, 792, 185, 20, 1))), (10, 214, 178), .85)
    s.save("card_glow.webp")


def cloth():
    # A fan of feathers rising from the corner: thin teal strokes, one tile for every corner (mirrored in the scene).
    s = Sheet(250, 250)
    ink = np.zeros_like(s.a)
    t = np.linspace(0, 1, 60)
    for ring, reach in enumerate((92, 150, 208)):
        for i in range(7):
            a0, a1 = np.radians(90 * i / 7), np.radians(90 * (i + 1) / 7)
            mid = (a0 + a1) / 2
            arc = [(np.cos(a0 + (a1 - a0) * v) * (reach + 24 * np.sin(np.pi * v)), np.sin(a0 + (a1 - a0) * v) * (reach + 24 * np.sin(np.pi * v))) for v in t]
            ink = np.maximum(ink, s.line(arc, 1.1))
            ink = np.maximum(ink, s.line([(np.cos(a0) * (reach - 50), np.sin(a0) * (reach - 50)), (np.cos(a0) * reach, np.sin(a0) * reach)], .9) * .8)
            ink = np.maximum(ink, s.line([(np.cos(mid) * (reach - 34), np.sin(mid) * (reach - 34)), (np.cos(mid) * (reach + 18), np.sin(mid) * (reach + 18))], .8) * .5)
    r = np.hypot(s.x, s.y)
    s.paint(ink * np.clip((236 - r) / 120, 0, 1), (22, 112, 94), .42)
    s.save("shell.webp")
    s = Sheet(220, 220)
    r = np.hypot(s.x - 110, s.y - 110) / 110
    a = np.arctan2(s.y - 110, s.x - 110)
    rays = .5 + .5 * np.sin(a * 23) * np.sin(a * 7 + 1)
    s.paint(np.clip(1 - r, 0, 1) ** 1.6 * (.72 + .28 * rays * np.clip(r * 1.6 - .4, 0, 1)), (236, 146, 44), .8)
    s.save("glow.webp")


def masks():
    s = Sheet(520, 272)
    # The city stays inside the cut corners and melts into the cloth on the right.
    body = s.poly(chamfer(0, 0, 700, 272, 31))
    s.paint(body * np.clip((500 - s.x) / 130, 0, 1), (255, 255, 255))
    s.save("scene_mask.webp")
    s = Sheet(256, 320)
    soft = np.clip((s.x - 0) / 10, 0, 1) * np.clip((256 - s.x) / 26, 0, 1)
    low = np.clip((s.y - 190) / 110, 0, 1)
    soft = soft * (1 - low) + low * np.clip(s.x / 30, 0, 1) * np.clip((256 - s.x) / 70, 0, 1)
    s.paint(soft * np.clip((320 - s.y) / 1.5, 0, 1), (255, 255, 255))
    s.save("portrait_mask.webp")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    frame("panel.webp", 885, 275, 32, 3, np.array([0, 14, 12.]))
    # A prize without and with a caption, several prizes; each also with a line at the bottom («Ещё 90 XP»).
    for tall in (105, 145, 151, 191, 225, 271):
        frame("card_%d.webp" % tall, 752, tall, 20, 2.7, np.array([2, 40, 32.]))
    for tall in (940, 1080):
        frame("preview_%d.webp" % tall, 860, tall, 40, 3.4, np.array([2, 40, 34.]))
    marks()
    lines()
    states()
    rows()
    halo()
    cloth()
    masks()
