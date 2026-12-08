"""Builds the big sea creatures and the deep-sea kinds as models/*.glb (Wind Waker style, vertex colours,
head toward +z, origin at the body's middle). UV2 = (swim weight, glow): the game's shaders bend the tail
by the weight and light up the glowing parts.

  whale_humpback, whale_blue, whale_sperm, whale_orca   15, 25, 16 and 7.5 m (their backs are walkable:
                          giants.gd reads the body profile from data/giants.json, written here)
  dolphin                 2.6 m, with the dorsal fin you hold on to
  squid_giant             a 12 m giant squid: red mantle, eight arms, two long feeding tentacles
  squid_colossal          a bulky colossal squid with glowing dinner-plate eyes
  lev_head, lev_seg, lev_tail   the leviathan: a horned head with glowing eyes, a body segment (6 m) and
                          a finned tail; giants.gd strings ~30 segments into one 180 m serpent
  fish_hatchet, fish_angler, fish_gulper, fish_vampire, fish_dumbo, fish_seapig, fish_tripod, fish_snail
                          the deep-sea kinds (about 1 m: life.gd scales them), for life.gd's swim shaders
  fish_tuna, fish_sunfish, fish_grouper, fish_oarfish, fish_sixgill, fish_rattail, fish_siphon
                          bigger fish for the open water (also 1 m, scaled up to 2-20 m in life.gd)
  mermaid_a, mermaid_b, mermaid_c
                          mermaids (2.3 m, swimming prone; three colourings), for the mermaid visit and Atlantis

Run:  python3 tools/blender/build_giants.py [name ...]      (needs `pip install bpy`)
"""
import json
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
from build_reef import build_v2, lin, ribbon, ttube
from build_stages import g2b

TAU = math.tau
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def clamp(v, a=0.0, b=1.0):
    return max(a, min(b, v))


def body(bm, rings, segs, colfn, sides_e=1.0):
    """a body of rings along z (Godot): rings = [(z, r, sx, sy, yoff, e)], each a superellipse (e < 1 boxier)
    scaled (sx, sy) and lifted yoff; faces coloured by colfn(centre) -> class"""
    b = bmesh.new()
    R = []
    for (z, r, sx, sy, yo, e) in rings:
        ring = []
        for q in range(segs):
            a = q / segs * TAU
            c, s = math.cos(a), math.sin(a)
            x = math.copysign(abs(c) ** e, c) * r * sx
            y = math.copysign(abs(s) ** e, s) * r * sy + yo
            ring.append(b.verts.new(g2b(x, y, z)))
        R.append(ring)
    for k in range(len(R) - 1):
        for q in range(segs):
            b.faces.new((R[k][q], R[k][(q + 1) % segs], R[k + 1][(q + 1) % segs], R[k + 1][q]))
    b.faces.new(R[0])
    b.faces.new(list(reversed(R[-1])))
    for f in b.faces:
        c = sum((Vector((v.co.x, v.co.z, -v.co.y)) for v in f.verts), Vector()) / len(f.verts)
        f.material_index = colfn(c)
    merge_bm_keep(bm, b)


def merge_bm_keep(bm, b):
    """merge keeping each face's own class"""
    me = bpy.data.meshes.new("tmp")
    b.to_mesh(me)
    b.free()
    off = len(bm.verts)
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def blob(bm, c, s, mi, rot=(0, 0, 0), segs=14):
    """an ellipsoid: centre c, radii s (Godot), rotated by Euler rot (Godot axes, radians: x, y, z)"""
    b = bmesh.new()
    bmesh.ops.create_uvsphere(b, u_segments=segs, v_segments=max(6, segs // 2), radius=1.0)
    rx, ry, rz = rot
    for v in b.verts:
        g = Vector((v.co.x * s[0], v.co.z * s[1], -v.co.y * s[2]))
        g = Matrix.Rotation(rx, 3, "X") @ g
        g = Matrix.Rotation(rz, 3, "Z") @ g
        g = Matrix.Rotation(ry, 3, "Y") @ g
        v.co = g2b(g.x + c[0], g.y + c[1], g.z + c[2])
    merge_bm(bm, b, mi)


def fin(bm, pts, thick, mi):
    """a fin: a flat polygon (Godot points in a plane) given thickness along its normal, edges bevelled by
    pulling the outline in on both faces"""
    P = [Vector(p) for p in pts]
    n = (P[1] - P[0]).cross(P[2] - P[0]).normalized()
    ctr = sum(P, Vector()) / len(P)
    b = bmesh.new()
    top = [b.verts.new(g2b(*(p + n * thick * 0.5 + (ctr - p) * 0.04))) for p in P]
    bot = [b.verts.new(g2b(*(p - n * thick * 0.5 + (ctr - p) * 0.04))) for p in P]
    rim = [b.verts.new(g2b(*p)) for p in P]
    L = len(P)
    for k in range(L):
        k2 = (k + 1) % L
        b.faces.new((top[k], top[k2], rim[k2], rim[k]))
        b.faces.new((rim[k], rim[k2], bot[k2], bot[k]))
    b.faces.new(top)
    b.faces.new(list(reversed(bot)))
    merge_bm(bm, b, mi)


PROFILES = {}


# ------------------------------------------------------------------ whales and dolphins
def whale(bm, C, L, prof, top, belly, flip_col, dorsal, flipper, fluke, belly_y=-0.25, extra=None, key=None):
    """a whale L long along z (head +z): prof = [(t 0 tail .. 1 snout, r, sx, sy, yoff, e)], scaled by L"""
    rings = [((t - 0.5) * L, r * L, sx, sy, yo * L, e) for (t, r, sx, sy, yo, e) in prof]
    if key:
        PROFILES[key] = {"len": L, "rings": [[z, r * sx, r * sy, yo] for (z, r, sx, sy, yo, e) in rings]}
    body(bm, rings, 28, lambda c: belly if c.y < belly_y * L * 0.12 + (0.02 * L if c.z > 0.3 * L else 0) else top)
    # dorsal fin: (t, height, length, lean back)
    t, h, l, lean = dorsal
    z0 = (t - 0.5) * L
    rt = _r_at(rings, z0)
    fin(bm, [(0, rt[1] + rt[2] - 0.05 * L * 0.02, z0 + l * 0.5), (0, rt[1] + rt[2] + h, z0 - l * lean), (0, rt[1] + rt[2] - 0.02, z0 - l * 0.5)], max(0.06, l * 0.12), top)
    # pectoral flippers: (t, length, width, droop, colour)
    t, fl, fw, droop = flipper
    z0 = (t - 0.5) * L
    rt = _r_at(rings, z0)
    for s in (-1, 1):
        base = (s * rt[0] * 0.85, rt[2] - rt[1] * 0.35, z0)
        tip = (s * (rt[0] * 0.85 + fl), rt[2] - rt[1] * 0.35 - fl * droop, z0 - fl * 0.35)
        fin(bm, [base, (base[0], base[1], base[2] + fw * 0.3), ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2, (base[2] + tip[2]) / 2 + fw * 0.25), tip,
                 ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2 - 0.02, (base[2] + tip[2]) / 2 - fw * 0.25), (base[0], base[1], base[2] - fw * 0.7)], max(0.05, fw * 0.18), flip_col)
    # flukes: span, chord, at the tail
    span, chord = fluke
    zt = -0.5 * L + 0.01 * L
    for s in (-1, 1):
        fin(bm, [(0, 0, zt + chord * 0.3), (s * span * 0.45, 0, zt - chord * 0.1), (s * span * 0.52, 0, zt - chord * 0.7), (s * span * 0.3, 0, zt - chord * 0.45),
                 (s * 0.06 * span, 0, zt - chord * 0.6)], max(0.05, chord * 0.12), top)
    if extra:
        extra(bm, rings)


