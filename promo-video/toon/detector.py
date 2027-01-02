"""«Lie detector»: BluffCards cartoon ad with the kittens. 1080x1920, 30 fps, 120 BPM.  python detector.py out.mp4 [wav] | python detector.py --sheet out.jpg"""
from kittens import *
from ads import phone, run
END = 53


def bones(c, x, y, s, rot=0.):
    c.save(); c.translate(x, y); c.rotate(rot); c.scale(s, s); ln(c, [(-60, 0), (76, 0)], 13); ln(c, [(-60, 0), (76, 0)], 7, "fff8ea")
    for a, h in ((-20, 30), (6, 26), (32, 19)): ln(c, [(a - 6, -h), (a, 0), (a - 6, h)], 12); ln(c, [(a - 6, -h), (a, 0), (a - 6, h)], 6, "fff8ea")
    S(c, smc([(72, 0), (102, -30, 1), (94, 0), (102, 30, 1)], .4), "fff8ea", 4); S(c, smc([(-116, 0), (-84, -32), (-52, -18), (-52, 18), (-84, 32)], .5), "fff8ea", 4); [ln(c, [(-94 + a, -9 + a), (-82 + a, 3 + a)], 4) or ln(c, [(-82 + a, -9 + a), (-94 + a, 3 + a)], 4) for a in (0,)]; c.restore()


def machine(c, x, y, s, t, needle=0., lamp=None, face=None, jit=0.):
    """needle -1 truth .. 1 lie; lamp None / red / green; face None / think / love"""
    c.save(); c.translate(x + jit * (rnd(int(t * 30)) - .5) * 22, y + jit * (rnd(int(t * 30), 2) - .5) * 14); c.scale(s, s)
    if lamp:
        g = C.RadialGradient(0, -232, 10, 0, -232, 330); q = hx("ff3b4a" if lamp == "red" else "4fe08a"); g.add_color_stop_rgba(0, *q, .8); g.add_color_stop_rgba(1, *q, 0); c.set_source(g); c.arc(0, -232, 330, 0, 7); c.fill()
    S(c, smc([(-46, -180), (-44, -238), (0, -272), (44, -238), (46, -180)], .5), {"red": "ff3b4a", "green": "4fe08a", None: "a9a3bd"}[lamp], 7); dot(c, -14, -232, 10, 20, "ffffff", .6); S(c, rr(-66, -190, 132, 28, 8), "6b6488", 6)
    S(c, rr(-250, -166, 500, 380, 46), "7fa7c9", 9); S(c, rr(-222, -140, 444, 228, 28), "fdf6e2", 6)
    if face:
        for g in (-1, 1): heart(c, g * 88, -40, 44 + 5 * sin(t * 9), "ff5f86") if face == "love" else (dot(c, g * 88, -40, 26, 32, LINE), dot(c, g * 88 + 9 * sin(t * 3), -50, 9, 10, "ffffff"))
        ln(c, bez([(-46, 24), (0, 66), (46, 24)]) if face == "love" else [(-34, 38), (34, 38)], 9); face == "love" and [dot(c, g * 150, 12, 26, 15, "ff9db4", .8) for g in (-1, 1)]
    else:
        for i in range(25): a = pi + i * pi / 24; r0, r1 = 150, 182; c.set_source_rgb(*hx("4fc47e" if i < 9 else "ffc62e" if i < 16 else "ff4b55")); c.set_line_width(15); c.move_to(r0 * cos(a), 62 + r0 * sin(a)); c.line_to(r1 * cos(a), 62 + r1 * sin(a)); c.stroke()
        a = -pi / 2 + needle * 1.25; ln(c, [(0, 62), (138 * cos(a), 62 + 138 * sin(a))], 11, "d8303c"); S(c, el(0, 62, 18, 18), LINE, 2); text(c, "TRUTH", -148, 50, 34, LINE, lw=0, font="say") or text(c, "LIE", 158, 50, 34, LINE, lw=0, font="say")
    S(c, rr(-206, 112, 250, 74, 12), "ffffff", 5); c.save(); path(c, rr(-206, 112, 250, 74, 12)); c.clip(); am = 4 + 30 * max(0, needle); ln(c, [(-206 + i * 5, 149 + am * sin(i * 1.7 + t * 30) * sin(i * .31 + t * 7)) for i in range(51)], 4, "d8303c"); c.restore()
    [S(c, el(96 + i * 52, 149, 19, 19), ("ffc62e", "ff7d95", "4fc47e")[i], 5) for i in range(3)]; c.restore()


