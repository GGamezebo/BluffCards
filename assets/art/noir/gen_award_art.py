"""Signs of «Бонусы мастерства» (awards/*.svg): gold, dark teal and steel, one light from the top left.
python assets/art/noir/gen_award_art.py"""
from math import cos, pi, sin
from pathlib import Path

OUT = Path(__file__).parent / "awards"
DEFS = """<defs>
<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff3c8"/><stop offset=".4" stop-color="#e6bd66"/><stop offset=".75" stop-color="#b98436"/><stop offset="1" stop-color="#7d5120"/></linearGradient>
<linearGradient id="d" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c79445"/><stop offset="1" stop-color="#6b4419"/></linearGradient>
<linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1d6a62"/><stop offset="1" stop-color="#08231f"/></linearGradient>
<linearGradient id="s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset=".35" stop-color="#b9c7cc"/><stop offset=".55" stop-color="#6f8088"/><stop offset=".7" stop-color="#d5dfe2"/><stop offset="1" stop-color="#52636b"/></linearGradient>
<linearGradient id="e" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#9ff2c4"/><stop offset=".45" stop-color="#1c9a5f"/><stop offset="1" stop-color="#06402a"/></linearGradient>
</defs>"""
DARK = "#3a230c"
SPADE = "M0-20C6-10 19-4 19 7C19 15 9 18 3 11C3 17 6 21 9 23H-9C-6 21-3 17-3 11C-9 18-19 15-19 7C-19-4-6-10 0-20Z"


def star(x, y, r, fill="url(#g)"):
    pts = " ".join(f"{x + (r if i % 2 == 0 else r * .43) * sin(i * pi / 5):.1f},{y - (r if i % 2 == 0 else r * .43) * cos(i * pi / 5):.1f}" for i in range(10))
    return f'<polygon points="{pts}" fill="{fill}" stroke="{DARK}" stroke-width="1.5"/>'


def lens(x, y, k):
    return f"""<g transform="translate({x} {y}) scale({k})">
<path d="M30 30L62 62" stroke="{DARK}" stroke-width="21" stroke-linecap="round"/><path d="M33 33L61 61" stroke="url(#d)" stroke-width="16" stroke-linecap="round"/>
<path d="M36 31L62 57" stroke="#ffe9ae" stroke-width="3" stroke-linecap="round" opacity=".7"/><path d="M24 24L34 34" stroke="#e6bd66" stroke-width="13"/>
<circle r="39" fill="#0d3f3b" stroke="{DARK}" stroke-width="13"/><circle r="39" fill="url(#t)" fill-opacity=".85" stroke="url(#g)" stroke-width="10"/>
<circle r="32.5" fill="none" stroke="#6b4419" stroke-width="2"/><path d="M-24-6A25 25 0 0 1-4-25" fill="none" stroke="#e9fff8" stroke-width="6" stroke-linecap="round" opacity=".85"/>
<path d="M22 10A24 24 0 0 1 10 22" fill="none" stroke="#e9fff8" stroke-width="3" stroke-linecap="round" opacity=".4"/></g>"""


def card(x, y, turn, fill="url(#g)", pip=DARK):
    return f"""<g transform="translate({x} {y}) rotate({turn})"><rect x="-25" y="-36" width="50" height="72" rx="7" fill="{fill}" stroke="{DARK}" stroke-width="3"/>
<rect x="-19" y="-30" width="38" height="60" rx="4" fill="none" stroke="{pip}" stroke-width="1.6" opacity=".7"/><path d="{SPADE}" transform="scale(.8)" fill="{pip}"/></g>"""


def feathers(side):
    out = ""
    for i in range(5):
        a, b = 34 + i * 5, 118 - i * 13
        out += f'<path d="M80 {a + 62}Q{80 + side * 38} {b + 14} {80 + side * (74 - i * 3)} {b - 24}Q{80 + side * 62} {b + 2} 80 {a + 72}Z" fill="url(#g)" stroke="{DARK}" stroke-width="2"/>'
    return out


