"""Builds the last of the props as models/*.glb (Wind Waker style):

  zip_deck, zip_pulley, zip_trolley, slide_arch   the zip-line towers' top deck and pulley, the trolley, the
                                                  cliff slide's entrance arch
  beach_crab, gull_body, gull_head, gull_wing     the beach crabs and gulls
  pet_crab_shell, pet_claw, pet_leg, pet_slug_body, pet_slug_head   Clawdia and Slimothy (moving parts kept)
  in_arm, in_leg                                  the interns' and visitors' arm and leg (with the robot's
                                                  rounded torso, head, boots and hands, by geometry swap)
  acc_*                                           the visitors' things: Grandma's hair, glasses, shawl, yarn
                                                  and cane; the Professor's lab coat, goggles and hair; the
                                                  DJ's headphones, boombox and shades; the mail carrier's cap
                                                  and bag; Uncle Bolt's shirt and tie and his Heli-brella
  hatch_door, alien_pedestal, ufo_saucer, alien_bottle_frame   the ending's hatch, button pedestal and UFO;
                                                  the alien message bottle's metal frame
  post_cap, lantern_frame, planter, bench         the boardwalk's post caps, lanterns, planters and benches
  rb_lamp, hat_*                                  the robot's headlamp housings and his six hats
  secret_chest, secret_gem                        the hidden secrets' little chests and gems
  vent_chimney, radio_body                        the hydrothermal vents' chimneys; the shack's radio

Run:  python3 tools/blender/build_misc.py [name ...]      (needs `pip install bpy`)
"""
import math
import os
import sys

import bpy  # (first: it makes bmesh and mathutils importable)
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_assets import merge_bm
from build_gear import ball, bez, build, disc, lathe, rbox, ring, rot_x, rot_y, rot_z, tube
from build_sea import cone, fan, scale
from build_stages import g2b

TAU = math.tau


def move(dx, dy, dz, then=None):
    def f(p):
        q = then(p) if then else p
        return (q[0] + dx, q[1] + dy, q[2] + dz)
    return f


def slab(bm, pts, th, mi):
    """a flat plate through Godot points (in the x-y plane of its own), thickness th along z"""
    b = bmesh.new()
    a = [b.verts.new(g2b(p[0], p[1], p[2] + th / 2)) for p in pts]
    c = [b.verts.new(g2b(p[0], p[1], p[2] - th / 2)) for p in pts]
    b.faces.new(a)
    b.faces.new(list(reversed(c)))
    n = len(pts)
    for i in range(n):
        b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
    merge_bm(bm, b, mi)


# ------------------------------------------------------------------ rides
def zip_deck(bm, M):  # tower-local, at the deck (y = 0 is the deck's centre; 2.8 x 0.25 x 2.8)
    for k in range(7):  # boards
        z = -1.4 + 0.2 + k * 0.4
        rbox(bm, (-1.42, -0.12, z - 0.19), (1.42, 0.13, z + 0.19), 0.03, M("wood" if k % 2 else "wood_light"))
    for x in (-1.25, 1.25):
        rbox(bm, (x - 0.08, -0.32, -1.4), (x + 0.08, -0.12, 1.4), 0.02, M("wood_dark"))
    for sx in (-1, 1):  # corner posts, and rails along the two sides (the ends stay open for the line)
        for sz in (-1, 1):
            rbox(bm, (sx * 1.32 - 0.07, 0.1, sz * 1.32 - 0.07), (sx * 1.32 + 0.07, 1.15, sz * 1.32 + 0.07), 0.025, M("wood_dark"))
            lathe(bm, (sx * 1.32, 0, sz * 1.32), [(0, 1.15), (0.1, 1.15), (0.11, 1.2), (0.0, 1.27)], M("roof_a"), 8)
        for y in (0.6, 1.08):
            rbox(bm, (sx * 1.32 - 0.04, y - 0.04, -1.3), (sx * 1.32 + 0.04, y + 0.04, 1.3), 0.015, M("wood"))
    # a pennant flag on one post
    tube(bm, [(-1.32, 1.2, -1.32), (-1.32, 2.2, -1.32)], 0.03, M("wood_dark"), 6)
    slab(bm, [(-1.32, 2.15, -1.32), (-0.7, 1.95, -1.32), (-1.32, 1.75, -1.32)], 0.02, M("flag"))
    # a rope coil and a "hold on!" crate
    lathe(bm, (1.0, 0.13, -1.0), [(0.12, 0.0), (0.24, 0.0), (0.26, 0.06), (0.24, 0.12), (0.12, 0.12), (0.1, 0.06)], M("rope"), 14, closed=True)
    rbox(bm, (0.75, 0.13, 0.65), (1.15, 0.5, 1.05), 0.03, M("crate"))


def zip_pulley(bm, M):  # a spoked pulley wheel (axis y, like the cylinder it replaces: r .55, .25 thick)
    lathe(bm, (0, 0, 0), [(0.42, -0.125), (0.55, -0.125), (0.56, -0.1), (0.5, 0.0), (0.56, 0.1), (0.55, 0.125), (0.42, 0.125), (0.4, 0.0)], M("chrome"), 28, closed=True)
    lathe(bm, (0, 0, 0), disc(0.12, -0.15, 0.15), M("roof_a"), 14)
    for k in range(6):
        a = k / 6 * TAU
        tube(bm, [(math.cos(a) * 0.1, 0, math.sin(a) * 0.1), (math.cos(a) * 0.42, 0, math.sin(a) * 0.42)], 0.03, M("roof_a"), 6)


def zip_trolley(bm, M):  # the old box .3 x .32 x .7, wheels at y .2, a bar at -0.5 on two struts
    rbox(bm, (-0.16, -0.1, -0.36), (0.16, 0.26, 0.36), 0.06, M("flag"), segs=3)
    rbox(bm, (-0.17, 0.0, -0.37), (0.17, 0.05, 0.37), 0.02, M("strap"))
    for z in (-0.22, 0.22):
        lathe(bm, (0, 0.2, z), [(0.1, -0.06), (0.14, -0.06), (0.15, -0.04), (0.11, 0.0), (0.15, 0.04), (0.14, 0.06), (0.1, 0.06)], M("chrome"), 18, axis="x", closed=True)
        lathe(bm, (0, 0.2, z), disc(0.06, -0.075, 0.075), M("strap"), 10, axis="x")
    for sd in (-0.4, 0.4):
        tube(bm, [(sd * 0.3, -0.08, 0), (sd, -0.5, 0)], 0.025, M("strap"), 6)
    tube(bm, [(-0.45, -0.5, 0), (0.45, -0.5, 0)], 0.035, M("chrome"), 8)
    for sd in (-1, 1):  # rubber grips
        lathe(bm, (sd * 0.32, -0.5, 0), [(0.0, -0.1), (0.05, -0.1), (0.055, 0.0), (0.05, 0.1), (0.0, 0.1)], M("roof_a"), 10, axis="x")


