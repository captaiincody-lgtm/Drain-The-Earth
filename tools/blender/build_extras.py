"""Builds the last extras as models/*.glb (Wind Waker style):

  knit_scarf, knit_scarf_end, knit_mitten, knit_heart, knit_fish, knit_star, knit_warmer
                    Granny's knits: ribbed and striped (the scarf's ends and the charms still swing)
  drink_glass, drink_garnish   the beach-chair drink's hurricane glass, and its bendy straw, lime and pick
                    (the drink itself and the paper umbrella keep their changing colours)
  sec_*             the biggest secrets' one-off landmarks: a wedding ring on a clam, a shipping container
                    of rubber ducks, a 1960s submarine, Atlantis, the Crush Depth Café, the transatlantic
                    cable, a hydrothermal vent city, a kraken skeleton, an alien probe, a note in a bottle,
                    a lost lighthouse and a mixtape (the sunken galleon is the shipwreck model)

Run:  python3 tools/blender/build_extras.py [name ...]      (needs `pip install bpy`)
"""
import math
import os
import random
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import merge_bm
from build_gear import ball, bez, build, disc, lathe, rbox, ring, rot_x, rot_y, rot_z, tube
from build_misc import move, slab
from build_sea import cone, scale
from build_stages import g2b

TAU = math.tau
random.seed(21)


def rib(n, amp):
    """an xf that ribs a lathe around y, like knitting"""
    return lambda p: (p[0] * (1 + amp * math.cos(math.atan2(p[2], p[0]) * n)), p[1], p[2] * (1 + amp * math.cos(math.atan2(p[2], p[0]) * n)))


# ------------------------------------------------------------------ Granny's knits
def knit_scarf(bm, M):  # sc-local (on the torso at y .7): three chunky striped rolls round the neck
    for i, c in enumerate(("knit_red", "knit_cream", "knit_blue")):
        y = -0.035 + i * 0.035
        lathe(bm, (0, y, 0), [(0.35, -0.02), (0.4, -0.025), (0.45, -0.015), (0.46, 0.0), (0.45, 0.015), (0.4, 0.025), (0.35, 0.02)], M(c), 28, closed=True,
              xf=lambda p: (lambda q: (q[0] * 1.1, q[1], q[2]))(rib(20, 0.03)(p)))
    rbox(bm, (0.08, -0.06, 0.36), (0.2, 0.06, 0.46), 0.04, M("knit_red"))  # the knot at the front


def knit_scarf_end(bm, M):  # end-local: hangs down from its top; red with a cream stripe and a fringe
    rbox(bm, (-0.06, -0.24, -0.015), (0.06, 0.0, 0.015), 0.012, M("knit_red"))
    for y in (-0.06, -0.14):
        rbox(bm, (-0.062, y - 0.012, -0.017), (0.062, y + 0.012, 0.017), 0.006, M("knit_red_dark"))
    rbox(bm, (-0.063, -0.22, -0.017), (0.063, -0.18, 0.017), 0.008, M("knit_cream"))
    for k in range(5):
        x = -0.048 + k * 0.024
        tube(bm, [(x, -0.24, 0), (x + 0.004, -0.3, 0.003)], 0.006, M("knit_cream"), 4)


def knit_mitten(bm, M):  # mit-local, on the antenna tip: a red mitten with a thumb and a cream cuff
    lathe(bm, (0, 0, 0), [(0.0, -0.02), (0.07, 0.0), (0.085, 0.07), (0.075, 0.14), (0.04, 0.18), (0.0, 0.19)], M("knit_red"), 14, xf=lambda p: (p[0], p[1], p[2] * 0.65))
    lathe(bm, (0.075, 0.05, 0), [(0.0, -0.03), (0.03, -0.02), (0.032, 0.03), (0.0, 0.05)], M("knit_red"), 8, xf=rot_z(-0.6))
    lathe(bm, (0, 0, 0), [(0.065, -0.07), (0.085, -0.065), (0.088, -0.01), (0.068, 0.0)], M("knit_cream"), 14, closed=True, xf=lambda p: (lambda q: (q[0], q[1], q[2] * 0.7))(rib(14, 0.06)(p)))
    for k in range(3):  # a little snowflake stitch
        a = k / 3 * math.pi
        rbox(bm, (-0.03, -0.004, -0.004), (0.03, 0.004, 0.004), 0.002, M("knit_cream"), xf=lambda p, a=a: (lambda q: (q[0], q[1] + 0.08, q[2] + 0.055))(rot_z(a)(p)))


def knit_heart(bm, M):  # bob-local, hanging below its string: a plump red heart with a cream border stitch
    for s in (-1, 1):
        ball(bm, (s * 0.035, -0.02, 0), 0.05, M("knit_red"), 10, 0.75)
    lathe(bm, (0, -0.08, 0), [(0.0, -0.06), (0.03, -0.04), (0.075, 0.02), (0.0, 0.03)], M("knit_red"), 4, xf=lambda p: (p[0], p[1], p[2] * 0.35))
    tube(bm, [(0, 0.03, 0), (0, -0.01, 0)], 0.01, M("knit_cream"), 5)


def knit_fish(bm, M):  # a blue knitted fish with a lighter tail and a button eye
    lathe(bm, (0, -0.06, 0), [(0.0, -0.1), (0.04, -0.08), (0.06, -0.01), (0.045, 0.06), (0.0, 0.09)], M("knit_blue"), 12, axis="x", xf=lambda p: (p[0], p[1], p[2] * 0.6))
    lathe(bm, (0, -0.06, 0), [(0.0, -0.17), (0.05, -0.15), (0.0, -0.09)], M("knit_blue_light"), 4, axis="x", xf=lambda p: (p[0], p[1], p[2] * 0.3))
    for s in (-1, 1):
        ball(bm, (0.05, -0.045, s * 0.03), 0.012, M("eye"), 6)
    for k in range(3):
        lathe(bm, (0.0 - k * 0.03, -0.06, 0), ring(0.055 - k * 0.006, 0.0, 0.008, 0.004), M("knit_cream"), 12, axis="x", closed=True, xf=lambda p: (p[0], p[1], p[2] * 0.6))


