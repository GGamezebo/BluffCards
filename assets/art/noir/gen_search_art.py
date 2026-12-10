"""Draws the search-screen art of the noir club: ornate cards, figure silhouettes, art-deco city.

Run from this folder: python gen_search_art.py  (writes the SVGs next to it; fixed seed, same output).
"""
import math
import random

GOLD = '<linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff1c2"/><stop offset=".3" stop-color="#e2b85e"/><stop offset=".55" stop-color="#9a6a28"/><stop offset=".8" stop-color="#f0d083"/><stop offset="1" stop-color="#b8863a"/></linearGradient>'


def corner(stroke):
    return (f'<g id="corner" fill="none" stroke="{stroke}" stroke-linecap="round">'
            '<path d="M16 46 V24 Q16 16 24 16 H46" stroke-width="1.6"/>'
            '<path d="M22 38 Q22 22 38 22" stroke-width="1"/>'
            '<path d="M27 27 l5 -5 l5 5 l-5 5z" fill="url(#gold)" stroke="none"/>'
            '<circle cx="46" cy="16" r="1.6" fill="url(#gold)" stroke="none"/>'
            '<circle cx="16" cy="46" r="1.6" fill="url(#gold)" stroke="none"/></g>')


def card(path, paper_stops, edge, border_w, ray_color, ray_alpha):
    w, h = 180, 252
    rays = []
    for i in range(48):
        a = math.radians(i * 7.5)
        rays.append(f'M90 150 L{90 + 260 * math.cos(a):.1f} {150 + 260 * math.sin(a):.1f}')
    stops = ''.join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in paper_stops)
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{w * 2}" height="{h * 2}" viewBox="0 0 {w} {h}"><defs>{GOLD}'
           f'<radialGradient id="paper" cx=".5" cy=".42" r=".75">{stops}</radialGradient>'
           '<radialGradient id="vig" cx=".5" cy=".45" r=".72"><stop offset=".55" stop-color="#3a2408" stop-opacity="0"/><stop offset="1" stop-color="#3a2408" stop-opacity=".45"/></radialGradient>'
           '<clipPath id="in"><rect x="16" y="16" width="148" height="220" rx="4"/></clipPath>'
           f'{corner("url(#gold)")}</defs>'
           f'<rect x="1.5" y="1.5" width="177" height="249" rx="12" fill="url(#paper)" stroke="{edge}" stroke-width="1.5"/>'
           f'<path clip-path="url(#in)" d="{" ".join(rays)}" stroke="{ray_color}" stroke-opacity="{ray_alpha}" stroke-width="1.3"/>'
           '<rect x="1.5" y="1.5" width="177" height="249" rx="12" fill="url(#vig)"/>'
           f'<rect x="8" y="8" width="164" height="236" rx="8" fill="none" stroke="url(#gold)" stroke-width="{border_w}"/>'
           '<rect x="13.5" y="13.5" width="153" height="225" rx="5" fill="none" stroke="#8a6226" stroke-opacity=".7" stroke-width=".9"/>'
           '<use xlink:href="#corner"/><use xlink:href="#corner" transform="matrix(-1 0 0 1 180 0)"/>'
           '<use xlink:href="#corner" transform="matrix(1 0 0 -1 0 252)"/><use xlink:href="#corner" transform="matrix(-1 0 0 -1 180 252)"/>'
           '<path d="M74 244 h32 M90 239 l4 5 l-4 5 l-4 -5z" stroke="url(#gold)" fill="url(#gold)" stroke-width="1"/>'
           '</svg>')
    open(path, 'w', encoding='utf-8').write(svg)


