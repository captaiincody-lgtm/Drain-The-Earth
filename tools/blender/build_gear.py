"""Builds the robot's gear and the big moving props as models/*.glb (Wind Waker style, chunky and round):

  tank_0..tank_7   the back tanks (Water Bottle .. Pocket Dimension Tank): each replaces the shell of its
                   exported tank, in the same place; the water gauge (TK.fill) and the swirl stay the game's own
  tool_1..tool_8   the pump tools (Squeeze Bulb .. Gravity Gauntlet): the moving parts (TL.spin, TL.crank,
                   TL.squash) stay the game's own and turn inside these
  rb_arm, rb_socket  the robot's jointed arm (shoulder down to the cuff) and its shoulder socket
  field_pump       the field pump (a pontoon with a motor, a riser pipe and a sight glass)
  pirate_ship, ship_prop   the supply ship and one of its propellers

Run:  python3 tools/blender/build_gear.py [name ...]      (needs `pip install bpy`)
Coordinates are given in Godot space (x, y, z); g2b maps them to Blender's.
"""
import math
import os
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import export, merge_bm, obj_from_bm, place, reset, smooth
from build_stages import g2b

TAU = math.tau


class Mats:
    """material slots by name, in the order they're first used"""
    def __init__(self):
        self.names = []

    def __call__(self, nm):
        if nm not in self.names:
            self.names.append(nm)
        return self.names.index(nm)


def build(name, fn, angle=40, recalc=True):
    reset()
    bm = bmesh.new()
    M = Mats()
    fn(bm, M)
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    ob = obj_from_bm(bm, name, M.names)
    smooth(ob, angle)
    export(ob, name + ".glb")


# ------------------------------------------------------------------ shape helpers (Godot space)
def rot_x(a):
    return lambda p: (p[0], p[1] * math.cos(a) - p[2] * math.sin(a), p[1] * math.sin(a) + p[2] * math.cos(a))


def rot_y(a):
    return lambda p: (p[0] * math.cos(a) + p[2] * math.sin(a), p[1], -p[0] * math.sin(a) + p[2] * math.cos(a))


def rot_z(a):
    return lambda p: (p[0] * math.cos(a) - p[1] * math.sin(a), p[0] * math.sin(a) + p[1] * math.cos(a), p[2])


AXIS = {"y": lambda r, h, a: (r * math.cos(a), h, r * math.sin(a)),
        "z": lambda r, h, a: (r * math.cos(a), r * math.sin(a), h),
        "x": lambda r, h, a: (h, r * math.cos(a), r * math.sin(a))}


def lathe(bm, c, prof, mi, segs=20, axis="y", closed=False, xf=None):
    """a surface of revolution: prof is [(radius, height along the axis)], around the axis through c.
    Ends with radius 0 close to a point; closed=True joins the last profile point to the first (a ring)."""
    b = bmesh.new()
    rings = []
    for r, h in prof:
        row = []
        for q in range(segs):
            a = q / segs * TAU
            p = AXIS[axis](r, h, a)
            if xf:
                p = xf(p)
            row.append(b.verts.new(g2b(c[0] + p[0], c[1] + p[1], c[2] + p[2])))
        rings.append(row)
    n = len(rings)
    for k in range(n if closed else n - 1):
        A, B = rings[k], rings[(k + 1) % n]
        for q in range(segs):
            vs = [A[q], A[(q + 1) % segs], B[(q + 1) % segs], B[q]]
            if len(set(vs)) == 4:
                try:
                    b.faces.new(vs)
                except ValueError:
                    pass
    bmesh.ops.remove_doubles(b, verts=b.verts[:], dist=1e-5)
    merge_bm(bm, b, mi)


def disc(r, h0, h1, bev=0.15):
    """a lathe profile for a short solid cylinder with softened rims"""
    e = min(bev * r, (h1 - h0) * 0.35)
    return [(0, h0), (r - e, h0), (r, h0 + e), (r, h1 - e), (r - e, h1), (0, h1)]


def ring(r, h, w, t):
    """a closed lathe profile for a band: radius r (inside), height h (centre), width w, thickness t"""
    return [(r, h - w / 2), (r + t * 0.7, h - w / 2), (r + t, h - w / 4), (r + t, h + w / 4), (r + t * 0.7, h + w / 2), (r, h + w / 2)]


def rbox(bm, mn, mx, bev, mi, xf=None, segs=2):
    """a rounded box between Godot corners, optionally moved by xf (a function on Godot points)"""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    c = (Vector(mn) + Vector(mx)) / 2
    s = Vector(mx) - Vector(mn)
    place(b, Matrix.Diagonal((s.x, s.z, s.y, 1)))
    if bev > 0:
        bmesh.ops.bevel(b, geom=b.edges[:] + b.verts[:], offset=min(bev, min(s) * 0.45), segments=segs, affect="EDGES", profile=0.5)
    for v in b.verts:  # back to Godot space, add the centre, transform, and over to Blender again
        gx, gy, gz = v.co.x, v.co.z, -v.co.y
        p = (gx + c.x, gy + c.y, gz + c.z)
        if xf:
            p = xf(p)
        v.co = g2b(*p)
    merge_bm(bm, b, mi)