def knit_star(bm, M):  # a yellow five-point star
    b = bmesh.new()
    pts = []
    for k in range(10):
        a = k / 10 * TAU
        r = 0.08 if k % 2 == 0 else 0.035
        pts.append((math.sin(a) * r, -0.08 + math.cos(a) * r))
    top = [b.verts.new(g2b(x, y, 0.018)) for x, y in pts]
    bot = [b.verts.new(g2b(x, y, -0.018)) for x, y in pts]
    ct = b.verts.new(g2b(0, -0.08, 0.03))
    cb = b.verts.new(g2b(0, -0.08, -0.03))
    for i in range(10):
        j = (i + 1) % 10
        b.faces.new((top[i], top[j], ct))
        b.faces.new((bot[j], bot[i], cb))
        b.faces.new((top[j], top[i], bot[i], bot[j]))
    merge_bm(bm, b, M("knit_yellow"))
    tube(bm, [(0, 0.0, 0), (0, -0.01, 0)], 0.008, M("knit_cream"), 4)


def knit_warmer(bm, M):  # leg-local: a ribbed, striped leg warmer from y -.18 down to -.4
    for i in range(5):
        y0 = -0.18 - i * 0.045
        lathe(bm, (0, 0, 0), [(0.1, y0 - 0.045), (0.112, y0 - 0.04), (0.115, y0 - 0.022), (0.112, y0 - 0.005), (0.1, y0)], M("knit_red" if i % 2 == 0 else "knit_cream"), 20, closed=True, xf=rib(16, 0.05))
    lathe(bm, (0, 0, 0), [(0.1, -0.425), (0.118, -0.42), (0.12, -0.405), (0.1, -0.4)], M("knit_blue"), 20, closed=True, xf=rib(16, 0.05))


# ------------------------------------------------------------------ the beach-chair drink
def drink_glass(bm, M):  # a hurricane glass, open at the top (drink-local, like the old one: y -0.085..0.085)
    prof = [(0.0, -0.085), (0.04, -0.085), (0.042, -0.08), (0.012, -0.07), (0.01, -0.055), (0.045, -0.04), (0.05, -0.01), (0.04, 0.03), (0.05, 0.06), (0.066, 0.085), (0.062, 0.085), (0.046, 0.06), (0.036, 0.03), (0.046, -0.01), (0.04, -0.035), (0.0, -0.045)]
    lathe(bm, (0, 0, 0), prof, M("glass"), 20)


def drink_garnish(bm, M):  # a bendy striped straw, a lime wheel on the rim, a cherry on a pick
    pts = [(0.02, -0.03, 0.0), (0.035, 0.12, 0.0), (0.045, 0.16, 0.0), (0.075, 0.18, 0.0), (0.1, 0.19, 0.0)]
    for i in range(len(pts) - 1):
        tube(bm, [pts[i], pts[i + 1]], 0.008, M("roof_a" if i % 2 else "coping"), 6)
    lathe(bm, (-0.062, 0.075, 0.0), [(0.0, -0.007), (0.035, -0.007), (0.038, 0.0), (0.035, 0.007), (0.0, 0.007)], M("lime"), 14, axis="z")
    lathe(bm, (-0.062, 0.075, 0.0), ring(0.033, 0.0, 0.016, 0.006), M("lime_dark"), 14, axis="z", closed=True)
    tube(bm, [(0.0, 0.03, 0.03), (-0.02, 0.16, 0.03)], 0.004, M("wood_light"), 4)
    ball(bm, (-0.015, 0.13, 0.03), 0.016, M("roof_a"), 8)


# ------------------------------------------------------------------ the secret landmarks (group-local)
def sec_ring(bm, M):  # a wedding ring with a big diamond, in an open clam on a little rock
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.75, 0.0), (0.8, 0.12), (0.65, 0.35), (0.0, 0.38)], M("stack_rock"), 9)
    for up in (1, -1):  # the clam, open
        prof = [(0.6 * math.sin(t / 7 * math.pi / 2), 0.2 * math.cos(t / 7 * math.pi / 2) * -up) for t in range(8)]
        xf = (lambda p: (p[0] * (1 + 0.06 * math.cos(math.atan2(p[2], p[0]) * 12)), p[1] + 0.5, p[2] * 0.8)) if up > 0 else \
             (lambda p: (lambda q: (q[0], q[1] + 0.52, q[2] - 0.45))(rot_x(-0.9)((p[0] * (1 + 0.06 * math.cos(math.atan2(p[2], p[0]) * 12)), p[1], p[2] * 0.8 + 0.45))))
        lathe(bm, (0, 0, 0), prof, M("pearl"), 24, xf=xf)
    lathe(bm, (0, 0.85, 0), [(0.22, -0.05), (0.3, -0.06), (0.32, 0.0), (0.3, 0.06), (0.22, 0.05)], M("gold"), 28, axis="z", closed=True)
    lathe(bm, (0, 1.17, 0), [(0.0, -0.1), (0.12, 0.0), (0.1, 0.05), (0.0, 0.07)], M("diamond"), 8)


def sec_ducks(bm, M):  # a ribbed shipping container (7 x 2.6 x 2.6 along x), doors open, rubber ducks spilling out
    rbox(bm, (-3.5, 0.0, -1.3), (3.5, 2.6, 1.3), 0.06, M("container"))
    for k in range(15):
        x = -3.1 + k * 0.45
        for sz in (-1, 1):
            rbox(bm, (x - 0.1, 0.15, sz * 1.3 - 0.05), (x + 0.1, 2.45, sz * 1.3 + 0.05), 0.02, M("container_dark"))
    for y in (0.0, 2.55):
        rbox(bm, (-3.55, y - 0.05, -1.35), (3.55, y + 0.1, 1.35), 0.03, M("container_dark"))
    rbox(bm, (-3.52, 0.1, -1.25), (-3.48, 2.5, 1.25), 0.0, M("void"))  # the open end
    for sz in (-1, 1):  # the two doors swung open
        rbox(bm, (0.0, 0.05, 0.0), (0.06, 2.5, 1.25), 0.02, M("container"), xf=lambda p, sz=sz: (lambda q: (q[0] - 3.55, q[1], q[2] + sz * 1.3))(rot_y(sz * 2.2)((p[0], p[1], p[2] * -sz))))
    for k in range(16):  # the ducks
        x = -4.0 - random.random() * 2.2
        z = (random.random() - 0.5) * 3.0
        y = 0.0 if k > 3 else 0.2 + random.random() * 0.5
        duck(bm, M, (x if k > 3 else -3.0 + random.random() * 0.8, y, z), random.random() * TAU)
    duck(bm, M, (1.0, 2.6, 0.2), 0.8)  # one sitting on the roof


