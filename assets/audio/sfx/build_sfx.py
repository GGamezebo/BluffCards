"""Build the game sounds of BluffCards as 16-bit WAV: recorded cards and chips, synthesized accents.

  python assets/audio/sfx/build_sfx.py [part ...]      from the project root (a part = a name prefix)

Needs numpy, scipy and ffmpeg (imageio-ffmpeg brings one). Then let Godot import the .wav files.
- cards/, chips/, ui/: recordings of the Kenney «Casino Audio» pack (CC0, `source/kenney_casino/`),
  trimmed to the attack, warmed (less hiss and click, more body), set in one small room.
- accents/: own synthesis, no samples: vibraphone, double bass, brushes, a felt table.
- contracts/: own synthesis: the seal, the bars, the stamp and the chest of «Контракты дня».
- throws/: own synthesis: a thrown thing leaving the hand and landing on a player (one hit per throw).
Everything is baked in because the web build plays samples without bus effects. Files of one family
have one loudness; how loud and how high each use plays lives in the cues
(`src/features/sfx/ui_sfx_cues.tres`, `src/game/scenes/table/table_sfx_cues.tres`).
"""
from __future__ import annotations

import pathlib
import subprocess
import sys
import wave

import numpy as np
from scipy import signal

SR = 44100
HERE = pathlib.Path(__file__).parent
KENNEY = HERE / "source" / "kenney_casino"


# ------------------------------------------------------------------ tools

def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def stereo(x: np.ndarray) -> np.ndarray:
    return x if x.ndim == 2 else np.stack([x, x], axis=1)


def mono(x: np.ndarray) -> np.ndarray:
    return x if x.ndim == 1 else x.mean(axis=1)


def load(name: str) -> np.ndarray:
    """A source recording as float stereo at SR."""
    import imageio_ffmpeg
    raw = subprocess.run(
        [imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-i", str(KENNEY / name), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
        check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype="<f4").reshape(-1, 2).astype(np.float64)


def filt(x: np.ndarray, kind: str, freq, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, freq, btype=kind, fs=SR, output="sos")
    return signal.sosfilt(sos, x, axis=0)


def peak_eq(x: np.ndarray, freq: float, gain_db: float, q: float = 0.8) -> np.ndarray:
    """RBJ peaking filter."""
    a = 10 ** (gain_db / 40)
    w = 2 * np.pi * freq / SR
    alpha = np.sin(w) / (2 * q)
    b = np.array([1 + alpha * a, -2 * np.cos(w), 1 - alpha * a])
    c = np.array([1 + alpha / a, -2 * np.cos(w), 1 - alpha / a])
    return signal.lfilter(b / c[0], c / c[0], x, axis=0)


def shelf(x: np.ndarray, freq: float, gain_db: float, high: bool) -> np.ndarray:
    """RBJ shelf, slope 0.7."""
    a = 10 ** (gain_db / 40)
    w = 2 * np.pi * freq / SR
    cw, sw = np.cos(w), np.sin(w)
    alpha = sw / 2 * np.sqrt((a + 1 / a) * (1 / 0.7 - 1) + 2)
    k = 2 * np.sqrt(a) * alpha
    s = -1 if high else 1
    b = np.array([a * ((a + 1) - s * (a - 1) * cw + k), s * 2 * a * ((a - 1) - s * (a + 1) * cw), a * ((a + 1) - s * (a - 1) * cw - k)])
    c = np.array([(a + 1) + s * (a - 1) * cw + k, -s * 2 * ((a - 1) + s * (a + 1) * cw), (a + 1) + s * (a - 1) * cw - k])
    return signal.lfilter(b / c[0], c / c[0], x, axis=0)


def respeed(x: np.ndarray, speed: float) -> np.ndarray:
    """Tape speed: below 1 = lower and longer."""
    n = int(len(x) / speed)
    at = np.arange(n) * speed
    return np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(2)], axis=1)


def trim(x: np.ndarray, lead_ms: float = 2.0, floor_db: float = -46.0, start_db: float = -30.0) -> np.ndarray:
    """Cut the silence: a sound has to start with its animation. Keeps `lead_ms` before the attack."""
    env = np.abs(mono(x))
    win = max(1, int(0.002 * SR))
    env = np.convolve(env, np.ones(win) / win, mode="same")
    top = env.max()
    loud = np.nonzero(env > top * 10 ** (start_db / 20))[0]
    heard = np.nonzero(env > top * 10 ** (floor_db / 20))[0]
    start = max(0, loud[0] - int(lead_ms * SR / 1000))
    return x[start:heard[-1] + 1]