# Figures: white (tinted in Godot), mid-grey accents read as lighter cloth / pearls after tinting.
SHOULDERS = 'M2 200 C6 160 28 146 50 140 L78 140 C100 146 122 160 126 200 Z'
FIGURES = {
    'fedora': (SHOULDERS
               + '|M55 104 C57 122 55 132 48 141 L80 141 C73 132 71 122 73 104 Z|M64 70 m-21 0 a21 25 0 1 0 42 0 a21 25 0 1 0 -42 0'
               + '|M38 64 C38 38 48 30 64 30 C80 30 90 38 90 64 Z|M64 64 m-40 0 a40 8 0 1 0 80 0 a40 8 0 1 0 -80 0',
               '<path d="M54 140 L64 172 L74 140 Z" fill="#a8a39a"/><path d="M61 146 h6 l2 26 l-5 7 l-5 -7z" fill="#fff"/>'
               '<path d="M40 56 C52 60 76 60 88 56 L88 61 C76 65 52 65 40 61Z" fill="#8f8a82"/>'
               '<path d="M50 141 L62 176 M78 141 L66 176 M36 150 L50 141 M92 150 L78 141" stroke="#c9c2b4" stroke-width="1.6" fill="none"/>'),
    'lady': ('M14 200 C18 166 36 152 54 148 L74 148 C92 152 110 166 114 200 Z'
             + '|M57 112 C58 130 56 140 52 149 L76 149 C72 140 70 130 71 112 Z|M64 84 m-19 0 a19 24 0 1 0 38 0 a19 24 0 1 0 -38 0'
             + '|M40 96 C34 70 42 52 64 50 C86 52 94 70 88 96 C84 82 78 74 64 72 C50 74 44 82 40 96 Z'
             + '|M36 60 C36 36 50 28 66 28 C84 28 94 38 96 56 C80 50 52 50 36 60 Z|M30 60 C46 50 86 48 104 58 C90 64 50 66 30 60 Z',
             ''.join(f'<circle cx="{64 + 17 * math.cos(math.radians(a)):.1f}" cy="{150 + 9 * math.sin(math.radians(a)):.1f}" r="2.6" fill="#b8b2a6"/>' for a in range(20, 170, 15))),
    'bowler': (SHOULDERS
               + '|M55 108 C57 124 55 134 48 141 L80 141 C73 134 71 124 73 108 Z|M64 76 m-20 0 a20 24 0 1 0 40 0 a20 24 0 1 0 -40 0'
               + '|M42 62 C42 40 50 34 64 34 C78 34 86 40 86 62 Z|M64 62 m-30 0 a30 6 0 1 0 60 0 a30 6 0 1 0 -60 0',
               '<path d="M52 140 L64 160 L76 140 Z" fill="#a8a39a"/><path d="M58 142 l6 6 l6 -6 l-6 -3z" fill="#fff"/>'
               '<path d="M86 118 q12 -4 20 -2" stroke="#fff" stroke-width="3" fill="none"/>'
               '<path d="M50 141 L62 176 M78 141 L66 176 M36 150 L50 141 M92 150 L78 141" stroke="#c9c2b4" stroke-width="1.6" fill="none"/>'),
}
for name, (paths, accent) in FIGURES.items():
    body = ''.join(f'<path d="{p}"/>' for p in paths.split('|'))
    open(f'figure_{name}.svg', 'w', encoding='utf-8').write(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="400" viewBox="0 0 128 200"><g fill="#fff">{body}</g>{accent}</svg>')

card('card_paper.svg', [(0, '#f6ebcf'), (.6, '#e2cfa3'), (1, '#b99a63')], '#6a4a1c', 2.4, '#7a5a2a', .2)
card('card_gold.svg', [(0, '#fff0b8'), (.5, '#eac46a'), (1, '#a8752c')], '#5a3a10', 4.2, '#fff5d0', .35)

# Art-deco city: far + near layers, window lights split into two sets that twinkle out of phase.
rng = random.Random(7)
W, H = 1440, 560


def tower(x, w, top, steps, spire):
    pts = [(x, H)]
    cur_x, cur_w, cur_top = x, w, top
    pts.append((x, top))
    path = f'M{x} {H} V{top}'
    inset = w * 0.14
    for s in range(steps):
        path += f' H{cur_x + inset:.1f} V{cur_top - 26:.1f}'
        cur_x += inset
        cur_w -= 2 * inset
        cur_top -= 26
    if spire:
        mid = cur_x + cur_w / 2
        path += f' H{mid - 5:.1f} L{mid:.1f} {cur_top - spire:.1f} L{mid + 5:.1f} {cur_top}'
    path += f' H{cur_x + cur_w:.1f}'
    for s in range(steps):
        cur_x -= inset
        cur_w += 2 * inset
        cur_top += 26
        path += f' V{cur_top:.1f} H{cur_x + cur_w:.1f}'
    path += f' V{H} Z'
    return path


def layer(name, count, hmin, hmax, wmin, wmax, color, lights):
    paths, wins = [], [[], []]
    x = -20
    while x < W:
        w = rng.uniform(wmin, wmax)
        top = H - rng.uniform(hmin, hmax)
        steps = rng.choice([0, 1, 2, 2, 3])
        spire = rng.choice([0, 0, 40, 70]) if steps else 0
        paths.append(tower(x, w, top, steps, spire))
        if lights:
            for wy in range(int(top) + 14, H - 10, 16):
                for wx in range(int(x + 8), int(x + w - 10), 12):
                    if rng.random() < 0.32:
                        wins[rng.randrange(2)].append(f'M{wx} {wy}h5v8h-5z')
        x += w + rng.uniform(-6, 14)
    open(f'{name}.svg', 'w', encoding='utf-8').write(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><path fill="{color}" d="{" ".join(paths)}"/></svg>')
    for i, set_ in enumerate(wins if lights else []):
        open(f'{name}_lights_{"ab"[i]}.svg', 'w', encoding='utf-8').write(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><path fill="#ffd77a" d="{" ".join(set_)}"/></svg>')


layer('city_far', 0, 260, 470, 50, 110, '#2b5b5c', False)
layer('city_near', 0, 140, 380, 70, 150, '#143537', True)

open('sparkle.svg', 'w', encoding='utf-8').write(
    '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 48 48"><defs><radialGradient id="g"><stop offset="0" stop-color="#fff"/><stop offset=".4" stop-color="#ffe9a8" stop-opacity=".6"/><stop offset="1" stop-color="#ffd77a" stop-opacity="0"/></radialGradient></defs>'
    '<circle cx="24" cy="24" r="14" fill="url(#g)"/><path d="M24 0 L27 21 L48 24 L27 27 L24 48 L21 27 L0 24 L21 21 Z" fill="#fff8e0"/></svg>')
