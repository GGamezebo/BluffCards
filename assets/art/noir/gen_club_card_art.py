"""Art of the club card (src/ui/dialogs/club_card): python -I gen_club_card_art.py [this folder]
Sizes are design px, taken from the approved mock (1 mock px = 0.8451): shapes are drawn in mock px at the
place they have there, `piece` cuts out the box of the file.
frame / btn_*.svg = 9-slices (margins 48 / 28) · logo, ring_*, level, thumb, cards, badge, fan .svg = coloured ·
friend_*, mute, sound .svg = white, tinted by the scene · guilloche.svg = faint engraving of the whole card ·
haze.png (still smoke) + city.png (moves behind the person, margin 32 / 18) under art_mask.png · portrait_mask.png ·
felt.png (tile)."""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent) / "club_card"
K = 0.8451
CREAM, GOLD, DARK = "#f0dcbc", "#e2ae61", "#031c1b"
DEFS = ('<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f0c57c"/><stop offset="1" stop-color="#dba452"/></linearGradient>'
        '<linearGradient id="c" x1="0" y1="0" x2="0.3" y2="1"><stop offset="0" stop-color="#f6e6cb"/><stop offset="1" stop-color="#dcc6a2"/></linearGradient></defs>')


def svg(name, w, h, body, scale=2.0):
    (OUT / name).write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w * scale:g}" height="{h * scale:g}" viewBox="0 0 {w:g} {h:g}">{body}</svg>\n',
        encoding="utf-8", newline="\n")


def piece(name, w, h, ox, oy, body):
    svg(name, w, h, f'{DEFS}<g transform="scale({K}) translate({-ox:g} {-oy:g})">{body}</g>')


def chamfer(w, h, inset, cut):
    """Rectangle with cut corners, its sides `inset` from those of the outer one, all lines parallel."""
    c = cut - inset * (2 - math.sqrt(2))
    a, r, b = inset, w - inset, h - inset
    return f"M{a + c:.2f} {a}H{r - c:.2f}L{r} {a + c:.2f}V{b - c:.2f}L{r - c:.2f} {b}H{a + c:.2f}L{a} {b - c:.2f}V{a + c:.2f}Z"


def line(d, colour, width, extra=""):
    return f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{width}"{extra}/>'


def frame():
    s, cut = 144, 34
    grad = ('<defs><linearGradient id="e" x1="0" y1="0" x2="0" y2="144" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#fff3c4"/>'
            '<stop offset=".3" stop-color="#eab568"/><stop offset="1" stop-color="#eab364"/></linearGradient>'
            '<linearGradient id="m" x1="0" y1="0" x2="0" y2="144" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#ebc685"/>'
            '<stop offset=".3" stop-color="#c7944b"/><stop offset=".75" stop-color="#c7944b"/><stop offset="1" stop-color="#d9a65a"/></linearGradient></defs>')
    svg("frame.svg", s, s, grad
        + f'<path d="{chamfer(s, s, .5, cut)}" fill="#0c201e"/>'
        + line(chamfer(s, s, 2.6, cut), "url(#m)", 4.6) + line(chamfer(s, s, .9, cut), "url(#e)", 1.2) + line(chamfer(s, s, 4.6, cut), "url(#e)", 1)
        + line(chamfer(s, s, 6.2, cut), "#030d0d", 2, ' stroke-opacity=".75"')
        + line(chamfer(s, s, 10.6, cut), "url(#e)", 1.6) + line(chamfer(s, s, 12.2, cut), "#030d0d", 1.4, ' stroke-opacity=".45"'), 1)


