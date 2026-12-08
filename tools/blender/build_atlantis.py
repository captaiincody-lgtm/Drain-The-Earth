"""Builds Atlantis and the sea caves as models/*.glb (vertex colours, Godot metres, standing on y = 0).

  atl_palace        the palace on the acropolis: a stepped round platform, a ring of columns, a drum and
                    a great dome with a lantern and spire (the glowing crystal on top is placed in code)
  atl_temple        a columned temple with a pediment roof, on three steps
  atl_house_a/b     houses: a domed block, and a round tower with a cone roof
  atl_column        a lone column with its capital; atl_column_broken: snapped off, a drum fallen beside it
  atl_arch          a gate: two pylons and an arch, with gold trim
  atl_statue        the sea god on his pedestal, trident raised
  atl_lamp          a slender lamp post with a bowl (its crystal is placed in code)
  atl_wall          a 12 m stretch of ring wall
  atl_crystal       a cluster of crystals (coloured and lit in code: the city's lamps and the caves' glow)
  sea_cave          a hollow rock dome, 30 m across, with a tunnel mouth facing +z: stalactites inside,
                    boulders round its foot (caves.gd: its walls and ceiling for the player)

Run:  python3 tools/blender/build_atlantis.py [name ...]      (needs `pip install bpy`)
"""
import math
import os
import random
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import merge_bm
from build_gear import ball, bez, lathe, tube
from build_reef import build_v2, lin, ttube
from build_stages import g2b
from build_giants import blob, fin

TAU = math.tau

MARBLE = (0.93, 0.9, 0.84)
MARBLE_D = (0.78, 0.74, 0.66)
GOLD = (0.95, 0.75, 0.3)
BRONZE = (0.3, 0.62, 0.58)  # verdigris
CORAL = (0.95, 0.55, 0.55)
MOSS = (0.35, 0.55, 0.42)
DARK = (0.12, 0.13, 0.16)


def box(bm, a, b, mi):
    """an axis box between Godot corners a and b"""
    x0, y0, z0 = a
    x1, y1, z1 = b
    bb = bmesh.new()
    bmesh.ops.create_cube(bb, size=1.0)
    for v in bb.verts:
        g = Vector((v.co.x + 0.5, v.co.z + 0.5, -v.co.y + 0.5))
        v.co = g2b(x0 + g.x * (x1 - x0), y0 + g.y * (y1 - y0), z0 + g.z * (z1 - z0))
    merge_bm(bm, bb, mi)


def cyl(bm, c, r, h, mi, segs=16, r2=None):
    r2 = r if r2 is None else r2
    lathe(bm, c, [(0.0, 0.0), (r, 0.0), (r2, h), (0.0, h)], mi, segs)


def column(bm, x, z, y0, h, r, mi, cap, fluted=True):
    box(bm, (x - r * 1.35, y0, z - r * 1.35), (x + r * 1.35, y0 + r * 0.5, z + r * 1.35), cap)
    lathe(bm, (x, y0 + r * 0.5, z), [(0.0, 0.0), (r * 1.1, 0.0), (r, h * 0.08), (r * 0.9, h - r * 1.2), (0.0, h - r * 1.2)], mi, 14 if fluted else 10)
    lathe(bm, (x, y0 + h - r * 0.75, z), [(0.0, 0.0), (r * 0.95, 0.0), (r * 1.4, r * 0.45), (0.0, r * 0.45)], cap, 14)
    box(bm, (x - r * 1.5, y0 + h - r * 0.3, z - r * 1.5), (x + r * 1.5, y0 + h + r * 0.2, z + r * 1.5), cap)


def prism(bm, x0, x1, z0, z1, y0, h, mi):
    """a gable (triangular prism) along x, over z0..z1, ridge h above y0"""
    b = bmesh.new()
    zc = (z0 + z1) / 2
    pts = [(x, y, z) for x in (x0, x1) for (y, z) in ((y0, z0), (y0 + h, zc), (y0, z1))]
    V = [b.verts.new(g2b(*p)) for p in pts]
    b.faces.new((V[0], V[1], V[2]))
    b.faces.new((V[5], V[4], V[3]))
    for k in range(3):
        k2 = (k + 1) % 3
        b.faces.new((V[k], V[3 + k], V[3 + k2], V[k2]))
    merge_bm(bm, b, mi)


