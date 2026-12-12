"""Game textures of the two approved card backs from their untouched sources.

    python -I prep_card_backs.py          (in this folder)

Sources (never overwritten): concept/style-studies/noir-club/card-backs/
    approved/{classic-green,leather-black}-source.png   the two approved backs (RGBA)
    04-art-deco-spade.png, 05-casino-spade.png           art deco and casino (RGB, card on a dark background)
Writes:
    concept/style-studies/noir-club/card-backs/masters/<name>-master.png   lossless master, full source
        resolution, canvas cut to the outer edge of the gold frame
    assets/art/noir/backs/<name>.png                                        game texture (TEXTURE_H tall)

Why: the generated sources keep alpha 248..253 inside the card (the pile would show through the top
card), faint alpha 1..18 junk with random colours around it (halos once filtered), a dark matte pixel
along the frame and loose strips beyond the top / bottom edge. The card itself is an exact rounded
rectangle, so its silhouette is fitted (an RGB source has no alpha: its silhouette is read from the
contrast of the gold frame against the background colour of its corners) (sub-pixel edges + corner radius) and rebuilt analytically:
alpha 255 inside, 0 outside, a one-pixel anti-aliased ramp only on the silhouette. Colours are not
keyed or thresholded: the art is kept as it is, only the outermost 1.5 px ring takes the colour of the
gold just inside it, and every transparent pixel carries the nearest edge colour (no dark / random
fringe from filtering and mipmaps).

Game texture: the card is resampled (Lanczos, colour only) so that its height is 138/140 of the
texture height with the same transparent margin around it as the face card has (card_paper_plain.svg:
98 x 138 in 100 x 140). Same visible height as a face card, and the frame's edge is anti-aliased by
the texture filter, not cut by the quad's raster edge, so a turning card's frame does not crawl.
"""

from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SOURCES = ROOT / "concept/style-studies/noir-club/card-backs"
MASTERS = ROOT / "concept/style-studies/noir-club/card-backs/masters"
OUT = HERE / "backs"
BACKS = {
    "classic_green": "approved/classic-green-source.png",
    "leather_black": "approved/leather-black-source.png",
    # RGB sources: the card on a dark background, no alpha.
    "art_deco": "04-art-deco-spade.png",
    "casino": "05-casino-spade.png",
}
# Biggest back on screen: the «four» burst card (150 x 214 design px, lifted x1.2) on a 2160 px tall
# screen or a 3x phone ≈ 430..510 px; 768 keeps it at or under 1:1 with mipmaps for everything smaller.
TEXTURE_H = 770
# Outline of the face card (card_paper_plain.svg, viewBox 100 x 140): rect 1..99 x 1..139, rx 8.5,
# stroke 1.6 → its outer edge 0.2 from the canvas side, corner radius 9.3. The back gets the same.
FACE_VIEW = (100.0, 140.0)
FACE_EDGE = 0.2
FACE_RADIUS = 9.3
# How each back gains the face's width: `edge` = share of the width at each side kept 1:1 (frame lines,
# corner ornaments), `ramp` = smooth transition, then the field stretches evenly; `keep` = pasted 1:1
# over the stretched field with a soft edge in a plain area: the spade, or a circle (u, v, r).
PROFILES = {
# `grow` = source px of the plain field around the spade pasted too: it covers the stretched copy of the
# spade and its shadow underneath. A circle (the chip) is pasted as it is; the stretched chip peeking out
# beside it is painted over by its rays continued along the radius (they fan out from its centre).
    "classic_green": {"edge": 0.16, "ramp": 0.06, "keep": "spade", "grow": 44.0},
    "leather_black": {"edge": 0.18, "ramp": 0.06, "keep": "spade", "grow": 48.0},
    "art_deco": {"edge": 0.06, "ramp": 0.05, "keep": "spade", "grow": 44.0},
    "casino": {"edge": 0.22, "ramp": 0.06, "keep": ("circle", 0.497, 0.4887, 0.335), "grow": 2.0},
}
KEEP_FEATHER = 10.0  # source px of the soft edge of what is pasted
RING = 1.5            # px of the source edge whose colour is replaced by the gold just inside


def edge_crossings(alpha: np.ndarray, threshold: float = 128.0):
    """Sub-pixel edges (continuous coords) of the card: first rise over `threshold` from each border."""
    h, w = alpha.shape

    def inward(line: np.ndarray):
        found = []
        for start, d in ((0, 1), (len(line) - 1, -1)):
            i = start
            while line[i] < threshold:
                i += d
            a0, a1 = line[i - d], line[i]
            f = (threshold - a0) / (a1 - a0) if a1 != a0 else 0.5
            found.append(i - d + d * f + 0.5)
        return found

    rows = np.array([inward(alpha[y]) for y in range(int(h * 0.26), int(h * 0.74))])
    cols = np.array([inward(alpha[:, x]) for x in range(int(w * 0.25), int(w * 0.75))])
    left, right = np.median(rows, axis=0)
    top, bottom = np.median(cols, axis=0)
    return left, right, top, bottom