def tube(bm, pts, r, mi, sides=8, caps=True):
    """a tube through Godot points"""
    b = bmesh.new()
    P = [g2b(*p) for p in pts]
    rings = []
    prev = None
    for k, p in enumerate(P):
        d = (P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]).normalized()
        if prev is None:
            up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            s1 = d.cross(up).normalized()
        else:  # carry the frame along so the tube doesn't twist
            s1 = (prev - d * prev.dot(d)).normalized()
        prev = s1
        s2 = d.cross(s1).normalized()
        rings.append([b.verts.new(p + (s1 * math.cos(a) + s2 * math.sin(a)) * r) for a in [q / sides * TAU for q in range(sides)]])
    for k in range(len(rings) - 1):
        for q in range(sides):
            b.faces.new((rings[k][q], rings[k][(q + 1) % sides], rings[k + 1][(q + 1) % sides], rings[k + 1][q]))
    if caps:
        b.faces.new(rings[0])
        b.faces.new(rings[-1])
    merge_bm(bm, b, mi)


def ball(bm, c, r, mi, segs=12, sy=1.0):
    prof = [(r * math.sin(t / 8 * math.pi), -r * sy * math.cos(t / 8 * math.pi)) for t in range(9)]
    lathe(bm, c, prof, mi, segs)


def bez(a, b, c, n=8):
    """points along a quadratic curve a → c, pulled toward b"""
    out = []
    for i in range(n + 1):
        t = i / n
        out.append(tuple((1 - t) ** 2 * a[k] + 2 * (1 - t) * t * b[k] + t * t * c[k] for k in range(3)))
    return out


# ------------------------------------------------------------------ the back tanks (tankG local space)
def tank_0(bm, M):  # Water Bottle: a glass bottle (the blue fill shows through), a blue cap, two straps
    lathe(bm, (0, 0, -0.1), [(0, 0.14), (0.078, 0.14), (0.09, 0.155), (0.092, 0.33), (0.08, 0.38), (0.05, 0.42), (0.042, 0.44), (0.042, 0.465), (0, 0.465)], M("glass"), 24)
    lathe(bm, (0, 0, -0.1), disc(0.048, 0.455, 0.515), M("cap"), 16)
    for y in (0.465, 0.48, 0.495):
        lathe(bm, (0, 0, -0.1), ring(0.046, y, 0.008, 0.006), M("cap"), 16, closed=True)
    for y in (0.19, 0.345):
        lathe(bm, (0, 0, -0.1), ring(0.091, y, 0.03, 0.014), M("strap"), 24, closed=True)


def tank_1(bm, M):  # Canteen: a round canvas-covered canteen with a seam, a cap on a chain, a gauge strip
    c = (0, 0.3, -0.04)
    lathe(bm, c, [(0, -0.046), (0.1, -0.042), (0.145, -0.03), (0.158, -0.012), (0.158, 0.012), (0.145, 0.03), (0.1, 0.042), (0, 0.046)], M("olive"), 28, axis="z")
    lathe(bm, c, [(0.152, -0.01), (0.168, -0.008), (0.172, 0), (0.168, 0.008), (0.152, 0.01)], M("steel"), 28, axis="z", closed=True)
    lathe(bm, (0, 0, -0.04), [(0, 0.44), (0.028, 0.44), (0.03, 0.5), (0, 0.5)], M("steel"), 12)
    lathe(bm, (0, 0, -0.04), disc(0.04, 0.495, 0.545), M("strap"), 14)
    tube(bm, bez((0.035, 0.52, -0.04), (0.1, 0.5, -0.02), (0.07, 0.45, -0.02), 6), 0.006, M("steel"), 5)
    rbox(bm, (-0.05, 0.165, -0.095), (0.05, 0.435, -0.083), 0.01, M("strap"))
    rbox(bm, (-0.17, 0.27, -0.03), (0.17, 0.33, 0.0), 0.012, M("canvas"))  # the strap it hangs from


def tank_2(bm, M):  # Jerry Can: rounded red can, a raised frame on the back, three handles, a spout
    rbox(bm, (-0.17, 0.04, -0.16), (0.17, 0.48, 0.0), 0.035, M("jerry"), segs=3)
    for a, b in (((-0.155, 0.06), (0.155, 0.085)), ((-0.155, 0.435), (0.155, 0.46)), ((-0.155, 0.06), (-0.13, 0.46)), ((0.13, 0.06), (0.155, 0.46))):
        rbox(bm, (a[0], a[1], -0.172), (b[0], b[1], -0.155), 0.006, M("jerry"))
    rbox(bm, (-0.05, 0.085, -0.168), (0.05, 0.415, -0.158), 0.006, M("strap"))
    for x in (-0.09, 0.0, 0.09):
        rbox(bm, (x - 0.018, 0.47, -0.065), (x + 0.018, 0.545, -0.035), 0.008, M("jerry"))
    rbox(bm, (-0.125, 0.535, -0.07), (0.125, 0.575, -0.03), 0.015, M("jerry"))
    lathe(bm, (-0.12, 0, -0.12), [(0, 0.47), (0.032, 0.47), (0.032, 0.53), (0, 0.53)], M("strap"), 12)
    lathe(bm, (-0.12, 0, -0.12), disc(0.04, 0.52, 0.56), M("pail_band"), 12)


