"""Builds the game's Wind Waker-style models with Blender (bpy) and exports them as .glb into models/.

Run:  python3 tools/blender/build_assets.py          (needs `pip install bpy`)

Everything is modelled in Blender's Z-up space; glTF export turns it Y-up, so Godot's
(x, y, z) = Blender (x, z, -y). Sizes and pivots match the meshes they replace in data/scene.json,
so colliders, the radio on the counter and the flames on the torches stay where they were.
Materials are only named slots; the game gives them their colours (scripts/assets.gd).
Chunky, rounded and a little wonky on purpose: bevels, flared bamboo joints, jagged thatch hems.
"""
import math
import os
import random

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh
from mathutils import Matrix, Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models")
random.seed(7)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    return m


def obj_from_bm(bm, name, mats=()):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(mat(m))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def smooth(ob, angle=50):
    for p in ob.data.polygons:
        p.use_smooth = True
    try:  # Blender 4.1+: smooth by angle as a modifier-free attribute
        ob.data.set_sharp_from_angle(angle=math.radians(angle))
    except Exception:
        pass


def bevel(ob, width=0.03, segs=2):
    m = ob.modifiers.new("bevel", "BEVEL")
    m.width = width
    m.segments = segs
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(40)


def set_colors(ob, fn):
    """per-corner colour from fn(vertex_co, poly) -> (r, g, b)"""
    me = ob.data
    if "Col" not in me.color_attributes:
        me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    ca = me.color_attributes["Col"]
    for p in me.polygons:
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            r, g, b = fn(v, p)
            ca.data[li].color = (r, g, b, 1.0)


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:  # apply modifiers first
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    return ob


def export(ob, fname):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_normals=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    print("exported", fname, len(ob.data.vertices), "verts")


def cone(r1, r2, h, segs=10, cap=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=h)
    return bm


def place(bm, m):
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def merge_bm(dst, src, mat_index=0):
    """copy src bmesh into dst with a material index"""
    me = bpy.data.meshes.new("tmp")
    src.to_mesh(me)
    src.free()
    for p in me.polygons:
        p.material_index = mat_index
    dst.from_mesh(me)
    bpy.data.meshes.remove(me)


# ------------------------------------------------------------------ bamboo pole (shared by shack and torches)
def bamboo(bm, base, top, r, joint=0.5, mi=(0, 1)):
    """a bamboo pole from base to top (Blender coords): segments with flared joint rings"""
    d = top - base
    L = d.length
    n = max(1, round(L / joint))
    seg = L / n
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    for i in range(n):
        wob = 1.0 + random.uniform(-0.05, 0.05)
        b = cone(r * wob, r * 0.94 * wob, seg * 0.92, 10, cap=False)
        place(b, rot @ Matrix.Translation((0, 0, seg * (i + 0.5))))
        place(b, Matrix.Translation(base))
        merge_bm(bm, b, mi[0])
        ring = cone(r * 1.2, r * 1.2, seg * 0.12, 10)
        place(ring, rot @ Matrix.Translation((0, 0, seg * (i + 1) - seg * 0.04)))
        place(ring, Matrix.Translation(base))
        merge_bm(bm, ring, mi[1])


