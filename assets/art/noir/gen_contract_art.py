"""Signs and marks of «Контракты дня» (contracts/*.svg), one hand with `gen_award_art.py`.
python assets/art/noir/gen_contract_art.py"""
from pathlib import Path

from gen_award_art import DARK, DEFS, SIGNS as AWARDS, SPADE, card

OUT = Path(__file__).parent / "contracts"


def crown(x=0.0, y=0.0, k=1.0):
    gem = lambda gx, gy, r: f'<path d="M{gx} {gy - r * 1.35}L{gx + r} {gy}L{gx} {gy + r * 1.35}L{gx - r} {gy}Z" fill="url(#e)" stroke="#ffe9ae" stroke-width="2.6"/><path d="M{gx} {gy - r * 1.1}L{gx - r * .8} {gy}H{gx + r * .8}Z" fill="#fff" opacity=".4"/>'
    ball = lambda bx, by, r: f'<circle cx="{bx}" cy="{by}" r="{r}" fill="url(#g)" stroke="{DARK}" stroke-width="2.5"/><circle cx="{bx - r * .3}" cy="{by - r * .3}" r="{r * .32}" fill="#fff8de"/>'
    return f"""<g transform="translate({x} {y}) scale({k})">
<path d="M22 118L10 46Q28 62 41 72L46 30Q58 48 65 62L80 18L95 62Q102 48 114 30L119 72Q132 62 150 46L138 118Q80 134 22 118Z" fill="url(#g)" stroke="{DARK}" stroke-width="4" stroke-linejoin="round"/>
<path d="M30 110L21 64Q34 76 46 82L51 50Q60 62 66 74L80 36L94 74Q100 62 109 50L114 82Q126 76 139 64L130 110" fill="none" stroke="#8a5a22" stroke-width="2.4" opacity=".75"/>
<path d="M23 113Q80 130 137 113L134 135Q80 152 26 135Z" fill="url(#d)" stroke="{DARK}" stroke-width="4" stroke-linejoin="round"/><path d="M26 119Q80 135 134 119" fill="none" stroke="#fff0c0" stroke-width="2.6" opacity=".8"/>
{ball(10, 43, 7)}{ball(46, 27, 7)}{ball(114, 27, 7)}{ball(150, 43, 7)}{ball(80, 14, 9)}
{gem(80, 92, 14)}{gem(44, 97, 8)}{gem(116, 97, 8)}</g>"""


def ribbon_top():
    """Better half of the table: a podium with the two upper steps lit."""
    step = lambda x, y, w, h, fill: f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="4" fill="{fill}" stroke="{DARK}" stroke-width="4"/><path d="M{x + 5} {y + 6}H{x + w - 5}" stroke="#fff3c8" stroke-width="3" stroke-linecap="round" opacity=".7"/>'
    return f"""{step(12, 92, 45, 52, "url(#g)")}{step(103, 108, 45, 36, "url(#t)")}{step(57, 66, 46, 78, "url(#g)")}
<path d="{SPADE}" transform="translate(80 108) scale(.72)" fill="{DARK}"/><path d="{SPADE}" transform="translate(34.5 119) scale(.5)" fill="{DARK}"/>{crown(46, 0, .425)}"""


def pile():
    cards = "".join(card(80 + dx, 100 + dy, turn, fill, pip) for dx, dy, turn, fill, pip in (
        (-33, 12, -38, "url(#d)", "#4a2d10"), (31, 12, 36, "url(#d)", "#4a2d10"), (-17, 2, -18, "url(#g)", DARK), (17, 2, 18, "url(#g)", DARK), (0, -4, 0, "url(#t)", "#e6bd66")))
    return f"""{cards}<path d="M80 4L102 30H90V46H70V30H58Z" fill="url(#g)" stroke="{DARK}" stroke-width="4" stroke-linejoin="round"/><path d="M80 11L92 26" stroke="#fff6d6" stroke-width="3" stroke-linecap="round"/>"""


def trick():
    """«Аферист»: the mask over the only true card of the packet."""
    return f"""{card(46, 52, -20, "url(#t)", "#e6bd66")}{card(114, 52, 20, "url(#t)", "#e6bd66")}{card(80, 44, 0)}<g transform="translate(4 40) scale(.95)">{AWARDS["mask"]}</g>"""


