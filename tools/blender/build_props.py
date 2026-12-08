"""Builds the rest of the Wind Waker-style props as models/*.glb:

  rb_*            the robot's body parts (rounded, chunky), each the same size and pivot as the part it
                  replaces, one surface, so the game keeps its own (customisable) colours on them
  beach_*         the beach umbrella (striped, scalloped) and lounger (wooden frame, striped cloth)
  supply_crate    a banded wooden crate with a yellow diamond tag; parachute: striped canopy and cords
  relay_cart      the old Relay Funnel's cart (body, hopper, funnel, reel, handle); cart_wheel
  drain_cart      the Drain Cart: a low skid with a grate you stand on, a pump, the hose reel, a handle
  boat_hull       the Speed Boat (hull from the same sections as before, deck, seat, console, windshield,
                  outboard, rails); boat_drum, its water tanks

Run:  python3 tools/blender/build_props.py          (needs `pip install bpy`)
Godot (x, y, z) = Blender (x, -z, y).
"""
import math
import os
import random
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import cone, export, merge_bm, obj_from_bm, place, reset, smooth
from build_stages import box, cyl, g2b, sphere, tube_ring

random.seed(5)


def rbox(bm, mn, mx, bev, mi=0, segs=3, bulge=0.0):
    """a rounded box between Godot-space corners (bevel radius bev), optionally a little barrel-bulged"""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    c = (Vector(mn) + Vector(mx)) / 2
    s = Vector(mx) - Vector(mn)
    place(b, Matrix.Diagonal((s.x, s.z, s.y, 1)))
    bmesh.ops.bevel(b, geom=b.edges[:] + b.verts[:], offset=min(bev, min(s) * 0.45), segments=segs, affect="EDGES", profile=0.5)
    if bulge:
        for v in b.verts:
            k = 1 - (2 * v.co.z / s.y) ** 2
            v.co.x *= 1 + bulge * k
            v.co.y *= 1 + bulge * k
    place(b, Matrix.Translation(g2b(*c)))
    merge_bm(bm, b, mi)


