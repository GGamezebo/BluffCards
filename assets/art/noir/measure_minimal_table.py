"""Measure the minimal table of the approved sketch (plan club-table, 06-minimal-table.md).

Reads only the left half of concept/style-studies/noir-club/minimal-table.webp (the phone screen up
to the white divider) and writes the numbers the club room is tuned by to club/minimal_table.json:
- screen: the phone screen inside the white margin (px of the sketch);
- rail: top and bottom of the rail per column, the fit top = apex + depth * |t| ^ power
  (t = -1 .. 1 across the screen width), its thickness and the colour profile across it;
- backdrop / felt: colours of free spots (no seat, card or UI) as (u, v) in the screen, 0..1.

Run in this folder: python -I measure_minimal_table.py  (Pillow, numpy)
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SOURCE = HERE.parents[2] / "concept/style-studies/noir-club/minimal-table.webp"
OUT = HERE / "club/minimal_table.json"
DIVIDER = 625  # first white column between the two screens
WHITE = 200  # a margin pixel has every channel above this
CREAM_BLUE = 150  # card paper has a blue channel above this; the rail's bronze stays below
RAIL_SEARCH = (395, 530)  # rows where the rail runs (sketch px)
# Free spots (sketch px, centre and half size): nothing but the backdrop or the felt.
BACKDROP_SPOTS = [(40, 120), (313, 112), (585, 120), (20, 300), (606, 300), (140, 170), (490, 170), (313, 400), (20, 440), (606, 440)]
FELT_SPOTS = [(313, 450), (230, 470), (400, 470), (60, 520), (566, 520), (25, 620), (600, 620), (200, 770), (430, 780), (313, 835), (25, 980), (600, 980), (313, 1100), (313, 1110), (25, 1200), (600, 1200)]
SPOT = 4


def screen_rect(img):
    dark = img[:, :DIVIDER].min(axis=2) < WHITE
    rows = np.where(dark[:, DIVIDER // 2])[0]
    cols = np.where(dark[img.shape[0] // 2])[0]
    return int(cols.min()), int(rows.min()), int(cols.max()) + 1, int(rows.max()) + 1


def warm(px):
    """The rail is brown / bronze: red over blue; backdrop and felt are teal (blue over red). Cards
    are cream (bright blue channel too), so they never count."""
    cream = px[..., 2] > CREAM_BLUE
    return (px[..., 0] - px[..., 2] > 6) & ~cream


def rail_columns(img, x0, x1):
    top, bottom = {}, {}
    for x in range(x0 + 2, x1 - 2):
        col = img[RAIL_SEARCH[0]:RAIL_SEARCH[1], x]
        hot = np.where(warm(col) & (col.max(axis=1) > 30))[0]
        if hot.size < 8:
            continue
        # the longest warm run is the rail body (a seat plate's gold line is a short run)
        runs = np.split(hot, np.where(np.diff(hot) > 2)[0] + 1)
        run = max(runs, key=len)
        if len(run) < 14:
            continue
        top[x] = RAIL_SEARCH[0] + int(run[0])
        bottom[x] = RAIL_SEARCH[0] + int(run[-1]) + 1
    return top, bottom


def drop_outliers(top, bottom, window=9, limit=4):
    """A card corner or the centre glint can break a column: keep columns near their neighbours."""
    xs = sorted(top)
    keep = {}
    for i, x in enumerate(xs):
        near = [top[v] for v in xs[max(0, i - window):i + window + 1]]
        if abs(top[x] - np.median(near)) <= limit:
            keep[x] = top[x]
    return keep, {x: bottom[x] for x in keep}


def fit_curve(top, x0, x1):
    cx = (x0 + x1) * 0.5
    half = (x1 - x0) * 0.5
    xs = np.array(sorted(top))
    ys = np.array([top[x] for x in xs], float)
    ts = np.abs((xs - cx) / half)
    best = None
    for power in np.arange(1.2, 6.01, 0.05):
        a = np.vstack([np.ones_like(ts), ts ** power]).T
        coef, res, *_ = np.linalg.lstsq(a, ys, rcond=None)
        err = float(np.sqrt(np.mean((a @ coef - ys) ** 2)))
        if best is None or err < best[3]:
            best = (float(coef[0]), float(coef[1]), float(power), err)
    return best


def profile(img, top, bottom, xs, steps=24):
    """Mean colour across the rail (0 = top edge, 1 = bottom edge) and 1.2 thickness of felt below."""
    rows = []
    for x in xs:
        if x not in top:
            continue
        t, b = top[x], bottom[x]
        span = b - t
        ys = [t + span * (i / steps) for i in range(int(steps * 2.2) + 1)]
        rows.append([img[min(int(round(y)), img.shape[0] - 1), x] for y in ys])
    return np.mean(np.array(rows, float), axis=0).round(1).tolist()


def spots(img, rect, points):
    x0, y0, x1, y1 = rect
    out = []
    for x, y in points:
        patch = img[y - SPOT:y + SPOT + 1, x - SPOT:x + SPOT + 1].reshape(-1, 3)
        out.append({"u": round((x - x0) / (x1 - x0), 3), "v": round((y - y0) / (y1 - y0), 3), "rgb": np.median(patch, axis=0).astype(int).tolist()})
    return out


def main():
    img = np.asarray(Image.open(SOURCE).convert("RGB")).astype(int)
    rect = screen_rect(img)
    x0, y0, x1, y1 = rect
    width, height = x1 - x0, y1 - y0
    top, bottom = drop_outliers(*rail_columns(img, x0, x1))
    apex, depth, power, err = fit_curve(top, x0, x1)
    centre = [x for x in top if abs(x - (x0 + x1) / 2) < 12]
    ends = [x for x in top if abs(x - (x0 + x1) / 2) > width * 0.38]
    thick_c = float(np.mean([bottom[x] - top[x] for x in centre]))
    thick_e = float(np.mean([bottom[x] - top[x] for x in ends]))
    data = {
        "source": "concept/style-studies/noir-club/minimal-table.webp (left half)",
        "screen": {"rect": list(rect), "width": width, "height": height},
        "rail": {
            "apex_y": round(apex - y0, 1),
            "apex_share_of_height": round((apex - y0) / height, 4),
            "edge_share_of_height": round((apex + depth - y0) / height, 4),
            "depth": round(depth, 1),
            "depth_share_of_width": round(depth / width, 4),
            "power": round(power, 2),
            "fit_rms_px": round(err, 2),
            "thickness_centre": round(thick_c, 1),
            "thickness_ends": round(thick_e, 1),
            "thickness_share_of_height": round(thick_c / height, 4),
            "thickness_share_of_width": round(thick_c / width, 4),
            "profile_centre": profile(img, top, bottom, centre),
            "profile_side": profile(img, top, bottom, [x for x in top if abs(x - (x0 + x1) / 2) > width * 0.2 and abs(x - (x0 + x1) / 2) < width * 0.3]),
            "top_samples": {str(x - x0): top[x] - y0 for x in sorted(top)[::12]},
        },
        "backdrop": spots(img, rect, BACKDROP_SPOTS),
        "felt": spots(img, rect, FELT_SPOTS),
    }
    OUT.write_text(json.dumps(data, indent=1, ensure_ascii=False), encoding="utf-8")
    r = data["rail"]
    print("screen", rect, "apex %.3f edge %.3f power %.2f rms %.1f thick %.1f/%.1f" % (r["apex_share_of_height"], r["edge_share_of_height"], r["power"], r["fit_rms_px"], thick_c, thick_e))


if __name__ == "__main__":
    main()
