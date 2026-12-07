"""Builds the wreck of the Titanic as it lies at about 3,800 m, and the trinkets on the sea floor, as
models/*.glb (vertex colours).

  titanic_bow             the bow section (about 140 m), upright and settled into the mud: black hull with its
                          rust weeping in rusticles, the white band, the forecastle with its railing, the well
                          deck, the boat deck and its collapsed superstructure, dark funnel openings, and the
                          foremast fallen back across the deck
  titanic_stern           the stern section: a twisted, collapsed heap with its rudder and a propeller showing
  titanic_debris          the field between them: boilers, hull plates, a funnel ring, crates and a bathtub
  trinket_<kind>          coin, ring, watch, key, spoon, duck, cap, phone, compass, teacup, dice, locket
                          (about 0.25 m; the game shows them a little bigger so they can be spotted)

The bow points along +x (so the game's box colliders line up with it). Run:
    python3 tools/blender/build_titanic.py [name ...]      (needs `pip install bpy`)
"""
import math
import os
import random
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import merge_bm
from build_gear import ball, bez, lathe, rbox, tube
from build_giants import blob, body, fin
from build_reef import build_v2, lin, ttube
from build_stages import g2b

TAU = math.tau


def clamp(v, a=0.0, b=1.0):
    return max(a, min(b, v))