def slide_arch(bm, M):  # node-local: x along the slide's side, z along its run; posts at x ±2.1
    for sx in (-1, 1):
        lathe(bm, (sx * 2.1, 0, 0), [(0.0, -0.3), (0.24, -0.3), (0.2, 0.0), (0.17, 3.0), (0.22, 3.15), (0.0, 3.25)], M("roof_a"), 12)
        for y in (0.6, 1.5, 2.4):
            lathe(bm, (sx * 2.1, 0, 0), ring(0.17, y, 0.12, 0.05), M("coping"), 12, closed=True)
    pts = [(-2.3 + 4.6 * t, 3.1 + 0.6 * math.sin(t * math.pi), 0) for t in [i / 12 for i in range(13)]]
    tube(bm, pts, 0.13, M("roof_a"), 10)
    # a wavy sign plate hanging from the arch
    top = [(-1.6 + 3.2 * t, 3.3 + 0.35 * math.sin(t * math.pi), 0.0) for t in [i / 10 for i in range(11)]]
    bot = [(1.6 - 3.2 * t, 2.45 + 0.35 * math.sin(t * math.pi) + 0.06 * math.sin(t * 18), 0.0) for t in [i / 10 for i in range(11)]]
    slab(bm, top + bot, 0.08, M("hull_bottom"))
    for k in range(5):  # white water-drop dots along the sign
        t = (k + 0.5) / 5
        ball(bm, (-1.4 + 2.8 * t, 2.62 + 0.35 * math.sin(t * math.pi), 0.06), 0.06, M("coping"), 8, 0.5)


def zip_leg(bm, M):  # a 4 m section of tower leg (origin at its foot): a white steel post, an orange collar, bolts
    lathe(bm, (0, 0, 0), [(0, 0.0), (0.17, 0.0), (0.17, 3.7), (0.0, 3.7)], M("coping"), 12)
    lathe(bm, (0, 0, 0), [(0.0, 3.7), (0.21, 3.7), (0.23, 3.78), (0.23, 3.92), (0.21, 4.0), (0.0, 4.0)], M("pontoon"), 12)
    for k in range(6):
        a = k / 6 * TAU
        ball(bm, (math.cos(a) * 0.23, 3.85, math.sin(a) * 0.23), 0.03, M("strap"), 5)


def zip_foot(bm, M):  # a concrete footing for a leg, with a base plate and four bolts (origin at ground level)
    rbox(bm, (-0.42, -0.6, -0.42), (0.42, 0.25, 0.42), 0.08, M("stone"))
    rbox(bm, (-0.3, 0.25, -0.3), (0.3, 0.31, 0.3), 0.02, M("strap"))
    for sx in (-1, 1):
        for sz in (-1, 1):
            lathe(bm, (sx * 0.2, 0, sz * 0.2), disc(0.035, 0.3, 0.37), M("chrome"), 6)


def zip_brace(bm, M):  # one side of a tower storey: an X of painted beams between two legs (1.7 apart, 4 m up)
    for a, b in (((-0.82, 0.15), (0.82, 3.85)), ((0.82, 0.15), (-0.82, 3.85))):
        tube(bm, [(a[0], a[1], 0.0), (b[0], b[1], 0.0)], 0.06, M("pontoon"), 6)
    lathe(bm, (0, 2.0, 0), disc(0.1, -0.06, 0.06), M("strap"), 8, axis="z")


def zip_beam(bm, M):  # a horizontal beam between two legs (1.8 long), with end plates
    rbox(bm, (-0.9, -0.08, -0.08), (0.9, 0.08, 0.08), 0.03, M("pontoon"))
    for x in (-0.82, 0.82):
        rbox(bm, (x - 0.03, -0.13, -0.13), (x + 0.03, 0.13, 0.13), 0.01, M("strap"))


def slide_post(bm, M):  # a 1 m slide stilt (stretched to its height in the game; origin at its foot)
    lathe(bm, (0, 0, 0), [(0, 0.0), (0.2, 0.0), (0.16, 0.08), (0.15, 1.0), (0.0, 1.0)], M("coping"), 12)


def slide_cradle(bm, M):  # a U-bracket under the chute (chute-local: x across, y up, z along; the tube centre at y = R)
    R = 1.7
    pts = [(math.sin(a) * (R + 0.08), R - math.cos(a) * (R + 0.08), 0.0) for a in [-1.75 + 3.5 * k / 12 for k in range(13)]]
    tube(bm, pts, 0.07, M("hull_trim"), 6)
    for sx in (-1.1, 1.1):
        rbox(bm, (sx - 0.12, -0.35, -0.12), (sx + 0.12, 0.25, 0.12), 0.03, M("hull_trim"))
    rbox(bm, (-1.3, -0.4, -0.1), (1.3, -0.25, 0.1), 0.03, M("hull_trim"))


def slide_deck(bm, M):  # the landing at the top of a slide (node-local, like the arch: x across, z along the run)
    for k in range(6):
        z = -2.6 + k * 0.42
        rbox(bm, (-2.3, -0.12, z - 0.2), (2.3, 0.0, z + 0.2), 0.03, M("wood" if k % 2 else "wood_light"))
    for sx in (-2.1, 2.1):
        rbox(bm, (sx - 0.06, -0.45, -2.85), (sx + 0.06, -0.12, 0.0), 0.02, M("wood_dark"))
        for z in (-2.7, -1.4):
            rbox(bm, (sx - 0.07, -1.6, z - 0.07), (sx + 0.07, -0.12, z + 0.07), 0.02, M("wood_dark"))
        rbox(bm, (sx - 0.05, 0.0, -2.75), (sx + 0.05, 1.0, -2.65), 0.02, M("wood_dark"))
        rbox(bm, (sx - 0.04, 0.9, -2.75), (sx + 0.04, 0.98, 0.0), 0.015, M("wood"))


# ------------------------------------------------------------------ beach crabs and gulls
def beach_crab(bm, M):  # body-local (the old shell: r .13 at y .1, squashed)
    lathe(bm, (0, 0.06, 0), [(0.0, 0.0), (0.15, 0.0), (0.17, 0.025), (0.14, 0.065), (0.07, 0.09), (0.0, 0.095)], M("crab_shell"), 16, xf=scale(1.05, 1, 0.75))
    lathe(bm, (0, 0.06, 0), [(0.0, 0.0), (0.15, 0.0), (0.12, -0.025), (0.0, -0.03)], M("crab_belly"), 16, xf=scale(1.05, 1, 0.75))
    for s in (-1, 1):
        for l in range(3):
            z = -0.06 + l * 0.06
            tube(bm, [(s * 0.14, 0.07, z), (s * 0.22, 0.12, z - 0.01), (s * 0.27, 0.0, z - 0.03)], 0.013, M("crab_claw"), 5)
        tube(bm, [(s * 0.1, 0.08, 0.1), (s * 0.15, 0.1, 0.15)], 0.02, M("crab_claw"), 6)
        lathe(bm, (s * 0.16, 0.11, 0.18), [(0.0, -0.05), (0.04, -0.035), (0.05, 0.01), (0.0, 0.05)], M("crab_claw"), 10, axis="z", xf=scale(0.85, 1, 1))
        tube(bm, [(s * 0.04, 0.14, 0.07), (s * 0.05, 0.19, 0.08)], 0.008, M("crab_shell"), 4)
        ball(bm, (s * 0.05, 0.2, 0.085), 0.02, M("eye"), 8)


