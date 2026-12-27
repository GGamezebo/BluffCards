"""Renders of «Контракты дня» (contracts/*.webp): the sealed letter on velvet, its seal, the chest shut and open.
blender -b --factory-startup -P assets/art/noir/render_contracts.py -- <out dir> [letter|seal|icon|chest_shut|chest_open] [samples]
Then `python -I assets/art/noir/pack_contracts.py <out dir>` cuts and packs them."""
import math
import random
import sys
from math import cos, pi, sin
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = Path(ARGS[0]).resolve()
ONLY = ARGS[1] if len(ARGS) > 1 else ""
SAMPLES = int(ARGS[2]) if len(ARGS) > 2 else 220
ART = Path(__file__).resolve().parent


# ---- materials

def material(name, color, rough=0.5, metal=0.0, bump=0.0, scale=40.0, sheen=0.0, coat=0.0, emit=0.0, vary=0.0, detail=6.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    rgba = (*color, 1.0)
    b.inputs["Base Color"].default_value = rgba
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Sheen Weight"].default_value = sheen
    b.inputs["Sheen Roughness"].default_value = 0.35
    b.inputs["Sheen Tint"].default_value = (0.35, 1.0, 0.75, 1.0)
    if emit:
        b.inputs["Emission Color"].default_value = rgba
        b.inputs["Emission Strength"].default_value = emit
    if bump or vary:
        co = nt.nodes.new("ShaderNodeTexCoord")
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        nt.links.new(co.outputs["Object"], n.inputs["Vector"])
        if bump:
            bp = nt.nodes.new("ShaderNodeBump")
            bp.inputs["Strength"].default_value = bump
            bp.inputs["Distance"].default_value = 0.02
            nt.links.new(n.outputs[0], bp.inputs["Height"])
            nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
        if vary:
            ramp = nt.nodes.new("ShaderNodeValToRGB")
            ramp.color_ramp.elements[0].position = 0.3
            ramp.color_ramp.elements[1].position = 0.7
            ramp.color_ramp.elements[0].color = (*[c * (1 - vary) for c in color], 1)
            ramp.color_ramp.elements[1].color = (*[min(1, c * (1 + vary)) for c in color], 1)
            nt.links.new(n.outputs[0], ramp.inputs["Fac"])
            nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    return m


def picture(name, path):
    m = material(name, (1, 1, 1), rough=0.42)
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(str(path))
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


# ---- shapes

def add(name, bm, mat, smooth=True, bevel=0.0, seg=3):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if mat:
        me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    if bevel:
        mod = o.modifiers.new("b", "BEVEL")
        mod.width, mod.segments, mod.limit_method, mod.angle_limit = bevel, seg, "ANGLE", 0.6
        mod.harden_normals = True
    return o


def lathe(name, profile, mat, seg=96, wobble=None):
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = []
        for i in range(seg):
            a = 2 * pi * i / seg
            k = wobble(a, r) if wobble else 1.0
            ring.append(bm.verts.new((r * k * cos(a), r * k * sin(a), z)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return add(name, bm, mat)


def plate(name, pts, thick, mat, bevel=0.01, seg=3):
    """A flat shape in XY, `thick` high along Z."""
    bm = bmesh.new()
    low = [bm.verts.new((x, y, 0)) for x, y in pts]
    face = bm.faces.new(low)
    top = bmesh.ops.extrude_face_region(bm, geom=[face])["geom"]
    bmesh.ops.translate(bm, vec=(0, 0, thick), verts=[g for g in top if isinstance(g, bmesh.types.BMVert)])
    return add(name, bm, mat, bevel=bevel, seg=seg)


def box(name, size, at, mat, bevel=0.02):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    o = add(name, bm, mat, bevel=bevel)
    o.location = at
    return o


def tube(name, pts, radius, mat, closed=False, taper=True):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", radius, 3
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        t = i / max(1, len(pts) - 1)
        sp.points[i].co = (*p, 1)
        sp.points[i].radius = 1.0 if closed or not taper else 0.35 + 0.9 * sin(pi * min(1, t * 0.85 + 0.12))
    sp.use_cyclic_u = closed
    cu.materials.append(mat)
    o = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(o)
    return o


def group(name, objects, matrix):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    for o in objects:
        o.parent = e
    e.matrix_world = matrix
    return e


def spade(size, steps=18):
    def bez(a, b, c, d):
        return [tuple((1 - t) ** 3 * a[k] + 3 * (1 - t) ** 2 * t * b[k] + 3 * (1 - t) * t * t * c[k] + t ** 3 * d[k] for k in (0, 1))
                for t in [i / steps for i in range(steps)]]
    right = bez((0, 21), (6, 10), (19, 4), (19, -7)) + bez((19, -7), (19, -15), (9, -18), (2.6, -11)) + bez((2.6, -11), (3, -17), (5, -20), (9, -23))
    pts = right + [(9, -23), (-9, -23)] + [(-x, y) for x, y in reversed(right[1:])]
    return [(x * size / 21, y * size / 21) for x, y in pts]


def scroll(x, y, r, turn, way, up=0.0, turns=1.35, n=40):
    """A filigree curl: a spiral with a long tail."""
    out = []
    for i in range(n + 1):
        t = i / n
        a = turn + way * t * turns * 2 * pi
        k = r * (1 - t) ** 0.9
        out.append((x + k * cos(a), y + k * sin(a), up))
    return out


def light(kind, at, energy, color, size=1.0, target=None):
    d = bpy.data.lights.new(kind, kind)
    d.energy, d.color = energy, color
    if kind == "AREA":
        d.size = size
    else:
        d.shadow_soft_size = size
    o = bpy.data.objects.new(kind, d)
    bpy.context.collection.objects.link(o)
    o.location = at
    if target is not None:
        o.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return o


def stage(size, eye, target, lens, clear):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = SAMPLES
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 8
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "OPTIX"
        s.cycles.device = "GPU"
    except Exception as error:  # A machine without the card renders on the processor.
        print("GPU off:", error)
    s.render.resolution_x, s.render.resolution_y = size
    s.render.film_transparent = clear
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "AgX"
    for look in ("AgX - Medium High Contrast", "Medium High Contrast"):
        try:
            s.view_settings.look = look
            break
        except TypeError:
            pass
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    cam.data.lens = lens
    cam.location = eye
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    s.camera = cam
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.012, 0.03, 0.032, 1)
    bg.inputs[1].default_value = 1.0


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(7)


def render(name):
    bpy.context.scene.render.filepath = str(OUT / name)
    bpy.ops.render.render(write_still=True)


# ---- the letter

GOLD = dict(color=(0.86, 0.55, 0.2), rough=0.24, metal=1.0)


def velvet():
    bm = bmesh.new()
    nx, ny = 420, 260
    grid = []
    for j in range(ny):
        row = []
        for i in range(nx):
            x, y = -5.2 + 10.4 * i / (nx - 1), -3.0 + 7.5 * j / (ny - 1)
            q = Vector((x * 0.36, y * 0.5, 3.1))
            run = y * 3.1 + 1.5 * noise.noise(q) * 2 + 0.75 * sin(x * 0.62 + 0.8)
            soft = noise.noise(Vector((x * 0.3, y * 0.35, 9)))
            fold = 0.5 + 0.5 * sin(run)
            z = (0.3 + 0.16 * noise.noise(q * 1.7)) * fold ** 1.6 + 0.34 * soft + 0.07 * sin(run * 2.3 + x * 1.3)
            z -= 0.55 * math.exp(-((x - 0.0) ** 2 / 5.5 + (y - 0.5) ** 2 / 1.6))
            row.append(bm.verts.new((x, y, z - 0.35)))
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for i in range(nx - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    return add("velvet", bm, material("velvet", (0.002, 0.045, 0.031), rough=0.7, sheen=0.6, bump=0.2, scale=150.0))


ENVELOPE = Matrix.Translation((-0.18, 0.55, 1.2)) @ Matrix.Rotation(math.radians(66), 4, "X") @ Matrix.Rotation(math.radians(8), 4, "Z")
SEAL_AT = Matrix.Translation((0, -0.02, 0.127)) @ Matrix.Scale(0.8, 4)


def envelope(holdout=False):
    paper = material("paper", (0.68, 0.51, 0.31), rough=0.72, bump=0.35, scale=34.0, vary=0.09, detail=9.0)
    fold = material("fold", (0.75, 0.57, 0.36), rough=0.7, bump=0.35, scale=34.0, vary=0.09, detail=9.0)
    w, h = 2.05, 1.22
    parts = [plate("back", [(-w, -h), (w, -h), (w, h), (-w, h)], 0.045, paper, 0.02)]
    side = [(-w, -h), (-0.18, -0.05), (-0.1, 0.0), (-0.18, 0.05), (-w, h)]
    parts.append(plate("left", side, 0.014, paper, 0.006))
    parts.append(plate("right", [(-x, y) for x, y in reversed(side)], 0.014, paper, 0.006))
    parts.append(plate("bottom", [(-w, -h), (w, -h), (0.16, 0.1), (0.0, 0.17), (-0.16, 0.1)], 0.014, fold, 0.012))
    curve = [(-w, h), (-w + 0.05, h - 0.13)]
    curve += [(-w + 0.05 + (w - 0.35) * t, h - 0.13 - 1.08 * t ** 0.94) for t in [i / 14 for i in range(1, 15)]]
    tip = [(0.3 * sin(a), h - 1.21 - 0.12 * cos(a)) for a in [-pi / 2 + pi * i / 10 for i in range(1, 10)]]
    flap = curve + tip + [(-x, y) for x, y in reversed(curve)]
    parts.append(plate("flap", flap, 0.026, fold, 0.012))
    for o, z in zip(parts, (0, 0.05, 0.05, 0.075, 0.1)):
        o.location.z = z
    return group("envelope", parts, ENVELOPE)


def seal():
    wax = material("wax", (0.27, 0.006, 0.012), rough=0.27, coat=0.55, bump=0.12, scale=9.0)
    gold = material("seal_gold", **GOLD, bump=0.15, scale=30.0)
    edge = lambda a, r: 1 + (0.035 * sin(3 * a + 0.6) + 0.028 * sin(5 * a + 2.1) + 0.014 * sin(9 * a)) * min(1, r / 0.5) ** 3
    disc = lathe("wax", [(0.62, 0), (0.655, 0.03), (0.66, 0.075), (0.62, 0.115), (0.56, 0.13), (0.5, 0.118), (0.47, 0.085), (0.455, 0.066), (0.44, 0.062),
        (0.43, 0.07), (0.415, 0.07), (0.405, 0.06), (0.2, 0.058), (0.01, 0.058)], wax, 160, edge)
    pip = plate("pip", spade(0.27), 0.05, gold, 0.016, 4)
    pip.location = (0, 0.01, 0.05)
    return group("seal", [disc, pip], ENVELOPE @ SEAL_AT @ Matrix.Rotation(math.radians(-6), 4, "Z"))


def candle():
    brass = material("brass", (0.74, 0.4, 0.12), rough=0.22, metal=1.0, bump=0.04, scale=12)
    prof = [(0.62, 0), (0.64, 0.04), (0.64, 0.13), (0.58, 0.18), (0.55, 0.2), (0.55, 0.27), (0.42, 0.33), (0.27, 0.42), (0.2, 0.56), (0.18, 0.72),
        (0.2, 0.84), (0.28, 0.9), (0.3, 0.95), (0.26, 1.0), (0.42, 1.07), (0.5, 1.12), (0.5, 1.16), (0.4, 1.17), (0.24, 1.19), (0.24, 1.33), (0.2, 1.35), (0.02, 1.35)]
    body = lathe("candle", prof, brass)
    flame = lathe("flame", [(0.012, 0), (0.05, 0.05), (0.062, 0.11), (0.042, 0.2), (0.016, 0.29), (0.003, 0.34)], material("flame", (1.0, 0.33, 0.045), emit=9))
    flame.location.z = 1.37
    group("lamp", [body, flame], Matrix.Translation((-3.02, 0.75, -0.04)))
    light("POINT", (-3.02, 0.55, 1.75), 46, (1.0, 0.5, 0.18), 0.09)


def cards():
    face = picture("back", ART / "backs" / "art_deco.png")
    rim = material("card_rim", (0.8, 0.6, 0.3), rough=0.35, metal=0.7)
    for i, (x, y, z, turn) in enumerate([(2.0, 1.32, 1.42, -16), (2.42, 1.2, 1.28, -28), (2.82, 1.08, 1.06, -41)]):
        w, h, r = 0.62, 0.885, 0.09
        pts = []
        for cx, cy, a0 in ((w - r, h - r, 0), (-w + r, h - r, 90), (-w + r, -h + r, 180), (w - r, -h + r, 270)):
            pts += [(cx + r * cos(math.radians(a0 + k * 15)), cy + r * sin(math.radians(a0 + k * 15))) for k in range(7)]
        card = plate(f"card{i}", pts, 0.02, rim, 0.006)
        bm = bmesh.new()
        vs = [bm.verts.new((px * 0.985, py * 0.985, 0.0225)) for px, py in pts]
        f = bm.faces.new(vs)
        uv = bm.loops.layers.uv.new()
        for loop in f.loops:
            loop[uv].uv = (0.5 + loop.vert.co.x / (2 * w), 0.5 + loop.vert.co.y / (2 * h))
        top = add(f"face{i}", bm, face)
        group(f"c{i}", [card, top], Matrix.Translation((x, y - i * 0.05, z)) @ Matrix.Rotation(math.radians(66), 4, "X") @ Matrix.Rotation(math.radians(turn), 4, "Z"))


def pen():
    black = material("lacquer", (0.006, 0.006, 0.008), rough=0.1, coat=1.0)
    gold = material("pen_gold", **GOLD, bump=0.02, scale=20)
    parts = [
        lathe("grip", [(0.085, 0.42), (0.105, 0.5), (0.118, 0.8), (0.13, 1.08), (0.13, 1.1)], black),
        lathe("collar", [(0.09, 0.36), (0.115, 0.38), (0.12, 0.42), (0.105, 0.45), (0.12, 0.48), (0.1, 0.5)], gold),
        lathe("ring", [(0.13, 1.08), (0.165, 1.09), (0.165, 1.13), (0.15, 1.15), (0.15, 1.36), (0.168, 1.38), (0.168, 1.43), (0.14, 1.44)], gold),
        lathe("cap", [(0.15, 1.44), (0.166, 1.46), (0.168, 2.0), (0.155, 2.72), (0.15, 2.76)], black),
        lathe("end", [(0.15, 2.76), (0.166, 2.77), (0.166, 2.82), (0.15, 2.84), (0.16, 2.87), (0.14, 2.93), (0.08, 2.99), (0.01, 3.01)], gold),
    ]
    for i in range(10):  # Beads of the ring.
        a = 2 * pi * i / 10
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.034)
        o = add("bead", bm, gold)
        o.location = (0.15 * cos(a), 0.15 * sin(a), 1.255)
        parts.append(o)
    nib = bmesh.new()
    rows = []
    for i in range(15):
        t = i / 14
        z = -0.08 + 0.48 * t
        half = 0.006 + 0.115 * sin(min(1, t * 1.25) * pi / 2) ** 1.5 * (1 - 0.35 * max(0, t - 0.7) / 0.3)
        rows.append([nib.verts.new((half * sin(a), -0.075 * cos(a) + 0.03, z)) for a in [-1.35 + 2.7 * k / 12 for k in range(13)]])
    for a, b in zip(rows, rows[1:]):
        for k in range(12):
            nib.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    n = add("nib", nib, gold)
    n.modifiers.new("s", "SOLIDIFY").thickness = 0.012
    parts.append(n)
    parts.append(tube("slit", [(0, -0.049, -0.06), (0, -0.05, 0.2)], 0.004, black, taper=False))
    start, end = Vector((0.0, -1.42, 0.27)), Vector((2.75, -0.72, 0.62))
    turn = (end - start).to_track_quat("Z", "Y").to_matrix().to_4x4()
    group("pen", parts, Matrix.Translation(start) @ turn @ Matrix.Rotation(math.radians(200), 4, "Z"))


def letter_stage(clear=False):
    stage((1440, 720), (0, -9.4, 3.15), (0.0, 0.3, 0.98), 50, clear)
    light("AREA", (-3.6, -4.8, 6.4), 640, (1.0, 0.8, 0.55), 1.7, (0, 0.4, 1))
    light("AREA", (5.0, -1.5, 5.0), 170, (0.55, 0.95, 0.85), 3.0, (0.6, 0.6, 0.6))
    light("AREA", (0.5, 5.0, 4.2), 260, (0.25, 0.85, 0.66), 4.0, (0, 0.3, 0.4))


def letter():
    """One picture per layer of the parallax. The whole scene stands there every time: what is not in the
    layer is hidden from the camera only, so its shadows and reflections stay."""
    reset()
    layers = {}
    for name, makers in (("back", (velvet, candle)), ("cards", (cards,)), ("envelope", (envelope,)), ("pen", (pen,))):
        before = set(bpy.data.objects)
        for make in makers:
            make()
        layers[name] = [o for o in bpy.data.objects if o not in before and o.type in ("MESH", "CURVE")]
    letter_stage(True)
    for name in layers:
        for other, objects in layers.items():
            for o in objects:
                o.visible_camera = other == name
        render(f"letter_{name}.png")


def icon():
    """The small letter of the row in the menu and on the result."""
    reset()
    envelope(), seal()
    letter_stage(True)
    render("icon.png")


def seal_only():
    reset()
    seal()
    letter_stage(True)
    light("POINT", (-3.02, 0.55, 1.75), 46, (1.0, 0.5, 0.18), 0.09)
    render("seal.png")


# ---- the chest

def chest(open_lid):
    reset()
    green = material("lacquer_green", (0.004, 0.05, 0.04), rough=0.28, coat=0.6, bump=0.06, scale=18, vary=0.3)
    gold = material("gold", **GOLD, bump=0.06, scale=16)
    brushed = material("brushed", (0.95, 0.63, 0.25), rough=0.42, metal=0.85, bump=0.04, scale=16)
    dark = material("dark", (0.004, 0.006, 0.006), rough=0.9)
    W, D, H = 1.45, 0.86, 0.98
    t = 0.09
    body = []
    if open_lid:  # A real box: walls and a floor of coins.
        for size, at in (((2 * W, t, H), (0, -D + t / 2, H / 2)), ((2 * W, t, H), (0, D - t / 2, H / 2)),
                ((t, 2 * D, H), (-W + t / 2, 0, H / 2)), ((t, 2 * D, H), (W - t / 2, 0, H / 2)), ((2 * W, 2 * D, t), (0, 0, t / 2))):
            body.append(box("wall", size, at, green, 0.01))
    else:
        body.append(box("body", (2 * W, 2 * D, H), (0, 0, H / 2), green, 0.02))
    e = 0.075
    for z in (0.05, H - 0.05):
        body.append(box("band", (2 * W + 0.1, e, 0.13), (0, -D - 0.012, z), gold))
        body.append(box("band", (e, 2 * D + 0.1, 0.13), (-W - 0.012, 0, z), gold))
        body.append(box("band", (e, 2 * D + 0.1, 0.13), (W + 0.012, 0, z), gold))
        body.append(box("band", (2 * W + 0.1, e, 0.13), (0, D + 0.012, z), gold))
    for x in (-W, W):
        for y in (-D, D):
            body.append(box("post", (0.15, 0.15, H), (x, y, H / 2), gold))
            body.append(box("foot", (0.3, 0.3, 0.16), (x, y, -0.04), gold, 0.04))

    def front(points, r=0.017):
        return tube("fil", [(x, -D - 0.006, z) for x, z, _ in points], r, gold)

    def flank(points, r=0.017):
        return tube("fil", [(-W - 0.006, x, z) for x, z, _ in points], r, gold)

    def ornament(put, cx, cz, k, flip=1):
        out = []
        for sx in (-1, 1):
            for sz in (-1, 1):
                out.append(put(scroll(cx + sx * 0.2 * k, cz + sz * 0.13 * k, 0.17 * k, pi / 2 + sx * pi / 2, -sx * sz)))
                out.append(put(scroll(cx + sx * 0.43 * k, cz + sz * 0.05 * k, 0.12 * k, pi / 2 + sx * pi / 2, sx * sz, turns=1.1)))
        return out

    for cx in (-0.86, 0.86):
        body += ornament(front, cx, H / 2, 0.92)
        body.append(front([(cx + 0.09 * a, H / 2 + 0.12 * b, 0) for a, b in ((0, 1), (1, 0), (0, -1), (-1, 0), (0, 1))], 0.02))
    body += ornament(flank, 0, H / 2, 1.15)
    body.append(flank([(0.13 * a, H / 2 + 0.2 * b, 0) for a, b in ((0, 1), (1, 0), (0, -1), (-1, 0), (0, 1))], 0.024))

    # The lid: half a barrel, hinged at the back.
    R, rise = D, 0.78
    n = 40
    arc = [(R * cos(pi * i / n), rise * R * sin(pi * i / n)) for i in range(n + 1)]
    lid = []
    bm = bmesh.new()
    ends = []
    for x in (-W, W):
        ends.append([bm.verts.new((x, -y, z)) for y, z in arc])
    for i in range(n):
        bm.faces.new((ends[0][i], ends[0][i + 1], ends[1][i + 1], ends[1][i]))
    bm.faces.new(ends[0])
    bm.faces.new(ends[1])
    shell = add("lid", bm, green)
    if open_lid:
        bmo = bmesh.new()
        bmo.from_mesh(shell.data)
        bmesh.ops.delete(bmo, geom=[f for f in bmo.faces if len(f.verts) > 4], context="FACES_ONLY")
        bmo.to_mesh(shell.data)
        bmo.free()
        for x in (-W, W):
            bm = bmesh.new()
            bm.faces.new([bm.verts.new((x, -y, z)) for y, z in arc])
            cap = add("cap", bm, green, smooth=False)
            cap.modifiers.new("s", "SOLIDIFY").thickness = 0.05
            lid.append(cap)
        shell.modifiers.new("s", "SOLIDIFY").thickness = 0.05
        for p in shell.data.polygons:
            p.use_smooth = True
    lid.append(shell)

    def hoop(x, r, width):
        o = tube("hoop", [(x, -y * 1.012, z * 1.012) for y, z in arc], r, gold, taper=False)
        o.scale.x = 1
        return o

    for x in (-W, W):
        for dx in (-0.045, 0.0, 0.045):
            lid.append(hoop(x + dx, 0.05, 1))
    for x in (-0.36, 0.36):
        for dx in (-0.03, 0.03):
            lid.append(hoop(x + dx, 0.03, 1))
    for y in (-D, D):
        lid.append(box("rim", (2 * W + 0.14, 0.085, 0.12), (0, y, 0.03), gold))
    for x in (-W, W):
        lid.append(box("rim", (0.085, 2 * D + 0.1, 0.12), (x, 0, 0.03), gold))

    def on_lid(points, r=0.017):
        out = []
        for x, s, _ in points:  # `s` runs over the barrel: 0 the front edge, 1 the top.
            a = pi * (1 - 0.5 * s)
            out.append((x, R * cos(a) * 1.006, rise * R * sin(a) * 1.006))
        return tube("fil", out, r, gold)

    for cx in (-0.9, 0.9):
        lid += ornament(on_lid, cx, 0.52, 1.0)
        lid.append(on_lid([(cx + 0.1 * a, 0.52 + 0.16 * b, 0) for a, b in ((0, 1), (1, 0), (0, -1), (-1, 0), (0, 1))], 0.022))
    lid += ornament(on_lid, 0, 0.62, 0.62)
    for x in (-W - 0.006,):
        lid += [tube("fil", [(x, px, pz) for px, pz, _ in scroll(s * 0.3, 0.27, 0.17, pi / 2 + s * pi / 2, -s)], 0.017, gold) for s in (-1, 1)]

    # The lock: its plate stays on the box, the hasp goes up with the lid.
    lock_pts = [(-0.27, 0.27), (0.27, 0.27), (0.27, -0.2), (0.14, -0.27), (0, -0.4), (-0.14, -0.27), (-0.27, -0.2)]
    face = Matrix.Rotation(pi / 2, 4, "X")
    lock = plate("lock", lock_pts, 0.12, brushed, 0.03, 4)
    lock.matrix_world = Matrix.Translation((0, -D - 0.03, H - 0.2)) @ face
    hole = plate("hole", [(0.062 * cos(a), 0.062 * sin(a) + 0.05) for a in [-1.1 + (2 * pi - 0.95) * i / 20 for i in range(21)]] + [(-0.052, -0.13), (0.052, -0.13)], 0.012, dark, 0.0)
    hole.matrix_world = Matrix.Translation((0, -D - 0.148, H - 0.2)) @ face
    body += [lock, hole]
    hasp = plate("hasp", [(-0.17, 0.32), (0, 0.42), (0.17, 0.32), (0.2, -0.05), (-0.2, -0.05)], 0.07, brushed, 0.025, 4)
    hasp.matrix_world = Matrix.Translation((0, -D - 0.02, 0.05)) @ face @ Matrix.Rotation(math.radians(-14), 4, "X")
    lid.append(hasp)

    turn = Matrix.Rotation(math.radians(-24), 4, "Z")
    hinge = Matrix.Translation((0, D, H + 0.02)) @ Matrix.Rotation(math.radians(-82 if open_lid else 0), 4, "X") @ Matrix.Translation((0, -D, 0))
    for o in body + lid:
        base = turn @ (hinge if o in lid else Matrix()) @ (o.matrix_basis.copy())
        o.matrix_world = base

    if open_lid:
        coin_gold = material("coin", (1.0, 0.66, 0.2), rough=0.22, metal=1.0, bump=0.05, scale=30, emit=0.0)
        for i in range(260):
            x, y = random.uniform(-W + 0.24, W - 0.24), random.uniform(-D + 0.24, D - 0.24)
            z = 0.62 + 0.42 * (1 - (x / W) ** 2) * (1 - (y / D) ** 2) + random.uniform(-0.12, 0.06)
            c = lathe("coin", [(0.17, 0), (0.18, 0.008), (0.18, 0.034), (0.165, 0.04), (0.14, 0.034), (0.01, 0.034)], coin_gold, 36)
            c.matrix_world = turn @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(random.uniform(-0.6, 0.6), 4, "X") @ Matrix.Rotation(random.uniform(-0.6, 0.6), 4, "Y")
        for i in range(5):
            emerald = material("emerald", (0.0, 0.3, 0.12), rough=0.03, coat=1.0, emit=0.06)
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.13)
            bmesh.ops.scale(bm, vec=(1, 1, 0.7), verts=bm.verts)
            g = add("gem", bm, emerald, smooth=False)
            g.matrix_world = turn @ Matrix.Translation((-0.9 + 0.45 * i, random.uniform(-0.45, 0.0), 1.08 + 0.05 * (i % 2))) @ Matrix.Rotation(random.uniform(-0.7, 0.7), 4, "X")
        glow = light("AREA", tuple(turn @ Vector((0, 0.1, 1.3))), 60, (1.0, 0.72, 0.3), 1.6)
        glow.rotation_euler = (pi, 0, 0)
        glow.visible_camera = False

    stage((960, 900), (0, -8.6, 4.0), (0, 0.12, 1.12 if open_lid else 1.12), 62, True)
    light("AREA", (-3.6, -5.0, 5.6), 900, (1.0, 0.86, 0.64), 2.4, (0, 0, 0.8))
    light("AREA", (4.6, -3.0, 3.2), 420, (0.8, 0.95, 0.88), 2.6, (0, 0, 0.8))
    light("AREA", (0.0, 4.5, 5.0), 320, (0.5, 1.0, 0.8), 3.0, (0, 0, 1))
    light("AREA", (-0.4, -7.5, 1.6), 330, (1.0, 0.88, 0.7), 4.2, (0, 0, 0.8))
    render("chest_open.png" if open_lid else "chest_shut.png")


JOBS = {"letter": letter, "seal": seal_only, "icon": icon, "chest_shut": lambda: chest(False), "chest_open": lambda: chest(True)}
for job, make in JOBS.items():
    if not ONLY or ONLY == job:
        make()
