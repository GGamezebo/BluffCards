"""Draws the game-table art of the noir club (concept/design/noir-club, table.css «noir comic»).

Run from this folder: python gen_table_art.py  (writes the SVGs next to it; same output every run).
Sizes are in scene units of the 720-wide phone canvas (about 1.85 × the CSS pixels of the HTML atlas).
"""
import math

GOLD = '<linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff1c2"/><stop offset=".3" stop-color="#e2b85e"/><stop offset=".55" stop-color="#9a6a28"/><stop offset=".8" stop-color="#f0d083"/><stop offset="1" stop-color="#b8863a"/></linearGradient>'
LINE = '#dcb066'


def save(name, w, h, body, view=None, scale=1.0):
    vw, vh = view or (w, h)
    open(name, 'w', encoding='utf-8').write(
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{w * scale:g}" height="{h * scale:g}" viewBox="0 0 {vw} {vh}">{body}</svg>')


def flourish(stroke):
    """Corner flourish of a card back (cards.css --nc-frame), top-left corner of a 100 × 152 box."""
    return (f'<g id="c" fill="none" stroke="{stroke}" stroke-linecap="round">'
            '<path d="M1.5 21A20 20 0 0 0 21 1.5" stroke-width="1.7"/>'
            '<path d="M21 1.5C25 1.5 28 3.4 28 6.6C28 9.4 25.4 10.6 23.6 9.2" stroke-width="1.4"/>'
            '<path d="M1.5 21C1.5 25 3.4 28 6.6 28C9.4 28 10.6 25.4 9.2 23.6" stroke-width="1.4"/>'
            '<path d="M28 6.6C34 6.6 38 4.6 41 2.2" stroke-width="1"/><path d="M6.6 28C6.6 34 4.6 38 2.2 41" stroke-width="1"/>'
            f'<path d="M6 6C11.5 5.6 14.6 8.6 14.6 14.6C8.6 14.6 5.6 11.5 6 6Z" fill="{stroke}" stroke="none"/>'
            f'<circle cx="17.6" cy="17.6" r="1.7" fill="{stroke}" stroke="none"/></g>')


# ── Card back: navy with a gold lattice, inner frame, corner flourishes and a spade medallion ──
def card_back():
    w, h = 100, 140
    lattice = []
    for i in range(-14, 26):
        x = i * 8
        lattice.append(f'M{x} 0 L{x + h} {h}')
        lattice.append(f'M{x + h} 0 L{x} {h}')
    spade = ('M50 58C54 64 63 69 63 76C63 80 60 83 56 83C54 83 52 82 51 81C51.5 84.5 53 87 55.5 89H44.5'
             'C47 87 48.5 84.5 49 81C48 82 46 83 44 83C40 83 37 80 37 76C37 69 46 64 50 58Z')
    body = (f'<defs>{GOLD}<radialGradient id="navy" cx=".5" cy=".42" r=".75"><stop offset="0" stop-color="#3a5680"/>'
            '<stop offset=".42" stop-color="#243c60"/><stop offset=".78" stop-color="#1a2d4a"/><stop offset="1" stop-color="#101c30"/></radialGradient>'
            '<radialGradient id="med" cx=".5" cy=".5" r=".5"><stop offset=".55" stop-color="#1a2d4a"/><stop offset="1" stop-color="#101c30"/></radialGradient>'
            '<clipPath id="in"><rect x="4" y="4" width="92" height="132" rx="6"/></clipPath>'
            f'{flourish("url(#gold)")}</defs>'
            f'<rect x="1" y="1" width="98" height="138" rx="8.5" fill="url(#navy)" stroke="#b98c40" stroke-width="2"/>'
            f'<path clip-path="url(#in)" d="{" ".join(lattice)}" stroke="#d9b366" stroke-opacity=".3" stroke-width=".9"/>'
            '<rect x="7.5" y="7.5" width="85" height="125" rx="3" fill="none" stroke="#d9b366" stroke-opacity=".62" stroke-width="1.1"/>'
            '<g transform="translate(4 4) scale(.92 .87)"><use xlink:href="#c"/><use xlink:href="#c" transform="matrix(-1 0 0 1 100 0)"/>'
            '<use xlink:href="#c" transform="matrix(1 0 0 -1 0 152)"/><use xlink:href="#c" transform="matrix(-1 0 0 -1 100 152)"/></g>'
            '<circle cx="50" cy="73" r="22" fill="url(#med)" stroke="#d9b366" stroke-opacity=".62" stroke-width="1.2"/>'
            f'<path d="{spade}" fill="url(#gold)"/>')
    save('card_back.svg', w, h, body, scale=2.4)


# ── Card paper: aged cream with a darker rim and a thin brown-gold edge (faces and claim cards) ──
def card_paper(name, stops, edge):
    w, h = 100, 140
    st = ''.join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
    # Soft age stains: radial blots that fade to nothing at their rim.
    spots = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#s)" fill-opacity="{a}"/>' for x, y, r, a in
                    [(18, 30, 14, .5), (78, 22, 18, .4), (64, 96, 22, .5), (24, 112, 16, .4), (86, 124, 12, .5), (44, 64, 24, .3)])
    body = (f'<defs><linearGradient id="p" x1="0" y1="0" x2=".35" y2="1">{st}</linearGradient>'
            '<radialGradient id="v" cx=".5" cy=".46" r=".72"><stop offset=".6" stop-color="#8a6a3a" stop-opacity="0"/><stop offset="1" stop-color="#8a6a3a" stop-opacity=".42"/></radialGradient>'
            '<radialGradient id="s"><stop offset="0" stop-color="#8a6a3a" stop-opacity=".16"/><stop offset="1" stop-color="#8a6a3a" stop-opacity="0"/></radialGradient>'
            '<radialGradient id="hi" cx=".3" cy=".1" r=".6"><stop offset="0" stop-color="#fffaf0" stop-opacity=".6"/><stop offset="1" stop-color="#fffaf0" stop-opacity="0"/></radialGradient></defs>'
            f'<rect x="1" y="1" width="98" height="138" rx="8.5" fill="url(#p)" stroke="{edge}" stroke-width="1.6"/>'
            f'{spots}<rect x="1" y="1" width="98" height="138" rx="8.5" fill="url(#v)"/><rect x="1" y="1" width="98" height="138" rx="8.5" fill="url(#hi)"/>'
            '<rect x="2.6" y="2.6" width="94.8" height="134.8" rx="7.4" fill="none" stroke="#fff6dc" stroke-opacity=".5" stroke-width="1"/>')
    save(name, w, h, body, scale=2.4)


