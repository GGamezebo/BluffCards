"""Cut the club room and table plates out of the approved table concept.

Source (never changed): concept/style-studies/noir-club/club-table.webp (887 x 1774,
black border trimmed). Everything the game draws itself (top bar, portraits, name
plates, bubble, cards, deck, pile, labels, hand, buttons) is removed and the room,
leather rail and felt behind it are rebuilt, so the plates hold only the background:

- club/club_room.webp   wall, arched window on the city, two sconces (opaque);
                        the part under the rail continues the room (it shows only
                        when the room is scaled apart from the table).
- club/club_table.webp  leather rail, brass trim and felt down to the screen
                        bottom; transparent above the rail.
- club/club_side.webp   a slice of the side wall, tiled beside the room on wide
                        screens.
- club/club_hand_frame.webp  the gold frame of the hand, felt keyed out to alpha.
- club/layout.json      rail top line and the frame's 9-slice margins (plate px).

Run: python -I cut_club_plates.py  (in this folder).
"""
from __future__ import annotations

import json
from pathlib import Path

import cv2
import numpy as np
from scipy.interpolate import PchipInterpolator

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SRC = ROOT / "concept" / "style-studies" / "noir-club" / "club-table.webp"
OUT = HERE / "club"

# Source image without its black border (x0, y0, x1, y1).
CROP = (9, 4, 878, 1769)
# Room plate rows and table plate rows (source px).
ROOM_ROWS = (4, 700)
TABLE_ROWS = (500, 1769)
SIDE_COLS = (9, 62)
# Top line of the leather rail, measured where it shows (source px).
RAIL_TOP = [(9, 603), (40, 594), (120, 576), (198, 560), (300, 547), (400, 540),
            (443, 538), (550, 542), (600, 550), (690, 566), (770, 588), (850, 612),
            (878, 624)]
# Seats as drawn in the concept: x0, x1, arch top, plate bottom.
SEATS = [(39, 195, 332, 587), (202, 356, 290, 548), (363, 523, 260, 529),
         (529, 685, 291, 550), (692, 848, 334, 588)]
WINDOW_COLS = (176, 712)
# Hand frame box and its rim (corner notch included) in the top-left quarter.
HAND_FRAME = (30, 1202, 858, 1596)
FRAME_RIM = (36, 48)
SEED = 1930


def load() -> np.ndarray:
    img = cv2.imread(str(SRC), cv2.IMREAD_COLOR)
    if img is None:
        raise SystemExit(f"cannot read {SRC}")
    return img.astype(np.float32)


def rail_top() -> np.ndarray:
    xs, ys = zip(*RAIL_TOP)
    f = PchipInterpolator(xs, ys, extrapolate=True)
    return f(np.arange(887, dtype=np.float64))


def blank(shape) -> np.ndarray:
    return np.zeros(shape[:2], np.uint8)


def arch(mask: np.ndarray, x0: int, x1: int, top: int, bottom: int, pad: int) -> None:
    r = (x1 - x0) / 2.0
    cx = (x0 + x1) / 2.0
    cv2.rectangle(mask, (int(x0 - pad), int(top + r)), (int(x1 + pad), int(bottom + pad)), 255, -1)
    cv2.ellipse(mask, (int(cx), int(top + r)), (int(r + pad), int(r + pad)), 0, 180, 360, 255, -1)


def seats_mask(shape, pad: int = 5) -> np.ndarray:
    m = blank(shape)
    for x0, x1, top, bottom in SEATS:
        arch(m, x0, x1, top, bottom, pad)
    return m


def inpaint(img: np.ndarray, mask: np.ndarray, radius: int = 5) -> np.ndarray:
    u8 = np.clip(img, 0, 255).astype(np.uint8)
    return cv2.inpaint(u8, mask, radius, cv2.INPAINT_TELEA).astype(np.float32)


