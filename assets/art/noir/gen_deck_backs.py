"""Draws the card backs of the noir club decks: a coloured back with a gold lattice and frame and an
oval cameo of a lady from the portrait atlas. The table picks one deck at random for a match.

Run from this folder: python -I gen_deck_backs.py  (Python 3 + Pillow; same output every run).
Writes backs/back_<portrait>.webp, 240 × 336 (a 100 × 140 card at ×2.4, like card_back.svg).
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ATLAS = HERE.parent / "portraits" / "noir_portraits.webp"
OUT = HERE / "backs"
CELL = (192, 240)
COLUMNS = 12
W, H, S = 240, 336, 3          # final size, supersampling
GOLD = (217, 179, 102)
GOLD_HI = (248, 232, 176)
GOLD_LO = (124, 87, 38)

# portrait cell → (centre colour, edge colour): one deck per lady.
DECKS = {
    1: ((58, 86, 128), (16, 28, 48)),      # night blue
    4: ((140, 38, 44), (51, 11, 13)),      # wine
    6: ((34, 110, 88), (8, 38, 32)),       # emerald
    12: ((52, 50, 56), (10, 10, 12)),      # black
    25: ((104, 46, 98), (34, 12, 34)),     # plum
    30: ((36, 104, 112), (8, 34, 38)),     # teal
}


def radial(size, inner, outer):
    w, h = size
    img = Image.new("RGB", size, outer)
    steps = 48
    d = ImageDraw.Draw(img)
    for i in range(steps):
        t = i / (steps - 1)
        col = tuple(round(outer[k] + (inner[k] - outer[k]) * t) for k in range(3))
        rx, ry = w * 0.75 * (1 - t), h * 0.62 * (1 - t)
        cx, cy = w / 2, h * 0.44
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col)
    return img.filter(ImageFilter.GaussianBlur(w / 30))


def diamond(d, cx, cy, r, fill):
    d.polygon([(cx, cy - r), (cx + r * 0.62, cy), (cx, cy + r), (cx - r * 0.62, cy)], fill=fill)


def back(cell, colours):
    w, h = W * S, H * S
    inner, outer = colours
    card = radial((w, h), inner, outer).convert("RGBA")
    # Gold lattice.
    lat = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lat)
    step = 19 * S
    for x in range(-h, w + h, step):
        ld.line([(x, 0), (x + h, h)], fill=GOLD + (60,), width=2 * S // 2)
        ld.line([(x + h, 0), (x, h)], fill=GOLD + (60,), width=2 * S // 2)
    card.alpha_composite(lat)
    d = ImageDraw.Draw(card)
    # Frame: outer gold edge, inner hairline, diamonds in the corners.
    d.rounded_rectangle([2 * S, 2 * S, w - 2 * S, h - 2 * S], radius=20 * S, outline=GOLD_LO, width=5 * S)
    d.rounded_rectangle([4 * S, 4 * S, w - 4 * S, h - 4 * S], radius=18 * S, outline=GOLD, width=2 * S)
    d.rounded_rectangle([17 * S, 17 * S, w - 17 * S, h - 17 * S], radius=7 * S, outline=GOLD + (170,), width=S + 1)
    for cx, cy in [(17, 17), (W - 17, 17), (17, H - 17), (W - 17, H - 17)]:
        diamond(d, cx * S, cy * S, 9 * S, GOLD_HI)
    for cy in (36, H - 36):
        diamond(d, W / 2 * S, cy * S, 7 * S, GOLD)
        d.line([((W / 2 - 46) * S, cy * S), ((W / 2 - 12) * S, cy * S)], fill=GOLD + (200,), width=S + 1)
        d.line([((W / 2 + 12) * S, cy * S), ((W / 2 + 46) * S, cy * S)], fill=GOLD + (200,), width=S + 1)
    # Cameo: the lady inside an oval with a double gold ring and a soft shadow.
    ow, oh = 128 * S, 170 * S
    ox, oy = (w - ow) // 2, int(h * 0.5 - oh / 2)
    atlas = Image.open(ATLAS).convert("RGBA")
    col, row = cell % COLUMNS, cell // COLUMNS
    face = atlas.crop((col * CELL[0] + 14, row * CELL[1] + 4, col * CELL[0] + CELL[0] - 14, row * CELL[1] + CELL[1] - 4))
    face = Image.alpha_composite(Image.new("RGBA", face.size, "#0b1b1d"), face)
    face = face.resize((ow, oh), Image.LANCZOS)
    mask = Image.new("L", (ow, oh), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, ow - 1, oh - 1], fill=255)
    shade = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shade).ellipse([ox - 4 * S, oy + 4 * S, ox + ow + 4 * S, oy + oh + 10 * S], fill=(0, 0, 0, 150))
    card.alpha_composite(shade.filter(ImageFilter.GaussianBlur(6 * S)))
    card.paste(face, (ox, oy), mask)
    vignette = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vignette)
    for i in range(14):
        a = int(110 * (1 - i / 14) ** 2)
        vd.ellipse([i * S, i * S, ow - 1 - i * S, oh - 1 - i * S], outline=(10, 6, 2, a), width=S + 1)
    card.alpha_composite(vignette, (ox, oy))
    d.ellipse([ox - 3 * S, oy - 3 * S, ox + ow + 3 * S, oy + oh + 3 * S], outline=GOLD, width=4 * S)
    d.ellipse([ox - 8 * S, oy - 8 * S, ox + ow + 8 * S, oy + oh + 8 * S], outline=GOLD_LO, width=2 * S)
    d.ellipse([ox - 10 * S, oy - 10 * S, ox + ow + 10 * S, oy + oh + 10 * S], outline=GOLD + (180,), width=S)
    for cx, cy in [(W / 2, (oy - 10 * S) / S - 2), (W / 2, (oy + oh + 10 * S) / S + 2)]:
        diamond(d, cx * S, cy * S, 8 * S, GOLD_HI)
    # Round the outer corners off.
    corners = Image.new("L", (w, h), 0)
    ImageDraw.Draw(corners).rounded_rectangle([0, 0, w - 1, h - 1], radius=21 * S, fill=255)
    card.putalpha(corners)
    return card.resize((W, H), Image.LANCZOS)


def main():
    OUT.mkdir(exist_ok=True)
    for cell, colours in DECKS.items():
        back(cell, colours).save(OUT / f"back_{cell:02d}.webp", format="WEBP", quality=90, method=6)
        print(f"backs/back_{cell:02d}.webp")


if __name__ == "__main__":
    main()