def _r_at(rings, z):
    """(half width, half height, centre y) of the body at z"""
    for k in range(len(rings) - 1):
        z0, z1 = rings[k][0], rings[k + 1][0]
        if z0 <= z <= z1:
            u = (z - z0) / (z1 - z0) if z1 > z0 else 0
            a, b = rings[k], rings[k + 1]
            r = a[1] + (b[1] - a[1]) * u
            return (r * (a[2] + (b[2] - a[2]) * u), r * (a[3] + (b[3] - a[3]) * u), a[4] + (b[4] - a[4]) * u)
    a = rings[-1]
    return (a[1] * a[2], a[1] * a[3], a[4])


def eyes_at(bm, C, x, y, z, r, white=None):
    blk = C((0.01, 0.01, 0.01))
    for s in (-1, 1):
        if white is not None:
            blob(bm, (s * x, y, z), (r * 0.6, r * 1.2, r * 1.6), white)
        ball(bm, (s * (x + r * 0.15), y, z), r, blk, 10)


def whale_humpback(bm, C):
    top = C(lin((0.2, 0.24, 0.3)))
    bel = C(lin((0.85, 0.86, 0.88)))
    knob = C(lin((0.3, 0.33, 0.38)))
    prof = [(0.0, 0.012, 1.0, 0.45, 0, 1), (0.08, 0.03, 0.9, 0.7, 0, 1), (0.2, 0.06, 0.95, 0.95, 0, 1), (0.4, 0.1, 1.0, 1.0, 0.0, 1),
            (0.6, 0.11, 1.05, 0.98, -0.005, 1), (0.78, 0.095, 1.05, 0.85, -0.01, 1), (0.9, 0.07, 1.0, 0.62, -0.015, 0.9), (0.97, 0.04, 0.95, 0.45, -0.02, 0.9), (1.0, 0.008, 0.8, 0.3, -0.02, 1)]

    def knobs(bm, rings):
        rnd = random.Random(3)
        for k in range(14):
            z = (0.82 + 0.15 * rnd.random() - 0.5) * 15
            w, h, yo = _r_at(rings, z)
            x = (rnd.random() - 0.5) * w * 0.8
            blob(bm, (x, yo + h * 0.92, z), (0.13, 0.08, 0.13), knob, segs=8)
        eyes_at(bm, C, 0.95, -0.2, 4.9, 0.09)
    whale(bm, C, 15.0, prof, top, bel, bel, (0.3, 0.45, 1.3, 0.5), (0.68, 4.5, 1.0, 0.35), (4.6, 1.6), -0.3, knobs, "whale_humpback")


def whale_blue(bm, C):
    top = C(lin((0.36, 0.46, 0.58)))
    bel = C(lin((0.7, 0.76, 0.82)))
    prof = [(0.0, 0.008, 1.0, 0.45, 0, 1), (0.1, 0.02, 0.9, 0.7, 0, 1), (0.25, 0.04, 0.95, 0.95, 0, 1), (0.45, 0.055, 1.0, 1.0, 0, 1),
            (0.65, 0.06, 1.05, 0.95, 0, 1), (0.82, 0.055, 1.1, 0.8, -0.003, 0.9), (0.93, 0.04, 1.1, 0.55, -0.006, 0.8), (1.0, 0.012, 0.9, 0.35, -0.008, 0.8)]

    def extra(bm, rings):
        rnd = random.Random(5)
        mot = C(lin((0.48, 0.58, 0.7)))
        for k in range(40):  # mottling
            z = (rnd.random() * 0.8 + 0.1 - 0.5) * 25
            w, h, yo = _r_at(rings, z)
            a = rnd.random() * math.pi * 0.8 + 0.1 * math.pi
            blob(bm, (math.cos(a) * w * 0.985, yo + math.sin(a) * h * 0.985, z), (0.35, 0.05, 0.5), mot, (0, 0, a - math.pi / 2), 8)
        eyes_at(bm, C, 1.3, -0.45, 8.6, 0.1)
    whale(bm, C, 25.0, prof, top, bel, top, (0.22, 0.35, 1.0, 0.6), (0.7, 2.6, 0.7, 0.3), (6.0, 1.8), -0.3, extra, "whale_blue")


def whale_sperm(bm, C):
    top = C(lin((0.27, 0.26, 0.28)))
    bel = C(lin((0.42, 0.4, 0.42)))
    prof = [(0.0, 0.012, 1.0, 0.45, 0, 1), (0.1, 0.03, 0.85, 0.75, 0, 1), (0.28, 0.07, 0.9, 1.0, 0, 1), (0.5, 0.1, 0.95, 1.0, 0, 1),
            (0.66, 0.11, 0.92, 1.05, 0.005, 0.75), (0.86, 0.11, 0.9, 1.05, 0.01, 0.5), (0.97, 0.105, 0.88, 1.0, 0.01, 0.45), (1.0, 0.06, 0.8, 0.9, 0.01, 0.5)]

    def extra(bm, rings):
        jaw = C(lin((0.85, 0.85, 0.82)))
        tube(bm, [(0, -1.45, 2.0), (0, -1.55, 4.5), (0, -1.45, 7.4)], 0.32, jaw, 10)  # the narrow lower jaw
        for k in range(9):  # wrinkles
            z = -4 + k * 0.9
            w, h, yo = _r_at(rings, z)
            lathe(bm, (0, yo, z), [(w * 1.005, -0.04), (w * 1.02, 0.0), (w * 1.005, 0.04)], top, 24, axis="z", xf=lambda p, h=h, w=w: (p[0], p[1] * h / w, p[2]))
        eyes_at(bm, C, 1.6, -0.6, 3.0, 0.1)
    whale(bm, C, 16.0, prof, top, bel, top, (0.35, 0.45, 1.6, 0.4), (0.62, 1.3, 0.6, 0.4), (4.2, 1.4), -0.6, extra, "whale_sperm")