def buttons():
    w, h, cut = 298, 92, 21
    shape = chamfer(w, h, 1, cut)
    for name, mid, side, rim in [("btn_gold", "#f1c678", "#a87a38", "#f6d694"), ("btn_gold_hover", "#ffdc96", "#c08f48", "#fff0c4")]:
        svg(name + ".svg", w, h,
            f'<defs><linearGradient id="x" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="{side}"/><stop offset=".04" stop-color="{side}" stop-opacity=".8"/><stop offset=".1" stop-color="{side}" stop-opacity=".45"/>'
            f'<stop offset=".19" stop-color="{side}" stop-opacity=".17"/><stop offset=".32" stop-color="{side}" stop-opacity=".04"/><stop offset=".5" stop-color="{side}" stop-opacity="0"/>'
            f'<stop offset=".68" stop-color="{side}" stop-opacity=".04"/><stop offset=".81" stop-color="{side}" stop-opacity=".17"/><stop offset=".9" stop-color="{side}" stop-opacity=".45"/><stop offset=".96" stop-color="{side}" stop-opacity=".8"/><stop offset="1" stop-color="{side}"/></linearGradient>'
            f'<linearGradient id="y" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="{mid}"/><stop offset=".55" stop-color="#eabb6b"/><stop offset="1" stop-color="#e5ae56"/></linearGradient>'
            f'<linearGradient id="r" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="{rim}"/><stop offset=".5" stop-color="#d9a75b"/><stop offset="1" stop-color="{rim}"/></linearGradient></defs>'
            f'<path d="{shape}" fill="url(#y)"/><path d="{shape}" fill="url(#x)"/>'
            + line(chamfer(w, h, 1.6, cut), "url(#r)", 2.4) + line(chamfer(w, h, 3.4, cut), "#8a6028", 1, ' stroke-opacity=".35"'), 1)
    for name, top, rim, alpha in [("btn_dark", "#182f2d", ("#f0c57c", "#e0a95c"), 1), ("btn_dark_off", "#101e1e", ("#98968c", "#7e7c74"), .8), ("btn_done", "#0f2523", ("#e0b26a", "#c8954e"), .55)]:
        svg(name + ".svg", w, h,
            f'<defs><linearGradient id="y" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset=".45" stop-color="#051f1e"/><stop offset="1" stop-color="{DARK}"/></linearGradient>'
            f'<linearGradient id="r" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="{rim[0]}"/><stop offset="1" stop-color="{rim[1]}"/></linearGradient></defs>'
            f'<path d="{shape}" fill="url(#y)"/>' + line(chamfer(w, h, 1.7, cut), "url(#r)", 2.6, f' stroke-opacity="{alpha}"')
            + line(chamfer(w, h, 3.8, cut), "#010b0b", 1.4, ' stroke-opacity=".6"'), 1)


SPADE = "M0 -10C3.500 -5.500 9.500 -2.500 9.500 3C9.500 6.600 5.200 8 2 5.200C2.200 7.600 3 9.300 4.300 10.300H-4.300C-3 9.300 -2.200 7.600 -2 5.200C-5.200 8 -9.500 6.600 -9.500 3C-9.500 -2.500 -3.500 -5.500 0 -10Z"


def spade(x, y, size, turn, colour):
    return f'<path transform="translate({x} {y}) rotate({turn}) scale({size})" d="{SPADE}" fill="{colour}"/>'