# ------------------------------------------------------------------ the city
def atl_palace(bm, C):
    mb, md, gd, br, dk = C(lin(MARBLE)), C(lin(MARBLE_D)), C(lin(GOLD)), C(lin(BRONZE)), C(lin(DARK))
    for k, (r, h) in enumerate([(27.0, 1.2), (25.0, 2.4), (23.0, 3.6)]):  # stepped round platform
        cyl(bm, (0, 0, 0), r, h, md if k % 2 else mb, 40)
    for k in range(20):  # the colonnade
        a = k / 20 * TAU
        column(bm, math.sin(a) * 20, math.cos(a) * 20, 3.6, 14.0, 1.0, mb, md)
    cyl(bm, (0, 3.6, 0), 16.0, 14.0, mb, 40)  # the drum
    lathe(bm, (0, 17.6, 0), [(0.0, 0.0), (21.5, 0.0), (21.5, 1.4), (0.0, 1.4)], gd, 40)  # gold entablature ring
    for k in range(12):  # dark tall windows in the drum
        a = (k + 0.5) / 12 * TAU
        box(bm, (math.sin(a) * 15.9 - 1.0, 7.0, math.cos(a) * 15.9 - 1.0), (math.sin(a) * 16.05 + 1.0, 14.0, math.cos(a) * 16.05 + 1.0), dk)
    prof = [(17.0 * math.cos(t / 12 * math.pi / 2), 17.0 * 0.9 * math.sin(t / 12 * math.pi / 2)) for t in range(13)]
    lathe(bm, (0, 19.0, 0), prof, br, 40)  # the great dome (verdigris bronze)
    for k in range(16):  # gold ribs on the dome
        a = k / 16 * TAU
        pts = [(math.sin(a) * 17.05 * math.cos(t / 10 * math.pi / 2), 19.0 + 15.35 * math.sin(t / 10 * math.pi / 2), math.cos(a) * 17.05 * math.cos(t / 10 * math.pi / 2)) for t in range(10)]
        tube(bm, pts, 0.35, gd, 5)
    cyl(bm, (0, 34.0, 0), 3.0, 4.0, mb, 16)  # the lantern
    for k in range(8):
        a = k / 8 * TAU
        box(bm, (math.sin(a) * 3.0 - 0.3, 34.5, math.cos(a) * 3.0 - 0.3), (math.sin(a) * 3.05 + 0.3, 37.5, math.cos(a) * 3.05 + 0.3), dk)
    lathe(bm, (0, 38.0, 0), [(0.0, 0.0), (3.6, 0.0), (0.0, 3.0)], gd, 16)
    tube(bm, [(0, 40.5, 0), (0, 44.0, 0)], 0.25, gd, 6)  # the spire (the crystal sits on top)
    for k in range(4):  # grand stairs up the platform, four ways
        a = k / 4 * TAU
        for s in range(4):
            r0 = 27.0 + 3.0 - s * 1.0
            cx, cz = math.sin(a), math.cos(a)
            px, pz = math.cos(a), -math.sin(a)
            c0 = (cx * (r0 - 1.0), cz * (r0 - 1.0))
            box(bm, (c0[0] - px * 5 - 0.1, 0.0, c0[1] - pz * 5 - 0.1), (c0[0] + px * 5 + cx * 1.2 + 0.1, (s + 1) * 0.9, c0[1] + pz * 5 + cz * 1.2 + 0.1), mb)


