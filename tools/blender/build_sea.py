"""Builds the underwater set as models/*.glb (Wind Waker style):

  chest_base, chest_lid   the treasure chest (the lid's origin is its hinge, so it still swings open)
  relic_plinth            the carved stone pedestal under a relic (the glowing relic itself stays the game's)
  wreck                   a sunken ship (broken hull, missing planks, barnacles, kelp, a snapped mast)
  skeleton                the skeleton by some wrecks, with his hat
  lookout_rock            Lookout Rock, a weathered sea stack with a grassy top at 15 m
  clam, anemone           the sea-floor clams and glowing anemone clusters (one surface each: the game
                          colours every instance itself)
  turtle_body, turtle_fin_f, turtle_fin_b   a sea turtle and its front and back flippers (they paddle)
  fish_<kind>             the eleven sea-life kinds (reef, angel, puffer, shark, manta, squid, octo, jelly,
                          shrimp, crab, lantern), same sizes and facing as before (head toward +z), with vertex
                          colours and a wiggle weight in the second UV channel for the game's swimming shaders

Run:  python3 tools/blender/build_sea.py [name ...]      (needs `pip install bpy`)
"""
import math
import os
import random
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import export, merge_bm, obj_from_bm, reset, smooth
from build_gear import Mats, ball, bez, build, disc, lathe, rbox, ring, rot_x, rot_y, rot_z, tube
from build_stages import g2b

TAU = math.tau
random.seed(11)


def clamp(v, a=0.0, b=1.0):
    return max(a, min(b, v))


def scale(sx, sy, sz, then=None):
    def f(p):
        q = (p[0] * sx, p[1] * sy, p[2] * sz)
        return then(q) if then else q
    return f


def cone(bm, base, tip, r, mi, segs=8):
    """a cone from a base point (radius r) to a tip, Godot space"""
    import mathutils
    b0, t0 = mathutils.Vector(base), mathutils.Vector(tip)
    d = (t0 - b0)
    L = d.length
    dn = d.normalized()
    up = mathutils.Vector((0, 1, 0)) if abs(dn.y) < 0.9 else mathutils.Vector((1, 0, 0))
    s1 = dn.cross(up).normalized()
    s2 = dn.cross(s1).normalized()
    pts = [tuple(b0 + (s1 * math.cos(a) + s2 * math.sin(a)) * r) for a in [q / segs * TAU for q in range(segs)]]
    b = bmesh.new()
    vs = [b.verts.new(g2b(*p)) for p in pts]
    tv = b.verts.new(g2b(*t0))
    for q in range(segs):
        b.faces.new((vs[q], vs[(q + 1) % segs], tv))
    b.faces.new(list(reversed(vs)))
    merge_bm(bm, b, mi)


def fan(bm, pts, mi):
    """a flat, slightly thick fin through Godot points (a polygon), given a thickness by doubling"""
    b = bmesh.new()
    vs = [b.verts.new(g2b(*p)) for p in pts]
    b.faces.new(vs)
    merge_bm(bm, b, mi)


# ------------------------------------------------------------------ the treasure chest
def chest_base(bm, M):  # 0.9 x 0.5 x 0.6, origin at the bottom centre
    rbox(bm, (-0.43, 0.0, -0.28), (0.43, 0.5, 0.28), 0.03, M("chest_wood"))
    for y in (0.12, 0.25, 0.38):
        for sz in (-1, 1):
            rbox(bm, (-0.38, y - 0.006, sz * 0.281 - 0.004), (0.38, y + 0.006, sz * 0.281 + 0.004), 0.0, M("chest_dark"))
    for x in (-0.38, 0.38):  # gold bands
        rbox(bm, (x - 0.04, -0.005, -0.31), (x + 0.04, 0.51, 0.31), 0.012, M("gold"))
    for sx in (-1, 1):
        for sz in (-1, 1):  # corner caps
            rbox(bm, (sx * 0.45 - 0.05, -0.005, sz * 0.3 - 0.05), (sx * 0.45 + 0.05, 0.12, sz * 0.3 + 0.05), 0.015, M("gold"))
    rbox(bm, (-0.075, 0.34, 0.29), (0.075, 0.5, 0.32), 0.01, M("gold"))  # the lock plate
    lathe(bm, (0, 0.4, 0.33), disc(0.022, -0.012, 0.012), M("chest_dark"), 10, axis="z")
    for sx in (-1, 1):  # side handles
        tube(bm, [(sx * 0.43, 0.32, -0.1), (sx * 0.5, 0.3, -0.07), (sx * 0.5, 0.3, 0.07), (sx * 0.43, 0.32, 0.1)], 0.015, M("gold"), 6)


def chest_lid(bm, M):  # hinge-local: the old lid was a half-cylinder r .3 centred (0, 0, .3), 0.9 wide
    prof = []
    for k in range(9):
        a = k / 8 * math.pi
        prof.append((math.cos(a) * 0.3, math.sin(a) * 0.3))
    # the barrel top as a lathe around x, cut to the upper half by scaling y of the negative half to 0
    b_pts = [(0.3 * math.cos(k / 16 * math.pi), 0.3 * math.sin(k / 16 * math.pi)) for k in range(17)]
    b = bmesh.new()
    rows = []
    for x in (-0.43, -0.4, 0.4, 0.43):
        rows.append([b.verts.new(g2b(x, pz[1] * (0.95 if abs(x) > 0.41 else 1.0), 0.3 - pz[0] * (0.95 if abs(x) > 0.41 else 1.0))) for pz in b_pts])
    for r in range(3):
        for k in range(16):
            b.faces.new((rows[r][k], rows[r][k + 1], rows[r + 1][k + 1], rows[r + 1][k]))
    b.faces.new(rows[0])
    b.faces.new(list(reversed(rows[-1])))
    merge_bm(bm, b, M("chest_wood"))
    for x in (-0.38, 0.38):
        lathe(bm, (x, 0, 0.3), [(0.0, -0.04), (0.295, -0.04), (0.315, -0.025), (0.315, 0.025), (0.295, 0.04), (0.0, 0.04)], M("gold"), 24, axis="x", xf=lambda p: (p[0], abs(p[1]), p[2]))
    rbox(bm, (-0.07, -0.02, 0.585), (0.07, 0.12, 0.62), 0.01, M("gold"))  # the hasp
    for x in (-0.25, 0.25):  # hinges
        rbox(bm, (x - 0.05, -0.02, -0.015), (x + 0.05, 0.1, 0.02), 0.01, M("gold"))