def hull_section(bm, xs, beam, top, keel, colfn, bow_tip=None):
    """a ship's hull along x: stations xs (x, half-beam scale), U-shaped sections from the deck edge (top)
    down to the keel; faces coloured by colfn(centre)"""
    b = bmesh.new()
    rings = []
    N = 12
    for (x, w) in xs:
        ring = []
        for q in range(N + 1):
            a = math.pi * q / N  # 0..pi: one deck edge, round the bilge, to the other
            s = math.sin(a)
            c = math.cos(a)
            z = c * beam * w
            y = top - (top - keel) * (s ** 0.35)
            ring.append(b.verts.new(g2b(x, y, z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for q in range(N):
            b.faces.new((rings[k][q], rings[k + 1][q], rings[k + 1][q + 1], rings[k][q + 1]))
    # the deck: a strip across the top
    for k in range(len(rings) - 1):
        b.faces.new((rings[k][N], rings[k + 1][N], rings[k + 1][0], rings[k][0]))
    b.faces.new(list(reversed(rings[0])))
    b.faces.new(rings[-1])
    for f in b.faces:
        c = sum((Vector((v.co.x, v.co.z, -v.co.y)) for v in f.verts), Vector()) / len(f.verts)
        f.material_index = colfn(c)
    me = bpy.data.meshes.new("tmp")
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def titanic_bow(bm, C):
    black = C(lin((0.13, 0.1, 0.09)))
    rust = C(lin((0.45, 0.22, 0.1)))
    white = C(lin((0.62, 0.56, 0.48)))
    deck = C(lin((0.3, 0.2, 0.13)))
    dark = C(lin((0.04, 0.03, 0.03)))
    ruste = C(lin((0.62, 0.32, 0.14)))
    TOP, KEEL, BEAM = 19.0, 0.0, 14.0
    # stations: the bow tapers to a stem at +70; the broken end at -70
    xs = [(-70, 1.0), (-40, 1.0), (0, 1.0), (30, 0.97), (48, 0.85), (58, 0.62), (65, 0.35), (70, 0.03)]

    def col(c):
        if c.y > TOP - 0.3:
            return deck
        if c.y > TOP - 3.2:
            return white
        return black if (int(c.x * 0.4) + int(c.y * 0.5)) % 5 else rust
    hull_section(bm, xs, BEAM, TOP, KEEL, col)
    # the broken end, torn open: a dark plate of jagged ribs
    rnd = random.Random(1)
    for k in range(10):
        z = -BEAM + k * BEAM * 0.2
        rbox(bm, (-72 + rnd.random() * 2, KEEL + 1, z), (-70, TOP - rnd.random() * 6, z + 1.2), 0.0, dark)
    # rusticles weeping down the hull
    for k in range(90):
        x = -65 + rnd.random() * 128
        w = 1.0
        for (sx, sw), (ex, ew) in zip(xs, xs[1:]):
            if sx <= x <= ex:
                w = sw + (ew - sw) * (x - sx) / (ex - sx)
        s = 1 if k % 2 else -1
        y = TOP - 3.5 - rnd.random() * 6
        z = s * BEAM * w * (0.995 - 0.15 * (1 - (y - KEEL) / (TOP - KEEL)) ** 2)
        tube(bm, [(x, y, z), (x, y - 1.2 - rnd.random() * 2.5, z * 1.0)], 0.18 + rnd.random() * 0.12, ruste, 5)
    # the forecastle deck raised at the bow, with its famous railing meeting at the stem
    rbox(bm, (40, TOP - 0.3, -BEAM * 0.8), (66, TOP + 2.5, BEAM * 0.8), 0.3, deck, xf=lambda p: (p[0], p[1], p[2] * clamp(1.15 - (p[0] - 40) / 34)))
    for s in (-1, 1):
        pts = [(40 + t * 29, TOP + 3.6, s * BEAM * 0.8 * clamp(1.15 - (t * 29) / 34)) for t in [i / 8 for i in range(9)]]
        tube(bm, pts, 0.09, ruste, 5)
        for p in pts[:-1]:
            tube(bm, [(p[0], TOP + 2.5, p[2]), p], 0.07, ruste, 4)
    # anchor cranes, capstans and the anchor in its hawse pipe
    for s in (-1, 1):
        lathe(bm, (52, TOP + 2.5, s * 3), [(0.0, 0.0), (0.7, 0.0), (0.6, 1.0), (0.8, 1.2), (0.0, 1.3)], ruste, 12)
        ball(bm, (63, TOP - 3.5, s * BEAM * 0.36), 0.9, dark, 8)
    rbox(bm, (64.5, TOP - 6, BEAM * 0.33), (65.2, TOP - 2.5, BEAM * 0.43), 0.1, ruste)
    # the boat deck superstructure: long houses with rows of portholes, partly collapsed toward the break
    for (x0, x1, h, col_) in [(-66, -20, 6.5, white), (-18, 22, 9.0, white), (24, 36, 5.0, white)]:
        rbox(bm, (x0, TOP, -BEAM * 0.72), (x1, TOP + h, BEAM * 0.72), 0.3, col_,
             xf=lambda p, x0=x0: (p[0], p[1] - (max(0, -30 - p[0]) * 0.18 if p[1] > TOP + 0.5 else 0), p[2]))
        for row in range(2):
            for k in range(int((x1 - x0) / 2.4)):
                x = x0 + 1.2 + k * 2.4
                for s in (-1, 1):
                    ball(bm, (x, TOP + 1.5 + row * 2.6 - (max(0, -30 - x) * 0.18 if row else 0), s * BEAM * 0.725), 0.35, dark, 6, 0.9)
    # the bridge wreckage and the dark openings where the funnels stood
    rbox(bm, (22, TOP + 9, -6), (30, TOP + 10.5, 6), 0.2, rust)
    for x in (10, -14, -38):
        lathe(bm, (x, TOP + 9.02 if x > -20 else TOP + 6.52, 0), [(0.0, 0.0), (3.2, 0.0), (3.5, 0.6), (3.0, 0.7), (0.0, 0.05)], dark, 18,
              xf=lambda p: (p[0] * 1.35, p[1], p[2]))
    # lifeboat davits along the boat deck edge (the boats are long gone)
    for k in range(8):
        x = -60 + k * 11
        for s in (-1, 1):
            hh = 9.0 if -18 <= x <= 22 else 6.5
            tube(bm, bez((x, TOP + hh, s * BEAM * 0.68), (x, TOP + hh + 3, s * BEAM * 0.75), (x + 0.8, TOP + hh + 2.5, s * BEAM * 0.95), 5), 0.2, ruste, 5)
    # the foremast, fallen back across the deck onto the bridge
    tube(bm, [(46, TOP + 2.6, 0.5), (30, TOP + 10.6, 0.0)], 0.6, ruste, 8)
    tube(bm, [(30, TOP + 10.6, 0.0), (18, TOP + 9.4, -0.6)], 0.5, ruste, 8)
    ball(bm, (37, TOP + 7.2, 0.3), 1.0, rust, 8)  # the crow's nest
    # mud piled against the hull where it ploughed in
    for s in (-1, 1):
        blob(bm, (20, KEEL + 0.5, s * BEAM * 0.92), (62, 4.5, 4.0), C(lin((0.42, 0.38, 0.32))), segs=16)
    blob(bm, (66, KEEL + 3, 0), (10, 6, 12), C(lin((0.42, 0.38, 0.32))), segs=12)


def titanic_stern(bm, C):
    black = C(lin((0.13, 0.1, 0.09)))
    rust = C(lin((0.45, 0.22, 0.1)))
    white = C(lin((0.55, 0.5, 0.43)))
    dark = C(lin((0.04, 0.03, 0.03)))
    bronze = C(lin((0.55, 0.42, 0.22)))
    rnd = random.Random(4)
    TOP, BEAM = 15.0, 14.0
    xs = [(-40, 0.2), (-34, 0.62), (-26, 0.9), (-10, 1.0), (20, 1.0), (40, 1.0)]

    def col(c):
        if c.y > TOP - 0.3:
            return rust
        return black if (int(c.x * 0.5) + int(c.z * 0.3)) % 4 else rust
    hull_section(bm, xs, BEAM, TOP, 0.0, col)
    # collapsed decks, peeled back and slumped at all angles
    for k in range(22):
        x = -30 + rnd.random() * 65
        z = (rnd.random() - 0.5) * BEAM * 1.4
        y = TOP + rnd.random() * 6
        a = (rnd.random() - 0.5) * 1.2
        L = 6 + rnd.random() * 10
        rbox(bm, (x - L / 2, y - 0.3, z - 3), (x + L / 2, y + 0.3, z + 3), 0.0, [white, rust, black][k % 3],
             xf=lambda p, a=a, x=x, y=y: (x + (p[0] - x) * math.cos(a), y + (p[0] - x) * math.sin(a) + (p[1] - y), p[2]))
    for k in range(14):  # torn frames sticking up
        x = 22 + rnd.random() * 18
        z = (rnd.random() - 0.5) * BEAM * 1.6
        tube(bm, [(x, 2, z), (x + rnd.random() * 3, TOP + 3 + rnd.random() * 8, z + (rnd.random() - 0.5) * 4)], 0.3, dark, 5)
    # the rudder and a propeller half sunk in the mud, the stern railing
    rbox(bm, (-44, 1, -0.5), (-40, 12, 0.5), 0.2, rust)
    for k in range(3):
        a = k / 3 * TAU + 0.3
        blob(bm, (-39, 4 + math.sin(a) * 2.2, 6 + math.cos(a) * 2.2), (0.3, 2.0, 1.0), bronze, (a, 0, 0), 10)
    ball(bm, (-39, 4, 6), 0.8, bronze, 10)
    pts = [(-40 + 14 * (1 - math.cos(t * math.pi)) * 0.5, TOP + 1.2, BEAM * 0.6 * math.sin(t * math.pi - math.pi / 2)) for t in [i / 10 for i in range(11)]]
    tube(bm, pts, 0.1, rust, 5)
    for s in (-1, 1):
        blob(bm, (0, 0.5, s * BEAM * 0.92), (40, 4.0, 3.8), C(lin((0.42, 0.38, 0.32))), segs=14)


def titanic_debris(bm, C):
    rust = C(lin((0.48, 0.24, 0.11)))
    dark = C(lin((0.12, 0.09, 0.08)))
    white = C(lin((0.8, 0.78, 0.72)))
    rnd = random.Random(9)
    for k in range(4):  # boilers: big drums lying on their sides, with furnace mouths
        x, z = (k - 1.5) * 9 + rnd.random() * 3, (rnd.random() - 0.5) * 18
        a = rnd.random() * math.pi
        lathe(bm, (x, 2.4, z), [(0.0, -3.0), (2.4, -3.0), (2.5, -2.6), (2.5, 2.6), (2.4, 3.0), (0.0, 3.0)], rust, 18, axis="x",
              xf=lambda p, a=a: (p[0] * math.cos(a) - p[2] * math.sin(a), p[1], p[0] * math.sin(a) + p[2] * math.cos(a)))
        for q in range(3):
            ball(bm, (x + math.cos(a) * 3.0, 1.4 + q * 1.1, z + math.sin(a) * 3.0 + (q - 1) * 0.4), 0.45, dark, 8, 0.4)
    for k in range(16):  # hull plates
        x, z = (rnd.random() - 0.5) * 70, (rnd.random() - 0.5) * 50
        a = rnd.random() * TAU
        rbox(bm, (x - 2.5, 0.1, z - 1.5), (x + 2.5, 0.5, z + 1.5), 0.0, [rust, dark][k % 2],
             xf=lambda p, x=x, z=z, a=a: (x + (p[0] - x) * math.cos(a) - (p[2] - z) * math.sin(a), p[1] + (p[0] - x) * 0.15, z + (p[0] - x) * math.sin(a) + (p[2] - z) * math.cos(a)))
    lathe(bm, (18, 0, -14), [(3.4, 0.0), (3.5, 1.4), (3.2, 1.6)], rust, 20)  # a funnel ring
    for k in range(5):  # crates
        x, z = (rnd.random() - 0.5) * 50, (rnd.random() - 0.5) * 40
        rbox(bm, (x - 0.6, 0, z - 0.5), (x + 0.6, 1.0, z + 0.5), 0.05, dark)
    lathe(bm, (-12, 0, 12), [(0.0, 0.1), (0.6, 0.1), (0.8, 0.6), (0.85, 0.75)], white, 16, xf=lambda p: (p[0] * 1.8, p[1], p[2]))  # a bathtub


# ------------------------------------------------------------------ trinkets
GOLD, SILVER, BRASS = (1.0, 0.78, 0.3), (0.82, 0.84, 0.88), (0.85, 0.65, 0.3)


def trinket_coin(bm, C):
    g = C(lin(GOLD))
    d = C(lin((0.8, 0.58, 0.2)))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.11, 0.0), (0.12, 0.01), (0.12, 0.025), (0.11, 0.035), (0.0, 0.035)], g, 24)
    lathe(bm, (0, 0.036, 0), [(0.0, 0.0), (0.07, 0.0), (0.06, 0.008), (0.0, 0.008)], d, 18)
    for k in range(2):  # a little stack
        lathe(bm, (0.08 + k * 0.03, 0.035 + k * 0.035, 0.05), [(0.0, 0.0), (0.11, 0.0), (0.12, 0.02), (0.11, 0.035), (0.0, 0.035)], g, 20)