def tank_3(bm, M):  # Scuba Tank: twin yellow cylinders, black bands, a chrome manifold, a glass gauge tube
    for x in (-0.1, 0.1):
        lathe(bm, (x, 0, -0.1), [(0, 0.02), (0.075, 0.02), (0.09, 0.04), (0.092, 0.56), (0.082, 0.63), (0.055, 0.67), (0.03, 0.685), (0, 0.69)], M("scuba"), 22)
        for y in (0.15, 0.47):
            lathe(bm, (x, 0, -0.1), ring(0.091, y, 0.04, 0.014), M("strap"), 22, closed=True)
    rbox(bm, (-0.14, 0.665, -0.13), (0.14, 0.71, -0.07), 0.015, M("chrome"))
    lathe(bm, (0, 0, -0.1), [(0, 0.7), (0.02, 0.7), (0.02, 0.74), (0, 0.74)], M("chrome"), 10)
    lathe(bm, (0, 0, -0.1), disc(0.05, 0.735, 0.76), M("roof_a"), 16)
    lathe(bm, (0, 0, -0.2), [(0.03, 0.12), (0.032, 0.34), (0.03, 0.56)], M("glass"), 14)
    for y in (0.115, 0.555):
        lathe(bm, (0, 0, -0.2), disc(0.038, y - 0.015, y + 0.015), M("chrome"), 14)


def tank_4(bm, M):  # Keg: a bulging steel keg with two chrome rolling rings, a coupler on top
    lathe(bm, (0, 0, -0.2), [(0, 0.02), (0.17, 0.02), (0.19, 0.035), (0.198, 0.07), (0.21, 0.28), (0.198, 0.49), (0.19, 0.525), (0.17, 0.54), (0, 0.54)], M("steel"), 28)
    for y in (0.08, 0.48):
        lathe(bm, (0, 0, -0.2), ring(0.198, y, 0.04, 0.02), M("chrome"), 28, closed=True)
    for k in range(3):  # little handle slots near the top
        a = k / 3 * TAU + 0.3
        rbox(bm, (-0.03, 0.5, -0.004), (0.03, 0.53, 0.004), 0.003, M("strap"), xf=lambda p, a=a: (p[0] * math.cos(a) + 0.17 * math.sin(a), p[1], -0.2 + 0.17 * math.cos(a) - p[0] * math.sin(a)))
    lathe(bm, (0, 0, -0.2), disc(0.05, 0.53, 0.6), M("strap"), 14)
    tube(bm, [(0, 0.6, -0.2), (0, 0.63, -0.2), (0.07, 0.63, -0.2)], 0.012, M("roof_a"), 6)
    rbox(bm, (-0.05, 0.09, -0.415), (0.05, 0.47, -0.4), 0.008, M("strap"))


def tank_5(bm, M):  # Barrel Pack: a blue drum with rolled hoops, a black lid rim, a cream bung, straps
    c = (0, 0, -0.23)
    lathe(bm, c, [(0, 0), (0.2, 0), (0.222, 0.015), (0.23, 0.05), (0.24, 0.4), (0.23, 0.75), (0.222, 0.785), (0.2, 0.8), (0, 0.8)], M("drum"), 28)
    for y in (0.27, 0.53):
        lathe(bm, c, ring(0.236, y, 0.035, 0.016), M("drum"), 28, closed=True)
    lathe(bm, c, ring(0.205, 0.79, 0.03, 0.025), M("strap"), 28, closed=True)
    lathe(bm, (-0.1, 0, -0.2), disc(0.045, 0.79, 0.83), M("coping"), 12)
    rbox(bm, (-0.05, 0.05, -0.483), (0.05, 0.73, -0.465), 0.008, M("strap"))
    for x in (-0.14, 0.14):  # shoulder straps over the top, to the robot's back
        rbox(bm, (x - 0.03, 0.2, -0.012), (x + 0.03, 0.7, 0.008), 0.008, M("canvas"))