def copy_shifted(img: np.ndarray, x0: int, x1: int, y0: int, y1: int, dx: int, feather: int = 6) -> None:
    """Paste columns x0..x1 from x0+dx, feathering the left and right seams."""
    src = img[y0:y1, x0 + dx:x1 + dx].copy()
    w = x1 - x0
    ramp = np.ones(w, np.float32)
    f = min(feather, w // 2)
    ramp[:f] = np.linspace(0.0, 1.0, f, endpoint=False)
    ramp[w - f:] = np.linspace(1.0, 0.0, f)
    a = ramp[None, :, None]
    img[y0:y1, x0:x1] = img[y0:y1, x0:x1] * (1 - a) + src * a


def clean_top_bar(img: np.ndarray) -> np.ndarray:
    m = blank(img.shape)
    cv2.circle(m, (93, 63), 41, 255, -1)
    cv2.circle(m, (814, 63), 42, 255, -1)
    hexagon = np.array([[148, 63], [176, 24], [731, 24], [758, 63], [731, 103], [176, 103]], np.int32)
    cv2.fillPoly(m, [hexagon], 255)
    return inpaint(img, m, 7)


def clean_bubble(img: np.ndarray) -> np.ndarray:
    # The window repeats its panes: lift the city from panes whose mullions line up.
    copy_shifted(img, 392, 492, 184, 262, -130)
    copy_shifted(img, 486, 566, 184, 262, 87)
    m = blank(img.shape)
    cv2.rectangle(m, (392, 184), (566, 186), 255, -1)
    return inpaint(img, m, 3)


def extend_down(img: np.ndarray, hole: np.ndarray, y_end: int, rng: np.random.Generator) -> None:
    """Fill each column's hole by repeating the band just above it, darkening downward."""
    h = img.shape[0]
    for x in range(img.shape[1]):
        col = hole[:, x] > 0
        ys = np.nonzero(col[:y_end])[0]
        if ys.size == 0:
            continue
        y0 = int(ys[0])
        band_h = 54 if WINDOW_COLS[0] <= x <= WINDOW_COLS[1] else 22
        band = img[max(0, y0 - band_h):y0, x].copy()
        if band.shape[0] < 4:
            continue
        period = np.concatenate([band, band[::-1]])
        for y in range(y0, min(h, y_end)):
            if not col[y]:
                continue
            k = (y - y0) % period.shape[0]
            t = min(1.0, (y - y0) / 240.0)
            img[y, x] = period[k] * (1.0 - 0.5 * t)
    # Soften the vertical streaks the per-column copy leaves.
    blur = cv2.GaussianBlur(img, (0, 0), 1.2)
    a = (hole > 0)[:, :, None]
    img[:] = np.where(a, img * 0.4 + blur * 0.6, img)


def make_room(src: np.ndarray, top: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    img = clean_top_bar(src.copy())
    img = clean_bubble(img)
    hole = seats_mask(img.shape, 6)
    ys = np.arange(img.shape[0])[:, None]
    hole[(ys >= (top[None, :] - 1)) & (ys < ROOM_ROWS[1] + 40)] = 255
    hole[:ROOM_ROWS[0] + 200] = 0
    extend_down(img, hole, ROOM_ROWS[1] + 40, rng)
    return img


def push_pull(img: np.ndarray, known: np.ndarray) -> np.ndarray:
    """Fill unknown pixels from a weighted image pyramid: smooth, never overshoots."""
    if min(img.shape[:2]) < 4 or known.min() > 0:
        return img
    w = known[:, :, None]
    small_w = cv2.resize(known, (max(1, img.shape[1] // 2), max(1, img.shape[0] // 2)), interpolation=cv2.INTER_AREA)
    small_c = cv2.resize(img * w, (small_w.shape[1], small_w.shape[0]), interpolation=cv2.INTER_AREA)
    small = small_c / np.maximum(small_w[:, :, None], 1e-6)
    filled = push_pull(small, (small_w > 1e-6).astype(np.float32))
    up = cv2.resize(filled, (img.shape[1], img.shape[0]), interpolation=cv2.INTER_LINEAR)
    return img * w + up * (1 - w)


def felt_grain(img: np.ndarray, mask: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    """Rebuild the felt: smooth light from the visible felt + grain copied from clean felt."""
    known = cv2.erode((mask == 0).astype(np.uint8), np.ones((9, 9), np.uint8)).astype(np.float32)
    base = push_pull(cv2.GaussianBlur(img, (0, 0), 3), known)
    base = cv2.GaussianBlur(base, (0, 0), 10)
    # Grain: high-pass of a clean felt patch, tiled with random offsets.
    patch = img[1010:1185, 600:860]
    lowp = cv2.GaussianBlur(patch, (0, 0), 6)
    grain = (patch - lowp) / np.maximum(lowp.mean(axis=(0, 1)), 1.0)
    tile = 64
    out = np.zeros_like(img)
    weight = np.zeros(img.shape[:2], np.float32)
    win = np.outer(np.hanning(tile), np.hanning(tile)).astype(np.float32) + 1e-3
    for y in range(0, img.shape[0], tile // 2):
        for x in range(0, img.shape[1], tile // 2):
            sy = rng.integers(0, patch.shape[0] - tile)
            sx = rng.integers(0, patch.shape[1] - tile)
            g = grain[sy:sy + tile, sx:sx + tile]
            h = min(tile, img.shape[0] - y)
            w = min(tile, img.shape[1] - x)
            out[y:y + h, x:x + w] += g[:h, :w] * win[:h, :w, None]
            weight[y:y + h, x:x + w] += win[:h, :w]
    out /= weight[:, :, None]
    filled = base * (1.0 + out * 1.1)
    a = (mask > 0)[:, :, None]
    return np.where(a, filled, img)


def rail_under_plates(img: np.ndarray, top: np.ndarray) -> None:
    """The end plates hide the rail top: copy it from the next seat's span, shifted along the rail."""
    for (x0, x1, _, bottom), dx in ((SEATS[0], 163), (SEATS[4], -163)):
        for x in range(x0 - 4, x1 + 5):
            xs = x + dx
            shift = int(round(top[x] - top[xs]))
            y_from = int(top[x]) - 3
            y_to = bottom + 8
            for y in range(y_from, y_to):
                v = img[y - shift, xs]
                t = (y - (bottom - 2)) / 10.0
                if t > 0:
                    v = v * (1 - min(1.0, t)) + img[y, x] * min(1.0, t)
                img[y, x] = v


def make_table(src: np.ndarray, top: np.ndarray, rng: np.random.Generator) -> tuple[np.ndarray, np.ndarray]:
    img = src.copy()
    rail_under_plates(img, top)
    # Small slivers of the middle plates that touch the rail.
    m = blank(img.shape)
    pl = seats_mask(img.shape, 5)
    ys = np.arange(img.shape[0])[:, None]
    m[(pl > 0) & (ys >= top[None, :] - 2) & (ys < 620)] = 255
    for x0, x1, _, bottom in (SEATS[0], SEATS[4]):
        m[:, x0 - 6:x1 + 7] = 0
    img = inpaint(img, m, 4)
    felt = blank(img.shape)
    cards = np.array([[186, 706], [350, 682], [508, 684], [700, 714], [704, 1016], [186, 1016]], np.int32)
    cv2.fillPoly(felt, [cards], 255)
    cv2.rectangle(felt, (300, 940), (600, 1106), 255, -1)
    cv2.rectangle(felt, (42, 858), (272, 1160), 255, -1)
    cv2.rectangle(felt, (60, 1132), (262, 1196), 255, -1)
    cv2.rectangle(felt, (352, 1132), (542, 1196), 255, -1)
    cv2.rectangle(felt, (22, 1184), (870, 1758), 255, -1)
    img = felt_grain(img, felt, rng)
    alpha = np.clip((ys - (top[None, :] - 1.0)) / 3.0, 0.0, 1.0).astype(np.float32)
    return img, alpha


def make_hand_frame(src: np.ndarray, table: np.ndarray) -> tuple[np.ndarray, dict]:
    """The frame's top-left quarter (cards never reach its rim), keyed off the felt and mirrored."""
    x0, y0, x1, y1 = HAND_FRAME
    w, h = x1 - x0, y1 - y0
    qw, qh = w // 2, h // 2
    c = src[y0:y0 + qh, x0:x0 + qw]
    f = table[y0:y0 + qh, x0:x0 + qw]
    diff = np.abs(c - f).max(axis=2)
    a = np.clip((diff - 8.0) / 30.0, 0.0, 1.0)
    rim = np.zeros(a.shape, np.uint8)
    rim[:FRAME_RIM[1], :] = 1
    rim[:, :FRAME_RIM[0]] = 1
    a[rim == 0] = 0.0
    a = cv2.GaussianBlur(a, (0, 0), 0.6)
    am = np.maximum(a, 1e-3)[:, :, None]
    col = np.clip((c - (1.0 - a[:, :, None]) * f) / am, 0, 255)
    q = np.dstack([col, a * 255.0])
    top = np.concatenate([q, q[:, ::-1]], axis=1)
    full = np.concatenate([top, top[::-1]], axis=0)
    margins = {"left": FRAME_RIM[0] + 14, "top": FRAME_RIM[1] + 10, "right": FRAME_RIM[0] + 14, "bottom": FRAME_RIM[1] + 10}
    return full, margins


def save(path: Path, img: np.ndarray, quality: int = 92) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    u8 = np.clip(np.round(img), 0, 255).astype(np.uint8)
    if u8.shape[2] == 4:
        ok = cv2.imwrite(str(path), u8, [cv2.IMWRITE_WEBP_QUALITY, 101])
    else:
        ok = cv2.imwrite(str(path), u8, [cv2.IMWRITE_WEBP_QUALITY, quality])
    if not ok:
        raise SystemExit(f"cannot write {path}")
    print(f"{path.relative_to(HERE)} {u8.shape[1]}x{u8.shape[0]}")


def main() -> None:
    rng = np.random.default_rng(SEED)
    src = load()
    top = rail_top()
    room = make_room(src, top, rng)
    table, alpha = make_table(src, top, rng)
    frame, margins = make_hand_frame(src, table)
    cx0, cy0, cx1, cy1 = CROP
    r0, r1 = ROOM_ROWS
    t0, t1 = TABLE_ROWS
    save(OUT / "club_room.webp", room[r0:r1, cx0:cx1])
    save(OUT / "club_side.webp", room[r0:r1, SIDE_COLS[0]:SIDE_COLS[1]])
    rgba = np.dstack([table, alpha * 255.0])
    save(OUT / "club_table.webp", rgba[t0:t1, cx0:cx1])
    save(OUT / "club_hand_frame.webp", frame)
    rail = [[int(x - cx0), round(float(top[x]) - t0, 1)] for x in range(cx0, cx1, 31)]
    layout = {
        "plate_width": cx1 - cx0,
        "room_rows": [r0 - cy0, r1 - cy0],
        "table_top_in_room": t0 - r0,
        "rail_apex_in_table": round(float(top[443]) - t0, 1),
        "rail_apex_in_room": round(float(top[443]) - r0, 1),
        "rail_top_in_table": rail,
        "seats": [[x0 - cx0, x1 - cx0, round(float(top[(x0 + x1) // 2]) - b, 1)] for x0, x1, _, b in SEATS],
        "hand_frame_margins": margins,
        "hand_frame_rect": [HAND_FRAME[0] - cx0, HAND_FRAME[1] - t0, HAND_FRAME[2] - cx0, HAND_FRAME[3] - t0],
    }
    (OUT / "layout.json").write_text(json.dumps(layout, indent=1), encoding="utf-8")
    print(json.dumps({k: v for k, v in layout.items() if k != "rail_top_in_table"}))


if __name__ == "__main__":
    main()
