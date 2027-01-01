"""«Kittens can't lie»: BluffCards cartoon reel. 1080x1920, 30 fps, 120 BPM.  python kittens.py out.mp4 [wav] | python kittens.py --sheet out.jpg"""
import subprocess, sys
from multiprocessing import Pool
import imageio_ffmpeg
from cast import *
from film import pop, out, hit, rnd, talk, shake, zoom, cl
FPS = 30; B = .5; END = 58; LINE = "4a2f35"
CATS = dict(mochi=dict(fur="fff3e2", patch="f4b978", eye="5cb7d8", col="e87a9a"), peach=dict(fur="ffb15e", patch="e8873a", eye="6cba6a", col="e8873a"), bean=dict(fur="4d4a63", patch="39364d", eye="ffd04a", col="6a5fb0"))
def S(c, P, col, lw=5): box(c, P, col, lw, LINE)
def ln(c, P, w=5, col=LINE, al=1): path(c, P, 0); c.set_line_cap(C.LINE_CAP_ROUND); c.set_source_rgba(*hx(col), al); c.set_line_width(w); c.stroke()
def dot(c, x, y, a, b, col, al=1.): path(c, el(x, y, a, b)); c.set_source_rgba(*hx(col), al); c.fill()


def heart(c, x, y, r, col="ff6f91", rot=0.): c.save(); c.translate(x, y); c.rotate(rot); suit(c, "H", 0, 0, r, col); c.restore()
def sparkle(c, x, y, r, col="ffffff", al=1.): path(c, [(x + (r if i % 2 == 0 else r * .28) * cos(i * pi / 4), y + (r if i % 2 == 0 else r * .28) * sin(i * pi / 4)) for i in range(8)]); c.set_source_rgba(*hx(col), al); c.fill()


def fish(c, x, y, s, rot=0., col="6fc3e6"):
    if s <= 0: return
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(s, s); S(c, smc([(48, 0), (88, -34, 1), (78, 0), (88, 34, 1)], .4), col, 4); S(c, smc([(-70, 0), (-30, -36), (24, -28), (58, 0), (24, 28), (-30, 36)], .5), col, 4)
    dot(c, -40, -8, 9, 10, "ffffff"); dot(c, -41, -8, 5, 6, LINE); [ln(c, bez([(a, -16), (a + 10, 0), (a, 16)]), 3.5, "3d8fb5") for a in (-8, 14)]; ln(c, bez([(-66, 6), (-58, 12), (-50, 8)]), 3.5); c.restore()


def fishcard(c, x, y, w, rot=0., turn=1.):
    card(c, x, y, w, rot, turn, "A", "S", 6)
    if cos(turn * pi) < 0:
        c.save(); c.translate(x, y); c.rotate(rot); c.scale(abs(cos(turn * pi)), 1); path(c, rr(-w * .42, -w * .62, w * .84, w * 1.24, w * .07)); c.set_source_rgb(*hx("fbf0d6")); c.fill(); fish(c, 0, 0, w / 210, -.35); c.restore()


def tail(c, side, t, puff, col, patch):
    n = 15; A = []; Z = []
    for i in range(n):
        u = i / (n - 1); x = side * (62 + 78 * sin(u * 1.9)); y = 205 - 175 * u + 10 * sin(t * 4 + u * 3); r = (15 + 3 * sin(u * pi)) * (1 + puff * (1.1 + 1.1 * sin(u * pi)) * (1.28 if i % 2 else .82)); x += side * puff * 34 * u
        a = atan2(-1, side * .7 * cos(u * 1.9)); A.append((x + r * sin(a), y - r * cos(a))); Z.append((x - r * sin(a), y + r * cos(a)))
    tip = (A[-1][0] * .5 + Z[-1][0] * .5 + side * 5, A[-1][1] * .5 + Z[-1][1] * .5 - 20 - 30 * puff); S(c, A + [tip] + Z[::-1] if puff > .1 else smc(A[::2] + [tip] + Z[::-2], .5), col, 5)