# ------------------------------------------------------------------ the relic's plinth
def relic_plinth(bm, M):  # the old one: a cone r .55 → .45, 0.35 tall
    lathe(bm, (0, 0, 0), [(0, 0), (0.58, 0), (0.6, 0.04), (0.56, 0.08), (0.48, 0.1), (0.46, 0.28), (0.5, 0.3), (0.52, 0.34), (0.49, 0.37), (0, 0.37)], M("stone"), 8)
    for k in range(8):  # gold inlay runes on each face
        a = (k + 0.5) / 8 * TAU
        rbox(bm, (-0.06, 0.14, 0.455), (0.06, 0.24, 0.47), 0.008, M("gold"), xf=rot_y(a))
    lathe(bm, (0, 0, 0), ring(0.47, 0.06, 0.03, 0.03), M("stone_dark"), 8, closed=True)
    for k in range(5):  # moss
        a = k * 1.3
        ball(bm, (math.cos(a) * 0.5, 0.33, math.sin(a) * 0.5), 0.06 + 0.02 * (k % 2), M("moss"), 8, 0.5)


# ------------------------------------------------------------------ the shipwreck (root-local; the root sits 0.9 m into the sand)
WST = [(-6.5, 1.75, 0.0, 3.0), (-4.5, 1.95, -0.2, 2.8), (0.0, 2.0, -0.3, 2.6), (4.0, 1.85, -0.2, 2.7), (6.5, 1.2, 0.0, 2.9), (8.6, 0.12, 0.5, 3.2)]


def wst(z):
    for i in range(len(WST) - 1):
        a, b = WST[i], WST[i + 1]
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            t = t * t * (3 - 2 * t)
            return [a[k] * (1 - t) + b[k] * t for k in range(4)]
    return list(WST[-1] if z > 0 else WST[0])


def wreck(bm, M):
    N, P = 30, 12
    z0, z1 = WST[0][0], WST[-1][0]
    b = bmesh.new()
    rows = []
    for s in range(N + 1):
        z = z0 + (z1 - z0) * s / N
        _, hw, ky, dy = wst(z)
        row = []
        for q in range(P + 1):
            th = -math.pi / 2 + math.pi * q / P
            row.append(b.verts.new(g2b(hw * math.sin(th), ky + (dy - ky) * (1 - math.cos(th)), z)))
        rows.append(row)
    holes = {(s, q) for s in range(9, 14) for q in range(9, 12)} | {(s, q) for s in range(20, 23) for q in range(1, 3)}
    for s in range(N):
        for q in range(P):
            if (s, q) in holes:
                continue
            b.faces.new((rows[s][q], rows[s][q + 1], rows[s + 1][q + 1], rows[s + 1][q]))
    b.faces.new(list(reversed(rows[0])))
    me = bpy.data.meshes.new("w")
    b.to_mesh(me)
    b.free()
    for p in me.polygons:  # weathered planks, a faded stripe, green slime low down
        y = p.center.z
        p.material_index = M("wreck_slime") if y < 0.5 else (M("wreck_stripe") if 1.5 < y < 1.75 else M("wreck_wood") if int(p.center.y * 1.3) % 2 else M("wreck_wood2"))
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    # the hole's broken plank ends
    for k in range(5):
        z = -6.5 + (z1 - z0) * (9 + k * 1.1) / N
        x = wst(z)[1] * 0.98
        rbox(bm, (x - 0.08, 1.9 + 0.2 * (k % 2), z - 0.12), (x + 0.04, 2.15 + 0.25 * (k % 3), z + 0.12), 0.02, M("wreck_dark"), xf=rot_z(-0.2))
    # the deck: some planks gone
    for i in range(12):
        if i in (3, 4, 7):
            continue
        z = -4.0 + i * 0.95
        h = wst(z)
        w = h[1] * 0.97
        rbox(bm, (-w, 2.5, z - 0.42), (w, 2.62, z + 0.42), 0.03, M("wreck_wood2"), xf=rot_z((random.random() - 0.5) * 0.08))
    # the stern deck and the captain's cabin (its door hanging open)
    rbox(bm, (-1.8, 2.9, -6.6), (1.8, 3.1, -3.4), 0.05, M("wreck_wood"))
    rbox(bm, (-1.3, 3.1, -6.5), (1.3, 4.6, -4.1), 0.1, M("wreck_dark"))
    rbox(bm, (-1.45, 4.5, -6.65), (1.45, 4.7, -3.95), 0.06, M("wreck_wood"))
    rbox(bm, (0.0, 3.15, -0.03), (0.6, 4.05, 0.03), 0.03, M("wreck_rot"), xf=lambda p: (lambda q: (q[0] + 0.32, q[1], q[2] - 4.02))(rot_y(-1.1)(p)))  # the door, swung open
    rbox(bm, (-0.32, 3.15, -4.1), (0.32, 4.05, -4.03), 0.0, M("void"))  # the dark doorway
    # the mast, snapped; the top lies in the sand
    lathe(bm, (0, 0, 0), [(0, 2.4), (0.2, 2.4), (0.17, 6.5), (0.12, 6.9), (0.16, 7.1), (0, 6.6)], M("wreck_dark"), 10, xf=lambda p: (lambda q: (q[0], q[1], q[2] + 0.8))(rot_z(-0.12)(rot_x(0.08)(p))))
    tube(bm, [(-1.8, 5.6, 0.9), (1.4, 5.9, 0.9)], 0.09, M("wreck_dark"), 8)  # a yard
    tube(bm, [(2.4, -0.1, 3.0), (3.2, 0.2, 5.7)], 0.14, M("wreck_dark"), 8)
    # torn sail rags
    fan(bm, [(-1.6, 5.5, 0.95), (0.2, 5.7, 0.98), (0.0, 4.6, 1.0), (-0.7, 4.0, 1.02), (-1.4, 4.6, 0.97)], M("rag"))
    # barnacles and kelp
    for k in range(40):
        z = z0 + 0.5 + random.random() * (z1 - z0 - 1.5)
        y = random.random() * 1.6 - 0.1
        sx = random.choice((-1, 1))
        x = sx * (wst(z)[1] * math.sin(math.acos(1 - clamp((y - wst(z)[2]) / (wst(z)[3] - wst(z)[2])))) + 0.02)
        ball(bm, (x, y, z), 0.05 + random.random() * 0.06, M("barnacle"), 6, 0.6)
    for k in range(9):
        x = random.choice((-1, 1)) * (2.2 + random.random() * 1.0)
        z = -5 + random.random() * 11
        h = 1.6 + random.random() * 2.2
        pts = [(x + 0.25 * math.sin(t * 2.5 + k), 0.6 + t * h, z + 0.2 * math.cos(t * 2 + k)) for t in [i / 6 for i in range(7)]]
        tube(bm, pts, 0.05, M("kelp"), 5)
        for i in range(1, 6):  # leaves
            p = pts[i]
            rbox(bm, (p[0] - 0.02, p[1] - 0.05, p[2] - 0.2), (p[0] + 0.02, p[1] + 0.05, p[2] + 0.2), 0.01, M("kelp"), xf=lambda q, p=p, i=i: (lambda r: (r[0] + p[0], r[1] + p[1], r[2] + p[2]))(rot_x(0.6 * (-1) ** i)((q[0] - p[0], q[1] - p[1], q[2] - p[2]))))
    # a spilled cannon and a barrel on the sand
    tube(bm, [(-3.0, 0.75, -2.0), (-3.3, 0.7, -0.6)], 0.17, M("cannon"), 10)
    lathe(bm, (-2.6, 0.6, 3.6), [(0, -0.35), (0.25, -0.35), (0.3, 0.0), (0.25, 0.35), (0, 0.35)], M("wreck_wood"), 12, axis="x", xf=rot_y(0.4))