def gull_body(bm, M):  # g-local: body at y .25, head node at (0, .4, .26), wings at (±.1, .32, 0)
    lathe(bm, (0, 0.25, 0), [(0.0, -0.3), (0.06, -0.26), (0.13, -0.12), (0.16, 0.02), (0.14, 0.14), (0.08, 0.24), (0.0, 0.28)], M("gull_white"), 16, axis="z", xf=scale(1, 0.85, 1))
    rbox(bm, (-0.08, -0.01, -0.2), (0.08, 0.01, 0.0), 0.008, M("gull_tip"), xf=move(0, 0.27, -0.24, rot_x(-0.25)))  # the tail
    lathe(bm, (0, 0.27, 0.2), [(0.0, -0.08), (0.09, -0.04), (0.1, 0.02), (0.0, 0.1)], M("gull_white"), 12, axis="z")  # the neck
    for s in (-1, 1):
        tube(bm, [(s * 0.05, 0.16, 0.0), (s * 0.05, 0.02, 0.0)], 0.011, M("beak"), 5)
        for t in (-0.6, 0.0, 0.6):
            tube(bm, [(s * 0.05, 0.01, 0.0), (s * 0.05 + math.sin(t) * 0.05, 0.01, math.cos(t) * 0.05)], 0.008, M("beak"), 4)


def gull_head(bm, M):  # head-local: a round head, dark eyes, a yellow beak with a red spot
    ball(bm, (0, 0, 0), 0.09, M("gull_white"), 12)
    for s in (-1, 1):
        ball(bm, (s * 0.06, 0.03, 0.04), 0.018, M("gull_tip"), 6)
    lathe(bm, (0, -0.01, 0.07), [(0.0, 0.0), (0.03, 0.0), (0.024, 0.08), (0.012, 0.13), (0.0, 0.15)], M("beak"), 8, axis="z", xf=scale(0.8, 1, 1))
    ball(bm, (0, -0.025, 0.16), 0.01, M("roof_a"), 5)


def gull_wing(bm, M):  # wing-local, reaching out along +x (mirrored for the left): grey, black tips with a white spot
    top = [(0.0, 0.0, 0.11), (0.2, 0.0, 0.12), (0.4, 0.0, 0.08), (0.52, 0.0, 0.02), (0.56, 0.0, -0.05), (0.45, 0.0, -0.1), (0.3, 0.0, -0.11), (0.0, 0.0, -0.11)]
    b = bmesh.new()
    a = [b.verts.new(g2b(p[0], 0.012 * (1 - p[0] / 0.6), p[2])) for p in top]
    c = [b.verts.new(g2b(p[0], -0.012 * (1 - p[0] / 0.6), p[2])) for p in top]
    b.faces.new(a)
    b.faces.new(list(reversed(c)))
    for i in range(len(top)):
        b.faces.new((a[i], a[(i + 1) % len(top)], c[(i + 1) % len(top)], c[i]))
    merge_bm(bm, b, M("gull_grey"))
    rbox(bm, (0.4, -0.014, -0.1), (0.57, 0.014, 0.06), 0.01, M("gull_tip"))
    ball(bm, (0.5, 0.0, 0.0), 0.022, M("gull_white"), 6, 0.8)


# ------------------------------------------------------------------ the pets
def pet_crab_shell(bm, M):  # cb-local: the shell r .26 at y .24 (squashed), eyes on stalks at (±.07, .46, .15)
    lathe(bm, (0, 0.17, 0), [(0.0, 0.0), (0.29, 0.0), (0.32, 0.04), (0.28, 0.1), (0.17, 0.15), (0.0, 0.16)], M("pet_red"), 22, xf=scale(1, 1, 0.8))
    lathe(bm, (0, 0.17, 0), [(0.0, 0.0), (0.29, 0.0), (0.24, -0.05), (0.0, -0.06)], M("pet_belly"), 22, xf=scale(1, 1, 0.8))
    for k in range(6):  # pale freckles on the shell
        a = k * 1.05 + 0.3
        ball(bm, (math.cos(a) * 0.16, 0.31, math.sin(a) * 0.12), 0.025, M("pet_belly"), 6, 0.35)
    tube(bm, bez((-0.06, 0.2, 0.235), (0.0, 0.17, 0.25), (0.06, 0.2, 0.235), 6), 0.009, M("eye"), 5)  # a smile
    for s in (-1, 1):
        tube(bm, [(s * 0.07, 0.3, 0.13), (s * 0.07, 0.42, 0.145)], 0.02, M("pet_red"), 6)


def pet_claw(bm, M):  # claw-local: a big rounded pincer, open a little
    lathe(bm, (0, -0.02, 0), [(0.0, -0.09), (0.07, -0.07), (0.085, 0.0), (0.07, 0.07), (0.0, 0.09)], M("pet_red"), 12, xf=scale(0.95, 1, 0.8))
    tube(bm, bez((0.0, 0.05, 0.02), (0.05, 0.14, 0.03), (0.0, 0.2, 0.02), 5), 0.032, M("pet_red"), 7)
    tube(bm, bez((0.0, 0.05, -0.02), (-0.04, 0.12, -0.02), (-0.03, 0.16, -0.01), 5), 0.022, M("pet_tip"), 6)


def pet_leg(bm, M):  # a jointed leg as long as the old cylinder (.26, centred), tapered
    lathe(bm, (0, 0, 0), [(0.0, -0.13), (0.012, -0.12), (0.02, -0.02), (0.026, 0.0), (0.022, 0.02), (0.026, 0.12), (0.0, 0.13)], M("part"), 8)


def pet_slug_body(bm, M):  # gb-local: a long soft foot with a frilly skirt, a humped back with spots
    lathe(bm, (0, 0.1, -0.05), [(0.0, -0.47), (0.08, -0.44), (0.16, -0.25), (0.19, 0.05), (0.16, 0.3), (0.0, 0.38)], M("slug_foot"), 18, axis="z", xf=scale(1, 0.4, 1))
    lathe(bm, (0, 0.13, -0.12), [(0.0, -0.33), (0.07, -0.3), (0.14, -0.15), (0.16, 0.05), (0.13, 0.25), (0.0, 0.32)], M("slug_skin"), 18, axis="z", xf=scale(1, 0.9, 1))
    for i in range(7):
        ball(bm, ((i % 2 - 0.5) * 0.13, 0.27 - 0.02 * abs(i - 3), -0.4 + i * 0.09), 0.032, M("slug_spot"), 8, 0.5)
    for s in (-1, 1):  # little frills
        for k in range(5):
            ball(bm, (s * 0.17, 0.09, -0.35 + k * 0.15), 0.045, M("slug_foot"), 6, 0.45)


def pet_slug_head(bm, M):  # head-local: a round head with rosy cheeks, a smile and two little feelers
    ball(bm, (0, 0, 0), 0.14, M("slug_skin"), 14)
    for s in (-1, 1):
        ball(bm, (s * 0.085, -0.03, 0.105), 0.03, M("cheek"), 8, 0.4)
        tube(bm, [(s * 0.06, -0.06, 0.1), (s * 0.08, -0.08, 0.17)], 0.012, M("slug_skin"), 5)
    tube(bm, bez((-0.04, -0.035, 0.132), (0.0, -0.06, 0.142), (0.04, -0.035, 0.132), 6), 0.008, M("slug_mouth"), 5)