def duck(bm, M, at, yaw, s=1.0):
    xf = lambda p: (lambda q: (q[0] * s + at[0], q[1] * s + at[1], q[2] * s + at[2]))(rot_y(yaw)(p))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.16, 0.02), (0.2, 0.1), (0.16, 0.2), (0.0, 0.22)], M("duck"), 12, xf=lambda p: xf((p[0], p[1], p[2] * 1.3)))
    lathe(bm, (0, 0, 0), [(0.0, 0.18), (0.08, 0.2), (0.11, 0.27), (0.08, 0.36), (0.0, 0.38)], M("duck"), 10, xf=lambda p: xf((p[0], p[1], p[2] + 0.13)))
    lathe(bm, (0, 0, 0), [(0.0, -0.02), (0.05, 0.0), (0.035, 0.06), (0.0, 0.08)], M("beak"), 8, axis="z", xf=lambda p: xf((p[0], p[1] * 0.6 + 0.27, p[2] + 0.22)))
    for e in (-1, 1):
        ball(bm, xf((e * 0.05, 0.31, 0.2)), 0.015 * s, M("eye"), 5)


def sec_sub(bm, M):  # a 1960s submarine lying along x (a yellow hull, a conning tower, portholes, a propeller)
    prof = [(0.0, -4.3), (0.45, -4.1), (0.85, -3.2), (1.08, -1.6), (1.1, 0.0), (1.08, 2.4), (0.95, 3.4), (0.6, 4.0), (0.0, 4.2)]
    lathe(bm, (0, 1.1, 0), prof, M("sub_yellow"), 24, axis="x")
    lathe(bm, (0, 1.1, 0), ring(1.08, -1.0, 0.1, 0.03), M("sub_dark"), 24, axis="x", closed=True)
    lathe(bm, (0, 1.1, 0), ring(1.09, 1.6, 0.1, 0.03), M("sub_dark"), 24, axis="x", closed=True)
    rbox(bm, (-0.8, 1.9, -0.55), (0.8, 3.3, 0.55), 0.25, M("sub_yellow"))
    rbox(bm, (-0.85, 3.25, -0.6), (0.85, 3.4, 0.6), 0.06, M("sub_dark"))
    tube(bm, [(0.3, 3.3, 0.0), (0.3, 4.4, 0.0), (0.6, 4.4, 0.0)], 0.06, M("sub_dark"), 8)  # the periscope
    for k in range(5):
        x = -2.2 + k * 1.1
        for sz in (-1, 1):
            lathe(bm, (x, 1.25, sz * 1.08), [(0.0, -0.03), (0.2, -0.03), (0.25, 0.02), (0.22, 0.07), (0.0, 0.07)], M("brass"), 14, axis="z", xf=lambda p, sz=sz: (p[0], p[1], p[2] * sz))
            lathe(bm, (x, 1.25, sz * 1.13), disc(0.17, -0.01, 0.01), M("sub_glass"), 12, axis="z")
    for k in range(4):  # the propeller and fins at the stern (+x)
        a = k / 4 * TAU
        rbox(bm, (-0.05, 0.1, -0.12), (0.05, 0.6, 0.12), 0.03, M("brass"), xf=lambda p, a=a: (lambda q: (q[0] + 4.3, q[1] + 1.1, q[2]))(rot_x(a)(rot_y(0.4)(p))))
        rbox(bm, (-0.3, 0.6, -0.03), (0.3, 1.05, 0.03), 0.02, M("sub_dark"), xf=lambda p, a=a: (lambda q: (q[0] + 3.6, q[1] + 1.1, q[2]))(rot_x(a + 0.785)(p)))
    for k in range(8):  # rust and barnacle spots
        x = -3 + k * 0.85
        ball(bm, (x, 1.1 + 0.9 * math.cos(k * 1.7), 1.0 * math.sin(k * 1.7)), 0.12, M("rust" if k % 2 else "barnacle"), 6, 0.4)


def sec_atlantis(bm, M):  # a sunken temple: stepped base, fluted columns with capitals, a frieze, a gold dome; coral
    for k, (hx, hz, y0, y1) in enumerate(((5.2, 4.2, -0.3, 0.3), (4.8, 3.8, 0.3, 0.65), (4.5, 3.5, 0.65, 1.0))):
        rbox(bm, (-hx, y0, -hz), (hx, y1, hz), 0.06, M("marble" if k % 2 == 0 else "marble_dark"))
    for x in (-3.6, -1.8, 0.0, 1.8, 3.6):
        for z in (-2.8, 2.8):
            broken = (x, z) == (1.8, 2.8)
            top = 3.0 if broken else 5.3
            lathe(bm, (x, 0, z), [(0.0, 1.0), (0.48, 1.0), (0.48, 1.25), (0.38, 1.35), (0.34, top), (0.0, top)], M("marble"), 16, xf=rib(16, 0.06))
            if not broken:
                rbox(bm, (x - 0.5, 5.3, z - 0.5), (x + 0.5, 5.45, z + 0.5), 0.03, M("marble"))
    lathe(bm, (2.2, 0.35, 4.6), [(0.0, -0.6), (0.34, -0.6), (0.34, 0.6), (0.0, 0.6)], M("marble"), 14, axis="x", xf=rot_y(0.5))  # the fallen drum
    rbox(bm, (-4.6, 5.45, -3.6), (4.6, 6.05, 3.6), 0.05, M("marble_dark"))
    for k in range(20):  # the frieze: gold squares
        x = -4.3 + k * 0.45
        for sz in (-1, 1):
            rbox(bm, (x - 0.12, 5.6, sz * 3.61 - 0.02), (x + 0.12, 5.9, sz * 3.61 + 0.02), 0.01, M("gold"))
    lathe(bm, (0, 0, 0), [(0.0, 6.05), (4.4, 6.05), (3.8, 6.6), (2.0, 7.0), (1.7, 7.1), (0.0, 7.15)], M("marble"), 4, xf=rot_y(math.pi / 4))
    lathe(bm, (0, 0, 0), [(0.0, 7.1)] + [(1.6 * math.cos(t / 8 * math.pi / 2), 7.1 + 1.6 * math.sin(t / 8 * math.pi / 2)) for t in range(9)], M("gold"), 24)
    lathe(bm, (0, 0, 0), [(0.0, 8.7), (0.1, 8.7), (0.06, 9.4), (0.0, 9.45)], M("gold"), 8)
    for k in range(9):  # coral and kelp growing on it
        a = k * 0.7
        p = (math.cos(a) * 4.9, 0.3, math.sin(a) * 3.9)
        for j in range(3):
            tube(bm, bez(p, (p[0] + 0.2 * j, p[1] + 0.6, p[2]), (p[0] + 0.3 * (j - 1), p[1] + 1.0 + 0.2 * j, p[2] + 0.2), 4), 0.06, M("coral" if k % 2 else "kelp"), 5)


