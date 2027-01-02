"""Weighs a built package and looks for files that must not be in it. Reads only.

Usage:
  python tools/package_check.py build/packages/yandex --budget-mb 15
  python tools/package_check.py build/packages/android/BluffCards.apk --top 20

A folder = a web build: "first load" is what the browser downloads before the game starts, packs of
late.json and portraits come later. Sizes are after gzip (any host can do that) and, when the `brotli` module
is installed, after Brotli. The budget is checked on gzip. Exit code 1 = over the budget, a stray file inside or a
file missing.
"""
import argparse
import gzip
import json
import struct
import sys
import zipfile
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

# Tools and sources: the game never reads them.
STRAY = ("addons/godot_ai/", "addons/hfsm_editor/", "addons/ui_preview/", "addons/platform_export/", "platforms/",
         "promo-video/", "tools/", "tests/", "server/", "concept/", ".claude/", "build/", "bin/")
WEB_FILES = ("index.html", "index.js", "index.wasm", "index.pck")
ENCRYPTED_DIR, REL_BASE = 1, 2


def pack_entries(data: bytes) -> list[tuple[str, int, int]]:
    """(path, offset, size) of every file of a Godot pack."""
    if data[:4] != b"GDPC":
        raise ValueError("not a Godot pack")
    version = struct.unpack_from("<I", data, 4)[0]
    flags, base = struct.unpack_from("<IQ", data, 20) if version >= 2 else (0, 0)
    if flags & ENCRYPTED_DIR:
        raise ValueError("encrypted pack")
    at = struct.unpack_from("<Q", data, 32)[0] if version >= 3 else (32 if version >= 2 else 20) + 64
    count = struct.unpack_from("<I", data, at)[0]
    at += 4
    found = []
    for _ in range(count):
        length = struct.unpack_from("<I", data, at)[0]
        path = data[at + 4:at + 4 + length].rstrip(b"\0").decode("utf-8")
        at += 4 + length
        offset, size = struct.unpack_from("<QQ", data, at)
        at += 32 + (4 if version >= 2 else 0)
        found.append((path.removeprefix("res://"), offset + (base if flags & REL_BASE or version >= 3 else 0), size))
    return found


def read_files(target: Path) -> dict[str, bytes]:
    """Files of the game inside a pack, apk, aab or exe with a pack beside it."""
    if target.suffix in (".apk", ".aab"):
        with zipfile.ZipFile(target) as archive:
            names = [n for n in archive.namelist() if "assets/" in n and not n.endswith("/")]
            files = {n.split("assets/", 1)[1]: archive.read(n) for n in names}
        # Godot keeps the files of an APK as they are, or packed in one piece.
        for name in [n for n in files if n.endswith(".pck")]:
            files.update(unpack(files.pop(name)))
        return files
    return unpack(target.read_bytes())


def unpack(data: bytes) -> dict[str, bytes]:
    return {path: data[offset:offset + size] for path, offset, size in pack_entries(data)}


def brotli_size(data: bytes) -> int | None:
    try:
        import brotli
    except ImportError:
        return None
    return len(brotli.compress(data, quality=9, lgwin=24))


def mb(size: int | None) -> str:
    return "      —" if size is None else f"{size / 1e6:7.2f}"


def print_contents(files: dict[str, bytes], top: int) -> None:
    groups: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    for path, data in files.items():
        name = ".godot" if path.startswith(".godot/") else "/".join(path.split("/")[:2])
        group = groups[f"{name} *{Path(path).suffix}"]
        group[0] += 1
        group[1] += len(data)
    print("inside:")
    for name, (count, size) in sorted(groups.items(), key=lambda g: -g[1][1])[:top]:
        print(f"  {mb(size)} MB {count:5}  {name}")
    for path, data in sorted(files.items(), key=lambda f: -len(f[1]))[:top]:
        print(f"  {len(data) / 1e3:7.0f} KB  {path}")


def check(target: Path, budget_mb: float, top: int) -> list[str]:
    problems = []
    if target.is_dir() and (target / "index.html").exists():
        for name in WEB_FILES:
            if not (target / name).exists():
                problems.append(f"missing {name}")
        if problems:
            return problems
        files = unpack((target / "index.pck").read_bytes())
        late = [pack["file"] for pack in json.loads(files.get("late.json", b"[]"))]
        problems += [f"missing {name} named in late.json" for name in late if not (target / name).exists()]
        names = [*WEB_FILES, *(n for n in late if (target / n).exists())]
        page = (target / "index.html").read_text(encoding="utf-8")
        names += [p.name for p in sorted(target.iterdir())
                  if p.name not in names and (f'"{p.name}"' in page or p.name.endswith(".worklet.js"))]
        blobs = [(target / name).read_bytes() for name in names]
        with ThreadPoolExecutor() as pool:
            gz = list(pool.map(lambda b: len(gzip.compress(b, 6)), blobs))
            br = list(pool.map(brotli_size, blobs))
        print("     raw    gzip  brotli, MB")
        first_gz = first_br = 0
        for name, blob, g, b in zip(names, blobs, gz, br):
            print(f" {mb(len(blob))} {mb(g)} {mb(b)}  {name}{'  (after the start)' if name in late else ''}")
            if name not in late:
                first_gz += g
                first_br += b or 0
        portraits = sum(p.stat().st_size for p in target.glob("bust-*.webp"))
        print(f" {mb(portraits)} {mb(portraits)} {mb(portraits)}  portraits  (one by one, when seen)")
        print(f"first load: {mb(first_gz).strip()} MB gzip, {mb(first_br or None).strip()} MB Brotli")
        copies = {name: (target / f"{name}.br").stat().st_size for name in names if (target / f"{name}.br").exists()}
        if copies:
            ours = sum(copies.get(name, g) for name, g in zip(names, gz) if name not in late)
            print(f"with our Brotli copies: {mb(ours).strip()} MB where the host serves .br")
        if budget_mb and first_gz > budget_mb * 1e6:
            problems.append(f"first load is {first_gz / 1e6:.2f} MB, the budget is {budget_mb:g} MB")
    else:
        if target.is_dir():
            target = next(iter(sorted(target.glob("*.pck"))), target / "no .pck in the folder")
        if not target.exists():
            return [f"missing {target}"]
        files = read_files(target)
        size = target.stat().st_size + sum(p.stat().st_size for p in target.parent.glob("*.exe"))
        print(f"package: {size / 1e6:.1f} MB")
        if budget_mb and size > budget_mb * 1e6:
            problems.append(f"the package is {size / 1e6:.1f} MB, the budget is {budget_mb:g} MB")
    stray = sorted(path for path in files if path.startswith(STRAY))
    if stray:
        problems.append(f"{len(stray)} stray files inside: {', '.join(stray[:5])}")
    if top:
        print_contents(files, top)
    return problems


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("target", type=Path, help="folder of a build, .pck, .apk or .aab")
    parser.add_argument("--budget-mb", type=float, default=0, help="largest allowed size, 1 MB = 1 000 000 bytes")
    parser.add_argument("--top", type=int, default=0, help="also list the N heaviest groups and files")
    args = parser.parse_args()
    problems = check(args.target, args.budget_mb, args.top)
    for problem in problems:
        print(f"PROBLEM: {problem}", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