def tank_6(bm, M):  # Tanker Pack: a silver capsule lying fore-and-aft, a red band, saddles, a catwalk, a hatch
    c = (0, 0.42, 0)
    lathe(bm, c, [(0, -0.01), (0.19, -0.01), (0.215, -0.03), (0.222, -0.06), (0.222, -0.77), (0.21, -0.83), (0.15, -0.9), (0.08, -0.925), (0, -0.93)], M("tanker"), 28, axis="z")
    lathe(bm, c, [(0.218, -0.45), (0.232, -0.445), (0.235, -0.42), (0.232, -0.395), (0.218, -0.39)], M("roof_a"), 28, axis="z", closed=True)
    for z in (-0.16, -0.66):
        rbox(bm, (-0.18, 0.12, z - 0.035), (0.18, 0.24, z + 0.035), 0.015, M("strap"))
    rbox(bm, (-0.045, 0.632, -0.74), (0.045, 0.652, -0.08), 0.006, M("strap"))
    lathe(bm, (-0.1, 0, -0.22), disc(0.04, 0.6, 0.66), M("chrome"), 14)
    for z in (-0.12, -0.72):  # a ladder rung each end of the catwalk
        tube(bm, [(-0.05, 0.65, z), (-0.05, 0.69, z), (0.05, 0.69, z), (0.05, 0.65, z)], 0.007, M("chrome"), 5)


def tank_7(bm, M):  # Pocket Dimension Tank: a starry-dark box, chrome bands and corners, a porthole for the swirl
    rbox(bm, (-0.14, 0.18, -0.22), (0.14, 0.46, 0.0), 0.04, M("void"), segs=3)
    for y in (0.2, 0.44):
        rbox(bm, (-0.147, y - 0.014, -0.227), (0.147, y + 0.014, 0.004), 0.008, M("chrome"))
    for sx in (-1, 1):
        rbox(bm, (sx * 0.14 - 0.012, 0.215, -0.225), (sx * 0.14 + 0.012, 0.425, -0.205), 0.005, M("void_glow"))
    lathe(bm, (0, 0.32, 0), [(0.085, -0.232), (0.108, -0.236), (0.118, -0.226), (0.11, -0.218), (0.085, -0.22)], M("chrome"), 24, axis="z", closed=True)
    lathe(bm, (0, 0, -0.11), disc(0.03, 0.455, 0.49), M("chrome"), 12)


# ------------------------------------------------------------------ the pump tools (tool local: the hand at y -.54)
def hose(bm, M):
    tube(bm, [(-0.1, -0.03, 0), (-0.1, -0.25, 0), (-0.1, -0.47, 0)], 0.022, M("strap"), 8)


def tool_1(bm, M):  # Squeeze Bulb: a chrome collar and a tapered black nozzle (the red bulb is the game's)
    hose(bm, M)
    lathe(bm, (0, 0, 0), [(0, -0.555), (0.07, -0.555), (0.085, -0.535), (0.085, -0.505), (0.07, -0.49), (0, -0.49)], M("chrome"), 18)
    lathe(bm, (0, 0, 0), [(0, -0.92), (0.012, -0.92), (0.022, -0.86), (0.036, -0.79), (0.04, -0.77), (0, -0.77)], M("strap"), 12)


def tool_2(bm, M):  # Crank Pump: a steel barrel with bands, a black nozzle (the crank is the game's)
    hose(bm, M)
    lathe(bm, (0, 0, 0), disc(0.095, -0.565, -0.505), M("strap"), 18)
    lathe(bm, (0, 0, 0), [(0, -0.825), (0.07, -0.825), (0.087, -0.805), (0.087, -0.56), (0.075, -0.54), (0, -0.54)], M("pump_body"), 20)
    for y in (-0.6, -0.77):
        lathe(bm, (0, 0, 0), ring(0.086, y, 0.02, 0.012), M("strap"), 20, closed=True)
    lathe(bm, (0, 0, 0), [(0, -0.93), (0.02, -0.93), (0.03, -0.87), (0.045, -0.82), (0, -0.82)], M("strap"), 12)
    lathe(bm, (0, 0, 0), ring(0.02, -0.925, 0.012, 0.01), M("chrome"), 12, closed=True)


def tool_3(bm, M):  # Bilge Pump: a yellow ribbed housing on a black strainer base with slots and chrome feet
    hose(bm, M)
    lathe(bm, (0, 0, 0), disc(0.1, -0.605, -0.54), M("strap"), 20)
    lathe(bm, (0, 0, 0), [(0, -0.845), (0.1, -0.845), (0.106, -0.82), (0.104, -0.63), (0.09, -0.6), (0, -0.6)], M("bilge"), 22)
    for y in (-0.67, -0.73, -0.79):
        lathe(bm, (0, 0, 0), ring(0.103, y, 0.014, 0.01), M("bilge_dark"), 22, closed=True)
    lathe(bm, (0, 0, 0), disc(0.112, -0.915, -0.84), M("strap"), 22)
    for k in range(8):
        a = k / 8 * TAU
        rbox(bm, (-0.012, -0.9, 0.105), (0.012, -0.86, 0.118), 0.004, M("chrome"), xf=rot_y(a))
    for k in range(3):
        a = k / 3 * TAU + 0.5
        tube(bm, [(math.cos(a) * 0.08, -0.91, math.sin(a) * 0.08), (math.cos(a) * 0.095, -0.95, math.sin(a) * 0.095)], 0.012, M("chrome"), 6)


