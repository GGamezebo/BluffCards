"""Cuts `hero.webp` (Masha between the two men) into layers for the parallax of the main menu (`TiltLayers`).

    python assets/art/noir/cut_masha_layers.py

Needs what `cut_menu_layers.py` needs (rembg brings pymatting, which cuts the hair strand by strand).
Results in `menu/`, fitting each other with no shift (the sky is soft, so it is half as large): `masha_star` (she), `masha_men` (the
men and the lamp, their jackets go on behind her), `masha_city` (towers), `masha_sky` (fog with a faint far
city). The city is drawn anew over its whole width: the towers of the picture at their own places, more of
them where people hide it. Outlines below are px of the picture.
"""
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

from cut_menu_layers import OUT, disk, fill, grain, polygon

SIZE = (746, 2108)

# The jacket of the left man, which the model loses in the fog, and the fog between him and her.
SUIT = [(600,560),(657,576),(680,588),(700,601),(720,614),(742,629),(757,641),(770,652),(792,675),(812,706),(850,746),(600,746)]
FOG = [
    [(640,500),(668,534),(671,548),(671,565),(679,581),(692,595),(700,601),(680,588),(657,574),(640,556)],
    [(702,602),(718,610),(736,613),(741,627),(722,614)],
    [(746,631),(758,643),(772,649),(790,651),(806,645),(816,634),(842,707),(813,706),(793,676),(771,652)],
]
# Everything inside is hers: free lines through the fog, exact ones where she touches the men.
MASHA = [(840,0),(720,0),(655,230),(650,330),(622,400),(618,480),(645,508),(668,534),(671,548),(671,565),(679,581),
         (692,595),(702,601.5),(718,609.5),(736,612),(742,626),(752,638),(770,647),(790,649),(806,643),(816,632),(842,709),
         (820,707),(800,708),(780,711),(760,719),(745,726),(732,736),(722,746),
         (1780,746),(1776,710),(1768,684),(1755,660),(1740,641),(1720,623),(1700,610),(1670,600),(1640,596),(1610,598),
         (1580,605),(1545,619),(1520,630),(1500,640),(1492,645),(1500,624),(1508,609),(1520,596),(1528,585),(1532,570),
         (1531,555),(1526,543),(1519,530),(1555,500),(1555,0)]
# The jackets behind her: the outline and the place their colour is taken from (x, y, x, y).
JACKETS = [
    ([(700,601),(742,629),(770,652),(812,706),(850,746),(690,746),(690,601)], (640, 640, 800, 746)),
    ([(1560,512),(1524,536),(1480,566),(1440,606),(1415,660),(1400,746),(1800,746),(1800,560),(1640,500)], (1530, 545, 1760, 746)),
]

# Colour of the fog by rows, then its lights: x, y, radius x, radius y, colour.
FOG_ROWS = [(0, (10,32,40)), (100, (18,48,55)), (200, (30,62,65)), (300, (41,70,70)), (450, (46,78,76)), (600, (38,69,70)), (746, (28,58,62))]
LIGHTS = [
    (1445, 225, 115, 115, (80,60,26)), (1585, 455, 135, 95, (64,45,16)), (715, 215, 120, 95, (40,36,22)),
    (660, 335, 70, 70, (22,18,8)), (1080, 330, 420, 230, (26,22,10)), (1900, 330, 170, 150, (26,22,10)), (300, 330, 220, 150, (16,14,8)),
]
# The walls up in the clear air and down in the fog.
DARK = (0.030, 0.128, 0.150)
PALE = (0.105, 0.270, 0.275)
AMBER = (0.98, 0.74, 0.36)

# A tower: its steps (x from, x to, top), spires (x from, x to, y from, y to), lit bars (the same + how
# bright at the top and at the bottom) and the rows where it melts into the fog.
A1 = dict(steps=[(634,659,100),(627,664,118),(615,676,146),(615,690,181),(615,712,244)], spires=[(645,647.5,66,100)],
    lit=[(638.5,642.5,52,100,0,1),(640,644.5,121,132,1,1),(639.5,645.5,141,166,1,0.7),(664.5,671,203,245,1,1),(665,671,245,275,0.6,0)], fade=(215,345))
