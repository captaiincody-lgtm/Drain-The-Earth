"""Builds the depot's 15 stages (Water Bottle → Every Ocean on Earth) in Wind Waker style, as models/stage_N.glb.

Run:  python3 tools/blender/build_stages.py          (needs `pip install bpy`)

Dimensions come straight from data/scene.json (each stage's old meshes), so the new models enclose the
water that rises inside them, and line up with the stage's colliders, dump and pour points. Where you
watch the water rise (the bottle, the silos' bodies, the tank's window) the model uses a "glass" slot.
The rising water itself is still the stage's own mesh (key ST.wm); the game keeps it.

Godot (x, y, z) = Blender (x, -z, y): every position read from the scene goes through g2b().
Some stages keep a few old pieces (the Olympic pool's loungers, umbrellas and lifeguard chair; the
chutes). scripts/depot.gd decides which old meshes to hide (STAGE_KEEP there).
"""
import base64
import json
import math
import os
import random
import struct
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import (OUT, bamboo, cone, export, merge_bm, obj_from_bm, place, reset, smooth)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
D = json.load(open(os.path.join(ROOT, "data", "scene.json")))
random.seed(11)


def g2b(x, y, z):
    return Vector((x, -z, y))


def gbounds(gi):
    """the old mesh's bounding box, Godot space: (min, max)"""
    raw = base64.b64decode(D["geos"][gi]["pos"])
    f = struct.unpack("<%df" % (len(raw) // 4), raw)
    xs, ys, zs = f[0::3], f[1::3], f[2::3]
    return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))


def kids(i):
    """the stage's top-level children (the root group's)"""
    return D["stages"][i]["node"]["ch"]


def box(bm, mn, mx, mi, bev=0.0):
    """a box between two Godot-space corners"""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    c = (Vector(mn) + Vector(mx)) / 2
    s = Vector(mx) - Vector(mn)
    place(b, Matrix.Translation(g2b(*c)) @ Matrix.Diagonal((s.x, s.z, s.y, 1)))
    if bev > 0:
        bmesh.ops.bevel(b, geom=b.edges[:] + b.verts[:], offset=min(bev, min(s) * 0.45), segments=2, affect="EDGES")
    merge_bm(bm, b, mi)


def cyl(bm, x, y0, z, r_bot, r_top, h, mi, segs=24, cap=True, bev=0.0):
    """a cylinder/cone standing on (x, y0, z), Godot space"""
    b = cone(r_bot, r_top, h, segs, cap)
    place(b, Matrix.Translation(g2b(x, y0 + h / 2, z)))
    if bev > 0 and cap: # round off the rim edges
        rim = [e for e in b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6]
        if rim: bmesh.ops.bevel(b, geom=rim, offset=bev, segments=2, affect="EDGES")
    merge_bm(bm, b, mi)


def tube_ring(bm, x, y, z, r, thick, h, mi, segs=32):
    """a band round a cylinder: a short, thick, rounded ring"""
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=False, segments=segs, radius1=r + thick, radius2=r + thick, depth=h)
    outer = b.verts[:]
    bmesh.ops.create_cone(b, cap_ends=False, segments=segs, radius1=r, radius2=r, depth=h)
    # (two open walls; good enough for a chunky painted band, closed by the body inside it)
    place(b, Matrix.Translation(g2b(x, y + h / 2, z)))
    merge_bm(bm, b, mi)