def fade(x: np.ndarray, head_ms: float = 1.0, tail_ms: float = 12.0) -> np.ndarray:
    x = x.copy()
    h, t = min(len(x) // 2, int(head_ms * SR / 1000)), min(len(x) // 2, int(tail_ms * SR / 1000))
    if h:
        x[:h] *= np.sin(np.linspace(0, np.pi / 2, h))[:, None] ** 2
    if t:
        x[-t:] *= np.cos(np.linspace(0, np.pi / 2, t))[:, None] ** 2
    return x


def soften(x: np.ndarray, ms: float, amount: float) -> np.ndarray:
    """Rounds the attack: turns the first `ms` down by `amount` (0…1), easing back."""
    n = min(len(x), int(ms * SR / 1000))
    x = x.copy()
    x[:n] *= (1 - amount * (1 - np.linspace(0, 1, n)) ** 2)[:, None]
    return x


def room(x: np.ndarray, sec: float, wet: float, dark: float = 3800.0, seed: int = 1) -> np.ndarray:
    """A small wooden room (short `sec`) or a club (long): early taps and a dark, wide tail."""
    n = int(sec * 1.6 * SR)
    t = np.arange(n) / SR
    g = rng(seed)
    ir = g.standard_normal((n, 2)) * np.exp(-6.9 * t / sec)[:, None]
    ir[: int(0.004 * SR)] = 0
    ir = filt(filt(ir, "lowpass", dark), "highpass", 180.0)
    ir /= np.sqrt((ir ** 2).sum(axis=0, keepdims=True))
    for ms, left, right in ((5.3, 0.5, 0.2), (8.9, 0.15, 0.45), (13.7, 0.3, 0.25)):
        ir[int(ms * SR / 1000)] += (left * 0.5, right * 0.5)
    x = np.concatenate([x, np.zeros((n, 2))])
    tail = np.stack([signal.fftconvolve(x[:, c], ir[:, c])[: len(x)] for c in range(2)], axis=1)
    return x + tail * wet


def mix(*parts: tuple[float, np.ndarray, float]) -> np.ndarray:
    """Layers: (start seconds, sound, gain dB)."""
    parts = [(int(at * SR), stereo(s), 10 ** (db / 20)) for at, s, db in parts]
    out = np.zeros((max(at + len(s) for at, s, _ in parts), 2))
    for at, s, gain in parts:
        out[at:at + len(s)] += s * gain
    return out


def loudness(x: np.ndarray) -> float:
    """Loudest 60 ms, weighted roughly as the ear does (K curve), dB."""
    k = shelf(filt(x, "highpass", 60.0), 1800.0, 4.0, True)
    win = int(0.06 * SR)
    power = (k ** 2).sum(axis=1)
    power = np.convolve(np.concatenate([power, np.zeros(win)]), np.ones(win) / win)
    return 10 * np.log10(power.max() + 1e-12)


def finish(x: np.ndarray, loud: float, tail_ms: float = 25.0) -> np.ndarray:
    """One loudness for the family; peaks rounded instead of clipped."""
    x = fade(trim(filt(x, "highpass", 45.0)), tail_ms=tail_ms)
    x = x * 10 ** ((loud - loudness(x)) / 20)
    ceiling = 0.89
    knee = 0.6
    mag = np.abs(x)
    over = mag > knee
    x[over] = np.sign(x[over]) * (knee + (ceiling - knee) * np.tanh((mag[over] - knee) / (ceiling - knee)))
    return x


def write(name: str, x: np.ndarray) -> None:
    path = HERE / f"{name}.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).round().astype("<i2")
    with wave.open(str(path), "wb") as wav:
        wav.setnchannels(2)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes(data.tobytes())
    print(f"{name:28s} {len(x) / SR:5.2f}s  loud {loudness(x):6.1f}  peak {np.abs(x).max():.2f}")


# ------------------------------------------------------------------ instruments

def note(name: str) -> float:
    """«A4» → Hz (sharps as «#»)."""
    semis = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}[name[0]]
    semis += name.count("#")
    return 440.0 * 2 ** ((semis + 12 * (int(name[-1]) - 4)) / 12)


def vibe(name: str, sec: float = 1.4, hard: float = 0.35, seed: int = 0) -> np.ndarray:
    """Vibraphone bar, soft mallet: tuned partials 1 : 4 : 10, a slow motor, a felt knock."""
    f = note(name)
    n = int(sec * SR)
    t = np.arange(n) / SR
    g = rng(1000 + seed + int(f))
    ring = 0.95 * (440.0 / f) ** 0.35
    out = np.zeros((n, 2))
    for ratio, amp, tau in ((1.0, 1.0, ring), (3.98, 0.22 * hard * 2, ring * 0.22), (9.9, 0.07 * hard * 2, ring * 0.07)):
        if f * ratio > 15000:
            continue
        for c, cents in enumerate((-1.2, 1.2)):
            out[:, c] += amp * np.sin(2 * np.pi * f * ratio * 2 ** (cents / 1200) * t) * np.exp(-t / tau)
    motor = 1 + 0.12 * np.stack([np.sin(2 * np.pi * 4.6 * t), np.sin(2 * np.pi * 4.6 * t + 1.1)], axis=1)
    out *= motor
    # The mallet gives way: no hard edge at the start.
    out *= np.minimum(1, t / 0.004)[:, None] ** 0.7
    knock = filt(g.standard_normal(n), "bandpass", (250.0, 1100.0)) * np.exp(-t / 0.007)
    out += 0.16 * stereo(knock)
    return fade(out, 0.0, sec * 400)


def bass(name: str, sec: float = 0.9, slide: float = 0.0, seed: int = 0) -> np.ndarray:
    """Plucked double bass; `slide` semitones reached over the note."""
    f = note(name)
    n = int(sec * SR)
    t = np.arange(n) / SR
    bend = 2 ** ((slide * np.clip((t - 0.08) / (sec * 0.6), 0, 1) ** 1.5 + 0.25 * np.exp(-t / 0.02)) / 12)
    phase = 2 * np.pi * np.cumsum(f * bend) / SR
    out = np.zeros(n)
    for k in range(1, 13):
        out += np.sin(k * phase + 0.3 * k) / k ** 1.25 * np.exp(-t * (1.6 + 1.5 * k)) * np.sin(np.pi * k * 0.27)
    g = rng(50 + seed)
    finger = filt(g.standard_normal(n), "bandpass", (180.0, 900.0)) * np.exp(-t / 0.012)
    body = np.sin(2 * np.pi * 98 * t) * np.exp(-t / 0.05)
    out = out + 0.18 * finger + 0.15 * body
    # The small speaker of a phone has no 73 Hz: light saturation adds harmonics the ear completes.
    out = np.tanh(1.6 * out / np.abs(out).max())
    out *= np.minimum(1, t / 0.003)
    return fade(stereo(out), 0.0, sec * 350)