# ── Cloth frame and fill: notched (concave) corners, double gold line, a diamond in each notch ──
# 9-slice with 88-unit margins on a 320 box; the fill is the same shape for the felt mask.
CM, R_OUT, R_IN = 88, 64, 75


def corner_paths():
    o = math.sqrt(R_OUT ** 2 - 16)
    i = math.sqrt(R_IN ** 2 - 169)
    return (f'<path d="M4 {CM}V{o:.2f}A{R_OUT} {R_OUT} 0 0 0 {o:.2f} 4H{CM}" fill="none" stroke="{LINE}" stroke-width="3"/>'
            f'<path d="M13 {CM}V{i:.2f}A{R_IN} {R_IN} 0 0 0 {i:.2f} 13H{CM}" fill="none" stroke="{LINE}" stroke-width="1.6" stroke-opacity=".6"/>'
            f'<path d="M22 12 28 22 22 32 16 22Z" transform="rotate(-45 22 22)" fill="{LINE}"/>')


def cloth():
    s = 320
    edges = (f'<g fill="none" stroke="{LINE}"><path d="M{CM} 4H{s - CM}M4 {CM}V{s - CM}M{s - 4} {CM}V{s - CM}M{CM} {s - 4}H{s - CM}" stroke-width="3"/>'
             f'<path d="M{CM} 13H{s - CM}M13 {CM}V{s - CM}M{s - 13} {CM}V{s - CM}M{CM} {s - 13}H{s - CM}" stroke-width="1.6" stroke-opacity=".6"/></g>')
    uses = (f'<use xlink:href="#k"/><use xlink:href="#k" transform="matrix(-1 0 0 1 {s} 0)"/>'
            f'<use xlink:href="#k" transform="matrix(1 0 0 -1 0 {s})"/><use xlink:href="#k" transform="matrix(-1 0 0 -1 {s} {s})"/>')
    save('cloth_frame.svg', s, s, f'<defs><g id="k">{corner_paths()}</g></defs>{uses}{edges}')
    r = R_OUT - 2
    fill = (f'M{r} 0H{s - r}A{r} {r} 0 0 0 {s} {r}V{s - r}A{r} {r} 0 0 0 {s - r} {s}H{r}'
            f'A{r} {r} 0 0 0 0 {s - r}V{r}A{r} {r} 0 0 0 {r} 0Z')
    save('cloth_fill.svg', s, s, f'<path d="{fill}" fill="#fff"/>')
    # Hand cartouche: the same notched top corners and side lines, open at the bottom.
    hand = (f'<defs><g id="k">{corner_paths()}</g></defs><use xlink:href="#k"/><use xlink:href="#k" transform="matrix(-1 0 0 1 {s} 0)"/>'
            f'<g fill="none" stroke="{LINE}"><path d="M{CM} 4H{s - CM}M4 {CM}V{s}M{s - 4} {CM}V{s}" stroke-width="3"/>'
            f'<path d="M{CM} 13H{s - CM}M13 {CM}V{s}M{s - 13} {CM}V{s}" stroke-width="1.6" stroke-opacity=".6"/></g>')
    save('hand_frame.svg', s, s, hand)
    # Hand mask: inside the inner gold line (13 in), the notches of the hand frame above and of the
    # cloth below cut by circles round the box corners (`NoirHandMask`, 9-slice, margins 88).
    q = math.sqrt(R_IN ** 2 - 13 ** 2)
    inner = (f'M{q:.2f} 13H{s - q:.2f}A{R_IN} {R_IN} 0 0 0 {s - 13} {q:.2f}V{s - q:.2f}A{R_IN} {R_IN} 0 0 0 {s - q:.2f} {s - 13}'
             f'H{q:.2f}A{R_IN} {R_IN} 0 0 0 13 {s - q:.2f}V{q:.2f}A{R_IN} {R_IN} 0 0 0 {q:.2f} 13Z')
    save('hand_fill.svg', s, s, f'<path d="{inner}" fill="#fff"/>')