def kit(c, who, x, y, s, t=0., eye="open", look=(0, 0), ears=0., blush=.35, m="w", k=1., tears=0., puff=0., paws="down", sweat=0, body=1, shiver=0., tilt=0., hand=None, extra=None):
    """(x, y) = middle of the face; ears 0 up .. 1 flat; paws: down / cards / cheeks / hug; hand = cards drawn in front of the face"""
    q = CATS[who]; fur, pat = q["fur"], q["patch"]; c.save(); c.translate(x + shiver * (rnd(int(t * 30), 1) - .5) * 9, y + 2.5 * sin(t * 3)); c.scale(s, s)
    if body:
        tail(c, 1, t, puff, fur if who != "mochi" else pat, pat); S(c, smc([(-46, 66), (-84, 150), (-78, 250), (78, 250), (84, 150), (46, 66)], .5), fur); dot(c, 0, 168, 44, 56, "ffffff" if who != "bean" else "fff3e2", .75)
        S(c, smc([(-50, 82), (0, 98), (50, 82), (46, 100), (0, 116), (-46, 100)], .4), q["col"], 4); S(c, el(0, 116, 12, 12), "ffd04a", 3.5); ln(c, [(0, 117), (0, 126)], 3)
    c.save(); c.translate(0, 50); c.rotate(tilt); c.translate(0, -50)
    for g in (-1, 1):
        c.save(); c.translate(g * 70, -52); c.rotate(g * (ears * 1.35 + .05 * sin(t * 5 + g) * (1 - ears))); S(c, smc([(-g * 38, 8), (g * 12, -74, 1), (g * 36, 26)], .25), pat if who == "mochi" and g > 0 else fur); path(c, smc([(-g * 18, 2), (g * 10, -48, 1), (g * 22, 14)], .25)); c.set_source_rgb(*hx("ffa9b8")); c.fill(); c.restore()
    H = smc([(0, -84), (74, -62), (112, 2), (88, 60), (0, 80), (-88, 60), (-112, 2), (-74, -62)], .5); S(c, H, fur); c.save(); path(c, H); c.clip()
    if who == "mochi": dot(c, 84, -62, 74, 60, pat)
    if who == "peach": [(path(c, smc([(a - 9, -96), (a + 9, -96), (a * .8, -40 - 6 * (a == 0), 1)], .3)), c.set_source_rgb(*hx(pat)), c.fill()) for a in (-30, 0, 30)]; [(path(c, smc([(g * 120, z - 8), (g * 120, z + 8), (g * 82, z, 1)], .3)), c.fill()) for g in (-1, 1) for z in (10, 34)]
    dot(c, 0, 46, 40, 30, "ffffff" if who != "bean" else "fff3e2", .8); c.restore()
    if blush: [(dot(c, g * 72, 34, 24, 14, "ff6f8e", min(.85, blush)), [ln(c, [(g * 72 + a, 40), (g * 72 + a + 6, 28)], 3, "e0486c", min(1, blush)) for a in (-13, -3, 7)] if blush > .5 else 0) for g in (-1, 1)]
    for g in (-1, 1):
        ex, ey = g * 46, 2; bl = eye in ("open", "wet") and (t + .1 + len(who) * .37) % 2.9 < .1
        if eye == "shut" or bl: ln(c, bez([(ex - 22, ey), (ex, ey + 12), (ex + 22, ey)]), 6); continue
        if eye == "happy": ln(c, bez([(ex - 22, ey + 8), (ex, ey - 14), (ex + 22, ey + 8)]), 6); continue
        if eye == "squeeze": ln(c, [(ex - g * -18, ey - 14), (ex - g * 14, ey), (ex + g * 18, ey + 14)], 6); continue
        R = 31 if eye == "wide" else 28; S(c, el(ex, ey, R, R * 1.12), "ffffff", 3.5); c.save(); path(c, el(ex, ey, R, R * 1.12)); c.clip(); px, py = ex + look[0] * 10, ey + look[1] * 10; z = .5 if eye == "wide" else .9
        dot(c, px, py, R * z, R * z * 1.1, q["eye"]); dot(c, px, py + 1, R * z * .68, R * z * .82, "2a1c28"); w = 2 * sin(t * 15) if eye == "wet" else 0; dot(c, px - 9 * z, py - 11 * z + w * .5, 9 * z, 10 * z, "ffffff"); dot(c, px + 9 * z, py + 10 * z - w * .5, 5 * z, 5 * z, "ffffff")
        if eye == "wet": dot(c, ex, ey + R * 1.12, R, 11 + w, "bfeaff", .9)
        if eye == "sly": c.rectangle(ex - 40, ey - 50, 80, 46); c.set_source_rgb(*hx(mul(fur, .85))); c.fill(); ln(c, [(ex - 40, ey - 4), (ex + 40, ey - 4)], 7)
        c.restore()
        if eye == "wet": ln(c, [(ex - g * 20, ey - 50), (ex + g * 16, ey - 41)], 5)
    path(c, smc([(-9, 30), (9, 30), (0, 40)], .4)); c.set_source_rgb(*hx("ff7d95")); c.fill()
    if m == "w": ln(c, bez([(-18, 42), (-9, 52), (0, 42)]) + bez([(0, 42), (9, 52), (18, 42)]), 5)
    elif m == "wobble": ln(c, [(-20 + i * 2, 50 + 4 * sin(i * .9 + t * 20)) for i in range(21)], 5)
    elif m == "smirk": ln(c, bez([(-12, 50), (8, 56), (28, 40)]), 5)
    elif m == "dot": S(c, el(0, 52, 6, 7), "a8394f", 3)
    else: h = (15 if m == "open" else 27) * max(.2, k); w = 15 if m == "open" else 26; S(c, smc([(-w, 44), (0, 41), (w, 44), (w * .7, 44 + h), (0, 46 + h * 1.1), (-w * .7, 44 + h)], .5), "a8394f", 4); dot(c, 0, 42 + h, w * .55, h * .3, "ff93a5")
    for g in (-1, 1): [ln(c, [(g * 92, 34 + a * 9), (g * 138, 28 + a * 17)], 3.2, LINE, .7) for a in (0, 1)]
    if tears:
        for g in (-1, 1):
            for i in range(7): u = ((t * 1.9 + i / 7 + (g > 0) * .07) % 1); xx, yy = g * (58 + 150 * u), 8 - 130 * u + 330 * u * u; S(c, el(xx, yy, 11 * tears, 14 * tears), "8fdcff", 2.5)
            path(c, [(g * 34, 22), (g * 60, 22), (g * 68, 88), (g * 42, 88)]); c.set_source_rgba(*hx("8fdcff"), .75 * tears); c.fill()
    if sweat: [drop(c, a, -50 + ((t * 60 + z) % 80), 1.3) for a, z in ((-118, 0), (122, 40))]
    if extra: extra(c)
    c.restore()
    if hand: hand(c)
    if body or paws == "cards":
        P = dict(down=[(-50, 176), (50, 176)], cards=[(-62, 96), (62, 96)], cheeks=[(-78, 62), (78, 62)], up=[(-118, -6), (118, -6)], hug=[(-100, 110), (100, 110)])[paws]
        for (a, b), g in zip(P, (-1, 1)): S(c, limb([(g * 62, 150 if body else 190), (a, b)], 40), fur); S(c, el(a, b, 25, 23), fur); [ln(c, [(a + z, b - 6 if paws != "down" else b + 6), (a + z, b - 15 if paws != "down" else b + 16)], 3.5) for z in (-8, 8)]
    c.restore()


