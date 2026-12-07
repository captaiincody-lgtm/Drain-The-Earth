"""Builds the reef and its life as models/*.glb (Wind Waker style):

  octo_rig                the octopus, rebuilt with its eight arms laid out straight so the game's shader can
                          pose them (crawl, swim, reach out to touch you). UV2 = (along the arm 0..1, arm 1..8;
                          0 for the head)
  coral_stag              staghorn coral: a branching antler bush with pale polyp tips
  coral_brain             a brain-coral dome with meandering grooves
  coral_table             a table coral: a wide, frilled plate on a stalk
  coral_fan               a sea fan: a flat lacework of fine branches
  coral_finger            pillar coral: a cluster of thick rounded fingers
  sponge_tubes            a clump of open tube sponges
  kelp                    a giant kelp frond, 8 m: a stipe with alternating blades and gas bladders
  seagrass                a clump of fourteen ribbon blades
  worm_duster             a feather-duster worm: a stalk with a funnel of feathery filaments (UV2.y = 1 on the
                          crown, which pulls back into the tube when you come close)
  worm_xmas               a little coral boulder with Christmas-tree worms (spiral crowns, UV2.y = 1)
  worm_giant              giant tube worms from the vents: white tubes with red plumes (UV2.y = 1)
  anemone_reef            a reef anemone: a column, an oral disc and thirty tentacles (UV2 = (along the
                          tentacle, 1); they curl shut when you touch them)
  sea_pen                 a deep-sea pen: a glowing quill with leaves down both sides
  sea_grapes              sea-grape weed: runners with clusters of glassy bladders (they let out bubbles)

(glTF stores V flipped, so the game reads these flags as 1 - UV2.y.) UV2.x is otherwise the sway weight (0 at the root, 1 at the top). Vertex colours are shades; the game tints each
instance. Run:  python3 tools/blender/build_reef.py [name ...]      (needs `pip install bpy`)
"""
import math
import os
import random
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import export, merge_bm, reset, smooth
from build_gear import ball, bez, lathe, tube
from build_stages import g2b

TAU = math.tau


def clamp(v, a=0.0, b=1.0):
    return max(a, min(b, v))


def ttube(bm, pts, radii, mi, sides=8, caps=True):
    """a tapered tube through Godot points, one radius per point"""
    b = bmesh.new()
    P = [g2b(*p) for p in pts]
    rings = []
    prev = None
    for k, p in enumerate(P):
        d = (P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]).normalized()
        if prev is None:
            up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            s1 = d.cross(up).normalized()
        else:
            s1 = (prev - d * prev.dot(d)).normalized()
        prev = s1
        s2 = d.cross(s1).normalized()
        rings.append([b.verts.new(p + (s1 * math.cos(a) + s2 * math.sin(a)) * radii[k]) for a in [q / sides * TAU for q in range(sides)]])
    for k in range(len(rings) - 1):
        for q in range(sides):
            b.faces.new((rings[k][q], rings[k][(q + 1) % sides], rings[k + 1][(q + 1) % sides], rings[k + 1][q]))
    if caps:
        b.faces.new(rings[0])
        b.faces.new(list(reversed(rings[-1])))
    merge_bm(bm, b, mi)


def ribbon(bm, pts, widths, side, mi):
    """a flat blade through Godot points, widened along `side` (a Godot vector), both faces"""
    b = bmesh.new()
    sv = Vector(side)
    L = [b.verts.new(g2b(*(Vector(p) - sv * w))) for p, w in zip(pts, widths)]
    R = [b.verts.new(g2b(*(Vector(p) + sv * w))) for p, w in zip(pts, widths)]
    for k in range(len(pts) - 1):
        b.faces.new((L[k], R[k], R[k + 1], L[k + 1]))
    merge_bm(bm, b, mi)


