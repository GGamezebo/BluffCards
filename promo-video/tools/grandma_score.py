"""Tea-time waltz-that-is-not for toon/grandma.py: 120 BPM, 52 beats."""
import sys
from synth import *
m = Mix(26.); at = lambda b: b * .5
S = lambda b, n, g=.6, r=1., p=0: m.add(at(b), wav(n, 1., r), g, p)
CH = [(48, 64, 67, 72), (53, 65, 69, 72), (55, 62, 65, 71), (48, 64, 67, 76)]; TUNE = (76, 79, 84, 79, 77, 81, 79, 0, 74, 77, 83, 77, 76, 72, 79, 0)


def tea(a, e, up=0, g=1., tune=1):
    """music box over a tuba"""
    for i in range(int(round((e - a) * 2))):
        b = a + i / 2; c = CH[(i // 4) % 4]; n = TUNE[i % 16]
        if i % 4 == 0: m.add(at(b), pluck(c[0] - 12 + up, .45, .3), .6 * g)
        elif i % 4 == 2: m.add(at(b), pluck(c[0] - 5 + up, .45, .3), .5 * g)
        else: [m.add(at(b), pluck(x + up, .2, .5, .98), .17 * g, .25) for x in c[1:]]; m.add(at(b), brush(.06), .1 * g, -.3)
        if tune and n: m.add(at(b), bell(n + up, .8), .24 * g, -.15)
def hum(b, notes, d=.16, g=.3, p=0.):
    """someone talking, as a muted trombone"""
    for i, n in enumerate(notes): m.add(at(b) + i * d, brass((n,), d * .95, 6), g, p)


tea(0, 5); S(.7, "ui/bubble_1"); hum(1, (67, 69, 72, 71, 69, 72, 76), .17, .2)
tea(5, 9.5, 5, .8); S(5.2, "ui/bubble_1"); hum(5.4, (50, 53, 57), .2, .35, .4); S(7.2, "ui/bubble_2"); hum(7.4, (45, 45, 48, 43, 41), .2, .35, -.4)
tea(9.5, 13, 0, .7); [S(9.6 + i * .16, f"cards/slide_{i+1}", .7) for i in range(3)]; hum(9.9, (72, 74, 76, 72, 69), .2, .22)
for i, n in enumerate((84, 88, 91, 96, 91, 88, 91, 96)): m.add(at(13 + i * .25), bell(n, .8), .16, (-1) ** i * .4)
tea(13, 17, 5, .6, 0); S(13.2, "throws/hit_kiss", .6); hum(13.3, (57, 62, 60, 57, 60, 64), .2, .3); m.add(at(15), brass((52, 55, 58), .5, 5), .35)
tea(17, 20, 0, .7); [S(17.1 + i * .16, f"cards/slide_{i % 3 + 1}", .7) for i in range(5)]; hum(17.4, (72, 76, 76), .22, .24)
m.add(at(20), crash(), .35); m.add(at(20), boom(.7), .7)
for i in range(6): m.add(at(20 + i * .5), kick(), .5); m.add(at(20 + i * .5), brass(((57, 60, 63), (58, 61, 64))[i % 2], .2, 9), .4)
for i, n in enumerate((72, 76, 79, 84, 88)): m.add(at(23 + i * .12), bell(n + 12, 1.2), .2, (i - 2) * .2)
tea(23, 29.5, 0, .7); S(23.3, "ui/bubble_3"); hum(23.5, (72, 79), .25, .22)
for i in range(7): m.add(at(26.2 + i * .4), noise(.07, 900, 5000, 40), .3, .3)                                         # crunch
S(26.2, "ui/bubble_2"); hum(26.5, (48, 48, 45, 43, 45, 41), .2, .3)
m.add(at(29.5), riser(.85), .45)
for i in range(7): m.add(at(29.5 + i * .25), snap(), .12 + .03 * i)
S(30.7, "cards/flip_1", 1.); m.add(at(31.2), boom(.6), .7); m.add(at(31.2), brass((51, 57, 60, 66), .8, 4), .55); m.add(at(31.5), meow(.4, 620, 900, 700), .5)
m.add(at(33), crash(), .3)
for i in range(6): m.add(at(33 + i * .5), kick(), .5); m.add(at(33 + i * .5), brass(((60, 63, 66), (61, 64, 67))[i % 2], .2, 9), .4)
for i in range(8): m.add(at(36 + i * .5), pluck((38, 41, 44, 45, 43, 41, 40, 37)[i], .5, .4), .7); m.add(at(36 + i * .5), brush(.1), .18, .3); i % 2 and m.add(at(36 + i * .5), snap(), .26)
S(36.2, "ui/bubble_1"); hum(36.4, (69, 65), .25, .24); S(37.7, "ui/bubble_3"); hum(37.9, (69, 70, 69, 74), .25, .24); m.add(at(39.2), meow(.45, 330, 420, 280), .45)
[S(40 + i * .16, f"cards/slide_{i % 3 + 1}", .6, 1, (-1) ** i * .6) for i in range(10)]; S(40.3, "cards/whoosh", .6); m.add(at(40.5), boom(.8), .6)
for i in range(9): m.add(at(40 + i * .5), pluck((38, 41, 44, 45, 43, 41, 40, 38, 38)[i], .5, .4), .65); m.add(at(40 + i * .5), brush(.1), .16, .3)
m.add(at(41.9), brass((50, 53, 57, 60), .9, 3), .65); m.add(at(41.9), kick(), .8); S(42.6, "chips/pour", .5)
for b, c in ((44.5, (48, 55, 60, 64)), (45.25, (53, 57, 60, 65)), (46, (55, 59, 62, 67)), (46.75, (48, 55, 60, 64, 72))): m.add(at(b), brass(c, .32 if b < 46.5 else .7, 4), .42); m.add(at(b), kick(), .6)
tea(47, 51, 0, .9); S(46.7, "chips/toss_1", .6); S(48.5, "cards/whoosh", .4); m.add(at(51), brass((48, 60, 64, 67), .4, 8), .5)
m.room(.14); m.save(sys.argv[1], .25)
