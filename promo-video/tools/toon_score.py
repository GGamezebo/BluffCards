"""Sneaky pizzicato for toon/film.py: 120 BPM, 62 beats, hits on the gags."""
import sys
from synth import *
m = Mix(31.); at = lambda b: b * .5
S = lambda b, n, g=.6, r=1., p=0: m.add(at(b), wav(n), g, p)
def tuba(n, d=.3): return brass((n,), d, 6)
def slide(a, z, d): t = T(d); f = hz(a) * (hz(z) / hz(a)) ** (t / d); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(1, (d - t) / .05) * .8
def sneak(a, e, up=0):
    line = [62, None, 65, None, 69, 68, 69, None, 67, None, 64, None, 61, 62, 64, None]
    for i in range(int((e - a) * 2)):
        n = line[i % 16]
        if n: m.add(at(a + i / 2), pluck(n + up, .35, .5, .985), .5, .25)
        if i % 2 == 0: m.add(at(a + i / 2), tuba((38, 45)[i // 2 % 2] + (up if up < 12 else 0)), .3, -.2)
        else: m.add(at(a + i / 2), brush(.07), .13, .3)
        if i % 4 == 2: m.add(at(a + i / 2), snap(), .3, .3)
sneak(1, 9); sneak(9, 12, 1); sneak(12.5, 21); sneak(44.5, 52)
m.add(0, riser(.33), .5)
for z in (.7, 44.7): m.add(at(z), boom(.8), .9); m.add(at(z), brass((50, 56, 62), .5), .5); S(z, "cards/crash", .5)
S(5.3, "ui/bubble_1"); S(7, "cards/slide_1", .5); S(9.5, "ui/bubble_2"); m.add(at(8.6), slide(70, 58, .25), .25)
m.add(at(12.3), slide(55, 79, .22), .4); S(12.8, "throws/whoosh_1"); S(13, "ui/bubble_3")
for i in range(3): S(16.3 + i * .6, f"cards/land_{i+1}", .9)
m.add(at(16.9), slide(74, 62, .18), .35); S(18.1, "ui/bubble_1"); m.add(at(19.2), vibes(86, .8), .2)
for i in range(10): S(21 + i * .5, ("ui/clock_1", "ui/clock_2")[i % 2], .6)
for i in range(18): m.add(at(21 + i * .25), pluck(57 + i // 2, .18, .6, .98), .28)
S(23.9, "ui/bubble_2"); m.add(at(25.5), riser(.75), .55); S(26.5, "cards/flip_1", 1.)
m.add(at(27.1), boom(), .9); m.add(at(27.1), crash(), .3); m.add(at(27.1), brass((60, 64, 67, 72), .9, 2.5), .6); S(27.1, "accents/truth", .6)
run = [62, 65, 69, 74, 73, 69, 64, 61]                                     # the avalanche
for i in range(22): m.add(at(29.5 + i * .25), pluck(run[i % 8] + 12 * (i // 8 % 2), .2, .7, .985), .4, .3); i % 2 == 0 and m.add(at(29.5 + i * .25), tuba(38 + 7 * (i // 2 % 2), .2), .35); i % 2 and m.add(at(29.5 + i * .25), snap(), .25)
for i in range(26): S(29.6 + i * .15, f"cards/land_{i % 7 + 1}", .5, 1, -.4)
S(29.6, "cards/crash", .6); S(30.6, "ui/bubble_3"); m.add(at(33), slide(74, 50, .45), .3)
S(35.5, "cards/flip_2", .9); m.add(at(35.8), brass((57, 60), .3), .4); S(37, "cards/whoosh"); m.add(at(37.3), slide(60, 84, .2), .4); m.add(at(37.8), brass((53, 56, 59), .5, 3), .5)
t = T(1.4); f = 330 * 2 ** (-t * .9) * (1 + .03 * np.sin(2 * np.pi * 6 * t)); m.add(at(39), np.tanh(3 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.minimum(1, (1.4 - t) / .2), .3)
m.add(at(39), boom(), .8); m.add(at(39), brass((49, 50, 55, 56), 1.2, 1.5), .5)
for b in (42, 42.5, 43, 43.5): S(b, "ui/clock_1", .8)
m.add(at(42), vibes(74), .25); m.add(at(43), vibes(69), .25); S(48, "ui/bubble_1"); m.add(at(48.1), slide(70, 56, .3), .3)
for b, c in ((52, (50, 57, 62, 66)), (53, (55, 59, 62, 67)), (54, (57, 61, 64, 69)), (55, (50, 57, 62, 66, 74))): m.add(at(b), brass(c, .4 if b < 55 else 1., 4), .45); m.add(at(b), kick(), .6)
for i in range(10): m.add(at(56 + i * .5), pluck([62, 66, 69, 74, 69, 66, 67, 69, 62, 74][i], .4, .5, .988), .4, .2); i % 2 or m.add(at(56 + i * .5), tuba((38, 45)[i // 2 % 2]), .28); i % 2 and m.add(at(56 + i * .5), snap(), .25)
S(52, "cards/fan_1", .8); S(53.5, "chips/toss_1"); m.add(at(61), brass((50, 62, 66, 69), .3, 9), .5); m.add(at(61), kick(), .6)
m.room(); m.save(sys.argv[1], .2)