def build_v2(name, fn, uv2, two_sided=False, shade=None):
    """fn(bm, C) builds with C(rgb) colour classes (linear); uv2(p, cls) -> (u, v) per vertex (Godot space)"""
    reset()
    bm = bmesh.new()
    cols = []

    def C(rgb):
        cols.append(rgb)
        return len(cols) - 1
    fn(bm, C)
    if not two_sided:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap")
    l2 = me.uv_layers.new(name="aw")
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in me.polygons:
        c = cols[p.material_index]
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            g = (v.x, v.z, -v.y)
            k = shade(g, p.material_index) if shade else 1.0
            ca.data[li].color = (c[0] * k, c[1] * k, c[2] * k, 1.0)
            l2.data[li].uv = uv2(g, p.material_index)
        p.material_index = 0
    me.color_attributes.active_color = ca
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(bpy.data.materials.new("reef"))
    smooth(ob, 50)
    export(ob, name + ".glb")


def height_uv(h, part=None):
    """sway weight by height (0 at the root, 1 at h); v = 1 on the classes in `part`"""
    return lambda p, c: (clamp(p[1] / h), 1.0 if part and c in part else 0.0)


def lin(rgb):  # display colour → linear (the export's vertex colours are linear)
    return tuple(pow(x, 2.2) for x in rgb)


# ------------------------------------------------------------------ the octopus
OCTO_R0, OCTO_L, OCTO_Y = 0.2, 0.7, 0.06


def octo_rig(bm, C):  # same head as fish_octo; the arms straight out along their angles
    r = C(lin((0.93, 0.38, 0.18)))
    y = C(lin((0.97, 0.9, 0.5)))
    blk = C((0.0, 0.0, 0.0))
    wh = C((0.9, 0.9, 0.9))
    lathe(bm, (0, 0, -0.05), [(0.0, 0.18), (0.22, 0.2), (0.3, 0.35), (0.28, 0.55), (0.18, 0.7), (0.0, 0.73)], r, 20)
    lathe(bm, (0, 0, 0), [(0.0, 0.02), (0.25, 0.05), (0.27, 0.15), (0.2, 0.25), (0.0, 0.26)], r, 20)
    for s in (-1, 1):  # big eyes with a highlight, on the front (+z)
        ball(bm, (s * 0.13, 0.3, 0.2), 0.065, y, 12)
        ball(bm, (s * 0.135, 0.305, 0.245), 0.035, blk, 10)
        ball(bm, (s * 0.12, 0.33, 0.27), 0.012, wh, 6)
    for k in range(8):
        a = k / 8 * TAU + 0.2
        d = (math.cos(a), 0.0, math.sin(a))
        n = 14
        pts = [(d[0] * (OCTO_R0 + OCTO_L * i / n), OCTO_Y, d[2] * (OCTO_R0 + OCTO_L * i / n)) for i in range(n + 1)]
        ttube(bm, pts, [0.06 * (1 - 0.8 * i / n) + 0.008 for i in range(n + 1)], r, 7)
        for i in range(2, 13, 2):  # suckers underneath
            t = i / n
            ball(bm, (d[0] * (OCTO_R0 + OCTO_L * t), OCTO_Y - 0.04 * (1 - 0.7 * t), d[2] * (OCTO_R0 + OCTO_L * t)), 0.022 * (1 - 0.6 * t), y, 6, 0.5)


def octo_uv(p, c):
    rr = math.hypot(p[0], p[2])
    if p[1] < 0.17 and rr > OCTO_R0 - 0.02:
        t = clamp((rr - OCTO_R0) / OCTO_L)
        a = math.atan2(p[2], p[0]) - 0.2
        k = round(a / (TAU / 8)) % 8
        return (t, k + 1.0)
    return (0.0, 0.0)