def small():
    cards = ""
    for x, y, w, h, turn, s in [(94.4, 647.4, 27, 43, -31, .68), (114.2, 641, 27.5, 46.5, -5, .7), (138.6, 644.8, 31.5, 46.5, 21, .78)]:
        cards += (f'<rect transform="translate({x} {y}) rotate({turn})" x="{-w / 2}" y="{-h / 2}" width="{w}" height="{h}" rx="4" fill="#041615" stroke="url(#g)" stroke-width="2.3"/>'
                  + spade(x + (-2 if turn < -20 else 0), y - .5, s, turn + 4, "url(#g)"))
    piece("logo.svg", 76, 50, 72, 616, f'<g transform="translate(0 616) scale(1 1.035) translate(0 -616.300)">{cards}</g>')
    piece("ring_menu.svg", 51, 51, 655.8, 611.8, '<circle cx="686" cy="642" r="28.700" fill="#041615" fill-opacity=".55" stroke="url(#g)" stroke-width="2.600"/>'
          + "".join(f'<circle cx="{x}" cy="642.500" r="3.700" fill="{CREAM}"/>' for x in (673.8, 686, 698.2)))
    piece("ring_close.svg", 54, 54, 734, 610, '<circle cx="766" cy="642" r="30.600" fill="#041615" fill-opacity=".55" stroke="url(#g)" stroke-width="2.600"/>'
          f'<path d="M754.800 631.500 775.800 652.500M775.800 631.500 754.800 652.500" stroke="{CREAM}" stroke-width="6"/>')
    blades = "M422 671.5Q426.300 669.500 430.600 671.500L427.700 700.500 426.300 703.500 424.900 700.500Z"
    for s in (-1, 1):
        at = lambda x, y: f"{426.300 + s * x:g} {y:g}"
        blades += f"M{at(7.500, 675.200)}L{at(13.600, 678.400)} {at(2.600, 700.200)} {at(1.700, 699.600)}Z"
        blades += f"M{at(15.900, 681.800)}L{at(20.300, 685.300)} {at(1.500, 703)} {at(3.300, 700.200)}Z"
    piece("fan.svg", 34, 29, 406.1, 669.4, f'<path d="{blades}" fill="url(#g)"/>')
    piece("level.svg", 64, 59, 518.1, 918.1, '<path d="M536.500 919.400H575.500L592.700 935.600V970.300L575.500 986.700H536.500L519.300 970.300V935.600Z" fill="#041615" fill-opacity=".5" stroke="url(#g)" stroke-width="2.500"/>')
    piece("thumb.svg", 39, 37, 528.9, 1005.2,
          '<path fill="url(#g)" fill-rule="evenodd" d="M531 1023.500H539.600Q541.200 1023.500 541.200 1025.100V1046.100Q541.200 1047.700 539.600 1047.700H531.100Q529.500 1047.700 529.500 1046.100V1025.100Q529.500 1023.500 531 1023.500ZM535.300 1040a2.100 2.100 0 1 0 .01 0Z"/>'
          '<path fill="url(#g)" d="M543.600 1032C543.600 1027 552.600 1021 552.800 1011.500C552.800 1008.500 553.600 1006.700 555.400 1006.700C558.400 1006.700 560.400 1009.500 560.400 1013C560.400 1016.500 559 1019.500 558.500 1022.600H570.500C573.600 1022.600 574.800 1025.600 573.400 1028.300C574.300 1030 574.200 1032 572.600 1033.700C573.300 1035.600 572.800 1037.600 571.200 1039C571.600 1041 570.900 1042.700 569.500 1043.900C569.300 1046.300 567.700 1047.600 565.300 1047.600H549C546.500 1047.600 543.600 1046.200 543.600 1044.300Z"/>')
    piece("cards.svg", 43, 46, 526.6, 1076.6,
          '<g transform="translate(544.500 1106.300) rotate(-17)"><rect x="-13" y="-19" width="26" height="38" rx="3" fill="url(#c)"/><rect x="-8.500" y="-13.500" width="17" height="27" rx="1" fill="#0a2422"/></g>'
          '<g transform="translate(557.700 1103.700) rotate(9.500)"><rect x="-16.300" y="-24.300" width="32.600" height="48.600" rx="5" fill="#04100f" fill-opacity=".55"/><rect x="-15.300" y="-23.300" width="30.600" height="46.600" rx="4" fill="url(#c)"/>'
          '<g fill="#6b5a44"><circle cx="-11" cy="-18.500" r=".9"/><circle cx="11" cy="18.500" r=".9"/><circle cx="11" cy="-18.500" r=".7" fill-opacity=".5"/><circle cx="-11" cy="18.500" r=".7" fill-opacity=".5"/></g></g>'
          + spade(557.8, 1103.8, .84, 9, "#04100f"))
    svg("badge.svg", 51, 51, '<defs><radialGradient id="d"><stop offset="0" stop-color="#8d1b1b"/><stop offset="1" stop-color="#761313"/></radialGradient>'
        '<radialGradient id="s"><stop offset=".8" stop-color="#000" stop-opacity=".5"/><stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient></defs>' + DEFS
        + '<circle cx="25.500" cy="26.200" r="25.300" fill="url(#s)"/><circle cx="25.500" cy="25" r="24.900" fill="url(#c)"/><circle cx="25.500" cy="25" r="21.300" fill="url(#d)" stroke="#4b0b0b" stroke-opacity=".5" stroke-width=".7"/>')


