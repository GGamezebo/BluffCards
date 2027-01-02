"""«Never play cards with Grandma»: BluffCards cartoon ad. 1080x1920, 30 fps, 120 BPM.  python grandma.py out.mp4 [wav] | python grandma.py --sheet out.jpg"""
from kittens import *
from film import table
from ads import phone, run
B = .5; END = 52; LILAC = "9a7bd0"


def granny(c, x, y, s, t=0., eye="happy", look=(0, 0), m="smile", k=1., arms=(), shades=0., tilt=0., brow=0.):
    sk = "f6cdb0"; c.save(); c.translate(x, y + 2.5 * sin(t * 2.4)); c.scale(s, s)
    P = smc([(-58, 74), (-112, 116), (-122, 240), (-112, 470), (112, 470), (122, 240), (112, 116), (58, 74)], .4); F(c, P, LILAC, 2.6); F(c, [(-34, 76), (34, 76), (0, 190)], "fff3e2", 1.8, 0)
    [F(c, el(a, b, 8.5, 8.5), "ffffff", 1.6, 0) for a, b in bez([(-46, 86), (0, 142), (46, 86)], 7)]; [F(c, el(0, z, 7, 7), "ffc62e", 1.5, 0) for z in (222, 280)]
    c.save(); c.translate(0, 60); c.rotate(tilt + .03 * sin(t * 2.4)); c.translate(0, -60)
    F(c, el(0, -128, 46, 40), "dfe3ee", 2.4); [L(c, bez([(-26, -130 + q), (0, -146 + q), (26, -130 + q)]), "b4bbcf", 3.5) for q in (0, 14)]
    F(c, smc([(-88, 24), (-96, -40), (-62, -98), (0, -112), (62, -98), (96, -40), (88, 24), (60, 6), (-60, 6)], .5), "dfe3ee", 2.4)
    [F(c, el(g * 76, 14, 13, 17), sk, 2, 0) for g in (-1, 1)]; [F(c, el(g * 78, 38, 7, 7), "ffffff", 1.5, 0) for g in (-1, 1)]
    F(c, smc([(-68, -34), (-74, 16), (-52, 62), (0, 80), (52, 62), (74, 16), (68, -34), (0, -70)], .5), sk, 2.4); F(c, smc([(-70, -24), (-58, -66), (0, -88), (58, -66), (70, -24), (30, -56), (0, -48), (-30, -56)], .45), "eef0f6", 2)
    [dot(c, g * 46, 34, 17, 11, "ff7f8e", .55) for g in (-1, 1)]; [L(c, bez([(g * 60, 44), (g * 54, 56), (g * 44, 62)]), mul(sk, .78), 2.6) for g in (-1, 1)]
    bl = eye == "open" and t % 2.7 < .1; eyes(c, eye, *look, bl, sk, r=14, gap=30, y=2); [L(c, [(g * 46, -28 - brow * 6), (g * 16, -30 + brow * 9)], "b4bbcf", 5) for g in (-1, 1)]
    for g in (-1, 1): path(c, el(g * 30, 2, 25, 24)); c.set_source_rgba(1, 1, 1, .16); c.fill_preserve(); c.set_source_rgb(*hx("c9952e")); c.set_line_width(5); c.stroke()
    L(c, bez([(-7, 0), (0, -5), (7, 0)]), "c9952e", 5); F(c, el(0, 24, 10, 8), mix(sk, "e88a6a", .4), 1.6); mouth(c, m, 0, 48, k, 22)
    if shades:
        q = -420 * (1 - shades); [F(c, smc([(g * 5, q - 18), (g * 66, q - 20), (g * 62, q + 18), (g * 34, q + 28), (g * 9, q + 14)], .35), "15121f", 2.4, 0) for g in (-1, 1)]; [L(c, [(g * 34 - 12, q + 10), (g * 34 + 4, q - 10)], "ffffff", 5) for g in (-1, 1)]
    c.restore()
    for g, E, Q, kind, an in arms:
        S0 = (g * 100, 132); v = (S0[0] + g * Q[0], S0[1] + Q[1]); F(c, limb(bez([S0, (S0[0] + g * E[0], S0[1] + E[1]), v]), 42), LILAC, 2.4); hand(c, *v, 22, sk, kind, an)
    c.restore()


def cookie(c, x, y, r):
    F(c, el(x, y, r, r * .9), "d99a4e", 2.4); [dot(c, x + r * .6 * cos(i * 2.3) * (.4 + .6 * (i % 2)), y + r * .55 * sin(i * 2.3) * (.4 + .6 * (i % 2)), r * .13, r * .12, "5a3018") for i in range(6)]