# ------------------------------------------------------------------ palm: trunk, fronds, coconut
def palm():
    # trunk: 5.2 m tall, leaning +x by 1.53 m at the top (like the mesh it replaces); stacked flared cups
    bm = bmesh.new()
    N = 9
    def curve(t):
        return Vector((1.53 * t * t, 0.0, 5.2 * t))
    for i in range(N):
        t0, t1 = i / N, (i + 1) / N
        p0, p1 = curve(t0), curve(t1)
        d = p1 - p0
        r0 = 0.25 - 0.08 * t0
        c = cone(r0 * 0.92, r0 * 1.16, d.length * 1.04, 9, cap=(i == N - 1))
        rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        place(c, Matrix.Translation((p0 + p1) / 2) @ rot @ Matrix.Rotation(random.uniform(0, 1), 4, "Z"))
        merge_bm(bm, c, 0)
    trunk = obj_from_bm(bm, "palm_trunk", ["trunk"])
    smooth(trunk, 30)
    # colour: each cup darker low, lighter at its flared lip (Godot shades it with the palm shader)
    def tcol(v, p):
        z = v.z / 5.2 * N
        f = z - math.floor(z)
        k = 0.7 + 0.3 * min(1.0, f * 1.4)
        return (k, k, k)
    set_colors(trunk, tcol)
    export(trunk, "palm_trunk.glb")

    # fronds: seven big leaves and a few short ones pointing up, each a folded blade with notched edges,
    # arching out and drooping to about 1.1 m below the crown at 2.7 m out
    bm = bmesh.new()
    leaves = [(a, 2.7 * random.uniform(0.9, 1.08), 1.0) for a in [i / 7 * math.tau + random.uniform(-0.2, 0.2) for i in range(7)]]
    leaves += [(i / 3 * math.tau + 0.5, 1.3, -0.6) for i in range(3)]
    for ang, L, droop in leaves:
        d = Vector((math.cos(ang), math.sin(ang), 0))
        side = Vector((-d.y, d.x, 0))
        S = 14
        rows = []
        for s in range(S + 1):
            u = s / S
            c = d * (u * L) + Vector((0, 0, 0.5 * u * L / 2.7 - 1.6 * u * u * droop * L / 2.7))
            w = 0.62 * (L / 2.7) * math.sin(math.pi * min(u * 1.08, 1.0)) ** 0.7
            notch = 1.0 if s % 2 == 0 else 0.6
            fold = 0.09 * w
            rows.append((c + side * w * notch - Vector((0, 0, fold)), c + Vector((0, 0, 0.02)), c - side * w * notch - Vector((0, 0, fold))))
        vs = [[bm.verts.new(p) for p in row] for row in rows]
        for s in range(S):
            for k in range(2):
                bm.faces.new((vs[s][k], vs[s][k + 1], vs[s + 1][k + 1], vs[s + 1][k]))
    fr = obj_from_bm(bm, "palm_fronds", ["frond"])
    smooth(fr, 60)
    def fcol(v, p):
        r = math.hypot(v.x, v.y)
        tip = min(1.0, max(0.0, (r - 1.7) / 1.0))
        return (1.0 + 0.25 * tip, 1.0 + 0.1 * tip, 1.0 - 0.45 * tip)  # tips sun-bleached yellow
    set_colors(fr, fcol)
    export(fr, "palm_fronds.glb")

    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.17)
    co = obj_from_bm(bm, "coconut", ["coconut"])
    smooth(co)
    export(co, "coconut.glb")


# ------------------------------------------------------------------ rock: a rounded, lumpy boulder
def rock():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.8)
    for v in bm.verts:
        n = v.co.normalized()
        k = 1.0 + 0.22 * noise.noise(n * 1.3 + Vector((3.1, 1.7, 0.4))) + 0.07 * noise.noise(n * 3.2)
        v.co = n * 0.8 * k
        v.co.z *= 0.78
    ob = obj_from_bm(bm, "rock", ["rock"])
    smooth(ob, 70)
    # (never past the old rock's ±0.93 m, so its colliders still fit)
    s = 0.92 / max(max(abs(v.co.x), abs(v.co.y), abs(v.co.z)) for v in ob.data.vertices)
    ob.scale = (s, s, s)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.transform_apply(scale=True)
    export(ob, "rock.glb")


# ------------------------------------------------------------------ boardwalk plank
def plank():
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    place(bm, Matrix.Diagonal((3.12, 0.46, 0.12, 1)) @ Matrix.Translation((0, 0, 0.5)))
    # a little warp and sag, so the deck isn't ruler-straight
    for v in bm.verts:
        v.co.z -= 0.02 * (1 - (v.co.x / 1.56) ** 2)
        v.co.y += 0.015 * math.sin(v.co.x * 1.7)
    ob = obj_from_bm(bm, "plank", ["wood"])
    bevel(ob, 0.035, 2)
    ob = join([ob], "plank")
    smooth(ob, 35)
    export(ob, "plank.glb")


# ------------------------------------------------------------------ tiki torch (pole + woven cup; the flame stays the game's)
def torch():
    bm = bmesh.new()
    bamboo(bm, Vector((0, 0, 0)), Vector((0, 0, 2.6)), 0.085, 0.55, (0, 1))
    cup = cone(0.11, 0.24, 0.46, 12, cap=True)
    place(cup, Matrix.Translation((0, 0, 2.78)))
    merge_bm(bm, cup, 2)
    for z in (2.62, 2.8, 2.96):  # rope bands round the cup
        band = cone(0.13 + (z - 2.55) * 0.28, 0.13 + (z - 2.55) * 0.28, 0.05, 12)
        place(band, Matrix.Translation((0, 0, z)))
        merge_bm(bm, band, 3)
    ob = obj_from_bm(bm, "torch", ["bamboo", "bamboo_ring", "wood_dark", "rope"])
    smooth(ob, 40)
    export(ob, "torch.glb")