def tube(bm, pts, r, mi, sides=8):
    """a tube along Godot-space points"""
    b = bmesh.new()
    P = [g2b(*p) for p in pts]
    rings = []
    for k, p in enumerate(P):
        d = (P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        s1 = d.cross(up).normalized()
        s2 = d.cross(s1).normalized()
        rings.append([b.verts.new(p + (s1 * math.cos(a) + s2 * math.sin(a)) * r) for a in [q / sides * math.tau for q in range(sides)]])
    for k in range(len(rings) - 1):
        for q in range(sides):
            b.faces.new((rings[k][q], rings[k][(q + 1) % sides], rings[k + 1][(q + 1) % sides], rings[k + 1][q]))
    merge_bm(bm, b, mi)


def one(name, fn, mats=("part",), angle=60):
    reset()
    bm = bmesh.new()
    fn(bm)
    if name not in ("beach_umbrella", "parasol", "parachute"):  # (the open, two-sided ones keep their own)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    ob = obj_from_bm(bm, name, list(mats))
    smooth(ob, angle)
    export(ob, name + ".glb")


# ------------------------------------------------------------------ robot parts (bounds from data/scene.json)
def robot():
    one("rb_torso", lambda bm: rbox(bm, (-0.37, 0, -0.31), (0.37, 0.72, 0.31), 0.1))
    one("rb_torso_cap", lambda bm: rbox(bm, (-0.32, 0, -0.27), (0.32, 0.08, 0.27), 0.035))
    one("rb_head", lambda bm: rbox(bm, (-0.4, 0, -0.315), (0.4, 0.54, 0.315), 0.075))
    one("rb_head_cap", lambda bm: rbox(bm, (-0.41, 0, -0.33), (0.41, 0.1, 0.33), 0.045))
    def foot(bm):  # a chunky rounded boot, toe a little wider
        rbox(bm, (-0.14, 0, -0.2), (0.14, 0.14, 0.2), 0.06)
        rbox(bm, (-0.15, 0, 0.02), (0.15, 0.11, 0.21), 0.05)
    one("rb_foot", foot)
    one("rb_sole", lambda bm: rbox(bm, (-0.155, 0, -0.21), (0.155, 0.055, 0.22), 0.025))
    def hand(bm):  # a mitten: a ball with a thumb
        sphere(bm, 0, 0, 0.0, 0.115, 0, 14)
        sphere(bm, 0.09, 0.02, 0.04, 0.05, 0, 10)
    one("rb_hand", hand)


# ------------------------------------------------------------------ beach umbrella and lounger
def beach():
    def umb(bm):  # eight panels, alternating, scalloped hem, origin at the pole top (old canopy bounds ±1.9..2, ±.35)
        n = 16
        R, H = 1.95, 0.55
        apex = g2b(0, 0.32, 0)
        for k in range(n):
            a0, a1 = k / n * math.tau, (k + 1) / n * math.tau
            b = bmesh.new()
            pts = [b.verts.new(apex)]
            for q in range(5):
                a = a0 + (a1 - a0) * q / 4
                droop = -0.33 + 0.07 * math.sin(q / 4 * math.pi)  # the scallop: the hem lifts between ribs
                pts.append(b.verts.new(g2b(math.cos(a) * R, droop, math.sin(a) * R)))
            for q in range(1, 5):
                b.faces.new((pts[0], pts[q], pts[q + 1]))
            merge_bm(bm, b, k % 2)
        sphere(bm, 0, 0.36, 0, 0.07, 2, 10)
    one("beach_umbrella", umb, ("umb_a", "umb_b", "umb_tip"))
    def seat(bm):  # wooden frame + striped cloth; old seat bounds x ±.4, y 0..0.12, z ±1
        for sx in (-0.38, 0.38):
            rbox(bm, (sx - 0.04, 0, -1.0), (sx + 0.04, 0.12, 1.0), 0.02, 0)
        for z in (-0.95, 0.95):
            rbox(bm, (-0.42, 0.04, z - 0.04), (0.42, 0.12, z + 0.04), 0.02, 0)
        ns = 8
        for k in range(ns):
            z0 = -0.9 + k * 1.8 / ns
            box(bm, (-0.34, 0.07, z0), (0.34, 0.1, z0 + 1.8 / ns), 1 + k % 2)
    one("beach_seat", seat, ("wood", "fab_a", "fab_b"))
    def back(bm):  # old back bounds x ±.4, y 0..0.9, z ±.05
        for sx in (-0.38, 0.38):
            rbox(bm, (sx - 0.04, 0, -0.04), (sx + 0.04, 0.9, 0.04), 0.02, 0)
        rbox(bm, (-0.42, 0.84, -0.04), (0.42, 0.9, 0.04), 0.02, 0)
        ns = 4
        for k in range(ns):
            y0 = 0.05 + k * 0.78 / ns
            box(bm, (-0.34, y0, -0.015), (0.34, y0 + 0.78 / ns, 0.015), 1 + k % 2)
    one("beach_back", back, ("wood", "fab_a", "fab_b"))

    def ob(bm, c, size, mi, bev=0.0, hinge=(0, 0, 0), ang=0.0):
        """a (rounded) box at c, size, in a frame hinged at `hinge` and tilted ang about x (Godot space)"""
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.0)
        place(b, Matrix.Diagonal((size[0], size[2], size[1], 1)))
        if bev:
            bmesh.ops.bevel(b, geom=b.edges[:] + b.verts[:], offset=min(bev, min(size) * 0.45), segments=2, affect="EDGES", profile=0.5)
        place(b, Matrix.Translation(g2b(*hinge)) @ Matrix.Rotation(ang, 4, "X") @ Matrix.Translation(g2b(*c)))
        merge_bm(bm, b, mi)

    def lounger(bm):  # beach.gd's chair: local +z toward the backrest, which hinges at (0, .34, .5)
        for sx in (-0.32, 0.32):
            ob(bm, (sx, 0.3, -0.1), (0.06, 0.06, 1.3), 0, 0.02)
            for sz in (-0.65, 0.35):
                ob(bm, (sx, 0.15, sz), (0.06, 0.3, 0.06), 0, 0.02)
        ob(bm, (0, 0.3, -0.73), (0.7, 0.05, 0.05), 0, 0.02)  # the foot bar
        for i in range(7):
            ob(bm, (0, 0.335, -0.7 + i * 0.18), (0.6, 0.035, 0.17), 1 + i % 2, 0.012)
        H = (0, 0.34, 0.5)
        for i in range(5):
            ob(bm, (0, 0, 0.09 + i * 0.18), (0.6, 0.035, 0.17), 1 + i % 2, 0.012, H, -1.0)
        for sx in (-0.32, 0.32):
            ob(bm, (sx, -0.02, 0.45), (0.06, 0.06, 0.92), 0, 0.02, H, -1.0)
        ob(bm, (0, -0.02, 0.9), (0.7, 0.06, 0.06), 0, 0.02, H, -1.0)  # the top bar
        ob(bm, (0, 0.2, 0.72), (0.66, 0.05, 0.05), 0, 0.02)  # the prop under the back
    one("lounger", lounger, ("wood", "fab_a", "fab_b"), 40)

    def parasol(bm):  # beach.gd's umbrellas: a wooden pole and a twelve-panel scalloped canopy
        cyl(bm, 0, 0, 0, 0.045, 0.035, 2.5, 0, 10)
        n = 12
        R = 1.65
        apex = g2b(0, 2.66, 0)
        for k in range(n):
            a0, a1 = k / n * math.tau, (k + 1) / n * math.tau
            b = bmesh.new()
            pts = [b.verts.new(apex)]
            for q in range(5):
                a = a0 + (a1 - a0) * q / 4
                pts.append(b.verts.new(g2b(math.cos(a) * R, 2.12 + 0.07 * math.sin(q / 4 * math.pi), math.sin(a) * R)))
            for q in range(1, 5):
                b.faces.new((pts[0], pts[q], pts[q + 1]))
            merge_bm(bm, b, 1 + k % 2)
        sphere(bm, 0, 2.69, 0, 0.07, 3, 10)
        for k in range(n):  # the ribs underneath
            a = (k + 0.5) / n * math.tau
            tube(bm, [(0, 2.3, 0), (math.cos(a) * R * 0.98, 2.1, math.sin(a) * R * 0.98)], 0.012, 0, 4)
    one("parasol", parasol, ("wood", "umb_a", "umb_b", "umb_tip"), 40)