# ---- places ------------------------------------------------------------
def soft(c, a="ffc9d6", b="ffdbe4", t=0.):
    c.set_source_rgb(*hx(a)); c.paint()
    for j in range(-1, 12):
        for i in range(7): heart(c, 90 + i * 180 + (j % 2) * 90, j * 180 + (t * 40) % 360 - 90, 34, b, .15)


def den(c, t):
    g = C.LinearGradient(0, 0, 0, 1500); g.add_color_stop_rgb(0, *hx("7b6bb5")); g.add_color_stop_rgb(1, *hx("e7a3bd")); c.set_source(g); c.paint(); [(c.rectangle(i * 180, 0, 90, 1500), c.set_source_rgba(1, 1, 1, .06), c.fill()) for i in range(6)]
    box(c, el(540, 560, 215, 215), "2f3b7a", 14, "fff3e2"); dot(c, 610, 500, 70, 70, "fff0b8"); dot(c, 580, 484, 62, 62, "2f3b7a"); [sparkle(c, a, b, 12 + 6 * sin(t * 4 + a), "fff0b8") for a, b in ((420, 520), (480, 660), (600, 680), (450, 430))]
    P = bez([(-20, 190), (540, 330), (1100, 190)], 19); ln(c, P, 7)
    for i in range(1, 18): c.save(); c.translate(*P[i]); suit(c, "SHDC"[i % 4], 0, 34 + 4 * sin(t * 3 + i), 26, ("39364d", "ff6f91")[i % 4 in (1, 2)]); c.restore()


