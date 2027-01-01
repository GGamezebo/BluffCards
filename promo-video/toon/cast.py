"""Cast and props of the interrogation cartoon: the cop, the robber, cards, banana, text. Ink style of papa_tim.py."""
import os
import cairo as C
import papa_tim as pt
from fontTools.ttLib import TTFont
from fontTools.pens.basePen import BasePen
from math import sin, cos, pi, atan2
F, L, el, smc, bez, limb, path, hx, mul, mix = pt.F, pt.L, pt.el, pt.smc, pt.bez, pt.limb, pt.path, pt.hx, pt.mul, pt.mix
W, H = 1080, 1920
FONTS = {k: TTFont(os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", v)) for k, v in dict(big="impact.ttf", say="ariblk.ttf").items()}


class Pen(BasePen):
    def __init__(s, gs, c): super().__init__(gs); s.c = c
    def _moveTo(s, p): s.c.move_to(*p)
    def _lineTo(s, p): s.c.line_to(*p)
    def _curveToOne(s, a, b, d): s.c.curve_to(*a, *b, *d)
    def _closePath(s): s.c.close_path()


def width(txt, size, font="big"):
    f = FONTS[font]; m = f.getBestCmap(); return sum(f["hmtx"][m[ord(ch)]][0] for ch in txt) * size / f["head"].unitsPerEm


def text(c, txt, x, y, size, col="ffffff", line="241a26", lw=.16, font="big", rot=0, p=1., shadow=1, fit=1000):
    """centred line; p = pop-in 0..1"""
    if p <= 0: return
    w = width(txt, size, font); size *= min(1, fit / w); w = min(w, fit)
    f = FONTS[font]; gs = f.getGlyphSet(); m = f.getBestCmap(); k = size / f["head"].unitsPerEm; z = 1.6 - .6 * p
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(z, z); c.translate(-w / 2, size * .36)
    def run():
        c.new_path(); q = 0
        for ch in txt: c.save(); c.translate(q, 0); c.scale(k, -k); gs[m[ord(ch)]].draw(Pen(gs, c)); c.restore(); q += f["hmtx"][m[ord(ch)]][0] * k
    c.set_line_join(C.LINE_JOIN_ROUND); c.set_fill_rule(C.FILL_RULE_WINDING)
    if lw:
        c.set_source_rgb(*hx(line))
        if shadow: c.save(); c.translate(size * .05, size * .07); run(); c.set_line_width(size * lw); c.stroke_preserve(); c.fill(); c.restore()
        run(); c.set_line_width(size * lw); c.stroke()
    run(); c.set_source_rgb(*hx(col)); c.fill(); c.restore()


def rr(x, y, w, h, r): return [(a + r * cos(t), b + r * sin(t)) for a, b, t0 in ((x + w - r, y + r, -pi / 2), (x + w - r, y + h - r, 0), (x + r, y + h - r, pi / 2), (x + r, y + r, pi)) for t in [t0 + i * pi / 12 for i in range(7)]]


def box(c, P, col, lw=9, line="241a26"):
    c.set_line_join(C.LINE_JOIN_ROUND); path(c, P); c.set_source_rgb(*hx(line)); c.set_line_width(lw * 2); c.stroke(); path(c, P); c.set_source_rgb(*hx(col)); c.fill()


def bubble(c, who, lines, x, y, tail, p=1., size=74, col="d8412f"):
    """speech box with a name tag, like in the earlier reels"""
    if p <= 0: return
    w = max(width(l, size, "say") for l in lines) + 90; w = min(w, 1000); h = len(lines) * size * 1.16 + 62; x = max(w / 2 + 34, min(W - w / 2 - 34, x))
    c.save(); c.translate(*tail); c.scale(p, p); c.translate(-tail[0], -tail[1])
    bx = max(x - w / 2 + 80, min(x + w / 2 - 80, x + (tail[0] - x) * .5)); by = y + (h / 2 if tail[1] > y else -h / 2)
    T = [(bx - 34, by - 6 * (1 if tail[1] > y else -1)), tail, (bx + 34, by - 6 * (1 if tail[1] > y else -1))]; B = rr(x - w / 2, y - h / 2, w, h, 40)
    c.save(); c.translate(10, 14); box(c, B, "241a26"); c.restore()
    box(c, T, "ffffff"); box(c, B, "ffffff"); path(c, T); c.set_source_rgb(1, 1, 1); c.fill()
    tw = width(who, 36, "say") + 44; box(c, rr(x - w / 2 + 26, y - h / 2 - 34, tw, 58, 18), col, 6); text(c, who, x - w / 2 + 26 + tw / 2, y - h / 2 - 5, 36, lw=0, font="say")
    for i, l in enumerate(lines): text(c, l, x, y + 6 + (i - (len(lines) - 1) / 2) * size * 1.16, size, "241a26", lw=0, font="say", fit=w - 60)
    c.restore()


def rays(c, a, b, x=540, y=900, rot=0., n=16):
    c.set_source_rgb(*hx(a)); c.paint(); c.set_source_rgb(*hx(b))
    for i in range(n): z = rot + i * 2 * pi / n; c.move_to(x, y); c.line_to(x + 2600 * cos(z), y + 2600 * sin(z)); c.line_to(x + 2600 * cos(z + pi / n), y + 2600 * sin(z + pi / n)); c.close_path()
    c.fill()


def burst(c, x, y, r, col="ffffff", n=16, seed=0):
    P = []
    for i in range(n * 2): a = i * pi / n; d = r * (.66 if i % 2 else 1 + .16 * sin(i * 7.3 + seed)); P.append((x + cos(a) * d * 1.15, y + sin(a) * d * .78))
    c.save(); c.translate(14, 18); box(c, P, "241a26", 12); c.restore(); box(c, P, col, 12)


# ---- props -------------------------------------------------------------
def suit(c, kind, x, y, r, col):
    c.set_source_rgb(*hx(col)); c.save(); c.translate(x, y); c.scale(r, r); c.new_path()
    if kind in "SH":
        c.save(); kind == "S" and c.scale(1, -1); c.move_to(0, .95); c.curve_to(-1.5, -.1, -.8, -1.15, 0, -.4); c.curve_to(.8, -1.15, 1.5, -.1, 0, .95); c.restore()
        if kind == "S": c.move_to(0, .2); c.line_to(.38, 1.05); c.line_to(-.38, 1.05); c.close_path()
    elif kind == "D": c.move_to(0, -1); c.line_to(.75, 0); c.line_to(0, 1); c.line_to(-.75, 0); c.close_path()
    else:
        for a, b in ((0, -.48), (-.5, .22), (.5, .22)): c.new_sub_path(); c.arc(a, b, .47, 0, 7)
        c.move_to(0, 0); c.line_to(.34, 1.05); c.line_to(-.34, 1.05); c.close_path()
    c.fill(); c.restore()


def card(c, x, y, w, rot=0., turn=0., rank="K", s="S", lw=5):
    """turn 0 = back, 1 = face"""
    h = w * 1.4; k = cos(turn * pi); face = k < 0; c.save(); c.translate(x, y); c.rotate(rot); c.save(); c.translate(w * .04, w * .06); c.scale(max(.03, abs(k)), 1); path(c, rr(-w / 2, -h / 2, w, h, w * .1)); c.set_source_rgba(0, 0, 0, .28); c.fill(); c.restore()
    c.scale(max(.03, abs(k)), 1); box(c, rr(-w / 2, -h / 2, w, h, w * .1), "fbf0d6" if face else "b3202c", lw)
    if face:
        col = "c42a2a" if s in "HD" else "241a26"; text(c, rank, -w * .32, -h * .35, w * .28, col, lw=0, font="say"); suit(c, s, -w * .32, -h * .19, w * .075, col)
        if rank == "K":
            F(c, [(-w * .24, h * .02), (-w * .27, -h * .17), (-w * .12, -h * .08), (0, -h * .22), (w * .12, -h * .08), (w * .27, -h * .17), (w * .24, h * .02)], "ffc62e", 2, 0); F(c, rr(-w * .24, h * .02, w * .48, h * .06, 3), "e09a1e", 2, 0); suit(c, s, 0, h * .24, w * .15, col)
        else: suit(c, s, 0, h * .06, w * .25, col)
    else:
        path(c, rr(-w * .41, -h * .43, w * .82, h * .86, w * .06)); c.set_source_rgb(*hx("f2c65a")); c.set_line_width(w * .022); c.stroke()
        for i, q in enumerate((.34, .24, .14)): path(c, [(0, -h * q), (w * q * 1.05, 0), (0, h * q), (-w * q * 1.05, 0)]); c.set_source_rgb(*hx(("f2c65a", "8c1420", "f2c65a")[i])); c.fill()
    c.restore()


def banana(c, x, y, s, rot=0.):
    if s <= 0: return
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(s, s)
    F(c, smc([(-92, -34, 1), (-60, 18), (0, 46), (62, 26), (98, -30, 1), (84, -40), (44, -12), (0, 0), (-48, -10), (-80, -44)], .5), "ffd83a", 2.2); L(c, bez([(-76, -22), (0, 24), (80, -24)]), "d9a91e", 4)
    F(c, [(-96, -32), (-80, -46), (-90, -58), (-104, -46)], "6b4a26", 1.6, 0); F(c, el(95, -36, 8, 7), "6b4a26", 1.6, 0); c.restore()


def peel(c, x, y, s, rot=0.):
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(s, s)
    for a in (-1.25, -.45, .45, 1.25): F(c, smc([(0, -26), (sin(a) * 50, -14), (sin(a) * 88, 34 + 10 * cos(a), 1), (sin(a) * 46, 18)], .5), "ffd83a", 2); 
    F(c, smc([(-14, -24), (-8, -52), (8, -52), (14, -24)], .4), "f0c22a", 2); F(c, rr(-7, -62, 14, 14, 4), "6b4a26", 1.5, 0); c.restore()


def bill(c, x, y, s, rot=0.):
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(s, s); F(c, rr(-44, -22, 88, 44, 5), "7fce86", 1.8, 0); F(c, el(0, 0, 13, 15), "4d9f5b", 0, 0); text(c, "$", 0, 0, 24, "e9ffe9", lw=0, font="say"); c.restore()


def sack(c, x, y, s, t=0):
    c.save(); c.translate(x, y); c.scale(s, s); [bill(c, a, b, 1, r) for a, b, r in ((-40, -150, -.5), (34, -158, .4), (0, -176, .05), (-66, -128, -1.), (62, -130, .9))]
    F(c, smc([(-58, -128), (58, -128), (118, -30), (104, 64), (0, 78), (-104, 64), (-118, -30)], .5), "d9b27a", 2.4); F(c, rr(-62, -136, 124, 22, 10), "9c7440", 2, 0); text(c, "BANK", 0, -40, 54, "2f7a3c", lw=0, font="say"); text(c, "MONEY", 0, 16, 46, "2f7a3c", lw=0, font="say"); c.restore()


def drop(c, x, y, s): c.save(); c.translate(x, y); c.scale(s, s); F(c, smc([(0, -16, 1), (9, 3), (0, 12), (-9, 3)], .5), "8fd4ff", 1.2, 0); c.restore()


# ---- people ------------------------------------------------------------
def hand(c, x, y, r, skin, kind="fist", a=0.):
    c.save(); c.translate(x, y); c.rotate(a)
    if kind == "point": F(c, limb([(0, 0), (r * 2.5, 0)], r * .8), skin, 2)
    if kind == "open":
        for z in (-.7, -.25, .2, .65): F(c, limb([(0, 0), (r * 2. * sin(z), -r * 2. * cos(z))], r * .66), skin, 2)
        F(c, limb([(0, 0), (-r * 1.5, -r * .2)], r * .66), skin, 2)
    F(c, el(0, 0, r, r * .92, 0, 2.5), skin, 2)
    if kind == "fist": [L(c, [(-r * .6, z * r), (r * .2, z * r)], mul(skin, .7), 2.4) for z in (-.3, .05, .4)]
    c.restore()


def eyes(c, e, dx, dy, blink, skin, r=17, gap=24, y=-4, half=0.):
    for g in (-1, 1):
        x = g * gap
        if e == "shut" or blink: L(c, bez([(x - r, y), (x, y + 8), (x + r, y)]), "241a26", 4.5); continue
        if e == "happy": L(c, bez([(x - r, y + 5), (x, y - 11), (x + r, y + 5)]), "241a26", 5); continue
        R = r * (1.28 if e == "wide" else 1); F(c, el(x, y, R, R * 1.08), "ffffff", 1.6, 0); k = .30 if e == "wide" else .52; F(c, el(x + dx * R * .42, y + dy * R * .4, R * k, R * k), "241a26", 0, 0); F(c, el(x + dx * R * .42 - R * .14, y + dy * R * .4 - R * .16, R * .14, R * .14), "ffffff", 0, 0)
        if half:
            c.save(); path(c, el(x, y, R + 1, R * 1.08 + 1)); c.clip(); c.rectangle(x - 40, y - 60, 80, 60 - R * 1.08 + 2.16 * R * half); c.set_source_rgb(*hx(mul(skin, .88))); c.fill(); c.restore(); q = y - R * 1.08 + 2.16 * R * half; L(c, [(x - R, q), (x + R, q)], "241a26", 4.5)


def mouth(c, m, x, y, k=1., w=26):
    if m == "flat": L(c, [(x - w * .7, y), (x + w * .7, y)], "241a26", 5)
    elif m == "smile": L(c, bez([(x - w, y - 5), (x, y + 10), (x + w, y - 5)]), "241a26", 5)
    elif m == "sad": L(c, bez([(x - w * .8, y + 8), (x, y - 5), (x + w * .8, y + 8)]), "241a26", 5)
    elif m == "wavy": L(c, [(x + w * (i / 12 - 1) * .95, y + 4.5 * sin(i * .9)) for i in range(25)], "241a26", 5)
    else:
        h = (34 if m == "shout" else 24) * max(.15, k); P = smc([(x - w, y - 8), (x, y - 12), (x + w, y - 8), (x + w * .86, y + h * .7), (x, y + h), (x - w * .86, y + h * .7)], .5); F(c, P, "7a2734", 1.6, 0)
        c.save(); path(c, P); c.clip(); c.rectangle(x - 60, y - 20, 120, 16); c.set_source_rgb(1, 1, 1); c.fill(); path(c, el(x, y + h, w * .6, h * .42)); c.set_source_rgb(*hx("ef7f86")); c.fill(); c.restore()


def cap(c, dy=0, rot=0.):
    c.save(); c.translate(0, dy); c.rotate(rot); F(c, smc([(-76, -52), (-104, -92), (-60, -128), (0, -138), (60, -128), (104, -92), (76, -52)], .5), "2f5fc0", 2.4); F(c, smc([(-76, -66), (0, -78), (76, -66), (74, -42), (0, -52), (-74, -42)], .35), "1d3f8a", 2, 0)
    F(c, smc([(-72, -46, 1), (0, -58), (72, -46, 1), (56, -28), (0, -22), (-56, -28)], .5), "241a26", 1.5, 0); P = [(0 + (21 if i % 2 == 0 else 9) * sin(i * pi / 5), -98 - (21 if i % 2 == 0 else 9) * cos(i * pi / 5)) for i in range(10)]; F(c, P, "ffc62e", 1.6, 0); c.restore()


def beanie(c, dy=0, rot=0.):
    c.save(); c.translate(0, dy); c.rotate(rot); F(c, smc([(-80, -34), (-78, -88), (-40, -122), (0, -130), (40, -122), (78, -88), (80, -34), (0, -50)], .5), "30333c", 2.4); [L(c, bez([(a, -50), (a * .8, -90), (a * .4, -124)]), "4a4e5a", 4) for a in (-52, -18, 18, 52)]
    F(c, smc([(-84, -52), (0, -68), (84, -52), (84, -26), (0, -42), (-84, -26)], .35), "484c58", 2); F(c, el(0, -138, 19, 18), "d8412f", 2); c.restore()


SK = dict(cop="f4c39a", rob="f0cda8")
def guy(c, who, x, y, s, t=0., eye="open", look=(0, 0), brow=0., m="flat", k=1., half=0., arms=(), hat="own", sweat=0, tilt=0., body=1, peelon=0, red=0.):
    """bust; (x, y) = middle of the face. arms: (side, elbow, hand, kind, angle) in units from the shoulders"""
    cop = who == "cop"; sk = mix(SK[who], "f05a3c", red); bw = 142 if cop else 112; c.save(); c.translate(x, y + 2.5 * sin(t * 3)); c.scale(s, s)
    if body:
        B = smc([(-bw * .5, 70), (-bw, 104), (-bw * 1.06, 220), (-bw * .98, 470), (bw * .98, 470), (bw * 1.06, 220), (bw, 104), (bw * .5, 70)], .4); F(c, B, "2f5fc0" if cop else "f4f3ef", 2.6)
        if cop:
            F(c, [(-26, 74), (26, 74), (0, 112)], "ffffff", 1.6, 0); F(c, [(-10, 88), (10, 88), (15, 176), (0, 196), (-15, 176)], "241a26", 1, 0); [F(c, el(0, z, 7, 7), "ffc62e", 1.4, 0) for z in (224, 280)]
            [F(c, rr(g * bw * .78 - 30, 84, 60, 20, 6), "ffc62e", 1.6, 0) for g in (-1, 1)]; P = [(74 + (24 if i % 2 == 0 else 10) * sin(i * pi / 5), 168 - (24 if i % 2 == 0 else 10) * cos(i * pi / 5)) for i in range(10)]; F(c, P, "ffc62e", 1.8, 0)
        else:
            c.save(); path(c, B); c.clip(); c.set_source_rgb(*hx("30333c")); [(c.rectangle(-200, z, 400, 27), c.fill()) for z in range(96, 480, 54)]; c.restore(); path(c, B); c.set_source_rgb(*pt.LN); c.set_line_width(2.6); c.stroke()
    c.save(); c.translate(0, 60); c.rotate(tilt); c.translate(0, -60)
    [F(c, el(g * 78, 6, 15, 19), mul(sk, .94), 2, 0) for g in (-1, 1)]; F(c, smc([(-72, -40), (-76, 14), (-56, 62), (0, 82), (56, 62), (76, 14), (72, -40), (0, -86)], .5), sk, 2.4)
    if not cop:
        F(c, smc([(-77, -26), (-30, -30), (0, -22), (30, -30), (77, -26), (77, 14), (34, 22), (0, 8), (-34, 22), (-77, 14)], .4), "30333c", 1.6, 0); [F(c, el(a, b, 1.8, 1.8), mul(sk, .6), 0, 0) for a, b in ((-46, 50), (-34, 62), (-18, 68), (18, 68), (34, 62), (46, 50), (-52, 38), (52, 38), (0, 72))]
    bl = eye == "open" and (t + (1.3 if cop else 0)) % 3.1 < .1; eyes(c, eye, *look, bl, sk if cop else "30333c", half=half)
    my = 54 if cop else 44; mouth(c, m, 0, my, k)
    if cop:
        q = 2.5 * sin(t * 16) * (m == "shout"); F(c, smc([(0, 24), (30, 18), (66, 32 + q), (86, 14 + q, 1), (78, 48 + q), (40, 54), (0, 42), (-40, 54), (-78, 48 - q), (-86, 14 - q, 1), (-66, 32 - q), (-30, 18)], .5), "c9802e", 2.2); F(c, el(0, 16, 17, 14), mix(sk, "e88a6a", .45), 1.8)
    else: F(c, el(0, 20, 12, 10), mix(sk, "e88a6a", .35), 1.8)
    for g in (-1, 1): L(c, [(g * 42, -32 - brow * 9), (g * 9, -32 + brow * 11)], "8a5420" if cop else "f4f3ef", 8 if cop else 5)
    h = ("cap" if cop else "beanie") if hat == "own" else hat
    if h == "cap": cap(c, 6)
    elif h == "beanie": beanie(c, 4)
    if peelon: peel(c, 0, -128 if h == "beanie" else -118, .95, .08 * sin(t * 4))
    if sweat: [drop(c, a, -30 + ((t * 70 + z) % 90), 1.15) for a, z in ((-88, 0), (90, 40))]
    if red > .25: c.save(); c.translate(66, -70); c.scale(1.5, 1.5); [L(c, bez([(a * 3, b * 11), (a * 4, b * 4), (a * 11, b * 3)]), "e0202c", 4) for a in (-1, 1) for b in (-1, 1)]; c.restore()
    c.restore()
    for g, E, Q, kind, an in arms:
        S0 = (g * (bw - 16), 128); F(c, limb(bez([S0, (S0[0] + g * E[0], S0[1] + E[1]), (S0[0] + g * Q[0], S0[1] + Q[1])]), 46 if cop else 40), "2f5fc0" if cop else "30333c", 2.4); v = (S0[0] + g * Q[0], S0[1] + Q[1]); hand(c, *v, 25, sk, kind, an)
    c.restore()
