"""Builds the Clean the Earth extras as models/*.glb (vertex colours):

  person_stand_<i>   a beachgoer standing (no arms: the game hangs person_arm_<skin> at the shoulders and
                     waves them), in a swimsuit; skin tone i % 4, outfit i // 4 (8 variants)
  person_arm_<s>     an arm in skin tone s, hanging from the shoulder pivot at the origin
  person_lie_<i>     someone sunbathing on a towel (4 variants)
  person_swim_<i>    a swimmer's head and shoulders, for the water (4 variants)
  person_bucket      a kid's bucket and spade
  crew_rake          the Beach Rake: a little tracked robot dragging a sieve rake
  crew_skimmer       the Skimmer: a small catamaran with a conveyor between its hulls
  crew_rov           the Deep ROV: a boxy remotely operated vehicle with thrusters and lamps
  wreck_tanker       a sunken coastal tanker (about 60 m), broken-backed and rusting, leaking oil
  wreck_freighter    a sunken cargo ship (about 70 m) with a hold of corroding drums
  oil_patch          a flat slick disc (unit radius) for the surface over a leaking wreck

Run:  python3 tools/blender/build_people.py [name ...]      (needs `pip install bpy`)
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
SKIN = [(0.96, 0.8, 0.68), (0.86, 0.65, 0.48), (0.62, 0.43, 0.3), (0.38, 0.25, 0.17)]
HAIR = [(0.95, 0.8, 0.4), (0.35, 0.2, 0.1), (0.08, 0.06, 0.05), (0.6, 0.3, 0.15), (0.12, 0.1, 0.1)]
SUIT = [(0.95, 0.3, 0.35), (0.2, 0.5, 0.95), (0.98, 0.78, 0.2), (0.25, 0.75, 0.5), (0.7, 0.35, 0.85), (1.0, 0.55, 0.2)]


def person_stand(i):
    def fn(bm, C):
        sk = C(lin(SKIN[i % 4]))
        su = C(lin(SUIT[(i * 3 + 1) % len(SUIT)]))
        hr = C(lin(HAIR[(i * 2) % len(HAIR)]))
        dk = C((0.03, 0.03, 0.03))
        two = i % 2 == 1  # a one-piece, or trunks
        for s in (-1, 1):
            ttube(bm, [(s * 0.09, 0.0, 0.0), (s * 0.095, 0.45, 0.0), (s * 0.1, 0.85, 0.0)], [0.05, 0.06, 0.075], sk, 8)
            blob(bm, (s * 0.09, 0.03, 0.06), (0.045, 0.03, 0.09), sk, segs=8)  # feet
        blob(bm, (0, 0.9, 0), (0.17, 0.12, 0.11), su, segs=12)  # hips
        blob(bm, (0, 1.18, 0), (0.18, 0.25, 0.12), su if two else sk, segs=12)  # torso
        if not two:
            for s in (-1, 1):
                blob(bm, (s * 0.07, 1.25, 0.08), (0.075, 0.06, 0.05), su, segs=8)
        else:
            blob(bm, (0, 1.06, 0.0), (0.172, 0.08, 0.115), su, segs=12)
        blob(bm, (0, 1.42, 0), (0.2, 0.07, 0.1), sk, segs=10)  # shoulders
        tube(bm, [(0, 1.45, 0), (0, 1.56, 0)], 0.05, sk, 8)  # neck
        ball(bm, (0, 1.68, 0), 0.12, sk, 14)
        blob(bm, (0, 1.74, -0.02), (0.13, 0.09, 0.13), hr, segs=12)
        for s in (-1, 1):
            ball(bm, (s * 0.045, 1.7, 0.11), 0.015, dk, 6)
        blob(bm, (0, 1.63, 0.115), (0.035, 0.01, 0.01), C((0.6, 0.15, 0.15)), segs=6)  # a smile
    return fn


def person_arm(s):
    def fn(bm, C):
        sk = C(lin(SKIN[s]))
        ttube(bm, [(0, 0, 0), (0, -0.3, 0.0), (0, -0.58, 0.02)], [0.05, 0.045, 0.04], sk, 8)
        blob(bm, (0, -0.63, 0.02), (0.035, 0.05, 0.03), sk, segs=8)
    return fn


def person_lie(i):
    def fn(bm, C):
        sk = C(lin(SKIN[(i + 1) % 4]))
        su = C(lin(SUIT[(i * 2 + 3) % len(SUIT)]))
        tw = C(lin(SUIT[(i + 4) % len(SUIT)]))
        tw2 = C((0.95, 0.95, 0.92))
        hr = C(lin(HAIR[(i + 1) % len(HAIR)]))
        for k in range(6):  # a striped towel
            rbox(bm, (-0.4, 0.0, -0.95 + k * 0.32), (0.4, 0.015, -0.63 + k * 0.32), 0.0, tw if k % 2 else tw2)
        # lying on their back, head at +z
        for s in (-1, 1):
            ttube(bm, [(s * 0.1, 0.07, -0.85), (s * 0.1, 0.08, -0.4), (s * 0.1, 0.09, 0.0)], [0.05, 0.06, 0.075], sk, 8)
            ttube(bm, [(s * 0.23, 0.07, 0.48), (s * 0.27, 0.06, 0.2), (s * 0.28, 0.05, -0.05)], [0.05, 0.045, 0.04], sk, 8)
        blob(bm, (0, 0.1, 0.05), (0.17, 0.09, 0.13), su, segs=12)
        blob(bm, (0, 0.1, 0.32), (0.18, 0.09, 0.22), sk, segs=12)
        blob(bm, (0, 0.105, 0.3), (0.17, 0.08, 0.07), su, segs=10)
        ball(bm, (0, 0.13, 0.7), 0.12, sk, 14)
        blob(bm, (0, 0.12, 0.76), (0.13, 0.1, 0.1), hr, segs=12)
        blob(bm, (0, 0.2, 0.66), (0.08, 0.02, 0.03), C((0.05, 0.05, 0.05)), segs=8)  # sunglasses
    return fn


def person_swim(i):
    def fn(bm, C):
        sk = C(lin(SKIN[(i + 2) % 4]))
        cap = C(lin(SUIT[(i * 5) % len(SUIT)]))
        blob(bm, (0, 0.0, 0), (0.22, 0.08, 0.13), sk, segs=12)
        tube(bm, [(0, 0.0, 0), (0, 0.14, 0)], 0.05, sk, 8)
        ball(bm, (0, 0.27, 0), 0.12, sk, 14)
        blob(bm, (0, 0.32, -0.02), (0.13, 0.09, 0.13), cap, segs=12)
        for s in (-1, 1):
            ball(bm, (s * 0.045, 0.29, 0.11), 0.015, C((0.03, 0.03, 0.03)), 6)
    return fn


def person_bucket(bm, C):
    r = C(lin((0.95, 0.3, 0.3)))
    b = C(lin((0.25, 0.55, 0.95)))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (0.08, 0.0), (0.11, 0.16), (0.1, 0.16), (0.07, 0.01), (0.0, 0.01)], r, 16)
    tube(bm, [(0.15, 0.0, 0.05), (0.2, 0.25, 0.08)], 0.01, b, 5)
    blob(bm, (0.14, 0.02, 0.04), (0.04, 0.01, 0.05), b, segs=8)


def crew_rake(bm, C):
    y = C(lin((0.98, 0.75, 0.15)))
    g = C(lin((0.25, 0.27, 0.3)))
    w = C((0.95, 0.95, 0.95))
    k = C((0.05, 0.05, 0.05))
    for s in (-1, 1):  # tracks
        rbox(bm, (s * 0.35 - 0.09, 0.0, -0.4), (s * 0.35 + 0.09, 0.2, 0.4), 0.08, g)
    rbox(bm, (-0.3, 0.15, -0.35), (0.3, 0.5, 0.3), 0.06, y)
    rbox(bm, (-0.2, 0.5, -0.2), (0.2, 0.75, 0.15), 0.05, w)
    for s in (-1, 1):
        ball(bm, (s * 0.08, 0.66, 0.16), 0.04, k, 8)
    tube(bm, [(0, 0.75, -0.1), (0, 0.98, -0.1)], 0.01, g, 4)
    ball(bm, (0, 1.0, -0.1), 0.03, C(lin((1.0, 0.3, 0.2))), 6)
    # the sieve rake behind
    tube(bm, [(-0.25, 0.3, -0.35), (-0.3, 0.1, -0.7)], 0.02, g, 5)
    tube(bm, [(0.25, 0.3, -0.35), (0.3, 0.1, -0.7)], 0.02, g, 5)
    rbox(bm, (-0.45, 0.02, -0.85), (0.45, 0.14, -0.65), 0.02, g)
    for t in range(9):
        tube(bm, [(-0.4 + t * 0.1, 0.03, -0.85), (-0.4 + t * 0.1, -0.03, -0.9)], 0.008, w, 4)


def crew_skimmer(bm, C):
    w = C((0.95, 0.95, 0.95))
    o = C(lin((1.0, 0.5, 0.12)))
    g = C(lin((0.3, 0.32, 0.36)))
    b = C(lin((0.2, 0.55, 0.95)))
    for s in (-1, 1):  # two hulls
        blob(bm, (s * 0.9, 0.15, 0), (0.28, 0.22, 1.6), w, segs=14)
        rbox(bm, (s * 0.9 - 0.2, 0.3, -1.2), (s * 0.9 + 0.2, 0.36, 1.2), 0.03, o)
    rbox(bm, (-0.9, 0.45, -0.6), (0.9, 0.55, 0.6), 0.04, g)  # the deck bridge
    # the conveyor ramp between the hulls, dipping into the water at the bow
    rbox(bm, (-0.5, 0.0, 0.0), (0.5, 0.05, 1.4), 0.0, b, xf=lambda p: (p[0], 0.5 + p[1] - p[2] * 0.45, p[2]))
    for t in range(7):
        rbox(bm, (-0.48, 0.05, 0.1 + t * 0.2), (0.48, 0.09, 0.14 + t * 0.2), 0.0, g, xf=lambda p: (p[0], 0.5 + p[1] - p[2] * 0.45, p[2]))
    rbox(bm, (-0.6, 0.55, -1.1), (0.6, 1.1, -0.3), 0.05, b)  # the bin
    rbox(bm, (-0.25, 0.55, -0.2), (0.25, 1.15, 0.2), 0.05, o)  # the brain box
    tube(bm, [(0, 1.15, 0), (0, 1.6, 0)], 0.02, g, 4)
    ball(bm, (0, 1.62, 0), 0.05, C(lin((0.3, 1.0, 0.5))), 6)


def crew_rov(bm, C):
    y = C(lin((0.98, 0.75, 0.15)))
    g = C(lin((0.2, 0.22, 0.25)))
    w = C((0.95, 0.95, 0.95))
    l = C(lin((1.0, 0.98, 0.85)))
    rbox(bm, (-0.6, 0.0, -0.8), (0.6, 0.35, 0.8), 0.04, g)  # the frame
    rbox(bm, (-0.55, 0.35, -0.75), (0.55, 0.8, 0.75), 0.08, y)  # the float pack
    for s in (-1, 1):
        for f in (-1, 1):
            lathe(bm, (s * 0.72, 0.4, f * 0.6), [(0.0, -0.12), (0.12, -0.12), (0.12, 0.12), (0.0, 0.12)], g, 10, axis="z")
        ball(bm, (s * 0.35, 0.2, 0.82), 0.09, l, 8)
    tube(bm, [(0.3, 0.1, 0.8), (0.4, 0.05, 1.1), (0.3, 0.0, 1.25)], 0.04, w, 5)  # the grabber arm
    tube(bm, [(0, 0.8, -0.5), (0, 1.4, -0.9)], 0.03, C(lin((1.0, 0.45, 0.1))), 5)  # tether


def wreck_hull(bm, C, L, beam, depth, rust, paint, deck, broken=0.0):
    """a steel hull along +x from -L/2 to L/2, keel at y=0; `broken` cracks it amidships"""
    rng = random.Random(int(L))
    def xf_for(x0, x1, tip):
        def xf(p):
            x, y, z = p
            t = (x - x0) / (x1 - x0)
            w = 1.0
            if tip > 0 and t > 0.8:
                w = max(0.08, 1 - (t - 0.8) / 0.2 * 0.92)
            if tip < 0 and t < 0.1:
                w = max(0.5, 1 - (0.1 - t) / 0.1 * 0.5)
            bot = 1.0 - 0.6 * (1 - y / depth) ** 2  # rounded bilge
            return (x, y, z * w * max(0.35, bot))
        return xf
    segs = 10
    xs = [-L / 2 + L * k / segs for k in range(segs + 1)]
    for k in range(segs):
        x0, x1 = xs[k], xs[k + 1]
        col = paint if k % 3 else rust
        rbox(bm, (x0, 0.0, -beam / 2), (x1 + 0.05, depth, beam / 2), 0.3, col, xf=xf_for(-L / 2, L / 2, 1 if k > segs * 0.75 else (-1 if k < 1 else 0)))
    rbox(bm, (-L / 2 + 1, depth - 0.2, -beam / 2 + 0.5), (L / 2 - 3, depth + 0.15, beam / 2 - 0.5), 0.1, deck)
    for k in range(40):  # rust streaks and blooms down the sides
        x = rng.uniform(-L / 2 + 2, L / 2 - 4)
        s = rng.choice((-1, 1))
        blob(bm, (x, rng.uniform(0.5, depth - 0.5), s * beam / 2 * 0.97), (rng.uniform(0.3, 0.8), rng.uniform(0.6, 1.8), 0.12), rust, segs=6)


def wreck_tanker(bm, C):
    rust = C(lin((0.38, 0.2, 0.12)))
    paint = C(lin((0.22, 0.24, 0.28)))
    red = C(lin((0.45, 0.12, 0.1)))
    deck = C(lin((0.3, 0.27, 0.22)))
    w = C(lin((0.75, 0.73, 0.68)))
    wreck_hull(bm, C, 60.0, 11.0, 6.0, rust, paint, deck)
    rbox(bm, (-28, 0.0, -5.4), (26, 1.6, 5.4), 0.2, red, xf=lambda p: (p[0], p[1], p[2] * (1.0 - 0.6 * (1 - p[1] / 6.0) ** 2)))  # antifouling below the waterline
    rbox(bm, (-27, 6.0, -4.5), (-17, 13.0, 4.5), 0.3, w)  # the bridge at the stern
    rbox(bm, (-26.5, 12.5, -5.5), (-17.5, 13.2, 5.5), 0.1, w)
    for k in range(4):
        rbox(bm, (-26.6, 8.0 + k * 1.2, -4.6), (-17.4, 8.6 + k * 1.2, 4.6), 0.0, C((0.04, 0.05, 0.06)))
    lathe(bm, (-22, 13, 0), [(0.0, 0.0), (1.6, 0.0), (1.4, 4.5), (0.0, 4.5)], rust, 12)  # the funnel
    for k in range(6):  # tank hatches and the pipe run along the deck
        x = -12 + k * 6.5
        lathe(bm, (x, 6.0, 0), [(0.0, 0.0), (1.2, 0.0), (1.2, 0.6), (0.0, 0.7)], rust, 12)
    tube(bm, [(-16, 6.6, 2.2), (25, 6.6, 2.2)], 0.35, rust, 8)
    tube(bm, [(-16, 6.6, -2.2), (25, 6.6, -2.2)], 0.35, rust, 8)
    # the split in the hull the oil seeps from (a dark, torn gash)
    blob(bm, (6, 4.5, 5.4), (3.0, 1.2, 0.5), C((0.02, 0.02, 0.02)), segs=8)


def wreck_freighter(bm, C):
    rust = C(lin((0.4, 0.22, 0.12)))
    paint = C(lin((0.15, 0.32, 0.28)))
    deck = C(lin((0.32, 0.28, 0.22)))
    w = C(lin((0.7, 0.68, 0.62)))
    blk = C((0.03, 0.03, 0.03))
    yel = C(lin((0.8, 0.65, 0.12)))
    wreck_hull(bm, C, 70.0, 12.0, 7.0, rust, paint, deck)
    rbox(bm, (-33, 7.0, -5), (-24, 14.0, 5), 0.3, w)
    lathe(bm, (-28, 14, 0), [(0.0, 0.0), (1.5, 0.0), (1.3, 4.0), (0.0, 4.0)], blk, 12)
    for h in range(3):  # open holds, the hatch covers fallen in, drums spilling out
        x = -16 + h * 15
        rbox(bm, (x - 5, 6.8, -4), (x + 5, 7.3, 4), 0.0, blk)
        rbox(bm, (x - 5.5, 6.9, -4.5), (x - 4.8, 8.2, 4.5), 0.1, rust)
        rbox(bm, (x + 4.8, 6.9, -4.5), (x + 5.5, 8.2, 4.5), 0.1, rust)
        rng = random.Random(h)
        for d in range(10):
            dx, dz = rng.uniform(-4, 4), rng.uniform(-3.3, 3.3)
            lathe(bm, (x + dx, 6.9 + rng.uniform(0, 0.6), dz), [(0.0, 0.0), (0.3, 0.0), (0.3, 0.88), (0.0, 0.88)], yel if d % 3 == 0 else rust, 10)
        # a crane post
        tube(bm, [(x - 6.5, 7, 0), (x - 6.5, 16, 0)], 0.35, rust, 8)
        tube(bm, [(x - 6.5, 15.5, 0), (x + 3, 10, 0)], 0.2, rust, 6)
    blob(bm, (10, 3.5, 6.0), (3.0, 1.4, 0.5), blk, segs=8)


def oil_patch(bm, C):
    o = C((0.02, 0.02, 0.025))
    lathe(bm, (0, 0, 0), [(0.0, 0.0), (1.0, 0.0), (0.0, 0.001)], o, 40, xf=lambda p: (p[0] * (1 + 0.18 * math.sin(math.atan2(p[2], p[0]) * 5)), p[1], p[2] * (1 + 0.15 * math.cos(math.atan2(p[2], p[0]) * 3))))


def seal(bm, C):
    """a harbour seal hauled out on the sand, head up (about 1.5 m), facing +z"""
    g = C(lin((0.55, 0.53, 0.5)))
    d = C(lin((0.35, 0.33, 0.32)))
    b = C(lin((0.75, 0.72, 0.66)))
    k = C((0.02, 0.02, 0.02))
    ttube(bm, [(0, 0.18, -0.75), (0, 0.24, -0.4), (0, 0.28, 0.0), (0, 0.32, 0.35), (0, 0.5, 0.6)], [0.08, 0.2, 0.26, 0.22, 0.13], g, 14)
    blob(bm, (0, 0.12, -0.05), (0.22, 0.1, 0.4), b, segs=12)  # pale belly
    for q in range(14):  # spots
        a = q * 2.4
        blob(bm, (math.sin(a) * 0.18, 0.4 + math.cos(a * 1.3) * 0.05, -0.5 + q * 0.07), (0.035, 0.02, 0.03), d, segs=6)
    ball(bm, (0, 0.62, 0.7), 0.15, g, 14)  # head
    blob(bm, (0, 0.58, 0.83), (0.08, 0.07, 0.07), b, segs=10)  # muzzle
    for s in (-1, 1):
        ball(bm, (s * 0.07, 0.68, 0.8), 0.028, k, 8)
        blob(bm, (s * 0.2, 0.08, 0.3), (0.06, 0.03, 0.14), d, (0, s * 0.5, 0), 8)  # fore flippers
        blob(bm, (s * 0.07, 0.15, -0.9), (0.05, 0.03, 0.14), d, (0, s * 0.4, 0), 8)  # hind flippers
    ball(bm, (0, 0.6, 0.88), 0.022, k, 6)  # nose


def recovery_barge(bm, C):
    """a small spill-recovery pontoon: deck, a tank, rails, an orange crane and a hose reel"""
    w = C(lin((0.9, 0.9, 0.88)))
    o = C(lin((1.0, 0.5, 0.12)))
    g = C(lin((0.3, 0.32, 0.36)))
    y = C(lin((0.98, 0.78, 0.15)))
    rbox(bm, (-3.0, -0.4, -2.0), (3.0, 0.4, 2.0), 0.2, g)
    rbox(bm, (-2.9, 0.4, -1.9), (2.9, 0.5, 1.9), 0.05, o)
    lathe(bm, (-0.6, 0.5, 0), [(0.0, 0.0), (1.2, 0.0), (1.2, 1.8), (0.9, 2.1), (0.0, 2.15)], w, 18)
    for s in (-1, 1):
        tube(bm, [(-2.9, 1.2, s * 1.9), (2.9, 1.2, s * 1.9)], 0.04, y, 4)
    tube(bm, [(2.0, 0.5, 0.0), (2.0, 3.2, 0.0), (3.6, 2.6, 0.0)], 0.12, o, 6)
    lathe(bm, (1.6, 1.0, 1.2), [(0.0, -0.3), (0.5, -0.3), (0.5, 0.3), (0.0, 0.3)], y, 14, axis="z")


ALL = {"seal": seal, "recovery_barge": recovery_barge, "person_bucket": person_bucket, "crew_rake": crew_rake, "crew_skimmer": crew_skimmer, "crew_rov": crew_rov,
       "wreck_tanker": wreck_tanker, "wreck_freighter": wreck_freighter, "oil_patch": oil_patch}
for _i in range(8):
    ALL["person_stand_%d" % _i] = person_stand(_i)
for _i in range(4):
    ALL["person_arm_%d" % _i] = person_arm(_i)
    ALL["person_lie_%d" % _i] = person_lie(_i)
    ALL["person_swim_%d" % _i] = person_swim(_i)

if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(ALL)):
        build_v2(nm, ALL[nm], lambda p, c: (0.0, 0.0))