def actions():
    person = ('<path d="M127 1235.400C133.600 1235.400 138.800 1240.700 138.800 1248.400C138.800 1255.700 133.600 1261.400 127 1261.400C120.400 1261.400 115.200 1255.700 115.200 1248.400C115.200 1240.700 120.400 1235.400 127 1235.400Z"/>')
    bitten = 'M104 1284.500C103.700 1273.500 109 1268.500 121 1265.200C125 1266.800 129.500 1266.800 133.500 1265.200C135.300 1265.200 136.200 1266.200 136.200 1268C136.200 1271.700 138.300 1274.300 143.500 1274.700V1286.500H106Q104 1286.500 104 1284.500Z'
    whole = f'<g fill="#fff">{person}<path d="{bitten}"/>'
    piece("friend_add.svg", 52, 44, 103, 1235, whole + '<path d="M150.700 1254.300H155.900V1262.900H164.300V1268.200H155.900V1276.900H150.700V1268.200H142V1262.900H150.700Z"/></g>')
    piece("friend_done.svg", 52, 44, 103, 1235, whole + '</g><path d="M143.500 1265.500 150.500 1272.500 162.300 1257.500" fill="none" stroke="#fff" stroke-width="5.200"/>')
    piece("friend_sent.svg", 52, 44, 103, 1235, whole + '</g><circle cx="153.200" cy="1265.500" r="9.300" fill="none" stroke="#fff" stroke-width="3.200"/><path d="M153.200 1260V1266L157 1268.500" fill="none" stroke="#fff" stroke-width="2.800"/>')
    speaker = ('<path d="M460 1248H467.500Q469 1248 469 1249.500V1270.500Q469 1272 467.500 1272H460Q458.400 1272 458.400 1270.500V1249.500Q458.400 1248 460 1248Z"/>'
               '<path d="M471.400 1249.500 486.800 1236Q490 1234.800 490 1238V1282.500Q490 1286 486.800 1284.300L471.400 1270.800Z"/>')
    piece("mute.svg", 48, 44, 457.4, 1234.4, f'<g fill="#fff">{speaker}</g><path d="M497.500 1252.700 513 1268.300M513 1252.700 497.500 1268.300" stroke="#fff" stroke-width="4.600"/>')
    piece("sound.svg", 48, 44, 457.4, 1234.4, f'<g fill="#fff">{speaker}</g><path d="M496 1252.500A11 11 0 0 1 496 1268M502.500 1245.500A21 21 0 0 1 502.500 1275" fill="none" stroke="#fff" stroke-width="4" stroke-linecap="round"/>')


def spline(points, n=70):
    p = np.array([2 * np.array(points[0]) - points[1], *points, 2 * np.array(points[-1]) - points[-2]], float)
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n // (len(points) - 1), endpoint=False):
            a, b, c, d = p[i - 1:i + 3]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [p[-2]])


def guilloche():
    """Bundles of fine lines between two curves, mock px. (from, to, lines, wave, waves along, alpha)"""
    bundles = [
        ([(500, 700), (590, 745), (680, 735), (745, 800), (770, 860), (828, 915)], [(520, 680), (610, 694), (700, 685), (780, 712), (815, 755), (840, 790)], 22, 4, 4, .15),
        ([(828, 800), (760, 850), (735, 920), (770, 985), (828, 1030)], [(828, 860), (800, 885), (785, 925), (800, 965), (828, 990)], 13, 4, 3, .14),
        ([(828, 960), (770, 985), (690, 1010), (655, 1070), (690, 1163)], [(828, 1040), (800, 1050), (775, 1075), (765, 1110), (790, 1163)], 20, 4.5, 4, .15),
        ([(495, 1163), (540, 1105), (600, 1075), (660, 1085), (700, 1163)], [(540, 1163), (570, 1135), (605, 1120), (640, 1130), (660, 1163)], 11, 4, 3, .13),
        ([(40, 1180), (160, 1200), (300, 1180), (480, 1195), (826, 1180)], [(40, 1330), (180, 1345), (420, 1325), (620, 1345), (820, 1325)], 26, 7, 7, .075)]
    body = ""
    for a, b, n, amp, waves, alpha in bundles:
        alpha *= .95
        a, b = spline(a), spline(b)
        t = np.linspace(0, 1, len(a))
        for i in range(n):
            k = i / (n - 1)
            shift = amp * (np.sin(2 * math.pi * waves * t + 4 * k) + .3 * np.sin(2 * math.pi * waves * 2.3 * t - 3 * k)) * (0.4 + math.sin(math.pi * k))
            p = a * (1 - k) + b * k + np.stack([shift * .5, shift], -1)
            d = "M" + "L".join(f"{(x - 16) * K:.1f} {(y - 578) * K:.1f}" for x, y in p)
            body += f'<path d="{d}" stroke-opacity="{alpha * (0.55 + 0.45 * math.sin(math.pi * k)):.3f}"/>'
    clip = chamfer(692, 661, 11.5, 34)
    svg("guilloche.svg", 692, 661, f'<defs><clipPath id="i"><path d="{clip}"/></clipPath></defs><g clip-path="url(#i)" fill="none" stroke="#a9d6c8" stroke-width=".65">{body}</g>', 1.5)