def whale_orca(bm, C):
    top = C(lin((0.03, 0.03, 0.04)))
    wh = C((0.95, 0.95, 0.95))
    prof = [(0.0, 0.01, 1.0, 0.45, 0, 1), (0.12, 0.04, 0.9, 0.75, 0, 1), (0.3, 0.085, 0.95, 1.0, 0, 1), (0.5, 0.11, 1.0, 1.0, 0, 1),
            (0.72, 0.105, 1.0, 0.95, -0.005, 1), (0.88, 0.08, 0.95, 0.8, -0.01, 0.95), (0.97, 0.045, 0.85, 0.6, -0.01, 1), (1.0, 0.01, 0.7, 0.4, -0.01, 1)]

    def extra(bm, rings):
        for s in (-1, 1):  # the eye patches and the saddle
            blob(bm, (s * 0.56, 0.18, 2.55), (0.12, 0.2, 0.55), wh, (0, s * 0.35, 0), 10)
        blob(bm, (0, 0.62, -0.6), (0.55, 0.12, 0.6), C(lin((0.55, 0.57, 0.62))), segs=12)
        eyes_at(bm, C, 0.55, 0.12, 2.75, 0.05)
    whale(bm, C, 7.5, prof, top, wh, top, (0.5, 1.8, 0.9, 0.15), (0.72, 1.1, 0.7, 0.3), (2.4, 0.8), -0.2, extra, "whale_orca")


def dolphin(bm, C):
    top = C(lin((0.42, 0.48, 0.56)))
    bel = C(lin((0.88, 0.9, 0.92)))
    L = 2.6
    prof = [(0.0, 0.012, 1.0, 0.5, 0, 1), (0.15, 0.04, 0.9, 0.8, 0, 1), (0.35, 0.085, 0.95, 1.0, 0.0, 1), (0.55, 0.105, 1.0, 1.0, 0.0, 1),
            (0.75, 0.095, 1.0, 0.95, 0.0, 1), (0.86, 0.07, 0.95, 0.85, 0.005, 1), (0.9, 0.035, 0.9, 0.7, -0.01, 1), (0.98, 0.025, 0.9, 0.6, -0.012, 1), (1.0, 0.008, 0.8, 0.5, -0.012, 1)]

    def extra(bm, rings):
        eyes_at(bm, C, 0.16, 0.03, 0.82, 0.025)
        tube(bm, [(-0.04, -0.035, 1.15), (0, -0.045, 1.2), (0.04, -0.035, 1.15)], 0.006, C((0.1, 0.1, 0.1)), 4, False)  # the smile
    whale(bm, C, L, prof, top, bel, top, (0.55, 0.32, 0.38, 0.6), (0.68, 0.36, 0.2, 0.35), (0.75, 0.24), -0.1, extra, "dolphin")


def whale_uv(L):
    return lambda p, c: (clamp((-p[2] / L + 0.05) / 0.55) ** 1.5, 0.0)


# ------------------------------------------------------------------ squids
def squid(bm, C, L, col, dark, eye_glow, bulk):
    """mantle along +z, head and arms toward -z (it swims mantle-first)"""
    sk = C(lin(col))
    dk = C(lin(dark))
    eye = C((1.0, 1.0, 1.0))
    pup = C((0.0, 0.0, 0.0))
    M = L * 0.25
    lathe(bm, (0, 0, 0), [(0.0, M), (0.18 * M * bulk, M * 0.92), (0.26 * M * bulk, M * 0.6), (0.27 * M * bulk, M * 0.2), (0.24 * M * bulk, 0.0), (0.0, -0.02 * M)], sk, 18, axis="z")
    for s in (-1, 1):  # fins near the tip
        fin(bm, [(s * 0.05 * M, 0, M * 0.95), (s * 0.45 * M * bulk, 0, M * 0.72), (s * 0.08 * M, 0, M * 0.52)], 0.03 * M, dk)
    blob(bm, (0, 0, -0.1 * M), (0.2 * M * bulk, 0.2 * M * bulk, 0.18 * M), sk, segs=14)  # the head
    for s in (-1, 1):
        ball(bm, (s * 0.19 * M * bulk, 0.02 * M, -0.1 * M), 0.08 * M * bulk, eye, 12)
        ball(bm, (s * 0.24 * M * bulk, 0.02 * M, -0.1 * M), 0.045 * M * bulk, eye_glow if eye_glow is not None else pup, 10)
    for k in range(8):  # eight arms
        a = k / 8 * TAU + 0.2
        r0 = 0.12 * M * bulk
        Lr = M * 1.1
        pts = [(math.cos(a) * (r0 + 0.12 * Lr * t), math.sin(a) * (r0 + 0.12 * Lr * t), -0.25 * M - Lr * t) for t in [i / 8 for i in range(9)]]
        ttube(bm, pts, [0.05 * M * bulk * (1 - 0.85 * i / 8) + 0.004 for i in range(9)], sk, 6)
    for s in (-1, 1):  # two long feeding tentacles with clubs
        Lt = M * (2.6 if bulk < 1.2 else 1.6)
        pts = [(s * 0.06 * M, 0.02 * M, -0.25 * M - Lt * t) for t in [i / 12 for i in range(13)]]
        ttube(bm, pts, [0.025 * M] * 13, sk, 5)
        blob(bm, (s * 0.06 * M, 0.02 * M, -0.25 * M - Lt * 1.02), (0.05 * M, 0.035 * M, 0.16 * M), dk, segs=8)


def squid_giant(bm, C):
    squid(bm, C, 12.0, (0.72, 0.18, 0.16), (0.5, 0.1, 0.1), None, 1.0)


def squid_colossal(bm, C):
    glow = C((0.5, 0.95, 1.0))
    squid(bm, C, 10.0, (0.55, 0.1, 0.14), (0.35, 0.05, 0.1), glow, 1.6)


def squid_uv(L):
    return lambda p, c: (clamp(-p[2] / (L * 0.9)), 1.0 if c == 4 else 0.0)


# ------------------------------------------------------------------ the leviathan
LEV_R = 3.0
LEV_SEG = 6.0


def lev_colors(C):
    return (C(lin((0.06, 0.14, 0.17))), C(lin((0.2, 0.3, 0.28))), C((0.3, 1.0, 0.95)), C(lin((0.12, 0.2, 0.22))))