def tool_4(bm, M):  # Fire Nozzle: a red coupling with lugs, a brass nozzle with grip rings, a chrome bail
    hose(bm, M)
    lathe(bm, (0, 0, 0), [(0, -0.6), (0.068, -0.6), (0.078, -0.585), (0.078, -0.525), (0.068, -0.51), (0, -0.51)], M("firered"), 20)
    for k in range(3):
        rbox(bm, (-0.015, -0.585, 0.07), (0.015, -0.545, 0.098), 0.006, M("firered"), xf=rot_y(k / 3 * TAU))
    lathe(bm, (0, 0, 0), [(0, -0.605), (0.066, -0.605), (0.06, -0.65), (0.064, -0.685), (0.05, -0.705), (0.044, -0.77), (0.034, -0.83), (0.03, -0.845), (0, -0.845)], M("brass"), 20)
    for y in (-0.655, -0.69):
        lathe(bm, (0, 0, 0), ring(0.058, y, 0.014, 0.012), M("strap"), 20, closed=True)
    tube(bm, bez((-0.075, -0.6, 0.0), (-0.16, -0.66, 0.0), (-0.07, -0.74, 0.0), 8), 0.013, M("chrome"), 6)


def tool_5(bm, M):  # Turbine Intake: a rounded open cowl with stator struts and a hub cone (the fan is the game's)
    hose(bm, M)
    lathe(bm, (0, 0, 0), [(0, -0.585), (0.05, -0.585), (0.058, -0.56), (0.05, -0.48), (0, -0.48)], M("strap"), 14)
    lathe(bm, (0, 0, 0), [(0.124, -0.755), (0.142, -0.75), (0.152, -0.73), (0.155, -0.66), (0.148, -0.6), (0.135, -0.582), (0.12, -0.585), (0.118, -0.6), (0.118, -0.74)], M("pump_body"), 28, closed=True)
    lathe(bm, (0, 0, 0), ring(0.149, -0.7, 0.03, 0.01), M("roof_a"), 28, closed=True)
    lathe(bm, (0, 0, 0), [(0, -0.59), (0.05, -0.59), (0.05, -0.62), (0.035, -0.66), (0, -0.71)], M("chrome"), 14)
    for k in range(4):
        a = k / 4 * TAU + 0.4
        tube(bm, [(math.cos(a) * 0.04, -0.6, math.sin(a) * 0.04), (math.cos(a) * 0.125, -0.595, math.sin(a) * 0.125)], 0.008, M("pump_body"), 5)


def tool_6(bm, M):  # Vortex Nozzle: a chrome cage (top cap, flared bottom ring, struts) round the spinning rings
    hose(bm, M)
    lathe(bm, (0, 0, 0), disc(0.085, -0.62, -0.575), M("strap"), 18)
    lathe(bm, (0, 0, 0), [(0, -0.635), (0.1, -0.635), (0.112, -0.62), (0.1, -0.6), (0, -0.6)], M("chrome"), 22)
    lathe(bm, (0, 0, 0), [(0.1, -0.885), (0.135, -0.88), (0.145, -0.865), (0.13, -0.85), (0.105, -0.855)], M("chrome"), 26, closed=True)
    for k in range(4):
        a = k / 4 * TAU + 0.785
        tube(bm, [(math.cos(a) * 0.105, -0.63, math.sin(a) * 0.105), (math.cos(a) * 0.15, -0.74, math.sin(a) * 0.15), (math.cos(a) * 0.12, -0.86, math.sin(a) * 0.12)], 0.011, M("chrome"), 6)
    tube(bm, [(0, -0.63, 0), (0, -0.87, 0)], 0.014, M("strap"), 6)


def tool_7(bm, M):  # Hydro-Vac: an orange ribbed canister, a black neck, a wide floor head with bristles
    hose(bm, M)
    rbox(bm, (-0.09, -0.745, -0.09), (0.09, -0.52, 0.09), 0.045, M("vac"), segs=3)
    for y in (-0.6, -0.68):
        rbox(bm, (-0.097, y - 0.012, -0.097), (0.097, y + 0.012, 0.097), 0.012, M("strap"))
    rbox(bm, (-0.1, -0.56, -0.1), (0.1, -0.525, 0.1), 0.012, M("strap"))
    lathe(bm, (0, 0, 0), [(0, -0.845), (0.03, -0.845), (0.036, -0.79), (0.045, -0.74), (0, -0.74)], M("strap"), 12)
    rbox(bm, (-0.14, -0.9, -0.058), (0.14, -0.84, 0.058), 0.022, M("strap"))
    rbox(bm, (-0.128, -0.915, -0.042), (0.128, -0.895, 0.042), 0.006, M("vac"))
    lathe(bm, (0.06, 0, 0.0), disc(0.025, -0.53, -0.505), M("roof_a"), 10)  # the power light


