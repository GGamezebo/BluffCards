"""Draws the clock of the lesson's fast forward (dial and hands).

Run in this folder: python -I gen_lesson_art.py
All parts share one 480 box with the axis in its middle: stack them and turn the hands round it.
"""
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
GOLD = "#d9b366"
GOLD_HI = "#f8e8b0"
BRONZE = "#7c5a2b"
TEAL = "#0f2a2b"
NIGHT = "#05080a"
C = 240.0


def write(name: str, body: str) -> None:
    (HERE / name).write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="480" height="480" viewBox="0 0 480 480">{body}</svg>\n',
        encoding="utf-8")


def at(angle: float, r: float) -> str:
    """Point at `angle` (0 = up, clockwise, degrees) and radius `r`."""
    a = math.radians(angle)
    return f"{C + r * math.sin(a):.2f} {C - r * math.cos(a):.2f}"


def ring(r: float, color: str, width: float, opacity: float = 1.0) -> str:
    return f'<circle cx="{C}" cy="{C}" r="{r}" fill="none" stroke="{color}" stroke-width="{width}" stroke-opacity="{opacity}"/>'


def dial() -> str:
    out = [f'<circle cx="{C}" cy="{C}" r="232" fill="{NIGHT}" fill-opacity=".45"/>',
           f'<circle cx="{C}" cy="{C}" r="212" fill="{TEAL}" fill-opacity=".62"/>']
    # Deco sunburst on the glass.
    rays = "".join(f"M{C} {C} L{at(i * 15 - 3.6, 150)} L{at(i * 15 + 3.6, 150)}Z " for i in range(24))
    out.append(f'<path d="{rays}" fill="{GOLD}" fill-opacity=".1"/>')
    out += [ring(230, BRONZE, 6), ring(224, GOLD, 5), ring(214, GOLD_HI, 1.5, 0.8), ring(152, GOLD, 1.5, 0.55)]
    for i in range(60):
        if i % 5:
            out.append(f'<path d="M{at(i * 6, 196)} L{at(i * 6, 206)}" stroke="{GOLD}" stroke-width="2" stroke-opacity=".8"/>')
    for hour in range(12):
        a = hour * 30
        if hour % 3 == 0:
            out.append(f'<path d="M{at(a, 208)} L{at(a - 2.6, 198)} L{at(a, 188)} L{at(a + 2.6, 198)}Z" fill="{GOLD_HI}"/>')
        else:
            out.append(f'<path d="M{at(a - 1.6, 208)} L{at(a + 1.6, 208)} L{at(a + 1.0, 164)} L{at(a, 158)} L{at(a - 1.0, 164)}Z" fill="{GOLD}"/>')
    return "".join(out)


def hand(length: float, width: float, eye: float) -> str:
    """A pierced deco hand pointing up, with a short counterweight."""
    top = C - length
    w = width
    outer = (f"M{C} {top} L{C + w * 0.45:.2f} {top + 26} L{C + w:.2f} {C - eye:.2f} L{C + w * 0.4:.2f} {C} "
             f"L{C + w * 0.55:.2f} {C + 38} L{C - w * 0.55:.2f} {C + 38} L{C - w * 0.4:.2f} {C} "
             f"L{C - w:.2f} {C - eye:.2f} L{C - w * 0.45:.2f} {top + 26}Z")
    slit = f"M{C} {top + 40} L{C + w * 0.42:.2f} {C - eye:.2f} L{C} {C - 26} L{C - w * 0.42:.2f} {C - eye:.2f}Z"
    return (f'<path d="{outer} {slit}" fill="{GOLD_HI}" fill-rule="evenodd" stroke="{NIGHT}" stroke-width="3" stroke-linejoin="round"/>'
            f'<circle cx="{C}" cy="{C}" r="15" fill="{GOLD}" stroke="{NIGHT}" stroke-width="3"/>'
            f'<circle cx="{C}" cy="{C}" r="5" fill="{NIGHT}"/>')


write("clock_dial.svg", dial())
write("clock_hour.svg", hand(112, 15, 62))
write("clock_minute.svg", hand(178, 10, 84))
print("lesson art written")
