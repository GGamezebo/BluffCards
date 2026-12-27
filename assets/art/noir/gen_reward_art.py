"""Pictures of the level rewards (`rewards/`), cut from the approved mock and completed where it ends.
Run: python assets/art/noir/gen_reward_art.py   (Python 3, Pillow, numpy, scipy, opencv, rembg with u2net)
title_* = pictures of the titles · cake (+ cream splat, cream drop, cherry = the hit) · wink_medal without its right
eye + wink_shut / wink_open = the two states of that eye (the scene `emoji/wink_medal.tscn` closes it) · wink = the
whole medal for chips and tokens · your_move = the sign of a phrase (drawn, no words: they are translated)."""
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from rembg import new_session, remove
from scipy.interpolate import splev, splprep
from scipy.ndimage import gaussian_filter

HERE = Path(__file__).parent
MOCK = Image.open(HERE / "../../../.claude/plans/progress/refs/player-path-rewards.png").convert("RGB")
OUT = HERE / "rewards"
UP = 3  # cut at three times the mock, saved smaller
SESSION = new_session("u2net")
CREAM, GOLD = np.array([250, 240, 220.]), np.array([226, 168, 74.])


def cut(box, size):
    part = MOCK.crop(box).resize(((box[2] - box[0]) * UP, (box[3] - box[1]) * UP), Image.LANCZOS)
    sheet = np.array(remove(part, session=SESSION)).astype(float)
    sheet[..., :3] = np.array(part)
    # The model leaves a dark halo of the cloth: the edge goes half a mock px inwards.
    a = np.clip((gaussian_filter(sheet[..., 3], .8) - 110) * 255 / 110, 0, 255)
    sheet[..., 3] = a
    return sheet


def save(name, sheet, width, pad=4):
    """Trimmed to its ink, `width` px wide."""
    image = Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGBA")
    box = image.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    image = image.crop((box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad))
    put(name, image, width)


def put(name, image, width):
    image = image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)
    image.save(OUT / name, quality=93, method=6)
    print(name, image.size)


def titles():
    save("title_regular.webp", cut((182, 415, 388, 560), 0), 400)
    save("title_virtuoso.webp", cut((218, 1306, 392, 1464), 0), 360)
    # The black brim is lost on the dark cloth: it is outlined by hand (px of a six-fold crop).
    hat = cut((192, 926, 464, 1096), 0)
    rim = [(318, 612), (210, 655), (120, 718), (62, 775), (34, 830), (40, 872), (78, 912), (150, 955), (260, 990), (400, 1002), (560, 1000),
           (760, 978), (960, 942), (1160, 900), (1340, 842), (1480, 775), (1570, 690), (1606, 615), (1596, 575), (1545, 535), (1460, 508), (1335, 498)]
    curve, _ = splprep(np.array(rim, float).T, s=60)
    line = np.array(splev(np.linspace(0, 1, 500), curve)).T / 6 * UP
    brim = Image.new("L", (hat.shape[1] * 4, hat.shape[0] * 4))
    ImageDraw.Draw(brim).polygon([(x * 4, y * 4) for x, y in line], fill=255)
    brim = np.array(brim.resize((hat.shape[1], hat.shape[0]), Image.LANCZOS)).astype(float)
    hat[..., 3] = np.maximum(hat[..., 3], brim)
    save("title_sharper.webp", hat, 480)
    # The letter of the daily contracts, sealed: an invitation.
    letter = Image.open(HERE / "contracts/envelope.webp").convert("RGBA")
    put("title_guest.webp", letter, 400)


def cake():
    sheet = cut((538, 924, 776, 1094), 0)
    save("cake.webp", sheet, 420)
    # The cherry alone: the cream hides its foot, the ball is completed.
    red = sheet.copy()
    r, g, b = (red[..., i] for i in range(3))
    mask = ((r > 70) & (r > g * 2.1) & (r > b * 1.9)).astype(np.uint8)
    count, marks, stats, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)))
    best = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
    solid = cv2.morphologyEx((marks == best).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((25, 25), np.uint8))
    red[..., 3] = np.clip(gaussian_filter(solid * 255., 1.2) * 1.5 - 60, 0, 255) * (sheet[..., 3] / 255)
    x, y, ball = BALL
    gy, gx = np.mgrid[0:red.shape[0], 0:red.shape[1]]
    away = np.hypot(gx - x, gy - y) / ball
    low = np.clip((gy - y) / ball * 4 - .6, 0, 1) * (away < 1.04)
    deep = np.array([150, 6, 16.]) * (1.1 - .75 * away[..., None] ** 2) + np.array([60, 14, 10.]) * np.clip((gy - y) / ball, 0, 1)[..., None] * (away[..., None] > .7)
    red[..., :3] = red[..., :3] * (1 - low[..., None]) + deep * low[..., None]
    disc = np.clip((1 - away) * ball + .5, 0, 1) * 255
    red[..., 3] = np.where(gy > y, disc, red[..., 3])
    save("cherry.webp", red, 120)


