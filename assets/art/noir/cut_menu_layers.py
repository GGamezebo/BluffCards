"""Cuts the pictures of the main menu's buttons into layers for the parallax (`TiltLayers`).

    python assets/art/noir/cut_menu_layers.py

Needs Pillow, numpy, scipy and rembg with its `u2net` model (cuts the bright characters). Sources are the
whole pictures in `menu/source/` (hidden from Godot); results go to `menu/`:
`<table>_sky` (backdrop, people painted out, a city in the fog from `skyline.webp` behind them), `_far` / `_near` (silhouettes), `_star` (the character) and
`door_star` (the veiled lady; behind her stands `skyline.webp`). All layers of a picture have one size and
fit each other with no shift. The outlines of the silhouettes below are drawn by hand, px of the source.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

OUT = Path(__file__).resolve().parent / "menu"
SOURCES = OUT / "source"

# Each silhouette: its outline and the rows where it melts into the fog (from, to).
QUICK_4 = {
    "far": [
        ([(121,83),(131,69),(129,64),(137,50),(131,45),(139,33),(166,26),(196,33),(210,52),(213,68),(204,82),(205,90),
          (201,102),(193,103),(195,109),(205,109),(212,130),(231,143),(240,162),(246,230),(98,230),(113,185),(122,163),
          (139,144),(140,133),(151,126),(148,115),(131,114),(128,108),(130,101),(127,92)], (170, 225)),
    ],
    "near": [
        ([(0,119),(15,112),(18,112),(23,81),(40,72),(66,67),(89,71),(100,110),(128,122),(130,126),(120,134),(102,137),
          (108,150),(101,156),(102,163),(98,168),(97,180),(93,186),(75,186),(72,193),(82,203),(84,213),(104,227),
          (116,300),(0,300),(0,187),(9,183),(15,169),(22,170),(25,157),(16,141),(0,135)], (215, 290)),
        ([(240,132),(243,112),(250,103),(256,90),(270,79),(288,76),(306,79),(322,87),(325,98),(321,100),(325,116),
          (335,131),(328,138),(330,143),(327,148),(328,160),(309,160),(307,169),(315,174),(318,184),(327,179),(342,191),
          (342,300),(270,300),(256,200),(260,158),(266,149),(258,150),(246,143)], (205, 280)),
    ],
}
QUICK_6 = {
    "far": [
        ([(0,94),(4,86),(18,81),(34,85),(41,97),(43,111),(40,119),(34,123),(34,139),(38,140),(40,149),(66,161),(72,172),
          (76,200),(0,200),(0,141),(7,138),(7,131),(0,128)], (155, 190)),
        ([(52,79),(57,70),(56,66),(59,60),(57,53),(66,47),(82,43),(97,47),(106,58),(108,68),(104,81),(99,90),(98,99),
          (103,100),(110,114),(130,124),(137,137),(142,185),(40,185),(41,147),(47,133),(61,123),(59,116),(70,108),
          (69,100),(59,100),(56,90)], (140, 180)),
        ([(122,41),(140,33),(149,14),(163,11),(187,17),(192,34),(208,45),(199,51),(199,60),(192,69),(187,70),(187,75),
          (191,74),(198,82),(201,91),(218,97),(224,110),(224,180),(120,180),(109,113),(118,103),(138,93),(141,87),
          (151,82),(151,78),(142,77),(140,66),(136,60),(140,50)], (130, 175)),
        ([(227,52),(233,41),(244,33),(260,32),(275,38),(280,46),(278,58),(280,71),(276,76),(275,90),(264,91),(271,101),
          (272,107),(283,115),(291,141),(296,185),(230,185),(195,125),(198,108),(224,96),(231,85),(236,78),(235,67),
          (229,62)], (140, 180)),
        ([(293,103),(296,98),(296,88),(302,81),(314,78),(330,81),(339,90),(341,102),(338,117),(332,122),(330,138),
          (342,148),(342,205),(254,205),(258,170),(264,152),(290,142),(296,131),(300,130),(299,118),(294,112)], (155, 195)),
    ],
    "near": [
        ([(10,205),(16,200),(31,196),(39,178),(56,174),(79,181),(84,204),(98,212),(95,216),(87,222),(85,232),(79,239),
          (79,248),(84,247),(88,256),(112,270),(121,287),(127,302),(140,360),(0,360),(0,281),(5,275),(31,265),(33,258),
          (42,253),(40,249),(27,248),(26,234),(22,226),(27,215)], (285, 345)),
        ([(272,232),(289,224),(294,205),(311,199),(329,205),(335,221),(342,225),(342,237),(336,241),(334,252),(327,263),(324,270),(331,281),(342,288),
          (342,360),(236,360),(245,320),(252,295),
          (258,289),(280,280),(288,268),(293,262),(286,250),(285,241)], (295, 355)),
    ],
}
# The model takes the man behind the hat for a part of the lady: her own outline there.
QUICK_4_NOT_STAR = [(90,0),(342,0),(342,150),(262,157),(236,161),(226,162),(212,154),(198,149),(180,147),(160,152),(140,162),(122,178),(110,194),(104,210),(90,190)]
# A curl by the cheek the model sees through.
QUICK_4_STAR = [(262,215),(277,222),(283,230),(291,232),(298,244),(299,252),(289,268),(280,283),(270,281),(268,262)]
# Everything behind the lady of the tournaments door.
DOOR_SKY = [(390,8),(384,18),(380,24),(380,40),(372,47),(370,56),(362,63),(359,61),(364,72),(369,79),(374,95),(370,106),
            (360,114),(347,117),(342,126),(346,137),(344,150),(337,160),(338,170),(334,180),(323,185),(319,195),(320,205),
            (318,220),(308,230),(290,234),(260,229),(210,218),(201,222),(193,235),(191,241),(216,242),(240,249),(264,261),
            (283,275),(300,291),(321,312),(390,312)]


# Width of the light around the silhouettes in the backdrop.
HALO = 8
# A piece of the backdrop narrower than twice this is not kept as it is.
GAP = 11
# Blur of the glow behind the people.
GLOW = 13
# How much of the city shows through the fog, and the rows it stands in.
CITY = 0.42
WINDOWS = 0.5
AMBER = (0.86, 0.66, 0.36)
CITY_ROWS = (75, 285)


def disk(radius):
    y, x = np.ogrid[-radius:radius + 1, -radius:radius + 1]
    return x * x + y * y <= radius * radius


def load(name):
    return np.asarray(Image.open(SOURCES / f"{name}.webp").convert("RGB")).astype(np.float32) / 255.0


def polygon(points, shape):
    """Smooth-edged mask of an outline."""
    k = 4
    canvas = Image.new("L", (shape[1] * k, shape[0] * k), 0)
    ImageDraw.Draw(canvas).polygon([(x * k, y * k) for x, y in points], fill=255)
    return np.asarray(canvas.resize((shape[1], shape[0]), Image.LANCZOS)).astype(np.float32) / 255.0


def luma(rgb):
    return rgb @ np.array([0.3, 0.59, 0.11], np.float32)


def fill(rgb, known):
    """The picture where `known` is 1, smoothly spread into the rest (push-pull over a pyramid)."""
    levels = [(rgb * known[..., None], known)]
    while min(levels[-1][1].shape) > 2:
        c, w = levels[-1]
        c = ndi.gaussian_filter(c, (1, 1, 0), mode="nearest")[::2, ::2]
        w = ndi.gaussian_filter(w, 1, mode="nearest")[::2, ::2]
        levels.append((c, w))
    c, w = levels[-1]
    out = c / np.maximum(w, 1e-4)[..., None]
    for c, w in reversed(levels[:-1]):
        h, n = w.shape
        up = np.stack([np.asarray(Image.fromarray(out[..., i]).resize((n, h), Image.BICUBIC)) for i in range(3)], -1)
        own = np.clip(w, 0, 1)[..., None]
        out = np.where(own > 1e-3, c + up * (1 - own), up)
    return out.astype(np.float32)


def grain(rgb, amount, seed):
    """The brushwork of the painted parts, so that a filled place does not look airbrushed."""
    noise = np.random.default_rng(seed).normal(size=rgb.shape[:2]).astype(np.float32)
    noise = ndi.gaussian_filter(noise, 1.1) + 1.6 * ndi.gaussian_filter(noise, (5, 2.2))
    return np.clip(rgb * (1 + amount * noise[..., None] / noise.std()), 0, 1)


def fade(shape, rows):
    y = np.arange(shape[0], dtype=np.float32)[:, None]
    t = np.clip((y - rows[0]) / (rows[1] - rows[0]), 0, 1)
    return np.repeat(1 - t * t * (3 - 2 * t), shape[1], 1)


def person(rgb, points, rows):
    """A silhouette: its hand-drawn outline corrected by the picture (dark body + the rim light on it)."""
    shape = rgb.shape[:2]
    rough = polygon(points, shape) > 0.5
    inner, outer = ndi.binary_erosion(rough, iterations=4, border_value=1), ndi.binary_dilation(rough, iterations=4)
    light = luma(rgb)
    ring = ndi.binary_dilation(rough, iterations=9) & ~outer
    middle = (np.median(light[inner]) + np.median(light[ring])) / 2
    dark = inner | (outer & (light < middle))
    dark = ndi.binary_opening(ndi.binary_fill_holes(dark), iterations=1) | inner
    body = ndi.binary_dilation(dark, iterations=2) & outer
    return np.clip(ndi.gaussian_filter(body.astype(np.float32), 0.8, mode="nearest"), 0, 1) * fade(shape, rows)


def star(name, rgb, minus=None, plus=None):
    from rembg import new_session, remove
    image = Image.fromarray((rgb * 255).astype(np.uint8))
    big = image.resize((image.width * 3, image.height * 3), Image.LANCZOS)
    mask = np.asarray(remove(big, session=new_session("u2net"), only_mask=True).resize(image.size, Image.LANCZOS))
    mask = np.clip((mask.astype(np.float32) / 255.0 - 0.08) / 0.84, 0, 1)
    if minus:
        mask = np.minimum(mask, 1 - polygon(minus, mask.shape))
    if plus:
        mask = np.maximum(mask, polygon(plus, mask.shape))
    # Loose bits away from the character.
    parts, count = ndi.label(mask > 0.3)
    sizes = ndi.sum(mask > 0.3, parts, range(1, count + 1))
    return np.where((parts == 1 + int(np.argmax(sizes))) | (mask <= 0.3) | (ndi.sum(mask > 0.3, parts, parts) > 20), mask, 0)


def save(name, rgb, alpha=None):
    OUT.mkdir(exist_ok=True)
    data = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    if alpha is not None:
        data = np.dstack([data, (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)])
    Image.fromarray(data).save(OUT / f"{name}.webp", quality=95, method=6, exact=False)


def city(sky, left):
    """The night city stands in the fog between the heads, or nothing in the backdrop would show its shift."""
    h, w = sky.shape[:2]
    top, tall = CITY_ROWS[0], CITY_ROWS[1] - CITY_ROWS[0]
    image = Image.open(OUT.parent / "skyline.webp").convert("RGB")
    image = image.resize((round(image.width * tall / image.height), tall), Image.LANCZOS).crop((left, 0, left + w, tall))
    towers = np.asarray(image).astype(np.float32) / 255.0
    even = ndi.gaussian_filter(luma(towers), 40, mode="nearest")
    ratio = np.ones((h, w), np.float32)
    ratio[top:top + tall] = luma(towers) / even
    y = np.arange(h, dtype=np.float32)[:, None]
    seen = np.clip((y - top) / 40, 0, 1) * np.clip((top + tall - y) / 90, 0, 1)
    windows = np.zeros((h, w), np.float32)
    windows[top:top + tall] = np.clip((towers[..., 0] - towers[..., 2]) * 3 - 0.35, 0, 1)
    glass = (windows * seen * WINDOWS)[..., None]
    fog = sky * (1 + (CITY * seen * (np.clip(ratio, 0, 1.25) - 0.95))[..., None])
    return np.clip(fog * (1 - glass) + np.array(AMBER, np.float32) * glass, 0, 1)


def cut_table(name, crowd, city_left, minus=None, plus=None):
    rgb = load(name)
    shape = rgb.shape[:2]
    front = star(name, rgb, minus, plus)
    near_front = ndi.grey_dilation(front, 5)
    layers = {}
    hidden = near_front.copy()
    # From the nearest people to the farthest: what stands in front is painted out of those behind.
    for depth in ("near", "far"):
        colour, alpha = np.zeros_like(rgb), np.zeros(shape, np.float32)
        before = hidden.copy()
        for points, rows in crowd[depth]:
            own = person(rgb, points, rows)
            whole = np.maximum(own, polygon(points, shape) * fade(shape, rows))
            seen = (ndi.grey_erosion(own, 3) > 0.9) & (before < 0.02)
            spread = fill(rgb, seen.astype(np.float32))
            keep = np.clip(1 - before, 0, 1)[..., None]
            mine = rgb * keep + spread * (1 - keep)
            over = whole[..., None]
            total = whole + alpha * (1 - whole)
            colour = (mine * over + colour * alpha[..., None] * (1 - over)) / np.maximum(total, 1e-4)[..., None]
            alpha = total
            hidden = np.maximum(hidden, ndi.grey_dilation(own, 5))
        layers[depth] = (colour, alpha)
    # Behind the people the backdrop is an even glow made of the light around them: their exact light
    # would stay as ghosts. Small gaps between the heads belong to it too.
    halo = ndi.grey_dilation(hidden, footprint=disk(HALO)) > 0.02
    padded = np.pad(~halo, GAP, mode="edge")
    free = ndi.binary_opening(padded, disk(GAP))[GAP:-GAP, GAP:-GAP]
    glow = fill(rgb, (hidden < 0.02).astype(np.float32))
    glow = grain(ndi.gaussian_filter(glow, (GLOW, GLOW, 0), mode="nearest"), 0.012, 7)
    known = np.clip(ndi.gaussian_filter(free.astype(np.float32), HALO / 2, mode="nearest") * 1.6 - 0.6, 0, 1)[..., None]
    sky = rgb * known + glow * (1 - known)
    save(f"{name}_sky", city(sky, city_left))
    for depth, (colour, alpha) in layers.items():
        save(f"{name}_{depth}", colour, alpha)
    save(f"{name}_star", rgb, front)


def cut_door():
    rgb = load("tournaments_door")
    save("door_star", rgb, np.clip(ndi.gaussian_filter(1 - polygon(DOOR_SKY, rgb.shape[:2]), 0.5), 0, 1))


if __name__ == "__main__":
    cut_table("quick_4", QUICK_4, 60, QUICK_4_NOT_STAR, QUICK_4_STAR)
    cut_table("quick_6", QUICK_6, 470)
    cut_door()