def tool_8(bm, M):  # Gravity Gauntlet: an armoured navy cuff, chrome rim, gold glyph strips, three prongs round the orb
    hose(bm, M)
    rbox(bm, (-0.09, -0.74, -0.09), (0.09, -0.52, 0.09), 0.045, M("gaunt"), segs=3)
    rbox(bm, (-0.102, -0.585, -0.102), (0.102, -0.545, 0.102), 0.014, M("chrome"))
    for k in range(4):
        rbox(bm, (-0.012, -0.72, 0.088), (0.012, -0.6, 0.097), 0.004, M("gold"), xf=rot_y(k / 4 * TAU))
    for k in range(3):
        a = k / 3 * TAU + 0.5
        pts = [(math.cos(a) * r, y, math.sin(a) * r) for r, y in ((0.075, -0.73), (0.1, -0.78), (0.085, -0.84), (0.05, -0.875))]
        tube(bm, pts, 0.014, M("gold"), 6)


# ------------------------------------------------------------------ the robot's jointed arm and shoulder socket
def rb_arm(bm, M):  # arm-local, built for the right arm (x mirrored for the left)
    lathe(bm, (0, 0, 0), [(0, -0.27), (0.066, -0.27), (0.071, -0.255), (0.085, -0.09), (0.08, -0.07), (0, -0.07)], M("arm_metal"), 16)
    lathe(bm, (0, 0, 0), ring(0.082, -0.1, 0.028, 0.012), M("arm_dark"), 16, closed=True)
    lathe(bm, (0, 0, 0), ring(0.072, -0.225, 0.028, 0.01), M("arm_dark"), 16, closed=True)
    ball(bm, (0, -0.29, 0), 0.076, M("arm_dark"), 14)
    lathe(bm, (0, 0, 0), [(0, -0.468), (0.08, -0.468), (0.087, -0.45), (0.072, -0.31), (0.066, -0.295), (0, -0.295)], M("arm_metal"), 16)
    rbox(bm, (-0.05, -0.07, -0.025), (0.05, 0.07, 0.025), 0.018, M("accent"), xf=lambda p: (lambda q: (q[0] + 0.06, q[1] - 0.38, q[2] + 0.04))(rot_y(0.6)(p)))
    lathe(bm, (0, 0, 0), [(0, -0.495), (0.09, -0.495), (0.1, -0.483), (0.1, -0.455), (0.09, -0.445), (0, -0.445)], M("arm_dark"), 18)


def rb_socket(bm, M):  # in the socket's own frame (centred on the cup), axis x, for the right side
    lathe(bm, (0, 0, 0), [(0, -0.05), (0.165, -0.05), (0.172, -0.035), (0.16, 0.04), (0.145, 0.05), (0, 0.05)], M("arm_dark"), 22, axis="x")
    lathe(bm, (0.05, 0, 0), [(0.115, -0.015), (0.14, -0.022), (0.162, -0.012), (0.162, 0.012), (0.14, 0.022), (0.115, 0.015)], M("arm_metal"), 24, axis="x", closed=True)
    for k in range(4):
        a = k / 4 * TAU + math.pi / 4
        ball(bm, (0.075, math.cos(a) * 0.14, math.sin(a) * 0.14), 0.021, M("arm_metal"), 8)


# ------------------------------------------------------------------ the field pump (origin at its base; floats at the waterline)
def field_pump(bm, M):
    rbox(bm, (-0.73, 0.0, -0.75), (0.73, 0.74, 0.75), 0.18, M("pontoon"), segs=3)
    rbox(bm, (-0.745, 0.46, -0.765), (0.745, 0.56, 0.765), 0.05, M("coping"))  # white stripe
    rbox(bm, (-0.66, 0.72, -0.68), (0.66, 0.8, 0.68), 0.03, M("strap"))  # deck
    rbox(bm, (-0.66, 0.8, -0.34), (-0.24, 1.22, 0.34), 0.06, M("pump_body"))  # the motor
    rbox(bm, (-0.68, 1.18, -0.36), (-0.22, 1.3, 0.36), 0.05, M("pontoon"))
    for z in (-0.2, -0.07, 0.06, 0.19):
        rbox(bm, (-0.675, 0.88, z - 0.02), (-0.655, 1.12, z + 0.02), 0.006, M("strap"))  # cooling fins
    lathe(bm, (0, 0, 0), [(0, 0.8), (0.09, 0.8), (0.07, 0.86), (0.06, 0.98), (0, 0.98)], M("chrome"), 14)  # sight-glass stand
    # the riser: up from the deck, a gooseneck over, a spout pointing down
    pipe = [(0.35, 0.8, 0.0), (0.35, 1.8, 0.0), (0.35, 2.6, 0.0)] + bez((0.35, 2.7, 0.0), (0.35, 3.15, -0.1), (0.35, 2.9, -0.55), 6)[1:] + [(0.35, 2.6, -0.62)]
    tube(bm, pipe, 0.12, M("chrome"), 14)
    for y in (0.95, 1.8):
        lathe(bm, (0.35, 0, 0), ring(0.118, y, 0.06, 0.035), M("pump_body"), 16, closed=True)
    lathe(bm, (0.35, 0, -0.62), ring(0.118, 2.6, 0.05, 0.03), M("pontoon"), 16, closed=True)
    # the intake hose over the side, down into the water
    tube(bm, [(0.55, 0.78, 0.5)] + bez((0.75, 0.9, 0.62), (0.95, 0.7, 0.7), (0.95, -0.7, 0.7), 6), 0.07, M("strap"), 10)
    # rails on posts
    for sx in (-1, 1):
        for z in (-0.6, 0.0, 0.6):
            tube(bm, [(sx * 0.62, 0.8, z), (sx * 0.62, 1.15, z)], 0.025, M("chrome"), 6)
        tube(bm, [(sx * 0.62, 1.15, -0.62), (sx * 0.62, 1.15, 0.62)], 0.03, M("chrome"), 6)
    # a life ring on the side
    lathe(bm, (-0.76, 0.42, 0.0), [(0.12, -0.03), (0.16, -0.035), (0.19, 0.0), (0.16, 0.035), (0.12, 0.03)], M("roof_a"), 20, axis="x", closed=True)
    lathe(bm, (0, 0, 0), disc(0.07, 3.0, 3.06), M("pontoon"), 10)