# ------------------------------------------------------------------ interns and visitors (limbs; the rest swaps in the robot's parts)
def in_arm(bm, M):  # the old upper arm: r .081, y 0..0.4
    lathe(bm, (0, 0, 0), [(0, 0.0), (0.066, 0.0), (0.078, 0.02), (0.07, 0.2), (0.082, 0.38), (0.07, 0.4), (0, 0.4)], M("part"), 14)


def in_leg(bm, M):  # the old leg: r .095, y 0..0.26
    lathe(bm, (0, 0, 0), [(0, 0.0), (0.085, 0.0), (0.098, 0.03), (0.09, 0.13), (0.098, 0.23), (0.085, 0.26), (0, 0.26)], M("part"), 14)


# the visitors' things, in their head's, torso's or hand's frame (head: box .06..0.6, cap to .66, face at z .33;
# torso: 0..0.72, x ±.37, z ±.31; arm: the hand at y -.54)
def acc_grandma_hair(bm, M):  # head: a silver perm over the cap, and a bun at the back
    for k in range(14):
        a = k / 14 * TAU
        ball(bm, (math.cos(a) * 0.33, 0.68, math.sin(a) * 0.27 - 0.02), 0.11, M("hair_silver"), 8)
    for k in range(6):
        a = k / 6 * TAU
        ball(bm, (math.cos(a) * 0.15, 0.73, math.sin(a) * 0.12), 0.12, M("hair_silver"), 8)
    ball(bm, (0, 0.78, -0.3), 0.14, M("hair_silver"), 10)
    tube(bm, [(-0.12, 0.85, -0.3), (0.14, 0.72, -0.28)], 0.012, M("gold"), 5)  # a hairpin


def acc_glasses(bm, M):  # head: round gold glasses on the face screen
    for s in (-1, 1):
        lathe(bm, (s * 0.15, 0.35, 0.35), [(0.08, -0.012), (0.1, -0.012), (0.1, 0.012), (0.08, 0.012)], M("gold"), 16, axis="z", closed=True)
        tube(bm, [(s * 0.25, 0.37, 0.35), (s * 0.41, 0.4, 0.3), (s * 0.41, 0.4, 0.0)], 0.008, M("gold"), 4)
    tube(bm, bez((-0.05, 0.36, 0.35), (0.0, 0.39, 0.36), (0.05, 0.36, 0.35), 4), 0.009, M("gold"), 4)


def acc_shawl(bm, M):  # torso: a knitted shawl over the shoulders, with a tassel fringe
    lathe(bm, (0, 0, 0), [(0.2, 0.74), (0.33, 0.7), (0.42, 0.58), (0.45, 0.42), (0.43, 0.4), (0.4, 0.55), (0.3, 0.66), (0.18, 0.72)], M("shawl"), 24, closed=True, xf=scale(1.0, 1, 0.85))
    for k in range(16):
        a = k / 16 * TAU
        tube(bm, [(math.cos(a) * 0.44, 0.41, math.sin(a) * 0.38), (math.cos(a) * 0.45, 0.32, math.sin(a) * 0.39)], 0.012, M("shawl_dark"), 4)
    ball(bm, (0.0, 0.62, 0.36), 0.04, M("gold"), 8)  # a brooch


def acc_yarn(bm, M):  # arm: a ball of yarn with two knitting needles, in the hand
    ball(bm, (0, -0.62, 0.05), 0.12, M("yarn"), 12)
    for k in range(4):
        lathe(bm, (0, -0.62, 0.05), ring(0.118, 0.0, 0.015, 0.008), M("yarn_dark"), 14, closed=True, xf=lambda p, k=k: rot_x(k * 0.8)(rot_z(k * 0.5)(p)))
    for s in (-1, 1):
        tube(bm, [(s * 0.03 - s * 0.1, -0.5, 0.05), (s * 0.03 + s * 0.08, -0.82, 0.05)], 0.01, M("gold"), 5)
        ball(bm, (s * 0.03 - s * 0.1, -0.5, 0.05), 0.02, M("roof_a"), 6)


def acc_cane(bm, M):  # arm: a walking cane with a crook
    tube(bm, [(0, -0.5, 0.05), (0, -1.38, 0.05)], 0.025, M("wood_dark"), 8)
    tube(bm, bez((0, -0.5, 0.05), (0, -0.36, 0.05), (0.1, -0.4, 0.05), 6) + [(0.12, -0.46, 0.05)], 0.025, M("wood_dark"), 8)
    lathe(bm, (0, -1.4, 0.05), disc(0.03, 0.0, 0.04), M("strap"), 8)


def acc_labcoat(bm, M):  # torso: a white lab coat with lapels, pockets and a blue tie
    rbox(bm, (-0.4, -0.06, -0.34), (0.4, 0.74, 0.34), 0.1, M("coat"), segs=3)
    for s in (-1, 1):
        slab(bm, [(s * 0.02, 0.72, 0.35), (s * 0.18, 0.72, 0.35), (s * 0.08, 0.4, 0.35)], 0.02, M("coat_shade"))
        rbox(bm, (s * 0.3 - 0.07, 0.12, 0.33), (s * 0.3 + 0.07, 0.26, 0.355), 0.01, M("coat_shade"))
    rbox(bm, (-0.03, 0.2, 0.34), (0.03, 0.66, 0.37), 0.01, M("tie_blue"))
    for k in range(3):
        ball(bm, (0.1, 0.18 + k * 0.15, 0.345), 0.018, M("coping"), 6)
    tube(bm, [(0.26, 0.24, 0.35), (0.26, 0.36, 0.35)], 0.012, M("hull_bottom"), 5)  # a pen in the pocket


def acc_goggles(bm, M):  # head: amber goggles on a strap round the head
    for s in (-1, 1):
        lathe(bm, (s * 0.16, 0.4, 0.35), [(0.0, 0.03), (0.09, 0.03), (0.1, -0.02), (0.0, -0.025)], M("amber"), 16, axis="z")
        lathe(bm, (s * 0.16, 0.4, 0.35), [(0.085, -0.03), (0.105, -0.03), (0.11, 0.035), (0.09, 0.035)], M("strap"), 16, axis="z", closed=True)
    lathe(bm, (0, 0, 0), ring(0.4, 0.4, 0.06, 0.025), M("strap"), 24, closed=True, xf=scale(1.03, 1, 0.84))


def acc_prof_hair(bm, M):  # head: wild white tufts at the sides
    for s in (-1, 1):
        for k in range(5):
            a = k * 0.6
            ball(bm, (s * (0.43 + 0.04 * math.sin(a)), 0.5 + 0.06 * k, -0.15 + 0.06 * math.cos(a * 2)), 0.08 - 0.008 * k, M("coping"), 8)