# ------------------------------------------------------------------ supply crate and parachute
def crate():
    def c(bm):  # 1 x 0.9 x 1, origin at the bottom centre
        rbox(bm, (-0.47, 0.03, -0.47), (0.47, 0.87, 0.47), 0.03, 0)
        for sx in (-1, 1):  # dark corner posts
            for sz in (-1, 1):
                rbox(bm, (sx * 0.5 - 0.07, 0, sz * 0.5 - 0.07), (sx * 0.5 + 0.07, 0.9, sz * 0.5 + 0.07), 0.025, 1)
        for y in (0.12, 0.78):  # steel bands
            rbox(bm, (-0.52, y - 0.05, -0.52), (0.52, y + 0.05, 0.52), 0.02, 2)
        for x in (-0.25, 0.0, 0.25):  # plank seams
            for sz in (-1, 1):
                box(bm, (x - 0.008, 0.18, sz * 0.475 - 0.004), (x + 0.008, 0.72, sz * 0.475 + 0.004), 1)
        # the yellow diamond tag on two faces, with a white cross
        for sz in (-1, 1):
            b = bmesh.new()
            vs = [b.verts.new(g2b(0, 0.45 + 0.24, sz * 0.485)), b.verts.new(g2b(0.24, 0.45, sz * 0.485)), b.verts.new(g2b(0, 0.45 - 0.24, sz * 0.485)), b.verts.new(g2b(-0.24, 0.45, sz * 0.485))]
            b.faces.new(vs if sz > 0 else list(reversed(vs)))
            merge_bm(bm, b, 3)
            box(bm, (-0.03, 0.33, sz * 0.49 - 0.003), (0.03, 0.57, sz * 0.49 + 0.003), 4)
            box(bm, (-0.12, 0.42, sz * 0.49 - 0.003), (0.12, 0.48, sz * 0.49 + 0.003), 4)
    one("supply_crate", c, ("crate", "crate_dark", "pail_band", "flag", "coping"), 40)
    def chute(bm):  # canopy centred 4.2 m up, radius 1.8, squashed; twelve gores; six cords to the crate
        n = 12
        for k in range(n):
            a0, a1 = k / n * math.tau, (k + 1) / n * math.tau
            b = bmesh.new()
            rows = 6
            grid = []
            for r in range(rows + 1):
                phi = r / rows * (math.pi / 2)
                row = []
                for q in range(4):
                    a = a0 + (a1 - a0) * q / 3
                    rr = 1.8 * math.cos(phi) * (1.0 + (0.05 * math.sin(q / 3 * math.pi) if r < 2 else 0))
                    row.append(b.verts.new(g2b(math.cos(a) * rr, 4.2 + 1.26 * math.sin(phi), math.sin(a) * rr)))
                grid.append(row)
            for r in range(rows):
                for q in range(3):
                    b.faces.new((grid[r][q], grid[r][q + 1], grid[r + 1][q + 1], grid[r + 1][q]))
            merge_bm(bm, b, k % 2)
        for i in range(6):
            a = i / 6 * math.tau
            tube(bm, [(math.cos(a) * 1.75, 4.2, math.sin(a) * 1.75), (math.cos(a) * 0.4, 0.9, math.sin(a) * 0.4)], 0.018, 2, 4)
    one("parachute", chute, ("roof_a", "roof_b", "rope"), 70)