def brush(sec: float, strokes: float, swell: tuple[float, float], seed: int = 0) -> np.ndarray:
    """Brushes rolling on a snare: `strokes` per second, loudness from → to."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    g = rng(200 + seed)
    env = np.full(n, 0.18)
    at, i = 0.0, 0
    while at < sec:
        k = int(at * SR)
        m = min(n - k, int(0.12 * SR))
        u = np.arange(m) / SR
        env[k:k + m] += (0.75 + 0.35 * g.random()) * np.minimum(1, u / 0.006) * np.exp(-u / 0.03)
        at += (1 / strokes) * (1 + 0.12 * (g.random() - 0.5))
        i += 1
    hiss = g.standard_normal((n, 2)) * 0.8 + g.standard_normal((n, 1)) * 0.6
    hiss = filt(filt(hiss, "highpass", 500.0), "lowpass", 5200.0)
    skin = filt(g.standard_normal(n), "bandpass", (160.0, 320.0), 1)
    out = (hiss * 0.5 + stereo(skin) * 0.9) * env[:, None]
    return out * np.linspace(swell[0], swell[1], n)[:, None] ** 1.6


def cymbal(sec: float, swell: float, seed: int = 0) -> np.ndarray:
    """A small ride, mallets: swells for `swell` seconds, then rings away. Dark, never a splash."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    g = rng(300 + seed)
    out = np.zeros((n, 2))
    for _ in range(70):
        f = 900 * 2 ** (g.random() * 3.0)
        tau = 0.9 * (900 / f) ** 0.5
        for c in range(2):
            out[:, c] += np.sin(2 * np.pi * f * (1 + 0.0006 * g.standard_normal()) * t + g.random() * 6.28) * np.exp(-np.maximum(0, t - swell) / tau) * (900 / f) ** 0.4
    out /= np.abs(out).max()
    rise = np.clip(t / max(swell, 0.002), 0, 1) ** 2
    return fade(filt(out * rise[:, None], "lowpass", 6500.0), 0.0, sec * 400)