def acc_headphones(bm, M):  # head: big headphones on a band over the top
    pts = [(math.cos(a) * 0.47, 0.42 + math.sin(a) * 0.34, 0.0) for a in [math.pi * k / 12 for k in range(13)]]
    tube(bm, pts, 0.035, M("strap"), 8)
    for s in (-1, 1):
        lathe(bm, (s * 0.46, 0.38, 0), [(0.0, -0.06), (0.13, -0.06), (0.15, -0.03), (0.15, 0.03), (0.12, 0.06), (0.0, 0.06)], M("strap"), 16, axis="x")
        lathe(bm, (s * 0.53, 0.38, 0), disc(0.09, -0.01, 0.01), M("dj_pink"), 14, axis="x")


def acc_boombox(bm, M):  # arm: a pink boombox with two speakers and a handle
    rbox(bm, (-0.25, -0.83, -0.04), (0.25, -0.53, 0.14), 0.04, M("dj_pink"), segs=3)
    for s in (-1, 1):
        lathe(bm, (s * 0.14, -0.68, 0.14), [(0.0, 0.0), (0.09, 0.0), (0.1, 0.01), (0.08, 0.02), (0.0, 0.015)], M("strap"), 14, axis="z")
        lathe(bm, (s * 0.14, -0.68, 0.14), disc(0.035, 0.015, 0.03), M("chrome"), 10, axis="z")
    rbox(bm, (-0.05, -0.62, 0.135), (0.05, -0.58, 0.15), 0.008, M("amber"))
    tube(bm, [(-0.18, -0.53, 0.05), (-0.16, -0.45, 0.05), (0.16, -0.45, 0.05), (0.18, -0.53, 0.05)], 0.02, M("chrome"), 6)


def acc_shades(bm, M):  # head: wraparound shades
    rbox(bm, (-0.36, 0.3, 0.33), (0.36, 0.44, 0.37), 0.04, M("strap"))
    for s in (-1, 1):
        rbox(bm, (s * 0.36 - 0.02, 0.38, 0.0), (s * 0.36 + 0.02, 0.42, 0.36), 0.01, M("strap"))
        ball(bm, (s * 0.2, 0.4, 0.375), 0.02, M("coping"), 6, 0.3)


def acc_mailcap(bm, M):  # head: a blue mail carrier's cap with a peak and a badge
    lathe(bm, (0, 0, 0), [(0.0, 0.64), (0.42, 0.64), (0.43, 0.7), (0.4, 0.8), (0.3, 0.84), (0.0, 0.85)], M("mail_blue"), 22, xf=scale(1, 1, 0.82))
    lathe(bm, (0, 0, 0), ring(0.42, 0.67, 0.05, 0.015), M("strap"), 22, closed=True, xf=scale(1, 1, 0.82))
    rbox(bm, (-0.26, 0.64, 0.25), (0.26, 0.67, 0.5), 0.02, M("strap"))
    lathe(bm, (0, 0.74, 0.35), disc(0.05, -0.01, 0.01), M("gold"), 10, axis="z")


def acc_mailbag(bm, M):  # torso: a leather satchel at the hip on a strap across the chest, letters poking out
    rbox(bm, (0.38, 0.05, -0.12), (0.52, 0.33, 0.2), 0.04, M("leather"))
    rbox(bm, (0.37, 0.22, -0.13), (0.53, 0.34, 0.21), 0.03, M("leather_dark"))
    rbox(bm, (0.4, 0.3, -0.06), (0.5, 0.42, 0.14), 0.005, M("coping"))
    tube(bm, [(0.45, 0.33, 0.05), (0.2, 0.62, 0.33), (-0.25, 0.75, 0.0), (-0.37, 0.6, -0.33), (0.45, 0.3, -0.05)], 0.02, M("leather_dark"), 5)


def acc_shirt_tie(bm, M):  # torso: Uncle Bolt's shirt front, red tie and gold cufflinks... and a pocket square
    slab(bm, [(-0.15, 0.7, 0.32), (0.15, 0.7, 0.32), (0.05, 0.3, 0.32), (-0.05, 0.3, 0.32)], 0.02, M("coping"))
    slab(bm, [(-0.04, 0.68, 0.335), (0.04, 0.68, 0.335), (0.05, 0.4, 0.335), (0.0, 0.33, 0.335), (-0.05, 0.4, 0.335)], 0.02, M("tie_red"))
    rbox(bm, (-0.045, 0.62, 0.33), (0.045, 0.7, 0.35), 0.01, M("tie_red"))
    slab(bm, [(0.2, 0.55, 0.32), (0.3, 0.55, 0.32), (0.25, 0.62, 0.32)], 0.02, M("gold"))


def acc_brella(bm, M):  # Uncle Bolt's Heli-brella canopy (rotor-local): gold and black panels, scalloped, a finial
    n = 8
    for k in range(n):
        a0, a1 = k / n * TAU, (k + 1) / n * TAU
        b = bmesh.new()
        ap = b.verts.new(g2b(0, 0.2, 0))
        pts = []
        for q in range(5):
            a = a0 + (a1 - a0) * q / 4
            pts.append(b.verts.new(g2b(math.cos(a) * 0.95, -0.12 + 0.05 * math.sin(q / 4 * math.pi), math.sin(a) * 0.95)))
        for q in range(4):
            b.faces.new((ap, pts[q], pts[q + 1]))
        merge_bm(bm, b, M("brella_gold") if k % 2 == 0 else M("brella_black"))
    ball(bm, (0, 0.24, 0), 0.06, M("brella_gold"), 8)


# ------------------------------------------------------------------ the ending
def hatch_door(bm, M):  # door-local: 6.2 x .5 x 12.4, centred (the glowing seam and stripes stay the game's)
    rbox(bm, (-3.1, -0.25, -6.2), (3.1, 0.22, 6.2), 0.1, M("alien_metal"))
    for k in range(4):  # raised armour panels between the glowing stripes
        z0 = -6.0 + k * 4.0 + (0.2 if k else 0.0)
        z1 = min(z0 + 3.6, 6.0)
        rbox(bm, (-2.7, 0.2, z0 + 0.25), (2.6, 0.3, z1 - 0.25), 0.06, M("alien_panel"))
        for x in (-2.4, 2.3):
            for z in (z0 + 0.5, z1 - 0.5):
                ball(bm, (x, 0.3, z), 0.08, M("chrome"), 6, 0.6)
    for k in range(10):  # hazard chevrons at the outer edge
        z = -5.6 + k * 1.25
        rbox(bm, (2.75, 0.2, z), (3.02, 0.26, z + 0.55), 0.02, M("flag" if k % 2 == 0 else "strap"))
    for z in (-3.0, 3.0):  # a big handle
        tube(bm, [(-1.0, 0.25, z), (-1.0, 0.45, z), (1.0, 0.45, z), (1.0, 0.25, z)], 0.07, M("chrome"), 8)


def alien_pedestal(bm, M):  # btn-local: a fluted alien pillar, 1.1 tall, the button on top
    prof = [(0.0, 0.0), (0.9, 0.0), (0.92, 0.08), (0.78, 0.16), (0.62, 0.22), (0.55, 0.5), (0.52, 0.85), (0.62, 0.95), (0.66, 1.05), (0.5, 1.12), (0.0, 1.12)]
    lathe(bm, (0, 0, 0), prof, M("alien_metal"), 12)
    for k in range(12):  # glowing-green glyph strips (the panel colour; the button glows itself)
        a = (k + 0.5) / 12 * TAU
        rbox(bm, (-0.035, 0.3, 0.53), (0.035, 0.8, 0.57), 0.01, M("alien_glyph"), xf=rot_y(a))
    lathe(bm, (0, 0, 0), ring(0.55, 0.9, 0.08, 0.06), M("chrome"), 24, closed=True)
    lathe(bm, (0, 0, 0), ring(0.42, 1.1, 0.06, 0.06), M("chrome"), 24, closed=True)