def sec_cafe(bm, M):  # the Crush Depth Café: a container café with a striped awning, a sign, a table and stools
    rbox(bm, (-3.5, 0.0, -1.3), (3.5, 2.6, 1.3), 0.06, M("cafe_green"))
    for k in range(15):
        x = -3.1 + k * 0.45
        rbox(bm, (x - 0.1, 0.15, -1.35), (x + 0.1, 2.45, -1.25), 0.02, M("cafe_green_dark"))
    rbox(bm, (-2.6, 0.9, 1.28), (2.6, 2.1, 1.34), 0.03, M("void"))  # the serving hatch
    rbox(bm, (-2.7, 0.85, 1.3), (2.7, 0.95, 1.7), 0.03, M("wood_light"))  # the counter
    for k in range(9):  # the awning
        x = -2.9 + k * 0.65
        slab(bm, [(x, 2.6, 1.3), (x + 0.65, 2.6, 1.3), (x + 0.65, 2.2, 2.4), (x, 2.2, 2.4)], 0.03, M("roof_a" if k % 2 else "coping"))
    rbox(bm, (-1.6, 2.65, 1.2), (1.6, 3.4, 1.3), 0.06, M("cafe_cream"))  # the sign board
    for k, ch in enumerate((0.0, 0.5, 1.0, 1.5, 2.0)):
        ball(bm, (-1.2 + ch * 0.6, 3.02, 1.32), 0.09, M("roof_a" if k % 2 else "cafe_green"), 8, 0.4)
    lathe(bm, (0.5, 0.0, 3.6), [(0.0, 0.0), (0.3, 0.0), (0.06, 0.05), (0.05, 0.95), (0.6, 1.0), (0.6, 1.06), (0.0, 1.07)], M("chrome"), 16)  # a table
    lathe(bm, (0.5, 1.07, 3.6), [(0.0, 0.0), (0.07, 0.0), (0.06, 0.12), (0.0, 0.11)], M("coping"), 10)  # a coffee cup
    for a in (0.0, 2.1, 4.2):
        x, z = 0.5 + math.cos(a) * 1.1, 3.6 + math.sin(a) * 1.1
        lathe(bm, (x, 0, z), [(0.0, 0.0), (0.2, 0.0), (0.04, 0.05), (0.04, 0.6), (0.25, 0.62), (0.25, 0.72), (0.0, 0.73)], M("roof_a"), 12)
    rbox(bm, (-3.2, 0.0, 1.6), (-2.6, 1.2, 2.0), 0.03, M("wood_dark"))  # a sandwich board
    slab(bm, [(-3.15, 1.1, 2.01), (-2.65, 1.1, 2.01), (-2.65, 0.2, 2.01), (-3.15, 0.2, 2.01)], 0.01, M("strap"))
    rbox(bm, (-2.95, 0.3, 2.02), (-2.85, 0.7, 2.03), 0.0, M("coping"))
    rbox(bm, (-1.4, 1.35, 1.36), (1.4, 1.65, 1.42), 0.03, M("roof_a"), xf=lambda p: (lambda q: (q[0], q[1] + 1.5, q[2]))(rot_z(0.12)((p[0], p[1] - 1.5, p[2]))))


def sec_cable(bm, M):  # the transatlantic cable: a thick armoured cable along the floor into a huge plug and socket box
    pts = [(-9.0, 0.3, -2.0), (-5.0, 0.35, -1.0), (-2.0, 0.4, 0.4), (-0.8, 0.6, 0.3)]
    tube(bm, pts, 0.28, M("cable_black"), 12)
    for k in range(7):
        t = k / 6
        p = tuple(pts[0][i] * (1 - t) + pts[2][i] * t for i in range(3))
        lathe(bm, p, ring(0.28, 0.0, 0.1, 0.05), M("cable_band"), 12, axis="x", closed=True, xf=rot_y(-0.3))
    rbox(bm, (-0.9, 0.2, -0.45), (0.1, 1.0, 0.45), 0.1, M("cable_band"))  # the plug
    for sz in (-0.2, 0.2):
        rbox(bm, (0.1, 0.5, sz - 0.06), (0.5, 0.62, sz + 0.06), 0.02, M("brass"))
    rbox(bm, (0.5, 0.0, -0.9), (1.4, 1.4, 0.9), 0.08, M("socket_grey"))  # the socket box
    rbox(bm, (0.45, 0.35, -0.5), (0.52, 0.85, 0.5), 0.02, M("strap"))
    tube(bm, [(1.4, 0.3, 0.0), (5.0, 0.3, 1.5), (9.0, 0.3, 2.5)], 0.28, M("cable_black"), 12)
    slab(bm, [(-0.7, 1.0, 0.47), (-0.1, 1.0, 0.47), (-0.1, 0.6, 0.47), (-0.7, 0.6, 0.47)], 0.02, M("flag"))  # the DO NOT UNPLUG tag
    rbox(bm, (-0.62, 0.75, 0.48), (-0.18, 0.85, 0.49), 0.0, M("roof_a"))