def trinket_ring(bm, C):
    g = C(lin(GOLD))
    gem = C(lin((0.3, 0.9, 1.0)))
    pts = [(math.cos(a) * 0.1, 0.11 + math.sin(a) * 0.1, 0.0) for a in [k / 24 * TAU for k in range(25)]]
    ttube(bm, pts, [0.022] * 25, g, 8, False)
    blob(bm, (0, 0.23, 0), (0.045, 0.04, 0.045), gem, segs=8)


def trinket_watch(bm, C):
    g = C(lin(GOLD))
    face = C((1.0, 0.98, 0.92))
    blk = C((0.05, 0.05, 0.05))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.12, 0.0), (0.135, 0.02), (0.13, 0.045), (0.0, 0.05)], g, 24)
    lathe(bm, (0, 0.05, 0), [(0.0, 0.0), (0.11, 0.0), (0.0, 0.002)], face, 24)
    tube(bm, [(0, 0.055, 0), (0.0, 0.055, 0.07)], 0.006, blk, 4)
    tube(bm, [(0, 0.055, 0), (0.05, 0.055, -0.02)], 0.006, blk, 4)
    lathe(bm, (0, 0.025, 0.14), [(0.0, -0.02), (0.025, -0.02), (0.025, 0.02), (0.0, 0.02)], g, 10, axis="z")
    for k in range(10):  # a chain trailing off
        tube(bm, [(0.02 * math.sin(k), 0.02, 0.16 + k * 0.025), (0.02 * math.sin(k + 1), 0.02, 0.18 + k * 0.025)], 0.008, g, 4)