def ufo_saucer(bm, M):  # ufo-local: the old disc r 6, 3.2 tall, centred
    prof = [(0.0, -1.6), (1.9, -1.55), (3.6, -1.2), (5.2, -0.6), (6.0, -0.15), (6.1, 0.0), (6.0, 0.15), (5.0, 0.55), (3.6, 0.95), (2.7, 1.1), (0.0, 1.15)]
    lathe(bm, (0, 0, 0), prof, M("ufo_silver"), 40)
    lathe(bm, (0, 0, 0), ring(6.0, 0.0, 0.3, 0.12), M("ufo_band"), 48, closed=True)
    lathe(bm, (0, 0, 0), ring(2.6, 1.05, 0.25, 0.15), M("ufo_band"), 32, closed=True)
    for r, y in ((4.3, -0.98), (2.8, -1.38)):
        lathe(bm, (0, 0, 0), ring(r, y, 0.12, 0.06), M("ufo_band"), 40, closed=True)
    for k in range(16):  # panel ribs over the top
        a = k / 16 * TAU
        pts = [(math.cos(a) * r, y + 0.04, math.sin(a) * r) for r, y in ((2.8, 1.1), (3.6, 0.95), (5.0, 0.55), (5.8, 0.18))]
        tube(bm, pts, 0.06, M("ufo_band"), 5)


def alien_bottle_frame(bm, M):  # bottle-local: a chrome cage round the glowing glass, a cork, two antennae
    lathe(bm, (0, 0, 0), ring(0.255, 0.0, 0.06, 0.04), M("chrome"), 24, closed=True)
    for k in range(4):
        a = k / 4 * TAU + 0.4
        pts = [(math.cos(a) * 0.27 * math.cos(t), 0.31 * math.sin(t), math.sin(a) * 0.27 * math.cos(t)) for t in [(-1.2 + 2.4 * i / 8) for i in range(9)]]
        tube(bm, pts, 0.012, M("chrome"), 5)
    lathe(bm, (0, 0, 0), [(0.0, 0.48), (0.06, 0.48), (0.07, 0.58), (0.0, 0.59)], M("wood_light"), 10)
    for s in (-1, 1):
        tube(bm, [(s * 0.03, 0.58, 0), (s * 0.12, 0.72, 0)], 0.01, M("chrome"), 4)


# ------------------------------------------------------------------ the boardwalk
def post_cap(bm, M):  # a little pyramid cap with a ball on a deck post (post top at y 0; .14 square)
    rbox(bm, (-0.1, -0.03, -0.1), (0.1, 0.03, 0.1), 0.015, M("wood_dark"))
    lathe(bm, (0, 0, 0), [(0.0, 0.03), (0.1, 0.03), (0.0, 0.12)], M("wood_dark"), 4, xf=rot_y(math.pi / 4))
    ball(bm, (0, 0.14, 0), 0.035, M("wood_light"), 8)


def lantern_frame(bm, M):  # lantern-local (the glowing box .22 x .3 x .22 at the centre stays the game's)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rbox(bm, (sx * 0.115 - 0.015, -0.17, sz * 0.115 - 0.015), (sx * 0.115 + 0.015, 0.17, sz * 0.115 + 0.015), 0.005, M("iron"))
    for y in (-0.17, 0.17):
        rbox(bm, (-0.13, y - 0.015, -0.13), (0.13, y + 0.015, 0.13), 0.006, M("iron"))
    lathe(bm, (0, 0, 0), [(0.0, 0.17), (0.18, 0.17), (0.18, 0.19), (0.05, 0.3), (0.0, 0.31)], M("iron"), 4, xf=rot_y(math.pi / 4))
    tube(bm, bez((0, 0.3, 0), (0, 0.42, 0.0), (0.04, 0.38, 0), 4), 0.01, M("iron"), 4)
    lathe(bm, (0, 0, 0), [(0.0, -0.2), (0.12, -0.2), (0.13, -0.17), (0.0, -0.17)], M("iron"), 4, xf=rot_y(math.pi / 4))


def planter(bm, M):  # planter-local (the old box: .6 cube-ish at y .35 above the deck): a wooden box and a little palm
    rbox(bm, (-0.3, -0.25, -0.3), (0.3, 0.25, 0.3), 0.03, M("wood_dark"))
    for y in (-0.12, 0.05):
        rbox(bm, (-0.31, y - 0.012, -0.31), (0.31, y + 0.012, 0.31), 0.006, M("wood"))
    rbox(bm, (-0.27, 0.2, -0.27), (0.27, 0.24, 0.27), 0.02, M("soil"))
    tube(bm, bez((0, 0.22, 0), (0.05, 0.5, 0.02), (0.02, 0.85, 0.0), 6), 0.04, M("palm_trunk"), 7)
    for k in range(6):
        a = k / 6 * TAU
        tip = (math.cos(a) * 0.45, 0.62, math.sin(a) * 0.45)
        mid = (math.cos(a) * 0.25, 0.95, math.sin(a) * 0.25)
        b = bmesh.new()
        base = (0.02, 0.86, 0.0)
        side = (-math.sin(a) * 0.07, 0, math.cos(a) * 0.07)
        P = bez(base, mid, tip, 4)
        L = [b.verts.new(g2b(p[0] + side[0] * (1 - i / 4), p[1], p[2] + side[2] * (1 - i / 4))) for i, p in enumerate(P)]
        R = [b.verts.new(g2b(p[0] - side[0] * (1 - i / 4), p[1], p[2] - side[2] * (1 - i / 4))) for i, p in enumerate(P)]
        for i in range(4):
            b.faces.new((L[i], L[i + 1], R[i + 1], R[i]))
        merge_bm(bm, b, M("frond"))
    for k in range(3):
        ball(bm, (math.cos(k * 2) * 0.05, 0.82, math.sin(k * 2) * 0.05), 0.04, M("coconut"), 6)


def bench(bm, M):  # bench-local: the seat centre (old seat .45 x .08 x 1.4 at y .55, back at x+.23 rising to .85)
    for k in range(3):
        x = -0.16 + k * 0.15
        rbox(bm, (x - 0.065, -0.04, -0.7), (x + 0.065, 0.04, 0.7), 0.015, M("wood_light" if k % 2 else "wood"))
    for k in range(2):
        y = 0.2 + k * 0.16
        rbox(bm, (0.2, y - 0.05, -0.7), (0.26, y + 0.05, 0.7), 0.015, M("wood_light"), xf=lambda p: (p[0] + (p[1] - 0.2) * 0.12, p[1], p[2]))
    for z in (-0.6, 0.6):
        rbox(bm, (-0.22, -0.5, z - 0.04), (-0.14, -0.04, z + 0.04), 0.012, M("iron"))
        rbox(bm, (0.14, -0.5, z - 0.04), (0.22, 0.45, z + 0.04), 0.012, M("iron"))
        tube(bm, bez((-0.2, -0.05, z), (-0.32, 0.1, z), (-0.18, 0.15, z), 4), 0.02, M("iron"), 5)  # armrest