def sec_vent_city(bm, M):  # a little city grown round hydrothermal chimneys: lit windows, domes and walkways
    spots = [(0.0, 0.0, 7.5), (-3.2, -1.5, 5.0), (3.0, 1.8, 5.8), (-1.5, 2.8, 4.2), (2.5, -2.6, 4.6)]
    for x, z, h in spots:
        prof = [(0.0, -0.3), (1.2, -0.3), (1.0, h * 0.3), (0.8, h * 0.65), (0.55, h), (0.4, h + 0.15), (0.3, h)]
        lathe(bm, (x, 0, z), prof, M("vent_rock"), 9, xf=lambda p, x=x: (p[0] * (1 + 0.12 * math.sin(p[1] * 2 + x)), p[1], p[2] * (1 + 0.12 * math.cos(p[1] * 1.6 + x))))
        lathe(bm, (x, 0, z), ring(0.32, h + 0.05, 0.12, 0.08), M("vent_glow"), 10, closed=True)
        for k in range(int(h)):  # lit windows spiralling up
            a = k * 1.4 + x
            r = 1.0 - 0.6 * (k / h)
            rbox(bm, (-0.12, -0.16, -0.03), (0.12, 0.16, 0.03), 0.02, M("window_lit"), xf=lambda p, a=a, r=r, k=k, x=x, z=z: (lambda q: (q[0] + x + math.cos(a) * (r + 0.05), q[1] + 0.8 + k, q[2] + z + math.sin(a) * (r + 0.05)))(rot_y(-a + math.pi / 2)(p)))
    for x, z, r in ((-1.2, -3.2, 1.1), (1.0, 3.6, 0.9), (4.2, -0.3, 0.8)):  # glass-domed houses
        lathe(bm, (x, 0, z), [(0.0, 0.0), (r, 0.0), (r, 0.4), (0.0, 0.4)], M("marble_dark"), 16)
        lathe(bm, (x, 0.4, z), [(r * math.cos(t / 6 * math.pi / 2), r * math.sin(t / 6 * math.pi / 2)) for t in range(7)], M("sub_glass"), 16)
        ball(bm, (x, 0.4, z), r * 0.25, M("window_lit"), 8)
    for a, b in ((spots[0], spots[1]), (spots[0], spots[2]), (spots[0], spots[4])):  # walkways between the towers
        tube(bm, [(a[0], a[2] * 0.4 + 1.5, a[1]), (b[0], b[2] * 0.4 + 1.5, b[1])], 0.14, M("brass"), 6)


def sec_kraken(bm, M):  # a kraken's skeleton: a big skull with a beak, a spine, and curled tentacle bones
    lathe(bm, (-8.0, 1.0, 0.0), [(0.0, -2.0), (1.4, -1.8), (2.0, -0.6), (2.1, 0.5), (1.6, 1.6), (0.0, 2.1)], M("bone"), 18, axis="x", xf=lambda p: (p[0], p[1] * 0.85, p[2]))
    for s in (-1, 1):
        lathe(bm, (-7.4, 1.6, s * 1.3), [(0.0, -0.1), (0.55, -0.05), (0.6, 0.1), (0.0, 0.15)], M("void"), 12, axis="z", xf=lambda p, s=s: (p[0], p[1], p[2] * s))
    cone(bm, (-9.8, 0.6, 0.0), (-10.9, 0.2, 0.0), 0.5, M("beak_dark"), 8)
    for k in range(14):  # vertebrae down the back
        x = -6 + k * 0.9
        lathe(bm, (x, 0.5 - 0.02 * k, 0), [(0.0, -0.25), (0.32 - 0.012 * k, -0.2), (0.36 - 0.012 * k, 0.0), (0.32 - 0.012 * k, 0.2), (0.0, 0.25)], M("bone"), 10, axis="x")
        cone(bm, (x, 0.75, 0.0), (x, 1.3 - 0.03 * k, 0.0), 0.12, M("bone"), 6)
    for k in range(6):  # tentacle bones curling out
        a = k / 6 * TAU
        base = (-6.5, 0.2, 0.0)
        pts = []
        for i in range(12):
            t = i / 11
            r = 1.0 + 5.0 * t
            aa = a + 1.2 * t * t
            pts.append((base[0] + math.cos(aa) * r * 0.9, 0.2 + 0.4 * math.sin(t * 3), base[2] + math.sin(aa) * r))
        for i in range(len(pts) - 1):
            ball(bm, pts[i], 0.26 * (1 - i / 14), M("bone"), 8, 0.8)
        tube(bm, pts, 0.09, M("bone"), 6)


def sec_probe(bm, M):  # an alien probe: a faceted black obelisk with glowing bands, a floating cap and a base ring
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.75, 0.0), (0.6, 0.4), (0.5, 7.2), (0.3, 7.8), (0.0, 8.0)], M("probe"), 6)
    for y in (2.0, 3.6, 5.2, 6.8):
        lathe(bm, (0, 0, 0), [(0.5, y), (0.62, y + 0.03), (0.62, y + 0.09), (0.5, y + 0.12)], M("probe_glow"), 6, closed=True)
    lathe(bm, (0, 0, 0), [(0.0, 8.5), (0.35, 8.65), (0.0, 9.2)], M("probe_glow"), 6)
    lathe(bm, (0, 0, 0), [(1.6, -0.1), (2.2, -0.1), (2.3, 0.1), (1.7, 0.15)], M("probe"), 24, closed=True)
    for k in range(6):
        a = k / 6 * TAU + 0.26
        rbox(bm, (-0.12, 0.05, -0.12), (0.12, 0.5, 0.12), 0.03, M("probe_glow"), xf=lambda p, a=a: (p[0] + math.cos(a) * 1.95, p[1], p[2] + math.sin(a) * 1.95))


