"""«Путь игрока» against its approved picture: side by side, half over half, and the mean colour difference by zones.
First: godot --path . --script res://tests/e2e/player_path_review.gd -- --sizes=934x1684 --only=mock
Then:  python .claude/utils/compare_player_path.py [shot.png] [--out build/player-path]"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
REFERENCE = ROOT / ".claude/plans/progress/refs/player-path-rewards.png"
# Zones of the mock, px: x0, y0, x1, y1. The portrait is another picture of the same person: judged by eye.
ZONES = {"header": (0, 0, 934, 95), "portrait": (24, 95, 515, 390), "panel": (515, 115, 910, 390), "level 5": (40, 400, 910, 565),
         "level 7": (40, 625, 910, 760), "here": (40, 820, 910, 915), "level 10": (40, 918, 910, 1190), "range": (30, 1210, 910, 1280),
         "level 15": (40, 1300, 910, 1455), "button": (30, 1495, 905, 1640)}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("shot", nargs="?", default=str(ROOT / "build/player-path/mock-934x1684.png"))
    parser.add_argument("--out", default=str(ROOT / "build/player-path"))
    args = parser.parse_args()
    reference, shot = Image.open(REFERENCE).convert("RGB"), Image.open(args.shot).convert("RGB")
    if shot.size != reference.size:
        raise SystemExit("the shot is %s, the reference %s" % (shot.size, reference.size))
    out = Path(args.out)
    side = Image.new("RGB", (reference.width * 2 + 8, reference.height))
    side.paste(reference, (0, 0))
    side.paste(shot, (reference.width + 8, 0))
    side.save(out / "compare-side.png")
    Image.blend(reference, shot, 0.5).save(out / "compare-overlay.png")
    a, b = np.asarray(reference, float), np.asarray(shot, float)
    for name, (x0, y0, x1, y1) in ZONES.items():
        print("%-9s mean difference %5.1f of 255" % (name, np.abs(a[y0:y1, x0:x1] - b[y0:y1, x0:x1]).mean()))


if __name__ == "__main__":
    main()