def plate(c, x, y, s): c.save(); c.translate(x, y); c.scale(s, s); [cookie(c, a, b, 46) for a, b in ((-70, -40), (70, -40), (0, -46), (-36, -86), (38, -88), (0, -126))]; F(c, el(0, 0, 170, 36), "eef4ff", 3); F(c, el(0, -6, 126, 20), "cfdcf2", 0, 0); c.restore()
def steam(c, x, y, t): [ln(c, [(x + i * 46 + 12 * sin(j * .5 + t * 5 + i), y - j * 14) for j in range(9)], 7, "ffffff", .55) for i in (-1, 0, 1)]


def parlour(c, t):
    c.set_source_rgb(*hx("f4c9a8")); c.paint(); [(c.rectangle(i * 120, 0, 60, 1400), c.set_source_rgb(*hx("f0bd98")), c.fill()) for i in range(10)]; [suit(c, "HSDC"[(i + j) % 4], 30 + i * 120, 120 + j * 190 + (i % 2) * 95, 15, "e59f78") for i in range(10) for j in range(7)]
    box(c, rr(110, 300, 250, 300, 14), "9c6b3c", 8); box(c, rr(138, 328, 194, 244, 8), "bfe3ee", 4); c.save(); c.rectangle(138, 328, 194, 244); c.clip(); kit(c, "mochi", 235, 455, .95, 1., "sly", (0, 0), m="smirk", blush=.2); c.restore()
    box(c, rr(760, 300, 220, 270, 14), "9c6b3c", 8); box(c, rr(786, 326, 168, 218, 8), "ffe9b8", 4); suit(c, "H", 870, 432, 52, "e0525e")
def group(c, b, t, ce="open", cm="flat", re_="open", rm="smile", ge="happy", gm="smile", **k):
    parlour(c, t); guy(c, "cop", 205, 930, 1.35, t, ce, (.8, .1), k.get("cb", 0), cm, k.get("ck", 1), arms=[(-1, (10, 90), (30, 235), "fist", 0)], hat="cap"); guy(c, "rob", 880, 950, 1.35, t, re_, (-.8, .1), 0, rm, k.get("rk", 1), arms=[(1, (10, 90), (20, 235), "fist", 0)], hat="beanie")
    granny(c, 540, 960, 1.5, t, ge, (0, 0), gm, k.get("gk", 1), arms=[(-1, (30, 90), (-20, 190), "fist", 0), (1, (30, 90), (-20, 190), "fist", 0)], shades=k.get("shades", 0)); table(c, -40)


def s_hook(c, b, t):
    zoom(c, 1 + .008 * b); group(c, b, t, gm="talk" if talk(b, (1, 3.4)) else "smile", gk=talk(b, (1, 3.4))); [card(c, 540 + i * 62, 1425, 120, i * .16, 0, lw=4) for i in (-1, 0, 1)]; plate(c, 850, 1480, .8); text(c, "NEVER PLAY CARDS", 540, 190, 135, "ffffff", p=1, fit=980); text(c, "WITH GRANDMA", 540, 315, 150, "ffd83a", p=1, fit=980)
    bubble(c, "GRANDMA", ["Room for one", "more, dearies?"], 540, 620, (540, 815), pop(b, .7), 74, LILAC)


def s_easy(c, b, t):
    rays(c, "3e5f8e", "486c9f", 540, 1000, t * .12); guy(c, "rob", 760, 1120, 2.3, t, "happy" if b < 2.3 else "open", (-1, 0), -.3, "talk" if talk(b, (.4, 1.6)) else "smile", talk(b, (.4, 1.6)), hat="beanie"); guy(c, "cop", 270, 1110, 2.1, t, "open", (1, 0), .2, "talk" if talk(b, (2.4, 4)) else "flat", talk(b, (2.4, 4)), hat="cap")
    b < 2.2 and bubble(c, "ROBBER", ["Easy win."], 640, 470, (760, 860), pop(b, .2), 110); b >= 2.2 and bubble(c, "COP", ["Be nice.", "She's 84."], 400, 470, (290, 840), pop(b, 2.2), 104, "2f5fc0")


def say_cards(c, b, t, n, words, bg, eye="happy"):
    rays(c, *bg, 540, 1000, t * .12); zoom(c, 1 + .01 * b); granny(c, 540, 950, 2.5, t, eye, (0, .1), "talk" if talk(b, (.4, 2)) else "smile", talk(b, (.4, 2)), tilt=.05)
    for i in range(n): u = pop(b, .1 + i * .16, .4); card(c, 540 + (i - (n - 1) / 2) * 175, 1580 + 500 * (1 - u) + abs(i - (n - 1) / 2) * 18, 250, (i - (n - 1) / 2) * .13, 0, lw=7)
    bubble(c, "GRANDMA", words, 540, 410, (540, 690), pop(b, .3), 100, LILAC)