# ------------------------------------------------------------------ the supply ship (ship-local, before its 2.6x scale)
ST = [(-6.2, 1.85, -0.5, 1.6), (-4.5, 2.1, -0.95, 1.35), (-1.0, 2.2, -1.15, 1.15), (3.0, 2.1, -1.05, 1.15), (6.0, 1.6, -0.75, 1.3), (8.4, 0.8, -0.2, 1.5), (9.8, 0.08, 0.5, 1.75)]


def st_at(z):
    for i in range(len(ST) - 1):
        a, b = ST[i], ST[i + 1]
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            t = t * t * (3 - 2 * t)
            return [a[k] * (1 - t) + b[k] * t for k in range(4)]
    return list(ST[-1] if z > 0 else ST[0])


def hull_x(z, y):
    _, hw, ky, dy = st_at(z)
    u = min(1.0, max(0.0, (y - ky) / (dy - ky)))
    th = math.acos(1 - u)
    return hw * math.sin(th)


def pirate_ship(bm, M):
    N, P = 34, 14
    z0, z1 = ST[0][0], ST[-1][0]
    b = bmesh.new()
    rows = []
    for s in range(N + 1):
        z = z0 + (z1 - z0) * s / N
        _, hw, ky, dy = st_at(z)
        row = []
        for q in range(P + 1):
            th = -math.pi / 2 + math.pi * q / P
            row.append(b.verts.new(g2b(hw * math.sin(th), ky + (dy - ky) * (1 - math.cos(th)), z)))
        rows.append(row)
    for s in range(N):
        for q in range(P):
            b.faces.new((rows[s][q], rows[s][q + 1], rows[s + 1][q + 1], rows[s + 1][q]))
    b.faces.new(list(reversed(rows[0])))
    me = bpy.data.meshes.new("h")
    b.to_mesh(me)
    b.free()
    for p in me.polygons:  # planked wood, a red stripe, a dark waterline band
        y = p.center.z
        p.material_index = M("ship_red") if 0.25 < y < 0.55 else (M("ship_dark") if y < -0.55 or 0.92 < y < 1.0 else M("ship_hull"))
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    # the deck: planks between the gunwales, a little below them
    for s in range(N):
        za, zb = z0 + (z1 - z0) * s / N, z0 + (z1 - z0) * (s + 1) / N
        a, bb = st_at(za), st_at(zb)
        d = min(a[3], bb[3]) - 0.12
        w = min(a[1], bb[1]) * 0.98
        rbox(bm, (-w, d - 0.06, za), (w, d, zb + 0.01), 0.0, M("deck"))
    # the gold rail round the gunwale
    rail = [(st_at(z0 + (z1 - z0) * s / N)[1], st_at(z0 + (z1 - z0) * s / N)[3] + 0.06, z0 + (z1 - z0) * s / N) for s in range(N + 1)]
    tube(bm, rail, 0.11, M("ship_trim"), 8)
    tube(bm, [(-p[0], p[1], p[2]) for p in rail], 0.11, M("ship_trim"), 8)
    tube(bm, [(-ST[0][1], ST[0][3] + 0.06, z0), (ST[0][1], ST[0][3] + 0.06, z0)], 0.11, M("ship_trim"), 8)
    # cannon ports with their guns poking out
    for i in range(5):
        z = -3.6 + i * 1.8
        for sx in (-1, 1):
            x = hull_x(z, 0.0)
            rbox(bm, (x - 0.08, -0.22, z - 0.3), (x + 0.04, 0.22, z + 0.3), 0.04, M("ship_dark"), xf=lambda p, sx=sx: (p[0] * sx, p[1], p[2]))
            tube(bm, [(sx * (x - 0.05), 0.0, z), (sx * (x + 0.35), 0.0, z)], 0.1, M("cannon"), 10)
    # the captain's cabin on the stern, with gold windows
    rbox(bm, (-1.75, 1.4, -6.1), (1.75, 2.8, -3.0), 0.12, M("ship_dark"))
    rbox(bm, (-1.9, 2.75, -6.25), (1.9, 2.95, -2.85), 0.06, M("ship_trim"))
    for x in (-1.1, 0.0, 1.1):
        rbox(bm, (x - 0.3, 1.8, -6.16), (x + 0.3, 2.4, -6.08), 0.05, M("gold"))
    for sx in (-1, 1):
        for z in (-5.3, -4.3):
            rbox(bm, (sx * 1.78 - 0.04, 1.85, z - 0.25), (sx * 1.78 + 0.04, 2.35, z + 0.25), 0.03, M("gold"))
    # the bowsprit
    tube(bm, [(0, 1.5, 8.8), (0, 2.4, 12.2)], 0.16, M("ship_dark"), 10)
    # masts, crow's nest, yards and billowing striped sails
    for mz, mh in ((2.0, 9.0), (-1.6, 7.5)):
        lathe(bm, (0, 0, mz), [(0, 1.0), (0.23, 1.0), (0.2, 1.0 + mh * 0.6), (0.15, 1.1 + mh), (0, 1.15 + mh)], M("ship_dark"), 12)
        top, bot = 1.1 + mh * 0.825, 1.1 + mh * 0.275
        for y in (top + 0.1, bot - 0.05):
            tube(bm, [(-2.8, y, mz + 0.25), (2.8, y, mz + 0.25)], 0.09, M("ship_dark"), 8)
        sail(bm, M, mz + 0.32, bot, top)
    lathe(bm, (0, 9.0, 2.0), [(0.2, -0.3), (0.55, -0.3), (0.62, -0.25), (0.62, 0.2), (0.55, 0.25), (0.5, 0.25), (0.5, -0.2), (0.2, -0.2)], M("ship_dark"), 16, closed=True)
    # the flag: a smiling water drop on black
    rbox(bm, (-0.03, 10.1, 2.15), (0.03, 11.1, 3.75), 0.02, M("cannon"))
    ball(bm, (0, 10.52, 2.95), 0.26, M("drop_blue"), 12, 1.0)
    lathe(bm, (0, 0, 2.95), [(0.2, 10.6), (0.12, 10.75), (0.0, 10.95)], M("drop_blue"), 12)
    # little wings with engine pods (the props spin in front of the pods)
    for sx in (-1, 1):
        rbox(bm, (1.9, 0.53, -0.15), (4.6, 0.68, 2.15), 0.06, M("sail"), xf=lambda p, sx=sx: (lambda q: (q[0] * sx, q[1], q[2]))(rot_z(0.12)(p)))
        lathe(bm, (sx * 4.6, 0.6, 0), [(0, 0.6), (0.2, 0.75), (0.3, 1.1), (0.3, 2.0), (0.22, 2.35), (0, 2.45)], M("ship_trim"), 14, axis="z")


