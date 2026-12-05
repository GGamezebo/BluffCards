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