A2 = dict(steps=[(625,653,354),(610,661,361),(600.5,661,366),(600.5,677,386),(587,677,398)], spires=[(630,632.5,292,354)],
    lit=[(617.5,624,311,367,1,1),(617.5,624,385,411,0.2,0.5),(640.5,646,388,400,0,0.4)], fade=(385,500))
B0 = dict(steps=[(1459,1494,250),(1459,1504,267)], spires=[(1479,1484,208,250)], lit=[(1473,1479,270,280,0.2,0.2)], fade=(270,385))
B1 = dict(steps=[(1518.5,1552.5,115),(1510.5,1561,141),(1502,1571,175),(1502,1605,236),(1502,1618,265)], spires=[(1534,1537,72,115)],
    lit=[(1523.5,1528.5,61,118,1,1),(1543.5,1549,152,174,0.7,1),(1522.5,1531.5,175,278,0.1,1),(1547,1553.5,202,224,1,1)], fade=(255,430))
B2 = dict(steps=[(1586,1612,297),(1580,1618,302),(1564,1622,333),(1564,1640,341)], spires=[],
    lit=[(1574,1578.5,288,334,0.3,1),(1576,1581.5,350,366,1,1),(1597.5,1606,333,400,0.8,1),(1621.5,1629,363,391,1,1),(1618,1626,272,311,0.7,1)], fade=(370,480))
B3 = dict(steps=[(1632,1680,178),(1624,1690,187)], spires=[(1650,1652.5,130,178)], lit=[(1625.5,1631,138,187,0.1,1),(1635,1638.5,212,220,1,1),(1660,1666,215,262,1,0.5)], fade=(215,390))
C1 = dict(steps=[(52,81,266),(33,92,297)], spires=[(66,68.5,225,266)], lit=[(42,50,321,360,1,1),(64,71.5,300,343,0,1)], fade=(310,420))
C2 = dict(steps=[(60,87.5,543),(52,87.5,547),(52,98,562),(45,100,572)], spires=[(69,71.5,478,543)], lit=[(58,62.5,501,552,1,1),(73,80,595,624,0.6,1)], fade=(600,725))
C3 = dict(steps=[(0,28,612)], spires=[(12,15,575,612)], lit=[], fade=(635,740))
OWN = [B3, B1, B0, B2, A1, A2, C1, C2, C3]
# The city behind the people: a tower, where its left edge and its top step go, its scale, mirrored or not.
HIDDEN = [
    (B1, 690, 165, 0.92, True), (B2, 770, 330, 1.0, True), (C2, 860, 230, 1.0, False), (A1, 940, 190, 0.9, True), (B2, 1040, 320, 1.1, False),
    (B3, 1130, 215, 1.0, True), (A2, 1200, 300, 1.05, True), (C1, 1290, 235, 1.0, True), (A1, 1350, 185, 0.85, False), (A2, 1400, 335, 0.95, False),
    (C1, 120, 215, 1.05, True), (A1, 190, 170, 0.9, True), (B2, 285, 330, 1.0, True), (B1, 360, 190, 0.85, True), (A2, 480, 320, 1.0, True), (B0, 545, 270, 1.0, False),
    (B2, 1690, 315, 1.0, True), (A1, 1735, 130, 1.0, True), (C2, 1830, 235, 1.0, True), (B1, 1880, 175, 0.95, True), (A2, 1990, 310, 1.05, False), (B3, 2045, 205, 1.0, False),
]
FAR = [(tower, x, top, 0.62, flip) for tower, x, top, flip in [
    (B1, 20, 170, False), (A1, 110, 190, True), (B2, 180, 250, False), (B1, 300, 185, True), (A1, 420, 175, False), (B2, 500, 245, True), (B0, 575, 215, False),
    (B1, 700, 150, False), (A1, 790, 185, True), (B2, 850, 240, False), (B1, 950, 175, True), (A1, 1080, 160, False), (B2, 1150, 235, True), (B1, 1250, 180, False),
    (A1, 1370, 190, True), (B2, 1420, 235, True), (B0, 1480, 190, True), (A1, 1580, 175, False), (B1, 1660, 200, False), (B2, 1760, 240, True), (A1, 1840, 180, True), (B1, 1920, 170, True), (A1, 2050, 190, False)]]
FAR_SHARE = 0.34