def corner_radius(alpha: np.ndarray, left: float, right: float, top: float, bottom: float) -> float:
    """Radius that fits the four corners' boundary best (boundary at the 50% alpha crossing)."""
    h, w = alpha.shape
    ys, xs = np.mgrid[0:h, 0:w]
    near = _in_corners(xs, ys, left, right, top, bottom, 170.0)
    xs, ys, values = xs[near] + 0.5, ys[near] + 0.5, alpha[near] / 255.0
    best = (1e18, 0.0)
    for radius in np.arange(40.0, 160.0, 0.25):
        sdf = rounded_rect_sdf(xs, ys, left, right, top, bottom, radius)
        band = np.abs(sdf) < 3.0
        predicted = np.clip(0.5 - sdf[band], 0.0, 1.0)
        error = float(np.mean((predicted - values[band]) ** 2))
        if error < best[0]:
            best = (error, float(radius))
    return best[1]


def _in_corners(xs, ys, left, right, top, bottom, reach):
    near_x = (xs < left + reach) | (xs > right - reach)
    near_y = (ys < top + reach) | (ys > bottom - reach)
    return near_x & near_y


def rounded_rect_sdf(x, y, left, right, top, bottom, radius):
    """Signed distance (px, negative inside) to a rounded rectangle given by its outer edges."""
    cx, cy = (left + right) * 0.5, (top + bottom) * 0.5
    hx, hy = (right - left) * 0.5 - radius, (bottom - top) * 0.5 - radius
    qx, qy = np.abs(x - cx) - hx, np.abs(y - cy) - hy
    outside = np.hypot(np.maximum(qx, 0.0), np.maximum(qy, 0.0))
    inside = np.minimum(np.maximum(qx, qy), 0.0)
    return outside + inside - radius


def coverage(sdf: np.ndarray) -> np.ndarray:
    return np.clip(0.5 - sdf, 0.0, 1.0)


def silhouette_alpha(rgb: np.ndarray) -> np.ndarray:
    """Coverage estimate of an RGB card on a plain background: distance from the corners' colour,
    scaled so the gold just inside the edge reads as opaque."""
    corners = np.concatenate([rgb[:6, :6], rgb[:6, -6:], rgb[-6:, :6], rgb[-6:, -6:]]).reshape(-1, 3)
    distance = np.linalg.norm(rgb - np.median(corners, axis=0), axis=2)
    h, w = distance.shape
    peaks = [distance[y, :60].max() for y in range(int(h * 0.3), int(h * 0.7), 7)]
    peaks += [distance[:60, x].max() for x in range(int(w * 0.3), int(w * 0.7), 7)]
    return np.clip(distance / (0.8 * np.median(peaks)), 0.0, 1.0) * 255.0


def clean(name: str, source: Path) -> dict:
    image = Image.open(source)
    rgba = np.asarray(image.convert("RGBA")).astype(np.float64)
    if "A" not in image.getbands():
        rgba[..., 3] = silhouette_alpha(rgba[..., :3])
    alpha = rgba[..., 3]
    left, right, top, bottom = edge_crossings(alpha)
    radius = corner_radius(alpha, left, right, top, bottom)
    h, w = alpha.shape
    ys, xs = np.mgrid[0:h, 0:w]
    sdf = rounded_rect_sdf(xs + 0.5, ys + 0.5, left, right, top, bottom, radius)
    # Colour: keep the art; the outer ring and everything outside take the nearest good pixel's colour.
    good = sdf <= -RING
    _, (iy, ix) = ndimage.distance_transform_edt(~good, return_indices=True)
    rgb = rgba[..., :3][iy, ix]
    mask = coverage(sdf)
    stats = {
        "name": name, "source": source.name, "size": (w, h),
        "edges": (left, right, top, bottom), "radius": radius,
        "card": (right - left, bottom - top), "aspect": (right - left) / (bottom - top),
        "inner_alpha": (float(alpha[good].min()), float(alpha[good].max())),
        "junk_outside": int(((alpha > 0) & (mask == 0.0)).sum()),
    }
    # Master: canvas cut to the outer edge of the frame (every pixel the silhouette touches).
    x0, x1 = int(np.floor(left)), int(np.ceil(right))
    y0, y1 = int(np.floor(top)), int(np.ceil(bottom))
    master = np.dstack([rgb, mask * 255.0])[y0:y1, x0:x1]
    MASTERS.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.round(master).astype(np.uint8), "RGBA").save(MASTERS / f"{name.replace('_', '-')}-master.png", optimize=True)
    stats["master"] = (x1 - x0, y1 - y0)
    stats["rgb"] = rgb
    return stats