# ------------------------------------------------------------------ corals and sponges
def coral_stag(bm, C):
    base = C(lin((0.62, 0.55, 0.52)))
    mid = C(lin((0.92, 0.88, 0.86)))
    tip = C((1.0, 1.0, 1.0))
    rnd = random.Random(3)

    def branch(p, d, L, r, depth):
        e = (p[0] + d[0] * L, p[1] + d[1] * L, p[2] + d[2] * L)
        ttube(bm, [p, ((p[0] + e[0]) / 2, (p[1] + e[1]) / 2 + 0.01, (p[2] + e[2]) / 2), e], [r, r * 0.9, r * 0.78], mid if depth else base, 6, False)
        if depth >= 3 or L < 0.12:
            ball(bm, e, r * 0.95, tip, 6)
            return
        for q in range(3 if depth == 1 else (2 if depth else 5)):
            a = rnd.random() * TAU
            sp = 0.45 + rnd.random() * 0.4
            nd = Vector((d[0] + math.cos(a) * sp, d[1] + 0.25, d[2] + math.sin(a) * sp)).normalized()
            branch(e, tuple(nd), L * (0.72 + rnd.random() * 0.2), r * 0.8, depth + 1)
    ball(bm, (0, 0.02, 0), 0.09, base, 8, 0.5)
    branch((0, 0, 0), (0, 1, 0), 0.22, 0.055, 0)


def brain_groove(n):
    return math.sin(n.x * 9 + math.sin(n.z * 6) * 2.2) * math.sin(n.z * 8.5 + math.cos(n.x * 5) * 2.2)


def coral_brain(bm, C):  # a dome with meandering ridges (the grooves are shaded darker per vertex: brain_shade)
    light = C(lin((0.95, 0.92, 0.85)))
    b = bmesh.new()
    bmesh.ops.create_uvsphere(b, u_segments=72, v_segments=36, radius=0.5)
    for v in b.verts:
        g = Vector((v.co.x, v.co.z, -v.co.y))
        if g.y < -0.05:
            g.y = -0.05 + (g.y + 0.05) * 0.1
        n = g.normalized()
        g = g + n * 0.035 * brain_groove(n)
        g.y *= 0.75
        v.co = g2b(g.x, g.y, g.z)
    merge_bm(bm, b, light)


def brain_shade(p, c):
    n = Vector((p[0], p[1] / 0.75, p[2])).normalized()
    k = clamp((brain_groove(n) + 0.35) / 0.5)
    return 0.55 + 0.45 * k


def coral_table(bm, C):
    stalk = C(lin((0.6, 0.55, 0.5)))
    top = C(lin((1.0, 1.0, 1.0)))
    under = C(lin((0.7, 0.66, 0.62)))
    ttube(bm, [(0, 0, 0), (0.02, 0.2, 0), (0, 0.38, 0.01)], [0.12, 0.08, 0.1], stalk, 8)
    prof_t, prof_u = [], []
    for i in range(9):
        t = i / 8
        prof_t.append((0.72 * t, 0.42 + 0.06 * t - 0.12 * t * t))
        prof_u.append((0.72 * t, 0.39 + 0.05 * t - 0.12 * t * t))
    lathe(bm, (0, 0, 0), list(reversed(prof_t)), top, 28, xf=lambda p: (p[0], p[1] + 0.03 * math.sin(math.atan2(p[2], p[0]) * 7) * (math.hypot(p[0], p[2]) / 0.72) ** 2, p[2]))
    lathe(bm, (0, 0, 0), prof_u, under, 28, xf=lambda p: (p[0], p[1] + 0.03 * math.sin(math.atan2(p[2], p[0]) * 7) * (math.hypot(p[0], p[2]) / 0.72) ** 2, p[2]))
    rnd = random.Random(5)
    for q in range(24):  # polyp bumps on top
        a, rr = rnd.random() * TAU, 0.1 + rnd.random() * 0.55
        ball(bm, (math.cos(a) * rr, 0.43 + 0.06 * rr / 0.72 - 0.12 * (rr / 0.72) ** 2, math.sin(a) * rr), 0.025, top, 5, 0.6)


def coral_fan(bm, C):
    c0 = C(lin((0.75, 0.7, 0.72)))
    c1 = C((1.0, 1.0, 1.0))
    rnd = random.Random(8)

    def br(p, ang, L, r, depth):
        e = (p[0] + math.sin(ang) * L, p[1] + math.cos(ang) * L, 0.0)
        ttube(bm, [p, e], [r, r * 0.8], c0 if depth < 2 else c1, 5, False)
        if depth >= 5:
            return
        for s in (-1, 1):
            br(e, ang + s * (0.25 + rnd.random() * 0.3), L * (0.78 + rnd.random() * 0.12), r * 0.75, depth + 1)
    ttube(bm, [(0, 0, 0), (0, 0.16, 0)], [0.05, 0.035], c0, 6)
    for a in (-0.5, 0.0, 0.5):
        br((0, 0.16, 0), a, 0.22, 0.03, 0)
    for q in range(60):  # cross links make it lace
        y = 0.25 + rnd.random() * 0.75
        x = (rnd.random() - 0.5) * 1.1 * min(1.0, y)
        ttube(bm, [(x, y, 0.0), (x + 0.08, y + 0.05, 0.0)], [0.008, 0.008], c1, 4, False)