# ------------------------------------------------------------------ the skeleton (lying on his back, head toward +z)
def skeleton(bm, M):
    ball(bm, (0, 0.1, 0.85), 0.13, M("bone"), 12, 0.9)
    rbox(bm, (-0.07, -0.01, 0.92), (0.07, 0.07, 1.02), 0.025, M("bone"))  # jaw
    for e in (-1, 1):
        ball(bm, (e * 0.05, 0.13, 0.965), 0.032, M("cannon"), 8)
    ball(bm, (0, 0.08, 0.99), 0.015, M("cannon"), 6)
    tube(bm, [(0, 0.05, -0.12), (0, 0.06, 0.3), (0, 0.07, 0.74)], 0.025, M("bone"), 6)  # spine
    for i in range(5):  # ribs: half-hoops
        z = 0.62 - i * 0.08
        r = 0.14 - i * 0.01
        pts = [(math.cos(a) * r, 0.08 + math.sin(a) * r * 0.7, z) for a in [math.pi * k / 8 for k in range(9)]]
        tube(bm, pts, 0.012, M("bone"), 5)
    ball(bm, (0, 0.05, -0.15), 0.12, M("bone"), 10, 0.45)  # pelvis
    for s in (-1, 1):
        tube(bm, [(s * 0.16, 0.06, 0.66), (s * 0.3, 0.03, 0.42), (s * 0.42, 0.02, 0.15)], 0.022, M("bone"), 5)  # arm
        ball(bm, (s * 0.44, 0.02, 0.1), 0.04, M("bone"), 6, 0.5)
        tube(bm, [(s * 0.1, 0.04, -0.22), (s * 0.15, 0.03, -0.75), (s * 0.19, 0.02, -1.3)], 0.028, M("bone"), 5)  # leg
        rbox(bm, (s * 0.19 - 0.04, 0.0, -1.42), (s * 0.19 + 0.04, 0.05, -1.3), 0.015, M("bone"))
    # his pirate hat, fallen beside him
    lathe(bm, (0.38, 0, 1.12), [(0, 0.0), (0.24, 0.0), (0.25, 0.025), (0.14, 0.04), (0.12, 0.16), (0.08, 0.19), (0, 0.19)], M("cannon"), 16, xf=scale(1, 1, 0.75))
    lathe(bm, (0.38, 0, 1.12), ring(0.123, 0.06, 0.03, 0.008), M("gold"), 16, closed=True, xf=scale(1, 1, 0.75))


# ------------------------------------------------------------------ Lookout Rock (node at the stack's centre, y 0; its top is at 15 m)
def lookout_rock(bm, M):
    prof = []
    for k in range(13):
        y = -6 + 21 * k / 12
        r = 3.9 - 0.6 * k / 12 + 0.25 * math.sin(k * 1.9) + (0.25 if k % 3 == 0 else 0)
        prof.append((r, min(y, 14.9)))
    prof = [(0, -6)] + prof + [(3.2, 15.0), (0, 15.05)]
    lathe(bm, (0, 0, 0), prof, M("stack_rock"), 9, xf=lambda p: (p[0] * (1 + 0.08 * math.sin(p[1] * 0.7)), p[1], p[2] * (1 + 0.08 * math.cos(p[1] * 0.5))))
    for k in range(6):  # strata ledges
        y = -1 + k * 2.6
        lathe(bm, (0, 0, 0), [(3.4 - k * 0.1, y), (3.95 - k * 0.1, y + 0.15), (3.95 - k * 0.1, y + 0.45), (3.4 - k * 0.1, y + 0.55)], M("stack_dark"), 9, closed=True, xf=rot_y(k * 0.5))
    lathe(bm, (0, 0, 0), [(0, 15.0), (3.3, 14.95), (3.45, 14.8), (3.4, 15.05), (3.1, 15.2), (0, 15.25)], M("moss"), 14)
    for k in range(16):  # grass tufts on top
        a = k * 2.4
        r = 0.6 + (k * 0.37) % 2.4
        for t in range(3):
            aa = t * 2.1 + k
            cone(bm, (math.cos(a) * r, 15.15, math.sin(a) * r), (math.cos(a) * r + math.cos(aa) * 0.15, 15.55 + 0.1 * (t % 2), math.sin(a) * r + math.sin(aa) * 0.15), 0.06, M("grass"), 4)
    for k in range(10):  # gull droppings and barnacle spots on the sides
        a = k * 0.63
        y = -1 + k * 1.4
        ball(bm, (math.cos(a) * 3.75, y, math.sin(a) * 3.75), 0.18, M("barnacle"), 6, 0.6)