def people(rgb):
    """Rough mask of everybody and the lamp."""
    from rembg import new_session, remove
    image, session = Image.fromarray((rgb * 255 + 0.5).astype(np.uint8)), new_session("u2net")
    height, width = SIZE
    seen = np.zeros(SIZE, np.float32)
    for left, right in [(0, 800), (520, 1500), (700, 1800), (1450, width), (0, width)]:
        part = np.asarray(remove(image.crop((left, 0, right, height)), session=session, only_mask=True))
        seen[:, left:right] = np.maximum(seen[:, left:right], part.astype(np.float32) / 255)
    mask = ndi.binary_fill_holes(seen > 0.5) | (polygon(SUIT, SIZE) > 0.5)
    for gap in FOG:
        mask &= ~(polygon(gap, SIZE) > 0.5)
    parts, count = ndi.label(mask)
    return np.isin(parts, 1 + np.flatnonzero(ndi.sum(mask, parts, range(1, count + 1)) > 4000))


def cut_people(rgb):
    """Colour without the fog in it and the exact alpha of all people."""
    from pymatting import estimate_alpha_cf, estimate_foreground_ml
    rough = people(rgb)
    known = np.full(SIZE, 0.5)
    known[ndi.binary_erosion(rough, disk(5), border_value=1)] = 1
    known[~ndi.binary_dilation(rough, disk(6))] = 0
    alpha = estimate_alpha_cf(rgb.astype(np.float64), known)
    return estimate_foreground_ml(rgb.astype(np.float64), alpha).astype(np.float32), alpha.astype(np.float32)


def jackets(rgb, colour, own, hers):
    """The men with their jackets going on behind her."""
    alpha = own.copy()
    near = ndi.grey_dilation(hers, 7) > 0.02
    for seed, (outline, (x0, y0, x1, y1)) in enumerate(JACKETS):
        light = rgb.max(-1)
        cloth = np.zeros(SIZE, bool)
        cloth[y0:y1, x0:x1] = True
        cloth &= (own > 0.97) & ~near & (light < 0.32)
        inside = polygon(outline, SIZE) * np.clip(ndi.gaussian_filter((hers > 0.02).astype(np.float32), 1) * 2, 0, 1)
        shade = grain(ndi.gaussian_filter(fill(rgb, cloth.astype(np.float32)), (6, 6, 0)), 0.03, seed)
        keep = np.where(polygon(outline, SIZE) > 0.5, np.clip(own, 0, 1), 1)[..., None]
        colour = colour * keep + shade * (1 - keep)
        alpha = np.maximum(alpha, inside)
    return colour, alpha


def fog():
    y, x = np.mgrid[0:SIZE[0], 0:SIZE[1]].astype(np.float32)
    rows = [row for row, _ in FOG_ROWS]
    out = np.stack([np.interp(y, rows, [colour[i] for _, colour in FOG_ROWS]) for i in range(3)], -1)
    for left, top, rx, ry, colour in LIGHTS:
        out += np.exp(-(((x - left) / rx) ** 2 + ((y - top) / ry) ** 2))[..., None] * np.array(colour)
    # Darker to the sides, like the picture.
    out *= (1 - 0.32 * np.clip(np.abs(x - 1080) / 1054, 0, 1) ** 3)[..., None]
    return brush(out.astype(np.float32) / 255, 1)


def brush(rgb, seed):
    """Vertical strokes and grain of the painting."""
    noise = np.random.default_rng(seed).normal(size=SIZE).astype(np.float32)
    strokes = ndi.gaussian_filter(noise, (46, 5))
    patches = ndi.gaussian_filter(noise, (14, 11))
    fine = ndi.gaussian_filter(noise, 1.2)
    tone = 1 + 0.018 * strokes / strokes.std() + 0.022 * patches / patches.std() + 0.012 * fine / fine.std()
    return np.clip(rgb * tone[..., None], 0, 1)


def moved(tower, x, top, scale, flip):
    steps = tower["steps"]
    left, right = min(s[0] for s in steps), max(s[1] for s in steps)
    first = min(s[2] for s in steps)

    def at(a, b):
        return (x + (right - b) * scale, x + (right - a) * scale) if flip else (x + (a - left) * scale, x + (b - left) * scale)

    def down(row):
        return top + (row - first) * scale
    return dict(steps=[(*at(a, b), down(t)) for a, b, t in steps], spires=[(*at(a, b), down(t), down(e)) for a, b, t, e in tower["spires"]],
        lit=[(*at(a, b), down(t), down(e), *light) for a, b, t, e, *light in tower["lit"]], fade=tuple(down(row) for row in tower["fade"]))


