"""Builds the ocean trash for the Clean the Earth mode as models/trash_<kind>.glb (vertex colours).

Real things, at real sizes (the game shows the small ones a little bigger so they can be spotted):
  bottle    a crushed PET drinks bottle (about 25 cm), blue-tinted, its label half peeled
  bag       a carrier bag, crumpled and drifting open
  can       a dented drinks can
  rings     six-pack rings
  line      a tangle of monofilament fishing line
  net       a ghost net: a lost fishing net, balled up into a knot of rope and mesh with floats caught in it
  tyre      a car tyre
  foam      broken polystyrene foam: a take-out box
  flipflop  a lost flip-flop
  butt      cigarette butts (a little scatter of them)
  wrapper   a crisp packet / food wrapper, foil inside
  cup       a plastic cup with its lid and straw
  drum      a rusting 200-litre steel drum, the kind industrial waste was dumped in
  crate     a broken plastic fish crate

Run:  python3 tools/blender/build_trash.py [name ...]      (needs `pip install bpy`)
"""
import math
import os
import random
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_gear import ball, lathe, rbox, tube
from build_giants import blob
from build_reef import build_v2, lin, ttube

TAU = math.tau


def jit(v, a, rng):
    return v + rng.uniform(-a, a)


def trash_bottle(bm, C):
    rng = random.Random(3)
    pet = C(lin((0.62, 0.82, 0.92)))
    cap = C(lin((0.15, 0.45, 0.85)))
    lab = C(lin((0.9, 0.2, 0.18)))
    # lying along z, squashed in the middle
    def xf(p):
        z = p[1]
        sq = 1.0 - 0.35 * math.exp(-((z - 0.1) / 0.05) ** 2)
        return (p[0] * sq * 1.15, 0.035 + p[2] * sq * 0.85, z - 0.12)
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.03, 0.0), (0.035, 0.01), (0.036, 0.15), (0.03, 0.18), (0.014, 0.2), (0.013, 0.215), (0.0, 0.215)], pet, 16, xf=xf)
    lathe(bm, (0, 0, 0), [(0.0, 0.2), (0.016, 0.2), (0.016, 0.225), (0.0, 0.226)], cap, 12, xf=xf)
    lathe(bm, (0, 0, 0), [(0.0371, 0.06), (0.0372, 0.11)], lab, 16, xf=lambda p: (xf(p)[0] * 1.01, xf(p)[1], xf(p)[2]) if math.atan2(p[2], p[0]) > -1.2 else xf((p[0] * 0.98, p[1], p[2] * 0.98)))


def trash_bag(bm, C):
    rng = random.Random(7)
    w = C(lin((0.93, 0.93, 0.9)))
    b = C(lin((0.3, 0.55, 0.85)))
    # a crumpled sheet: a flattened, lumpy blob with handles
    for k in range(5):
        blob(bm, (jit(0, 0.08, rng), 0.03 + k * 0.004, jit(0, 0.1, rng)), (0.12 + rng.random() * 0.06, 0.025, 0.1 + rng.random() * 0.06), w, (rng.uniform(-0.3, 0.3), rng.uniform(0, TAU), rng.uniform(-0.3, 0.3)), 8)
    blob(bm, (0.02, 0.06, 0.0), (0.06, 0.012, 0.05), b, (0.2, 0.5, 0), 8)  # the shop's logo
    for s in (-1, 1):
        pts = [(s * 0.06 + math.cos(a) * 0.04, 0.04 + math.sin(a) * 0.03, 0.18 + math.sin(a) * 0.02) for a in [k / 8 * math.pi for k in range(9)]]
        ttube(bm, pts, [0.008] * 9, w, 5, False)