SIGNS = {
    "lens": lens(64, 62, 1.12),
    "series": f"""<circle cx="80" cy="92" r="57" fill="{DARK}"/><circle cx="80" cy="92" r="52" fill="url(#t)" stroke="url(#g)" stroke-width="8"/>
<circle cx="80" cy="92" r="44" fill="none" stroke="#e6bd66" stroke-width="1.6" opacity=".6"/>{lens(72, 84, .55)}{star(36, 30, 15)}{star(80, 18, 18)}{star(124, 30, 15)}""",
    "mask": f"""<path d="M4 58Q34 40 66 60Q80 68 94 60Q126 40 156 58Q158 96 134 112Q108 124 92 104Q86 95 80 95Q74 95 68 104Q52 124 26 112Q2 96 4 58Z" fill="url(#g)" stroke="{DARK}" stroke-width="4"/>
<path d="M13 65Q38 50 64 68Q80 77 96 68Q122 50 147 65" fill="none" stroke="#fff6d6" stroke-width="3" opacity=".8"/>
<path d="M27 80Q46 64 67 87Q52 103 34 96Q27 91 27 80ZM133 80Q114 64 93 87Q108 103 126 96Q133 91 133 80Z" fill="#061513" stroke="#7d5120" stroke-width="4"/>
<path d="M16 88Q22 108 44 109M144 88Q138 108 116 109M80 74V90" fill="none" stroke="#8a5a22" stroke-width="3" stroke-linecap="round"/>
<path d="M58 50Q62 26 80 14Q98 26 102 50Q90 60 80 60Q70 60 58 50Z" fill="url(#d)" stroke="{DARK}" stroke-width="3"/><path d="M62 47Q48 32 34 38M98 47Q112 32 126 38" fill="none" stroke="url(#g)" stroke-width="5" stroke-linecap="round"/>
<path d="M80 22L92 38L80 55L68 38Z" fill="url(#e)" stroke="#ffe9ae" stroke-width="3"/><path d="M80 25L74 38H86Z" fill="#fff" opacity=".45"/>""",
    "nerves": f"""<g transform="rotate(7 80 80)"><rect x="32" y="10" width="96" height="138" rx="13" fill="{DARK}"/><rect x="35" y="13" width="90" height="132" rx="11" fill="url(#g)"/>
<rect x="42" y="20" width="76" height="118" rx="7" fill="url(#s)" stroke="#33434a" stroke-width="2"/><path d="M42 96L118 34V56L42 118Z" fill="#fff" opacity=".3"/>
<path d="{SPADE}" transform="translate(80 79) scale(1.45)" fill="#1b2a30" stroke="#eef6f8" stroke-width="1.6"/>
{"".join(f'<circle cx="{x}" cy="{y}" r="4.6" fill="url(#g)" stroke="{DARK}" stroke-width="1.5"/>' for x in (51, 109) for y in (30, 128))}</g>""",
    "fan": f"""{feathers(-1)}{feathers(1)}{card(52, 96, -20)}{card(108, 96, 20)}{card(80, 92, 0, "url(#t)", "#e6bd66")}
<path d="M52 50L47 20L64 33L80 10L96 33L113 20L108 50Z" fill="url(#g)" stroke="{DARK}" stroke-width="3.5" stroke-linejoin="round"/><path d="M53 44H107" stroke="#7d5120" stroke-width="3"/>
<circle cx="80" cy="10" r="5" fill="#fff3c8"/><circle cx="47" cy="20" r="4" fill="#fff3c8"/><circle cx="113" cy="20" r="4" fill="#fff3c8"/>""",
    "shield": f"""<path d="M80 6Q108 24 144 24Q148 108 80 154Q12 108 16 24Q52 24 80 6Z" fill="url(#g)" stroke="{DARK}" stroke-width="4"/>
<path d="M80 22Q104 36 131 37Q132 100 80 138Q28 100 29 37Q56 36 80 22Z" fill="url(#t)" stroke="#7d5120" stroke-width="3"/><path d="M80 24Q57 37 31 39Q31 100 80 136Z" fill="#fff" opacity=".1"/>
{star(80, 78, 35)}""",
}

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name, body in SIGNS.items():
        (OUT / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 160 160">{DEFS}{body}</svg>\n', encoding="utf-8", newline="\n")
