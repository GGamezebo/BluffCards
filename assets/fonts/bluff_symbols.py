"""Build BluffSymbols-Bold.ttf: the few UI symbols Nunito Bold has no glyph for (← → ✓ ★ ↺ ↻ ◆).

Nunito is the only game font; on desktop Godot falls back to system fonts for missing glyphs, but the
web build has none and shows empty boxes. This font is Nunito's fallback (Nunito-Bold.ttf.import).
Glyphs are drawn here from strokes as thick as Nunito Bold's minus, on its math axis and metrics.

Run from the project root:  python assets/fonts/bluff_symbols.py   (needs fontTools)
"""
import math
import pathlib

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

OUT = pathlib.Path(__file__).with_name("BluffSymbols-Bold.ttf")
UPM = 1000
ASCENT, DESCENT = 1011, -353  # Nunito Bold hhea
AXIS = 287  # centre of Nunito's minus sign
STROKE = 96  # Nunito Bold minus is 88 tall, hyphen 100
HALF = STROKE / 2
ROUND = 32  # sides of the polygon used for round caps and joins


def clockwise(points):
    area = sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]))
    return points if area < 0 else points[::-1]


def disc(c, r=HALF):
    return clockwise([(c[0] + r * math.cos(2 * math.pi * i / ROUND), c[1] + r * math.sin(2 * math.pi * i / ROUND))
                      for i in range(ROUND)])


def bar(p, q, w=HALF):
    dx, dy = q[0] - p[0], q[1] - p[1]
    length = math.hypot(dx, dy)
    nx, ny = -dy / length * w, dx / length * w
    return clockwise([(p[0] + nx, p[1] + ny), (q[0] + nx, q[1] + ny), (q[0] - nx, q[1] - ny), (p[0] - nx, p[1] - ny)])


def stroke(points):
    """Polyline with round caps and joins as overlapping clockwise contours (nonzero fill unites them)."""
    contours = [disc(p) for p in points]
    contours += [bar(p, q) for p, q in zip(points, points[1:])]
    return contours


def arrow(direction):
    left, right, head = 70, 750, 230
    tip, tail = (right, AXIS) if direction > 0 else (left, AXIS), (left, AXIS) if direction > 0 else (right, AXIS)
    back = tip[0] - direction * head
    return stroke([tail, tip]) + stroke([(back, AXIS + head), tip, (back, AXIS - head)])


def check():
    return stroke([(90, 330), (285, 135), (650, 560)])


def star():
    cx, cy, outer, inner = 410, 330, 370, 155
    points = []
    for i in range(10):
        r = outer if i % 2 == 0 else inner
        a = math.pi / 2 + i * math.pi / 5
        points.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return [clockwise(points)]


def anticlockwise_arrow():
    """Open circle run counter-clockwise from the top-left round to the top-right, head at the gap."""
    cx, cy, r = 400, AXIS + 20, 290
    start, end = math.radians(135), math.radians(420)
    steps = 28
    arc = [(cx + r * math.cos(start + (end - start) * i / steps), cy + r * math.sin(start + (end - start) * i / steps))
           for i in range(steps + 1)]
    tip = arc[-1]
    tx, ty = -math.sin(end), math.cos(end)  # direction of travel at the end
    nx, ny = math.cos(end), math.sin(end)  # outward radius
    head = 170
    wing_out = (tip[0] - tx * head + nx * head * 0.8, tip[1] - ty * head + ny * head * 0.8)
    wing_in = (tip[0] - tx * head - nx * head * 0.8, tip[1] - ty * head - ny * head * 0.8)
    return stroke(arc) + stroke([wing_out, tip, wing_in])


def mirrored(contours):
    """Left-right mirror image (↺ → ↻); contours re-wound clockwise."""
    return [clockwise([(-x, y) for x, y in contour]) for contour in contours]


def diamond():
    cx, cy, w, h = 330, AXIS + 40, 250, 330
    return [clockwise([(cx, cy + h), (cx + w, cy), (cx, cy - h), (cx - w, cy)])]


def centred(contours, advance):
    """Shift the drawing so it sits in the middle of its advance width."""
    xs = [x for contour in contours for x, _ in contour]
    dx = (advance - (max(xs) - min(xs))) / 2 - min(xs)
    return [[(x + dx, y) for x, y in contour] for contour in contours]


GLYPHS = {
    0x2190: ("uni2190", 900, centred(arrow(-1), 900)),
    0x2192: ("uni2192", 900, centred(arrow(1), 900)),
    0x2713: ("uni2713", 780, centred(check(), 780)),
    0x2605: ("uni2605", 860, centred(star(), 860)),
    0x21BA: ("uni21BA", 860, centred(anticlockwise_arrow(), 860)),
    0x21BB: ("uni21BB", 860, centred(mirrored(anticlockwise_arrow()), 860)),
    0x25C6: ("uni25C6", 660, centred(diamond(), 660)),
}


def glyph(contours):
    pen = TTGlyphPen(None)
    for contour in contours:
        pen.moveTo((round(contour[0][0]), round(contour[0][1])))
        for x, y in contour[1:]:
            pen.lineTo((round(x), round(y)))
        pen.closePath()
    return pen.glyph()


def build():
    order = [".notdef"] + [name for name, _, _ in GLYPHS.values()]
    fb = FontBuilder(UPM, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap({code: name for code, (name, _, _) in GLYPHS.items()})
    glyphs = {".notdef": TTGlyphPen(None).glyph()}
    metrics = {".notdef": (500, 0)}
    for name, advance, contours in GLYPHS.values():
        glyphs[name] = glyph(contours)
    fb.setupGlyf(glyphs)
    glyf = fb.font["glyf"]
    for name, advance, _ in GLYPHS.values():
        metrics[name] = (advance, glyf[name].xMin if hasattr(glyf[name], "xMin") else 0)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=ASCENT, descent=DESCENT)
    fb.setupNameTable({"familyName": "BluffSymbols", "styleName": "Bold"})
    fb.setupOS2(sTypoAscender=ASCENT, sTypoDescender=DESCENT, sTypoLineGap=0,
                usWinAscent=ASCENT, usWinDescent=-DESCENT, usWeightClass=700)
    fb.setupPost()
    fb.save(OUT)
    print("wrote", OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    build()