# ------------------------------------------------------------------ the shack
def shack():
    bm = bmesh.new()
    # four bamboo posts (Godot (±2.4, ±2) → Blender (±2.4, ∓2)), 3.4 m
    for x in (-2.4, 2.4):
        for y in (-2.0, 2.0):
            bamboo(bm, Vector((x, y, 0)), Vector((x, y, 3.45)), 0.19, 0.6, (0, 1))
    # cross beams under the roof
    for (a, b) in [((-2.4, -2, 3.15), (2.4, -2, 3.15)), ((-2.4, 2, 3.15), (2.4, 2, 3.15)), ((-2.4, -2, 3.25), (-2.4, 2, 3.25)), ((2.4, -2, 3.25), (2.4, 2, 3.25))]:
        bamboo(bm, Vector(a) - (Vector(b) - Vector(a)).normalized() * 0.3, Vector(b) + (Vector(b) - Vector(a)).normalized() * 0.3, 0.1, 0.9, (0, 1))
    # the counter at Godot z = -2.1 (Blender y = +2.1): a slatted front, top board 1.1–1.25 m
    body = bmesh.new()
    bmesh.ops.create_cube(body, size=1.0)
    place(body, Matrix.Translation((0, 2.1, 0.55)) @ Matrix.Diagonal((5.5, 1.1, 1.1, 1)))
    merge_bm(bm, body, 2)
    nslat = 11
    for i in range(nslat):
        sl = bmesh.new()
        bmesh.ops.create_cube(sl, size=1.0)
        x = -2.75 + (i + 0.5) * 5.5 / nslat
        place(sl, Matrix.Translation((x, 2.68, 0.55 + random.uniform(-0.02, 0.02))) @ Matrix.Diagonal((5.5 / nslat * 0.86, 0.08, 1.08, 1)))
        merge_bm(bm, sl, 3 if i % 2 else 4)
    top = bmesh.new()
    bmesh.ops.create_cube(top, size=1.0)
    place(top, Matrix.Translation((0, 2.1, 1.175)) @ Matrix.Diagonal((6.0, 1.5, 0.15, 1)))
    merge_bm(bm, top, 4)
    # the roof: two thatch tiers, each a cone whose hem is cut into jagged tufts, and a top knot
    def tier(r_lo, z_lo, r_hi, z_hi, segs, mi, jag):
        t = bmesh.new()
        ring_lo, ring_hi = [], []
        for i in range(segs):
            a = i / segs * math.tau
            dz = -jag if i % 2 == 0 else 0.0
            rr = r_lo * (1.0 + (0.04 if i % 2 == 0 else 0.0))
            ring_lo.append(t.verts.new((math.cos(a) * rr, math.sin(a) * rr, z_lo + dz + random.uniform(-0.04, 0.04))))
            ring_hi.append(t.verts.new((math.cos(a) * r_hi, math.sin(a) * r_hi, z_hi)))
        for i in range(segs):
            j = (i + 1) % segs
            t.faces.new((ring_lo[i], ring_lo[j], ring_hi[j], ring_hi[i]))
        if r_hi < 0.05:
            bmesh.ops.pointmerge(t, verts=ring_hi, merge_co=Vector((0, 0, z_hi)))
        else:
            t.faces.new(list(reversed(ring_hi)))
        # thickness, so the hem reads from below
        bmesh.ops.solidify(t, geom=t.faces[:], thickness=0.12)
        merge_bm(bm, t, mi)
    tier(5.0, 3.1, 2.7, 4.55, 32, 5, 0.32)
    tier(3.35, 4.2, 0.0, 6.0, 24, 6, 0.26)
    knot = cone(0.28, 0.05, 0.5, 8)
    place(knot, Matrix.Translation((0, 0, 6.05)))
    merge_bm(bm, knot, 6)
    # the dark underside of the thatch
    under = bmesh.new()
    bmesh.ops.create_circle(under, cap_ends=True, segments=32, radius=4.85)
    place(under, Matrix.Translation((0, 0, 3.3)))
    merge_bm(bm, under, 7)
    ob = obj_from_bm(bm, "shack", ["bamboo", "bamboo_ring", "wood_dark", "wood", "wood_light", "thatch", "thatch_light", "thatch_dark"])
    smooth(ob, 35)
    export(ob, "shack.glb")


if __name__ == "__main__":
    for f in (palm, rock, plank, torch, shack):
        reset()
        f()
