"""Cut placeholder art for the noir-club HTML prototype from the style-study sketches.

Run from anywhere:  python -I cut_art.py
Needs Python 3 + Pillow. Reads ../../../style-studies/noir-club/*.png, writes *.webp next to this script.
All boxes are in source-pixel coordinates (left, top, right, bottom; right/bottom exclusive).
Crops stay inside the gold frames and avoid baked text and buttons: the HTML draws those.
The sketches are phone mock-ups at about 2x, so most crops are saved at their own size.
"""
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter, ImageOps

HERE = Path(__file__).resolve().parent
SRC = (HERE / "../../../style-studies/noir-club").resolve()
OUT = HERE

WEBP = dict(format="WEBP", quality=84, method=6)
PORTRAIT = 192

HOME = "finel style.png"                         # home menu: hero, 4/6 posters, tournaments banner
TABLE = "Быстрая игра_ загадочная пятёрка.png"  # quick game table: skyline, six opponents


def load(name):
    return Image.open(SRC / name).convert("RGB")


def sharpen(im):
    return im.filter(ImageFilter.UnsharpMask(radius=1.1, percent=50, threshold=2))


def save(im, rel):
    path = OUT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, **WEBP)
    print(f"{rel}: {im.width}x{im.height}")


def portrait(img, box):
    """Square head-and-shoulders crop, scaled to PORTRAIT px. CSS clips it to a circle or a card."""
    return sharpen(img.resize((PORTRAIT, PORTRAIT), Image.LANCZOS, box=box))


def patch(band, src, dst, feather=8, hard=""):
    """Cover the box dst with the same-size box src of the band, blended in through a soft-edged mask.
    hard lists the sides (l, t, r, b) that lie on the band's edge and stay unblended."""
    piece = band.crop(src)
    w, h = piece.size
    inner = (0 if "l" in hard else feather, 0 if "t" in hard else feather,
             w if "r" in hard else w - feather, h if "b" in hard else h - feather)
    mask = Image.new("L", piece.size, 0)
    mask.paste(255, inner)
    band.paste(piece, dst[:2], mask.filter(ImageFilter.GaussianBlur(feather / 2)))


def haze(band, box, feather=14):
    """Fill box with night haze: each row fades from the colour left of the box to the colour right of it."""
    left, top, right, bottom = box
    fog = Image.new("RGB", (right - left, bottom - top))
    for y in range(top, bottom):
        a = band.crop((left - 6, y, left, y + 1)).resize((1, 1), Image.BOX).getpixel((0, 0))
        b = band.crop((right, y, right + 6, y + 1)).resize((1, 1), Image.BOX).getpixel((0, 0))
        for x in range(fog.width):
            k = x / max(1, fog.width - 1)
            fog.putpixel((x, y - top), tuple(round(a[i] + (b[i] - a[i]) * k) for i in range(3)))
    fog = fog.filter(ImageFilter.GaussianBlur(6))
    mask = Image.new("L", fog.size, 0)
    mask.paste(255, (feather, 0, fog.width - feather, fog.height - feather))
    band.paste(fog, (left, top), mask.filter(ImageFilter.GaussianBlur(feather / 2)))


def table_city(table):
    """Night city behind the table title and the portrait row, from the top band of the table sketch.

    The band lies inside the gold screen frame, above the portraits. The title plate becomes haze
    (the HTML plate covers it), the frame corners and the two speech bubbles are covered with
    neighbouring towers. The tile is M[half:] + band + M[:half] (M = mirrored band): it repeats
    without seams and keeps the original band, haze included, in its centre under the HTML plate.
    """
    band = table.crop((16, 30, 924, 218))                         # 908 x 188, under the frame line, above the portraits
    patch(band, (72, 0, 144, 48), (0, 0, 72, 48), hard="lt")        # left frame corner
    patch(band, (764, 0, 836, 48), (836, 0, 908, 48), hard="rt")    # right frame corner
    patch(band, (82, 90, 284, 188), (284, 90, 486, 188), hard="b")   # «Пятёрки!» bubble
    patch(band, (747, 114, 908, 188), (595, 114, 756, 188), hard="b")   # «Хорошо!» bubble
    haze(band, (136, 0, 776, 88))                                   # title plate
    mirror, half = ImageOps.mirror(band), band.width // 2
    tile = Image.new("RGB", (band.width * 2, band.height))
    tile.paste(mirror.crop((half, 0, band.width, band.height)), (0, 0))
    tile.paste(band, (band.width - half, 0))
    tile.paste(mirror.crop((0, 0, half, band.height)), (band.width * 2 - half, 0))
    return sharpen(tile)


def main():
    home = load(HOME)
    table = load(TABLE)

    # Home: hero band with three players (the tagline under it is HTML).
    save(home.crop((32, 132, 868, 428)), "hero.webp")
    # «4 игрока» / «6 игроков» posters without the title and the prize band.
    save(home.crop((78, 692, 420, 1116)), "quick-4.webp")
    save(home.crop((482, 692, 824, 1116)), "quick-6.webp")
    # Tournaments banner: the veiled lady (left) and the trophy in laurels (right, edges faded by CSS).
    save(home.crop((68, 1236, 458, 1548)), "tournaments-door.webp")
    save(home.crop((505, 1234, 800, 1372)), "trophy.webp")
    # Knockout cards on the tournaments screen: the two men from the hero band.
    save(home.crop((32, 132, 330, 428)), "ko-4.webp")
    save(home.crop((590, 132, 868, 428)), "ko-6.webp")

    # Night skyline over the table: a clean strip mirrored into a symmetric art-deco panorama.
    strip = table.crop((14, 92, 315, 234))
    sky = Image.new("RGB", (strip.width * 2, strip.height))
    sky.paste(strip, (0, 0))
    sky.paste(ImageOps.mirror(strip), (strip.width, 0))
    save(sky, "skyline.webp")
    # Blurred, darkened skyline for the search screen backdrop.
    band = sky.resize((sky.width * 2, sky.height * 2), Image.LANCZOS).filter(ImageFilter.GaussianBlur(10))
    save(ImageEnhance.Brightness(band).enhance(0.55), "lounge.webp")
    save(table_city(table), "table-city.webp")

    # Portraits: the six opponents of the table sketch, then faces from the home sketch.
    save(portrait(table, (163, 244, 291, 372)), "portraits/p1.webp")  # Ира  <- Мария (red hat)
    save(portrait(table, (22, 256, 152, 386)), "portraits/p2.webp")   # Макс <- Илья (fedora)
    save(portrait(table, (492, 238, 620, 366)), "portraits/p3.webp")  # Маша <- Оля
    save(portrait(table, (644, 252, 770, 378)), "portraits/p4.webp")  # Глеб <- Сергей (flat cap)
    save(portrait(table, (789, 254, 919, 384)), "portraits/p5.webp")  # Лена <- Катя (feather hat)
    save(portrait(table, (338, 248, 436, 346)), "portraits/p6.webp")  # Саша <- Алексей
    save(portrait(home, (552, 846, 776, 1070)), "portraits/p0.webp")  # Вы   <- man of the 6-player poster
    save(portrait(home, (325, 130, 565, 370)), "portraits/p7.webp")   # Ника <- woman with the cards
    save(portrait(home, (60, 195, 250, 385)), "portraits/p8.webp")    # Олег <- man in the fedora
    save(portrait(home, (190, 1250, 450, 1510)), "portraits/p9.webp") # Яна  <- veiled lady


if __name__ == "__main__":
    main()