def atl_temple(bm, C):
    mb, md, gd, br, dk = C(lin(MARBLE)), C(lin(MARBLE_D)), C(lin(GOLD)), C(lin(BRONZE)), C(lin(DARK))
    W, L = 13.0, 20.0
    for k in range(3):  # the stylobate: three steps
        box(bm, (-W - 3 + k, k * 0.6, -L - 3 + k), (W + 3 - k, (k + 1) * 0.6, L + 3 - k), md if k % 2 else mb)
    y0 = 1.8
    for i in range(6):
        for zz in (-L, L):
            column(bm, -W + i * (2 * W / 5), zz, y0, 10.0, 0.85, mb, md)
    for j in range(1, 9):
        for xx in (-W, W):
            column(bm, xx, -L + j * (2 * L / 9), y0, 10.0, 0.85, mb, md)
    box(bm, (-W + 3, y0, -L + 4), (W - 3, y0 + 9.5, L - 4), md)  # the cella
    box(bm, (-2.2, y0, L - 4.05), (2.2, y0 + 6.5, L - 3.9), dk)  # its door
    box(bm, (-W - 1.3, y0 + 10.0, -L - 1.3), (W + 1.3, y0 + 11.4, L + 1.3), mb)  # entablature
    box(bm, (-W - 1.35, y0 + 10.5, -L - 1.35), (W + 1.35, y0 + 11.0, L + 1.35), gd)  # gold frieze band
    b = bmesh.new()
    prism(bm, -W - 1.6, W + 1.6, -L - 1.6, L + 1.6, y0 + 11.4, 0.1, br)  # (placeholder strip under the roof)
    # the pitched roof: a gable along z (the pediments at the ends)
    bb = bmesh.new()
    pts = [(x, y, z) for z in (-L - 1.8, L + 1.8) for (x, y) in ((-W - 1.8, y0 + 11.4), (0.0, y0 + 16.0), (W + 1.8, y0 + 11.4))]
    V = [bb.verts.new(g2b(*p)) for p in pts]
    bb.faces.new((V[0], V[1], V[2]))
    bb.faces.new((V[5], V[4], V[3]))
    for k in range(2):
        bb.faces.new((V[k], V[3 + k], V[4 + k], V[k + 1]))
    bb.faces.new((V[2], V[5], V[3], V[0]))
    merge_bm(bm, bb, br)
    b.free()
    for zz in (-L - 1.85, L + 1.85):  # a gold disc in each pediment
        lathe(bm, (0, y0 + 13.4, zz), [(0.0, -0.1), (1.2, -0.1), (1.2, 0.1), (0.0, 0.1)], gd, 16, axis="z")


def atl_house_a(bm, C):
    wall, trim, dome, dk, cor = C(lin((0.9, 0.86, 0.78))), C(lin(MARBLE_D)), C(lin((0.32, 0.6, 0.75))), C(lin(DARK)), C(lin(CORAL))
    box(bm, (-5, 0, -5), (5, 6, 5), wall)
    box(bm, (-5.4, 6, -5.4), (5.4, 6.7, 5.4), trim)
    prof = [(3.6 * math.cos(t / 8 * math.pi / 2), 3.4 * math.sin(t / 8 * math.pi / 2)) for t in range(9)]
    lathe(bm, (0, 6.7, 0), prof, dome, 20)
    lathe(bm, (0, 10.0, 0), [(0.0, 0.0), (0.35, 0.0), (0.0, 1.0)], trim, 8)
    box(bm, (-1.2, 0, 4.95), (1.2, 3.4, 5.1), dk)  # door
    lathe(bm, (0, 3.4, 5.0), [(0.0, -0.08), (1.2, -0.08), (1.2, 0.08), (0.0, 0.08)], dk, 12, axis="z")  # arched top
    for (x, z) in ((-5.05, 0), (5.05, 0), (0, -5.05)):
        if x:
            box(bm, (x - 0.1, 3.0, -1.0), (x + 0.1, 4.6, 1.0), dk)
        else:
            box(bm, (-1.0, 3.0, z - 0.1), (1.0, 4.6, z + 0.1), dk)
    blob(bm, (4.4, 0.6, 4.6), (1.0, 0.8, 0.9), cor, segs=8)  # coral growing up its corner
    blob(bm, (-4.6, 0.5, -3.0), (0.8, 0.6, 0.8), C(lin(MOSS)), segs=8)


