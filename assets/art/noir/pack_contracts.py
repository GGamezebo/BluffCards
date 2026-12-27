"""Cuts the renders of `render_contracts.py` into contracts/*.webp: python -I assets/art/noir/pack_contracts.py <renders dir>"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

SRC = Path(sys.argv[1])
OUT = Path(__file__).parent / "contracts"
SCALE = 0.75  # 1440 px of the render → 1080 px of the picture.


def load(name):
    return Image.open(SRC / name).convert("RGBA")


def save(image, name, quality=90):
    image.save(OUT / name, "WEBP", quality=quality, alpha_quality=95, method=6)
    print(name, image.size, (OUT / name).stat().st_size)


def shrink(image, width):
    small = image.convert("RGBa").resize((width, round(image.height * width / image.width)), Image.LANCZOS)
    return small.convert("RGBA")


def back():
    """Velvet and candle: the night of the screen takes over at the top and at every edge."""
    im = load("letter_back.png")
    a = np.asarray(im).astype(float)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    edge = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    glow = np.exp(-(((xx - 128) / 120) ** 2 + ((yy - 222) / 120) ** 2) * 1.8)
    # The light of the flame over the things and over the empty night around them.
    k = a[..., 3:] / 255
    a[..., :3] = a[..., :3] * k + glow[..., None] * np.array([190, 96, 26.0]) * 0.8
    light = np.clip(glow * 0.62, 0, 1)
    alpha = np.maximum(a[..., 3] / 255, light)
    a[..., :3] = np.where(alpha[..., None] > 0.001, a[..., :3] / np.maximum(alpha, 0.02)[..., None], 0)
    a[..., 3] = 255 * alpha * edge(xx / 90) * edge((w - 1 - xx) / 90) * edge((h - 1 - yy) / 130)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def halves(seal):
    """A crack down the middle: the two pieces of the opened seal."""
    a = np.asarray(seal).copy()
    h, w = a.shape[:2]
    rng = np.random.default_rng(5)
    knots = np.linspace(0, h, 9)
    line = np.interp(np.arange(h), knots, w / 2 + rng.uniform(-0.075, 0.075, 9) * w + np.linspace(0.05, -0.05, 9) * w)
    xx = np.arange(w)[None, :]
    left = np.clip(line[:, None] - xx, 0, 1)
    out = []
    for keep in (left, 1 - left):
        b = a.astype(float)
        lip = np.exp(-np.abs(line[:, None] - xx) / 2.2)[..., None]
        b[..., :3] = b[..., :3] * (1 - 0.55 * lip)
        b[..., 3] *= keep
        out.append(Image.fromarray(b.astype(np.uint8)))
    return out


OUT.mkdir(exist_ok=True)
save(shrink(back(), 1080), "letter_back.webp", 88)
for name in ("cards", "envelope", "pen"):
    image = load(f"letter_{name}.png")
    save(shrink(image, 1080), f"letter_{name}.webp", 90)
seal = load("seal.png")
box = seal.getbbox()
box = (box[0] - 6, box[1] - 6, box[2] + 6, box[3] + 6)
print("seal in the picture (px):", [round(v * SCALE, 1) for v in box])
for part, name in zip(halves(seal.crop(box)), ("seal_left.webp", "seal_right.webp")):
    save(shrink(part, round(part.width * SCALE)), name, 92)
icon = load("icon.png")
save(shrink(icon.crop(icon.getbbox()), 240), "envelope.webp", 92)
shut, full = load("chest_shut.png"), load("chest_open.png")
a, b = shut.getbbox(), full.getbbox()
box = (min(a[0], b[0]) - 8, min(a[1], b[1]) - 8, max(a[2], b[2]) + 8, max(a[3], b[3]) + 8)
for image, name in ((shut, "chest_shut.webp"), (full, "chest_open.webp")):
    save(shrink(image.crop(box), 460), name, 92)