def s_three(c, b, t): say_cards(c, b, t, 3, ["Three kings,", "sweetie."], ("c9a7ea", "d3b6f0"))
def s_aww(c, b, t):
    soft(c, "ffc9d6", "ffdbe4", t); guy(c, "rob", 540, 1080, 2.7, t, "happy", (0, 0), -.9, "talk" if talk(b, (.3, 2)) else "smile", talk(b, (.3, 2)), hat="beanie", tilt=.08 * sin(t * 4), arms=[(-1, (30, 60), (-60, -20), "fist", 0), (1, (30, 60), (-60, -20), "fist", 0)]); [heart(c, 120 + i * 140, 1100 - ((t * 320 + i * 260) % 900), 36 + 10 * (i % 3), rot=.3 * sin(t * 3 + i)) for i in range(7)]
    bubble(c, "ROBBER", ["Awww! I", "believe you!"], 540, 440, (540, 790), pop(b, .2), 100); b > 2 and text(c, "(mistake no. 1)", 540, 1710, 110, "ffffff", rot=-.04, p=pop(b, 2))
def s_five(c, b, t): say_cards(c, b, t, 5, ["FIVE kings."], ("c9a7ea", "d3b6f0"))


def s_four(c, b, t):
    rays(c, "d8412f", "e2543f", 540, 1000, t * .5); shake(c, 26, t); guy(c, "cop", 540, 1060, 2.9, t, "wide", (0, 0), 1, "shout", .5 + .5 * abs(sin(t * 11)), hat="cap", red=.7, sweat=1, arms=[(1, (60, 20), (40, -90), "point", -1.3)])
    bubble(c, "COP", ["THERE ARE", "ONLY FOUR!!"], 540, 400, (540, 740), 1 + .04 * sin(t * 22) if b > .5 else pop(b, 0, .4), 112, "2f5fc0")


def s_cookie(c, b, t):
    soft(c, "ffe2a8", "ffecc2", t); granny(c, 540, 900, 2.3, t, "happy", m="talk" if talk(b, (.4, 1.3)) else "smile", k=talk(b, (.4, 1.3)), tilt=.06); u = out(b, .2, .7); y = 1700 + 500 * (1 - u); steam(c, 540, y - 330, t); plate(c, 540, y, 2.3); [sparkle(c, a, z, 26 + 12 * sin(t * 6 + a), "ffffff") for a, z in ((180, 1400), (900, 1380), (260, 1240), (840, 1200))]; bubble(c, "GRANDMA", ["Cookie?"], 540, 390, (540, 660), pop(b, .3), 130, LILAC)


def s_sense(c, b, t):
    soft(c, "ffe2a8", "ffecc2", t); ch = abs(sin(t * 9)); guy(c, "cop", 540, 1060, 2.8, t, "happy", (0, 0), -.8, "talk", .15 + .25 * ch, hat="cap", arms=[(1, (50, 60), (-50, -25), "fist", 0)]); cookie(c, 830, 1330, 100); dot(c, 752, 1262, 44, 40, "ffecc2"); [dot(c, 560 + 130 * (rnd(i) - .5) * 2, 1260 + ((t * 260 + i * 70) % 300), 9, 8, "b8772e") for i in range(8)]
    bubble(c, "COP", ["Five kings.", "Makes sense."], 540, 420, (540, 760), pop(b, .2), 100, "2f5fc0")


def catcard(c, x, y, w, turn, rot=0., crown=0):
    card(c, x, y, w, rot, turn, "A", "S", 9)
    if cos(turn * pi) < 0:
        k = abs(cos(turn * pi)); c.save(); c.translate(x, y); c.rotate(rot); c.scale(k, 1); path(c, rr(-w * .44, -w * .64, w * .88, w * 1.28, w * .07)); c.set_source_rgb(*hx("bfe3ee")); c.fill_preserve(); c.clip(); kit(c, "mochi", 0, w * .06, w / 290, 1., "sly", (0, 0), m="smirk", blush=.2)
        z = w / 290; crown and F(c, [(-62 * z, w * .06 - 62 * z), (-74 * z, w * .06 - 138 * z), (-32 * z, w * .06 - 100 * z), (0, w * .06 - 156 * z), (32 * z, w * .06 - 100 * z), (74 * z, w * .06 - 138 * z), (62 * z, w * .06 - 62 * z)], "ffc62e", 2.4); c.restore()


