"""«Interrogation»: BluffCards cartoon reel. 1080x1920, 30 fps, 120 BPM.  python film.py out.mp4 [wav] | python film.py --sheet out.jpg"""
import subprocess, sys
from multiprocessing import Pool
import imageio_ffmpeg
from cast import *
FPS = 30; B = .5; END = 62
def cl(u, a=0., b=1.): return max(a, min(b, u))
def pop(b, a, d=.5):
    u = cl((b - a) / d); return 0 if b < a else 1 + 2.4 * (u - 1) ** 3 + 1.4 * (u - 1) ** 2
def out(b, a, d=1.): return 1 - (1 - cl((b - a) / d)) ** 3
def hit(b, a, k=2.2): return 0 if b < a else pt.math.exp(-(b - a) * k)
def rnd(i, j=0): v = sin(i * 127.1 + j * 311.7) * 43758.5453; return v - pt.math.floor(v)
def talk(b, *spans): return next((.25 + .75 * abs(sin((b - a) * 6.5)) for a, e in spans if a <= b < e), 0)


def room(c, t, dark=0.):
    c.set_source_rgb(*hx("52767c")); c.paint(); c.set_source_rgb(*hx("496a70"))
    for j in range(15):
        for i in range(-1, 8): c.rectangle(i * 170 + (j % 2) * 85 + 4, j * 92 + 4, 160, 82)
    c.fill()
    box(c, rr(190, 330, 700, 330, 12), "2b4247", 10); path(c, rr(214, 354, 652, 282, 4)); c.set_source_rgb(*hx("20343a")); c.fill(); [(path(c, [(a, 354), (a + 90, 354), (a - 60, 636), (a - 150, 636)]), c.set_source_rgba(1, 1, 1, .07), c.fill()) for a in (460, 640)]
    c.save(); c.translate(540, 0); c.rotate(.05 * sin(t * 1.7)); L(c, [(0, -20), (0, 150)], "241a26", 8); g = C.RadialGradient(0, 260, 20, 0, 900, 1100); g.add_color_stop_rgba(0, 1, .93, .6, .62); g.add_color_stop_rgba(1, 1, .9, .5, 0); path(c, [(-110, 240), (110, 240), (620, 1500), (-620, 1500)]); c.set_source(g); c.fill()
    F(c, el(0, 236, 44, 32), "fff3b0", 2, 0); F(c, smc([(-34, 140), (34, 140), (130, 236, 1), (0, 222), (-130, 236, 1)], .4), "2f7a5c", 3); c.restore()
    if dark: c.set_source_rgba(.03, .04, .09, dark); c.paint()


def table(c, dy=0):
    box(c, [(-40, 1370 + dy), (1120, 1370 + dy), (1180, 1540 + dy), (-100, 1540 + dy)], "b5794a", 9); box(c, [(-60, 1540 + dy), (1140, 1540 + dy), (1140, 2000), (-60, 2000)], "8a5632", 9); [L(c, [(a, 1400 + dy), (a + 170, 1400 + dy)], "9c643a", 5) for a in (40, 420, 800)]; [L(c, [(a, 1600 + dy), (a + 240, 1600 + dy)], "74462a", 5) for a in (80, 660)]


def shake(c, a, t): c.translate(a * (rnd(int(t * 30)) - .5), a * (rnd(int(t * 30), 3) - .5))
def zoom(c, z, x=540, y=960): c.translate(x, y); c.scale(z, z); c.translate(-x, -y)
def stars(c, x, y, b): [text(c, "*", x + cos(b * 3 + i * 1.57) * 120, y + sin(b * 3 + i * 1.57) * 34, 90, "ffc62e") for i in range(4)]
SLAM = lambda b: 130 * (1 - out(b, .55, .16)) - 30