def coral_finger(bm, C):
    base = C(lin((0.6, 0.56, 0.5)))
    body = C(lin((0.95, 0.93, 0.88)))
    rnd = random.Random(2)
    ball(bm, (0, 0.04, 0), 0.22, base, 10, 0.4)
    for q in range(7):
        a = q / 7 * TAU + rnd.random()
        rr = 0.05 + rnd.random() * 0.14
        h = 0.35 + rnd.random() * 0.45
        x, z = math.cos(a) * rr, math.sin(a) * rr
        lathe(bm, (x, 0, z), [(0.0, 0.0), (0.07, 0.0), (0.065, h * 0.6), (0.06, h - 0.04), (0.035, h - 0.005), (0.0, h)], body, 10)


def sponge_tubes(bm, C):
    out = C((1.0, 1.0, 1.0))
    inn = C(lin((0.45, 0.4, 0.42)))
    rnd = random.Random(4)
    for q in range(5):
        a = q / 5 * TAU + rnd.random()
        rr = 0.05 + rnd.random() * 0.12 if q else 0.0
        h = 0.4 + rnd.random() * 0.5
        x, z = math.cos(a) * rr, math.sin(a) * rr
        R = 0.07 + rnd.random() * 0.03
        lathe(bm, (x, 0, z), [(0.0, 0.0), (R * 0.9, 0.0), (R, h * 0.5), (R * 1.15, h)], out, 12)
        lathe(bm, (x, 0, z), [(R * 1.15 - 0.02, h), (R - 0.02, h * 0.5), (0.0, h * 0.4)], inn, 12)


# ------------------------------------------------------------------ swaying weeds
def kelp(bm, C):
    st = C(lin((0.55, 0.45, 0.2)))
    bl = C(lin((0.62, 0.62, 0.22)))
    bd = C(lin((0.8, 0.7, 0.3)))
    rnd = random.Random(6)
    H = 8.0
    n = 24
    pts = [(0.15 * math.sin(i * 0.5), H * i / n, 0.1 * math.cos(i * 0.4)) for i in range(n + 1)]
    ttube(bm, pts, [0.05 - 0.025 * i / n for i in range(n + 1)], st, 5)
    ttube(bm, [(0, 0, 0), (0.15, 0.05, 0.1), (0.25, 0.0, -0.05)], [0.05, 0.04, 0.02], st, 5)  # the holdfast
    ttube(bm, [(0, 0, 0), (-0.2, 0.05, 0.05), (-0.25, 0.0, 0.15)], [0.05, 0.04, 0.02], st, 5)
    for i in range(2, n + 1):
        p = pts[i]
        s = 1 if i % 2 else -1
        a = i * 1.3
        side = Vector((math.cos(a), 0.0, math.sin(a)))
        L = 0.9 + rnd.random() * 0.4
        ball(bm, (p[0] + side.x * 0.06, p[1], p[2] + side.z * 0.06), 0.06, bd, 6)
        bp = [(p[0] + side.x * (0.06 + L * t), p[1] + L * t * 0.6 - 0.25 * t * t, p[2] + side.z * (0.06 + L * t)) for t in [k / 5 for k in range(6)]]
        perp = Vector((-side.z, 0.0, side.x))
        ribbon(bm, bp, [0.03, 0.09, 0.11, 0.1, 0.07, 0.01], tuple(perp), bl)