def cloth(c, y=1420):
    S(c, smc([(-160, y + 30), (540, y - 40), (1240, y + 30), (1240, 2100), (-160, 2100)], .25), "2f8a6c", 10); ln(c, bez([(-60, y + 78), (540, y + 2), (1140, y + 78)]), 7, "ffd88a")
def fan(c, n=3, w=92, y=92, face=0, r0=.26): [card(c, (i - (n - 1) / 2) * w * .62, y + abs(i - (n - 1) / 2) * 9, w, (i - (n - 1) / 2) * r0, face, "35"[i % 2], "HC"[i % 2], 4) for i in range(n)]


# ---- scenes ------------------------------------------------------------
def s_hook(c, b, t):
    soft(c, t=t); zoom(c, 1 + .012 * b, 540, 1100); lk = (-.9, .1) if b < 2 else (.9, .1) if b < 3 else (0, .2); kit(c, "mochi", 540, 1130, 3.5, t, "wet", lk, .75, .5 + .06 * b, "wobble", shiver=1, sweat=1, paws="cards", hand=lambda c: fan(c, 3, 96, 112))
    text(c, "KITTENS TRY TO LIE", 540, 250, 150, "ffffff", LINE, p=1 if b < .3 else 1, fit=960); bubble(c, "MOCHI", ["Th-three...", "k-kings..."], 540, 520, (540, 790), pop(b, 1.), 96, "e87a9a")


def s_hand(c, b, t):
    c.set_source_rgb(*hx("2f8a6c")); c.paint(); g = C.RadialGradient(540, 900, 100, 540, 900, 1200); g.add_color_stop_rgba(0, 1, 1, .8, .25); g.add_color_stop_rgba(1, 0, .1, .1, .4); c.set_source(g); c.paint(); j = 5 * sin(t * 45)
    text(c, "Mochi's hand:", 540, 380, 150, p=pop(b, 0)); u = [pop(b, .4 + i * .7, .5) for i in range(3)]
    card(c, 250 + j, 920 + 1200 * (1 - min(1, u[0])), 360, -.2, 1, "3", "H", 9); card(c, 540 + j, 870 + 1200 * (1 - min(1, u[1])), 360, 0, 1, "5", "C", 9); fishcard(c, 830 + j, 920 + 1200 * (1 - min(1, u[2])), 360, .2)
    for g in (-1, 1): S(c, limb([(540 + g * 560, 2000), (540 + g * 330 + j, 1290)], 210), "fff3e2", 9); S(c, el(540 + g * 320 + j, 1250, 130, 118), "fff3e2", 9); [ln(c, [(540 + g * 320 + j + z, 1190), (540 + g * 320 + j + z, 1150)], 9) for z in (-42, 0, 42)]
    b > 2.6 and text(c, "zero kings. one fish.", 540, 1560, 130, "ffd04a", rot=-.04, p=pop(b, 2.6))