def lev_head(bm, C):
    sk, bl, glow, plate = lev_colors(C)
    tooth = C(lin((0.9, 0.88, 0.8)))
    rings = [(-1.0, LEV_R, 1.0, 1.0, 0, 1), (2.0, LEV_R * 1.15, 1.1, 0.95, 0.2, 1), (5.0, LEV_R * 1.05, 1.15, 0.8, 0.5, 0.85), (8.0, LEV_R * 0.8, 1.15, 0.6, 0.6, 0.8),
             (10.5, LEV_R * 0.45, 1.1, 0.45, 0.5, 0.8), (11.8, LEV_R * 0.1, 1.0, 0.4, 0.4, 1)]
    body(bm, rings, 24, lambda c: bl if c.y < -0.6 else sk)
    # the lower jaw, a little open, and its teeth
    body(bm, [(1.0, LEV_R * 0.8, 1.05, 0.45, -1.6, 1), (5.0, LEV_R * 0.8, 1.05, 0.4, -2.1, 0.9), (9.5, LEV_R * 0.45, 1.0, 0.35, -2.2, 0.9), (11.0, LEV_R * 0.1, 1.0, 0.3, -2.2, 1)], 20, lambda c: bl)
    for k in range(9):
        z = 4 + k * 0.8
        for s in (-1, 1):
            w = _r_at([(r[0], r[1], r[2], r[3], r[4], r[5]) for r in rings], z)[0] * 0.85
            tube(bm, [(s * w, -0.6, z), (s * w * 0.95, -1.4, z + 0.1)], 0.12, tooth, 5)
    for s in (-1, 1):  # glowing eyes, horns swept back, a row of lights along the jaw
        blob(bm, (s * 2.4, 1.2, 7.2), (0.35, 0.45, 0.8), glow, (0, s * 0.3, 0), 12)
        tube(bm, bez((s * 1.6, 2.2, 4.0), (s * 2.6, 4.0, 1.0), (s * 2.2, 4.4, -3.0), 8), 0.35, plate, 7)
        for k in range(6):
            ball(bm, (s * (2.3 - k * 0.15), -1.9, 8.5 - k * 1.2), 0.18, glow, 6)
    for k in range(5):  # crest spines
        z = 4.5 - k * 1.4
        fin(bm, [(0, 2.6, z + 0.6), (0, 4.2 - k * 0.2, z - 0.6), (0, 2.6, z - 0.8)], 0.2, plate)


def lev_seg(bm, C):
    sk, bl, glow, plate = lev_colors(C)
    rings = [(-LEV_SEG * 0.55, LEV_R * 0.92, 1.0, 1.0, 0, 1), (-LEV_SEG * 0.25, LEV_R, 1.0, 1.0, 0, 1), (LEV_SEG * 0.25, LEV_R, 1.0, 1.0, 0, 1), (LEV_SEG * 0.55, LEV_R * 0.92, 1.0, 1.0, 0, 1)]
    body(bm, rings, 22, lambda c: bl if c.y < -LEV_R * 0.5 else sk)
    fin(bm, [(0, LEV_R * 0.9, 2.2), (0, LEV_R + 1.6, -0.8), (0, LEV_R * 0.9, -2.2)], 0.2, plate)  # a dorsal spine
    for s in (-1, 1):
        for k in range(3):  # glowing spots down the flanks
            ball(bm, (s * LEV_R * 0.97, 0.2 - k * 0.15, -1.8 + k * 1.8), 0.25, glow, 8)
    for k in range(3):  # belly plates
        lathe(bm, (0, 0, -2 + k * 2), [(LEV_R * 0.99, -0.5), (LEV_R * 1.03, 0.0), (LEV_R * 0.99, 0.5)], plate, 22, axis="z",
              xf=lambda p: (p[0], p[1] if p[1] < -LEV_R * 0.4 else p[1] * 0.97, p[2]))


def lev_tail(bm, C):
    sk, bl, glow, plate = lev_colors(C)
    rings = [(LEV_SEG * 0.55, LEV_R * 0.9, 1.0, 1.0, 0, 1), (0.0, LEV_R * 0.7, 1.0, 1.0, 0, 1), (-6.0, LEV_R * 0.4, 1.0, 1.0, 0, 1), (-12.0, LEV_R * 0.12, 1.0, 1.0, 0, 1), (-14.0, 0.05, 1.0, 1.0, 0, 1)]
    body(bm, rings, 20, lambda c: bl if c.y < -0.5 else sk)
    fin(bm, [(0, 0, -6), (0, 5, -14), (0, 0.5, -16), (0, -5, -14)], 0.25, plate)  # a big tail fin
    for k in range(5):
        ball(bm, (0, 0.6, -2 - k * 2.4), 0.3, glow, 8)


# ------------------------------------------------------------------ the deep-sea kinds (about 1 m, head +z)
def fish_hatchet(bm, C):
    sv = C(lin((0.78, 0.82, 0.88)))
    dk = C(lin((0.3, 0.33, 0.4)))
    gl = C((0.4, 0.8, 1.0))
    body(bm, [(-0.35, 0.02, 0.4, 0.8, 0.0, 1), (-0.2, 0.1, 0.35, 1.3, 0.05, 1), (0.05, 0.18, 0.3, 1.5, 0.0, 1), (0.25, 0.14, 0.33, 1.4, 0.03, 1), (0.35, 0.03, 0.4, 1.0, 0.06, 1)], 18,
         lambda c: dk if c.y > 0.18 else sv)
    fin(bm, [(0, 0.0, -0.32), (0, 0.12, -0.5), (0, -0.12, -0.5)], 0.01, dk)
    for k in range(7):
        ball(bm, (0, -0.24 + 0.01 * k, 0.2 - k * 0.07), 0.02, gl, 6)
    for s in (-1, 1):
        ball(bm, (s * 0.04, 0.12, 0.27), 0.04, C((0.95, 0.95, 0.95)), 8)
        ball(bm, (s * 0.06, 0.13, 0.28), 0.025, C((0.0, 0.0, 0.0)), 6)


def fish_angler(bm, C):
    sk = C(lin((0.12, 0.09, 0.1)))
    mouth = C(lin((0.35, 0.1, 0.12)))
    tooth = C((0.95, 0.95, 0.9))
    gl = C((0.75, 1.0, 0.5))
    blob(bm, (0, 0, 0), (0.33, 0.3, 0.38), sk, segs=18)
    blob(bm, (0, -0.06, 0.22), (0.26, 0.12, 0.18), mouth, segs=14)
    for k in range(9):  # needle teeth along the jaw
        a = (k / 8 - 0.5) * 2.4
        x, z = math.sin(a) * 0.25, 0.25 + math.cos(a) * 0.13
        tube(bm, [(x, -0.02, z), (x * 1.05, -0.12, z + 0.04)], 0.015, tooth, 4)
        tube(bm, [(x, -0.1, z), (x * 1.05, 0.0, z + 0.04)], 0.012, tooth, 4)
    tube(bm, bez((0, 0.28, 0.12), (0, 0.65, 0.2), (0, 0.45, 0.62), 10), 0.015, sk, 5)  # the rod
    ball(bm, (0, 0.42, 0.66), 0.07, gl, 10)  # the lure
    fin(bm, [(0, 0, -0.34), (0, 0.18, -0.55), (0, -0.18, -0.55)], 0.02, sk)
    for s in (-1, 1):
        ball(bm, (s * 0.15, 0.14, 0.24), 0.035, C((0.85, 0.85, 0.8)), 8)