def thump(low: float = 62.0, high: float = 150.0, tau: float = 0.075, sec: float = 0.35) -> np.ndarray:
    """A fist on a felt-covered table: a falling low tone, wood under it."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    f = low + (high - low) * np.exp(-t / 0.018)
    out = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / tau)
    g = rng(400)
    felt = filt(g.standard_normal(n), "lowpass", 700.0) * np.exp(-t / 0.014)
    wood = (np.sin(2 * np.pi * 212 * t) + 0.5 * np.sin(2 * np.pi * 391 * t)) * np.exp(-t / 0.028)
    out = out + 1.1 * felt + 0.28 * wood
    return stereo(out * np.minimum(1, t / 0.0015))


# ------------------------------------------------------------------ accents

CLUB = dict(sec=0.9, wet=0.30, dark=4200.0, seed=7)
LOUD_ACCENT = -11.0


def roll(names: str, gap: float, sec: float = 1.6, start: float = 0.0, db: float = 0.0, hard: float = 0.35) -> list:
    """Notes one after another on the vibraphone, all left ringing."""
    return [(start + i * gap, vibe(n, sec, hard, seed=i), db) for i, n in enumerate(names.split())]


def accents() -> dict:
    club = lambda x: room(x, **CLUB)
    out = {}
    # Two soft notes up: «your move». Heard most often, so it is the shortest and the mildest.
    out["accents/my_turn"] = lambda: finish(club(mix(*roll("A4 D5", 0.14, 0.52, hard=0.085), (0.14, vibe("D4", 0.48, 0.08), -5))), LOUD_ACCENT - 2)
    # The checker hears the result. Damp the bars so the next action has room.
    def soft(*parts):
        return finish(room(mix(*parts), sec=0.32, wet=0.15, dark=3100.0, seed=7), LOUD_ACCENT, 75.0)

    # Miss: falling minor third, then a low plucked answer.
    out["accents/truth"] = lambda: soft((0, vibe("F4", 0.28, 0.12), -1),
        (0.155, vibe("D4", 0.46, 0.11), 0), (0.155, bass("D3", 0.39, slide=-0.55), -6))
    # Caught: three ascending notes over a softly struck major third.
    out["accents/bluff"] = lambda: soft(*roll("D4 F#4 A4", 0.094, 0.42, hard=0.19),
        (0.188, vibe("D5", 0.58, 0.13), -3))
    # Four short steps down, each timed to a card. A muted minor chord under the minus.
    for i, name in enumerate(("A4", "F4", "D4", "A3")):
        out[f"accents/four_{i + 1}"] = lambda name=name, i=i: soft((0, vibe(name, 0.24, 0.065, i), 0))
    out["accents/four_news"] = lambda: soft((0.04, bass("D3", 0.58, slide=-0.35), -2),
        (0.05, vibe("D4", 0.56, 0.12), -3), (0.075, vibe("F4", 0.44, 0.09), -6))
    # A short brushed handoff with two muted taps, not another verdict.
    out["accents/transfer"] = lambda: soft((0, thump(190, 295, 0.028, 0.13), -3),
        (0.095, thump(217, 320, 0.032, 0.15), -2), (0, brush(0.21, 10, (0.32, 0.42)), -12))
    # The last cards: a heartbeat on the three beats of the packet's alarm, brushes stirring under it,
    # and a bass note that leaves the question open.
    out["accents/last_cards"] = lambda: finish(club(mix(
        *[(0.26 * i, thump(54.0, 96.0, 0.07, 0.3), -5 + 1.5 * i) for i in range(3)],
        *[(0.26 * i + 0.11, thump(50.0, 80.0, 0.05, 0.25), -11 + 1.5 * i) for i in range(3)],
        (0, filt(brush(0.78, 7.7, (0.15, 0.8)), "lowpass", 3800.0), -9),
        (0.78, bass("A1", 0.9), 1), (0.78, vibe("A3", 1.1, 0.3), -8), (0.78, vibe("D#4", 1.1, 0.3), -10))), LOUD_ACCENT)
    # Out of cards: one sustained cadence, distinct from the checker's quick run.
    out["accents/player_out"] = lambda: soft((0, bass("A2", 0.4), -5),
        (0, vibe("A4", 0.42, 0.13), -2), (0.24, vibe("F#4", 0.60, 0.11), -3),
        (0.24, vibe("D5", 0.71, 0.12), -3), (0.24, bass("D3", 0.54), -6))
    # A bonus for a good move: two small bells high above the verdict's notes, for one pair of ears.
    out["accents/award"] = lambda: finish(club(mix((0, vibe("A5", 0.7, 0.16), -2), (0.085, vibe("D6", 1.0, 0.14), 0),
        (0.085, vibe("F#6", 0.8, 0.08), -9))), LOUD_ACCENT - 3, 120)
    # Experience of the game: a light run while the bar fills. Only D, E and A, so it sits both on the
    # winning major and on the losing minor chord.
    out["accents/xp_fill"] = lambda: finish(club(mix(*roll("A4 D5 E5 A5 D6 E6", 0.115, 0.7, 0.0, -3, 0.12))), LOUD_ACCENT - 4, 160)
    # The bar is full, a new level: an open chord with a soft low note. The big feast has a sound of its own.
    out["accents/level_up"] = lambda: finish(club(mix((0, bass("D3", 0.8), -5), (0, thump(90, 190, 0.04, 0.2), -9),
        *roll("D5 A5 D6 E6 A6", 0.045, 1.3, 0.0, -3, 0.2), (0.02, cymbal(1.0, 0.03, 5), -24))), LOUD_ACCENT - 1, 200)
    # End of the table.
    out["accents/win"] = lambda: finish(club(mix(
        (0.00, bass("E2", 0.5), -3), *roll("G4 B4 D5 F#5", 0.03, 0.7, 0.0, -7), (0.15, brush(0.16, 12, (0.9, 0.9), 1), -14),
        (0.42, bass("A2", 0.5), -3), *roll("G4 C#5 E5 F#5", 0.03, 0.7, 0.42, -7), (0.57, brush(0.16, 12, (0.9, 0.9), 2), -14),
        (0.84, bass("D2", 1.3), -1), (0.84, cymbal(2.0, 0.02), -20), *roll("F#4 A4 C#5 E5 A5 D6", 0.06, 2.2, 0.84, -6, 0.45))), LOUD_ACCENT + 1, 250)
    out["accents/lose"] = lambda: finish(club(mix(
        (0.00, bass("A2", 0.6), -4), *roll("C5 A4 F4", 0.15, 1.2, 0.0, -4, 0.25),
        (0.52, bass("D2", 1.5, slide=-0.6), -1), *roll("D4 F4 A4 C#5", 0.05, 1.9, 0.52, -7, 0.25))), LOUD_ACCENT, 250)
    return out


def percussion() -> dict:
    """Small sounds of the table itself."""
    small = dict(sec=0.16, wet=0.16, dark=2600.0, seed=3)

    def clock(i: int) -> np.ndarray:
        n = int(0.09 * SR)
        t = np.arange(n) / SR
        f = 640 * (1.0, 0.94, 1.05)[i]
        wood = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.013) + 0.35 * np.sin(2 * np.pi * f * 2.42 * t) * np.exp(-t / 0.006)
        felt = filt(rng(500 + i).standard_normal(n), "bandpass", (300.0, 1600.0)) * np.exp(-t / 0.004)
        return room(stereo((wood + 0.35 * felt) * np.minimum(1, t / 0.0012)), **small)

    def tap(i: int) -> np.ndarray:
        """A fingertip on a felt-covered table: the plain button."""
        n = int(0.11 * SR)
        t = np.arange(n) / SR
        f = (147, 165, 146)[i]
        body = np.sin(2 * np.pi * (f + 60 * np.exp(-t / 0.008)) * t) * np.exp(-t / 0.020)
        wood = np.sin(2 * np.pi * f * 2.83 * t) * np.exp(-t / 0.011)
        skin = filt(rng(600 + i).standard_normal(n), "bandpass", (350.0, 2200.0), 1) * np.exp(-t / 0.0045)
        return room(stereo((body + 0.18 * wood + 0.21 * skin) * np.minimum(1, t / 0.003)), **small)

    def bubble(i: int) -> np.ndarray:
        """A cork leaving a bottle: somebody reacts."""
        n = int(0.16 * SR)
        t = np.arange(n) / SR
        f = (330, 365, 300)[i] * (1 + 0.95 * np.clip(t / 0.05, 0, 1) ** 0.8)
        pop = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.030) * np.minimum(1, t / 0.004)
        return room(stereo(pop), **small)

    out = {}
    for i in range(3):
        out[f"ui/clock_{i + 1}"] = lambda i=i: finish(clock(i), -15)
        out[f"ui/tap_{i + 1}"] = lambda i=i: finish(tap(i), -15)
        out[f"ui/bubble_{i + 1}"] = lambda i=i: finish(bubble(i), -15)
    return out


# ------------------------------------------------------------------ recorded cards and chips

LOUD_CARD = -15.5
LOUD_CHIP = -18.0
FELT = dict(sec=0.20, wet=0.16, dark=2800.0, seed=5)


def cut(name: str, start: float = 0.0, end: float = 9.0, speed: float = 1.0, low: float = 70.0, high: float = 9000.0,
        body: float = 0.0, hiss: float = 0.0) -> np.ndarray:
    """A piece of a recording (source seconds), warmed: band `low`…`high`, `body` dB around 260 Hz,
    `hiss` dB above 4.5 kHz."""
    x = load(name + ".ogg")[int(start * SR):int(end * SR)]
    x = filt(filt(respeed(x, speed), "highpass", low), "lowpass", high)
    if body:
        x = peak_eq(x, 260.0, body)
    if hiss:
        x = shelf(x, 4500.0, hiss, True)
    return x


def arc(x: np.ndarray, attack: float, hold: float, release: float) -> np.ndarray:
    """Shapes a steady rustle into one stroke (seconds)."""
    n = min(len(x), int((attack + hold + release) * SR))
    t = np.arange(n) / SR
    env = np.clip(t / attack, 0, 1) ** 0.8 * np.clip((attack + hold + release - t) / release, 0, 1) ** 1.6
    return x[:n] * env[:, None]


def level(x: np.ndarray, db: float = 0.0) -> np.ndarray:
    """A layer at a known loudness, so a mix of layers is set by ear-like dB, not by file."""
    return x * 10 ** ((db - loudness(x)) / 20)


def cards() -> dict:
    out = {}

    def add(name: str, make, loud: float = LOUD_CARD, tail_ms: float = 25.0, wet: bool = True) -> None:
        out["cards/" + name] = lambda: finish(room(make(), **FELT) if wet else make(), loud, tail_ms)

    # A finger lifts a card: crisp and light, the snap comes at once (no wait for the swish before it).
    for i, (name, at, end, speed) in enumerate((("card-slide-1", 0.150, 0.36, 1.12), ("card-slide-3", 0.075, 0.30, 1.06),
            ("card-slide-5", 0.112, 0.36, 1.10), ("card-slide-8", 0.255, 0.46, 1.08), ("card-place-4", 0.318, 0.52, 1.10))):
        add(f"pick_{i + 1}", lambda n=name, a=at, e=end, s=speed: cut(n, a, e, s, 130.0, 9500.0, 1.0, 1.0))
    # …and puts it back: the same paper, slower and darker.
    for i, (name, at, end, speed) in enumerate((("card-place-1", 0.140, 0.40, 0.92), ("card-slide-2", 0.055, 0.30, 0.95),
            ("card-place-2", 0.185, 0.40, 0.88))):
        add(f"drop_{i + 1}", lambda n=name, a=at, e=end, s=speed: cut(n, a, e, s, 90.0, 5200.0, 2.0, -3.0))
    # A card lands on the felt: the body of a table under the paper.
    for i, (name, at, end, speed) in enumerate((("card-slide-1", 0.120, 0.42, 0.92), ("card-slide-2", 0.050, 0.32, 0.96),
            ("card-slide-3", 0.065, 0.32, 0.92), ("card-slide-5", 0.095, 0.38, 0.94), ("card-slide-6", 0.140, 0.40, 0.92),
            ("card-slide-8", 0.230, 0.50, 0.95), ("card-place-1", 0.140, 0.42, 1.0))):
        add(f"land_{i + 1}", lambda n=name, a=at, e=end, s=speed: cut(n, a, e, s, 60.0, 7200.0, 2.0, -2.0))
    # A card leaves: one stroke of paper over paper, no click.
    for i, (name, at, speed, high) in enumerate((("cards-pack-take-out-1", 0.10, 0.92, 6200.0), ("cards-pack-take-out-2", 0.09, 0.96, 6000.0),
            ("cards-pack-take-out-1", 0.23, 0.88, 5800.0), ("cards-pack-take-out-2", 0.27, 0.90, 6200.0),
            ("card-shove-1", 0.165, 0.92, 6400.0), ("cards-pack-take-out-2", 0.18, 1.02, 5600.0))):
        add(f"slide_{i + 1}", lambda n=name, a=at, s=speed, h=high: arc(cut(n, a, a + 0.30, s, 260.0, h, 1.5, -2.0), 0.022, 0.03, 0.13), wet=False)
    # A card dealt off the deck: the same paper in one short flick, so a deal ticks along and never
    # runs together into a hiss.
    for i, (name, at, speed, snap) in enumerate((("cards-pack-take-out-1", 0.12, 1.00, 0.150), ("cards-pack-take-out-2", 0.10, 1.05, 0.155),
            ("cards-pack-take-out-1", 0.25, 0.95, 0.160), ("cards-pack-take-out-2", 0.28, 1.00, 0.152), ("card-shove-1", 0.17, 1.00, 0.158))):
        add(f"deal_{i + 1}", lambda n=name, a=at, s=speed, c=snap: mix(
            (0.0, level(arc(cut(n, a, a + 0.12, s, 320.0, 5200.0, 2.0, -3.0), 0.006, 0.006, 0.055)), 0),
            (0.004, level(cut("card-slide-1", c, c + 0.07, 1.25, 200.0, 4500.0)), -5)), wet=False)
    # The old packet is tucked into the pile: felt and paper, hardly any snap.
    for i, (name, at, end) in enumerate((("card-place-1", 0.140, 0.40), ("card-slide-2", 0.050, 0.30), ("card-slide-5", 0.095, 0.36))):
        add(f"tuck_{i + 1}", lambda n=name, a=at, e=end: soften(cut(n, a, e, 0.82, 60.0, 2600.0, 2.0), 10, 0.5))
    # The pointer brushes over a card that can be opened.
    for i, at in enumerate((0.12, 0.22, 0.31)):
        add(f"brush_{i + 1}", lambda a=at: arc(cut("cards-pack-take-out-2", a, a + 0.14, 1.12, 500.0, 5500.0), 0.012, 0.008, 0.05), wet=False)
    # The opened card turns over: the paper bends, then lies down with a snap.
    for i, (swish, snap, at, end) in enumerate((("cards-pack-take-out-1", "card-place-3", 0.448, 0.66), ("cards-pack-take-out-2", "card-slide-7", 0.318, 0.56))):
        add(f"flip_{i + 1}", lambda w=swish, n=snap, a=at, e=end: mix(
            (0.0, level(arc(cut(w, 0.08, 0.40, 0.62, 220.0, 5000.0, 1.5, -2.0), 0.16, 0.04, 0.16), -8), 0),
            (0.27, level(cut(n, a, e, 0.9, 80.0, 7600.0, 2.5, -1.0)), 0)))
    # Cards run together: the hand closes up, a four folds.
    add("fan_1", lambda: cut("card-fan-1", 0.13, 0.66, 1.12, 120.0, 7000.0, 1.5, -2.0))
    add("fan_2", lambda: cut("card-fan-2", 0.62, 1.12, 1.10, 120.0, 7000.0, 1.5, -2.0))
    # Shuffle before a deal (as long as the deck's own animation).
    add("shuffle_1", lambda: cut("card-shuffle", 0.46, 1.36, 1.04, 110.0, 8000.0, 2.5, -3.5), LOUD_CARD, 60.0)
    add("shuffle_2", lambda: cut("card-shuffle", 1.34, 2.24, 1.04, 110.0, 8000.0, 2.5, -3.5), LOUD_CARD, 60.0)

    def sweep() -> np.ndarray:
        """A big pile is raked in."""
        layers = [(0.0, level(arc(cut("cards-pack-take-out-1", 0.05, 0.45, 0.55, 160.0, 4200.0, 2.0, -3.0), 0.10, 0.22, 0.35), -3), 0),
            (0.16, level(arc(cut("cards-pack-take-out-2", 0.08, 0.60, 0.65, 160.0, 4600.0, 2.0, -3.0), 0.12, 0.25, 0.35), -4), 0),
            (0.10, level(cut("card-fan-2", 0.45, 1.12, 0.92, 100.0, 5500.0, 2.0, -3.0), -2), 0)]
        return mix(*layers)

    def crash() -> np.ndarray:
        """…and drops on its new owner: a fist of cards and the table under it."""
        g = rng(21)
        layers = [(0.0, level(thump(58.0, 130.0, 0.09, 0.4), -1), 0)]
        for i in range(9):
            name, at = (("card-slide-1", 0.145), ("card-slide-2", 0.055), ("card-place-1", 0.145), ("card-slide-5", 0.105))[i % 4]
            layers.append((0.16 * g.random() ** 1.5, level(cut(name, at, at + 0.22, 0.75 + 0.3 * g.random(), 70.0, 5200.0, 2.0, -2.0), -5 - 5 * g.random()), 0))
        return mix(*layers)

    add("sweep", sweep, LOUD_CARD, 80.0)
    add("crash", crash, LOUD_CARD + 2, 60.0)
    # The four flies off.
    add("whoosh", lambda: arc(cut("cards-pack-take-out-2", 0.05, 0.60, 0.80, 300.0, 4200.0, 1.0, -3.0), 0.20, 0.06, 0.34), LOUD_CARD, 60.0, False)
    # A window slides in / out: one soft sheet.
    add("sheet_in", lambda: mix((0, level(arc(cut("cards-pack-take-out-2", 0.06, 0.60, 0.82, 200.0, 4600.0, 1.5, -3.0), 0.07, 0.10, 0.22)), 0),
        (0.20, level(cut("card-place-1", 0.140, 0.40, 0.85, 70.0, 3000.0, 2.0)), -7)), LOUD_CARD, 40.0)
    add("sheet_out", lambda: arc(cut("cards-pack-take-out-1", 0.08, 0.42, 0.95, 250.0, 5000.0, 1.0, -3.0), 0.04, 0.03, 0.17), LOUD_CARD, 40.0)
    return out


def chips() -> dict:
    """The recordings ring at 6-8 kHz (plastic). Slowed down and darkened they become clay."""
    out = {}

    def clay(name: str, speed: float = 0.74, start: float = 0.0, end: float = 9.0, high: float = 5600.0) -> np.ndarray:
        x = cut(name, start, end, speed, 110.0, high, 5.0, -5.0)
        return trim(peak_eq(x, 1150.0, 4.0, 1.0))

    def add(name: str, make, loud: float = LOUD_CHIP, tail_ms: float = 40.0) -> None:
        out["chips/" + name] = lambda: finish(room(make(), **FELT), loud, tail_ms)

    for i, (name, speed) in enumerate((("chips-collide-1", 0.74), ("chips-collide-2", 0.70), ("chips-collide-4", 0.76), ("chips-stack-4", 0.74))):
        add(f"clack_{i + 1}", lambda n=name, s=speed: clay(n, s))
    # One chip laid on the felt.
    add("lay_1", lambda: cut("chip-lay-3", 0.06, 0.27, 0.95, 90.0, 5000.0, 1.0))
    add("lay_2", lambda: mix((0, level(cut("chip-lay-3", 0.06, 0.2, 0.85, 90.0, 4000.0)), 0), (0.035, level(clay("chip-lay-1", 0.68)), -8)))
    add("lay_3", lambda: mix((0, level(cut("chip-lay-3", 0.06, 0.2, 1.04, 90.0, 4500.0)), 0), (0.028, level(clay("chips-collide-3", 0.66)), -9)))
    # A chip tossed in: it leaves the fingers.
    add("toss_1", lambda: clay("chips-handle-3", 0.78))
    add("toss_2", lambda: clay("chips-handle-4", 0.80, 0.05, 0.2))
    # A few chips stacked.
    for i, (name, speed) in enumerate((("chips-stack-1", 0.74), ("chips-stack-3", 0.76), ("chips-stack-6", 0.72))):
        add(f"stack_{i + 1}", lambda n=name, s=speed: clay(n, s))
    # The smallest tick: tabs, switches, rank chips.
    for i, (name, speed) in enumerate((("chip-lay-1", 0.80), ("chips-stack-2", 0.78), ("chips-collide-3", 0.80))):
        add(f"tick_{i + 1}", lambda n=name, s=speed: soften(clay(n, s, high=4200.0), 4, 0.4), LOUD_CHIP, 20.0)

    def pour() -> np.ndarray:
        """Winnings: chips run onto the stack, faster and higher, and settle."""
        g = rng(31)
        names = ("chips-collide-1", "chips-stack-1", "chips-collide-2", "chips-stack-5", "chips-collide-4", "chips-stack-4")
        layers, at = [], 0.0
        for i in range(15):
            layers.append((at, level(clay(names[i % 6], 0.62 + 0.016 * i + 0.03 * g.random())), -7 + 5 * np.sin(np.pi * (i + 1) / 16)))
            at += 0.125 - 0.0055 * i + 0.02 * g.random()
        layers.append((at + 0.06, level(clay("chips-stack-3", 0.70)), 0))
        return mix(*layers)

    add("pour", pour, LOUD_CHIP, 120.0)
    return out


# ------------------------------------------------------------------ throws (table reactions)

LOUD_THROW = -17.0


def throws() -> dict:
    """A thrown thing: air past it on the way, then the hit of each throw (ids: tomato, rose, egg,
    beer, kiss, cake). Soft and short: a joke between players, never louder than the cards."""
    soft = dict(sec=0.18, wet=0.14, dark=3000.0, seed=9)

    def env(t: np.ndarray, attack: float, tau: float) -> np.ndarray:
        return np.minimum(1, t / attack) * np.exp(-t / tau)

    def whoosh(i: int) -> np.ndarray:
        n = int(0.34 * SR)
        t = np.arange(n) / SR
        air = rng(700 + i).standard_normal(n)
        lo, hi = (700.0, 2600.0) if i == 0 else (600.0, 2300.0)
        air = filt(air, "bandpass", (lo, hi), 2)
        swell = np.sin(np.pi * np.clip(t / 0.30, 0, 1)) ** 1.6
        return room(stereo(air * swell), **soft)

    def splat(seed: int, low: float, high: float, tau: float, thump_hz: float) -> np.ndarray:
        n = int(0.32 * SR)
        t = np.arange(n) / SR
        wet = filt(rng(seed).standard_normal(n), "bandpass", (low, high), 2) * env(t, 0.002, tau)
        drops = np.zeros(n)
        r = rng(seed + 1)
        for _ in range(7):
            at = int(r.uniform(0.02, 0.16) * SR)
            k = int(0.025 * SR)
            tt = np.arange(k) / SR
            f = r.uniform(900, 1800)
            drops[at:at + k] += 0.25 * np.sin(2 * np.pi * f * (1 + 0.8 * tt / 0.025) * tt)[: n - at] * np.exp(-tt / 0.006)[: n - at]
        body = np.sin(2 * np.pi * (thump_hz + 50 * np.exp(-t / 0.01)) * t) * env(t, 0.001, 0.03)
        return wet + drops + 0.7 * body

    def tomato() -> np.ndarray:
        return room(stereo(splat(710, 250.0, 2400.0, 0.045, 110.0)), **soft)

    def rose() -> np.ndarray:
        n = int(0.4 * SR)
        t = np.arange(n) / SR
        rustle = filt(rng(720).standard_normal(n), "bandpass", (1800.0, 6000.0), 1) * env(t, 0.01, 0.09) * 0.5
        return mix((0.0, room(stereo(rustle), **soft), 0.0), (0.0, vibe("A5", 0.6, 0.2, 3), -6.0))

    def egg() -> np.ndarray:
        n = int(0.32 * SR)
        t = np.arange(n) / SR
        crack = filt(rng(730).standard_normal(n), "bandpass", (2500.0, 7000.0), 2) * env(t, 0.0005, 0.006)
        crack2 = np.roll(crack, int(0.012 * SR)) * 0.6
        return room(stereo(crack + crack2 + 0.7 * np.roll(splat(731, 300.0, 2000.0, 0.035, 120.0), int(0.02 * SR))), **soft)

    def beer() -> np.ndarray:
        n = int(0.5 * SR)
        t = np.arange(n) / SR
        # A toast: the mug rings briefly over the foam.
        clink = sum(a * np.sin(2 * np.pi * f * t) * env(t, 0.002, tau)
                    for f, a, tau in [(880, 0.65, 0.12), (1768, 0.32, 0.08), (2980, 0.14, 0.045)])
        fizz = filt(rng(741).standard_normal(n), "highpass", 5000.0, 2) * env(t, 0.03, 0.18) * 0.25
        return room(stereo(clink + 0.3 * fizz), **soft)

    def kiss() -> np.ndarray:
        n = int(0.2 * SR)
        t = np.arange(n) / SR
        f = 700 * (1 + 1.2 * np.clip(t / 0.03, 0, 1))
        pop = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(t, 0.003, 0.025)
        lips = filt(rng(750).standard_normal(n), "bandpass", (1200.0, 4000.0), 1) * env(t, 0.001, 0.008) * 0.5
        return room(stereo(pop + lips), **soft)

    def cake() -> np.ndarray:
        """Cream lands wide and soft, the tin gives a small tap, the cherry plops after it."""
        n = int(0.5 * SR)
        t = np.arange(n) / SR
        fluff = filt(rng(760).standard_normal(n), "bandpass", (180.0, 1500.0), 2) * env(t, 0.004, 0.075) * 1.2
        smack = filt(rng(761).standard_normal(n), "bandpass", (900.0, 3800.0), 2) * env(t, 0.001, 0.02) * 0.6
        body = np.sin(2 * np.pi * (88 + 60 * np.exp(-t / 0.014)) * t) * env(t, 0.001, 0.055)
        tin = sum(a * np.sin(2 * np.pi * f * t) * env(t, 0.001, d) for f, a, d in ((1240.0, .16, .05), (2070.0, .1, .035), (3310.0, .05, .025)))
        tt = np.clip(t - 0.17, 0, None)
        plop = np.sin(2 * np.pi * (420 * tt + 2600 * tt ** 2)) * env(tt, 0.004, 0.02) * (t > 0.17) * 0.55
        return room(stereo(fluff + smack + 0.9 * body + np.roll(tin, int(0.012 * SR)) + plop), **soft)

    out = {}
    for i in range(2):
        out[f"throws/whoosh_{i + 1}"] = lambda i=i: finish(whoosh(i), LOUD_THROW - 3, 60.0)
    for name, make in [("tomato", tomato), ("rose", rose), ("egg", egg), ("beer", beer), ("kiss", kiss), ("cake", cake)]:
        out[f"throws/hit_{name}"] = lambda m=make: finish(m(), LOUD_THROW, 60.0)
    return out


# ------------------------------------------------------------------ contracts of the day

LOUD_CONTRACT = -13.0


def contracts() -> dict:
    """«Контракты дня»: a wax seal, a bar that fills, a stamp, a chest. Own synthesis over the club's room."""
    club = lambda x: room(x, **CLUB)
    small = lambda x: room(x, sec=0.32, wet=0.16, dark=3300.0, seed=7)

    def snap(seed: int, freq: float, tau: float, sec: float = 0.16) -> np.ndarray:
        n = int(sec * SR)
        t = np.arange(n) / SR
        g = rng(800 + seed)
        dry = filt(g.standard_normal(n), "bandpass", (freq * 0.6, freq * 1.8)) * np.exp(-t / tau)
        return stereo(dry + 0.5 * np.sin(2 * np.pi * freq * 0.5 * t) * np.exp(-t / (tau * 2)))

    def paper(sec: float, seed: int) -> np.ndarray:
        n = int(sec * SR)
        t = np.arange(n) / SR
        g = rng(820 + seed)
        crackle = np.convolve(np.abs(g.standard_normal(n)) ** 6, np.ones(90) / 90, mode="same")
        x = filt(g.standard_normal(n), "bandpass", (1400.0, 5200.0)) * (0.25 + crackle / crackle.max())
        return stereo(x * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 0.8)

    def latch(seed: int) -> np.ndarray:
        n = int(0.3 * SR)
        t = np.arange(n) / SR
        g = rng(840 + seed)
        out = filt(g.standard_normal(n), "bandpass", (900.0, 3600.0)) * np.exp(-t / 0.006)
        for f, amp, tau in ((410.0, 0.8, 0.03), (1130.0, 0.5, 0.045), (1890.0, 0.3, 0.05), (2710.0, 0.16, 0.04)):
            out += amp * np.sin(2 * np.pi * f * t) * np.exp(-t / tau)
        return stereo(out)

    def lid() -> np.ndarray:
        """A heavy wooden lid on brass hinges: a slow low creak, no squeal."""
        n = int(0.42 * SR)
        t = np.arange(n) / SR
        g = rng(860)
        rate = 34 + 40 * np.clip(t / 0.42, 0, 1)
        grain = np.maximum(0, np.sin(2 * np.pi * np.cumsum(rate) / SR)) ** 9
        wood = filt(g.standard_normal(n), "bandpass", (240.0, 900.0)) + 0.5 * np.sin(2 * np.pi * 310 * t)
        return stereo(wood * grain * np.sin(np.pi * t / 0.42))

    out = {}
    # The seal cracks, the paper gives way, one warm note under it.
    out["contracts/seal"] = lambda: finish(small(mix((0, snap(1, 950.0, 0.012), 0), (0.028, snap(2, 1500.0, 0.007), -5),
        (0, thump(90, 180, 0.03, 0.16), -6), (0.09, paper(0.42, 1), -12), (0.12, vibe("D5", 0.8, 0.1), -9), (0.2, vibe("A5", 0.9, 0.08), -12))), LOUD_CONTRACT, 90)
    # The stamp of a done contract: felt, ink, a bright third.
    out["contracts/stamp"] = lambda: finish(club(mix((0, thump(78, 190, 0.05, 0.25), 0), (0, snap(4, 700.0, 0.01, 0.08), -7),
        (0.05, vibe("F#5", 0.7, 0.13), -5), (0.12, vibe("A5", 0.8, 0.12), -6), (0.19, vibe("D6", 0.9, 0.1), -8))), LOUD_CONTRACT + 1, 110)
    # A shut chest: the lock holds.
    out["contracts/locked"] = lambda: finish(small(mix((0, latch(1), -3), (0.075, latch(2), -6), (0, thump(110, 200, 0.03, 0.14), -8))), LOUD_CONTRACT - 3, 60)
    # The chest: latch, lid, a wide major chord with the chips' glitter on top.
    out["contracts/chest"] = lambda: finish(club(mix((0, latch(1), -4), (0.06, latch(3), -6), (0.12, lid(), -7), (0.1, thump(64, 130, 0.07, 0.3), -6),
        (0.4, bass("D2", 1.4), -3), *roll("D4 A4 D5 F#5 A5 D6", 0.055, 1.9, 0.4, -5, 0.3),
        (0.46, cymbal(1.5, 0.05, 3), -21), *roll("A6 F#6 D7 A6", 0.09, 0.5, 0.78, -17, 0.12))), LOUD_CONTRACT + 3, 260)
    return out


if __name__ == "__main__":
    parts = sys.argv[1:]
    jobs = cards() | chips() | accents() | percussion() | throws() | contracts()
    for name, make in jobs.items():
        if not parts or any(name.startswith(p) for p in parts):
            write(name, make())