def s_stare(c, b, t):
    den(c, t); u = out(b, .2, .5); kit(c, "mochi", 540, 1020, 2.0, t, "wet", (0, .6), .9, .9, "wobble", shiver=1.3, sweat=1, paws="cards", hand=lambda c: fan(c)); kit(c, "peach", 40 + 130 * u, 1060, 2.0, t, "wide" if b > 1 else "open", (.9, .2), 0, .3, "dot" if b > 1 else "w", tilt=.16 * u); kit(c, "bean", 1040 - 130 * u, 1100, 1.75, t, "wide" if b > 1 else "open", (-.9, .1), 0, .3, "dot", tilt=-.16 * u); cloth(c)
    bubble(c, "PEACH", ["Kings? Cool."], 420, 420, (190, 850), pop(b, .8), 88, "e8873a"); b > 2.4 and text(c, "*nobody even asked*", 540, 1680, 104, "ffffff", LINE, p=pop(b, 2.4))


def s_crack(c, b, t):
    rays(c, "7fc8ee", "9ad8f6", 540, 1100, t * .3); shake(c, 22, t); zoom(c, 1 + .1 * out(b, 0, 4), 540, 1150)
    for i in range(3): u = b * .55; card(c, 540 + (i - 1) * 360 * u * 1.3, 1150 - 1500 * u + 1300 * u * u, 230, (i - 1) * 3 * u, i % 2, "35"[i % 2], "HC"[i % 2], 7)
    kit(c, "mochi", 540, 1180, 3.3, t, "squeeze", (0, 0), 1, 1., "shout", .6 + .4 * abs(sin(t * 9)), tears=min(1.2, pop(b, 0, .4)), paws="up", shiver=.6)
    bubble(c, "MOCHI", ["I LIED! I'M", "SO SORRYYY!"], 540, 420, (540, 900), 1 + .05 * sin(t * 20) if b > .4 else pop(b, 0, .4), 100, "e87a9a")