def fish_gulper(bm, C):
    sk = C(lin((0.1, 0.08, 0.12)))
    in_ = C(lin((0.3, 0.12, 0.2)))
    gl = C((1.0, 0.45, 0.6))
    blob(bm, (0, 0, 0.15), (0.2, 0.22, 0.32), sk, segs=16)
    blob(bm, (0, -0.02, 0.3), (0.17, 0.17, 0.2), in_, segs=14)
    pts = [(0.03 * math.sin(t * 9), 0.0, 0.0 - 0.9 * t) for t in [i / 14 for i in range(15)]]
    ttube(bm, pts, [0.07 * (1 - t / 15) + 0.008 for t in range(15)], sk, 6)
    ball(bm, pts[-1], 0.03, gl, 6)
    ball(bm, (0, 0.1, 0.42), 0.02, C((0.8, 0.8, 0.8)), 6)


def fish_vampire(bm, C):
    sk = C(lin((0.45, 0.08, 0.12)))
    web = C(lin((0.2, 0.04, 0.08)))
    gl = C((0.45, 0.75, 1.0))
    lathe(bm, (0, 0, 0), [(0.0, 0.45), (0.14, 0.38), (0.2, 0.15), (0.17, -0.05), (0.0, -0.08)], sk, 16, axis="z")
    for s in (-1, 1):
        blob(bm, (s * 0.2, 0, 0.28), (0.12, 0.02, 0.08), sk, (0, 0, 0), 10)  # ear fins
        ball(bm, (s * 0.12, 0.05, 0.02), 0.06, gl, 10)  # big blue eyes
    for k in range(8):  # arms joined by the cloak
        a = k / 8 * TAU
        tube(bm, bez((math.cos(a) * 0.12, math.sin(a) * 0.12, -0.05), (math.cos(a) * 0.3, math.sin(a) * 0.3, -0.25), (math.cos(a) * 0.22, math.sin(a) * 0.22, -0.48), 6), 0.02, sk, 5)
    lathe(bm, (0, 0, 0), [(0.13, -0.06), (0.3, -0.25), (0.24, -0.45)], web, 16, axis="z")


def fish_dumbo(bm, C):
    sk = C(lin((0.95, 0.65, 0.55)))
    dk = C(lin((0.8, 0.45, 0.4)))
    blob(bm, (0, 0.15, 0), (0.25, 0.3, 0.25), sk, segs=16)
    for s in (-1, 1):  # the ear fins (they flap: swim weight in UV2)
        blob(bm, (s * 0.34, 0.25, 0), (0.16, 0.03, 0.11), dk, (0, 0, s * 0.3), 10)
        ball(bm, (s * 0.14, 0.15, 0.17), 0.045, C((0.05, 0.05, 0.05)), 8)
    lathe(bm, (0, 0, 0), [(0.2, -0.05), (0.38, -0.2), (0.3, -0.25), (0.12, -0.12)], sk, 18)  # webbed arms, a skirt


def fish_seapig(bm, C):
    sk = C(lin((0.98, 0.72, 0.75)))
    dk = C(lin((0.9, 0.55, 0.6)))
    body(bm, [(-0.4, 0.05, 1.0, 0.8, 0.15, 1), (-0.3, 0.14, 1.0, 0.85, 0.15, 1), (0.2, 0.16, 1.0, 0.9, 0.16, 1), (0.38, 0.1, 1.0, 0.85, 0.15, 1), (0.42, 0.02, 1.0, 0.8, 0.15, 1)], 16, lambda c: sk)
    for k in range(5):
        z = -0.28 + k * 0.14
        for s in (-1, 1):
            tube(bm, [(s * 0.1, 0.06, z), (s * 0.16, 0.0, z)], 0.03, sk, 5)  # tube feet
    for k in range(3):
        a = (k - 1) * 0.6
        tube(bm, bez((math.sin(a) * 0.06, 0.28, 0.3), (math.sin(a) * 0.14, 0.42, 0.32), (math.sin(a) * 0.2, 0.46, 0.22), 5), 0.022, dk, 5)


def fish_tripod(bm, C):
    sk = C(lin((0.35, 0.35, 0.38)))
    fin_ = C(lin((0.2, 0.2, 0.22)))
    body(bm, [(-0.45, 0.02, 0.6, 0.8, 0.35, 1), (-0.25, 0.06, 0.7, 1.0, 0.36, 1), (0.1, 0.09, 0.8, 1.0, 0.38, 1), (0.3, 0.07, 0.8, 0.9, 0.38, 1), (0.4, 0.02, 0.8, 0.8, 0.38, 1)], 14, lambda c: sk)
    for s in (-1, 1):  # two pelvic stilts and the tail stilt: it stands on them
        tube(bm, bez((s * 0.04, 0.3, 0.08), (s * 0.15, 0.1, 0.0), (s * 0.18, 0.0, -0.05), 6), 0.008, fin_, 4)
        tube(bm, bez((s * 0.05, 0.4, 0.15), (s * 0.15, 0.6, 0.15), (s * 0.25, 0.7, 0.3), 6), 0.006, fin_, 4)
    tube(bm, bez((0, 0.35, -0.44), (0, 0.15, -0.6), (0, 0.0, -0.7), 6), 0.008, fin_, 4)
    ball(bm, (0.03, 0.42, 0.33), 0.012, C((0.0, 0.0, 0.0)), 6)


def fish_snail(bm, C):
    sk = C(lin((0.97, 0.82, 0.84)))
    body(bm, [(-0.5, 0.01, 0.4, 1.2, 0.0, 1), (-0.3, 0.05, 0.5, 1.3, 0.0, 1), (0.0, 0.11, 0.8, 1.05, 0.0, 1), (0.2, 0.15, 0.95, 0.95, 0.0, 1), (0.36, 0.12, 1.0, 0.85, -0.01, 1), (0.42, 0.03, 0.9, 0.7, -0.01, 1)], 18, lambda c: sk)
    fin(bm, [(0, 0.12, 0.1), (0, 0.06, -0.5), (0, -0.06, -0.5), (0, -0.12, 0.1)], 0.01, sk)
    for s in (-1, 1):
        ball(bm, (s * 0.09, 0.05, 0.3), 0.025, C((0.1, 0.1, 0.12)), 6)


