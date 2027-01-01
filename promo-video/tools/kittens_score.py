"""Toy-box bounce with meows for toon/kittens.py: 120 BPM, 58 beats."""
import sys
from synth import *
m = Mix(29.); at = lambda b: b * .5
S = lambda b, n, g=.6, r=1., p=0: m.add(at(b), wav(n, 1., r), g, p)


def meow(d=.45, f0=620, f1=900, f2=560, wob=0., mouth=(700, 1900, 800)):
    """harmonics under a formant that opens and shuts: m-e-ow"""
    t = T(d); u = t / d; f = np.interp(u, [0, .3, 1], [f0, f1, f2]) * (1 + wob * np.sin(2 * np.pi * 9 * t)); ph = 2 * np.pi * np.cumsum(f) / SR; F = np.interp(u, [0, .35, 1], mouth); y = 0
    for k in range(1, 15): y = y + np.sin(k * ph) / k ** .6 * (np.exp(-((k * f - F) / 420) ** 2) + .45 * np.exp(-((k * f - 2900) / 600) ** 2) + .1) * (k * f < 15000)
    y = y * np.minimum(1, u / .12) * np.minimum(1, (1 - u) / .3); return y / (abs(y).max() + 1e-9)


def bell(n, d=.7): y = vibes(n, d); return y * np.minimum(1, (d - T(d)) / .25)
def box_(n, g=.3, b=0., p=.2): m.add(at(b), bell(n + 12) * .8, g, p); m.add(at(b), pluck(n, .3, .7, .985), g * .8, -p)
def toy(a, e, up=0, sad=0, g=.3):
    ch = [(48, 64, 67, 72), (45, 60, 64, 69), (53, 65, 69, 72), (55, 62, 67, 71)] if not sad else [(45, 60, 64, 69), (41, 60, 65, 69), (50, 62, 65, 69), (52, 59, 64, 68)]
    for i in range(int((e - a) * 2)):
        b = a + i / 2; c = ch[int(i // 4) % 4]; box_(c[(1, 2, 3, 2)[i % 4]] + up, g, b, .3 * (-1) ** i)
        if i % 2 == 0: m.add(at(b), pluck(c[0] + up - (12 if c[0] > 50 else 0) , .45, .35), .5)
        else: m.add(at(b), snap(), .16, .2); m.add(at(b), brush(.06), .08, -.3)


toy(0, 6); toy(11, 15.5, 0, 1, .22); toy(20, 26, 0, 1); toy(28, 30.5, 2); toy(36, 42, 5, 0, .34)
for i in range(4): m.add(at(.9 + i * .22), meow(.13, 800, 860, 760), .22)
m.add(at(1.9), meow(.5, 700, 900, 600, .05), .42)
for i, n in enumerate((.4, 1.1, 1.8)): S(6 + n, f"cards/slide_{i+1}", .7)
for i in range(8): m.add(at(6 + i * .5), pluck(57 + i, .2, .6, .98), .3)
m.add(at(8.6), brass((55, 58, 61), .5, 4), .4); m.add(at(8.7), meow(.25, 520, 560, 420), .35)
S(11.8, "ui/bubble_1"); m.add(at(11.9), meow(.3, 560, 720, 620), .4, -.5); m.add(at(13), meow(.18, 900, 1150, 1100), .3, .5); S(13.4, "ui/bubble_2", .4); m.add(at(14.6), riser(.7), .45)
m.add(at(16), crash(), .35); m.add(at(16), boom(.8), .6)
for i in range(3): m.add(at(16.1 + i * 1.3), meow(.62, 720, 1150, 700, .07, (800, 2100, 1100)), .6)
for b, p, f in ((20.1, 0, 720), (20.9, -.5, 560), (21.8, 0, 740), (22.7, .5, 860), (23.5, -.5, 580), (24.3, .1, 720), (25, .5, 880)): m.add(at(b), meow(.5, f, f * 1.45, f * .9, .06), .38, p)
t = T(3.2); w = noise(3.2, 250, 1400, 0) * np.minimum(1, t / 1.5) * np.minimum(1, (3.2 - t) / .3) * (1 + .5 * np.sin(2 * np.pi * 1.4 * t)); m.add(at(19.7), w, .16)
for b in (26, 26.5, 27, 27.5): S(b, "ui/clock_1", .7)
m.add(at(26), brass((60, 64, 67, 72), .35, 5), .5); m.add(at(26), kick(), .6); m.add(at(26.6), brass((65, 69, 72), .3, 6), .35)
S(28.4, "ui/bubble_1"); m.add(at(28.5), meow(.42, 430, 560, 400), .4)
m.add(at(30.5), boom(.5), .7); m.add(at(30.5), noise(.35, 600, 7000, 9), .6); tt = T(.25); m.add(at(30.5), np.sin(2 * np.pi * np.cumsum(300 * 2 ** (tt * 9)) / SR) * (1 - tt / .25), .4); m.add(at(30.8), meow(.3, 900, 1400, 1300), .4)
S(32, "ui/bubble_2"); m.add(at(32.1), meow(.3, 850, 900, 700), .32, .7)
for i in range(4): m.add(at(32 + i * .8), pluck(64 - i, .3, .6), .35)
S(33.6, "ui/bubble_3"); m.add(at(33.7), meow(.4, 480, 620, 820, .03), .42); m.add(at(35.3), riser(.3), .25)
S(36.5, "ui/bubble_1"); m.add(at(36.6), meow(.55, 900, 1200, 850, .02), .45); [m.add(at(37.4 + i * .18), bell(88 + (0, 4, 7, 12)[i], .6), .16, .4) for i in range(4)]
m.add(at(39.2), meow(.6, 620, 900, 760), .34, -.5); m.add(at(39.35), meow(.6, 500, 760, 620), .34, .5); S(39.2, "throws/hit_kiss", .5)
m.add(at(41.4), riser(.3), .4); m.add(at(42), boom(), .8)                     # the noir turn
for i in range(14): m.add(at(42 + i * .5), pluck([38, 41, 44, 45, 43, 41, 40][i % 7], .5, .4), .7); m.add(at(42 + i * .5), brush(.1), .18, .3); i % 2 and m.add(at(42 + i * .5), snap(), .28)
S(42.4, "chips/pour", .5); S(43.1, "cards/whoosh", .6); m.add(at(43.6), brass((50, 53, 57, 60), .9, 3), .65); m.add(at(43.6), kick(), .8)
for i in range(4): S(44.15 + i * .3, f"cards/flip_{i % 2 + 1}", .9)
m.add(at(45.6), brass((57, 60, 63), .3, 7), .4); m.add(at(46.1), brass((50, 53, 57, 62), .8, 3), .5); m.add(at(47.2), meow(.5, 330, 400, 270), .5)
for b, c in ((49, (48, 55, 60, 64)), (50, (53, 57, 60, 65)), (51, (55, 59, 62, 67)), (52, (48, 55, 60, 64, 72))): m.add(at(b), brass(c, .4 if b < 52 else .9, 4), .42); m.add(at(b), kick(), .6)
toy(52.5, 57, 0, 0, .28); S(49.1, "cards/fan_1", .8); S(50.5, "chips/toss_1", .6); m.add(at(54), meow(.3, 420, 500, 360), .35); m.add(at(57), brass((48, 60, 64, 67), .4, 8), .5); m.add(at(57.1), meow(.35, 800, 1050, 900), .35)
m.room(.14); m.save(sys.argv[1], .25)
