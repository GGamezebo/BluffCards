"""Cut the noir portrait sheets (concept/charachters) into one atlas: 12 columns, cells 192x240.

Each sheet frame is cropped inside its gold border (the game draws its own art-deco frame),
trimmed to 4:5 from the top (the head stays) and scaled to the cell. Order: sheet A row by row
(32 faces), then sheet B (40 faces). Run: python -I cut_portraits.py (Python 3 + Pillow).
"""
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
SRC = HERE.parents[2] / "concept" / "charachters"
CELL = (192, 240)
COLS = 12
INSET = 0.075  # share of the frame width cut off on every side (gold border)

# (file, column x-ranges, row y-ranges) measured on the 1536x1024 sheets.
SHEET_A = ("Коллекция нуарных портретов в золотых рамках.png",
           [(11 + i * 190.6, 192 + i * 190.6) for i in range(8)],
           [(16, 259), (269, 501), (510, 745), (755, 1004)])
SHEET_B = ("Ретро-галерея персонажей в золотых рамках.png",
           [(23 + i * 149.3, 172 + i * 149.3) for i in range(10)],
           [(38, 260), (279, 504), (523, 749), (766, 990)])


def faces(sheet):
    name, cols, rows = sheet
    img = Image.open(SRC / name).convert("RGB")
    for y0, y1 in rows:
        for x0, x1 in cols:
            w = x1 - x0
            m = w * INSET
            box = [x0 + m, y0 + m, x1 - m, y1 - m]
            # Trim to 4:5 from the bottom so the head stays.
            want_h = (box[2] - box[0]) * CELL[1] / CELL[0]
            if box[3] - box[1] > want_h:
                box[3] = box[1] + want_h
            else:
                want_w = (box[3] - box[1]) * CELL[0] / CELL[1]
                cx = (box[0] + box[2]) / 2
                box[0], box[2] = cx - want_w / 2, cx + want_w / 2
            yield img.crop(tuple(round(v) for v in box)).resize(CELL, Image.LANCZOS)


def main():
    all_faces = list(faces(SHEET_A)) + list(faces(SHEET_B))
    rows = (len(all_faces) + COLS - 1) // COLS
    atlas = Image.new("RGB", (CELL[0] * COLS, CELL[1] * rows))
    for i, face in enumerate(all_faces):
        atlas.paste(face, ((i % COLS) * CELL[0], (i // COLS) * CELL[1]))
    atlas.save(HERE / "noir_portraits.webp", quality=88, method=6)
    print(len(all_faces), "faces", atlas.size)


if __name__ == "__main__":
    main()