def wide(c, b, t, boss="cop"):
    """the same shot opens and closes the film, with the seats swapped"""
    sl = hit(b, .7, 1.8); shake(c, 70 * sl, t); zoom(c, 1.02 + .03 * sl); room(c, t); k = talk(b, (.6, 3.6)); dy = -10 * sl; other = "rob" if boss == "cop" else "cop"; swap = boss != "cop"
    up = 1 - out(b, .5, .2); arm = lambda g: (g, (50, -10 - 100 * up), (-6 if g > 0 else 20, 205 - 330 * up), "fist", 0)
    guy(c, boss, 285, 930 + 26 * sl, 1.62, t, "open", (.8, .1), 1., "shout", k, arms=[arm(-1), arm(1)], hat="cap", red=.3 * cl(b), tilt=.05)
    look = (-.9, 0) if b < 2.6 else (.9, -.5); guy(c, other, 842, 985, 1.5, t, "wide" if b < 3 else "open", look, -.8, "wavy", sweat=1, hat="beanie", peelon=swap, arms=[(-1, (-20, 90), (-40, 200), "fist", 0), (1, (20, 90), (-50, 205), "fist", 0)])
    table(c, dy)
    if b > .68:
        for hx_, ex_ in ((120, 60), (455, 520)): F(c, limb(bez([(ex_, 1240), ((ex_ + hx_) / 2 + (30 if ex_ > 285 else -30), 1340 + dy), (hx_, 1415 + dy)]), 74), "2f5fc0" if not swap else "30333c", 4); hand(c, hx_, 1425 + dy, 44, SK[boss])
    if not swap: sack(c, 640, 1400 + dy, .95, t)
    for i in range(5): bill(c, (560, 620, 690, 760, 520)[i], 1478 + dy - 60 * sl * rnd(i), .9, rnd(i) * 2 - 1) if not swap else card(c, 430 + i * 70, 1450 + dy - 60 * sl * rnd(i), 78, rnd(i) * 2 - 1, i % 2, "7", "SHDC"[i % 4], 3)
    if .55 < b < 1.5: text(c, "BAM!", 290, 1610, 150, "ffd83a", rot=-.12, p=pop(b, .6, .3))


def s_open(c, b, t): wide(c, b, t); bubble(c, "COP", ["WHO ROBBED", "THE BANK?!"], 480, 420, (330, 720), 1 if b < 1 else 1 + .06 * hit(b, 1), 92, "2f5fc0")


def s_notme(c, b, t):
    rays(c, "f0a63c", "f6bb58", 540, 1000, t * .12); zoom(c, 1 + b * .012); sack(c, 860, 1500, 1.5, t)
    lk = (-1, 0) if b < 1.2 else (1, .2) if b < 2.4 else (-.1, 0); guy(c, "rob", 470, 1010, 2.9, t, "open", lk, -.7, "talk" if talk(b, (.4, 1.2)) else "wavy", talk(b, (.4, 1.2)), sweat=1, arms=[(1, (40, 70), (-30, 20), "open", .1)])
    bubble(c, "ROBBER", ["Not me."], 540, 430, (470, 740), pop(b, .3), 118)
    if b > 2: u = (b - 2) * .5; bill(c, 470 + 60 * sin(u * 6), 500 + u * 330 if u < .95 else 815, 1.5, .5 * sin(u * 7) if u < .95 else .1)


def s_dont(c, b, t):
    rays(c, "2b4d8f", "3560ae", 540, 900, -t * .1); z = 1 + .25 * out(b, 0, 2.6); c.save(); zoom(c, z, 540, 960); guy(c, "cop", 540, 1030, 3., t, "open", (0, 0), .9, "flat" if b < .8 else "talk", talk(b, (.8, 2.2)), half=.36 + .05 * sin(t * 9)); c.restore()
    bubble(c, "COP", ["I don't", "believe you."], 540, 380, (600, 700), pop(b, .5), 100, "2f5fc0")