def band(c): ln(c, bez([(-96, -44), (0, -104), (96, -44)]), 20); ln(c, bez([(-96, -44), (0, -104), (96, -44)]), 12, "7fa7c9"); S(c, el(0, -76, 17, 17), "ffc62e", 5)
def wire(c, a, b, t): P = bez([a, ((a[0] + b[0]) / 2, max(a[1], b[1]) + 130 + 12 * sin(t * 3)), b], 24); ln(c, P, 15); ln(c, P, 7, "ff7d95")
def lab(c, t, a="b9d9ec", b="c8e3f2"):
    c.set_source_rgb(*hx(a)); c.paint(); c.set_source_rgb(*hx(b))
    for j in range(13):
        for i in range(8): (i + j) % 2 and c.rectangle(i * 150, j * 150, 150, 150)
    c.fill()


def s_hook(c, b, t):
    lab(c, t); zoom(c, 1 + .01 * b); text(c, "WHO ATE THE FISH?", 540, 245, 165, "ffffff", LINE, p=1, fit=980); S(c, el(540, 480, 260, 66), "ffffff", 7); dot(c, 540, 474, 190, 40, "dbe6f2"); bones(c, 535, 455, 1.55, .05 * sin(t * 2))
    machine(c, 540, 1000, 1.05, t, .3 * sin(t * 3)); [kit(c, w, x, y, 1.45, t, e, l, er, .4, m) for w, x, y, e, l, er, m in (("mochi", 200, 1380, "wet", (.5, -.8), .6, "wobble"), ("bean", 540, 1420, "open", (0, -.9), 0, "w"), ("peach", 880, 1380, "sly", (-.6, 0), .1, "smirk"))]; cloth(c, 1700)
    b > 1.2 and text(c, "LIE DETECTOR TEST", 540, 1800, 120, "ffd88a", p=pop(b, 1.2), fit=960)


def test(c, b, t, who, size=2.2, lie=3., **k):
    """one suspect at the machine; the lamp goes red at beat `lie`"""
    red = b > lie; lab(c, t, *(("f5b9b9", "f9caca") if red else ("b9d9ec", "c8e3f2"))); shake(c, 40 * hit(b, lie, 1.2), t); n = -.3 + .5 * sin(t * 9) * cl(b - 1) + (.8 if red else 0); wire(c, (400, 1540), (700, 1080), t)
    machine(c, 300, 1560, .98, t, min(1, n) + (.06 * sin(t * 40) if red else 0), "red" if red else None, jit=.9 if red else 0); kit(c, who, 640, 930, size, t, extra=lambda c: band(c), **k)


def s_mochi(c, b, t):
    a = b < 3; test(c, b, t, "mochi", eye="wet" if a else "squeeze", look=(-.7, .4), ears=.7 if a else 1, blush=.8, m="wobble" if a else "shout", k=.5 + .5 * abs(sin(t * 9)), tears=0 if a else 1, sweat=a, shiver=1, paws="cheeks" if a else "up")
    a and bubble(c, "MOCHI", ["N-not me..."], 540, 420, (640, 720), pop(b, .4), 112, "e87a9a")
    if not a: text(c, "BZZZT!", 300, 1790, 170, "ff3b4a", rot=-.06, p=pop(b, 3, .3)); b > 3.6 and bubble(c, "MOCHI", ["I ONLY", "LICKED IT!!"], 540, 420, (640, 700), pop(b, 3.6, .4), 112, "e87a9a")
def s_peach(c, b, t):
    a = b < 3; p = pop(b, 3, .35); test(c, b, t, "peach", 2.1, eye="sly" if a else "wide" if b < 4.2 else "shut", look=(-.8, .1), ears=0 if a else .9, blush=.2 if a else 1, m="smirk" if a else "wobble", puff=p * 1.25, sweat=not a, shiver=0 if a else .8)
    a and bubble(c, "PEACH", ["Not me."], 540, 420, (640, 720), pop(b, .4), 124, "e8873a")
    if not a: text(c, "BZZZT!", 300, 1790, 170, "ff3b4a", rot=-.06, p=pop(b, 3, .3)); b > 3.9 and bubble(c, "PEACH", ["Okay, ONE", "tiny bite."], 540, 420, (640, 720), pop(b, 3.9, .4), 112, "e8873a")


def tailfish(c): c.save(); c.translate(6, 62); c.rotate(.35); S(c, smc([(-8, -12), (26, -16), (40, -11), (72, -42, 1), (62, 0), (74, 40, 1), (40, 12), (-8, 12)], .35), "6fc3e6", 5); [ln(c, [(50, a * .4), (64, a)], 3, "3d8fb5") for a in (-20, 0, 20)]; c.restore()
def s_bean(c, b, t):
    lab(c, t); think = 2.4 < b < 6; green = b >= 6; n = -.2 + .25 * sin(t * 6) if not green else -1; wire(c, (400, 1540), (700, 1080), t); shake(c, 26 * hit(b, 6), t)
    machine(c, 300, 1560, .98, t, n, "green" if green else None, "think" if think else None, .25 if think else 0); kit(c, "bean", 640, 930, 2.3, t, "wide" if b < 6 else "happy", (0, 0), 0, 0 if not green else .4, "dot" if b < 6 else "w", extra=lambda c: (band(c), tailfish(c)))
    if b < 2.4: bubble(c, "BEAN", ["Mmot mmee."], 540, 420, (640, 690), pop(b, .5), 130, "6a5fb0")
    elif think: text(c, "." * (1 + int((b - 2.4) / .9) % 4), 540, 250, 330, "ffffff", LINE) ; b > 4 and text(c, "(there is a TAIL in his mouth)", 540, 500, 92, LINE, lw=0, p=pop(b, 4), fit=900)
    else: text(c, "DING! TRUTH!", 540, 420, 210, "4fe08a", LINE, p=pop(b, 6, .3), fit=960)


