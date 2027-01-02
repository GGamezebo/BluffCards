"""Puts Brotli copies of the heavy files beside a web build and tells its page to ask for them first.

Usage:
  python tools/precompress.py build/packages/itch

For stores whose own compression we do not control (`Brotli` in build_targets.ps1). The page (`PACKED` in
platforms/web/head.html) takes `<file>.br` only when the host serves it as Brotli, otherwise the plain file, so both
stay in the package. Copies are cached by content in build/brotli: the engine is packed once per Godot version.
"""
import argparse
import hashlib
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import brotli

FILES = ("index.wasm", "index.pck")
MARK = "const PACKED=[];"
CACHE = Path(__file__).resolve().parent.parent / "build" / "brotli"
KEEP = 12


def packed(data: bytes) -> bytes:
    path = CACHE / f"{hashlib.md5(data).hexdigest()}.br"
    if path.exists():
        body = path.read_bytes()
        try:
            if brotli.decompress(body) == data:
                path.touch()
                return body
        except brotli.error:
            pass
    body = brotli.compress(data, quality=11, lgwin=24)
    if brotli.decompress(body) != data:
        raise ValueError("Brotli copy differs from the file")
    path.write_bytes(body)
    return body


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path, help="folder of a web build")
    folder = parser.parse_args().folder
    page = folder / "index.html"
    html = page.read_bytes().decode("utf-8")
    if html.count(MARK) != 1:
        print(f"PROBLEM: {page} has no single place for the list of packed files ({MARK})", file=sys.stderr)
        return 1
    CACHE.mkdir(parents=True, exist_ok=True)
    blobs = [(folder / name).read_bytes() for name in FILES]
    with ThreadPoolExecutor() as pool:
        bodies = list(pool.map(packed, blobs))
    for name, blob, body in zip(FILES, blobs, bodies):
        (folder / f"{name}.br").write_bytes(body)
        print(f"{name}.br: {len(blob) / 1e6:.2f} -> {len(body) / 1e6:.2f} MB")
    page.write_bytes(html.replace(MARK, f"const PACKED={json.dumps(FILES)};").encode("utf-8"))
    for old in sorted(CACHE.glob("*.br"), key=lambda p: p.stat().st_mtime, reverse=True)[KEEP:]:
        old.unlink()
    return 0


if __name__ == "__main__":
    sys.exit(main())