def s_tim(c, b, t):
    shake(c, 26 * hit(b, .5), t); room(c, t); guy(c, "cop", 225, 960, 1.5, t, "wide" if b > .5 else "open", (.9, .2), -.3, "flat"); guy(c, "rob", 862, 985, 1.45, t, "wide" if b > .5 else "open", (-.9, .2), -.6, "flat", sweat=1)
    u = pop(b, .35, .55); pt.TALK["tim"] = talk(b, (1., 3.)); pt.figure(c, "tim", 545, 2140 - 640 * u, 2.35, "evil" if b > .8 else "grin", dict(base="stand", R=(34, -10, 40, -60, "fist", 0, 1)), t, shadow=0); pt.TALK.clear()
    if u > .3: card(c, 725, 2140 - 640 * u - 520, 130, .2 + .06 * sin(t * 6), 0)
    table(c); bubble(c, "TIM", ["So flip", "ONE card!"], 540, 420, (560, 850), pop(b, 1.), 108, "1e7a58")


def top(c, b, sh=0.):
    c.set_source_rgb(*hx("1e6a5a")); c.paint(); g = C.RadialGradient(540, 1000, 100, 540, 1000, 1150); g.add_color_stop_rgba(0, .55, .95, .75, .35); g.add_color_stop_rgba(1, 0, .05, .08, .55); c.set_source(g); c.paint(); c.set_source_rgba(1, 1, 1, .03); [(c.arc((i * 97) % 1080, (i * 223) % 1920, 3, 0, 7), c.fill()) for i in range(160)]
POS = ((235, 1010, -.12), (540, 980, .03), (845, 1010, .14))


def three(c, b, lift=-1, skip=-1, turn=0., fly=True):
    for i, (x, y, r) in enumerate(POS):
        if i == skip: continue
        u = 1 if not fly else cl((b - i * .6) / .3); z = 1 + (1 - u) * 1.3
        if fly and b < i * .6: continue
        yy = y + (1 - u) * 900 - (38 if lift == i else 0); w = 290 * z * (1.06 if lift == i else 1)
        banana(c, x, yy, 1.45 * z, r + 1.35 + (1 - u) * 4) if i == 1 else card(c, x, yy, w, r + (1 - u) * 2, 0, lw=7)


def s_three(c, b, t):
    shake(c, 30 * sum(hit(b, i * .6 + .3, 3) for i in range(3)), t); top(c, b); three(c, b); bubble(c, "ROBBER", ["Three kings."], 540, 470, (760, 140), pop(b, 2.1), 112)
    if b > 3.2: L(c, bez([(700, 1420), (770, 1330), (640, 1240)]), "ffffff", 16); F(c, [(600, 1232), (668, 1206), (662, 1276)], "ffffff", 0, 0); text(c, "a KING?", 660, 1500, 150, "ffd83a", rot=-.05, p=pop(b, 3.2))


def s_pick(c, b, t):
    top(c, b); q = [(0, 845), (1, 845), (1.25, 540), (2.5, 540), (2.75, 235), (9, 235)]; x = next(x0 + (x1 - x0) * cl((b - a) / (e - a)) for (a, x0), (e, x1) in zip(q, q[1:]) if b < e); i = 0 if x < 390 else 1 if x < 690 else 2
    three(c, b, i, fly=False); y = 1290 + 14 * sin(t * 12) + (40 * sin(b * 9) if 1.3 < b < 2.5 else 0); F(c, limb([(x + 160, 2100), (x + 40, y + 250)], 190, 1), "2f5fc0", 5); hand(c, x + 30, y + 190, 84, SK["cop"], "point", -pi / 2 - .1)
    text(c, "Pick ONE.", 540, 400, 190, "ffffff", p=pop(b, .1)); 1.35 < b < 2.5 and text(c, "...", 540, 590, 220, "ffd83a"); b > 2.9 and bubble(c, "COP", ["THIS one!"], 740, 1480, (350, 1640), pop(b, 2.9), 96, "2f5fc0")


def s_truth(c, b, t):
    u = out(b, .5, .7); h = b > 1.1; shake(c, 80 * hit(b, 1.1), t)
    if h: rays(c, "1f9d5e", "35ba74", 540, 860, t * .3)
    else: top(c, b)
    card(c, 540, 830 - 90 * sin(pi * u), 620, -.06, u, "K", "H", 11)
    if h: burst(c, 540, 1420, 470 * pop(b, 1.1, .3), "ffffff", 15, int(t * 8)); text(c, "TRUTH!", 540, 1420, 250, "1f9d5e", rot=-.08, p=pop(b, 1.15, .4))


