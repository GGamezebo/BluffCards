"""Compares the window «Новый уровень» with its approved picture.

Input: build/level-up/mock-852x1846.png, made by
  godot --path . --script res://tests/e2e/level_up_review.gd -- --sizes=852x1846 --only=mock
Writes to --out (build/level-up by default): compare-side.png (approved | game), compare-blend.png (50/50),
compare-diff.png (difference, brighter = further). Prints the box of every part in px of the picture and its
offsets; exit 1 when an offset is over --limit. The portrait is left out: the game shows the player's own.
Needs Pillow and numpy (requirements.txt).

  python .claude/utils/compare_level_up.py
  python .claude/utils/compare_level_up.py --limit 4 --json
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops

PROJECT_ROOT = Path(__file__).resolve().parents[2]
APPROVED = PROJECT_ROOT / ".claude/plans/progress/refs/level-up-title.png"
WINDOW = (0, 300, 852, 1540)


def lum(p):
    return p[..., 0] * .3 + p[..., 1] * .59 + p[..., 2] * .11


def light(level):
    return lambda p: lum(p) > level


def gold(p):
    return (p[..., 0] > 150) & (p[..., 0] - p[..., 2] > 60)


def dark(p):
    return lum(p) < 80


# Part → search window in the picture and what counts as the part.
PARTS = {
    "frame": ((4, 300, 848, 1540), light(120)),
    "title": ((112, 362, 750, 460), light(150)),
    "emblem": ((246, 700, 597, 840), lambda p: gold(p) & (lum(p) > 105)),
    "number": ((322, 580, 536, 743), light(190)),
    "wing left": ((140, 618, 240, 740), lambda p: gold(p) & (lum(p) > 120)),
    "wing right": ((610, 618, 710, 740), lambda p: gold(p) & (lum(p) > 120)),
    "divider": ((150, 862, 700, 878), gold),
    "divider fan": ((388, 834, 464, 902), gold),
    "caption": ((476, 945, 790, 1012), light(150)),
    "name": ((478, 1016, 806, 1122), gold),
    "small divider": ((510, 1126, 760, 1180), gold),
    "button": ((60, 1262, 792, 1400), gold),
    "button text": ((200, 1290, 650, 1372), dark),
    "later": ((300, 1410, 550, 1470), light(150)),
}


def box(image, window, mask):
    x0, y0, x1, y1 = window
    hit = mask(image[y0:y1, x0:x1].astype(float))
    xs, ys = np.where(hit.sum(0) >= 2)[0], np.where(hit.sum(1) >= 2)[0]
    if not len(xs) or not len(ys):
        return None
    return [int(x0 + xs[0]), int(y0 + ys[0]), int(x0 + xs[-1] + 1), int(y0 + ys[-1] + 1)]


def run(shot, out):
    approved, game = Image.open(APPROVED).convert("RGB"), Image.open(shot).convert("RGB")
    a, b = approved.crop(WINDOW), game.crop(WINDOW)
    side = Image.new("RGB", (a.width * 2 + 16, a.height))
    side.paste(a, (0, 0))
    side.paste(b, (a.width + 16, 0))
    side.save(out / "compare-side.png")
    Image.blend(a, b, .5).save(out / "compare-blend.png")
    ImageChops.difference(a, b).point(lambda v: min(255, v * 2)).save(out / "compare-diff.png")
    ra, ga = np.asarray(approved), np.asarray(game)
    parts = {}
    for name, (window, mask) in PARTS.items():
        want, got = box(ra, window, mask), box(ga, window, mask)
        parts[name] = {"approved": want, "game": got, "off": [g - w for g, w in zip(got, want)] if want and got else None}
    return {"parts": parts, "worst": max((max(map(abs, p["off"])) if p["off"] else 999) for p in parts.values())}


def main():
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--shot", type=Path, default=PROJECT_ROOT / "build/level-up/mock-852x1846.png")
    parser.add_argument("--out", type=Path, default=PROJECT_ROOT / "build/level-up")
    parser.add_argument("--limit", type=int, default=6, help="largest allowed offset, px of the picture")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    if not args.shot.exists():
        print(f"no shot: {args.shot}", file=sys.stderr)
        return 1
    result = run(args.shot, args.out)
    if args.json:
        print(json.dumps(result, ensure_ascii=False))
    else:
        for name, p in result["parts"].items():
            print(f"{name:14} {p['approved']} → {p['game']}  off {p['off']}")
        print("worst offset:", result["worst"])
    return 0 if result["worst"] <= args.limit else 1


if __name__ == "__main__":
    sys.exit(main())