def sail(bm, M, z, y0, y1, w=5.0, bulge=0.55):
    """a sail billowing forward (+z), in three vertical stripes"""
    cols, rows = 9, 6
    b = bmesh.new()
    grid = []
    for r in range(rows + 1):
        v = r / rows
        row = []
        for c in range(cols + 1):
            u = c / cols
            x = (u - 0.5) * w * (1 - 0.1 * (1 - v))
            bz = bulge * math.sin(u * math.pi) * math.sin(v * math.pi * 0.9 + 0.15)
            row.append(b.verts.new(g2b(x, y0 + (y1 - y0) * v, z + bz)))
        grid.append(row)
    faces = []
    for r in range(rows):
        for c in range(cols):
            faces.append((b.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c])), c))
    me = bpy.data.meshes.new("s")
    b.to_mesh(me)
    b.free()
    for i, p in enumerate(me.polygons):
        c = faces[i][1]
        p.material_index = M("ship_red") if c // 3 == 1 else M("sail")
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def ship_prop(bm, M):  # in the spinning node's frame: three blades in the x-y plane, a spinner cone
    lathe(bm, (0, 0, 0), [(0, -0.1), (0.2, -0.1), (0.16, 0.12), (0.0, 0.32)], M("ship_trim"), 14, axis="z")
    for k in range(3):
        a = k / 3 * TAU
        rbox(bm, (-0.13, 0.15, -0.03), (0.13, 1.25, 0.03), 0.03, M("ship_dark"), xf=lambda p, a=a: rot_z(a)(rot_y(0.35)(p)))
        rbox(bm, (-0.135, 1.25, -0.035), (0.135, 1.55, 0.035), 0.03, M("ship_red"), xf=lambda p, a=a: rot_z(a)(rot_y(0.35)(p)))


ALL = {f"tank_{i}": globals()[f"tank_{i}"] for i in range(8)}
ALL.update({f"tool_{i}": globals()[f"tool_{i}"] for i in range(1, 9)})
ALL.update({"rb_arm": rb_arm, "rb_socket": rb_socket, "field_pump": field_pump, "pirate_ship": pirate_ship, "ship_prop": ship_prop})

if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(ALL)):
        build(nm, ALL[nm])