def sec_note(bm, M):  # a note in a bottle on a little rock
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.75, 0.0), (0.8, 0.12), (0.65, 0.35), (0.0, 0.38)], M("stack_rock"), 9)
    xf = lambda p: (lambda q: (q[0], q[1] + 0.62, q[2]))(rot_z(1.35)(p))
    lathe(bm, (0, 0, 0), [(0.0, -0.45), (0.2, -0.45), (0.23, -0.4), (0.23, 0.12), (0.12, 0.25), (0.08, 0.38), (0.0, 0.38)], M("glass"), 16, xf=xf)
    lathe(bm, (0, 0, 0), [(0.0, 0.37), (0.075, 0.37), (0.07, 0.5), (0.0, 0.5)], M("wood_light"), 10, xf=xf)
    lathe(bm, (0, 0, 0), [(0.05, -0.35), (0.13, -0.33), (0.14, 0.05), (0.06, 0.06)], M("paper"), 12, closed=True, xf=xf)
    tube(bm, [xf((0.14, -0.15, 0.0)), xf((0.16, -0.15, 0.06))], 0.015, M("roof_a"), 5)


def sec_lighthouse(bm, M):  # a lost lighthouse: a tapering striped tower on rocks, a gallery, a lantern room, a red cap
    for k in range(6):
        y0, y1 = k * 1.67, (k + 1) * 1.67
        lathe(bm, (0, 0, 0), [(1.7 - 0.13 * k, y0), (1.7 - 0.13 * (k + 1), y1)], M("coping" if k % 2 == 0 else "roof_a"), 24)
    rbox(bm, (-0.4, 0.0, 1.45), (0.4, 1.6, 1.62), 0.1, M("wood_dark"))  # the door
    for y in (3.5, 6.5):
        rbox(bm, (-0.2, y, 1.15 if y > 5 else 1.32), (0.2, y + 0.5, 1.3 if y > 5 else 1.48), 0.05, M("window_lit"))
    lathe(bm, (0, 0, 0), [(0.0, 10.0), (1.35, 10.0), (1.35, 10.15), (0.0, 10.15)], M("strap"), 24)
    for k in range(16):  # the gallery railing
        a = k / 16 * TAU
        tube(bm, [(math.cos(a) * 1.3, 10.15, math.sin(a) * 1.3), (math.cos(a) * 1.3, 10.7, math.sin(a) * 1.3)], 0.025, M("strap"), 4)
    lathe(bm, (0, 0, 0), ring(1.28, 10.7, 0.05, 0.05), M("strap"), 24, closed=True)
    lathe(bm, (0, 0, 0), [(0.85, 10.15), (0.85, 11.35)], M("glass"), 16)
    ball(bm, (0, 10.75, 0), 0.4, M("window_lit"), 10)
    lathe(bm, (0, 0, 0), [(0.0, 11.35), (1.05, 11.35), (0.6, 11.9), (0.0, 12.3)], M("roof_a"), 16)
    ball(bm, (0, 12.4, 0), 0.12, M("strap"), 8)
    for k in range(9):  # rocks round its foot
        a = k * 0.7
        ball(bm, (math.cos(a) * 2.0, 0.1, math.sin(a) * 2.0), 0.5 + 0.2 * (k % 3), M("stack_rock"), 7, 0.6)


def sec_mixtape(bm, M):  # a big cassette (the old one: 2 x 0.3 x 1.3), with reels, a label and a window
    rbox(bm, (-1.0, 0.0, -0.65), (1.0, 0.3, 0.65), 0.06, M("cassette"))
    rbox(bm, (-0.78, 0.3, -0.42), (0.78, 0.32, 0.48), 0.01, M("flag"))  # the label
    for k in range(4):
        rbox(bm, (-0.7, 0.32, 0.3 - k * 0.1), (0.4 - 0.2 * (k % 2), 0.325, 0.32 - k * 0.1), 0.0, M("strap"))
    rbox(bm, (-0.55, 0.3, -0.33), (0.55, 0.335, -0.08), 0.02, M("glass"))  # the window
    for x in (-0.45, 0.45):
        lathe(bm, (x, 0.29, -0.2), [(0.0, 0.0), (0.2, 0.0), (0.22, 0.04), (0.0, 0.05)], M("tape_brown"), 16)
        lathe(bm, (x, 0.29, -0.2), [(0.0, 0.0), (0.06, 0.0), (0.06, 0.06), (0.0, 0.06)], M("coping"), 6)
    rbox(bm, (-0.6, 0.0, -0.66), (0.6, 0.15, -0.62), 0.01, M("strap"))
    for x in (-0.85, 0.85):
        for z in (-0.5, 0.5):
            lathe(bm, (x, 0.3, z), disc(0.04, 0.0, 0.012), M("chrome"), 8)


# ------------------------------------------------------------------ the last small props
def pickup_parcel(bm, M):  # a cardboard parcel (.7 x .5 x .55, origin at its bottom), pink tape, a label
    rbox(bm, (-0.35, 0.0, -0.275), (0.35, 0.5, 0.275), 0.03, M("cardboard"))
    rbox(bm, (-0.36, 0.48, -0.06), (0.36, 0.505, 0.06), 0.005, M("party_pink"))
    rbox(bm, (-0.06, 0.48, -0.285), (0.06, 0.505, 0.285), 0.005, M("party_pink"))
    for sx in (-1, 1):
        rbox(bm, (sx * 0.355 - 0.005, 0.0, -0.06), (sx * 0.355 + 0.005, 0.5, 0.06), 0.0, M("party_pink"))
    rbox(bm, (0.08, 0.15, 0.275), (0.28, 0.32, 0.285), 0.005, M("paper"))
    for k in range(3):
        rbox(bm, (0.1, 0.2 + k * 0.035, 0.284), (0.24 - 0.04 * k, 0.21 + k * 0.035, 0.287), 0.0, M("strap"))
    tube(bm, bez((-0.1, 0.5, 0.0), (0.0, 0.62, 0.0), (0.1, 0.5, 0.0), 6), 0.02, M("party_pink"), 5)  # a bow


def pickup_star(bm, M):  # a puffy five-point fallen star (centred; it glows in the game)
    b = bmesh.new()
    pts = []
    for k in range(10):
        a = k / 10 * TAU
        r = 0.42 if k % 2 == 0 else 0.2
        pts.append((math.sin(a) * r, math.cos(a) * r))
    top = [b.verts.new(g2b(x, y, 0.0)) for x, y in pts]
    f = b.verts.new(g2b(0, 0, 0.16))
    k2 = b.verts.new(g2b(0, 0, -0.16))
    for i in range(10):
        j = (i + 1) % 10
        b.faces.new((top[i], top[j], f))
        b.faces.new((top[j], top[i], k2))
    merge_bm(bm, b, M("part"))


