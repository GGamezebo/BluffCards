"""Dark club beat for GameplayReel.tsx: 128.57 BPM (14 frames at 30 fps), 52 beats, same beat numbers as the cuts."""
import sys
from synth import *
B = 14 / 30; m = Mix(52 * B)
at = lambda b: b * B
S = lambda b, n, g=.6, r=1., p=0: m.add(at(b), wav(n), g, p)
fade = lambda y, a=.004: y * np.minimum(1, np.arange(len(y)) / (a * SR)) * np.minimum(1, (len(y) - np.arange(len(y))) / (.02 * SR))


def thump(): t = T(.34); return np.tanh(2.6 * np.sin(2 * np.pi * (48 * t + 7.5 * (1 - np.exp(-t * 38)))) * np.exp(-t * 9))
def sub(n, d, slide=0):                                                                  # dirty gliding 808
    t = T(d); f = hz(n) * 2 ** (slide / 12 * np.clip((t / d - .5) * 3, 0, 1)); y = np.sin(2 * np.pi * np.cumsum(f) / SR)
    return fade(np.tanh(3.2 * y) * np.exp(-t * 1.6)) * .8
def bell(n, d=.3): t = T(d); f = hz(n); y = signal.square(2 * np.pi * f * t) + signal.square(2 * np.pi * f * 1.504 * t); s = signal.butter(2, [500, 6500], "band", fs=SR, output="sos"); return signal.sosfilt(s, y) * np.exp(-t * 13) * .5
def clap(): return np.pad(noise(.2, 900, 7000, 24), (0, 900)) + np.pad(noise(.2, 900, 7000, 60), (900, 0)) * .7
def hat(d=.06): return noise(d, 7000, 15000, 60)


kicks = []
def kickat(b, g=1.): kicks.append(at(b)); m.add(at(b), thump(), g)
roots = [38, 38, 41, 36]; tune = [74, None, 74, 77, None, 74, 72, None, 69, None, 72, 74, None, 77, 79, 77]   # D minor
def groove(a, b, full=True):
    for i in range(int((b - a) * 4)):
        t = a + i / 4; s = i % 16; r = roots[(i // 16) % 4]
        if i % 4 == 0: m.add(at(t), sub(r - 5 if s == 12 else r, B * .95, 12 if s == 12 else 0), .55)
        if s in (6, 14): m.add(at(t), sub(r, B * .45), .42)
        if i % 4 == 2: m.add(at(t), hat(.14), .26, .25)
        m.add(at(t), hat(), .1 + .06 * (i % 2), -.3 + .6 * (i % 2))
        if s in (4, 12): m.add(at(t), clap(), .5)
        n = tune[i % 16]
        if full and n: m.add(at(t), bell(n), .24, .25 * (-1) ** i)
    for i in range(int(b - a)): kickat(a + i)


Dm, A7 = (50, 53, 57, 62, 64), (49, 55, 58, 64)
# 0-8: she claims, we doubt — half-time
for b, c in ((0, Dm), (2, A7), (4, Dm)): m.add(at(b), brass(c, .5), .6, .1); m.add(at(b), boom(), .7)
for b in (0, 1, 2, 3, 4, 5, 6, 7): m.add(at(b + .5), hat(.12), .2); m.add(at(b), sub(38, B * .6), .4)
for b in (1, 3, 5): m.add(at(b), clap(), .35)
for i in range(8): S(4 + i / 2, "ui/clock_1" if i % 2 == 0 else "ui/clock_2", .55)
for i, b in enumerate((.9, 1.35, 1.8)): S(b, f"cards/land_{i + 1}", .8)
S(0, "cards/whoosh", .5); S(2, "cards/whoosh", .6); S(7, "cards/pick_1", .9)
# 8-10: nothing but a heart and the card; 10 = the drop
for b in (8, 8.3, 9, 9.3): m.add(at(b), kick(.4, 44), .7)
m.add(at(8), riser(2 * B), .6); S(9.35, "cards/flip_1", 1.)
m.add(at(10), boom(), 1.1); m.add(at(10), crash(), .4); m.add(at(10), brass((49, 50, 56, 62), .9, 2.5), .55); S(10, "accents/bluff", .7)
groove(10, 17)
S(13, "cards/whoosh", .6); S(13.1, "cards/crash", .6)
for i in range(7): S(13.3 + i * .22, f"cards/deal_{i % 5 + 1}", .45, 1, .4)
S(14.5, "throws/whoosh_1", .6); S(15, "throws/hit_tomato", 1.2)
# 17-19: NOW / YOU / LIE
for b, c in ((17, Dm), (17.5, Dm), (18, A7)): m.add(at(b), brass(c, .3), .62); kickat(b); m.add(at(b), clap(), .4)
m.add(at(18), riser(B), .4)
groove(19, 26, False)
for i, b in enumerate((19, 20, 21)): S(b + .05, f"cards/pick_{i + 1}", .9); m.add(at(b), bell(74 + i * 3, .5), .35)
S(22, "cards/whoosh", .6)
for i, b in enumerate((23.1, 23.35, 23.6)): S(b, f"cards/land_{i + 1}", .8)
S(24, "ui/bubble_1", .8); m.add(at(24), brass(A7, .4), .4); m.add(at(25), riser(B * 2), .55); S(26.35, "cards/flip_2", 1.)
m.add(at(27), boom(), 1.); m.add(at(27), crash(), .4); S(27, "accents/truth", .7)
groove(27, 44)
S(28, "cards/whoosh", .6); S(28.1, "cards/crash", .6)
for i in range(6): S(28.2 + i * .22, f"cards/deal_{i % 5 + 1}", .45)
S(29.5, "ui/bubble_2", .8)
for b, n in zip(range(31, 36), ("tomato", "egg", "beer", "cake", "kiss")): S(b - .1, "throws/whoosh_2", .4); S(b + .2, f"throws/hit_{n}", 1.1)
for i, b in enumerate(range(36, 41)): m.add(at(b), brass(tuple(n + (0, 3, 5, 7, 12)[i] for n in (50, 57, 62)), .25, 9), .45); S(b, "cards/whoosh", .4)
for i in range(12): S(41 + i / 6, f"cards/deal_{i % 5 + 1}", .5, 1, (-1) ** i * .4)
S(43, "cards/crash", .8); m.add(at(42.5), riser(1.5 * B), .6)
m.add(at(44), boom(), 1.1); m.add(at(44), crash(), .4); m.add(at(44), brass((38, 50, 53, 57, 62, 64), 1.8, 1.4), .55); S(44, "cards/fan_1", .7)
groove(44, 51); S(46, "chips/toss_1", .7); S(46.1, "chips/lay_1", .6)
m.add(at(51), brass(Dm, .3, 12), .6); m.add(at(51), boom(.45), .8)
# everything ducks under the kick
y = np.ones(len(m.b)); n = int(.17 * SR)
for k in kicks: i = int(k * SR) + int(.05 * SR); y[i:i + n] = np.minimum(y[i:i + n], np.linspace(.55, 1, n))
m.b *= y[:, None]
m.room(.07, .6); m.save(sys.argv[1], .25)
