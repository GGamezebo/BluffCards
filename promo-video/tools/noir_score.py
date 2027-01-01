"""Noir swing for NoirReel.tsx: 120 BPM, 46 beats. Beats match BEATS in src/noir/NoirReel.tsx."""
import sys
from synth import *
B = .5; m = Mix(23.)
at = lambda b: b * B
Dm = (50, 53, 57, 59, 64); A7 = (49, 55, 59, 65); Gm = (50, 55, 58, 64)
walk = [38, 41, 45, 47, 46, 45, 43, 40, 38, 45, 41, 38, 43, 46, 45, 37]
for b in range(46):
    full = not (19.5 <= b < 24)
    if full and b < 39:
        m.add(at(b), pluck(walk[b % 16], .62, .22, .997), .85)
        if b % 4 == 3: m.add(at(b + .66), pluck(walk[(b + 1) % 16] + 1, .2, .2), .45)
        if b % 2: m.add(at(b), snap(), .5, .2)
        m.add(at(b), brush(.2), .16, -.35)
        if b % 2: m.add(at(b + .66), brush(.1), .11, -.35)
    if 24 <= b < 39:
        m.add(at(b), kick(), .5); m.add(at(b + .5), brush(.08), .12, .4)
        if b % 2: m.add(at(b), noise(.18, 700, 6000, 22), .32)
        if b % 4 == 0: m.add(at(b), brass(Dm if b % 8 else Gm, .3), .34, .3)
        if b % 4 == 2: m.add(at(b + .66), brass(A7, .22, 9), .30, .3)
for b, c in ((0, Dm), (1, Dm), (2, A7), (4, Gm), (13, Dm), (15, A7)): m.add(at(b), brass(c, .45), .5, .15); m.add(at(b), kick(), .6)
for i, n in enumerate((74, 77, 81, 80, 77, 74)): m.add(at(8 + i * .66), vibes(n), .13, -.4)
for b in (20, 20.33, 21, 21.33, 22, 22.33): m.add(at(b), kick(.4, 44), .75)             # heartbeat before the flip
m.add(at(20), riser(1.5), .5)
m.add(at(23), boom(), 1.0); m.add(at(23), crash(), .35); m.add(at(23), brass((49, 50, 56, 62), .9, 2.5), .55)
# game sounds on the picture
S = lambda b, n, g=.6, r=1., p=0: m.add(at(b), wav(n), g, p)
for b in (0, 1, 2): S(b, "cards/whoosh", .45)
S(3.8, "throws/whoosh_1", .5)
for i, b in enumerate((8, 8.5, 9)): S(b, f"cards/land_{i+1}", 1.); m.add(at(b), kick(.2, 70), .55)
S(10, "ui/bubble_1", .7); S(13, "cards/whoosh", .5); S(14, "ui/bubble_2", .6); S(15, "cards/whoosh", .5)
for b in (16, 16.5, 17, 17.5, 18, 18.5, 19, 19.5): S(b, "ui/clock_1" if b % 1 == 0 else "ui/clock_2", .55)
S(19.8, "cards/pick_1", .9); S(22.45, "cards/flip_1", 1.); S(23, "accents/bluff", .8)
S(25.0, "throws/whoosh_2", .7); S(25.7, "throws/hit_tomato", 1.2)
S(27, "cards/crash", .8); S(27.3, "cards/shuffle_1", .6)
for i in range(16): S(29 + i * .25, f"cards/deal_{i % 5 + 1}", .5, 1, (-1) ** i * .4)
S(33, "cards/fan_1", .8); S(34, "cards/whoosh", .5); S(35.5, "cards/flip_2", .9); S(36.5, "cards/sweep", .6)
S(38.6, "cards/whoosh", .6); S(39, "accents/win", .5); m.add(at(39), brass((38, 50, 53, 57, 59, 64), 2.6, 1.3), .6); m.add(at(39), crash(), .25); m.add(at(39), pluck(38, 2., .2, .998), .8)
for i, n in enumerate((62, 65, 69, 71, 76)): m.add(at(40 + i * .33), vibes(n, 2.), .17, -.3)
m.add(at(44), brass((50, 53, 57, 59), .25, 12), .4); m.add(at(44), pluck(38, .8), .7); S(44, "chips/toss_1", .6)
m.room(); m.save(sys.argv[1])
