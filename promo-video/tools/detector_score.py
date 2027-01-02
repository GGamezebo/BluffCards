"""Police-show tiptoe with a buzzer for toon/detector.py: 120 BPM, 49 beats."""
import sys
from synth import *
m = Mix(24.5); at = lambda b: b * .5
S = lambda b, n, g=.6, r=1., p=0: m.add(at(b), wav(n, 1., r), g, p)


def sneak(a, e, up=0, g=1., bl=1):
    """tiptoe bass, clicks, the machine's beep"""
    for i in range(int(round((e - a) * 2))):
        b = a + i / 2; m.add(at(b), pluck((45, 0, 48, 50, 51, 50, 48, 43)[i % 8] + up or 1, .4, .4), .65 * g if i % 8 != 1 else 0); m.add(at(b), brush(.05), .12 * g, .3)
        if i % 2: m.add(at(b), snap(), .22 * g)
        if bl and i % 2 == 0: t = T(.05); m.add(at(b), np.sin(2 * np.pi * 1320 * t) * (1 - t / .05), .07 * g, -.5)
def buzz(b, d=.55):
    t = T(d); y = np.sign(np.sin(2 * np.pi * 98 * t)) + np.sign(np.sin(2 * np.pi * 104 * t)); y = np.convolve(y, np.ones(9) / 9, "same") * np.minimum(1, (d - t) / .05); m.add(at(b), y / 2, .34); m.add(at(b), boom(.5), .6)


m.add(at(0), brass((57, 60, 64, 69), .5, 4), .5); m.add(at(0), kick(), .7); sneak(0, 7.5)
S(1.2, "ui/bubble_2"); m.add(at(1.2), brass((56, 60, 65), .5, 5), .35)
S(4.9, "ui/bubble_1"); [m.add(at(5.1 + i * .22), meow(.12, 800, 860, 760), .22) for i in range(3)]; m.add(at(5.9), meow(.4, 700, 880, 600, .05), .38); m.add(at(6.5), riser(.45), .3)
buzz(7.5); m.add(at(8.1), meow(.62, 720, 1150, 700, .07, (800, 2100, 1100)), .6); m.add(at(9.5), meow(.62, 760, 1200, 720, .07, (800, 2100, 1100)), .55); sneak(8.5, 11, 3, .6, 0)
sneak(11, 14); S(11.4, "ui/bubble_1"); m.add(at(11.6), meow(.42, 430, 560, 400), .42); m.add(at(13), riser(.45), .3)
buzz(14); tt = T(.25); m.add(at(14), np.sin(2 * np.pi * np.cumsum(300 * 2 ** (tt * 9)) / SR) * (1 - tt / .25), .35); S(14.9, "ui/bubble_2"); m.add(at(15.1), meow(.5, 480, 640, 420, .05), .42); sneak(15, 17.5, 3, .6, 0)
sneak(17.5, 19.9); S(18, "ui/bubble_1"); m.add(at(18.2), meow(.32, 420, 470, 400, 0, (400, 620, 450)), .6)                # with the mouth full
for i in range(7): S(20 + i * .5, "ui/clock_1", .75); m.add(at(20 + i * .5), pluck(45 - i % 2, .3, .5), .3)
for i in range(4): S(20 + i * .9, f"ui/tap_{i % 3 + 1}", .6)
m.add(at(23.5), bell(88, 1.4), .5); m.add(at(23.5), bell(95, 1.4), .3); m.add(at(23.5), brass((60, 64, 67, 72), .3, 6), .45); m.add(at(24.2), brass((65, 69, 72, 77), .7, 4), .45); m.add(at(23.5), kick(), .6)
m.add(at(26), crash(), .35); m.add(at(26), boom(.7), .7); m.add(at(26.1), meow(.7, 760, 1250, 800, .06, (800, 2100, 1100)), .5, -.4); m.add(at(26.2), meow(.7, 560, 980, 620, .06, (800, 2100, 1100)), .5, .4)
for i in range(5): m.add(at(26 + i * .5), brass(((57, 60, 63), (58, 61, 64))[i % 2], .2, 9), .3)
LOVE = [(48, 64, 67, 71), (45, 60, 64, 67), (53, 65, 69, 72), (55, 62, 65, 71)]
for i in range(18): c = LOVE[(i // 4) % 4]; b = 28.5 + i / 4; m.add(at(b), bell(c[1 + (0, 1, 2, 1)[i % 4]] + 12, 1.), .2, (-1) ** i * .3); i % 4 == 0 and m.add(at(b), pluck(c[0], .9, .3), .55)
S(28.8, "ui/bubble_3"); [m.add(at(29.1 + i * .22), vibes(n, .12), .3) for i, n in enumerate((79, 83, 81, 86, 84, 88))]; m.add(at(32.5), riser(.25), .3)
m.add(at(33), boom(), .8)                                                                                                # Bean's secret
for i in range(15): m.add(at(33 + i * .5), pluck([38, 41, 44, 45, 43, 41, 40][i % 7], .5, .4), .7); m.add(at(33 + i * .5), brush(.1), .18, .3); i % 2 and m.add(at(33 + i * .5), snap(), .28)
m.add(at(33.9), brass((50, 53, 57, 60), .8, 3), .6); S(33.3, "cards/whoosh", .6); S(36, "ui/bubble_1"); m.add(at(36.2), meow(.5, 330, 400, 270), .5); S(37.5, "cards/fan_1", .7); m.add(at(38.5), brass((57, 60, 63), .3, 7), .35)
for b, c in ((40.5, (48, 55, 60, 64)), (41.25, (53, 57, 60, 65)), (42, (55, 59, 62, 67)), (42.75, (48, 55, 60, 64, 72))): m.add(at(b), brass(c, .32 if b < 42.5 else .7, 4), .42); m.add(at(b), kick(), .6)
sneak(43.5, 48, 3, .8); [m.add(at(43.5 + i * .5), bell((84, 88, 91, 88, 89, 93, 91, 88, 84)[i], .7), .2, .2) for i in range(9)]; m.add(at(46), meow(.3, 420, 500, 360), .35); m.add(at(48), brass((48, 60, 64, 67), .4, 8), .5); m.add(at(48.1), meow(.35, 800, 1050, 900), .35)
m.room(.12); m.save(sys.argv[1], .25)