def smooth(v):
    v = np.clip(v, 0, 1)
    return v * v * (3 - 2 * v)


def noise(w, h, size, seed):
    """Soft clouds, about -1..1."""
    rng = np.random.default_rng(seed)
    small = rng.normal(size=(max(2, h // size + 2), max(2, w // size + 2))).astype(np.float32)
    big = np.array(Image.fromarray(small).resize((w, h), Image.BICUBIC))
    return big / (np.abs(big).max() + 1e-6)


def painterly(w, h, seed):
    return .5 * noise(w, h, 90, seed) + .3 * noise(w, h, 34, seed + 1) + .2 * noise(w, h, 13, seed + 2)


# Tones of the smoke read off the mock where nothing covers it, the rest between them: rows y, columns x (mock px).
TONE_X = [28, 60, 100, 220, 350, 390, 410, 430, 455, 480, 500]
TONES = {
    705: [(10, 24, 23), (12, 25, 25), (15, 27, 26), (18, 31, 30), (20, 34, 33), (20, 36, 35), (18, 37, 35), (16, 34, 32), (16, 36, 34), (15, 35, 33), (14, 33, 31)],
    760: [(20, 30, 28), (23, 31, 29), (32, 37, 32), (36, 42, 38), (36, 46, 45), (37, 49, 47), (40, 50, 47), (35, 47, 45), (25, 41, 40), (17, 36, 35), (13, 32, 30)],
    820: [(34, 38, 33), (40, 42, 36), (48, 48, 41), (56, 57, 50), (62, 64, 57), (58, 63, 58), (57, 63, 58), (52, 59, 55), (37, 50, 47), (19, 38, 36), (13, 32, 30)],
    880: [(57, 53, 44), (62, 56, 46), (66, 61, 51), (74, 70, 60), (88, 82, 70), (94, 87, 73), (80, 78, 66), (70, 71, 61), (56, 61, 53), (31, 44, 40), (17, 34, 31)],
    940: [(51, 48, 40), (54, 50, 42), (58, 54, 45), (64, 60, 51), (82, 76, 63), (84, 78, 64), (72, 70, 58), (58, 60, 51), (42, 50, 44), (25, 40, 36), (17, 34, 31)],
    1000: [(48, 45, 36), (47, 43, 35), (47, 42, 34), (48, 46, 39), (50, 50, 43), (52, 53, 45), (46, 49, 42), (38, 45, 40), (28, 40, 36), (17, 34, 31), (13, 32, 30)],
    1060: [(22, 26, 23), (27, 29, 26), (30, 32, 28), (34, 36, 32), (38, 41, 36), (38, 42, 37), (35, 41, 37), (29, 39, 35), (20, 35, 32), (13, 31, 30), (11, 30, 29)],
    1110: [(22, 26, 24), (24, 28, 25), (26, 30, 27), (28, 32, 29), (30, 34, 31), (29, 33, 30), (27, 32, 29), (23, 34, 32), (15, 32, 30), (12, 31, 29), (11, 31, 28)],
    1150: [(18, 26, 24), (20, 27, 25), (22, 28, 26), (24, 29, 27), (26, 30, 27), (26, 30, 27), (23, 31, 28), (18, 33, 30), (14, 32, 30), (12, 32, 30), (12, 32, 30)],
}


def haze():
    w, h = 784, 800
    ys = sorted(TONES)
    grid = np.array([TONES[y] for y in ys], np.float32)
    px, py = 28 + (np.arange(w) + .5) / 2 / K, 691 + (np.arange(h) + .5) / 2 / K
    rgb = np.zeros((h, w, 3), np.float32)
    for c in range(3):
        rows = np.array([np.interp(px, TONE_X, row) for row in grid[..., c]])
        rgb[..., c] = np.array([np.interp(py, ys, rows[:, i]) for i in range(w)]).T
    # The coarse grid must not show.
    kernel = np.exp(-.5 * (np.arange(-70, 71) / 26) ** 2)
    for axis in (0, 1):
        rgb = np.apply_along_axis(lambda v: np.convolve(np.pad(v, 70, mode="edge"), kernel / kernel.sum(), "valid"), axis, rgb)
    # Brush strokes: noise read along the slopes of slower clouds.
    slow, fine = noise(w, h, 120, 31) * 60, noise(w + 200, h + 200, 7, 32)
    yy, xx = np.mgrid[0:h, 0:w]
    strokes = np.mean([fine[(yy + 100 + np.sin(slow / 9) * t).astype(int), (xx + 100 + np.cos(slow / 9) * t).astype(int)] for t in range(-12, 13, 2)], 0)
    grain = (painterly(w, h, 11) * .34 + strokes / np.abs(strokes).max() * .06)[..., None] + np.random.default_rng(5).normal(size=(h, w, 1)) * .022
    rgb = np.clip(rgb * (1 + grain), 0, 255)
    a = 1 - smooth((px - 420) / 76)
    out = np.dstack([rgb, np.broadcast_to(a[None, :] * 255, (h, w))]).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(OUT / "haze.png", optimize=True)


def over(rgb, a, colour, s):
    """Lays colour with alpha s over (rgb, a), straight alpha."""
    out_a = s + a * (1 - s)
    rgb = (colour * s[..., None] + rgb * (a * (1 - s))[..., None]) / np.maximum(out_a, 1e-4)[..., None]
    return rgb, out_a


def city():
    """Everything in mock px, x 28..492, y 691..1165 is the resting place; the rest is the way of the parallax.
    Planes back to front: distant towers in the haze, mist, far row with dim lights, low mist, near row,
    street glow, lit windows with halos, red mast lights."""
    w, h, ss = 912, 872, 2
    f = 2 * K * ss
    at = lambda x, y: ((x - 28) * f + 64 * ss, (y - 691) * f + 36 * ss)
    r3 = lambda x, y: at(340 + x / 6, 800 + y / 6)
    rng = np.random.default_rng(7)
    dist, far, near, light, dim, red = (Image.new("L", (w * ss, h * ss)) for _ in range(6))
    dd, df, dn, dl, dm, dr = (ImageDraw.Draw(im) for im in (dist, far, near, light, dim, red))
    box = lambda d, x0, y0, x1, y1, v=255, to=r3: d.rectangle([to(x0, y0), to(x1, y1)], fill=v)
    low = 1200
    # Distant row: thin towers, masts and a few faint lights, only half seen through the haze.
    x = -30.0
    while x < 570:
        bw = rng.uniform(9, 24)
        top = rng.uniform(955, 1015)
        box(dd, x, top, x + bw, low, 255, at)
        if rng.random() < .18:
            m = x + bw / 2
            box(dd, m - .8, top - rng.uniform(10, 26), m + .8, top, 255, at)
        for _ in range(int(bw // 6)):
            if rng.random() < .35:
                lx, ly = rng.uniform(x + 1, x + bw - 2), rng.uniform(top + 4, 1060)
                box(dm, lx, ly, lx + 1.4, ly + 2.2, 60, at)
        x += bw * rng.uniform(.7, 1.05)
    # Far row: runs behind the person and beyond both edges.
    for x0, x1, y in [(-20, 6, 1048), (6, 30, 1012), (30, 47, 1036), (47, 66, 1020), (66, 92, 1050), (92, 120, 985), (120, 150, 1010), (150, 176, 960),
                      (176, 214, 1000), (214, 240, 948), (240, 282, 985), (282, 306, 940), (306, 332, 972), (332, 352, 958), (352, 371, 978),
                      (496, 520, 965), (520, 556, 940)]:
        box(df, x0, y, x1, low, 200, at)
    box(df, 104, 968, 106, 990, 200, at)
    box(df, 293, 922, 295, 945, 200, at)
    # Near row, traced by numbers.
    box(dn, 187, 887, 324, 2400); box(dn, 323, 748, 465, 2400); box(dn, 465, 805, 498, 2400, 215)
    box(dn, 389, 715, 395, 750); box(dn, 294, 865, 300, 890); box(dn, 246, 840, 249, 890, 190); box(dn, 384, 660, 387, 676, 120)
    box(dn, 700, 930, 742, 2400, 225); box(dn, 704, 815, 742, 932, 110); box(dn, 740, 815, 858, 2400, 225); box(dn, 858, 915, 1010, 2400, 200); box(dn, 796, 775, 800, 818, 210)
    box(dn, 497, 552, 700, 2400)
    dn.polygon([r3(*p) for p in [(527, 553), (527, 508), (560, 482), (560, 362), (578, 345), (586, 345), (590, 270), (596, 180), (599, 92), (602, 92), (606, 180), (611, 270), (616, 345),
                                 (624, 345), (638, 360), (638, 482), (667, 508), (667, 553)]], fill=255)
    for x0, y0, x1, y1, v in [(521, 636, 557, 710, 255), (521, 726, 557, 775, 240), (521, 840, 557, 900, 220), (521, 992, 554, 1021, 215), (666, 840, 679, 902, 170), (668, 948, 682, 977, 165),
                              (333, 1003, 384, 1083, 255), (333, 1123, 384, 1203, 235), (423, 1003, 452, 1081, 215), (423, 1129, 452, 1169, 215), (766, 1035, 808, 1090, 120),
                              (768, 1120, 806, 1161, 100), (840, 1040, 866, 1105, 28), (569, 408, 580, 445, 150), (611, 408, 624, 445, 165), (390, 876, 404, 886, 110)]:
        box(dl, x0, y0, x1, y1, v)
        if x1 - x0 > 25:  # The frame between the panes.
            m = (x0 + x1) / 2
            box(dl, m - 2.5, y0, m + 2.5, y1, 40)
    for y in (1043,):
        box(dl, 333, y - 1.5, 384, y + 1.5, 90); box(dl, 423, y - 3, 452, y + 3, 30)
    # Scattered dimmer windows of the near row, so its walls are not dead dark.
    for x0, y0, x1, y1 in [(187, 887, 324, 1500), (323, 748, 465, 1500), (497, 552, 700, 1500), (700, 930, 742, 1500), (740, 815, 858, 1500), (858, 915, 1010, 1500)]:
        for wy in np.arange(y0 + 30, y1, 42):
            for wx in np.arange(x0 + 14, x1 - 22, 30):
                if rng.random() < .1:
                    box(dl, wx, wy, wx + 12, wy + 18, int(rng.uniform(70, 170)))
    # Lights of the far row, seen once the picture moves, and a few more at random.
    for x, y in [(12, 1040), (98, 1006), (110, 1022), (160, 985), (225, 975), (290, 962), (313, 990), (508, 985), (532, 962), (541, 975)]:
        box(dm, x, y, x + 2.4, y + 5.4, 150, at)
    for _ in range(40):
        x, y = rng.uniform(-15, 370), rng.uniform(970, 1060)
        box(dm, x, y, x + 2, y + 3.6, int(rng.uniform(60, 130)), at)
    # Red lights on the masts and the spire.
    for x0, y0, x1, y1 in [(596, 96, 605, 106), (793, 768, 803, 778), (387, 707, 397, 717), (381, 653, 390, 661)]:
        box(dr, x0, y0, x1, y1)
    arr = lambda im, blur: np.array(im.filter(ImageFilter.GaussianBlur(blur * ss)).resize((w, h), Image.LANCZOS), np.float32) / 255
    d_, f_, n_ = arr(dist, 2.2), arr(far, .9), arr(near, .45)
    l_, glow, bloom = arr(light, .4), arr(light, 7), arr(light, 20)
    m_, m_glow = arr(dim, .6), arr(dim, 5)
    r_, r_glow = arr(red, .5), arr(red, 4)
    my = 691 + ((np.arange(h) + .5) - 36) / 2 / K
    mx = 28 + ((np.arange(w) + .5) - 64) / 2 / K
    fog, wisps = painterly(w, h, 23), painterly(w, h, 41)
    drop = lambda y0, y1: 1 - smooth((my[:, None] + fog * 22 - y0) / (y1 - y0))
    band = lambda y0, half: np.exp(-((my[:, None] + fog * 26 - y0) / half) ** 2) * (.55 + .45 * wisps)
    d_ = d_ * .4 * drop(1030, 1110)
    f_ = f_ * .55 * drop(1010, 1120)
    n_ = n_ * .93 * drop(975, 1090)
    tone_n = np.stack([np.interp(mx, [360, 420, 460, 500], v) for v in ([38, 30, 23, 13], [43, 40, 35, 30], [39, 37, 32, 28])], -1)[None] * np.interp(my, [810, 900, 1000], [.8, .92, 1.08])[:, None, None]
    tone_n = tone_n * (1 + fog[..., None] * .16)
    tone_f = np.array([22, 31, 29], np.float32)
    tone_d = np.array([46, 52, 47], np.float32) * (1 + fog[..., None] * .08)
    amber = np.array([226, 164, 78], np.float32) * (1 + noise(w, h, 9, 3)[..., None] * .12)
    rgb, a = np.zeros((h, w, 3), np.float32), np.zeros((h, w), np.float32)
    rgb, a = over(rgb, a, tone_d, d_)
    rgb, a = over(rgb, a, np.array([58, 60, 52], np.float32), np.clip(band(1040, 60) * .3, 0, 1))
    rgb, a = over(rgb, a, tone_f, f_)
    rgb, a = over(rgb, a, np.array([200, 150, 92], np.float32), np.clip(m_ * .6 + m_glow * .12, 0, 1) * drop(1040, 1110))
    rgb, a = over(rgb, a, np.array([52, 56, 50], np.float32), np.clip(band(1072, 40) * .24, 0, 1))
    rgb, a = over(rgb, a, tone_n, n_)
    street = np.exp(-((my[:, None] - 1068) / 26) ** 2) * np.interp(mx, [350, 385, 490, 510], [0, 1, 1, 0])[None] * (.6 + .4 * wisps) * .16
    rgb, a = over(rgb, a, np.array([150, 108, 62], np.float32), np.clip(street, 0, 1))
    warm = np.clip(glow * .16 + bloom * .08, 0, 1)
    rgb, a = over(rgb, a, amber, np.clip(l_ + warm * (1 - l_), 0, 1))
    rgb, a = over(rgb, a, np.array([214, 70, 52], np.float32), np.clip(r_ + r_glow * .35, 0, 1) * .9)
    Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a * 255]).astype(np.uint8), "RGBA").save(OUT / "city.png", optimize=True)


def masks():
    def save(name, a):
        img = np.full((*a.shape, 4), 255, np.uint8)
        img[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
        Image.fromarray(img, "RGBA").save(OUT / name, optimize=True)
    x = np.arange(392) / 391
    save("art_mask.png", np.tile(1 - smooth((x - .86) / .14), (400, 1)))
    x, y = np.meshgrid(np.arange(300) / 299, np.arange(375) / 374)
    # Soft only at the very right and the lower right corner: the shoulder there stays in sight.
    corner = np.hypot(np.clip((x - .78) / .22, 0, None), np.clip((y - .84) / .16, 0, None))
    save("portrait_mask.png", (1 - smooth((x - .93) / .07)) * (1 - smooth((corner - .9) / .2)) * smooth(y / .03))


def felt():
    """Short woollen fibres: noise stretched both ways, tiles without a seam (wrapped blur by FFT)."""
    rng = np.random.default_rng(4)
    n = 256
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    acc = np.zeros((n, n))
    for angle in (0.5, 1.35, 2.4):
        c, s = math.cos(angle), math.sin(angle)
        along, across = fx * c + fy * s, -fx * s + fy * c
        kernel = np.exp(-(along / 0.09) ** 2 - (across / 0.34) ** 2)
        acc += np.real(np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * kernel))
    acc /= acc.std()
    a = np.clip(np.abs(acc) * 9, 0, 30).astype(np.uint8)
    rgb = np.stack([np.where(acc > 0, 150, 0), np.where(acc > 0, 215, 0), np.where(acc > 0, 200, 0)], -1).astype(np.uint8)
    Image.fromarray(np.dstack([rgb, a]), "RGBA").save(OUT / "felt.png", optimize=True)

OUT.mkdir(exist_ok=True)
frame(); buttons(); small(); actions(); guilloche(); haze(); city(); masks(); felt()