def pickup_bottle(bm, M):  # a message bottle (along y, centred like the old one), a cork, a rolled note
    lathe(bm, (0, 0, 0), [(0.0, -0.21), (0.09, -0.21), (0.1, -0.19), (0.1, 0.16), (0.07, 0.25), (0.045, 0.33), (0.045, 0.37), (0.0, 0.37)], M("glass"), 16)
    lathe(bm, (0, 0, 0), ring(0.045, 0.35, 0.02, 0.008), M("glass"), 12, closed=True)
    lathe(bm, (0, 0, 0), [(0.0, 0.35), (0.04, 0.35), (0.046, 0.44), (0.0, 0.45)], M("wood_light"), 10)
    lathe(bm, (0, 0, 0), [(0.04, -0.15), (0.06, -0.14), (0.065, 0.14), (0.045, 0.15)], M("paper"), 12, closed=True)
    tube(bm, [(0.065, 0.0, 0.0), (0.07, 0.0, 0.03)], 0.012, M("roof_a"), 5)


def sand_castle(bm, M):  # a sand castle on its mound: a crenellated keep, four towers with cones, a moat line, a flag
    lathe(bm, (0, 0, 0), [(0.0, -0.05), (0.92, -0.05), (0.86, 0.12), (0.72, 0.33), (0.0, 0.35)], M("sand_wet"), 18)
    rbox(bm, (-0.3, 0.33, -0.3), (0.3, 0.82, 0.3), 0.04, M("sand"))
    for sx in (-1, 0, 1):
        for sz in (-1, 1):
            rbox(bm, (sx * 0.22 - 0.06, 0.82, sz * 0.27 - 0.03), (sx * 0.22 + 0.06, 0.92, sz * 0.27 + 0.03), 0.015, M("sand"))
            rbox(bm, (sz * 0.27 - 0.03, 0.82, sx * 0.22 - 0.06), (sz * 0.27 + 0.03, 0.92, sx * 0.22 + 0.06), 0.015, M("sand"))
    rbox(bm, (-0.09, 0.33, 0.29), (0.09, 0.56, 0.31), 0.03, M("sand_wet"))  # the gate
    for t in range(4):
        a = t * TAU / 4 + math.pi / 4
        x, z = math.cos(a) * 0.5, math.sin(a) * 0.5
        lathe(bm, (x, 0, z), [(0.0, 0.33), (0.18, 0.33), (0.16, 0.88), (0.2, 0.9), (0.0, 0.92)], M("sand"), 10, xf=rib(10, 0.05))
        lathe(bm, (x, 0, z), [(0.0, 0.9), (0.19, 0.9), (0.0, 1.18)], M("sand"), 10)
        ball(bm, (x + math.cos(a) * 0.17, 0.62, z + math.sin(a) * 0.17), 0.025, M("seashell"), 5, 0.6)
    tube(bm, [(0, 0.82, 0), (0, 1.38, 0)], 0.012, M("wood_light"), 4)
    slab(bm, [(0.0, 1.36, 0.0), (0.22, 1.29, 0.0), (0.0, 1.22, 0.0)], 0.01, M("roof_a"))
    lathe(bm, (0, 0, 0), ring(0.86, 0.02, 0.05, 0.02), M("sand_wet"), 24, closed=True)
    for k in range(5):  # little shells pressed into the mound
        a = k * 1.3
        ball(bm, (math.cos(a) * 0.8, 0.1, math.sin(a) * 0.8), 0.035, M("seashell"), 6, 0.5)


def boat_wheel(bm, M):  # the Speed Boat's steering wheel (in the wheel node: the rim lies in the x-y plane... axis z)
    lathe(bm, (0, 0, 0), [(0.17, -0.025), (0.2, -0.03), (0.23, 0.0), (0.2, 0.03), (0.17, 0.025)], M("strap"), 24, axis="y", closed=True)
    lathe(bm, (0, 0, 0), disc(0.05, -0.04, 0.04), M("chrome"), 12)
    for k in range(3):
        a = k / 3 * TAU
        tube(bm, [(math.cos(a) * 0.04, 0, math.sin(a) * 0.04), (math.cos(a) * 0.18, 0, math.sin(a) * 0.18)], 0.015, M("chrome"), 5)
    for k in range(8):  # grips round the rim
        a = (k + 0.5) / 8 * TAU
        ball(bm, (math.cos(a) * 0.2, 0.0, math.sin(a) * 0.2), 0.028, M("strap"), 6)


def boat_prop(bm, M):  # the Speed Boat's propeller: three twisted bronze blades on a hub (axis z, spins about z)
    lathe(bm, (0, 0, 0), [(0.0, -0.08), (0.06, -0.06), (0.07, 0.04), (0.0, 0.12)], M("brass"), 12, axis="z")
    for k in range(3):
        a = k / 3 * TAU
        rbox(bm, (-0.06, 0.05, -0.012), (0.06, 0.33, 0.012), 0.02, M("brass"), xf=lambda p, a=a: rot_z(a)(rot_y(0.5)(p)))