# ------------------------------------------------------------------ clams and anemones (single surface; colour per instance)
def clam(bm, M):  # bottom shell (a ribbed bowl) and the top shell hinged open at the back
    def shell(up):
        prof = []
        for k in range(8):
            t = k / 7
            prof.append((0.28 * math.sin(t * math.pi / 2), -0.1 * math.cos(t * math.pi / 2) * up))
        return prof
    rib = lambda p: (p[0] * (1 + 0.06 * math.cos(math.atan2(p[2], p[0]) * 12)), p[1], p[2] * 0.8 * (1 + 0.06 * math.cos(math.atan2(p[2], p[0]) * 12)))
    lathe(bm, (0, 0, 0), shell(1), M("part"), 36, xf=rib)
    lathe(bm, (0, 0, 0), shell(-1), M("part"), 36, xf=lambda p: (lambda q: (q[0], q[1] + 0.02, q[2] - 0.2))(rot_x(-0.55)((lambda r: (r[0], r[1], r[2] + 0.2))(rib(p)))))


def anemone(bm, M):  # a little cluster of glowing stalks with bulbs, up to ~0.9 m
    for i in range(6):
        a = i * TAU / 6 + 0.3
        h = 0.55 + 0.25 * math.sin(i * 3.0)
        tilt = 0.25 + 0.1 * (i % 2)
        base = (math.cos(a) * 0.13, 0.0, math.sin(a) * 0.13)
        top = (base[0] + math.cos(a) * tilt * h, h, base[2] + math.sin(a) * tilt * h)
        mid = (base[0] + math.cos(a) * tilt * h * 0.3, h * 0.5, base[2] + math.sin(a) * tilt * h * 0.3)
        tube(bm, bez(base, mid, top, 5), 0.035, M("part"), 6)
        ball(bm, top, 0.09, M("part"), 10)
    ball(bm, (0, 0.0, 0), 0.17, M("part"), 10, 0.5)