def box(x0, x1, y0, y1):
    """Soft-edged rectangle (x, y in px with fractions)."""
    y, x = np.arange(SIZE[0], dtype=np.float32) + 0.5, np.arange(SIZE[1], dtype=np.float32) + 0.5
    across = np.clip(x - x0 + 0.5, 0, 1) * np.clip(x1 - x + 0.5, 0, 1)
    along = np.clip(y - y0 + 0.5, 0, 1) * np.clip(y1 - y + 0.5, 0, 1)
    return along[:, None] * across[None, :]


def build(towers):
    """Colour and alpha of a row of towers, the later ones in front."""
    colour, alpha = np.zeros((*SIZE, 3), np.float32), np.zeros(SIZE, np.float32)
    y = np.arange(SIZE[0], dtype=np.float32)[:, None]
    for tower in towers:
        start, end = tower["fade"]
        melt = np.clip((end - y) / (end - start), 0, 1)
        melt = melt * melt * (3 - 2 * melt)
        first = min(step[2] for step in tower["steps"])
        # Up in the clear air the walls are darker; each step is a wall of its own, a bit lighter outside.
        body, tone = np.zeros(SIZE, np.float32), np.zeros(SIZE, np.float32)
        for i, (x0, x1, top) in enumerate(reversed(tower["steps"])):
            wall = box(x0, x1, top, SIZE[0])
            shade = 1.32 - 0.32 * i / max(len(tower["steps"]) - 1, 1)
            tone, body = tone * (1 - wall) + shade * wall, np.maximum(body, wall)
        for x0, x1, top, bottom in tower["spires"]:
            spire = box(x0, x1, top, bottom) * np.clip((y - top) / (0.5 * (bottom - top)), 0, 1)
            tone, body = np.where(spire > body, 1.0, tone), np.maximum(body, spire)
        deep = np.clip((y - first) / (end - first), 0, 1)[..., None]
        over = (body * melt * 0.94)
        paint = (np.array(DARK, np.float32) * (1 - deep) + np.array(PALE, np.float32) * deep) * np.maximum(tone, 0.9)[..., None]
        for x0, x1, top, bottom, light_top, light_bottom in tower["lit"]:
            power = light_top + (light_bottom - light_top) * np.clip((y - top) / max(bottom - top, 1), 0, 1)
            glass = box(x0, x1, top, bottom) * power * 0.92
            halo = ndi.gaussian_filter(glass, 5) * 0.30
            for lamp in (halo, glass):
                total = lamp + over * (1 - lamp)
                paint = (np.array(AMBER, np.float32) * lamp[..., None] + paint * (over * (1 - lamp))[..., None]) / np.maximum(total, 1e-4)[..., None]
                over = total
        total = over + alpha * (1 - over)
        colour = (paint * over[..., None] + colour * (alpha * (1 - over))[..., None]) / np.maximum(total, 1e-4)[..., None]
        alpha = total
    return colour, alpha


def save(name, rgb, alpha=None, scale=1.0):
    data = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    if alpha is not None:
        data = np.dstack([data, (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)])
    image = Image.fromarray(data)
    if scale != 1.0:
        image = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    image.save(OUT / f"{name}.webp", quality=93, method=6, exact=False)


def main():
    rgb = np.asarray(Image.open(OUT.parent / "hero.webp").convert("RGB")).astype(np.float32) / 255
    colour, alpha = cut_people(rgb)
    hers = alpha * polygon(MASHA, SIZE)
    save("masha_star", colour, hers)
    men = alpha - hers
    # Loose bits along the line between them.
    parts, count = ndi.label(men > 0.05)
    men[np.isin(parts, 1 + np.flatnonzero(ndi.sum(men > 0.05, parts, range(1, count + 1)) < 4000))] = 0
    save("masha_men", *jackets(rgb, colour, men, hers))
    far, share = build([moved(*place) for place in FAR])
    share = (ndi.gaussian_filter(share, 1.0) * FAR_SHARE)[..., None]
    save("masha_sky", fog() * (1 - share) + ndi.gaussian_filter(far, (1, 1, 0)) * share, scale=0.5)
    near, walls = build([moved(*place) for place in HIDDEN] + OWN)
    save("masha_city", brush(near, 2), walls)


if __name__ == "__main__":
    main()