def s_flood(c, b, t):
    den(c, t); w = 1640 - 360 * cl(b / 5); bob = lambda i: 14 * sin(t * 3 + i * 2)
    kit(c, "peach", 265, 1030 + bob(0), 1.75, t, "squeeze" if b > .9 else "wet", (.5, 0), 1, .9, "shout", .5 + .5 * abs(sin(t * 8)), tears=cl(b - .8), paws="hug", tilt=.14); kit(c, "bean", 830, 1100 + bob(1), 1.5, t, "wet", (-.5, 0), .8, .7, "wobble", tears=cl(b - 2.6), paws="hug", tilt=-.14); kit(c, "mochi", 545, 1010 + bob(2), 1.8, t, "squeeze", (0, 0), 1, 1, "shout", .5 + .5 * abs(sin(t * 7)), tears=1, paws="cheeks")
    P = [(x, w + 16 * sin(x / 90 + t * 5)) for x in range(-20, 1110, 20)]; path(c, P + [(1120, 2000), (-40, 2000)]); c.set_source_rgba(*hx("5bbcec"), .82); c.fill(); ln(c, P, 12, "d6f4ff")
    for i in range(4): x = (i * 330 + t * 60) % 1300 - 110; yy = w + 30 + 16 * sin(x / 90 + t * 5); fish(c, x, yy + 190, .9, .1 * sin(t * 4 + i), ("ffb15e", "ff9db4")[i % 2]) if i % 2 else card(c, x, yy - 30, 110, .3 * sin(t * 2 + i), 1, "7", "SH"[i // 2], 4)
    b < 2.6 and bubble(c, "PEACH", ["I lied too!", "On Tuesday!"], 360, 420, (265, 850), pop(b, .8), 86, "e8873a"); b >= 2.6 and bubble(c, "BEAN", ["I ate the king."], 640, 440, (830, 930), pop(b, 2.6), 86, "6a5fb0")


def s_round(c, b, t): soft(c, "ffd04a", "ffdd7a", t); text(c, "ROUND 2", 540, 820, 270, rot=-.05, p=pop(b, 0, .3)); text(c, "(dry paws only)", 540, 1060, 130, LINE, lw=0, rot=-.05, p=pop(b, .5, .3))


def s_tail(c, b, t):
    soft(c, "ffd9a8", "ffe5c2", t); p = pop(b, 2.5, .35) if b > 2.5 else 0; shake(c, 60 * hit(b, 2.5), t); z = 1 if b < 2.5 else 1.0
    act = b < 2.5; kit(c, "peach", 430, 1000, 2.35, t, "sly" if act else "wide" if b < 5 else "shut", (-.8, .1) if act else (.9, .2), 0 if act else .9, .3 if act else 1, "smirk" if act else "wobble", puff=p * 1.25, paws="cards", hand=lambda c: fan(c, 1, 104, 106), sweat=not act, shiver=0 if act else .8)
    act and bubble(c, "PEACH", ["One queen."], 480, 430, (430, 760), pop(b, .4), 108, "e8873a")
    if 2.5 < b < 4: text(c, "POOF!", 700, 480, 225, "ff6f91", rot=.1, p=pop(b, 2.5, .3))
    if b >= 4: bubble(c, "BEAN", ["Your tail..."], 680, 330, (1060, 620), pop(b, 4), 88, "6a5fb0")
    if b >= 5.6: bubble(c, "PEACH", ["What tail?"], 400, 1690, (430, 1480), pop(b, 5.6), 108, "e8873a")


def s_bean(c, b, t):
    soft(c, "cfc6f2", "ddd6f8", t); zoom(c, 1 + .02 * b, 540, 1100); [sparkle(c, 540 + 430 * cos(i * .9 + t * .5), 1020 + 430 * sin(i * .9 + t * .5), 34 + 16 * sin(t * 6 + i), "ffffff") for i in range(7)]; kit(c, "bean", 540, 1060, 2.7, t, "wet", (0, -.3), .25, .8, "w" if b > 1.6 else "open", .8, paws="cards", hand=lambda c: fan(c, 4, 86, 112, r0=.2), tilt=.07 * sin(t * 2))
    bubble(c, "BEAN", ["Four aces."], 540, 450, (540, 800), pop(b, .5), 116, "6a5fb0")


def s_aww(c, b, t):
    soft(c, "ffc9d6", "ffdbe4", t); [kit(c, w, x, 1090, 2.05, t, "happy", ears=.1, blush=.8, m="open", k=.6 + .4 * abs(sin(t * 6 + x)), paws="cheeks", tilt=.1 * sin(t * 4 + x)) for w, x in (("mochi", 285), ("peach", 800))]; [heart(c, 120 + i * 140, 1000 - ((t * 320 + i * 260) % 900), 34 + 10 * (i % 3), rot=.3 * sin(t * 3 + i)) for i in range(7)]
    bubble(c, "EVERYONE", ["Awww! Such an", "HONEST baby!"], 540, 430, (540, 900), pop(b, .2), 92, "ff6f91")


def s_twist(c, b, t):
    rays(c, "1c1830", "2e2850", 540, 1050, t * .25); shake(c, 50 * hit(b, 1.6), t); n = out(b, .2, .4)
    def shades(c): u = cl((b - 1.2) / .4); y = -560 * (1 - u) ** 1.5; [S(c, smc([(g * 10, y - 18), (g * 84, y - 22), (g * 78, y + 24), (g * 42, y + 32), (g * 14, y + 16)], .35), "15121f", 4) for g in (-1, 1)]; ln(c, [(-14, y - 10), (14, y - 10)], 8, "15121f"); [ln(c, [(g * 42 - 16, y + 12), (g * 42 + 2, y - 10)], 6, "ffffff", .8) for g in (-1, 1)]
    for i in range(36): x = 540 + (1 if i % 2 else -1) * (330 + 52 * (i // 2 % 4)); y = 1500 - 30 * (i // 8) + 10 * (i % 3); b > .3 + i * .03 and (S(c, el(x, y, 62, 26), ("e0486c", "ffd04a", "5cb7d8")[i % 3], 5), path(c, el(x, y - 4, 40, 15)), c.set_source_rgba(1, 1, 1, .45), c.fill())
    kit(c, "bean", 540, 1010, 2.5, t, "sly", (0, 0), 0, 0, "smirk", paws="down", extra=shades)
    for i in range(4): fishcard(c, 195 + i * 230, 1590, 215, (i - 1.5) * .1, cl((b - 2 - i * .3) / .5))
    b > 1.6 and text(c, "STONE-COLD LIAR.", 540, 300, 190, "ffd04a", p=pop(b, 1.6, .3), fit=980); b > 3.6 and text(c, "four aces? four FISH.", 540, 480, 110, p=pop(b, 3.6))


def s_end(c, b, t):
    rays(c, "0f3b3b", "145050", 540, 640, t * .1, 18); g = pop(b, 0); card(c, 540 - 150 * g, 352, 240, -.3 * g, 0, lw=7); card(c, 540 + 150 * g, 352, 240, .3 * g, 1, "K", "H", 7); fishcard(c, 540, 330, 240 * max(.05, g), 0)
    text(c, "BluffCards", 540, 680, 230, "ffd88a", p=pop(b, .2)); text(c, "Can you out-lie a kitten?", 540, 835, 90, p=pop(b, 1))
    if b > 1.5: k = pop(b, 1.5) * (1 + .015 * sin(t * 7)) + .001; c.save(); zoom(c, k, 540, 985); box(c, rr(150, 920, 780, 130, 65), "ffc62e", 9); text(c, "PLAY FREE IN YOUR BROWSER", 540, 985, 66, "241a26", lw=0, fit=690); c.restore()
    text(c, "igorion.itch.io/bluffcards", 540, 1115, 66, p=pop(b, 2)); y = 1480 + 560 * (1 - out(b, .8, 1.)); kit(c, "mochi", 215, y, 1.5, t, "wet", (.6, 0), .7, .9, "wobble", shiver=.5); kit(c, "peach", 865, y, 1.5, t, "happy", m="open", k=.8, puff=.9); kit(c, "bean", 540, y + 50, 1.45, t, "sly" if b > 5 else "wet", m="smirk" if b > 5 else "w", blush=.6)


SCENES = [(0, s_hook), (6, s_hand), (11, s_stare), (16, s_crack), (20, s_flood), (26, s_round), (28, s_tail), (36, s_bean), (39, s_aww), (42, s_twist), (49, s_end)]


def frame(i):
    t = i / FPS; b = t / B; k = max(j for j, (a, f) in enumerate(SCENES) if a <= b + 1e-9); Z = C.ImageSurface(C.FORMAT_RGB24, W, H); c = C.Context(Z); u = b - SCENES[k][0]; c.save(); SCENES[k][1](c, u, t); c.restore()
    if k and u < .14: c.set_source_rgba(1, 1, 1, .55 * (1 - u / .14)); c.paint()
    Z.flush(); return bytes(Z.get_data())


if __name__ == "__main__":
    n = int(END * B * FPS)
    if sys.argv[1] == "--sheet":
        from PIL import Image
        N = list(range(13, n, 15)); cols = 12
        with Pool(12) as p: R = p.map(frame, N)
        im = Image.new("RGB", (cols * 190, -(-len(N) // cols) * 338))
        for j, r in enumerate(R): im.paste(Image.frombuffer("RGB", (W, H), r, "raw", "BGRX").resize((188, 334)), (j % cols * 190, j // cols * 338))
        im.save(sys.argv[2], quality=90)
    else:
        au = ["-i", sys.argv[2], "-c:a", "aac", "-b:a", "192k"] if len(sys.argv) > 2 else []
        p = subprocess.Popen([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "bgr0", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", *au, "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-crf", "17", "-preset", "medium", "-pix_fmt", "yuv420p", "-colorspace", "bt709", "-color_range", "tv", "-movflags", "+faststart", "-shortest", sys.argv[1]], stdin=subprocess.PIPE)
        with Pool(10) as q:
            for r in q.imap(frame, range(n), 4): p.stdin.write(r)
        p.stdin.close(); sys.exit(p.wait())