def atl_house_b(bm, C):
    wall, trim, roof, dk = C(lin((0.86, 0.84, 0.88))), C(lin(MARBLE_D)), C(lin((0.75, 0.38, 0.3))), C(lin(DARK))
    cyl(bm, (0, 0, 0), 4.5, 9.0, wall, 20)
    lathe(bm, (0, 9.0, 0), [(0.0, 0.0), (5.0, 0.0), (5.0, 0.6), (0.0, 0.6)], trim, 20)
    lathe(bm, (0, 9.6, 0), [(0.0, 0.0), (5.2, 0.0), (0.0, 5.0)], roof, 20)
    for k in range(5):
        a = k / 5 * TAU + 0.3
        box(bm, (math.sin(a) * 4.45 - 0.5, 5.0, math.cos(a) * 4.45 - 0.5), (math.sin(a) * 4.55 + 0.5, 6.8, math.cos(a) * 4.55 + 0.5), dk)
    box(bm, (-1.0, 0, 4.3), (1.0, 3.2, 4.6), dk)


def atl_column(bm, C):
    mb, md = C(lin(MARBLE)), C(lin(MARBLE_D))
    box(bm, (-2.0, 0, -2.0), (2.0, 1.0, 2.0), md)
    column(bm, 0, 0, 1.0, 12.0, 1.1, mb, md)


def atl_column_broken(bm, C):
    mb, md, ms = C(lin(MARBLE)), C(lin(MARBLE_D)), C(lin(MOSS))
    box(bm, (-2.0, 0, -2.0), (2.0, 1.0, 2.0), md)
    lathe(bm, (0, 1.0, 0), [(0.0, 0.0), (1.2, 0.0), (1.1, 0.5), (1.0, 5.2), (0.6, 6.0), (0.2, 5.5), (0.0, 5.7)], mb, 14)
    lathe(bm, (3.6, 1.1, 1.2), [(0.0, -1.3), (1.05, -1.3), (1.05, 1.3), (0.0, 1.3)], mb, 14, axis="z")  # a fallen drum
    blob(bm, (1.0, 1.2, -0.8), (0.7, 0.5, 0.7), ms, segs=8)


def atl_arch(bm, C):
    mb, md, gd = C(lin(MARBLE)), C(lin(MARBLE_D)), C(lin(GOLD))
    for sx in (-1, 1):
        box(bm, (sx * 9 - 2.2, 0, -2.2), (sx * 9 + 2.2, 15.0, 2.2), mb)
        box(bm, (sx * 9 - 2.6, 0, -2.6), (sx * 9 + 2.6, 1.4, 2.6), md)
        box(bm, (sx * 9 - 2.6, 14.6, -2.6), (sx * 9 + 2.6, 15.6, 2.6), gd)
    pts = [(-9 * math.cos(t / 16 * math.pi), 15.0 + 7.5 * math.sin(t / 16 * math.pi), 0.0) for t in range(17)]
    ttube(bm, pts, [2.0] * 17, mb, 10)
    pts2 = [(-9 * math.cos(t / 16 * math.pi), 15.0 + 7.5 * math.sin(t / 16 * math.pi) + 2.0, 0.0) for t in range(17)]
    ttube(bm, pts2, [0.45] * 17, gd, 6)
    lathe(bm, (0, 24.6, 0), [(0.0, -0.3), (1.6, -0.3), (1.6, 0.3), (0.0, 0.3)], gd, 16, axis="z")  # a gold sun at the keystone


