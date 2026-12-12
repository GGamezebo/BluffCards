"""Draws the sound settings art (gear button, mute icons, settings panel, corner rays, slider knobs).

Run in this folder: python -I gen_settings_art.py
Icons are white (the theme tints them gold / grey); the panel and the knobs carry their own colours.
"""
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
GOLD = "#d9b366"
GOLD_HI = "#f8e8b0"
TEAL = "#0f2a2b"
TEAL_DEEP = "#0a1c1e"
NIGHT = "#05080a"
ASH = "#80807a"


def write(name: str, body: str, size: int, view: int) -> None:
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
           f'viewBox="0 0 {view} {view}">{body}</svg>\n')
    (HERE / name).write_text(svg, encoding="utf-8")


def gear() -> str:
    cx = cy = 32.0
    teeth = 8
    r_out, r_in = 25.0, 19.0
    pts = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        half = math.pi / teeth
        for da, r in ((-half * 0.95, r_in), (-half * 0.55, r_out), (half * 0.55, r_out), (half * 0.95, r_in)):
            pts.append((cx + r * math.cos(a + da), cy + r * math.sin(a + da)))
    d = "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + "Z"
    hole = f"M{cx + 8.5} {cy} A8.5 8.5 0 1 0 {cx - 8.5} {cy} A8.5 8.5 0 1 0 {cx + 8.5} {cy}Z"
    return f'<path fill="#fff" fill-rule="evenodd" d="{d} {hole}"/>'


# Glyphs fill most of the 64 box and are centred on (32, 32): the button centres the box, so the
# glyph sits in the middle of the disc.
NOTE = ('<g transform="translate(1.5 1.7)" fill="#fff">'
        '<path d="M21 14 L53 8 V16 L21 22Z"/><rect x="21" y="14" width="4.5" height="31"/>'
        '<rect x="48.5" y="8" width="4.5" height="31"/>'
        '<ellipse cx="16" cy="46" rx="8.5" ry="6.5" transform="rotate(-20 16 46)"/>'
        '<ellipse cx="44" cy="40" rx="8.5" ry="6.5" transform="rotate(-20 44 40)"/></g>')
SPEAKER = ('<path fill="#fff" d="M8 24 H18 L32 12 V52 L18 40 H8Z"/>'
           '<g fill="none" stroke="#fff" stroke-width="4.5" stroke-linecap="round">'
           '<path d="M39 24.5 A10 10 0 0 1 39 39.5"/><path d="M45 17 A18 18 0 0 1 45 47"/></g>')
CROSS = '<path d="M14 14 L50 50 M50 14 L14 50" stroke="#fff" stroke-width="9" stroke-linecap="round"/>'


def crossed(icon: str) -> str:
    """The icon struck through: a gap is cut around the slash so it reads on any fill."""
    return ('<defs><mask id="m" maskUnits="userSpaceOnUse" x="0" y="0" width="64" height="64">'
            '<rect width="64" height="64" fill="#fff"/>'
            '<path d="M10 9 L54 55" stroke="#000" stroke-width="15" stroke-linecap="round"/></mask></defs>'
            f'<g mask="url(#m)">{icon}</g>'
            '<path d="M10 9 L54 55" stroke="#fff" stroke-width="6" stroke-linecap="round"/>')


def panel() -> str:
    """Dark teal panel with four short corner cuts and a double thin gold frame (9-slice, margins 32)."""
    outer = "M7 .75h34l6.25 6.25v34l-6.25 6.25H7L.75 41V7z"
    inner = "M8.9 3.6h30.2l5.3 5.3v30.2l-5.3 5.3H8.9l-5.3-5.3V8.9z"
    fill = "M7 0h34l7 7v34l-7 7H7l-7-7V7z"
    return (f'<path d="{fill}" fill="{TEAL}"/>'
            f'<g fill="none" stroke="{GOLD}"><path d="{outer}" stroke-width="1"/>'
            f'<path d="{inner}" stroke-width=".55" stroke-opacity=".7"/></g>')


def rays() -> str:
    """Fan of thin gold rays from the top-left corner, fading out (mirror it for the right corner)."""
    parts = ['<defs><radialGradient id="f" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="120">'
             f'<stop offset="0" stop-color="{GOLD}" stop-opacity=".75"/>'
             f'<stop offset=".6" stop-color="{GOLD}" stop-opacity=".22"/>'
             f'<stop offset="1" stop-color="{GOLD}" stop-opacity="0"/></radialGradient></defs><g fill="url(#f)">']
    count = 9
    for i in range(count):
        a = math.radians(6 + i * (78 / (count - 1)))
        w = math.radians(1.6)
        r = 120 if i % 2 == 0 else 86
        x1, y1 = r * math.cos(a - w), r * math.sin(a - w)
        x2, y2 = r * math.cos(a + w), r * math.sin(a + w)
        parts.append(f'<path d="M0 0 L{x1:.1f} {y1:.1f} L{x2:.1f} {y2:.1f}Z"/>')
    parts.append("</g>")
    return "".join(parts)


def knob(color: str, ring: str) -> str:
    return (f'<circle cx="24" cy="24" r="21" fill="{color}"/>'
            f'<circle cx="24" cy="24" r="21" fill="none" stroke="{ring}" stroke-width="2"/>'
            f'<circle cx="24" cy="24" r="8" fill="{NIGHT}" fill-opacity=".55"/>')


write("gear.svg", gear(), 64, 64)
write("cross.svg", CROSS, 64, 64)
write("note.svg", NOTE, 64, 64)
write("note_off.svg", crossed(NOTE), 64, 64)
write("speaker.svg", SPEAKER, 64, 64)
write("speaker_off.svg", crossed(SPEAKER), 64, 64)
write("settings_panel.svg", panel(), 96, 48)
write("corner_rays.svg", rays(), 120, 120)
write("slider_knob.svg", knob(GOLD, GOLD_HI), 48, 48)
write("slider_knob_muted.svg", knob(ASH, "#a4a49c"), 48, 48)
print("settings art written")