def s_flip(c, b, t):
    rays(c, "2f8a6c", "379a79", 540, 1000, t * .1); u = cl((b - 1.2) / .5); shake(c, 50 * hit(b, 1.7), t); zoom(c, 1 + .05 * out(b, 0, 1.2) + .05 * hit(b, 1.7)); [card(c, 540 + g * 330, 1100, 340, g * .16, 0, lw=8) for g in (-1, 1)]; catcard(c, 540, 1040 - 120 * sin(u * pi), 480, u)
    b < 1.2 and text(c, "ROBBER FLIPS ONE...", 540, 400, 130, p=pop(b, 0, .3), fit=960); b > 1.7 and text(c, "...A CAT?!", 540, 400, 220, "ffd83a", p=pop(b, 1.7, .3), fit=960)


def s_photo(c, b, t):
    rays(c, "d8412f", "e2543f", 540, 1000, t * .4); shake(c, 16, t); guy(c, "rob", 540, 1100, 2.8, t, "wide", (0, 0), 1, "shout", .5 + .5 * abs(sin(t * 10)), hat="beanie", sweat=1, arms=[(1, (60, 20), (20, -60), "open", 0)]); bubble(c, "ROBBER", ["THAT'S A PHOTO", "OF YOUR CAT!"], 540, 420, (540, 800), pop(b, 0, .4), 92)
def s_name(c, b, t):
    rays(c, "1c1830", "2e2850", 540, 1050, t * .2); zoom(c, 1 + .012 * b, 540, 950); granny(c, 540, 1060, 2.6, t, "happy" if b < 3 else "open", (0, 0), "talk" if talk(b, (.3, 1, ), (1.9, 3)) else "smile", talk(b, (.3, 1), (1.9, 3)), brow=.4)
    if b < 1.7: bubble(c, "GRANDMA", ["Yes, dear."], 540, 430, (540, 790), pop(b, .2), 110, LILAC)
    else: bubble(c, "GRANDMA", ["His name", "is KING."], 540, 400, (540, 760), pop(b, 1.7), 124, LILAC); catcard(c, 800, 1560 + 700 * (1 - min(1.1, pop(b, 1.9, .4))), 360, 1, .12, 1)


def s_win(c, b, t):
    shake(c, 60 * hit(b, .5), t); group(c, b, t, "wide", "wavy", "wide", "sad", "happy", "smile", shades=out(b, 1.6, .4))
    for x, who in ((205, 0), (880, 1)):
        for i in range(34): yy = 1560 - (i // 5) * 62 + 20 * rnd(i, who); d = out(b, .02 * i, .35); card(c, x + (i % 5 - 2) * 84 + 30 * rnd(i, 2 + who), yy - 1500 * (1 - d), 140, rnd(i, 5) * 2 - 1, i % 3 == 0, "7", "SHDC"[i % 4], 4)
    b > 1.9 and text(c, "GRANDMA 1 : 0 EVERYONE", 540, 190, 150, "ffd83a", p=pop(b, 1.9, .3), fit=990)


def s_end(c, b, t):
    rays(c, "0f3b3b", "145050", 540, 640, t * .1, 18); text(c, "BluffCards", 540, 250, 220, "ffd88a", p=pop(b, 0)); text(c, "Respect your elders.", 540, 395, 92, p=pop(b, .7)); text(c, "Check their cards.", 540, 495, 92, "ffd83a", p=pop(b, 1.5))
    phone(c, 300, 1200 + 1200 * (1 - out(b, .4, .9)), 1.12, t, -.05); granny(c, 800, 1270 + 900 * (1 - out(b, .9, .9)), 1.55, t, "happy", shades=1 if b > 4 else 0, arms=[(-1, (40, 40), (10, -40), "fist", 0)])
    if b > 2.2: k = pop(b, 2.2) * (1 + .015 * sin(t * 7)) + .001; c.save(); zoom(c, k, 540, 1660); box(c, rr(110, 1560, 860, 190, 60), "ffc62e", 9); text(c, "PLAY FREE IN YOUR BROWSER", 540, 1620, 68, "241a26", lw=0, fit=770); text(c, "igorion.itch.io/bluffcards", 540, 1696, 58, "241a26", lw=0, fit=770); c.restore()


SCENES = [(0, s_hook), (5, s_easy), (9.5, s_three), (13, s_aww), (17, s_five), (20, s_four), (23, s_cookie), (26, s_sense), (29.5, s_flip), (33, s_photo), (36, s_name), (40, s_win), (44.5, s_end)]
if __name__ == "__main__": run(SCENES, END)