# ------------------------------------------------------------------ the robot's headlamps and hats
def rb_lamp(bm, M):  # lamp-local (the glowing bulb, r .045, stays the game's): a chrome housing facing +z
    lathe(bm, (0, 0, 0), [(0.035, 0.04), (0.06, 0.035), (0.065, 0.0), (0.055, -0.035), (0.0, -0.04)], M("chrome"), 14, axis="z")
    lathe(bm, (0, 0, 0), ring(0.048, 0.035, 0.012, 0.016), M("strap"), 14, axis="z", closed=True)


def hat_party(bm, M):  # hat-local (on the head, a little left of the antenna)
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.165, 0.0), (0.004, 0.4), (0.0, 0.4)], M("party_pink"), 18, xf=lambda p: rot_z(0.12)(p))
    for k in range(6):  # spiral stripes
        t = k / 6
        lathe(bm, (0, 0, 0), ring(0.165 * (1 - (t * 0.35 + 0.04) / 0.4), 0.04 + t * 0.32, 0.03, 0.006), M("flag" if k % 2 else "party_blue"), 18, closed=True, xf=lambda p: rot_z(0.12)(p))
    lathe(bm, (0, 0, 0), ring(0.158, 0.02, 0.04, 0.012), M("flag"), 18, closed=True)
    for k in range(5):  # a pompom of little balls on top
        a = k / 5 * TAU
        ball(bm, rot_z(0.12)((math.cos(a) * 0.03, 0.42, math.sin(a) * 0.03)), 0.035, M("flag"), 6)


def hat_flower(bm, M):  # a ring of seven flowers with leaves
    cols = ["party_pink", "coping", "flag", "party_purple", "pontoon", "party_blue", "roof_a"]
    for i in range(7):
        a = i / 7 * TAU
        c = (math.cos(a) * 0.17, 0.03, math.sin(a) * 0.17)
        rbox(bm, (-0.04, -0.008, -0.02), (0.04, 0.008, 0.02), 0.008, M("grass"), xf=lambda p, a=a, c=c: (lambda q: (q[0] + c[0], q[1] + c[1] - 0.01, q[2] + c[2]))(rot_y(-a + 0.6)(p)))
        for k in range(5):
            b = k / 5 * TAU + a
            ball(bm, (c[0] + math.cos(b) * 0.035, c[1] + 0.02, c[2] + math.sin(b) * 0.035), 0.03, M(cols[i]), 7, 0.55)
        ball(bm, (c[0], c[1] + 0.04, c[2]), 0.022, M("flag"), 7)


def hat_knit(bm, M):  # Granny's beanie: ribbed stripes, a turned-up brim, a pompom
    prof = [(0.0, 0.3), (0.06, 0.29), (0.13, 0.25), (0.18, 0.17), (0.2, 0.07), (0.2, 0.0)]
    cols = ["knit_red", "knit_cream", "knit_blue", "knit_red"]
    for i in range(len(prof) - 1):
        lathe(bm, (0, 0, 0), [prof[i], prof[i + 1]], M(cols[i % 4]), 20, xf=lambda p: (p[0] * (1 + 0.04 * math.cos(math.atan2(p[2], p[0]) * 14)), p[1], p[2] * (1 + 0.04 * math.cos(math.atan2(p[2], p[0]) * 14))))
    lathe(bm, (0, 0, 0), [(0.19, -0.01), (0.215, -0.01), (0.22, 0.03), (0.215, 0.07), (0.19, 0.07)], M("knit_cream"), 24, closed=True, xf=lambda p: (p[0] * (1 + 0.05 * math.cos(math.atan2(p[2], p[0]) * 18)), p[1], p[2] * (1 + 0.05 * math.cos(math.atan2(p[2], p[0]) * 18))))
    for k in range(9):
        a = k * 2.4
        e = math.acos(1 - 2 * (k + 0.5) / 9)
        ball(bm, (math.sin(e) * math.cos(a) * 0.04, 0.34 + math.cos(e) * 0.04, math.sin(e) * math.sin(a) * 0.04), 0.045, M("knit_cream"), 6)


def hat_captain(bm, M):  # a white-topped captain's cap with a navy band, a black peak, a gold badge and braid
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.17, 0.0), (0.172, 0.08), (0.0, 0.08)], M("navy"), 22)
    lathe(bm, (0, 0, 0), [(0.165, 0.08), (0.2, 0.12), (0.205, 0.2), (0.19, 0.215), (0.0, 0.22)], M("coping"), 22)
    lathe(bm, (0, 0, 0), ring(0.168, 0.08, 0.012, 0.008), M("gold"), 22, closed=True)
    lathe(bm, (0, 0.01, 0.12), [(0.0, -0.008), (0.17, -0.008), (0.17, 0.008), (0.0, 0.008)], M("strap"), 18, axis="y", xf=lambda p: (p[0], p[1] - max(0, p[2]) * 0.15, max(p[2], -0.02) * 0.65))
    tube(bm, bez((-0.13, 0.05, 0.12), (0.0, 0.03, 0.2), (0.13, 0.05, 0.12), 6), 0.009, M("gold"), 5)
    lathe(bm, (0, 0.13, 0.205), disc(0.04, -0.01, 0.01), M("gold"), 10, axis="z")
    ball(bm, (0, 0.13, 0.22), 0.018, M("hull_bottom"), 6, 0.5)


def hat_beanie(bm, M):  # the propeller beanie's cap (the propeller spins on top, the game's)
    cols = ["roof_a", "flag", "party_blue", "grass"]
    for i in range(4):
        a0 = i / 4 * TAU
        b = bmesh.new()
        rows = []
        for r in range(7):
            e = r / 6 * math.pi / 2
            rows.append([b.verts.new(g2b(math.cos(a0 + q / 6 * TAU / 4) * 0.19 * math.cos(e), 0.03 + 0.17 * math.sin(e), math.sin(a0 + q / 6 * TAU / 4) * 0.19 * math.cos(e))) for q in range(7)])
        for r in range(6):
            for q in range(6):
                vs = [rows[r][q], rows[r][q + 1], rows[r + 1][q + 1], rows[r + 1][q]]
                if len(set(vs)) == 4:
                    b.faces.new(vs)
        bmesh.ops.remove_doubles(b, verts=b.verts[:], dist=1e-5)
        merge_bm(bm, b, M(cols[i]))
    lathe(bm, (0, 0, 0), [(0.18, 0.0), (0.2, 0.0), (0.205, 0.04), (0.19, 0.045)], M("coping"), 24, closed=True)
    lathe(bm, (0, 0, 0), [(0.0, 0.18), (0.014, 0.18), (0.012, 0.265), (0.0, 0.265)], M("chrome"), 8)
    lathe(bm, (0.08, 0, 0.17), [(0.0, 0.0), (0.04, 0.0), (0.045, 0.01), (0.0, 0.012)], M("flag"), 10, axis="z")  # a button eye on the front