def cream():
    """Whipped cream that has just hit: the cream of the mock poured into a splash, lit from the left above."""
    side = 760
    r = np.random.default_rng(21)
    y, x = np.mgrid[0:side, 0:side] / side - .5
    a, d = np.arctan2(y, x), np.hypot(x, y)
    edge = .235 + .03 * np.sin(3 * a + 1) + .022 * np.sin(5 * a + 2.2) + .012 * np.sin(9 * a)
    h = np.sqrt(np.clip(1 - (d / edge) ** 2, 0, 1)) * .2

    def lump(cx, cy, s, tall):
        nonlocal h
        h = np.maximum(h, tall * np.sqrt(np.clip(1 - ((x - cx) ** 2 + (y - cy) ** 2) / s ** 2, 0, 1)))

    at = 0.
    while at < 2 * np.pi - .2:  # splashes of every length, thick ones short
        far, thick = r.uniform(.27, .43), r.uniform(.03, .062)
        for t in np.linspace(.45, 1, 40):
            lump(far * t * np.cos(at), far * t * np.sin(at), thick * (1.5 - 1.0 * t + .28 * max(0, t - .82) / .18), .035 + .07 * (1 - t))
        if far > .36:
            lump((far + .055) * np.cos(at + .05), (far + .055) * np.sin(at + .05), r.uniform(.012, .024), .02)
        at += r.uniform(.28, .75)
    solid = (h > .006).astype(float)
    alpha = np.clip(gaussian_filter(solid, 2.2) * 2.4 - .7, 0, 1)
    # The swirls of the mock: its cream and the same upside down.
    paint = np.array(MOCK.crop((574, 958, 734, 1014)).resize((side, side // 2), Image.BICUBIC)).astype(float)
    cherry = (paint[..., 0] > paint[..., 1] * 1.35) | (paint.max(2) < 120)
    paint = cv2.inpaint(paint.astype(np.uint8), cv2.dilate(cherry.astype(np.uint8), np.ones((15, 15), np.uint8)), 12, cv2.INPAINT_TELEA).astype(float)
    paint = np.vstack([paint, paint[::-1, ::-1]])
    seam = np.clip(np.abs(np.arange(side) - side / 2) / 60, 0, 1)[:, None, None]
    paint = paint * seam + gaussian_filter(paint, (26, 6, 0)) * (1 - seam)
    h = gaussian_filter(h, 6)
    gy, gx = np.gradient(h * side)
    n = np.dstack([-gx, -gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    light = np.clip(n @ (np.array([-.4, -.6, .69])), 0, 1)
    glint = np.clip(n @ np.array([-.3, -.45, .84]), 0, 1) ** 60
    lit = np.clip(light * 1.12, 0, 1)[..., None]
    rgb = paint * (.42 + .66 * lit) + np.array([26, 12, 0.]) * (1 - lit)
    rgb = rgb + (255 - rgb) * glint[..., None] * .4
    save("cream_splat.webp", np.dstack([rgb, alpha * 255]), 400)
    y, x = np.mgrid[0:192, 0:192] / 96. - 1
    d = np.hypot(x * (1 + .25 * y), y * .92)
    ball = np.clip(1.15 - .9 * np.hypot(x + .28, y + .34), .35, 1)[..., None]
    blob = CREAM * ball + np.array([150, 104, 70.]) * (1 - ball)
    blob = blob + (255 - blob) * np.exp(-(((x + .3) / .2) ** 2 + ((y + .4) / .14) ** 2))[..., None] * .8
    save("cream_drop.webp", np.dstack([blob, np.clip((.86 - d) * 60, 0, 1) * 255]), 64)


# The ball of the cherry in the three-fold crop of the cake: x, y, radius.
BALL = (366, 109, 62)


def wink():
    box = (206, 610, 366, 770)
    part = np.array(MOCK.crop(box).resize((160 * UP, 160 * UP), Image.LANCZOS)).astype(float)
    # The medal is a circle: the rim is found on the mask of the model.
    solid = cut(box, 0)[..., 3] > 128
    ys, xs = np.nonzero(solid)
    cx, cy, rad = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2, (xs.max() - xs.min() + ys.max() - ys.min()) / 4 - .5
    y, x = np.mgrid[0:part.shape[0], 0:part.shape[1]]
    alpha = np.clip(rad - np.hypot(x - cx, y - cy) + .5, 0, 1) * 255
    whole = np.dstack([part, alpha])
    crop = (round(cx - rad), round(cy - rad), round(cx + rad) + 1, round(cy + rad) + 1)

    def out(name, sheet):
        put(name, Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8), "RGBA").crop(crop), 320)

    out("wink.webp", whole)
    shine = np.clip((part.max(2) - 52) / 50, 0, 1)

    def eye(x0, y0, x1, y1):
        a = np.zeros(part.shape[:2])
        a[y0:y1, x0:x1] = shine[y0:y1, x0:x1]
        _, marks, stats, _ = cv2.connectedComponentsWithStats((a > .25).astype(np.uint8))
        keep = np.isin(marks, [i for i in range(1, len(stats)) if stats[i, cv2.CC_STAT_AREA] > 600])
        a *= cv2.dilate(keep.astype(np.uint8), np.ones((5, 5), np.uint8))
        return gaussian_filter(a, .6)

    left, right = EYES
    lids = eye(*right)
    out("wink_shut.webp", np.dstack([part, lids * 255]))
    hole = cv2.dilate((lids > .04).astype(np.uint8), np.ones((9, 9), np.uint8))
    bare = cv2.inpaint(part.astype(np.uint8), hole, 9, cv2.INPAINT_TELEA).astype(float)
    out("wink_medal.webp", np.dstack([bare, alpha]))
    # The open eye = the left one, mirrored about the middle of the face.
    look = np.dstack([part, eye(*left) * 255])
    shift = right[0] + right[2] - (left[0] + left[2])
    moved = np.zeros_like(look)
    x0, y0, x1, y1 = left
    moved[y0:y1, x0 + shift // 2:x1 + shift // 2] = look[y0:y1, x0:x1][:, ::-1]
    out("wink_open.webp", moved)


# Boxes of the eyes in the three-fold crop of `wink`: x0, y0, x1, y1.
EYES = ((112, 186, 224, 288), (264, 202, 372, 262))


def your_move():
    """A golden speech cloud with the fan of the club."""
    s = 4
    w, h = 400, 330
    sheet = Image.new("L", (w * s, h * s))
    d = ImageDraw.Draw(sheet)

    def cloud(grow):
        layer = Image.new("L", (w * s, h * s))
        p = ImageDraw.Draw(layer)
        p.rounded_rectangle([(24 - grow) * s, (24 - grow) * s, (376 + grow) * s, (246 + grow) * s], (52 + grow) * s, fill=255)
        p.polygon([((96 - grow) * s, 230 * s), ((92 - grow) * s, (306 + grow * 1.6) * s), ((178 + grow) * s, 230 * s)], fill=255)
        return np.array(layer.resize((w, h), Image.LANCZOS)) / 255.

    y, x = np.mgrid[0:h, 0:w].astype(float)
    outer, inner, line, core = cloud(12), cloud(3), cloud(-6), cloud(-9)
    slope = np.clip((x * .35 + y) / 400, 0, 1)
    sheen = .5 + .5 * np.sin(slope * 9 + .6)
    metal = (np.array([164, 104, 36.]) * (1 - sheen[..., None]) + np.array([255, 228, 158.]) * sheen[..., None])
    body = np.array([14, 78, 66.]) * (1 - slope[..., None]) + np.array([2, 32, 28.]) * slope[..., None]
    glow = np.exp(-(((x - 150) / 150) ** 2 + ((y - 70) / 80) ** 2))[..., None]
    body = body + np.array([20, 74, 62.]) * glow
    rgb = metal
    for cover, colour in ((inner, body), (line, metal), (core, body)):
        rgb = rgb * (1 - cover[..., None]) + colour * cover[..., None]
    fan = Image.open(HERE / "level_up/emblem_fan.webp").convert("RGBA")
    fan = fan.resize((176, round(176 * fan.height / fan.width)), Image.LANCZOS)
    layer = Image.new("RGBA", (w, h))
    layer.paste(fan, (112, 58))
    layer = np.array(layer).astype(float)
    shade = gaussian_filter(layer[..., 3], 5)[..., None] / 255 * .6
    shade = np.roll(shade, 5, 0)
    rgb = rgb * (1 - shade)
    a = layer[..., 3:] / 255
    rgb = rgb * (1 - a) + layer[..., :3] * a
    save("your_move.webp", np.dstack([rgb, outer * 255]), 360)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    titles()
    cake()
    cream()
    wink()
    your_move()