def trinket_key(bm, C):
    b = C(lin(BRASS))
    pts = [(math.cos(a) * 0.06, 0.02, -0.12 + math.sin(a) * 0.06) for a in [k / 16 * TAU for k in range(17)]]
    ttube(bm, pts, [0.016] * 17, b, 6, False)
    tube(bm, [(0, 0.02, -0.06), (0, 0.02, 0.2)], 0.018, b, 8)
    rbox(bm, (-0.01, 0.0, 0.13), (0.06, 0.04, 0.16), 0.005, b)
    rbox(bm, (-0.01, 0.0, 0.17), (0.045, 0.04, 0.2), 0.005, b)


def trinket_spoon(bm, C):
    s = C(lin(SILVER))
    tube(bm, [(0, 0.015, -0.18), (0, 0.02, 0.0), (0, 0.03, 0.07)], 0.012, s, 6)
    blob(bm, (0, 0.03, 0.13), (0.045, 0.015, 0.07), s, segs=12)


def trinket_duck(bm, C):
    y = C(lin((1.0, 0.82, 0.15)))
    o = C(lin((1.0, 0.5, 0.1)))
    k = C((0.02, 0.02, 0.02))
    blob(bm, (0, 0.07, 0), (0.1, 0.075, 0.12), y, segs=14)
    ball(bm, (0, 0.17, 0.06), 0.06, y, 12)
    blob(bm, (0, 0.16, 0.13), (0.035, 0.012, 0.03), o, segs=8)
    for s in (-1, 1):
        ball(bm, (s * 0.035, 0.19, 0.105), 0.01, k, 6)
    blob(bm, (0, 0.11, -0.11), (0.03, 0.04, 0.03), y, (0.5, 0, 0), 8)