def keep_mask(stats: dict, keep, grow: float) -> np.ndarray:
    """Soft mask (source pixels) of what must stay 1:1: the spade (gold, holes filled, the smallest gold
    shape around the card's centre) or a circle (u, v of the card, radius in card widths)."""
    left, right, top, bottom = stats["edges"]
    card_w, card_h = stats["card"]
    rgb = stats["rgb"]
    h, w = rgb.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    if isinstance(keep, tuple):
        _, u, v, r = keep
        dist = np.hypot(xs + 0.5 - (left + u * card_w), ys + 0.5 - (top + v * card_h)) - r * card_w - grow
    else:
        red, green, blue = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        gold = (red > 140) & (green > 90) & (blue < 130) & (red - blue > 70)
        labels, count = ndimage.label(gold)
        cx, cy = int(left + card_w * 0.5), int(top + card_h * 0.48)
        best = None
        for index in range(1, count + 1):
            component = labels == index
            if component.sum() < 500:
                continue
            filled = ndimage.binary_fill_holes(component)
            if filled[cy, cx] and (best is None or filled.sum() < best.sum()):
                best = filled
        if best is None:
            raise SystemExit(f"{stats['name']}: no spade found around the centre")
        dist = ndimage.distance_transform_edt(~best) - grow
    return np.clip(1.0 - dist / KEEP_FEATHER, 0.0, 1.0)


def fill_rays(remapped: np.ndarray, mask: np.ndarray, source_x: np.ndarray, rows: np.ndarray, shift: float,
              left: float, pasted: np.ndarray) -> np.ndarray:
    """Where the stretched circle peeks out beside the pasted one, continue the stretched rays outward
    along the radius from the pasted circle's centre (a sunburst keeps its colour along a ray)."""
    grid_y, grid_x = np.meshgrid(rows.astype(np.float64), source_x, indexing="ij")
    stretched = ndimage.map_coordinates(mask, [grid_y, grid_x], order=1, mode="constant") > 0.0
    covered = stretched | (pasted > 0.0)
    ys, xs = np.nonzero(pasted >= 1.0)
    cy, cx = (ys.min() + ys.max()) * 0.5, (xs.min() + xs.max()) * 0.5
    angles = np.linspace(-np.pi, np.pi, 7201)
    reach = np.zeros_like(angles)
    for i, angle in enumerate(angles):
        radius = 0.0
        while True:
            y, x = int(round(cy + np.sin(angle) * radius)), int(round(cx + np.cos(angle) * radius))
            if not (0 <= y < covered.shape[0] and 0 <= x < covered.shape[1]) or not covered[y, x]:
                break
            radius += 1.0
        reach[i] = radius + 3.0
    gap = stretched & (pasted < 1.0)
    gy, gx = np.nonzero(gap)
    angle = np.arctan2(gy - cy, gx - cx)
    radius = np.interp(angle, angles, reach)
    sample_y, sample_x = cy + np.sin(angle) * radius, cx + np.cos(angle) * radius
    out = remapped.copy()
    for c in range(3):
        out[gy, gx, c] = ndimage.map_coordinates(remapped[..., c], [sample_y, sample_x], order=1, mode="nearest")
    return out


def stretch_profile(k: float, edge: float, ramp: float):
    """Horizontal map of the card, u (source share of width) → share of the wider card: slope 1 within
    `edge` of each side (frame, corner ornaments), a raised-cosine `ramp`, then an even stretch of the
    field so that the whole card is `k` times wider. Returns (u grid, cumulative target share)."""
    stretch = (k - 2.0 * edge - ramp) / (1.0 - 2.0 * edge - ramp)
    u = np.linspace(0.0, 1.0, 200001)
    side = np.minimum(u, 1.0 - u)
    t = np.clip((side - edge) / ramp, 0.0, 1.0)
    density = 1.0 + (stretch - 1.0) * (0.5 - 0.5 * np.cos(np.pi * t))
    cumulative = np.concatenate([[0.0], np.cumsum((density[1:] + density[:-1]) * 0.5 * np.diff(u))])
    return u, cumulative / cumulative[-1], stretch