def atl_statue(bm, C):
    mb, md, gd = C(lin((0.86, 0.85, 0.82))), C(lin(MARBLE_D)), C(lin(GOLD))
    box(bm, (-4, 0, -4), (4, 4, 4), md)
    box(bm, (-4.4, 3.6, -4.4), (4.4, 4.4, 4.4), mb)
    lathe(bm, (0, 4.4, 0), [(0.0, 0.0), (3.0, 0.0), (2.2, 4.0), (1.6, 7.5), (0.0, 7.5)], mb, 18)  # his robe
    lathe(bm, (0, 11.9, 0), [(0.0, 0.0), (1.8, 0.0), (2.1, 1.6), (1.4, 3.0), (0.0, 3.2)], mb, 16)  # chest and shoulders
    ball(bm, (0, 16.2, 0), 1.2, mb, 14)  # head
    blob(bm, (0, 15.3, 0.75), (0.9, 1.2, 0.6), mb, segs=10)  # beard
    lathe(bm, (0, 16.9, 0), [(0.0, 0.0), (1.25, 0.0), (1.1, 0.9), (0.0, 0.6)], gd, 12)  # crown
    tube(bm, bez((1.8, 14.3, 0), (3.2, 15.8, 0.3), (3.4, 18.0, 0.2), 6), 0.55, mb, 8)  # his raised arm
    tube(bm, [(3.4, 8.0, 0.2), (3.4, 26.0, 0.2)], 0.22, gd, 6)  # the trident
    for dx in (-0.9, 0.0, 0.9):
        tube(bm, [(3.4 + dx, 25.0, 0.2), (3.4 + dx, 28.0 + (0.6 if dx == 0 else 0), 0.2)], 0.16, gd, 5)
    tube(bm, [(2.4, 25.0, 0.2), (4.4, 25.0, 0.2)], 0.18, gd, 5)
    tube(bm, bez((-1.8, 14.3, 0), (-2.6, 12.5, 0.6), (-2.0, 10.5, 0.9), 6), 0.5, mb, 8)  # the other arm at his side


def atl_lamp(bm, C):
    mb, md, gd = C(lin(MARBLE)), C(lin(MARBLE_D)), C(lin(GOLD))
    box(bm, (-0.8, 0, -0.8), (0.8, 0.6, 0.8), md)
    lathe(bm, (0, 0.6, 0), [(0.0, 0.0), (0.4, 0.0), (0.28, 5.0), (0.0, 5.0)], mb, 10)
    lathe(bm, (0, 5.4, 0), [(0.0, -0.4), (0.3, -0.4), (0.9, 0.3), (0.75, 0.35), (0.0, 0.0)], gd, 12)


def atl_wall(bm, C):
    mb, md, gd = C(lin(MARBLE_D)), C(lin((0.66, 0.62, 0.55))), C(lin(GOLD))
    box(bm, (-6.05, 0, -0.9), (6.05, 4.5, 0.9), mb)
    box(bm, (-6.05, 0, -1.1), (6.05, 0.8, 1.1), md)
    box(bm, (-6.05, 3.3, -0.95), (6.05, 3.6, 0.95), gd)
    for k in range(4):
        x = -4.5 + k * 3.0
        box(bm, (x - 0.7, 4.5, -0.9), (x + 0.7, 5.6, 0.9), mb)


def atl_crystal(bm, C):
    c = C((1.0, 1.0, 1.0))
    rnd = random.Random(11)
    for k in range(5):
        a = k / 5 * TAU + rnd.random()
        lean = 0.15 + 0.25 * (k > 0)
        h = 1.6 if k == 0 else 0.7 + rnd.random() * 0.5
        r = 0.3 if k == 0 else 0.16 + rnd.random() * 0.08
        dx, dz = math.sin(a) * lean * h * (k > 0), math.cos(a) * lean * h * (k > 0)
        ox, oz = (math.sin(a) * 0.25, math.cos(a) * 0.25) if k else (0.0, 0.0)
        b = bmesh.new()
        base = [b.verts.new(g2b(ox + math.sin(q / 6 * TAU) * r, 0.0, oz + math.cos(q / 6 * TAU) * r)) for q in range(6)]
        mid = [b.verts.new(g2b(ox + dx * 0.7 + math.sin(q / 6 * TAU) * r, h * 0.7, oz + dz * 0.7 + math.cos(q / 6 * TAU) * r)) for q in range(6)]
        tip = b.verts.new(g2b(ox + dx, h, oz + dz))
        for q in range(6):
            q2 = (q + 1) % 6
            b.faces.new((base[q], base[q2], mid[q2], mid[q]))
            b.faces.new((mid[q], mid[q2], tip))
        b.faces.new(list(reversed(base)))
        merge_bm(bm, b, c)