def trinket_cap(bm, C):
    r = C(lin((0.85, 0.15, 0.12)))
    w = C((0.95, 0.95, 0.95))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.1, 0.0), (0.1, 0.03), (0.0, 0.03)], r, 21, xf=lambda p: (p[0] * (1 + 0.08 * math.cos(math.atan2(p[2], p[0]) * 21)), p[1], p[2] * (1 + 0.08 * math.cos(math.atan2(p[2], p[0]) * 21))))
    lathe(bm, (0, 0.031, 0), [(0.0, 0.0), (0.05, 0.0), (0.0, 0.002)], w, 16)


def trinket_phone(bm, C):
    b = C(lin((0.12, 0.12, 0.16)))
    s = C(lin((0.4, 0.75, 0.6)))
    g = C(lin((0.55, 0.55, 0.6)))
    rbox(bm, (-0.05, 0.0, -0.1), (0.05, 0.025, 0.1), 0.01, b)
    rbox(bm, (-0.035, 0.025, 0.0), (0.035, 0.028, 0.08), 0.0, s)
    for i in range(3):
        for j in range(3):
            rbox(bm, (-0.03 + i * 0.022, 0.025, -0.085 + j * 0.022), (-0.016 + i * 0.022, 0.03, -0.073 + j * 0.022), 0.0, g)
    tube(bm, [(0.035, 0.02, 0.1), (0.035, 0.02, 0.17)], 0.006, b, 4)