def game_texture(stats: dict) -> tuple:
    """Game texture with the outline of the face card (card_paper_plain.svg): the card fills a 5:7 canvas
    as the face does; the art keeps its height and its frame, corners and spade 1:1, the field between
    takes the missing width."""
    left, right, top, bottom = stats["edges"]
    card_w, card_h = stats["card"]
    width = int(round(TEXTURE_H * FACE_VIEW[0] / FACE_VIEW[1]))
    x0, x1 = width * FACE_EDGE / FACE_VIEW[0], width * (1.0 - FACE_EDGE / FACE_VIEW[0])
    y0, y1 = TEXTURE_H * FACE_EDGE / FACE_VIEW[1], TEXTURE_H * (1.0 - FACE_EDGE / FACE_VIEW[1])
    scale = (y1 - y0) / card_h
    k = (x1 - x0) / (card_w * scale)
    profile = PROFILES[stats["name"]]
    u, share, stretch = stretch_profile(k, profile["edge"], profile["ramp"])
    # Full-resolution remap of the card's columns (rows untouched), then the kept part pasted 1:1.
    wide = card_w * k
    rows = np.arange(int(np.floor(top)) - 2, int(np.ceil(bottom)) + 2)
    columns = np.arange(int(np.ceil(wide)))
    source_x = left + np.interp((columns + 0.5) / wide, share, u) * card_w - 0.5
    grid_y, grid_x = np.meshgrid(rows.astype(np.float64), source_x, indexing="ij")
    rgb = stats["rgb"]
    remapped = np.dstack([ndimage.map_coordinates(rgb[..., c], [grid_y, grid_x], order=3, mode="nearest") for c in range(3)])
    mask = keep_mask(stats, profile["keep"], profile["grow"])
    ys_, xs_ = np.nonzero(mask > 0.0)
    centre = (xs_.min() + xs_.max() + 1) * 0.5 - left
    shift = wide * np.interp(centre / card_w, u, share) - centre
    patch_x = (columns + 0.5) - shift + left - 0.5
    grid_y, grid_x = np.meshgrid(rows.astype(np.float64), patch_x, indexing="ij")
    patch = np.dstack([ndimage.map_coordinates(rgb[..., c], [grid_y, grid_x], order=3, mode="nearest") for c in range(3)])
    weight = ndimage.map_coordinates(mask, [grid_y, grid_x], order=1, mode="constant")[..., None]
    if isinstance(profile["keep"], tuple):
        remapped = fill_rays(remapped, mask, source_x, rows, shift, left, weight[..., 0])
    remapped = remapped * (1.0 - weight) + patch * weight
    # Down to the texture (Lanczos), the card placed on the face's outline.
    pad = 64
    image = Image.fromarray(np.round(np.clip(np.pad(remapped, ((pad, pad), (pad, pad), (0, 0)), mode="edge"), 0, 255)).astype(np.uint8), "RGB")
    sx = wide / (x1 - x0)
    card_top = top - rows[0]
    box = (pad - x0 * sx, pad + card_top - y0 * sx, pad + wide + (width - x1) * sx, pad + card_top + card_h + (TEXTURE_H - y1) * sx)
    colour = np.asarray(image.resize((width, TEXTURE_H), Image.Resampling.LANCZOS, box=box)).astype(np.float64)
    # Alpha: the face's outline at the texture's own resolution (a crisp one-pixel ramp).
    ys, xs = np.mgrid[0:TEXTURE_H, 0:width]
    sdf = rounded_rect_sdf(xs + 0.5, ys + 0.5, x0, x1, y0, y1, width * FACE_RADIUS / FACE_VIEW[0])
    alpha = coverage(sdf)
    # Transparent pixels keep the nearest edge colour (filtering / mipmaps never pull in a fringe).
    good = sdf <= -1.0
    _, (iy, ix) = ndimage.distance_transform_edt(~good, return_indices=True)
    colour = np.where((sdf > -1.0)[..., None], colour[iy, ix], colour)
    texture = np.dstack([colour, alpha * 255.0])
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{stats['name']}.png"
    Image.fromarray(np.round(np.clip(texture, 0, 255)).astype(np.uint8), "RGBA").save(path, optimize=True)
    return path, (width, TEXTURE_H), (x0, y0, x1 - x0, y1 - y0, k, stretch, stats["radius"] * scale)


def main() -> None:
    for name, file in BACKS.items():
        stats = clean(name, SOURCES / file)
        path, size, card = game_texture(stats)
        l, r, t, b = stats["edges"]
        print(f"{name}: source {stats['size']} edges L{l:.2f} R{r:.2f} T{t:.2f} B{b:.2f} radius {stats['radius']:.2f}"
              f" card {stats['card'][0]:.1f}x{stats['card'][1]:.1f} aspect {stats['aspect']:.4f}"
              f" inner alpha was {stats['inner_alpha'][0]:.0f}..{stats['inner_alpha'][1]:.0f}"
              f" junk px removed {stats['junk_outside']} master {stats['master']}")
        print(f"  -> {path.relative_to(ROOT)} {size[0]}x{size[1]} card at x{card[0]:.2f} y{card[1]:.2f} {card[2]:.2f}x{card[3]:.2f};"
              f" width x{card[4]:.4f}, field stretched x{card[5]:.4f}; art corner radius {card[6]:.1f} px -> face {size[0] * FACE_RADIUS / FACE_VIEW[0]:.1f}")


if __name__ == "__main__":
    main()