def trash_can(bm, C):
    al = C(lin((0.78, 0.8, 0.84)))
    red = C(lin((0.85, 0.12, 0.12)))
    def xf(p):
        z = p[1]
        dent = 1.0 - 0.25 * math.exp(-((z - 0.07) / 0.025) ** 2) * max(0.0, p[0])
        return (p[0] * dent / max(0.001, 1), 0.033 + p[2], z - 0.06)
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.026, 0.0), (0.033, 0.01), (0.033, 0.11), (0.027, 0.122), (0.0, 0.122)], red, 16, xf=xf)
    lathe(bm, (0, 0, 0), [(0.0, 0.1225), (0.026, 0.1225), (0.026, 0.124), (0.0, 0.124)], al, 16, xf=xf)
    lathe(bm, (0, 0, 0), [(0.0335, 0.02), (0.0335, 0.035)], al, 16, xf=xf)


def trash_rings(bm, C):
    p = C(lin((0.85, 0.88, 0.85)))
    for i in range(3):
        for j in range(2):
            cx, cz = (i - 1) * 0.07, (j - 0.5) * 0.075
            pts = [(cx + math.cos(a) * 0.033, 0.006, cz + math.sin(a) * 0.035) for a in [k / 14 * TAU for k in range(15)]]
            ttube(bm, pts, [0.005] * 15, p, 4, False)


def trash_line(bm, C):
    rng = random.Random(11)
    g = C(lin((0.35, 0.75, 0.55)))
    o = C(lin((0.95, 0.55, 0.15)))
    for s in range(4):
        pts = []
        a, r = rng.uniform(0, TAU), 0.12
        for k in range(30):
            a += rng.uniform(0.3, 0.9)
            r = min(0.2, max(0.05, r + rng.uniform(-0.03, 0.03)))
            pts.append((math.cos(a) * r, 0.02 + rng.uniform(0, 0.06), math.sin(a) * r))
        ttube(bm, pts, [0.004] * 30, g if s else o, 3, False)
    lathe(bm, (0.12, 0.0, 0.05), [(0.0, 0.0), (0.03, 0.0), (0.03, 0.03), (0.0, 0.03)], C(lin((0.2, 0.2, 0.22))), 10)  # a lead weight


def trash_net(bm, C):
    rng = random.Random(5)
    ropes = [C(lin((0.2, 0.55, 0.45))), C(lin((0.15, 0.4, 0.6))), C(lin((0.55, 0.5, 0.35)))]
    fl = C(lin((0.95, 0.5, 0.12)))
    # a knotted ball of net: many looping ropes around a squashed sphere, and a few floats
    for s in range(26):
        pts = []
        a0, b0 = rng.uniform(0, TAU), rng.uniform(-1, 1)
        da, db = rng.uniform(0.25, 0.5), rng.uniform(-0.2, 0.2)
        for k in range(18):
            a = a0 + k * da
            b = max(-1.3, min(1.3, b0 + k * db))
            r = 0.7 + rng.uniform(-0.12, 0.12)
            pts.append((math.cos(a) * math.cos(b) * r, 0.45 + math.sin(b) * r * 0.55, math.sin(a) * math.cos(b) * r))
        ttube(bm, pts, [0.025] * 18, ropes[s % 3], 4, False)
    blob(bm, (0, 0.42, 0), (0.6, 0.35, 0.6), C(lin((0.12, 0.28, 0.25))), segs=10)  # the dense core
    for k in range(4):
        a = rng.uniform(0, TAU)
        ball(bm, (math.cos(a) * 0.68, 0.5 + rng.uniform(-0.2, 0.2), math.sin(a) * 0.68), 0.09, fl, 10)
    for k in range(4):  # trailing tails of rope
        a = rng.uniform(0, TAU)
        pts = [(math.cos(a) * (0.6 + t * 0.25), 0.3 - t * 0.06, math.sin(a) * (0.6 + t * 0.25) + math.sin(t) * 0.1) for t in range(6)]
        ttube(bm, pts, [0.03, 0.028, 0.025, 0.022, 0.02, 0.015], ropes[k % 3], 4)


