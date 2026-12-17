"""Draws the game-table art of the noir club that is still in use: the face outline the card backs
are fitted to (`card_paper_plain.svg`, `prep_card_backs.py`) and the two-card count icon.

Run from this folder: python gen_table_art.py  (writes the SVGs next to it; same output every run).
"""


def save(name, w, h, body, view=None, scale=1.0):
    vw, vh = view or (w, h)
    open(name, 'w', encoding='utf-8').write(
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{w * scale:g}" height="{h * scale:g}" viewBox="0 0 {vw} {vh}">{body}</svg>')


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


# ── Two-card icon for the card counts (white, tinted) ──
def cards_icon():
    body = ('<path d="M7 19 20 14l1.8 4.6-8.8 3.2 7.6 21.4-4.2 1.6z" fill="#fff" fill-opacity=".7"/>'
            '<g transform="rotate(8 31 26)"><rect x="19" y="7" width="24" height="36" rx="4" fill="#fff"/>'
            '<path d="M31 18 36 25 31 32 26 25Z" fill="#0b1a1d"/></g>')
    save('cards_icon.svg', 48, 48, body)


card_paper('card_paper_plain.svg', [(0, '#f8eed6'), (.46, '#eddcb6'), (1, '#dcc497')], '#a88550')
cards_icon()
