"""Waiting-room bossa for SideEffects.tsx (30 s, 120 BPM); it speeds up when the side effects start. Times in seconds."""
import sys
from synth import *
m = Mix(30.)
S = lambda t, n, g=.6, r=1., p=0: m.add(t, wav(n, 1., r), g, p)
def ring(n, d=1.): y = vibes(n, d); return y * np.minimum(1, (d - T(d)) / .25)
def pad(ms, d): t = T(d); return sum(np.sin(2 * np.pi * hz(n) * t + i) + .4 * np.sin(2 * np.pi * hz(n) * 2.003 * t) for i, n in enumerate(ms)) / len(ms) * np.minimum(1, t / .35) * np.minimum(1, (d - t) / .35)
MAJ = [(48, 64, 67, 71, 74), (45, 60, 64, 67, 71), (50, 60, 65, 69, 72), (43, 59, 65, 69, 74)]; SAD = [(45, 60, 64, 67, 71), (41, 60, 64, 65, 69), (50, 60, 65, 69, 72), (40, 56, 62, 64, 71)]
def bossa(a, e, ch, B=.5, up=0, g=1.):
    t = a; i = 0
    while t < e - .01:
        c = [n + up for n in ch[(i // 8) % 4]]; s = i % 8
        if s == 0: m.add(t, pad(c[1:], min(B * 4, e - t) + .3), .16 * g)
        if s in (0, 3, 4, 7): m.add(t, pluck(c[0] - (0 if s in (0, 3) else 5), B * .9, .3), .5 * g)
        if s in (0, 3, 6): [m.add(t + j * .012, pluck(n, B * .8, .45, .99), .15 * g, .35) for j, n in enumerate(c[1:])]
        m.add(t, brush(.07), .09 * g, -.3)
        if s in (2, 5): m.add(t, noise(.05, 1500, 3200, 90), .2 * g, .3)
        if s in (1, 4, 6): m.add(t, ring(c[(2, 4, 3)[(1, 4, 6).index(s)]] + 12, .9), .13 * g, -.35)
        t += B / 2; i += 1


bossa(0, 4.9, SAD); m.add(.5, ring(76), .2)
for n in (50, 53, 56, 59): m.add(4.9, pluck(n, .5, .4), .2)
S(4.95, "contracts/stamp", 1.1); m.add(4.95, kick(), .7)                                   # ONCE.
m.add(5.5, brass((57, 60, 63), .25, 8), .3); m.add(5.8, brass((56, 59, 62), .5, 4), .3)      # sad trumpet
[m.add(6.5 + i * .07, ring(n, 1.4), .16, -.5 + i * .14) for i, n in enumerate((72, 76, 79, 83, 86, 91))]; bossa(6.5, 18, MAJ)
S(7.3, "cards/fan_1", .7)
for t in (10.05, 10.5, 10.95): S(t, "cards/pick_2", .7)
S(12.5, "cards/whoosh", .5); S(12.9, "cards/flip_1", .9)
S(14.9, "ui/bubble_1", .8); S(16.2, "accents/lose", .5)
B = .25; bossa(18, 24, MAJ, B, 2, .9)                                                        # everything at double speed
for i in range(24): m.add(18 + i * B, kick(.2, 60), .35); i % 2 and m.add(18 + i * B, snap(), .2)
for i in range(6): S(18.5 + i * .8, f"ui/tap_{i % 3 + 1}", .9)
for i, n in enumerate(("tomato", "egg", "beer", "cake", "tomato", "egg", "kiss")): S(18.55 + i * .72, f"throws/hit_{n}", .4)
m.add(23.3, riser(.7), .35)
t = T(.5); m.add(24.5, np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, .15, .5], [700, 1050, 640]) * (1 + .05 * np.sin(2 * np.pi * 9 * t))) / SR) * np.minimum(1, t / .05) * np.minimum(1, (.5 - t) / .2), .22)
for i, n in enumerate((72, 71, 69, 67)): m.add(24 + i * .5, ring(n + 12, .8), .2); m.add(24 + i * .5, pluck(n - 24, .4, .4), .35)
[m.add(26.2 + i * .07, ring(n, 1.4), .16, -.5 + i * .14) for i, n in enumerate((72, 76, 79, 83, 86, 91))]; bossa(26.2, 29.2, MAJ); m.add(29.2, pad((48, 60, 64, 67, 71), .9), .4); m.add(29.2, pluck(36, .8), .5); S(27.4, "chips/toss_1", .5)
m.room(.16); m.save(sys.argv[1], .3)