# ------------------------------------------------------------------ the sea cave
CAVE_RI, CAVE_HI, CAVE_RO, CAVE_HO = 11.0, 8.0, 15.5, 11.5
CAVE_MOUTH_A, CAVE_MOUTH_P = 0.42, 0.55  # the mouth: half-width (radians round) and height (radians up)


def _cave_n(t, p, k):
    return 1.0 + k * (math.sin(3 * t + 1.3) * math.cos(2 * p) * 0.6 + math.sin(7 * t + 5 * p + 0.4) * 0.35 + math.sin(11 * t - 3 * p) * 0.2)


def sea_cave(bm, C):
    rk, rk2, ins, ms, cor = C(lin((0.45, 0.41, 0.37))), C(lin((0.35, 0.32, 0.3))), C(lin((0.26, 0.24, 0.24))), C(lin(MOSS)), C(lin(CORAL))
    N, M = 56, 12
    rnd = random.Random(7)
    b = bmesh.new()

    def surf(R, H, t, p, k):
        n = _cave_n(t, p, k)
        return (math.sin(t) * math.cos(p) * R * n, math.sin(p) * H * n, math.cos(t) * math.cos(p) * R * n)

    rings_o, rings_i = [], []
    for j in range(M):
        p = j / M * (math.pi / 2)
        rings_o.append([b.verts.new(g2b(*surf(CAVE_RO, CAVE_HO, i / N * TAU, p, 0.09))) for i in range(N)])
        rings_i.append([b.verts.new(g2b(*surf(CAVE_RI, CAVE_HI, i / N * TAU, p, 0.06))) for i in range(N)])
    pole_o = b.verts.new(g2b(0, CAVE_HO * 1.02, 0))
    pole_i = b.verts.new(g2b(0, CAVE_HI * 0.98, 0))

    def in_mouth(i, j):
        t = (i + 0.5) / N * TAU
        t = (t + math.pi) % TAU - math.pi
        return abs(t) < CAVE_MOUTH_A and (j + 0.5) / M * (math.pi / 2) < CAVE_MOUTH_P

    cls = {}
    for j in range(M - 1):
        for i in range(N):
            if in_mouth(i, j):
                continue
            i2 = (i + 1) % N
            fo = b.faces.new((rings_o[j][i], rings_o[j][i2], rings_o[j + 1][i2], rings_o[j + 1][i]))
            fi = b.faces.new((rings_i[j][i], rings_i[j + 1][i], rings_i[j + 1][i2], rings_i[j][i2]))
            yy = j / M
            cls[fo] = ms if (yy > 0.45 and rnd.random() < 0.55) else (rk2 if rnd.random() < 0.3 else rk)
            cls[fi] = ins
    for i in range(N):
        i2 = (i + 1) % N
        cls[b.faces.new((rings_o[M - 1][i], rings_o[M - 1][i2], pole_o))] = ms
        cls[b.faces.new((rings_i[M - 1][i2], rings_i[M - 1][i], pole_i))] = ins
    # the mouth's tunnel: join the inner and outer edges round the hole
    for j in range(M - 1):
        for i in range(N):
            if not in_mouth(i, j):
                continue
            i2 = (i + 1) % N
            if not in_mouth((i - 1) % N, j):  # its left side
                cls[b.faces.new((rings_o[j][i], rings_o[j + 1][i], rings_i[j + 1][i], rings_i[j][i]))] = rk2
            if not in_mouth(i2, j):  # its right side
                cls[b.faces.new((rings_i[j][i2], rings_i[j + 1][i2], rings_o[j + 1][i2], rings_o[j][i2]))] = rk2
            if j + 1 < M and not in_mouth(i, j + 1):  # its top
                cls[b.faces.new((rings_o[j + 1][i], rings_o[j + 1][i2], rings_i[j + 1][i2], rings_i[j + 1][i]))] = rk2
    # skirts down into the sand, so the sloping floor never shows a gap under the walls
    so = [b.verts.new(g2b(v.co.x * 1.04, -4.5, 0) if False else Vector((rings_o[0][i].co.x * 1.04, rings_o[0][i].co.y * 1.04, -4.5))) for i, v in enumerate(rings_o[0])]
    si = [b.verts.new(Vector((rings_i[0][i].co.x * 0.98, rings_i[0][i].co.y * 0.98, -4.5))) for i in range(N)]
    for i in range(N):
        i2 = (i + 1) % N
        cls[b.faces.new((so[i], so[i2], rings_o[0][i2], rings_o[0][i]))] = rk2
        if not in_mouth(i, 0):
            cls[b.faces.new((si[i], rings_i[0][i], rings_i[0][i2], si[i2]))] = ins
    me = bpy.data.meshes.new("cave_tmp")
    for f, c in cls.items():
        f.material_index = c
    b.to_mesh(me)
    b.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    # stalactites hanging from the ceiling, a few stalagmites, boulders round the foot, rocks framing the mouth
    for k in range(26):
        t = rnd.random() * TAU
        p = 0.35 + rnd.random() * 1.0
        x, y, z = surf(CAVE_RI, CAVE_HI, t, p, 0.06)
        L = 1.0 + rnd.random() * 2.2
        lathe(bm, (x * 0.97, y * 0.97 + 0.2, z * 0.97), [(0.0, -L), (0.25 + rnd.random() * 0.2, -0.3), (0.45, 0.2), (0.0, 0.2)], ins, 7)
    for k in range(9):
        t = rnd.random() * TAU
        if abs((t + math.pi) % TAU - math.pi) < CAVE_MOUTH_A + 0.2:
            continue
        r = CAVE_RI * (0.7 + rnd.random() * 0.2)
        lathe(bm, (math.sin(t) * r, -0.6, math.cos(t) * r), [(0.0, 0.0), (0.5 + rnd.random() * 0.3, 0.0), (0.0, 1.2 + rnd.random() * 1.6)], rk2, 7)
    for k in range(14):
        t = k / 14 * TAU + rnd.random() * 0.3
        if abs((t + math.pi) % TAU - math.pi) < CAVE_MOUTH_A + 0.15:
            continue
        r = CAVE_RO + rnd.random() * 1.5
        blob(bm, (math.sin(t) * r, 0.4, math.cos(t) * r), (2.2 + rnd.random() * 1.8, 1.6 + rnd.random() * 1.4, 2.2 + rnd.random() * 1.6), rk if k % 2 else rk2, (0, t, 0), 10)
    for sx in (-1, 1):
        t = sx * (CAVE_MOUTH_A + 0.12)
        blob(bm, (math.sin(t) * (CAVE_RO + 0.5), 2.0, math.cos(t) * (CAVE_RO + 0.5)), (2.4, 3.6, 2.2), rk2, (0, t, 0.2 * sx), 10)
    for k in range(10):  # a little coral and sponge on the outside
        t = rnd.random() * TAU
        p = 0.2 + rnd.random() * 0.9
        x, y, z = surf(CAVE_RO, CAVE_HO, t, p, 0.09)
        blob(bm, (x, y, z), (0.6 + rnd.random() * 0.5, 0.5, 0.6 + rnd.random() * 0.5), cor, (0, t, 0), 8)


ALL = {
    "atl_palace": atl_palace, "atl_temple": atl_temple, "atl_house_a": atl_house_a, "atl_house_b": atl_house_b,
    "atl_column": atl_column, "atl_column_broken": atl_column_broken, "atl_arch": atl_arch, "atl_statue": atl_statue,
    "atl_lamp": atl_lamp, "atl_wall": atl_wall, "atl_crystal": atl_crystal, "sea_cave": sea_cave,
}

if __name__ == "__main__":
    for nm in sys.argv[1:] or list(ALL):
        build_v2(nm, ALL[nm], lambda p, c: (0.0, 0.0), two_sided=(nm == "sea_cave"))