def s_pile(c, b, t):
    shake(c, 46 * cl(b - .6, 0, 1) * (b < 4.2), t); room(c, t); gone = cl((b - 1) / 2.6); guy(c, "rob", 862, 985, 1.45, t, "happy", (0, 0), 0, "laugh", .6 + .4 * abs(sin(t * 9)), tilt=.06 * sin(t * 9))
    guy(c, "cop", 300, 960, 1.55, t, "wide", (0, -.9 if b < 1.5 else 0), -1, "shout", .9, sweat=1, hat="none" if b > 1. else "own"); pt.figure(c, "tim", 620, 1540, 1.9, "laugh" if b < 2.6 else "sly", "point" if b < 2.6 else "cross", t, flip=-1, shadow=0); table(c)
    for i in range(150):
        d = .5 + i * .021; u = b - d
        if u < 0: continue
        row = i // 9; y1 = 1500 - row * 46 + 30 * rnd(i, 2); x1 = 300 + (i % 9 - 4) * (62 - row * 1.3) + 40 * (rnd(i) - .5); y = min(y1, -150 + 1500 * u * u + 700 * u); card(c, x1, y, 135, (rnd(i, 5) - .5) * 2.6 + (0 if y >= y1 else u * 5), i % 2, "7QJ9A"[i % 5], "SHDC"[i % 4], 4)
    if b > 3.9: c.save(); c.translate(300, 760 + 6 * sin(t * 10)); c.scale(1.5, 1.5); cap(c, 60, .22); c.restore(); stars(c, 300, 600, b)
    bubble(c, "TIM", ["Wrong guess?", "Take ALL the cards!"], 540, 400, (620, 1010), pop(b, 1.6), 76, "1e7a58")


def s_lies(c, b, t):
    top(c, b); u = out(b, .5, .5); card(c, 300, 960 - 70 * sin(pi * u), 400, -.1, u, "7", "C", 8); q = out(b, 2., .5); c.save(); zoom(c, 1 + .5 * sin(pi * q), 770, 960); banana(c, 770, 960, 2.1, 1.35 - 1.5 * q); c.restore()
    text(c, "The other two?", 540, 430, 150, p=pop(b, 0)); b > .8 and text(c, "A SEVEN.", 300, 1340, 125, "ff6a5a", rot=-.05, p=pop(b, .8)); b > 2.3 and text(c, "A BANANA.", 730, 1470, 150, "ffd83a", rot=.05, p=pop(b, 2.3))


def s_no(c, b, t):
    shake(c, 34, t); rays(c, "b81f2e", "d8323f", 540, 1000, t * .5); zoom(c, 1 + .14 * out(b, 0, 3)); guy(c, "cop", 540, 1060, 3.1, t, "wide", (0, 0), -1, "shout", .8 + .2 * sin(t * 20), red=.35, hat="none", arms=[(-1, (70, -20), (-10, -130), "open", .1), (1, (70, -20), (-10, -130), "open", .1)])
    [card(c, 130 + i * 205, 1660 + 20 * rnd(i), 240, (rnd(i) - .5) * 1.4, i % 2, "9", "SHDC"[i % 4], 6) for i in range(5)]; text(c, "NOOO!", 540, 430, 330, "ffffff", rot=-.05 + .02 * sin(t * 30), p=pop(b, 0, .3))


def s_later(c, b, t): c.set_source_rgb(*hx("ffd83a")); c.paint(); rays(c, "ffd83a", "ffe16a", 540, 960, t * .1); text(c, "5 MINUTES", 540, 830, 230, rot=-.04, p=pop(b, 0, .3)); text(c, "LATER...", 540, 1070, 230, rot=-.04, p=pop(b, .3, .3))
def s_swap(c, b, t):
    wide(c, b, t, "rob"); b < 4 and bubble(c, "ROBBER", ["WHO ATE", "MY BANANA?!"], 480, 420, (330, 720), 1 + .06 * hit(b, 1), 92); b >= 4 and bubble(c, "COP", ["Not me."], 640, 470, (840, 760), pop(b, 4), 112, "2f5fc0")