def trinket_compass(bm, C):
    b = C(lin(BRASS))
    f = C((0.95, 0.93, 0.85))
    r = C(lin((0.85, 0.15, 0.12)))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.12, 0.0), (0.13, 0.03), (0.12, 0.05), (0.0, 0.05)], b, 24)
    lathe(bm, (0, 0.05, 0), [(0.0, 0.0), (0.1, 0.0), (0.0, 0.002)], f, 24)
    blob(bm, (0, 0.055, 0.04), (0.012, 0.004, 0.05), r, segs=6)
    blob(bm, (0, 0.055, -0.04), (0.012, 0.004, 0.05), C((0.1, 0.1, 0.1)), segs=6)
    lathe(bm, (0, 0.03, 0.135), [(0.0, -0.015), (0.02, -0.015), (0.02, 0.015), (0.0, 0.015)], b, 10, axis="z")


def trinket_teacup(bm, C):
    w = C((0.97, 0.96, 0.93))
    bl = C(lin((0.3, 0.5, 0.85)))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.14, 0.0), (0.15, 0.015), (0.0, 0.02)], w, 24)  # the saucer
    lathe(bm, (0, 0.02, 0), [(0.0, 0.0), (0.05, 0.0), (0.08, 0.05), (0.09, 0.1), (0.08, 0.1), (0.07, 0.05), (0.0, 0.03)], w, 20)
    lathe(bm, (0, 0.105, 0), [(0.088, -0.012), (0.091, -0.006), (0.088, 0.0)], bl, 20)
    pts = [(0.09 + math.sin(a) * 0.035, 0.07 + math.cos(a) * 0.03, 0) for a in [k / 10 * math.pi for k in range(11)]]
    ttube(bm, pts, [0.008] * 11, w, 5, False)


def trinket_dice(bm, C):
    w = C((0.97, 0.96, 0.93))
    k = C((0.05, 0.05, 0.05))
    for (x, z, a, n) in [(-0.05, 0.0, 0.3, 5), (0.07, 0.03, -0.4, 3)]:
        rbox(bm, (x - 0.045, 0.0, z - 0.045), (x + 0.045, 0.09, z + 0.045), 0.012, w)
        for q in range(n):
            px = [0, -0.02, 0.02, -0.02, 0.02][q]
            pz = [0, -0.02, 0.02, 0.02, -0.02][q]
            ball(bm, (x + px, 0.091, z + pz), 0.009, k, 6, 0.5)


def trinket_locket(bm, C):
    g = C(lin(GOLD))
    r = C(lin((0.85, 0.2, 0.35)))
    for s in (-1, 1):
        blob(bm, (s * 0.035, 0.03, 0.03), (0.055, 0.025, 0.055), g, segs=12)
    blob(bm, (0, 0.03, -0.02), (0.06, 0.025, 0.06), g, (0, math.pi / 4, 0), 4)
    ball(bm, (0, 0.06, 0.01), 0.025, r, 8)
    for k in range(12):
        tube(bm, [(0.0, 0.02, 0.09 + k * 0.02), (0.01 * math.sin(k), 0.02, 0.11 + k * 0.02)], 0.005, g, 4)


TRINKETS = ["coin", "ring", "watch", "key", "spoon", "duck", "cap", "phone", "compass", "teacup", "dice", "locket"]
ALL = {"titanic_bow": titanic_bow, "titanic_stern": titanic_stern, "titanic_debris": titanic_debris}
for _t in TRINKETS:
    ALL["trinket_" + _t] = globals()["trinket_" + _t]

if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(ALL)):
        build_v2(nm, ALL[nm], lambda p, c: (0.0, 0.0))