def drain_grate(bm, M):  # the depot's intake drain (node-local; the dark pit and the swirling water are the game's)
    HX, HZ = 2.2, 1.6
    rbox(bm, (-HX - 0.3, -0.5, -HZ - 0.3), (HX + 0.3, 0.02, -HZ + 0.02), 0.06, M("stone"))
    rbox(bm, (-HX - 0.3, -0.5, HZ - 0.02), (HX + 0.3, 0.02, HZ + 0.3), 0.06, M("stone"))
    rbox(bm, (-HX - 0.3, -0.5, -HZ), (-HX + 0.02, 0.02, HZ), 0.06, M("stone"))
    rbox(bm, (HX - 0.02, -0.5, -HZ), (HX + 0.3, 0.02, HZ), 0.06, M("stone"))
    for (a, b) in (((-HX - 0.05, -HZ - 0.07), (HX + 0.05, -HZ + 0.07)), ((-HX - 0.05, HZ - 0.07), (HX + 0.05, HZ + 0.07)),
                   ((-HX - 0.07, -HZ), (-HX + 0.07, HZ)), ((HX - 0.07, -HZ), (HX + 0.07, HZ))):
        rbox(bm, (a[0], -0.03, a[1]), (b[0], 0.05, b[1]), 0.015, M("drain_steel"))
    for i in range(15):
        x = -HX + (i + 0.5) * HX * 2 / 15
        rbox(bm, (x - 0.045, -0.03, -HZ), (x + 0.045, 0.04, HZ), 0.012, M("drain_steel"))
    rbox(bm, (-HX, -0.04, -0.05), (HX, 0.03, 0.05), 0.01, M("drain_steel"))
    for sx in (-1, 1):  # bolts at the corners, and a stencilled drop on the kerb
        for sz in (-1, 1):
            ball(bm, (sx * (HX + 0.15), 0.03, sz * (HZ + 0.15)), 0.05, M("drain_steel"), 6, 0.5)
    lathe(bm, (0, 0.025, HZ + 0.16), [(0.0, -0.005), (0.09, -0.005), (0.0, 0.006)], M("drop_blue"), 12)


def screen_frame(bm, M):  # the big screen's two carved posts, its frame and a little palm-leaf crest (W 8, H 4.5, y0 2.6)
    W, H, y0 = 8.0, 4.5, 2.6
    for s in (-1, 1):
        x = s * (W * 0.5 - 0.6)
        lathe(bm, (x, 0, -0.25), [(0.0, -0.3), (0.24, -0.3), (0.2, 0.0)] + [(0.18 if k % 2 else 0.2, 0.6 * k) for k in range(1, 9)] + [(0.0, 5.3)], M("wood_dark"), 10)
        lathe(bm, (x, 0, -0.25), disc(0.3, -0.35, 0.05), M("stone"), 10)
    rbox(bm, (-W / 2 - 0.25, y0 - 0.25, -0.24), (W / 2 + 0.25, y0 + H + 0.25, 0.02), 0.1, M("screen_frame"))
    rbox(bm, (-W / 2 - 0.32, y0 - 0.32, -0.1), (W / 2 + 0.32, y0 - 0.17, 0.06), 0.04, M("wood"))
    rbox(bm, (-W / 2 - 0.32, y0 + H + 0.17, -0.1), (W / 2 + 0.32, y0 + H + 0.32, 0.06), 0.04, M("wood"))
    for k in range(5):  # palm fronds fanned over the top
        a = (k - 2) * 0.35
        tip = (math.sin(a) * 1.6, y0 + H + 0.3 + math.cos(a) * 1.1, -0.1)
        P = bez((0.0, y0 + H + 0.3, -0.1), ((tip[0]) * 0.5, tip[1] + 0.3, -0.1), tip, 4)
        b = bmesh.new()
        L = [b.verts.new(g2b(p[0] - 0.12 * (1 - i / 4) * math.cos(a), p[1] + 0.12 * (1 - i / 4) * math.sin(a), p[2])) for i, p in enumerate(P)]
        R = [b.verts.new(g2b(p[0] + 0.12 * (1 - i / 4) * math.cos(a), p[1] - 0.12 * (1 - i / 4) * math.sin(a), p[2])) for i, p in enumerate(P)]
        for i in range(4):
            b.faces.new((L[i], L[i + 1], R[i + 1], R[i]))
        merge_bm(bm, b, M("frond"))
    ball(bm, (0, y0 + H + 0.35, -0.05), 0.18, M("coconut"), 8)


def tsunami_wave(bm, M):  # the tsunami: a curling wave along x (220 m), its section about 1 unit (the game scales it)
    sec = [(-0.35, -1.8), (0.1, -1.2), (0.6, -0.6), (1.05, 0.0), (1.3, 0.45), (1.25, 0.8), (1.05, 1.05), (0.88, 1.08), (0.82, 0.9), (0.85, 0.72), (0.6, 0.62), (0.2, 0.64), (-0.35, 0.8)]
    N = 44
    b = bmesh.new()
    rows = []
    for i in range(N + 1):
        x = -110 + 220 * i / N
        e = min(1.0, (110 - abs(x)) / 25)  # it tapers at the ends
        w = 1 + 0.08 * math.sin(x * 0.11) + 0.05 * math.sin(x * 0.37)
        rows.append([b.verts.new(g2b(x, y * e * w, z * (0.6 + 0.4 * e))) for y, z in sec])
    n = len(sec)
    for i in range(N):
        for k in range(n):
            b.faces.new((rows[i][k], rows[i][(k + 1) % n], rows[i + 1][(k + 1) % n], rows[i + 1][k]))
    b.faces.new(rows[0])
    b.faces.new(list(reversed(rows[-1])))
    merge_bm(bm, b, M("part"))


def tsunami_foam(bm, M):  # the foam along the wave's lip and its back, as lumpy white tubes
    for line, (y, z, r) in enumerate(((1.12, 0.95, 0.16), (1.3, 0.5, 0.1), (1.05, 0.1, 0.07))):
        pts = []
        for i in range(45):
            x = -108 + 216 * i / 44
            e = min(1.0, (110 - abs(x)) / 25)
            pts.append((x, y * e + 0.05 * math.sin(x * 0.5 + line), z * (0.6 + 0.4 * e)))
        tube(bm, pts, r, M("foam"), 7)
        for i in range(0, 45, 2):
            x = pts[i][0]
            ball(bm, (x, pts[i][1] + 0.04, pts[i][2]), r * (1.2 + 0.5 * math.sin(i * 2.3 + line)), M("foam"), 6, 0.8)


ALL = {nm: fn for nm, fn in globals().items() if callable(fn) and nm.split("_")[0] in ("knit", "drink", "sec", "pickup", "sand", "boat", "drain", "screen", "tsunami") and fn.__module__ == "__main__"}

if __name__ == "__main__":
    for nm in (sys.argv[1:] or sorted(ALL)):
        build(nm, ALL[nm])