def s_end(c, b, t):
    rays(c, "0f3b3b", "145050", 540, 640, t * .1, 18); g = pop(b, 0)
    for i, a in enumerate((-.3, 0, .3)): card(c, 540 + (i - 1) * 150 * g, 340 + abs(i - 1) * 22, 250, a * g, 1 if i == 2 else 0, "K", "S", 7) if i != 1 else banana(c, 540, 330, 1.3 * g, 1.35)
    text(c, "BluffCards", 540, 680, 230, "ffd88a", p=pop(b, .2)); text(c, "One card decides who lies.", 540, 835, 78, p=pop(b, 1))
    if b > 1.5: k = pop(b, 1.5) * (1 + .015 * sin(t * 7)); c.save(); zoom(c, k, 540, 985); box(c, rr(150, 920, 780, 130, 65), "ffc62e", 9); text(c, "PLAY FREE IN YOUR BROWSER", 540, 985, 66, "241a26", lw=0, fit=690); c.restore()
    text(c, "igorion.itch.io/bluffcards", 540, 1115, 66, p=pop(b, 2))
    y = 1480 + 500 * (1 - out(b, .8, 1.)); guy(c, "cop", 190, y, 1.45, t, "open", (.6, 0), -.4, "flat", peelon=1, hat="beanie"); guy(c, "rob", 890, y + 10, 1.5, t, "happy", (0, 0), 0, "laugh", .6 + .4 * abs(sin(t * 7)), hat="cap"); pt.figure(c, "tim", 540, y + 620, 2.5, "grin", "thumbs", t, shadow=0)


SCENES = [(0, s_open), (5, s_notme), (9, s_dont), (12, s_tim), (16, s_three), (21, s_pick), (26, s_truth), (29, s_pile), (35, s_lies), (39, s_no), (42, s_later), (44, s_swap), (52, s_end), (END, None)]


def frame(i):
    t = i / FPS; b = t / B; k = max(j for j, (a, f) in enumerate(SCENES) if f and a <= b + 1e-9); S = C.ImageSurface(C.FORMAT_RGB24, W, H); c = C.Context(S); c.save(); SCENES[k][1](c, b - SCENES[k][0], t); c.restore()
    u = b - SCENES[k][0]
    if k and u < .14: c.set_source_rgba(1, 1, 1, .55 * (1 - u / .14)); c.paint()
    S.flush(); return bytes(S.get_data())


if __name__ == "__main__":
    if sys.argv[1] == "--sheet":
        from PIL import Image
        step = float(sys.argv[3]) if len(sys.argv) > 3 else 1.; a, e = (float(sys.argv[4]), float(sys.argv[5])) if len(sys.argv) > 5 else (.45, END); N = []
        while a < e: N.append(int(a * B * FPS)); a += step
        with Pool(12) as p: R = p.map(frame, N)
        n = 11; im = Image.new("RGB", (n * 210, -(-len(N) // n) * 374))
        for j, r in enumerate(R): im.paste(Image.frombuffer("RGB", (W, H), r, "raw", "BGRX").resize((208, 370)), (j % n * 210, j // n * 374))
        im.save(sys.argv[2], quality=88)
    else:
        au = ["-i", sys.argv[2], "-c:a", "aac", "-b:a", "192k"] if len(sys.argv) > 2 else []
        p = subprocess.Popen([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "bgr0", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", *au, "-c:v", "libx264", "-crf", "17", "-preset", "medium", "-pix_fmt", "yuv420p", "-colorspace", "bt709", "-movflags", "+faststart", "-shortest", sys.argv[1]], stdin=subprocess.PIPE)
        with Pool(10) as q:
            for r in q.imap(frame, range(int(END * B * FPS)), 4): p.stdin.write(r)
        p.stdin.close(); sys.exit(p.wait())
