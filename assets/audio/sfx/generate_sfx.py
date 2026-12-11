"""Synthesize the UI sounds of BluffCards (noir club: felt, wood, clay chips, paper) as 16-bit mono WAV.

Original sounds, no samples: tones, filtered noise and envelopes (stdlib only, fixed seeds).
Run from the project root:  python assets/audio/sfx/generate_sfx.py   then let Godot import the .wav files.
Every file is normalized: loudness and pitch per use live where it plays
(src/features/sfx/ui_sfx_cues.tres, the CardSound node of the hand).
"""
from __future__ import annotations

import math
import pathlib
import random
import struct
import wave

SR = 44100
OUT = pathlib.Path(__file__).parent


def write(name: str, samples: list[float]) -> None:
    fade = min(96, len(samples) // 8)
    for i in range(fade):
        samples[-1 - i] *= i / fade
    peak = max(abs(s) for s in samples) or 1.0
    gain = 0.89 / peak
    with wave.open(str(OUT / f"{name}.wav"), "w") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print(f"wrote {name}.wav ({len(samples) / SR:.3f}s)")


def silence(seconds: float) -> list[float]:
    return [0.0] * int(seconds * SR)


def decay(t: float, attack: float, tau: float) -> float:
    """Fast attack, exponential decay."""
    if t < 0.0:
        return 0.0
    if t < attack:
        return t / attack
    return math.exp(-(t - attack) / tau)


def noise() -> float:
    return random.random() * 2.0 - 1.0


class BandPass:
    """RBJ biquad band-pass; centre may move every sample."""

    def __init__(self, q: float):
        self.q = q
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0

    def __call__(self, x: float, f0: float) -> float:
        w0 = 2.0 * math.pi * f0 / SR
        alpha = math.sin(w0) / (2.0 * self.q)
        a0 = 1.0 + alpha
        b0, b2 = alpha / a0, -alpha / a0
        a1, a2 = -2.0 * math.cos(w0) / a0, (1.0 - alpha) / a0
        y = b0 * x + b2 * self.x2 - a1 * self.y1 - a2 * self.y2
        self.x2, self.x1 = self.x1, x
        self.y2, self.y1 = self.y1, y
        return y


def add(track: list[float], start: float, part: list[float], gain: float = 1.0) -> None:
    offset = int(start * SR)
    for i, s in enumerate(part):
        if offset + i < len(track):
            track[offset + i] += s * gain


def tap() -> list[float]:
    """Felt-covered wooden tap: a plain button."""
    random.seed(7)
    chiff = BandPass(0.9)
    out = []
    for i in range(int(0.08 * SR)):
        t = i / SR
        body = (math.sin(2 * math.pi * 150 * t) + 0.25 * math.sin(2 * math.pi * 300 * t)) * decay(t, 0.0015, 0.022)
        wood = (math.sin(2 * math.pi * 470 * t) + 0.5 * math.sin(2 * math.pi * 1150 * t)) * decay(t, 0.0008, 0.009)
        felt = chiff(noise(), 2200.0) * decay(t, 0.0004, 0.004)
        out.append(body * 0.6 + wood * 0.35 + felt * 0.5)
    return out


def chip_hit(gain: float, detune: float) -> list[float]:
    partials = ((2350, 1.0, 0.045), (3720, 0.7, 0.032), (5180, 0.45, 0.022), (6900, 0.25, 0.014))
    click = BandPass(1.2)
    out = []
    for i in range(int(0.14 * SR)):
        t = i / SR
        ring = sum(a * math.sin(2 * math.pi * f * detune * t) * decay(t, 0.0003, tau) for f, a, tau in partials)
        knock = math.sin(2 * math.pi * 340 * t) * decay(t, 0.0005, 0.012)
        snap = click(noise(), 4500.0) * decay(t, 0.0002, 0.003)
        out.append((ring * 0.5 + knock * 0.3 + snap * 0.6) * gain)
    return out


def chip() -> list[float]:
    """Two clay poker chips clacking (hit + small bounce): main actions."""
    random.seed(11)
    out = silence(0.17)
    add(out, 0.0, chip_hit(1.0, 1.0))
    add(out, 0.022, chip_hit(0.45, 1.03))
    return out


def tick() -> list[float]:
    """Light wooden tick: tabs, switches, rank chips."""
    random.seed(13)
    click = BandPass(1.5)
    out = []
    for i in range(int(0.045 * SR)):
        t = i / SR
        wood = (math.sin(2 * math.pi * 1350 * t) * decay(t, 0.0004, 0.007)
                + 0.5 * math.sin(2 * math.pi * 2900 * t) * decay(t, 0.0003, 0.004))
        snap = click(noise(), 5000.0) * decay(t, 0.0002, 0.002)
        out.append(wood * 0.7 + snap * 0.5)
    return out


def card() -> list[float]:
    """Paper card flicked: a hand card lifted or lowered."""
    random.seed(17)
    swish, snap = BandPass(0.8), BandPass(2.0)
    out = []
    for i in range(int(0.12 * SR)):
        t = i / SR
        centre = 1800.0 + 2400.0 * min(1.0, t / 0.06)
        paper = swish(noise(), centre) * decay(t, 0.006, 0.035)
        flick = snap(noise(), 6000.0) * decay(t - 0.008, 0.0003, 0.0025)
        thump = math.sin(2 * math.pi * 110 * t) * decay(t - 0.01, 0.002, 0.015)
        out.append(paper * 0.9 + flick * 0.5 + thump * 0.15)
    return out


def sheet() -> list[float]:
    """Soft paper rustle: a dialog panel slides in (pitched up and quieter when it leaves)."""
    random.seed(19)
    low = 0.0
    grain = 0.0
    n = int(0.26 * SR)
    out = []
    for i in range(n):
        t = i / SR
        alpha = 0.05 + 0.3 * min(1.0, t / 0.18)
        low += alpha * (noise() - low)
        grain += 0.02 * (noise() - grain)
        if t < 0.07:
            env = math.sin(0.5 * math.pi * t / 0.07)
        elif t < 0.14:
            env = 1.0
        else:
            env = max(0.0, 1.0 - (t - 0.14) / 0.12)
        settle = math.sin(2 * math.pi * 90 * t) * decay(t - 0.12, 0.003, 0.03)
        out.append(low * env * (0.75 + 2.5 * grain) + settle * 0.12)
    return out


if __name__ == "__main__":
    for name, make in (("tap", tap), ("chip", chip), ("tick", tick), ("card", card), ("sheet", sheet)):
        write(name, make())
