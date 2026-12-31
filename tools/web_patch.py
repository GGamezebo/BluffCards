"""Sends only the changed bytes of a big file (used by deploy_host.ps1 for index.pck).

The host describes the file it has, the PC writes a patch against that description, the host builds
the new file and checks its SHA-256. Runs on both sides, Python 3 stdlib only.

  python web_patch.py sums  <old file> <sums>              # on the host: hashes of its blocks
  python web_patch.py diff  <sums> <new file> <patch>      # on the PC: blocks to reuse + new bytes
  python web_patch.py apply <old file> <patch> <new file>  # on the host: fails if the result differs
"""
import hashlib
import struct
import sys
import zlib
from pathlib import Path

BLOCK = 2048
HASH = 8
STEP = 16  # files inside a pack start at multiples of 16
OP = struct.Struct("<BII")  # kind (0 copy, 1 new bytes), block or length, count of blocks


def block_hash(data: bytes) -> bytes:
    return hashlib.blake2b(data, digest_size=HASH).digest()


def sums(old: bytes) -> bytes:
    return b"".join(block_hash(old[i:i + BLOCK]) for i in range(0, len(old) - BLOCK + 1, BLOCK))


def diff(known: bytes, new: bytes) -> bytes:
    index: dict[bytes, int] = {}
    for i in range(0, len(known), HASH):
        index.setdefault(known[i:i + HASH], i // HASH)
    out = bytearray(hashlib.sha256(new).digest())
    pos = start = 0

    def put_new(end: int) -> None:
        if end > start:
            out.extend(OP.pack(1, end - start, 0))
            out.extend(new[start:end])

    while pos + BLOCK <= len(new):
        block = index.get(block_hash(new[pos:pos + BLOCK]))
        if block is None:
            pos += STEP
            continue
        put_new(pos)
        out.extend(OP.pack(0, block, 1))
        pos += BLOCK
        start = pos
    put_new(len(new))
    return zlib.compress(bytes(out), 9)


def apply(old: bytes, patch: bytes) -> bytes:
    data = zlib.decompress(patch)
    out, pos = bytearray(), 32
    while pos < len(data):
        kind, value, count = OP.unpack_from(data, pos)
        pos += OP.size
        if kind:
            out += data[pos:pos + value]
            pos += value
        else:
            out += old[value * BLOCK:(value + count) * BLOCK]
    if hashlib.sha256(out).digest() != data[:32]:
        raise ValueError("the patched file differs from the original")
    return bytes(out)


def main() -> int:
    args = sys.argv[1:]
    count = {"sums": 3, "diff": 4, "apply": 4}
    if not args or count.get(args[0]) != len(args):
        print(__doc__, file=sys.stderr)
        return 2
    read = [Path(p).read_bytes() for p in args[1:-1]]
    try:
        result = {"sums": sums, "diff": diff, "apply": apply}[args[0]](*read)
    except (ValueError, zlib.error) as error:
        print(f"web_patch: {error}", file=sys.stderr)
        return 1
    Path(args[-1]).write_bytes(result)
    print(f"{args[0]}: {len(result)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