# ------------------------------------------------------------------ the sea turtle
def turtle_body(bm, M):
    # the shell: a domed oval with raised scutes; the belly; the head on its neck
    lathe(bm, (0, 0.05, 0), [(0, -0.12), (0.42, -0.1), (0.5, -0.02), (0.5, 0.02), (0.45, 0.12), (0.33, 0.22), (0.18, 0.27), (0, 0.29)], M("shell"), 22, xf=scale(1, 1, 1.25))
    lathe(bm, (0, 0.05, 0), ring(0.49, 0.0, 0.05, 0.03), M("shell_rim"), 22, closed=True, xf=scale(1, 1, 1.25))
    for k in range(6):
        x = (k % 2 - 0.5) * 0.36
        z = -0.32 + (k // 2) * 0.32
        lathe(bm, (x, 0.2 + 0.07 * (1 - abs(z) * 2), z), [(0, 0.0), (0.13, 0.0), (0.12, 0.03), (0.08, 0.05), (0, 0.055)], M("scute"), 6, xf=lambda p: rot_x(-z * 0.6)((p[0] * 1.1, p[1], p[2])))
    lathe(bm, (0, 0.06, 0), [(0, -0.11), (0.4, -0.08), (0.44, -0.02), (0, -0.04)], M("belly"), 22, xf=scale(1, 1, 1.15))
    ball(bm, (0, 0.06, 0.6), 0.1, M("skin"), 10, 0.8)  # neck
    lathe(bm, (0, 0.06, 0.78), [(0, -0.12), (0.09, -0.11), (0.14, -0.02), (0.12, 0.06), (0.06, 0.13), (0, 0.14)], M("skin"), 14, axis="z", xf=scale(1, 0.75, 1))
    for s in (-1, 1):
        ball(bm, (s * 0.1, 0.11, 0.84), 0.035, M("eye"), 8)
        ball(bm, (s * 0.1 + s * 0.012, 0.12, 0.865), 0.011, M("coping"), 6)
    for k in range(5):  # skin spots on the head
        ball(bm, (math.cos(k * 1.4) * 0.08, 0.13, 0.7 + k * 0.03), 0.025, M("skin_dark"), 6, 0.4)
    cone(bm, (0, 0.06, -0.55), (0, 0.04, -0.75), 0.06, M("skin"), 8)  # tail


def flipper(bm, M, front):
    L = 0.6 if front else 0.36
    W = 0.24 if front else 0.18
    pts = [(0.0, 0, 0.06), (L * 0.35, 0, W * 0.55), (L * 0.8, 0, W * 0.25), (L, 0, -0.02), (L * 0.75, 0, -W * 0.2), (L * 0.3, 0, -W * 0.3), (0.0, 0, -0.06)]
    b = bmesh.new()
    top = [b.verts.new(g2b(p[0], 0.03 * (1 - p[0] / L), p[2])) for p in pts]
    bot = [b.verts.new(g2b(p[0], -0.03 * (1 - p[0] / L), p[2])) for p in pts]
    b.faces.new(top)
    b.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        b.faces.new((top[i], top[(i + 1) % n], bot[(i + 1) % n], bot[i]))
    merge_bm(bm, b, M("skin"))
    for k in range(3):
        ball(bm, (L * (0.3 + 0.2 * k), 0.025, 0.0), 0.035, M("skin_dark"), 6, 0.3)


# ------------------------------------------------------------------ sea life with vertex colours and wiggle weights
def build_vc(name, fn, aw):
    """fn(bm, C) builds with C(rgb) colour classes (linear colours, like the export); aw(p, cls) gives
    each vertex's wiggle weight (Godot space). One material; colour and wiggle ride on the vertices."""
    reset()
    bm = bmesh.new()
    cols = []

    def C(rgb):
        cols.append(rgb)
        return len(cols) - 1
    fn(bm, C)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap")
    awl = me.uv_layers.new(name="aw")
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in me.polygons:
        c = cols[p.material_index]
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            g = (v.x, v.z, -v.y)
            ca.data[li].color = (c[0], c[1], c[2], 1.0)
            awl.data[li].uv = (aw(g, p.material_index), 0.0)
        p.material_index = 0
    me.color_attributes.active_color = ca
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(bpy.data.materials.new("fish"))
    smooth(ob, 50)
    export(ob, name + ".glb")


BLACK = (0.0, 0.0, 0.0)
WHITE = (1.0, 1.0, 1.0)


def eyes(bm, C, x, y, z, r, col=BLACK):
    e = C(col)
    hi = C((0.9, 0.9, 0.9))
    for s in (-1, 1):
        ball(bm, (s * x, y, z), r, e, 10)
        ball(bm, (s * (x + r * 0.55), y + r * 0.35, z + r * 0.45), r * 0.3, hi, 6)


def fish_shape(bm, mi, z0, z1, hw, hh, segs=16, nose=0.35, belly=0.0):
    """a fish body along z (tail z0 → nose z1): an egg profile, flattened to half-width hw, half-height hh"""
    prof = []
    n = 12
    for k in range(n + 1):
        t = k / n
        z = z0 + (z1 - z0) * t
        r = math.sin(math.pi * (t ** (1 - nose * 0.5))) ** 0.8
        prof.append((max(r, 0.0) * 1.0, z))
    prof[0] = (0.0, z0)
    prof[-1] = (0.0, z1)
    lathe(bm, (0, 0, 0), prof, mi, segs, axis="z", xf=lambda p: (p[0] * hw, p[1] * hh + (belly * max(0, -p[1]) if p[1] < 0 else 0), p[2]))


def fin(bm, mi, pts, th=0.012):
    """a thin fin (a polygon given a little thickness on x)"""
    b = bmesh.new()
    a = [b.verts.new(g2b(p[0] + th, p[1], p[2])) for p in pts]
    c = [b.verts.new(g2b(p[0] - th, p[1], p[2])) for p in pts]
    b.faces.new(a)
    b.faces.new(list(reversed(c)))
    n = len(pts)
    for i in range(n):
        b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
    merge_bm(bm, b, mi)


def hfin(bm, mi, pts, th=0.012):
    """a horizontal fin (thickness on y)"""
    b = bmesh.new()
    a = [b.verts.new(g2b(p[0], p[1] + th, p[2])) for p in pts]
    c = [b.verts.new(g2b(p[0], p[1] - th, p[2])) for p in pts]
    b.faces.new(a)
    b.faces.new(list(reversed(c)))
    n = len(pts)
    for i in range(n):
        b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
    merge_bm(bm, b, mi)


def tail_aw(z_front, z_tail, top=1.0):
    return lambda p, c: clamp((z_front - p[2]) / (z_front - z_tail)) * top


def fish_reef(bm, C, lure=False):  # bounds about x ±.11, y -.14..19, z -.44..38; tinted per fish (white body)
    body = C(WHITE)
    fins = C((0.82, 0.82, 0.86))
    fish_shape(bm, body, -0.26, 0.38, 0.09, 0.15, 18)
    fin(bm, fins, [(0, 0.0, -0.22), (0, 0.15, -0.44), (0, 0.02, -0.36), (0, -0.13, -0.44)])  # tail
    fin(bm, fins, [(0, 0.12, 0.12), (0, 0.19, -0.02), (0, 0.16, -0.16), (0, 0.1, -0.12)])  # dorsal
    fin(bm, fins, [(0, -0.1, 0.0), (0, -0.14, -0.1), (0, -0.09, -0.14)])  # anal
    for s in (-1, 1):
        fin(bm, fins, [(s * 0.085, -0.02, 0.12), (s * 0.12, -0.06, 0.02), (s * 0.09, -0.04, 0.0)], 0.006)
    stripe = C((0.55, 0.55, 0.6))
    lathe(bm, (0, 0, 0.05), [(0.995, -0.025), (1.03, -0.015), (1.03, 0.015), (0.995, 0.025)], stripe, 18, axis="z", closed=True, xf=lambda p: (p[0] * 0.09 * 0.98, p[1] * 0.15 * 0.98, p[2] + 0.05))
    eyes(bm, C, 0.06, 0.04, 0.24, 0.03)
    if lure:  # a little lure on a stalk (lanternfish)
        tube(bm, bez((0, 0.12, 0.22), (0, 0.3, 0.32), (0, 0.24, 0.46), 6), 0.008, fins, 4)
        ball(bm, (0, 0.24, 0.47), 0.035, C(WHITE), 8)
        for k in range(5):  # photophores along the belly
            ball(bm, (0.07, -0.06, 0.2 - k * 0.09), 0.012, C(WHITE), 5)
            ball(bm, (-0.07, -0.06, 0.2 - k * 0.09), 0.012, C(WHITE), 5)


def fish_angel(bm, C):  # a tall disc, orange with blue stripes, trailing fins (y ±.64, z -.49..30)
    o = C((1.0, 0.65, 0.03))
    bl = C((0.02, 0.13, 1.0))
    lathe(bm, (0, 0, -0.02), [(0, -0.3), (0.3, -0.28), (0.42, -0.12), (0.44, 0.05), (0.38, 0.2), (0.2, 0.3), (0, 0.32)], o, 22, axis="z", xf=lambda p: (p[0] * 0.23, p[1], p[2]))
    for z in (0.12, -0.08):
        lathe(bm, (0, 0, z), [(0.0, -0.025), (0.44, -0.025), (0.44, 0.025), (0.0, 0.025)], bl, 22, axis="z", xf=lambda p: (p[0] * 0.24, p[1], p[2]))
    fin(bm, o, [(0, 0.3, 0.05), (0, 0.64, -0.38), (0, 0.5, -0.36), (0, 0.2, -0.22)])
    fin(bm, o, [(0, -0.3, 0.05), (0, -0.64, -0.38), (0, -0.5, -0.36), (0, -0.2, -0.22)])
    fin(bm, bl, [(0, 0.0, -0.3), (0, 0.16, -0.49), (0, -0.16, -0.49)])
    eyes(bm, C, 0.06, 0.1, 0.18, 0.035)


def fish_puffer(bm, C):  # a ball with spikes, spots and little fins (r ~.28; z -.38..29)
    y = C((0.89, 0.79, 0.46))
    sp = C((0.89, 0.65, 0.15))
    be = C((0.94, 0.89, 0.75))
    br = C((0.33, 0.17, 0.02))
    lathe(bm, (0, 0, 0), [(0.27 * math.sin(t / 10 * math.pi), -0.27 * math.cos(t / 10 * math.pi)) for t in range(11)], y, 18, axis="z", xf=lambda p: (p[0], p[1] * 0.95, p[2]))
    lathe(bm, (0, -0.02, 0), [(0.0, -0.18), (0.2, -0.1), (0.22, 0.05), (0.15, 0.18), (0.0, 0.2)], be, 14, axis="z", xf=lambda p: (p[0] * 1.05, min(p[1], -0.12) - 0.05, p[2]))
    for k in range(26):
        a = k * 2.4
        e = math.acos(1 - 2 * (k + 0.5) / 26)
        n = (math.sin(e) * math.cos(a), math.cos(e), math.sin(e) * math.sin(a))
        b0 = tuple(c * 0.25 for c in n)
        cone(bm, b0, tuple(c * 0.33 for c in n), 0.025, y, 5)
    for k in range(9):
        a = k * 1.9
        ball(bm, (math.cos(a) * 0.2, 0.15 + 0.05 * math.sin(k), math.sin(a) * 0.15), 0.035, sp, 6, 0.4)
    fin(bm, br, [(0, 0.0, -0.24), (0, 0.1, -0.38), (0, -0.1, -0.38)])
    for s in (-1, 1):
        fin(bm, br, [(s * 0.25, 0.0, 0.05), (s * 0.29, 0.05, -0.04), (s * 0.29, -0.05, -0.04)], 0.006)
    eyes(bm, C, 0.13, 0.1, 0.2, 0.045)
    lathe(bm, (0, -0.02, 0.27), [(0.0, -0.01), (0.04, -0.01), (0.05, 0.02), (0.0, 0.03)], br, 10, axis="z")


def fish_shark(bm, C):  # blue-grey back, pale belly, dark fin tips (z -1.75..1.08 after the old tail fix)
    top = C((0.15, 0.22, 0.3))
    bel = C((0.79, 0.79, 0.75))
    dk = C((0.05, 0.07, 0.1))
    prof = []
    for k in range(17):
        t = k / 16
        z = -1.3 + 2.38 * t
        r = math.sin(math.pi * t ** 0.75) ** 0.7
        prof.append((r, z))
    prof[0] = (0.0, -1.3)
    prof[-1] = (0.0, 1.08)
    lathe(bm, (0, 0, 0), prof, top, 20, axis="z", xf=lambda p: (p[0] * 0.33, p[1] * 0.36 - 0.03, p[2]))
    lathe(bm, (0, 0, 0), [(0.0, -1.0), (0.6, -0.8), (0.95, -0.3), (1.0, 0.3), (0.8, 0.75), (0.0, 1.0)], bel, 18, axis="z", xf=lambda p: (p[0] * 0.3, min(p[1] * 0.3, -0.1) - 0.08, p[2]))
    fin(bm, top, [(0, 0.3, 0.15), (0, 0.67, -0.25), (0, 0.6, -0.33), (0, 0.3, -0.38)], 0.03)  # dorsal
    fin(bm, dk, [(0, 0.62, -0.26), (0, 0.67, -0.25), (0, 0.6, -0.33)], 0.032)
    fin(bm, top, [(0, 0.0, -1.2), (0, 0.55, -1.75), (0, 0.45, -1.72), (0, 0.05, -1.45), (0, -0.35, -1.65), (0, -0.4, -1.58), (0, -0.05, -1.25)], 0.025)  # tail
    fin(bm, top, [(0, 0.2, -0.9), (0, 0.32, -1.05), (0, 0.2, -1.05)], 0.02)
    for s in (-1, 1):
        hfin(bm, top, [(s * 0.25, -0.15, 0.3), (s * 0.65, -0.35, -0.15), (s * 0.6, -0.33, -0.25), (s * 0.25, -0.15, 0.0)], 0.02)
        for g in range(4):
            rbox(bm, (-0.006, -0.1, -0.025), (0.006, 0.05, 0.025), 0.004, dk, xf=lambda p, s=s, g=g: (p[0] + s * 0.29, p[1] + 0.02, p[2] + 0.45 - g * 0.07))
    eyes(bm, C, 0.2, 0.1, 0.72, 0.04)
    lathe(bm, (0, -0.15, 0.78), [(0, -0.05), (0.15, -0.04), (0.16, 0.0), (0.0, 0.0)], dk, 14, axis="y", xf=scale(1.0, 1.0, 0.5))  # mouth


def fish_manta(bm, C):  # wide wings, dark back, pale belly, cephalic fins, a whip tail
    top = C((0.02, 0.03, 0.05))
    bel = C((0.83, 0.83, 0.79))
    b = bmesh.new()
    outline = [(0, 0.85), (0.35, 0.7), (1.1, 0.15), (1.7, -0.35), (1.2, -0.45), (0.5, -0.85), (0.15, -1.0), (0, -1.0)]
    full = outline + [(-x, z) for x, z in reversed(outline[1:-1])]
    n = len(full)
    up = [b.verts.new(g2b(x, 0.12 * (1 - min(1, abs(x) / 1.7)) ** 1.2 + 0.01, z)) for x, z in full]
    dn = [b.verts.new(g2b(x, -0.08 * (1 - min(1, abs(x) / 1.7)) ** 1.2 - 0.01, z)) for x, z in full]
    cu = b.verts.new(g2b(0, 0.12, -0.05))
    cd = b.verts.new(g2b(0, -0.1, -0.05))
    for i in range(n):
        b.faces.new((up[i], up[(i + 1) % n], cu))
        b.faces.new((dn[(i + 1) % n], dn[i], cd))
        b.faces.new((up[(i + 1) % n], up[i], dn[i], dn[(i + 1) % n]))
    me = bpy.data.meshes.new("m")
    b.to_mesh(me)
    b.free()
    for p in me.polygons:
        p.material_index = top if p.center.z > 0 else bel
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    for s in (-1, 1):  # cephalic fins (the curled horns)
        tube(bm, bez((s * 0.25, 0.0, 0.75), (s * 0.35, 0.0, 0.98), (s * 0.2, -0.02, 0.93), 5), 0.035, top, 6)
    tube(bm, [(0, 0.02, -0.9), (0, 0.03, -1.4), (0, 0.04, -2.0)], 0.02, top, 5)
    eyes(bm, C, 0.33, 0.06, 0.7, 0.03)
    for g in range(5):  # gill slits underneath
        rbox(bm, (-0.03, -0.1, -0.006), (0.03, -0.085, 0.006), 0.002, top, xf=lambda p, g=g: (p[0] + 0.22, p[1], p[2] + 0.35 - g * 0.06))
        rbox(bm, (-0.03, -0.1, -0.006), (0.03, -0.085, 0.006), 0.002, top, xf=lambda p, g=g: (p[0] - 0.22, p[1], p[2] + 0.35 - g * 0.06))


def fish_squid(bm, C):  # a red mantle (front, +z) with fins; eight arms trailing back (to -1.5)
    r = C((0.89, 0.17, 0.15))
    rd = C((0.65, 0.09, 0.08))
    lathe(bm, (0, 0, 0), [(0.0, -0.15), (0.16, -0.12), (0.18, 0.1), (0.15, 0.4), (0.08, 0.62), (0.0, 0.7)], r, 18, axis="z")
    for s in (-1, 1):
        hfin(bm, r, [(s * 0.08, 0, 0.66), (s * 0.3, 0, 0.42), (s * 0.15, 0, 0.3)], 0.01)
    lathe(bm, (0, 0, 0), [(0.0, -0.32), (0.13, -0.3), (0.15, -0.2), (0.14, -0.12), (0.0, -0.1)], r, 16, axis="z")  # head
    eyes(bm, C, 0.13, 0.03, -0.22, 0.045)
    for k in range(8):
        a = k / 8 * TAU
        L = 1.5 if k in (2, 6) else 1.15
        pts = [(math.cos(a) * 0.07 * (1 - t * 0.3) + 0.03 * math.sin(t * 6 + k), math.sin(a) * 0.07 * (1 - t * 0.3), -0.3 - t * (L - 0.3)) for t in [i / 7 for i in range(8)]]
        tube(bm, pts, 0.022, r, 5)
    for k in range(6):
        ball(bm, (math.cos(k) * 0.13, math.sin(k) * 0.12, 0.1 + k * 0.08), 0.02, rd, 5, 0.5)


def fish_octo(bm, C):  # a domed head on eight curling arms spread on the floor (r ~.87; up to .73)
    r = C((0.83, 0.12, 0.03))
    y = C((0.89, 0.79, 0.22))
    lathe(bm, (0, 0, -0.05), [(0.0, 0.18), (0.22, 0.2), (0.3, 0.35), (0.28, 0.55), (0.18, 0.7), (0.0, 0.73)], r, 18, xf=scale(1, 1, 1.15))
    lathe(bm, (0, 0, 0), [(0.0, 0.02), (0.25, 0.05), (0.27, 0.15), (0.2, 0.25), (0.0, 0.26)], r, 18)
    eyes(bm, C, 0.13, 0.3, 0.2, 0.05, (0.89, 0.79, 0.22))
    for k in range(8):
        a = k / 8 * TAU + 0.2
        pts = []
        for i in range(9):
            t = i / 8
            rr = 0.2 + 0.62 * t
            aa = a + 0.5 * t * t
            pts.append((math.cos(aa) * rr, 0.06 + 0.04 * math.sin(t * 3) + (0.06 if t > 0.85 else 0) * (t - 0.85) * 10, math.sin(aa) * rr))
        tube(bm, pts, 0.05, r, 6)
        for i in range(2, 8, 2):
            p = pts[i]
            ball(bm, (p[0], p[1] - 0.035, p[2]), 0.02, y, 5, 0.5)


def fish_jelly(bm, C):  # a bell (y 0..0.3) with a frilly rim; oral arms and tentacles to -0.9
    pk = C((1.0, 0.27, 0.7))
    lt = C((1.0, 0.7, 0.89))
    md = C((1.0, 0.33, 0.79))
    lathe(bm, (0, 0, 0), [(0.33, -0.02), (0.35, 0.05), (0.32, 0.15), (0.22, 0.26), (0.0, 0.3)], pk, 24)
    lathe(bm, (0, 0, 0), [(0.0, 0.18), (0.18, 0.15), (0.29, 0.02)], lt, 24)  # inside of the bell
    for k in range(12):
        a = k / 12 * TAU
        ball(bm, (math.cos(a) * 0.33, -0.02, math.sin(a) * 0.33), 0.04, lt, 6, 0.6)
    for k in range(4):  # oral arms
        a = k / 4 * TAU + 0.4
        pts = [(math.cos(a) * 0.06 + 0.04 * math.sin(t * 7 + k), -0.02 - 0.6 * t, math.sin(a) * 0.06 + 0.04 * math.cos(t * 6 + k)) for t in [i / 6 for i in range(7)]]
        tube(bm, pts, 0.04 * 1.0, md, 6)
    for k in range(10):  # thin tentacles
        a = k / 10 * TAU
        pts = [(math.cos(a) * 0.28 + 0.03 * math.sin(t * 8 + k), -0.04 - 0.86 * t, math.sin(a) * 0.28) for t in [i / 6 for i in range(7)]]
        tube(bm, pts, 0.008, lt, 4)
    for k in range(4):  # the four gonad rings seen through the bell
        a = k / 4 * TAU
        ball(bm, (math.cos(a) * 0.11, 0.19, math.sin(a) * 0.11), 0.045, md, 8, 0.5)


def fish_shrimp(bm, C):  # a curled segmented body, fan tail at -z, legs, long antennae to +0.9
    r = C((1.0, 0.27, 0.17))
    lt = C((1.0, 0.46, 0.33))
    segs = 7
    for i in range(segs):
        t = i / (segs - 1)
        z = 0.22 - t * 0.6
        y = 0.04 - 0.1 * t * t
        rr = 0.085 * (1 - t * 0.55)
        lathe(bm, (0, y, z), [(0.0, -0.05), (rr, -0.045), (rr * 1.05, 0.0), (rr, 0.045), (0.0, 0.05)], r if i % 2 else lt, 12, axis="z", xf=scale(0.9, 1.0, 1.0))
    lathe(bm, (0, 0.04, 0.3), [(0.0, -0.1), (0.09, -0.08), (0.095, 0.02), (0.06, 0.1), (0.0, 0.14)], r, 12, axis="z", xf=scale(0.9, 1.0, 1.0))
    fin(bm, lt, [(0, -0.06, -0.38), (0, 0.04, -0.46), (0, -0.14, -0.46)], 0.012)
    for s in (-1, 1):
        hfin(bm, lt, [(0, -0.07, -0.38), (s * 0.08, -0.08, -0.46), (s * 0.03, -0.08, -0.46)], 0.006)
        tube(bm, bez((s * 0.03, 0.08, 0.4), (s * 0.2, 0.2, 0.6), (s * 0.12, 0.1, 0.9), 6), 0.006, r, 4)
        for k in range(4):
            tube(bm, [(s * 0.05, -0.05, 0.18 - k * 0.08), (s * 0.1, -0.14, 0.2 - k * 0.08)], 0.008, lt, 4)
    eyes(bm, C, 0.06, 0.1, 0.36, 0.025)


def fish_crab(bm, C):  # a wide red shell, claws forward (+z), six legs, eyes on stalks
    r = C((0.75, 0.07, 0.02))
    un = C((0.89, 0.53, 0.33))
    lathe(bm, (0, 0.12, 0.05), [(0.0, 0.0), (0.27, 0.0), (0.3, 0.05), (0.25, 0.12), (0.12, 0.17), (0.0, 0.18)], r, 18, xf=scale(1, 1, 0.75))
    lathe(bm, (0, 0.12, 0.05), [(0.0, 0.0), (0.27, 0.0), (0.24, -0.05), (0.0, -0.06)], un, 18, xf=scale(1, 1, 0.75))
    for s in (-1, 1):
        for k in range(3):  # legs
            z = -0.08 + k * 0.1
            tube(bm, [(s * 0.22, 0.12, z), (s * 0.36, 0.2, z - 0.03), (s * 0.47, 0.0, z - 0.08)], 0.022, r, 5)
        tube(bm, [(s * 0.18, 0.13, 0.2), (s * 0.28, 0.18, 0.32), (s * 0.22, 0.17, 0.4)], 0.03, r, 6)  # claw arm
        lathe(bm, (s * 0.2, 0.17, 0.42), [(0.0, -0.06), (0.07, -0.04), (0.08, 0.02), (0.0, 0.07)], r, 10, axis="z", xf=scale(0.8, 1.0, 1.0))
        cone(bm, (s * 0.17, 0.2, 0.46), (s * 0.14, 0.2, 0.48 + 0.02), 0.025, r, 5)
        cone(bm, (s * 0.22, 0.14, 0.46), (s * 0.18, 0.13, 0.48), 0.02, un, 5)
        tube(bm, [(s * 0.06, 0.25, 0.18), (s * 0.08, 0.32, 0.2)], 0.012, r, 4)
        ball(bm, (s * 0.08, 0.33, 0.21), 0.03, C(BLACK), 8)


def aw_reef(p, c):
    return clamp((0.05 - p[2]) / 0.49) * 1.08


AWS = {
    "reef": aw_reef,
    "lantern": aw_reef,
    "angel": lambda p, c: clamp((0.0 - p[2]) / 0.49) * 0.4,
    "puffer": lambda p, c: clamp((-0.15 - p[2]) / 0.23) * 0.6,
    "shark": lambda p, c: clamp((0.2 - p[2]) / 1.95) * 1.1,
    "manta": lambda p, c: clamp(abs(p[0]) / 0.6) if abs(p[0]) > 0.1 else (clamp(-(p[2] + 0.9) / 1.1) if p[2] < -0.9 else 0.0),
    "squid": lambda p, c: clamp((-0.3 - p[2]) / 1.2),
    "octo": lambda p, c: clamp((math.hypot(p[0], p[2]) - 0.22) / 0.65) if p[1] < 0.2 else 0.0,
    "jelly": lambda p, c: clamp(-p[1] / 0.9),
    "shrimp": lambda p, c: clamp((0.1 - p[2]) / 0.56),
    "crab": lambda p, c: clamp((abs(p[0]) - 0.22) / 0.25),
}
FISH = {"reef": fish_reef, "lantern": lambda bm, C: fish_reef(bm, C, True), "angel": fish_angel, "puffer": fish_puffer, "shark": fish_shark,
        "manta": fish_manta, "squid": fish_squid, "octo": fish_octo, "jelly": fish_jelly, "shrimp": fish_shrimp, "crab": fish_crab}

ALL = {"chest_base": chest_base, "chest_lid": chest_lid, "relic_plinth": relic_plinth, "wreck": wreck, "skeleton": skeleton,
       "lookout_rock": lookout_rock, "clam": clam, "anemone": anemone, "turtle_body": turtle_body,
       "turtle_fin_f": lambda bm, M: flipper(bm, M, True), "turtle_fin_b": lambda bm, M: flipper(bm, M, False)}

if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(ALL) + ["fish_" + k for k in FISH]):
        if nm.startswith("fish_"):
            k = nm[5:]
            build_vc(nm, FISH[k], AWS[k])
        else:
            build(nm, ALL[nm])