# ------------------------------------------------------------------ bigger fish for the open water (about 1 m; life.gd scales them up)
def fish_tuna(bm, C):
    top = C(lin((0.08, 0.14, 0.32)))
    belly = C(lin((0.85, 0.88, 0.92)))
    yel = C(lin((0.95, 0.8, 0.15)))
    body(bm, [(-0.48, 0.015, 0.6, 1.0, 0.0, 1), (-0.38, 0.05, 0.7, 1.0, 0.0, 1), (-0.15, 0.13, 0.8, 1.0, 0.0, 1), (0.1, 0.16, 0.85, 1.0, 0.0, 1), (0.3, 0.13, 0.85, 0.95, 0.0, 1), (0.45, 0.06, 0.8, 0.85, -0.01, 1), (0.5, 0.01, 0.7, 0.8, -0.01, 1)], 20,
         lambda c: top if c.y > -0.02 else belly)
    fin(bm, [(0, 0.0, -0.46), (0, 0.24, -0.62), (0, 0.18, -0.52), (0, 0.0, -0.5), (0, -0.18, -0.52), (0, -0.24, -0.62)], 0.012, top)  # the crescent tail
    fin(bm, [(0, 0.15, 0.12), (0, 0.32, -0.02), (0, 0.14, -0.08)], 0.012, top)  # first dorsal
    fin(bm, [(0, 0.12, -0.12), (0, 0.24, -0.22), (0, 0.1, -0.24)], 0.01, yel)  # second dorsal and anal fins
    fin(bm, [(0, -0.12, -0.12), (0, -0.24, -0.22), (0, -0.1, -0.24)], 0.01, yel)
    for k in range(6):  # the yellow finlets toward the tail
        z = -0.27 - k * 0.035
        ball(bm, (0, 0.09 - k * 0.012, z), 0.012, yel, 5)
        ball(bm, (0, -0.09 + k * 0.012, z), 0.012, yel, 5)
    for sx in (-1, 1):
        fin(bm, [(sx * 0.12, 0.0, 0.15), (sx * 0.34, -0.04, -0.06), (sx * 0.13, -0.02, 0.05)], 0.01, top)  # long pectorals
        ball(bm, (sx * 0.1, 0.04, 0.36), 0.03, C((0.9, 0.9, 0.85)), 8)
        ball(bm, (sx * 0.115, 0.045, 0.37), 0.018, C((0.02, 0.02, 0.02)), 6)


def fish_sunfish(bm, C):
    sk = C(lin((0.55, 0.58, 0.62)))
    dk = C(lin((0.35, 0.37, 0.42)))
    lt = C(lin((0.8, 0.82, 0.84)))
    body(bm, [(-0.2, 0.1, 0.25, 2.6, 0.0, 0.8), (-0.12, 0.28, 0.28, 1.25, 0.0, 0.9), (0.05, 0.34, 0.3, 1.15, 0.0, 1), (0.22, 0.28, 0.32, 1.05, 0.0, 1), (0.32, 0.14, 0.4, 1.0, 0.0, 1), (0.36, 0.03, 0.5, 0.8, 0.0, 1)], 22,
         lambda c: lt if c.y < -0.2 else sk)
    fin(bm, [(0, 0.3, 0.0), (0, 0.85, -0.08), (0, 0.8, -0.2), (0, 0.28, -0.14)], 0.03, dk)  # the tall dorsal
    fin(bm, [(0, -0.3, 0.0), (0, -0.85, -0.08), (0, -0.8, -0.2), (0, -0.28, -0.14)], 0.03, dk)  # and anal fin
    fin(bm, [(0, 0.34, -0.2), (0, 0.15, -0.3), (0, -0.15, -0.3), (0, -0.34, -0.2)], 0.04, dk)  # the clavus (its stubby rudder)
    for sx in (-1, 1):
        blob(bm, (sx * 0.1, 0.02, 0.18), (0.02, 0.06, 0.04), dk, segs=8)
        ball(bm, (sx * 0.09, 0.08, 0.27), 0.035, C((0.92, 0.92, 0.9)), 8)
        ball(bm, (sx * 0.1, 0.08, 0.28), 0.02, C((0.03, 0.03, 0.03)), 6)
    blob(bm, (0, -0.02, 0.36), (0.04, 0.035, 0.02), dk, segs=8)  # the little round mouth


def fish_grouper(bm, C):
    sk = C(lin((0.42, 0.33, 0.22)))
    sp = C(lin((0.26, 0.2, 0.14)))
    lt = C(lin((0.72, 0.64, 0.5)))
    body(bm, [(-0.45, 0.04, 0.5, 1.0, 0.0, 1), (-0.3, 0.13, 0.55, 1.0, 0.0, 1), (-0.05, 0.2, 0.7, 1.0, 0.0, 1), (0.2, 0.21, 0.75, 0.95, 0.0, 1), (0.38, 0.15, 0.85, 0.9, -0.02, 1), (0.47, 0.06, 0.9, 0.8, -0.03, 1)], 22,
         lambda c: lt if c.y < -0.12 else (sp if (math.sin(c.z * 40) + math.sin(c.y * 37 + c.z * 13)) > 1.1 else sk))
    fin(bm, [(0, 0.0, -0.42), (0, 0.16, -0.6), (0, -0.16, -0.6)], 0.02, sp)  # a broad round tail
    fin(bm, [(0, 0.17, 0.25), (0, 0.3, 0.1), (0, 0.27, -0.3), (0, 0.12, -0.34)], 0.02, sp)  # the long spiny dorsal
    fin(bm, [(0, -0.15, -0.05), (0, -0.26, -0.2), (0, -0.12, -0.3)], 0.02, sp)
    blob(bm, (0, -0.05, 0.42), (0.13, 0.07, 0.08), lt, segs=12)  # the big underbite
    for sx in (-1, 1):
        fin(bm, [(sx * 0.15, -0.03, 0.15), (sx * 0.3, -0.1, 0.0), (sx * 0.15, -0.08, 0.02)], 0.015, sp)
        ball(bm, (sx * 0.13, 0.08, 0.32), 0.035, C((0.85, 0.75, 0.3)), 8)
        ball(bm, (sx * 0.145, 0.085, 0.33), 0.02, C((0.03, 0.03, 0.03)), 6)