def sphere(bm, x, y, z, r, mi, segs=8):
    b = bmesh.new()
    bmesh.ops.create_uvsphere(b, u_segments=segs, v_segments=max(4, segs // 2 + 1), radius=r)
    place(b, Matrix.Translation(g2b(x, y, z)))
    merge_bm(bm, b, mi)


def finish(bm, i, mats, angle=40):
    ob = obj_from_bm(bm, "stage_%d" % i, mats)
    smooth(ob, angle)
    export(ob, "stage_%d.glb" % i)


# ------------------------------------------------------------------ 0: Water Bottle on a crate
def stage0():
    M = ["crate", "crate_dark", "glass", "cap", "label"]
    bm = bmesh.new()
    # a chunky crate: dark frame posts and lighter slats
    box(bm, (-0.45, 0, -0.45), (0.45, 0.6, 0.45), 0, 0.03)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(bm, (sx * 0.45 - 0.06, -0.01, sz * 0.45 - 0.06), (sx * 0.45 + 0.06, 0.62, sz * 0.45 + 0.06), 1, 0.02)
    for y in (0.15, 0.45):
        for sz in (-1, 1):
            box(bm, (-0.47, y - 0.03, sz * 0.47 - 0.015), (0.47, y + 0.03, sz * 0.47 + 0.015), 1)
    box(bm, (-0.48, 0.6, -0.48), (0.48, 0.66, 0.48), 1, 0.02)
    # the bottle (glass so the water shows), a fat round-shouldered one, and its blue cap and label
    cyl(bm, 0, 0.66, 0, 0.105, 0.105, 0.25, 2, 20)
    cyl(bm, 0, 0.91, 0, 0.105, 0.05, 0.08, 2, 20, cap=False)
    cyl(bm, 0, 0.99, 0, 0.045, 0.045, 0.02, 2, 16, cap=False)
    cyl(bm, 0, 1.0, 0, 0.05, 0.05, 0.05, 3, 16)
    tube_ring(bm, 0, 0.72, 0, 0.106, 0.004, 0.09, 4, 20)
    finish(bm, 0, M)


# ------------------------------------------------------------------ 1: Bucket
def stage1():
    M = ["pail", "pail_band", "wire"]
    bm = bmesh.new()
    (mn, mx) = gbounds(239)
    h = mx[1]
    cyl(bm, 0, 0.0, 0, 0.26, 0.34, h, 0, 24, cap=False)
    cyl(bm, 0, 0.0, 0, 0.26, 0.26, 0.02, 0, 24)
    for y in (0.06, h * 0.55, h - 0.03):
        r = 0.26 + 0.08 * y / h
        tube_ring(bm, 0, y, 0, r, 0.018, 0.04, 1)
    # the wire handle: an arc over the top, with its ears
    b = bmesh.new()
    pts = [Vector((math.cos(a) * 0.345, 0, h + math.sin(a) * 0.3)) for a in [k / 16 * math.pi for k in range(17)]]
    vs = []
    for p in pts:
        for q in range(6):
            a = q / 6 * math.tau
            vs.append(b.verts.new(p + Vector((0, math.cos(a) * 0.012, math.sin(a) * 0.012))))
    for k in range(len(pts) - 1):
        for q in range(6):
            b.faces.new((vs[k * 6 + q], vs[k * 6 + (q + 1) % 6], vs[(k + 1) * 6 + (q + 1) % 6], vs[(k + 1) * 6 + q]))
    merge_bm(bm, b, 2)
    for sx in (-1, 1):
        sphere(bm, sx * 0.34, h - 0.05, 0, 0.03, 2)
    finish(bm, 1, M)


# ------------------------------------------------------------------ 2: Bathtub (claw-foot)
def stage2():
    M = ["enamel", "enamel_in", "gold"]
    bm = bmesh.new()
    y0, H = 0.22, 0.62
    # a rounded tub: outer shell with a rolled rim, open top (the water box sits inside)
    b = bmesh.new()
    segs = 28
    def ring(rx, rz, y, rnd):
        out = []
        for k in range(segs):
            a = k / segs * math.tau
            c, s = math.cos(a), math.sin(a)
            # a superellipse: boxy enough to hold the water box, round enough to look like a tub
            ex = 2.0 / 3.5
            x = math.copysign(abs(c) ** ex, c) * rx
            z = math.copysign(abs(s) ** ex, s) * rz
            out.append(b.verts.new(g2b(x, y, z)))
        return out
    rings = [ring(0.82, 0.4, y0 + 0.02, 1), ring(0.86, 0.43, y0 + 0.25, 1), ring(0.88, 0.45, y0 + H - 0.04, 1), ring(0.9, 0.47, y0 + H, 1),
             ring(0.84, 0.41, y0 + H + 0.03, 1), ring(0.8, 0.37, y0 + H - 0.02, 1), ring(0.79, 0.36, y0 + 0.08, 1)]
    for r in range(len(rings) - 1):
        for k in range(segs):
            b.faces.new((rings[r][k], rings[r][(k + 1) % segs], rings[r + 1][(k + 1) % segs], rings[r + 1][k]))
    b.faces.new(list(reversed(rings[0])))
    b.faces.new(rings[-1])
    for f in b.faces:
        f.material_index = 0
    me = bpy.data.meshes.new("t")
    b.to_mesh(me)
    b.free()
    for p in me.polygons:
        # the inside (the last three bands and the floor) is a little darker
        p.material_index = 1 if p.center.z < y0 + H - 0.01 and abs(p.normal.z) < 0.9 and (p.center.xy.length < 0.8) else 0
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    # four lion-claw-ish feet and the gold taps at one end
    for c in ((-0.7, -0.32), (0.7, -0.32), (-0.7, 0.32), (0.7, 0.32)):
        sphere(bm, c[0], 0.11, c[1], 0.11, 2, 10)
        cyl(bm, c[0], 0.0, c[1], 0.12, 0.08, 0.06, 2, 12)
    cyl(bm, -0.8, y0 + H, 0, 0.03, 0.03, 0.5, 2, 10)
    sphere(bm, -0.8, y0 + H + 0.5, 0, 0.05, 2)
    cyl(bm, -0.8, y0 + H + 0.45, 0.0, 0.025, 0.025, 0.03, 2, 8)
    for sz in (-1, 1):
        sphere(bm, -0.82, y0 + H + 0.12, sz * 0.16, 0.05, 2)
    finish(bm, 2, M)


# ------------------------------------------------------------------ 3: Hot Tub (cedar, square, with steps)
def stage3():
    M = ["cedar", "cedar_dark", "hoop", "cedar_light"]
    bm = bmesh.new()
    (mn, mx) = gbounds(254)
    h = mx[1]
    R = mx[0]
    # vertical staves round the four sides, two steel bands, a chunky rim
    n = 9
    for side in range(4):
        for k in range(n):
            t = -R + (k + 0.5) * 2 * R / n
            w = R / n * 0.95
            if side == 0: a, b2 = (t - w, 0, -R - 0.04), (t + w, h, -R + 0.08)
            elif side == 1: a, b2 = (t - w, 0, R - 0.08), (t + w, h, R + 0.04)
            elif side == 2: a, b2 = (-R - 0.04, 0, t - w), (-R + 0.08, h, t + w)
            else: a, b2 = (R - 0.08, 0, t - w), (R + 0.04, h, t + w)
            box(bm, a, b2, 0 if k % 2 == 0 else 3, 0.015)
    for y in (0.18, h - 0.28):
        box(bm, (-R - 0.07, y, -R - 0.07), (R + 0.07, y + 0.08, R + 0.07), 2)
    # a chunky rim: four boards (open in the middle, where the water is)
    for (a, b2) in [((-1.45, h, -1.45), (1.45, h + 0.12, -1.2)), ((-1.45, h, 1.2), (1.45, h + 0.12, 1.45)),
                    ((-1.45, h, -1.2), (-1.2, h + 0.12, 1.2)), ((1.2, h, -1.2), (1.45, h + 0.12, 1.2))]:
        box(bm, a, b2, 1, 0.04)
    box(bm, (-1.3, 0, -1.3), (1.3, 0.08, 1.3), 1)
    # the steps up to it
    box(bm, (-0.5, 0, -1.9), (0.5, 0.2, -1.32), 0, 0.03)
    box(bm, (-0.5, 0.2, -1.65), (0.5, 0.4, -1.32), 3, 0.03)
    # (cut the middle out of the rim so the water shows: the rim is drawn as four boards instead)
    finish(bm, 3, M)


# ------------------------------------------------------------------ 4: Backyard Pool (tiled, white coping, a ladder)
def tiled_wall(bm, x0, x1, y0, y1, z, face_z, tile, mi_a, mi_b):
    """a wall along x at depth z, facing +z (face_z=1) or -z: a grid of square tiles in two shades"""
    nx = max(1, round((x1 - x0) / tile))
    ny = max(1, round((y1 - y0) / tile))
    for i in range(nx):
        for j in range(ny):
            a = (x0 + i * (x1 - x0) / nx, y0 + j * (y1 - y0) / ny, z)
            b = (x0 + (i + 1) * (x1 - x0) / nx, y0 + (j + 1) * (y1 - y0) / ny, z + 0.02 * face_z)
            box(bm, (a[0], a[1], min(a[2], b[2])), (b[0], b[1], max(a[2], b[2])), mi_a if (i + j) % 2 == 0 else mi_b)


def stage4():
    M = ["tile", "tile_b", "coping", "pool_floor", "lane", "chrome"]
    bm = bmesh.new()
    X, Z, H, T = 4.0, 2.2, 1.3, 0.16
    box(bm, (-X, 0, -Z), (X, 0.15, Z), 3)
    # the walls: tiled, inside and out (alternating tiles of two blues, like a painted texture)
    for z, fz in ((-Z, 1), (Z, -1)):
        box(bm, (-X, 0, z - T / 2), (X, H, z + T / 2), 0)
        tiled_wall(bm, -X + T, X - T, 0.15, H - 0.05, z + fz * (T / 2), fz, 0.5, 0, 1)
    for x, fx in ((-X, 1), (X, -1)):
        box(bm, (x - T / 2, 0, -Z), (x + T / 2, H, Z), 0)
    # the coping: a rounded white rim
    for (a, b) in [((-X - 0.15, H, -Z - 0.15), (X + 0.15, H + 0.09, -Z + 0.15)), ((-X - 0.15, H, Z - 0.15), (X + 0.15, H + 0.09, Z + 0.15)),
                   ((-X - 0.15, H, -Z), (-X + 0.15, H + 0.09, Z)), ((X - 0.15, H, -Z), (X + 0.15, H + 0.09, Z))]:
        box(bm, a, b, 2, 0.04)
    # a lane line on the floor, and a chrome ladder at one end
    box(bm, (-X + 0.6, 0.151, -0.12), (X - 0.6, 0.165, 0.12), 4)
    for sz in (-0.3, 0.3):
        b = bmesh.new()
        pts = [g2b(X - 0.1, 0.2, sz), g2b(X - 0.1, H + 0.35, sz), g2b(X + 0.25, H + 0.45, sz), g2b(X + 0.35, H - 0.2, sz)]
        for k in range(len(pts) - 1):
            c = cone(0.025, 0.025, (pts[k + 1] - pts[k]).length, 8)
            rot = (pts[k + 1] - pts[k]).to_track_quat("Z", "Y").to_matrix().to_4x4()
            place(c, Matrix.Translation((pts[k] + pts[k + 1]) / 2) @ rot)
            merge_bm(b, c, 0)
        merge_bm(bm, b, 5)
    for y in (0.45, 0.8, 1.15):
        box(bm, (X - 0.14, y, -0.3), (X - 0.06, y + 0.03, 0.3), 5)
    finish(bm, 4, M)


# ------------------------------------------------------------------ 5: Olympic Pool (the shell; the old loungers etc stay)
def stage5():
    M = ["tile", "tile_b", "coping", "pool_floor", "lane", "deck_tile", "board", "board_dark"]
    bm = bmesh.new()
    X, Z, H, T = 25.0, 12.5, 2.0, 0.6
    # the deck round the pool: big pale tiles
    box(bm, (-X, 0, -Z), (X, 0.6, Z), 5)
    for (a, b) in [((-X, 0, Z - T), (X, H, Z)), ((-X, 0, -Z), (X, H, -Z + T)), ((-X, 0, -Z), (-X + T, H, Z)), ((X - T, 0, -Z), (X, H, Z))]:
        box(bm, a, b, 0)
    # inner wall tiles (blue checks), the floor with its eight lane lines and the T-ends
    tiled_wall(bm, -X + T, X - T, 0.62, H - 0.05, Z - T, -1, 1.2, 0, 1)
    tiled_wall(bm, -X + T, X - T, 0.62, H - 0.05, -Z + T, 1, 1.2, 0, 1)
    box(bm, (-X + T, 0.6, -Z + T), (X - T, 0.62, Z - T), 3)
    for k in range(1, 8):
        z = -Z + T + k * (2 * (Z - T)) / 8
        box(bm, (-X + 2.5, 0.621, z - 0.15), (X - 2.5, 0.635, z + 0.15), 4)
        for sx in (-1, 1):
            box(bm, (sx * (X - 2.5) - 0.6, 0.621, z - 0.15), (sx * (X - 2.5) + 0.6, 0.635, z + 0.15), 4)
    # coping: chunky white rim
    c = 0.35
    for (a, b) in [((-X - 0.1, H, Z - T - 0.1), (X + 0.1, H + 0.14, Z + 0.1)), ((-X - 0.1, H, -Z - 0.1), (X + 0.1, H + 0.14, -Z + T + 0.1)),
                   ((-X - 0.1, H, -Z), (-X + T + 0.1, H + 0.14, Z)), ((X - T - 0.1, H, -Z), (X + 0.1, H + 0.14, Z))]:
        box(bm, a, b, 2, 0.05)
    finish(bm, 5, M)


# ------------------------------------------------------------------ 6: Reservoir Tank (riveted, with a big window)
def stage6():
    M = ["tank", "tank_band", "rivet", "glass", "stone", "roof_a", "roof_b", "wood_dark", "wood", "stone_dark", "drop_blue"]
    bm = bmesh.new()
    (pmn, pmx) = gbounds(308)
    box(bm, pmn, pmx, 4, 0.12)
    # the tank: the old box was rotated a quarter turn; build it already turned (x↔z)
    (bmn, bmx) = gbounds(309)  # local: x ±9, y ±8 (centre 8.6), z -9..7.9; turned -90° about y: (x, z) → (-z, x)
    y0, y1 = 8.6 + bmn[1], 8.6 + bmx[1]
    # turned: x' = -z, z' = x  → x' in [-7.9, 9], z' in [-9, 9]; the window (local z 7.9..9) faces -x'
    x0, x1, z0, z1 = -9.0, -bmn[2], bmn[0], bmx[0] # (the window bay reaches out to x = -9, round the water)
    # walls with a window: front wall (x = x0) is glass between z ±4.31, tank elsewhere
    box(bm, (x0 + 0.5, y0, z0), (x1, y1, z0 + 0.5), 0)
    box(bm, (x0 + 0.5, y0, z1 - 0.5), (x1, y1, z1), 0)
    box(bm, (x1 - 0.5, y0, z0), (x1, y1, z1), 0)
    box(bm, (x0, y0, z0), (x0 + 0.5, y1, -4.31), 0)
    box(bm, (x0, y0, 4.31), (x0 + 0.5, y1, z1), 0)
    box(bm, (x0 + 0.1, y0, -4.31), (x0 + 0.35, y1, 4.31), 3)
    # bands with rivets, a sloped roof and a little hatch
    for g in (311, 312, 313, 314):
        y = [c for c in kids(6) if c.get("g") == g][0]["p"][1]
        for (a, b) in [((x0 - 0.15, y, z0 - 0.15), (x1 + 0.15, y + 0.3, z0 + 0.15)), ((x0 - 0.15, y, z1 - 0.15), (x1 + 0.15, y + 0.3, z1 + 0.15)),
                       ((x0 - 0.15, y, z0), (x0 + 0.15, y + 0.3, -4.31)), ((x0 - 0.15, y, 4.31), (x0 + 0.15, y + 0.3, z1)), ((x1 - 0.15, y, z0), (x1 + 0.15, y + 0.3, z1))]:
            box(bm, a, b, 1)
        for k in range(12):
            t = z0 + (k + 0.5) * (z1 - z0) / 12
            sphere(bm, x1 + 0.18, y + 0.15, t, 0.09, 2, 6)
            if abs(t) > 4.5: sphere(bm, x0 - 0.18, y + 0.15, t, 0.09, 2, 6)
    # dressing: board cladding seams, chunky corner posts, a ladder to a railed roof walk, a pipe in, a gauge
    for k in range(1, 12):
        z = z0 + k * (z1 - z0) / 12
        box(bm, (x1 - 0.02, y0 + 0.3, z - 0.05), (x1 + 0.08, y1 - 0.3, z + 0.05), 7)
        if abs(z) > 4.6:
            box(bm, (x0 - 0.08, y0 + 0.3, z - 0.05), (x0 + 0.02, y1 - 0.3, z + 0.05), 7)
    for k in range(1, 12):
        x = x0 + k * (x1 - x0) / 12
        for zz in (z0, z1):
            box(bm, (x - 0.05, y0 + 0.3, zz - 0.08), (x + 0.05, y1 - 0.3, zz + 0.08), 7)
    for (cx, cz) in ((x0, z0), (x0, z1), (x1, z0), (x1, z1)):
        box(bm, (cx - 0.35, y0 - 0.1, cz - 0.35), (cx + 0.35, y1 + 0.4, cz + 0.35), 8, 0.1)
    for k in range(8):  # stone footing blocks
        z = z0 + (k + 0.5) * (z1 - z0) / 8
        box(bm, (x1 - 0.2, y0 - 0.2, z - 1.0), (x1 + 0.4, y0 + 0.6, z + 1.0), 4 if k % 2 else 9, 0.08)
    for side in (-1, 1):  # the ladder up the back wall
        box(bm, (x1 + 0.3, y0, 2.0 + side * 0.4 - 0.06), (x1 + 0.42, y1 + 1.2, 2.0 + side * 0.4 + 0.06), 2)
    for k in range(int((y1 - y0) / 0.5)):
        box(bm, (x1 + 0.3, y0 + 0.4 + k * 0.5 - 0.04, 1.6), (x1 + 0.42, y0 + 0.4 + k * 0.5 + 0.04, 2.4), 2)
    for (a, b2) in (((x0 + 0.3, z0 + 0.3), (x1 - 0.3, z0 + 0.3)), ((x0 + 0.3, z1 - 0.3), (x1 - 0.3, z1 - 0.3)), ((x1 - 0.3, z0 + 0.3), (x1 - 0.3, z1 - 0.3))):
        box(bm, (min(a[0], b2[0]) - 0.05, y1 + 1.0, min(a[1], b2[1]) - 0.05), (max(a[0], b2[0]) + 0.05, y1 + 1.1, max(a[1], b2[1]) + 0.05), 2)
        n = 8
        for k in range(n + 1):
            px = a[0] + (b2[0] - a[0]) * k / n
            pz = a[1] + (b2[1] - a[1]) * k / n
            box(bm, (px - 0.05, y1, pz - 0.05), (px + 0.05, y1 + 1.05, pz + 0.05), 2)
    cyl(bm, x1 + 0.9, 0.0, -5.0, 0.45, 0.45, y1 - 1.5, 7, 16)  # the inflow pipe, up the back and in
    cyl(bm, x1 + 0.9, y1 - 1.5, -5.0, 0.55, 0.55, 0.4, 2, 16)
    box(bm, (x1 - 0.1, y1 - 1.75, -5.45), (x1 + 0.95, y1 - 1.25, -4.55), 7)
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=4, radius1=13.4, radius2=1.0, depth=4.0)
    place(b, Matrix.Translation(g2b((x0 + x1) / 2, y1 + 2.0, 0)) @ Matrix.Rotation(math.pi / 4, 4, "Z"))
    merge_bm(bm, b, 5)
    b = bmesh.new()  # a second, lighter roof layer for a two-tone hip
    bmesh.ops.create_cone(b, cap_ends=False, segments=4, radius1=13.9, radius2=9.0, depth=1.2)
    place(b, Matrix.Translation(g2b((x0 + x1) / 2, y1 + 0.55, 0)) @ Matrix.Rotation(math.pi / 4, 4, "Z"))
    merge_bm(bm, b, 6)
    sphere(bm, (x0 + x1) / 2, y1 + 4.3, 0, 0.6, 10, 12)  # a water-drop finial
    finish(bm, 6, M, 30)


# ------------------------------------------------------------------ 7–14: the silos
def silo(i):
    M = ["glass", "hoop", "rivet", "stone", "stone_dark", "roof_a", "roof_b", "flag", "wood_dark", "copper"]
    bm = bmesh.new()
    ch = kids(i)
    pad = [c for c in ch if c.get("t") == "m"][0]
    (pmn, pmx) = gbounds(pad["g"])
    body = [c for c in ch if c.get("t") == "m" and c.get("mt") == 68][0]
    (bmn, bmx) = gbounds(body["g"])
    R = bmx[0]
    y0 = body["p"][1]
    H = bmx[1]
    dome = [c for c in ch if c.get("t") == "m" and c.get("mt") == 68][1]
    hoops = [c for c in ch if c.get("t") == "m" and c is not pad and c.get("mt") not in (68, 71)]
    # a round stone plinth, in two steps, stones in two shades
    PR = pmx[0]
    cyl(bm, 0, 0, 0, PR, PR * 0.99, pmx[1] * 0.6, 3, 40, bev=0.15)
    cyl(bm, 0, pmx[1] * 0.6, 0, PR * 0.96, R + 0.6, pmx[1] * 0.4, 4, 40)
    # the glass body (water rises inside), chunky hoops with rivets, and slim struts up the side
    cyl(bm, 0, y0, 0, R, R, H, 0, 48, cap=False)
    for hp in hoops:
        y = hp["p"][1]
        (hmn, hmx) = gbounds(hp["g"])
        tube_ring(bm, 0, y, 0, R, 0.45, max(0.6, hmx[1] + 0.1), 1, 48)
        for k in range(int(R * 1.2)):
            a = k / int(R * 1.2) * math.tau
            sphere(bm, math.cos(a) * (R + 0.5), y + 0.3, math.sin(a) * (R + 0.5), 0.16, 2, 6)
    for k in range(8):
        a = k / 8 * math.tau + 0.2
        b = cone(0.22, 0.22, H, 6)
        place(b, Matrix.Translation(g2b(math.cos(a) * (R + 0.2), y0 + H / 2, math.sin(a) * (R + 0.2))))
        merge_bm(bm, b, 1)
    # the dome: a striped cap (like a lighthouse's), a lantern and a flag
    dy = dome["p"][1]
    segs = 32
    b = bmesh.new()
    rows = 12
    vs = []
    for r in range(rows + 1):
        phi = r / rows * (math.pi / 2)
        row = []
        for k in range(segs):
            a = k / segs * math.tau
            rr = (R + 0.5) * math.cos(phi)
            row.append(b.verts.new(g2b(math.cos(a) * rr, dy + R * 0.82 * math.sin(phi), math.sin(a) * rr)))
        vs.append(row)
    for r in range(rows):
        for k in range(segs):
            f = b.faces.new((vs[r][k], vs[r][(k + 1) % segs], vs[r + 1][(k + 1) % segs], vs[r + 1][k]))
            f.material_index = 0
    me = bpy.data.meshes.new("d")
    b.to_mesh(me)
    b.free()
    for p in me.polygons:
        a = math.atan2(-p.center.y, p.center.x)
        p.material_index = 5 if int((a + math.pi) / math.tau * 16) % 2 == 0 else 6
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    top = dy + R * 0.82
    cyl(bm, 0, dy - 0.2, 0, R + 0.8, R + 0.8, 0.5, 1, 48)  # the dome's rim
    cyl(bm, 0, top - 0.3, 0, R * 0.14, R * 0.14, R * 0.18, 9, 16)  # a copper lantern
    cyl(bm, 0, top - 0.3 + R * 0.18, 0, R * 0.17, 0.05, R * 0.12, 5, 16)
    cyl(bm, 0, top, 0, 0.12, 0.12, R * 0.55, 8, 8)  # the flagpole
    b = bmesh.new()
    fy = top + R * 0.55
    fl = [b.verts.new(g2b(0.1, fy, 0)), b.verts.new(g2b(0.1 + R * 0.35, fy - R * 0.06, 0)), b.verts.new(g2b(0.1, fy - R * 0.14, 0))]
    b.faces.new(fl)
    merge_bm(bm, b, 7)
    # the funnel on its wooden trestle (where the player pours) and its cross-brace
    fun = [c for c in ch if c.get("t") == "g" and c.get("ch")][0]
    fx, fz = fun["p"][0], fun["p"][2]
    for sx in (-0.9, 0.9):
        cyl(bm, fx + sx, 0, fz, 0.16, 0.13, 2.3, 8, 8)
    box(bm, (fx - 1.0, 1.2, fz - 0.08), (fx + 1.0, 1.35, fz + 0.08), 8)
    cyl(bm, fx, 2.2, fz, 0.25, 1.15, 1.1, 9, 24, cap=False)
    tube_ring(bm, fx, 3.2, fz, 1.12, 0.1, 0.14, 9, 24)
    finish(bm, i, M, 35)


if __name__ == "__main__":
    which = [int(a) for a in sys.argv[1:]] or list(range(15))
    for i in which:
        reset()
        if i <= 6: [stage0, stage1, stage2, stage3, stage4, stage5, stage6][i]()
        else: silo(i)