def hat_crown(bm, M):  # a gold crown with six points, pearls and gems
    prof = [(0.16, 0.0), (0.175, 0.0), (0.175, 0.1), (0.16, 0.1)]
    lathe(bm, (0, 0, 0), prof, M("gold"), 30, closed=True)
    for i in range(6):
        a = i / 6 * TAU
        b = bmesh.new()
        c = (math.cos(a) * 0.168, math.sin(a) * 0.168)
        t = (-math.sin(a), math.cos(a))
        P = [(c[0] - t[0] * 0.07, 0.09, c[1] - t[1] * 0.07), (c[0] + t[0] * 0.07, 0.09, c[1] + t[1] * 0.07), (c[0] * 1.03, 0.22, c[1] * 1.03)]
        vs = [b.verts.new(g2b(*p)) for p in P]
        b.faces.new(vs)
        b.faces.new(list(reversed([b.verts.new(g2b(p[0] * 0.94, p[1], p[2] * 0.94)) for p in P])))
        merge_bm(bm, b, M("gold"))
        ball(bm, (math.cos(a) * 0.173, 0.23, math.sin(a) * 0.173), 0.02, M("coping"), 6)
        ball(bm, (math.cos(a + 0.5) * 0.178, 0.05, math.sin(a + 0.5) * 0.178), 0.024, M(["roof_a", "party_blue", "grass"][i % 3]), 8, 0.7)
    lathe(bm, (0, 0, 0), ring(0.172, 0.01, 0.02, 0.01), M("gold"), 30, closed=True)


# ------------------------------------------------------------------ secrets, vents and the radio
def secret_chest(bm, M):  # the old little box: .8 x .5 x .56, bottom at y 0
    rbox(bm, (-0.38, 0.0, -0.26), (0.38, 0.32, 0.26), 0.03, M("chest_wood"))
    lathe(bm, (0, 0.32, 0), [(0.0, -0.38), (0.26, -0.38), (0.26, 0.38), (0.0, 0.38)], M("chest_wood"), 16, axis="x", xf=lambda p: (p[0], abs(p[1]) * 0.7, p[2]))
    for x in (-0.3, 0.3):
        lathe(bm, (x, 0.32, 0), [(0.0, -0.03), (0.275, -0.03), (0.275, 0.03), (0.0, 0.03)], M("gold"), 16, axis="x", xf=lambda p: (p[0], abs(p[1]) * 0.7, p[2]))
        rbox(bm, (x - 0.03, -0.005, -0.27), (x + 0.03, 0.33, 0.27), 0.01, M("gold"))
    rbox(bm, (-0.06, 0.2, 0.25), (0.06, 0.34, 0.28), 0.01, M("gold"))


def secret_gem(bm, M):  # a faceted gem (centred, r ~.32), coloured per secret
    prof = [(0.0, -0.32), (0.3, 0.02), (0.22, 0.14), (0.0, 0.16)]
    lathe(bm, (0, 0, 0), prof, M("part"), 8)


def vent_chimney(bm, M):  # a hydrothermal chimney, its mouth at y 0 (the smoke and bubbles come from there)
    prof = [(0.0, -3.6), (1.2, -3.6), (1.0, -3.0), (0.85, -2.2), (0.8, -1.6), (0.65, -0.9), (0.6, -0.3), (0.45, -0.05), (0.38, 0.0), (0.25, -0.2)]
    lathe(bm, (0, 0, 0), prof, M("vent_rock"), 10, xf=lambda p: (p[0] * (1 + 0.15 * math.sin(p[1] * 2.3 + math.atan2(p[2], p[0]) * 3)), p[1], p[2] * (1 + 0.15 * math.cos(p[1] * 1.7 + math.atan2(p[2], p[0]) * 2))))
    for k in range(5):  # crusty knobs and a couple of side spouts
        a = k * 1.3
        y = -3.0 + k * 0.55
        ball(bm, (math.cos(a) * (0.85 - k * 0.08), y, math.sin(a) * (0.85 - k * 0.08)), 0.28 - k * 0.03, M("vent_rock"), 7, 0.8)
    for k in range(2):
        a = k * 2.6 + 0.6
        tube(bm, [(math.cos(a) * 0.7, -1.8 + k * 0.6, math.sin(a) * 0.7), (math.cos(a) * 1.05, -1.2 + k * 0.6, math.sin(a) * 1.05)], 0.16, M("vent_rock"), 7)
    lathe(bm, (0, 0, 0), ring(0.35, -0.08, 0.12, 0.08), M("vent_glow"), 12, closed=True)  # the hot, orange-stained lip
    for k in range(8):  # tube worms round the base
        a = k * 0.8
        r = 1.25 + 0.2 * (k % 2)
        tube(bm, [(math.cos(a) * r, -3.6, math.sin(a) * r), (math.cos(a) * r, -3.1 + 0.1 * (k % 3), math.sin(a) * r)], 0.05, M("coping"), 5)
        ball(bm, (math.cos(a) * r, -3.05 + 0.1 * (k % 3), math.sin(a) * r), 0.08, M("roof_a"), 6)


def radio_body(bm, M):  # radio-local: the old box x ±.42, y 0..0.48, z ±.17 (the dial and the antenna stay the game's)
    rbox(bm, (-0.42, 0.0, -0.17), (0.42, 0.48, 0.17), 0.06, M("radio_teal"), segs=3)
    rbox(bm, (-0.4, 0.44, -0.15), (0.4, 0.5, 0.15), 0.025, M("coping"))
    lathe(bm, (-0.19, 0.24, 0.17), [(0.0, -0.005), (0.15, -0.005), (0.16, 0.012), (0.14, 0.02), (0.0, 0.016)], M("coping"), 24, axis="z")
    for k in range(5):  # the speaker grille
        lathe(bm, (-0.19, 0.24, 0.185), ring(0.025 + k * 0.025, 0.0, 0.008, 0.008), M("strap"), 24, axis="z", closed=True)
    rbox(bm, (0.1, 0.06, 0.16), (0.34, 0.16, 0.185), 0.015, M("amber"))  # the tuning window
    for k in range(7):
        rbox(bm, (0.12 + k * 0.03, 0.08, 0.183), (0.125 + k * 0.03, 0.12, 0.188), 0.0, M("strap"))
    for x in (-0.3, 0.3):  # little feet and a carry handle
        rbox(bm, (x - 0.06, -0.03, -0.12), (x + 0.06, 0.01, 0.12), 0.01, M("strap"))
    tube(bm, [(-0.28, 0.48, 0.0), (-0.24, 0.6, 0.0), (0.16, 0.6, 0.0), (0.2, 0.48, 0.0)], 0.022, M("chrome"), 7)


ALL = {nm: fn for nm, fn in globals().items() if callable(fn) and nm.split("_")[0] in ("zip", "slide", "beach", "gull", "pet", "in", "acc", "hatch", "alien", "ufo", "post", "lantern", "planter", "bench", "rb", "hat", "secret", "vent", "radio") and fn.__module__ == "__main__"}

if __name__ == "__main__":
    for nm in (sys.argv[1:] or sorted(ALL)):
        build(nm, ALL[nm])