# ------------------------------------------------------------------ the Relay Funnel's cart
def relay():
    def cart(bm):  # sizes and spots as relay.gd's old parts
        rbox(bm, (-0.75, 0.48, -1.0), (0.75, 0.62, 1.0), 0.04, 0)  # chassis
        cyl(bm, 0, 0.63, 0, 0.64, 0.64, 1.1, 1, 24)  # hopper (with a window band)
        tube_ring(bm, 0, 0.95, 0, 0.64, 0.03, 0.1, 5, 24)
        tube_ring(bm, 0, 1.5, 0, 0.64, 0.03, 0.1, 5, 24)
        cyl(bm, 0, 1.7, 0, 0.3, 1.15, 0.9, 2, 28, cap=False)  # the big funnel
        b = cone(0.28, 1.13, 0.9, 28, cap=False)  # the funnel's inside (its own faces, so it lights right)
        bmesh.ops.reverse_faces(b, faces=b.faces[:])
        place(b, Matrix.Translation(g2b(0, 2.15, 0)))
        merge_bm(bm, b, 2)
        cyl(bm, 0, 1.72, 0, 0.3, 0.3, 0.02, 4, 16)  # the dark drain hole at the bottom of the funnel
        tube_ring(bm, 0, 2.56, 0, 1.15, 0.08, 0.1, 1, 28)
        # hose reel at the back (yellow hose wound on a dark drum)
        b = cone(0.4, 0.4, 0.5, 20)
        place(b, Matrix.Translation(g2b(0, 1.0, -0.95)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        merge_bm(bm, b, 3)
        for sx in (-0.29, 0.29):
            b = cone(0.46, 0.46, 0.05, 20)
            place(b, Matrix.Translation(g2b(sx, 1.0, -0.95)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
            merge_bm(bm, b, 4)
        # the handle: two arms and a grip
        for sx in (-0.45, 0.45):
            tube(bm, [(sx, 0.62, 0.9), (sx, 0.95, 1.3), (sx * 1.05, 1.16, 1.6)], 0.035, 5, 8)
        tube(bm, [(-0.5, 1.16, 1.6), (0.5, 1.16, 1.6)], 0.05, 6, 10)
    one("relay_cart", cart, ("crate_dark", "roof_a", "chrome", "flag", "rivet", "chrome", "coping"), 45)
    def wheel(bm):  # a fat tyre with a hub, axis along x (Godot)
        b = bmesh.new()
        bmesh.ops.create_cone(b, cap_ends=True, segments=20, radius1=0.42, radius2=0.42, depth=0.16)
        bmesh.ops.bevel(b, geom=[e for e in b.edges if e.calc_face_angle(0) > 0.6], offset=0.05, segments=2, affect="EDGES")
        place(b, Matrix.Rotation(math.pi / 2, 4, "Y"))
        merge_bm(bm, b, 0)
        b = cone(0.2, 0.2, 0.18, 12)
        place(b, Matrix.Rotation(math.pi / 2, 4, "Y"))
        merge_bm(bm, b, 1)
    one("cart_wheel", wheel, ("rivet", "flag"))
    def dcart(bm):  # the Drain Cart: a low skid with a steel grate you stand on, a pump, the hose reel, a handle
        rbox(bm, (-0.95, 0.04, -1.0), (0.95, 0.12, 1.0), 0.03, 0)  # the skid
        for sx in (-1, 1):  # side rails, and the kerb round the grate
            rbox(bm, (sx * 0.95 - 0.06, 0.04, -1.0), (sx * 0.95 + 0.06, 0.2, 1.0), 0.025, 5)
        for sz in (-1, 1):
            rbox(bm, (-0.95, 0.04, sz * 0.82 - 0.06), (0.95, 0.2, sz * 0.82 + 0.06), 0.025, 5)
        rbox(bm, (-0.82, 0.06, -0.76), (0.82, 0.08, 0.76), 0.0, 6)  # the dark sump under the bars
        for i in range(13):  # the grate's bars
            x = -0.78 + (i + 0.5) * 1.56 / 13
            rbox(bm, (x - 0.035, 0.12, -0.76), (x + 0.035, 0.19, 0.76), 0.01, 2)
        rbox(bm, (-0.8, 0.13, -0.035), (0.8, 0.18, 0.035), 0.01, 2)
        for sx in (-1, 1):
            for sz in (-1, 1):
                sphere(bm, sx * 0.88, 0.2, sz * 0.9, 0.035, 4, 6)
        # the pump at the back: a box with a cap, and the reel of yellow hose behind it
        rbox(bm, (-0.42, 0.2, -1.22), (0.42, 0.66, -0.9), 0.06, 1)
        rbox(bm, (-0.46, 0.64, -1.26), (0.46, 0.72, -0.86), 0.03, 2)
        b = cone(0.32, 0.32, 0.56, 20)
        place(b, Matrix.Translation(g2b(0, 0.62, -1.5)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        merge_bm(bm, b, 3)
        for sx in (-0.31, 0.31):
            b = cone(0.4, 0.4, 0.05, 20)
            place(b, Matrix.Translation(g2b(sx, 0.62, -1.5)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
            merge_bm(bm, b, 4)
            tube(bm, [(sx * 1.1, 0.16, -1.2), (sx * 1.1, 0.62, -1.5)], 0.03, 2, 6)
        # the handle at the front: two arms and a grip
        for sx in (-0.45, 0.45):
            tube(bm, [(sx, 0.18, 0.98), (sx, 0.6, 1.28), (sx * 1.05, 0.98, 1.5)], 0.035, 2, 8)
        tube(bm, [(-0.5, 0.98, 1.5), (0.5, 0.98, 1.5)], 0.05, 5, 10)
    one("drain_cart", dcart, ("crate_dark", "roof_a", "drain_steel", "flag", "rivet", "chrome", "coping"), 45)


# ------------------------------------------------------------------ the Speed Boat
def boat():
    DY = 0.28
    # the hull: same sections as boat.gd ([z, half width, chine y, keel y, gunwale y]), smoothed
    st = [[-2.8, 1.12, -0.12, -0.42, 0.72], [-1.5, 1.22, -0.16, -0.55, 0.74], [0.0, 1.24, -0.14, -0.6, 0.78], [1.3, 1.1, -0.06, -0.52, 0.86], [2.3, 0.72, 0.12, -0.3, 0.96], [3.05, 0.06, 0.5, 0.3, 1.05]]
    def lerp_st(t):
        i = min(int(t), len(st) - 2)
        f = t - i
        return [st[i][k] * (1 - f) + st[i + 1][k] * f for k in range(5)]
    def hull(bm):
        b = bmesh.new()
        N = 30
        prof = 12
        rings = []
        for s in range(N + 1):
            z, hw, cy, ky, gy = lerp_st(s / N * (len(st) - 1))
            row = []
            for q in range(prof + 1):
                u = q / prof * 2 - 1  # -1 (port gunwale) .. 1 (starboard gunwale)
                au = abs(u)
                # gunwale → chine → keel, a soft V
                if au > 0.5:
                    t = (au - 0.5) / 0.5
                    y = cy + (gy - cy) * (t ** 1.4)
                    x = hw * (0.96 + 0.04 * t)
                    x *= math.copysign(1, u)
                else:
                    t = au / 0.5
                    y = ky + (cy - ky) * (t ** 0.9)
                    x = u / 0.5 * hw * 0.96 * (0.5 + 0.5 * t) if au > 0 else 0.0
                row.append(b.verts.new(g2b(x, y, z)))
            rings.append(row)
        for s in range(N):
            for q in range(prof):
                b.faces.new((rings[s][q], rings[s][q + 1], rings[s + 1][q + 1], rings[s + 1][q]))
        # the transom
        b.faces.new(list(reversed(rings[0])))
        me = bpy.data.meshes.new("h")
        b.to_mesh(me)
        b.free()
        for p in me.polygons:  # white topsides with a red stripe, blue bottom
            y = p.center.z
            p.material_index = 2 if y < 0.12 else (1 if 0.36 < y < 0.52 else 0)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        # a chunky navy rubbing strake along the gunwale
        pts = []
        for s in range(N + 1):
            z, hw, cy, ky, gy = lerp_st(s / N * (len(st) - 1))
            pts.append((hw, gy, z))
        tube(bm, pts, 0.06, 3, 8)
        tube(bm, [(-p[0], p[1], p[2]) for p in pts], 0.06, 3, 8)
        tube(bm, [(-st[0][1], st[0][4], -2.8), (st[0][1], st[0][4], -2.8)], 0.06, 3, 8)
        # the deck: planks, with dark seams
        for k in range(14):
            z0 = -2.6 + k * 0.35
            box(bm, (-1.08, DY - 0.08, z0), (1.08, DY, z0 + 0.32), 4)
        box(bm, (-1.08, DY - 0.1, -2.65), (1.08, DY - 0.07, 2.25), 5)
        # the driver's seat (cushions), the console with a dial, the windshield in a frame
        rbox(bm, (-0.45, DY, -0.9), (0.45, DY + 0.45, -0.2), 0.08, 6)
        rbox(bm, (-0.45, DY + 0.4, -0.94), (0.45, DY + 0.92, -0.82), 0.05, 6)
        rbox(bm, (-0.6, DY, 0.25), (0.6, DY + 0.8, 0.85), 0.08, 0)
        cyl(bm, 0.25, DY + 0.8, 0.6, 0.1, 0.1, 0.03, 7, 16)
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.0)
        place(b, Matrix.Translation(g2b(0, DY + 1.05, 0.82)) @ Matrix.Rotation(0.45, 4, "X") @ Matrix.Diagonal((1.4, 0.05, 0.55, 1)))
        merge_bm(bm, b, 8)
        tube(bm, [(-0.7, DY + 0.8, 0.95), (-0.7, DY + 1.3, 0.7), (0.7, DY + 1.3, 0.7), (0.7, DY + 0.8, 0.95)], 0.03, 9, 6)
        # the outboard: a rounded orange cowling with a white stripe, a dark leg
        rbox(bm, (-0.27, 0.35, -3.35), (0.27, 1.0, -2.8), 0.12, 10)
        rbox(bm, (-0.28, 0.6, -3.36), (0.28, 0.68, -2.79), 0.03, 0)
        rbox(bm, (-0.08, -0.55, -3.2), (0.08, 0.4, -3.04), 0.04, 5)
        # chrome rails on posts
        for sd in (-1.0, 1.0):
            tube(bm, [(sd * 1.08, 1.12, -1.4), (sd * 1.08, 1.12, 1.8)], 0.035, 9, 8)
            for zz in (-1.2, 0.2, 1.6):
                tube(bm, [(sd * 1.08, 0.74, zz), (sd * 1.08, 1.12, zz)], 0.03, 9, 6)
    one("boat_hull", hull, ("hull_white", "hull_stripe", "hull_bottom", "hull_trim", "deck", "crate_dark", "seat", "flag", "glass", "chrome", "motor"), 35)
    def drum(bm):  # a blue water barrel with two white hoops and a cap, origin at its centre (0.62 tall)
        b = bmesh.new()
        prof = [(0.24, -0.31), (0.27, -0.2), (0.285, 0.0), (0.27, 0.2), (0.24, 0.31)]
        rings = []
        for r, y in prof:
            rings.append([b.verts.new(g2b(math.cos(a) * r, y, math.sin(a) * r)) for a in [q / 20 * math.tau for q in range(20)]])
        for k in range(len(rings) - 1):
            for q in range(20):
                b.faces.new((rings[k][q], rings[k][(q + 1) % 20], rings[k + 1][(q + 1) % 20], rings[k + 1][q]))
        b.faces.new(list(reversed(rings[0])))
        b.faces.new(rings[-1])
        merge_bm(bm, b, 0)
        for y in (-0.17, 0.17):
            tube_ring(bm, 0, y - 0.03, 0, 0.278, 0.015, 0.06, 1, 20)
        cyl(bm, 0.12, 0.31, 0, 0.05, 0.05, 0.04, 1, 10)
    one("boat_drum", drum, ("cap", "coping"), 50)


if __name__ == "__main__":
    for f in (robot, beach, crate, relay, boat):
        f()