def seagrass(bm, C):
    g0 = C(lin((0.3, 0.42, 0.18)))
    rnd = random.Random(9)
    for q in range(14):
        a = rnd.random() * TAU
        rr = rnd.random() * 0.18
        h = 0.5 + rnd.random() * 0.5
        lean = (rnd.random() - 0.5) * 0.4
        x, z = math.cos(a) * rr, math.sin(a) * rr
        pts = [(x + lean * t * t, h * t, z + lean * 0.5 * t * t) for t in [k / 5 for k in range(6)]]
        side = (math.cos(a + 1.3), 0.0, math.sin(a + 1.3))
        ribbon(bm, pts, [0.025, 0.025, 0.024, 0.022, 0.016, 0.002], side, g0)


def sea_grapes(bm, C):
    run = C(lin((0.3, 0.5, 0.25)))
    gr = C((1.0, 1.0, 1.0))
    rnd = random.Random(12)
    for q in range(5):
        a = q / 5 * TAU + rnd.random()
        ttube(bm, [(0, 0.02, 0), (math.cos(a) * 0.25, 0.03, math.sin(a) * 0.25), (math.cos(a + 0.3) * 0.45, 0.02, math.sin(a + 0.3) * 0.45)], [0.015, 0.012, 0.01], run, 5, False)
        for k in range(2):
            bx, bz = math.cos(a + 0.15 * k) * (0.2 + 0.2 * k), math.sin(a + 0.15 * k) * (0.2 + 0.2 * k)
            h = 0.18 + rnd.random() * 0.15
            ttube(bm, [(bx, 0.02, bz), (bx, h, bz)], [0.012, 0.01], run, 5, False)
            for j in range(9):
                y = h * (0.35 + 0.65 * j / 8)
                aa = j * 2.4
                ball(bm, (bx + math.cos(aa) * 0.03, y, bz + math.sin(aa) * 0.03), 0.028, gr, 6)


# ------------------------------------------------------------------ worms and anemones (they react to you)
def worm_duster(bm, C):
    st = C(lin((0.6, 0.5, 0.4)))
    cr = C((1.0, 1.0, 1.0))
    ttube(bm, [(0, 0, 0), (0.01, 0.15, 0), (0, 0.3, 0.01)], [0.03, 0.026, 0.024], st, 7)
    for q in range(22):
        a = q / 22 * TAU
        tip = (math.cos(a) * 0.16, 0.48, math.sin(a) * 0.16)
        mid = (math.cos(a) * 0.08, 0.42, math.sin(a) * 0.08)
        ttube(bm, [(0, 0.3, 0), mid, tip], [0.01, 0.008, 0.004], cr, 4, False)


def worm_xmas(bm, C):
    rock = C(lin((0.62, 0.58, 0.5)))
    cr = C((1.0, 1.0, 1.0))
    b = bmesh.new()
    bmesh.ops.create_icosphere(b, subdivisions=2, radius=0.35)
    rnd = random.Random(14)
    for v in b.verts:
        v.co *= 0.85 + rnd.random() * 0.25
        v.co.z = max(v.co.z * 0.65, -0.02)
    merge_bm(bm, b, rock)
    for q in range(6):
        a = q / 6 * TAU + rnd.random() * 0.5
        rr = 0.12 + rnd.random() * 0.1
        x, z = math.cos(a) * rr, math.sin(a) * rr
        y0 = 0.2 - rr * 0.3
        for s in (-1, 1):  # two spiral crowns per worm
            cx, cz = x + s * 0.025, z
            pts = []
            for i in range(25):
                t = i / 24
                aa = t * TAU * 3.2
                R = 0.05 * (1 - t) + 0.004
                pts.append((cx + math.cos(aa) * R, y0 + 0.13 * t, cz + math.sin(aa) * R))
            ttube(bm, pts, [0.009] * len(pts), cr, 4, False)