def trash_tyre(bm, C):
    k = C(lin((0.07, 0.07, 0.08)))
    rim = C(lin((0.35, 0.33, 0.3)))
    # lying flat, a torus
    prof = [(0.22 + 0.1 * math.cos(a), 0.1 + 0.1 * math.sin(a)) for a in [t / 12 * TAU for t in range(13)]]
    lathe(bm, (0, 0, 0), prof, k, 28, closed=True)
    for t in range(28):  # the tread
        a = t / 28 * TAU
        rbox(bm, (-0.012, 0.03, 0.3), (0.012, 0.17, 0.33), 0.004, k, xf=lambda p, a=a: (p[0] * math.cos(a) + p[2] * math.sin(a), p[1], -p[0] * math.sin(a) + p[2] * math.cos(a)))
    lathe(bm, (0, 0.08, 0), [(0.13, 0.0), (0.17, 0.02), (0.165, 0.025)], rim, 20)


def trash_foam(bm, C):
    rng = random.Random(9)
    w = C(lin((0.97, 0.96, 0.92)))
    d = C(lin((0.75, 0.73, 0.65)))
    rbox(bm, (-0.11, 0.0, -0.1), (0.11, 0.06, 0.1), 0.015, w)  # the base
    rbox(bm, (-0.1, 0.055, -0.09), (0.1, 0.062, 0.09), 0.0, d)  # grubby inside
    # the lid, snapped half off and tilted
    rbox(bm, (-0.11, 0.0, 0.0), (0.11, 0.025, 0.2), 0.012, w, xf=lambda p: (p[0], 0.06 + p[1] * math.cos(0.9) + p[2] * math.sin(0.9), 0.1 + p[2] * math.cos(0.9) - p[1] * math.sin(0.9)))
    for k in range(5):  # crumbs of foam
        rbox(bm, (0, 0, 0), (0.03, 0.02, 0.025), 0.006, w, xf=lambda p, k=k: (p[0] + 0.15 + k * 0.04, p[1], p[2] - 0.12 + rng.uniform(-0.05, 0.05)))


def trash_flipflop(bm, C):
    s = C(lin((0.95, 0.4, 0.55)))
    b = C(lin((0.25, 0.65, 0.85)))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (1.0, 0.0), (1.0, 0.018), (0.0, 0.018)], s, 18, xf=lambda p: (p[0] * 0.045 * (1 + 0.15 * math.tanh(p[2] * 3)), p[1], p[2] * 0.12))
    for sx in (-1, 1):
        tube(bm, [(0, 0.02, 0.07), (sx * 0.02, 0.04, 0.03), (sx * 0.045, 0.02, -0.02)], 0.006, b, 5)


def trash_butt(bm, C):
    rng = random.Random(2)
    f = C(lin((0.85, 0.6, 0.3)))
    p = C(lin((0.95, 0.93, 0.88)))
    a = C(lin((0.2, 0.18, 0.15)))
    for k in range(6):
        x, z, r = rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), rng.uniform(0, TAU)
        dx, dz = math.cos(r), math.sin(r)
        tube(bm, [(x, 0.005, z), (x + dx * 0.025, 0.005, z + dz * 0.025)], 0.0045, f, 6)
        tube(bm, [(x + dx * 0.025, 0.005, z + dz * 0.025), (x + dx * 0.04, 0.005, z + dz * 0.04)], 0.0043, p, 6)
        ball(bm, (x + dx * 0.041, 0.005, z + dz * 0.041), 0.0043, a, 6)


def trash_wrapper(bm, C):
    o = C(lin((0.95, 0.75, 0.1)))
    r = C(lin((0.85, 0.15, 0.2)))
    foil = C(lin((0.8, 0.82, 0.85)))
    blob(bm, (0, 0.015, 0), (0.09, 0.015, 0.12), o, (0.1, 0.3, 0.05), 10)
    blob(bm, (0.01, 0.028, 0.02), (0.05, 0.006, 0.05), r, (0.1, 0.3, 0.05), 8)
    blob(bm, (-0.02, 0.02, -0.11), (0.07, 0.01, 0.025), foil, (0.3, 0.3, 0.0), 8)  # torn open, foil inside