SIGNS = {
    "crown": crown(),
    "top": ribbon_top(),
    "pile": pile(),
    "trick": trick(),
}
MARKS = {
    # One contract in the row of the menu: open, done.
    "gem_open": (40, 48, '<path d="M20 4L36 24L20 44L4 24Z" fill="#061513" fill-opacity=".7" stroke="url(#g)" stroke-width="3" stroke-linejoin="round"/>'),
    "gem_done": (40, 48, f'<path d="M20 4L36 24L20 44L4 24Z" fill="url(#e)" stroke="url(#g)" stroke-width="3" stroke-linejoin="round"/><path d="M20 7L20 24L6.5 24Z" fill="#fff" opacity=".42"/><path d="M20 7L20 24L33.5 24Z" fill="#fff" opacity=".16"/><path d="M12.5 24.5L18.5 31L28 18.5" fill="none" stroke="#032417" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/><path d="M12.5 24.5L18.5 31L28 18.5" fill="none" stroke="#f4fff6" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>'),
    # The stamp of a done contract.
    "stamp": (96, 96, '<circle cx="48" cy="48" r="38" fill="#04251a" fill-opacity=".6"/><path d="M80 32A36 36 0 1 0 84 50" fill="none" stroke="#5fe08f" stroke-width="7" stroke-linecap="round"/><path d="M30 47L45 62L82 21" fill="none" stroke="#5fe08f" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>'),
    # The same mark for a corner of a small sign.
    "check": (48, 48, f'<circle cx="24" cy="24" r="21" fill="#0c6b41" stroke="#bff5cf" stroke-width="3"/><path d="M14 25L21.5 32.5L34.5 16.5" fill="none" stroke="#fff" stroke-width="5.4" stroke-linecap="round" stroke-linejoin="round"/>'),
    "lock": (72, 88, f'<path d="M20 42V27A16 16 0 0 1 52 27V42" fill="none" stroke="{DARK}" stroke-width="14"/><path d="M20 42V27A16 16 0 0 1 52 27V42" fill="none" stroke="url(#g)" stroke-width="8"/><rect x="7" y="38" width="58" height="44" rx="6" fill="url(#g)" stroke="{DARK}" stroke-width="3"/><path d="M11 43H61" stroke="#fff6d6" stroke-width="2.4" opacity=".8"/><path d="M36 50A6.5 6.5 0 0 1 39.6 62L42 73H30L32.4 62A6.5 6.5 0 0 1 36 50Z" fill="{DARK}"/>'),
    "clock": (48, 48, '<circle cx="24" cy="24" r="19" fill="none" stroke="url(#g)" stroke-width="4.5"/><path d="M24 13V25L32 30" fill="none" stroke="#f0cf82" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>'),
}


def ticket(top, bottom, glow, glow_width):
    """9-slice of a ticket: notched corners, gold rim, a thin line inside. 120 px, margins 40."""
    shape = lambda i, c: (f"M{i + c} {i}H{120 - i - c}Q{120 - i - c + 1} {i + c - 1} {120 - i} {i + c}V{120 - i - c}Q{120 - i - c + 1} {120 - i - c + 1} {120 - i - c} {120 - i}"
        f"H{i + c}Q{i + c - 1} {120 - i - c + 1} {i} {120 - i - c}V{i + c}Q{i + c - 1} {i + c - 1} {i + c} {i}Z")
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120"><defs>
<linearGradient id="f" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>
<linearGradient id="r" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe3a0"/><stop offset=".5" stop-color="#d9a857"/><stop offset="1" stop-color="#a87432"/></linearGradient></defs>
<path d="{shape(3, 17)}" fill="url(#f)"/><path d="{shape(8, 15)}" fill="none" stroke="{glow}" stroke-width="{glow_width}"/><path d="{shape(3, 17)}" fill="none" stroke="url(#r)" stroke-width="3"/></svg>
"""


TICKETS = {
    "ticket": ticket("#0b2f34", "#04171b", "#2f6d6c", 1.4),
    "ticket_done": ticket("#0c7a45", "#063a24", "#2fbf74", 3),
    "ticket_chest": ticket("#07262a", "#031216", "#b98a48", 1.4),
}

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    svg = lambda w, h, body: f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{DEFS}{body}</svg>\n'
    files = {name: svg(160, 160, body) for name, body in SIGNS.items()} | {name: svg(*mark) for name, mark in MARKS.items()} | TICKETS
    for name, text in files.items():
        (OUT / f"{name}.svg").write_text(text, encoding="utf-8", newline="\n")