def worm_giant(bm, C):
    tb = C(lin((0.93, 0.92, 0.86)))
    pl = C(lin((0.9, 0.12, 0.1)))
    rnd = random.Random(16)
    for q in range(8):
        a = q / 8 * TAU + rnd.random()
        rr = 0.05 + rnd.random() * 0.25 if q else 0.0
        h = 0.9 + rnd.random() * 0.8
        x, z = math.cos(a) * rr, math.sin(a) * rr
        lean = (rnd.random() - 0.5) * 0.25
        pts = [(x + lean * t * t, h * t, z + lean * t * t * 0.5) for t in [k / 6 for k in range(7)]]
        ttube(bm, pts, [0.05, 0.048, 0.046, 0.044, 0.042, 0.042, 0.045], tb, 8, False)
        e = pts[-1]
        lathe(bm, e, [(0.0, -0.02), (0.045, 0.0), (0.06, 0.08), (0.05, 0.16), (0.03, 0.2), (0.0, 0.21)], pl, 10)


def anemone_reef(bm, C):
    col = C(lin((0.7, 0.65, 0.6)))
    disc = C(lin((0.85, 0.8, 0.75)))
    ten = C((1.0, 1.0, 1.0))
    tip = C(lin((1.0, 1.0, 0.85)))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.13, 0.0), (0.12, 0.08), (0.14, 0.15), (0.0, 0.16)], col, 16)
    rnd = random.Random(17)
    for q in range(30):
        a = q / 30 * TAU + rnd.random() * 0.1
        ring = 0.04 + (q % 3) * 0.035
        L = 0.16 + rnd.random() * 0.06
        b0 = (math.cos(a) * ring, 0.15, math.sin(a) * ring)
        pts = [(b0[0] + math.cos(a) * L * 0.6 * t, 0.15 + L * t - L * 0.25 * t * t, b0[2] + math.sin(a) * L * 0.6 * t) for t in [k / 5 for k in range(6)]]
        ttube(bm, pts, [0.013, 0.012, 0.011, 0.01, 0.009, 0.008], ten, 5, False)
        ball(bm, pts[-1], 0.012, tip, 5)


def anemone_uv(p, c):
    if p[1] > 0.155:
        return (clamp((p[1] - 0.15) / 0.18), 1.0)
    return (0.0, 0.0)


def sea_pen(bm, C):
    st = C(lin((0.7, 0.6, 0.55)))
    lf = C((1.0, 1.0, 1.0))
    ttube(bm, [(0, -0.05, 0), (0, 0.3, 0), (0.02, 0.9, 0)], [0.03, 0.03, 0.012], st, 6)
    for i in range(14):
        y = 0.32 + i * 0.042
        L = 0.16 * (1 - abs(i - 6) / 9)
        for s in (-1, 1):
            ribbon(bm, [(0, y, 0), (s * L * 0.5, y + 0.03, 0.01), (s * L, y + 0.05, 0.02)], [0.012, 0.022, 0.008], (0, 1, 0), lf)


# ------------------------------------------------------------------
ALL = {
    "octo_rig": (octo_rig, octo_uv),
    "coral_stag": (coral_stag, height_uv(1.0)),
    "coral_brain": (coral_brain, height_uv(0.5)),
    "coral_table": (coral_table, height_uv(0.5)),
    "coral_fan": (coral_fan, height_uv(1.1)),
    "coral_finger": (coral_finger, height_uv(0.8)),
    "sponge_tubes": (sponge_tubes, height_uv(0.9)),
    "kelp": (kelp, height_uv(8.0)),
    "seagrass": (seagrass, height_uv(1.0)),
    "sea_grapes": (sea_grapes, height_uv(0.35)),
    "worm_duster": (worm_duster, lambda p, c: (clamp(p[1] / 0.5), 1.0 if c == 1 else 0.0)),
    "worm_xmas": (worm_xmas, lambda p, c: (clamp(p[1] / 0.35), 1.0 if c == 1 else 0.0)),
    "worm_giant": (worm_giant, lambda p, c: (clamp(p[1] / 1.9), 1.0 if c == 1 else 0.0)),
    "anemone_reef": (anemone_reef, anemone_uv),
    "sea_pen": (sea_pen, height_uv(0.9)),
}
TWO_SIDED = {"kelp", "seagrass", "sea_pen"}

if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(ALL)):
        fn, uv = ALL[nm]
        build_v2(nm, fn, uv, nm in TWO_SIDED, brain_shade if nm == "coral_brain" else None)