def trash_cup(bm, C):
    c = C(lin((0.9, 0.92, 0.95)))
    l = C(lin((0.95, 0.95, 0.95)))
    st = C(lin((0.95, 0.3, 0.3)))
    def xf(p):  # lying on its side
        return (p[0], 0.045 + p[2], p[1] - 0.07)
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.03, 0.0), (0.045, 0.13), (0.047, 0.135), (0.0, 0.136)], c, 16, xf=xf)
    lathe(bm, (0, 0, 0), [(0.0, 0.136), (0.048, 0.136), (0.048, 0.145), (0.0, 0.15)], l, 16, xf=xf)
    tube(bm, [xf((0.01, 0.12, 0.0)), xf((0.015, 0.25, 0.02))], 0.004, st, 5)


def trash_drum(bm, C):
    rng = random.Random(4)
    rust = [C(lin((0.55, 0.25, 0.1))), C(lin((0.42, 0.2, 0.1))), C(lin((0.2, 0.35, 0.5)))]
    yel = C(lin((0.9, 0.75, 0.1)))
    blk = C(lin((0.1, 0.1, 0.1)))
    # on its side, half sunk in the mud: radius 0.29, length 0.88
    def xf(p):
        return (p[1] - 0.44, 0.27 + p[2], p[0])
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.29, 0.0), (0.29, 0.88), (0.0, 0.88)], rust[2], 20, xf=xf)
    for h in (0.29, 0.59):  # the rolling hoops
        lathe(bm, (0, 0, 0), [(0.292, h - 0.015), (0.302, h), (0.292, h + 0.015)], rust[0], 20, xf=xf)
    for k in range(14):  # rust blooms
        a, h = rng.uniform(0, TAU), rng.uniform(0.05, 0.83)
        blob(bm, xf((math.cos(a) * 0.29, h, math.sin(a) * 0.29)), (0.07, 0.07, 0.07), rust[k % 2], segs=6)
    # a hazard trefoil on the end
    lathe(bm, (0, 0, 0), [(0.0, 0.881), (0.16, 0.881), (0.0, 0.882)], yel, 20, xf=xf)
    for t in range(3):
        a = t / 3 * TAU + 0.5
        blob(bm, (0.443, 0.27 + math.sin(a) * 0.07, math.cos(a) * 0.07), (0.004, 0.05, 0.05), blk, segs=6)
    ball(bm, (0.444, 0.27, 0), 0.02, blk, 8)


def trash_crate(bm, C):
    b = C(lin((0.2, 0.45, 0.75)))
    for (mn, mx) in [((-0.3, 0.0, -0.2), (0.3, 0.03, 0.2)),
                     ((-0.3, 0.0, -0.2), (0.3, 0.22, -0.18)), ((-0.3, 0.0, 0.18), (0.1, 0.22, 0.2)),
                     ((-0.3, 0.0, -0.2), (-0.28, 0.22, 0.2)), ((0.28, 0.0, -0.2), (0.3, 0.12, 0.2))]:
        rbox(bm, mn, mx, 0.008, b)
    for k in range(5):  # the slots in its walls
        x = -0.24 + k * 0.1
        rbox(bm, (x, 0.07, -0.205), (x + 0.05, 0.15, -0.175), 0.0, C(lin((0.12, 0.3, 0.55))))


KINDS = ["bottle", "bag", "can", "rings", "line", "net", "tyre", "foam", "flipflop", "butt", "wrapper", "cup", "drum", "crate"]
ALL = {"trash_" + k: globals()["trash_" + k] for k in KINDS}

if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(ALL)):
        build_v2(nm, ALL[nm], lambda p, c: (0.0, 0.0))