def fish_oarfish(bm, C):
    sv = C(lin((0.82, 0.86, 0.92)))
    red = C(lin((0.9, 0.18, 0.2)))
    gl = C((1.0, 0.45, 0.45))
    N = 30
    pts = [(0.0, 0.0, 0.5 - t / N) for t in range(N + 1)]  # 1 m long, very thin: life.gd scales it to 5-8 m
    body(bm, [(p[2], 0.05 * (0.4 + 0.6 * min(1, (k + 1) / 4)) * (1 - 0.8 * k / N), 0.25, 1.0, 0.0, 1) for k, p in reversed(list(enumerate(pts)))], 10, lambda c: sv)
    for k in range(N - 2):  # the red crest all along its back
        z = 0.45 - k / N
        fin(bm, [(0, 0.04, z), (0, 0.075, z - 0.012), (0, 0.04, z - 0.033)], 0.003, red)
    for k in range(4):  # and the long red plumes on its head
        tube(bm, bez((0, 0.05, 0.47), (0, 0.16 + k * 0.03, 0.44 - k * 0.02), (0, 0.2 + k * 0.03, 0.34 - k * 0.04), 6), 0.004, red, 4)
    ball(bm, (0, 0.0, -0.5), 0.008, gl, 5)
    for sx in (-1, 1):
        ball(bm, (sx * 0.012, 0.012, 0.47), 0.008, C((0.05, 0.05, 0.05)), 5)


def fish_sixgill(bm, C):
    top = C(lin((0.3, 0.27, 0.24)))
    belly = C(lin((0.55, 0.52, 0.48)))
    eye = C((0.45, 1.0, 0.55))
    body(bm, [(-0.5, 0.01, 0.8, 1.0, 0.03, 1), (-0.35, 0.04, 0.85, 1.0, 0.01, 1), (-0.1, 0.09, 1.0, 0.9, 0.0, 1), (0.15, 0.11, 1.05, 0.85, 0.0, 1), (0.35, 0.09, 1.1, 0.75, -0.01, 1), (0.48, 0.03, 1.0, 0.65, -0.02, 1)], 18,
         lambda c: top if c.y > -0.03 else belly)
    fin(bm, [(0, 0.03, -0.45), (0, 0.11, -0.66), (0, 0.0, -0.58), (0, -0.04, -0.5)], 0.01, top)  # the long upper tail lobe
    fin(bm, [(0, 0.08, -0.2), (0, 0.17, -0.27), (0, 0.07, -0.32)], 0.01, top)  # one dorsal fin, far back
    for sx in (-1, 1):
        fin(bm, [(sx * 0.1, -0.04, 0.17), (sx * 0.27, -0.1, 0.0), (sx * 0.1, -0.06, 0.06)], 0.01, top)
        for g in range(6):  # its six gill slits
            ball(bm, (sx * 0.1, 0.0, 0.3 - g * 0.025), 0.01, belly, 4)
        ball(bm, (sx * 0.07, 0.035, 0.4), 0.022, eye, 8)  # big green eyes that shine in a light


def fish_rattail(bm, C):
    sk = C(lin((0.48, 0.5, 0.52)))
    dk = C(lin((0.3, 0.32, 0.36)))
    eye = C((0.6, 0.8, 1.0))
    body(bm, [(-0.55, 0.004, 1.0, 1.0, 0.0, 1), (-0.3, 0.02, 0.8, 1.2, 0.0, 1), (-0.05, 0.06, 0.8, 1.3, 0.0, 1), (0.15, 0.11, 0.85, 1.15, 0.0, 1), (0.3, 0.12, 0.95, 1.0, 0.0, 1), (0.42, 0.08, 1.0, 0.9, -0.02, 1), (0.47, 0.02, 1.0, 0.7, -0.03, 1)], 16,
         lambda c: dk if c.y > 0.06 else sk)
    fin(bm, [(0, 0.1, 0.15), (0, 0.25, 0.08), (0, 0.08, 0.02)], 0.01, dk)
    fin(bm, [(0, -0.04, 0.0), (0, -0.06, -0.5), (0, -0.01, -0.5)], 0.005, dk)  # the fin along its rat tail
    tube(bm, [(0, -0.08, 0.4), (0, -0.13, 0.4)], 0.006, dk, 4)  # chin barbel
    for sx in (-1, 1):
        ball(bm, (sx * 0.07, 0.04, 0.33), 0.04, eye, 8)  # huge eyes


def fish_siphon(bm, C):
    stem = C(lin((0.9, 0.55, 0.7)))
    bell = C((1.0, 0.6, 0.9))
    lite = C((0.6, 0.85, 1.0))
    N = 20
    pts = [(0.012 * math.sin(k * 1.3), 0.0, 0.5 - k / N) for k in range(N + 1)]
    tube(bm, pts, 0.006, stem, 5)  # a 1 m stalk (life.gd scales the whole colony to 10-20 m)
    blob(bm, (0, 0, 0.5), (0.03, 0.03, 0.04), lite, segs=10)  # the float
    for k in range(1, N):
        p = pts[k]
        blob(bm, (p[0], p[1] - 0.012, p[2]), (0.02, 0.016, 0.02), bell if k % 2 else lite, segs=8)
        for q in (-1, 1):
            tube(bm, [(p[0], p[1] - 0.02, p[2]), (p[0] + q * 0.02, p[1] - 0.07, p[2] - 0.01)], 0.002, bell, 3)