def s_what(c, b, t):
    rays(c, "d8412f", "e2543f", 540, 1000, t * .5); shake(c, 22, t); [kit(c, w, x, 1090, 2.0, t, "wide", l, 1, .9, "shout", .6 + .4 * abs(sin(t * 9 + x)), paws="up", shiver=.6) for w, x, l in (("mochi", 285, (.9, 0)), ("peach", 800, (-.9, 0)))]; bubble(c, "MOCHI & PEACH", ["WHAAAT?!"], 540, 430, (540, 900), 1 + .05 * sin(t * 20) if b > .4 else pop(b, 0, .4), 150, "e87a9a")


def s_love(c, b, t):
    soft(c, "ffc9d6", "ffdbe4", t); machine(c, 540, 1130, 1.75, t, 0, "green", "love", .1); [heart(c, 120 + i * 140, 1000 - ((t * 320 + i * 260) % 900), 34 + 10 * (i % 3), rot=.3 * sin(t * 3 + i)) for i in range(7)]; bubble(c, "MACHINE", ["He has such an", "honest face."], 540, 420, (540, 690), pop(b, .3), 92, "4f7fa8")


def s_secret(c, b, t):
    rays(c, "1c1830", "2e2850", 540, 1050, t * .25)
    def shades(c): [S(c, smc([(g * 10, -18), (g * 84, -22), (g * 78, 24), (g * 42, 32), (g * 14, 16)], .35), "15121f", 4) for g in (-1, 1)]; ln(c, [(-14, -10), (14, -10)], 8, "15121f"); [ln(c, [(g * 42 - 16, 12), (g * 42 + 2, -10)], 6, "ffffff", .8) for g in (-1, 1)]
    text(c, "BEAN'S SECRET:", 540, 190, 130, p=pop(b, 0, .3)); text(c, "HE TRAINS EVERY NIGHT", 540, 330, 120, "ffd04a", p=pop(b, .9, .3), fit=970); phone(c, 300, 1130 + 1200 * (1 - out(b, .2, .6)), 1.16, t, -.06); kit(c, "bean", 800, 1160, 1.75, t, "sly", (-.6, 0), 0, 0, "smirk", paws="cards", hand=lambda c: fan(c, 4, 86, 112, r0=.2), extra=shades)
    b > 3 and bubble(c, "BEAN", ["Three kings."], 690, 560, (800, 960), pop(b, 3), 84, "6a5fb0")


def s_end(c, b, t):
    rays(c, "0f3b3b", "145050", 540, 640, t * .1, 18); g = pop(b, 0); card(c, 540 - 150 * g, 330, 230, -.3 * g, 0, lw=7); card(c, 540 + 150 * g, 330, 230, .3 * g, 1, "K", "H", 7); fishcard(c, 540, 310, 230 * max(.05, g), 0)
    text(c, "BluffCards", 540, 640, 230, "ffd88a", p=pop(b, .2)); text(c, "Could YOU fool the machine?", 540, 795, 92, p=pop(b, 1))
    if b > 1.8: k = pop(b, 1.8) * (1 + .015 * sin(t * 7)) + .001; c.save(); zoom(c, k, 540, 955); box(c, rr(150, 890, 780, 130, 65), "ffc62e", 9); text(c, "PLAY FREE IN YOUR BROWSER", 540, 955, 66, "241a26", lw=0, fit=690); c.restore()
    text(c, "igorion.itch.io/bluffcards", 540, 1090, 68, p=pop(b, 2.4)); y = 560 * (1 - out(b, .8, 1.)); machine(c, 540, 1400 + y, .8, t, 0, "green", "love"); kit(c, "mochi", 190, 1530 + y, 1.35, t, "wet", (.6, 0), .7, .9, "wobble", shiver=.5); kit(c, "peach", 890, 1530 + y, 1.35, t, "sly", (-.5, 0), m="smirk", puff=.9); kit(c, "bean", 540, 1670 + y, 1.3, t, "happy", extra=tailfish)


SCENES = [(0, s_hook), (4.5, s_mochi), (11, s_peach), (17.5, s_bean), (26, s_what), (28.5, s_love), (33, s_secret), (40.5, s_end)]; END = 49
if __name__ == "__main__": run(SCENES, END)