# ── Title plate: dark plaque with pointed ends and a gold edge (9-slice, 36-unit side margins) ──
def title_plate():
    w, h, tip = 240, 76, 30
    outer = f'M{tip} 2H{w - tip}L{w - 2} {h / 2}L{w - tip} {h - 2}H{tip}L2 {h / 2}Z'
    inner = f'M{tip + 3} 8H{w - tip - 3}L{w - 9} {h / 2}L{w - tip - 3} {h - 8}H{tip + 3}L9 {h / 2}Z'
    body = (f'<defs>{GOLD}<linearGradient id="d" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#14232a"/><stop offset="1" stop-color="#05080a"/></linearGradient></defs>'
            f'<path d="{outer}" fill="url(#d)" stroke="url(#gold)" stroke-width="3"/>'
            f'<path d="{inner}" fill="none" stroke="{LINE}" stroke-opacity=".3" stroke-width="1.4"/>')
    save('title_plate.svg', w, h, body)


# ── Seat ring: an ellipse ring around the acting player's card (radial timer; white, tinted gold) ──
# ── Crest over the cloth frame and the gold sparks above and below the packet ──
def crest():
    body = (f'<g fill="{LINE}"><path d="M132 4 146 20 132 36 118 20Z"/><path d="M132 13 139 20 132 27 125 20Z" fill="#0e2a2b"/>'
            '<circle cx="104" cy="17" r="3.2"/><circle cx="160" cy="17" r="3.2"/></g>'
            f'<g fill="none" stroke="{LINE}" stroke-width="2"><path d="M4 13C40 13 80 24 112 24M260 13C224 13 184 24 152 24"/></g>')
    save('crest.svg', 264, 40, body)


def spark():
    body = ('<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f8e8b0" stop-opacity="0"/>'
            '<stop offset=".55" stop-color="#f1d897"/><stop offset="1" stop-color="#d9b366" stop-opacity="0"/></linearGradient></defs>'
            '<rect x="20.6" y="0" width="2.8" height="92" fill="url(#g)"/><path d="M22 18 26 34 22 50 18 34Z" fill="#f8e8b0"/>'
            '<path d="M10 34 22 31.2 34 34 22 36.8Z" fill="#f1d897"/>')
    save('spark.svg', 44, 92, body)


# ── Side lattice of the cloth: diagonal gold lines fading out from the frame edge ──
def lattice():
    w, h = 150, 420
    lines = []
    for i in range(-30, 30):
        x = i * 28
        lines.append(f'M{x} 0 L{x + h} {h}')
        lines.append(f'M{x + h} 0 L{x} {h}')
    body = ('<defs><radialGradient id="f" cx="0" cy=".5" r="1" gradientTransform="translate(0 .5) scale(1 .5) translate(0 -.5)">'
            '<stop offset="0" stop-color="#d9b366" stop-opacity=".2"/><stop offset=".7" stop-color="#d9b366" stop-opacity=".05"/>'
            '<stop offset="1" stop-color="#d9b366" stop-opacity="0"/></radialGradient></defs>'
            f'<path d="{" ".join(lines)}" stroke="url(#f)" stroke-width="1.6"/>')
    save('cloth_lattice.svg', w, h, body)


# ── Two-card icon for the card counts (white, tinted) ──
def cards_icon():
    body = ('<path d="M7 19 20 14l1.8 4.6-8.8 3.2 7.6 21.4-4.2 1.6z" fill="#fff" fill-opacity=".7"/>'
            '<g transform="rotate(8 31 26)"><rect x="19" y="7" width="24" height="36" rx="4" fill="#fff"/>'
            '<path d="M31 18 36 25 31 32 26 25Z" fill="#0b1a1d"/></g>')
    save('cards_icon.svg', 48, 48, body)


card_back()
card_paper('card_paper_plain.svg', [(0, '#f8eed6'), (.46, '#eddcb6'), (1, '#dcc497')], '#a88550')
title_plate()
cloth()
crest()
spark()
lattice()
cards_icon()