# ------------------------------------------------------------------ mermaids (about 2.3 m, swimming prone: head +z, back +y)
def _mermaid(bm, C, skin, hair, tail, fin_c, top):
    sk = C(lin(skin))
    hr = C(lin(hair))
    tl = C(lin(tail))
    fn_ = C(lin(fin_c))
    sh = C(lin(top))
    eye = C((0.05, 0.06, 0.12))
    # the tail, hips to fluke (scales in rings of slightly darker colour)
    body(bm, [(-1.25, 0.03, 0.9, 0.6, 0.0, 1), (-1.05, 0.06, 1.0, 0.7, 0.0, 1), (-0.75, 0.1, 1.05, 0.85, 0.0, 1), (-0.4, 0.14, 1.1, 0.9, 0.0, 1), (-0.1, 0.16, 1.15, 0.9, 0.0, 1), (0.05, 0.15, 1.15, 0.85, 0.0, 1)], 16,
         lambda c: tl)
    for k in range(5):  # a frilly fin along the tail's back, and the fluke
        z = -0.2 - k * 0.2
        fin(bm, [(0, 0.1 - k * 0.012, z), (0, 0.18 - k * 0.015, z - 0.08), (0, 0.09 - k * 0.012, z - 0.17)], 0.01, fn_)
    for sx in (-1, 1):
        fin(bm, [(0, 0.0, -1.2), (sx * 0.38, 0.03, -1.52), (sx * 0.28, 0.0, -1.6), (sx * 0.08, 0.0, -1.42)], 0.015, fn_)
        fin(bm, [(sx * 0.12, -0.04, -0.15), (sx * 0.3, -0.06, -0.3), (sx * 0.14, -0.05, -0.32)], 0.01, fn_)  # little hip fins
    # the torso, the shell top and a belt of shells at the waist
    body(bm, [(0.04, 0.15, 1.15, 0.85, 0.0, 1), (0.18, 0.13, 1.2, 0.8, 0.0, 1), (0.36, 0.14, 1.35, 0.8, 0.0, 1), (0.46, 0.12, 1.45, 0.75, 0.0, 1), (0.52, 0.05, 1.2, 0.7, 0.0, 1)], 16, lambda c: sk)
    for sx in (-1, 1):
        blob(bm, (sx * 0.075, -0.095, 0.36), (0.06, 0.035, 0.055), sh, segs=10)
    for k in range(7):
        a = (k / 6 - 0.5) * 2.6
        ball(bm, (math.sin(a) * 0.17, -math.cos(a) * 0.12, 0.06), 0.025, sh, 6)
    # the head, face forward and a little down; the eyes; hair streaming back over her shoulders
    ball(bm, (0, 0.03, 0.62), 0.1, sk, 14)
    blob(bm, (0, 0.0, 0.58), (0.035, 0.035, 0.04), sk, segs=8)  # neck
    for sx in (-1, 1):
        ball(bm, (sx * 0.035, 0.03, 0.71), 0.018, eye, 6)
    blob(bm, (0, 0.08, 0.6), (0.115, 0.08, 0.12), hr, segs=12)  # the top of her hair
    for k in range(7):
        a = (k / 6 - 0.5) * 2.2
        x0 = math.sin(a) * 0.08
        tube(bm, bez((x0, 0.09, 0.58), (x0 * 1.8, 0.13, 0.32), (x0 * 2.4 + 0.02 * k, 0.1, 0.05 - 0.05 * (k % 2)), 8), 0.03 - 0.002 * abs(k - 3), hr, 6)
    # the arms, swept back along her sides as she swims, with hands
    for sx in (-1, 1):
        tube(bm, bez((sx * 0.17, 0.02, 0.44), (sx * 0.3, -0.02, 0.3), (sx * 0.28, -0.04, 0.08), 8), 0.035, sk, 6)
        ball(bm, (sx * 0.28, -0.045, 0.05), 0.035, sk, 8)
    ball(bm, (0.12, 0.13, 0.66), 0.03, sh, 6)  # a shell clip in her hair


def mermaid_a(bm, C):
    _mermaid(bm, C, (0.95, 0.76, 0.62), (0.95, 0.3, 0.22), (0.1, 0.62, 0.55), (0.35, 0.9, 0.8), (0.98, 0.6, 0.7))


def mermaid_b(bm, C):
    _mermaid(bm, C, (0.6, 0.42, 0.3), (0.12, 0.08, 0.1), (0.45, 0.22, 0.7), (0.8, 0.5, 1.0), (0.95, 0.85, 0.45))


def mermaid_c(bm, C):
    _mermaid(bm, C, (0.98, 0.84, 0.72), (0.98, 0.85, 0.4), (0.15, 0.45, 0.85), (0.5, 0.8, 1.0), (0.98, 0.95, 0.9))


def mermaid_uv(p, c):
    # tail kick weight from the hips back (UV2.x); a little sway in the hair too
    if c == 1:
        return (clamp((0.5 - p[2]) / 1.4) * 0.35, 0.0)
    return (clamp(-p[2] / 1.4), 0.0)


def deep_uv(tail_from, glow_cls=()):
    return lambda p, c: (clamp((tail_from - p[2]) / 0.5), 1.0 if c in glow_cls else 0.0)


ALL = {
    "whale_humpback": (whale_humpback, whale_uv(15.0)),
    "whale_blue": (whale_blue, whale_uv(25.0)),
    "whale_sperm": (whale_sperm, whale_uv(16.0)),
    "whale_orca": (whale_orca, whale_uv(7.5)),
    "dolphin": (dolphin, whale_uv(2.6)),
    "squid_giant": (squid_giant, squid_uv(12.0)),
    "squid_colossal": (squid_colossal, lambda p, c: (clamp(-p[2] / 9.0), 1.0 if c == 0 else 0.0)),
    "lev_head": (lev_head, lambda p, c: (0.0, 1.0 if c == 2 else 0.0)),
    "lev_seg": (lev_seg, lambda p, c: (0.0, 1.0 if c == 2 else 0.0)),
    "lev_tail": (lev_tail, lambda p, c: (clamp(-p[2] / 14.0), 1.0 if c == 2 else 0.0)),
    "fish_hatchet": (fish_hatchet, deep_uv(-0.1, (2,))),
    "fish_angler": (fish_angler, deep_uv(-0.2, (3,))),
    "fish_gulper": (fish_gulper, lambda p, c: (clamp(-p[2] / 0.9), 1.0 if c == 2 else 0.0)),
    "fish_vampire": (fish_vampire, lambda p, c: (clamp(-p[2] / 0.5), 1.0 if c == 2 else 0.0)),
    "fish_dumbo": (fish_dumbo, lambda p, c: (clamp((abs(p[0]) - 0.2) / 0.3) if c == 1 else clamp(-p[1] / 0.25), 0.0)),
    "fish_seapig": (fish_seapig, lambda p, c: (clamp(0.12 - p[1]) * 4 if c == 0 and p[1] < 0.1 else 0.0, 0.0)),
    "fish_tripod": (fish_tripod, lambda p, c: (0.0, 0.0)),
    "fish_snail": (fish_snail, deep_uv(0.0)),
    "fish_tuna": (fish_tuna, deep_uv(-0.1)),
    "fish_sunfish": (fish_sunfish, lambda p, c: (clamp((abs(p[1]) - 0.3) / 0.5), 0.0)),
    "fish_grouper": (fish_grouper, deep_uv(-0.15)),
    "fish_oarfish": (fish_oarfish, lambda p, c: (clamp((0.45 - p[2]) / 0.6), 1.0 if c == 2 else 0.0)),
    "fish_sixgill": (fish_sixgill, lambda p, c: (clamp((-0.05 - p[2]) / 0.5), 1.0 if c == 2 else 0.0)),
    "fish_rattail": (fish_rattail, lambda p, c: (clamp((0.1 - p[2]) / 0.6), 1.0 if c == 2 else 0.0)),
    "mermaid_a": (mermaid_a, mermaid_uv),
    "mermaid_b": (mermaid_b, mermaid_uv),
    "mermaid_c": (mermaid_c, mermaid_uv),
    "fish_siphon": (fish_siphon, lambda p, c: (clamp((0.45 - p[2]) / 0.9), 1.0 if c in (1, 2) else 0.0)),
}

if __name__ == "__main__":
    names = sys.argv[1:] or list(ALL)
    for nm in names:
        fn, uv = ALL[nm]
        build_v2(nm, fn, uv)
    if PROFILES:
        p = os.path.join(ROOT, "data", "giants.json")
        old = json.load(open(p)) if os.path.exists(p) else {}
        old.update(PROFILES)
        json.dump(old, open(p, "w"), indent=1)
        print("wrote data/giants.json", list(PROFILES))
