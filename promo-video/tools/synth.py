"""Tiny numpy synth shared by the promo soundtracks: plucks, drums, stabs and the game's own WAVs."""
import glob, math, os, wave
import numpy as np
from scipy import signal

SR = 44100
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "sfx")
rng = np.random.default_rng(7)


def hz(m): return 440 * 2 ** ((m - 69) / 12)
def T(d): return np.arange(int(d * SR)) / SR


def pluck(m, d=.6, bright=.5, decay=.996):
    """Karplus-Strong string: upright bass low, pizzicato high."""
    n = int(SR / hz(m)); buf = rng.uniform(-1, 1, n)
    b, a = signal.butter(1, min(.98, .05 + bright * .6)); buf = signal.lfilter(b, a, buf); buf -= buf.mean()
    N = int(d * SR); x = np.zeros(N); x[:n] = buf[:min(n, N)]
    a = np.zeros(n + 2); a[0] = 1; a[n] = -decay * .5; a[n + 1] = -decay * .5
    y = signal.lfilter([1], a, x); y *= np.minimum(1, (N - np.arange(N)) / (.03 * SR))
    return y / (abs(y).max() + 1e-9)


def noise(d, lo, hi, dec):
    x = rng.normal(size=int(d * SR)); s = signal.butter(2, [lo, hi], "band", fs=SR, output="sos")
    y = signal.sosfilt(s, x) * np.exp(-T(d) * dec); return y / (abs(y).max() + 1e-9)


def kick(d=.35, f=52): t = T(d); return np.sin(2 * np.pi * (f * t + 22 * (1 - np.exp(-t * 32)) / 8)) * np.exp(-t * 11)
def snap(): return noise(.16, 1400, 4200, 42) * .9 + np.pad(noise(.05, 2200, 5200, 90), (600, int(.16 * SR) - int(.05 * SR) - 600)) * .6
def brush(d=.16): return noise(d, 3500, 11000, 26)
def crash(d=2.2): return noise(d, 2500, 14000, 2.4)


def brass(ms, d=.35, dec=5.):
    t = T(d); y = 0
    for m in ms:
        for det in (-.06, .05):
            f = hz(m + det); y = y + sum(np.sin(2 * np.pi * f * k * t) / k * np.exp(-t * k * .9) for k in range(1, 9))
    e = np.minimum(1, t / .012) * np.exp(-t * dec) * np.minimum(1, (d - t) / .03); y = y * e
    return y / (abs(y).max() + 1e-9)


def vibes(m, d=1.2): t = T(d); f = hz(m); return (np.sin(2 * np.pi * f * t) + .3 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t * 9)) * np.exp(-t * 3.2) * (1 + .18 * np.sin(2 * np.pi * 5.5 * t)) * .7
def riser(d): t = T(d); x = rng.normal(size=len(t)); s = signal.butter(2, [500, 7000], "band", fs=SR, output="sos"); return signal.sosfilt(s, x) * (t / d) ** 2.5 * .5
def boom(d=1.4): t = T(d); return np.tanh(2.2 * np.sin(2 * np.pi * (38 * t + 9 * (1 - np.exp(-t * 14)))) * np.exp(-t * 3.4))


def wav(name, gain=1., rate=1.):
    p = os.path.join(SFX, name + ".wav")
    w = wave.open(p); x = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(float) / 32768
    if w.getnchannels() == 2: x = x.reshape(-1, 2).mean(1)
    n = int(len(x) * SR / w.getframerate() / rate); x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    return x / (abs(x).max() + 1e-9) * gain


def meow(d=.45, f0=620, f1=900, f2=560, wob=0., mouth=(700, 1900, 800)):
    """harmonics under a formant that opens and shuts: m-e-ow"""
    t = T(d); u = t / d; f = np.interp(u, [0, .3, 1], [f0, f1, f2]) * (1 + wob * np.sin(2 * np.pi * 9 * t)); ph = 2 * np.pi * np.cumsum(f) / SR; F = np.interp(u, [0, .35, 1], mouth); y = 0
    for k in range(1, 15): y = y + np.sin(k * ph) / k ** .6 * (np.exp(-((k * f - F) / 420) ** 2) + .45 * np.exp(-((k * f - 2900) / 600) ** 2) + .1) * (k * f < 15000)
    y = y * np.minimum(1, u / .12) * np.minimum(1, (1 - u) / .3); return y / (abs(y).max() + 1e-9)


def bell(n, d=.7): y = vibes(n, d); return y * np.minimum(1, (d - T(d)) / .25)


class Mix:
    def __init__(s, d): s.b = np.zeros((int((d + 3) * SR), 2)); s.d = d
    def add(s, t, x, g=1., pan=0.):
        i = int(round(t * SR)); x = np.asarray(x) * g; n = min(len(x), len(s.b) - i)
        if i < 0 or n <= 0: return
        s.b[i:i + n, 0] += x[:n] * math.cos((pan + 1) * math.pi / 4) * 1.2; s.b[i:i + n, 1] += x[:n] * math.sin((pan + 1) * math.pi / 4) * 1.2
    def room(s, wet=.12, d=.9):
        ir = rng.normal(size=(int(d * SR), 2)) * np.exp(-T(d) * 7)[:, None]; ir /= np.sqrt((ir ** 2).sum(0))
        w = np.stack([signal.fftconvolve(s.b[:, c], ir[:, c])[:len(s.b)] for c in (0, 1)], 1); s.b += w * wet
    def save(s, path, fade=.5):
        y = s.b[:int(s.d * SR)].copy(); k = int(fade * SR); y[-k:] *= np.linspace(1, 0, k)[:, None]
        y = np.tanh(y / np.percentile(abs(y), 99.7) * .85) * .88
        with wave.open(path, "wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())
