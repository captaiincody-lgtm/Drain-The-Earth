"""Builds fonts/icons.ttf: a tiny colour font (COLR/CPAL, flat layered shapes like the game's cel look) with
the Robo-Dollar coin on U+024C (Ɍ) and the gem on U+E000. ui.gd puts it in front of the extended-Latin
fallback, so every "Ɍ" the game prints becomes the coin, and G.GM (U+E000) prints the gem. Colour glyphs
are drawn in their own colours, whatever colour the text around them is.

  coin  a gold coin with a gear-toothed rim (the robot's mint), four rivets, a shine, and an embossed Ɍ
        (the letter's outline is taken from DejaVu Sans Bold)
  gem   a cut teal gem: crown and pavilion facets in their own shades, a dark outline, a sparkle

Run:  python3 tools/make_icons.py      (needs `pip install fonttools`; DejaVu Sans Bold for the Ɍ)
"""
import math
import os

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UPM = 1000
ASC, DESC = 900, -200
W = 1000           # the icons' advance
C = (500, 330)     # their centre (sits a little above the baseline, like a capital letter's middle)
R = 400            # their radius


def poly(pen, pts):
    pen.moveTo(pts[0])
    for p in pts[1:]:
        pen.lineTo(p)
    pen.closePath()


def circle(pen, cx, cy, r, n=32, rev=False):
    pts = [(round(cx + math.cos(a) * r), round(cy + math.sin(a) * r)) for a in [i / n * math.tau for i in range(n)]]
    poly(pen, list(reversed(pts)) if rev else pts)


def glyph(draw):
    pen = TTGlyphPen(None)
    draw(pen)
    return pen.glyph()


def main():
    dv = TTFont("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
    gs = dv.getGlyphSet()
    rname = dv.getBestCmap()[0x024C]
    rb = dv["glyf"][rname]
    rb.recalcBounds(dv["glyf"])
    rw, rh = rb.xMax - rb.xMin, rb.yMax - rb.yMin
    k = 430 / rh  # the letter's height on the coin

    def letter(dx, dy):
        def d(pen):
            tp = TransformPen(pen, (k, 0, 0, k, C[0] - (rb.xMin + rw / 2) * k + dx, C[1] - (rb.yMin + rh / 2) * k + dy))
            gs[rname].draw(tp)
        return d

    cx, cy = C
    teeth = []
    T = 14
    for i in range(T * 2):
        a = i / (T * 2) * math.tau
        r = R if i % 2 == 0 else R - 34
        for aa in (a, a + math.tau / (T * 4)):
            teeth.append((round(cx + math.cos(aa) * r), round(cy + math.sin(aa) * r)))

    def rivets(pen):
        for q in range(4):
            a = q * math.pi / 2 + math.pi / 4
            circle(pen, cx + math.cos(a) * (R - 70), cy + math.sin(a) * (R - 70), 22, 12)

    def rivet_hi(pen):
        for q in range(4):
            a = q * math.pi / 2 + math.pi / 4
            circle(pen, cx + math.cos(a) * (R - 70) - 6, cy + math.sin(a) * (R - 70) + 6, 9, 10)

    def shine(pen):  # a crescent of light, upper left
        pts = []
        for i in range(17):
            a = math.radians(110 + i * 5)
            pts.append((round(cx + math.cos(a) * (R - 100)), round(cy + math.sin(a) * (R - 100))))
        for i in range(17):
            a = math.radians(190 - i * 5)
            pts.append((round(cx + 18 + math.cos(a) * (R - 135)), round(cy - 18 + math.sin(a) * (R - 135))))
        poly(pen, pts)

    layers = {
        "coin.teeth": (lambda p: poly(p, teeth), 0),
        "coin.rim": (lambda p: circle(p, cx, cy, R - 40, 48), 1),
        "coin.face": (lambda p: circle(p, cx, cy, R - 92, 48), 2),
        "coin.shine": (shine, 3),
        "coin.rivets": (rivets, 4),
        "coin.rivhi": (rivet_hi, 3),
        "coin.shadow": (letter(14, -22), 4),
        "coin.letter": (letter(0, 0), 5),
    }
    # the gem: a crown over a girdle over a pavilion
    gy = cy + 120
    top = cy + 330
    tipy = cy - 400
    xL, xR = cx - 380, cx + 380
    tl, tr = cx - 210, cx + 210
    m1, m2 = cx - 130, cx + 130
    n1, n2 = cx - 70, cx + 70
    out = 22
    gl = {
        "gem.outline": (lambda p: poly(p, [(xL - out, gy), (tl - out * .6, top + out), (tr + out * .6, top + out), (xR + out, gy), (cx, tipy - out * 1.5)]), 6),
        "gem.c1": (lambda p: poly(p, [(xL, gy), (tl, top), (n1, top), (m1, gy)]), 7),
        "gem.c2": (lambda p: poly(p, [(m1, gy), (n1, top), (n2, top), (m2, gy)]), 8),
        "gem.c3": (lambda p: poly(p, [(m2, gy), (n2, top), (tr, top), (xR, gy)]), 9),
        "gem.p1": (lambda p: poly(p, [(xL, gy), (m1, gy), (cx, tipy)]), 9),
        "gem.p2": (lambda p: poly(p, [(m1, gy), (m2, gy), (cx, tipy)]), 10),
        "gem.p3": (lambda p: poly(p, [(m2, gy), (xR, gy), (cx, tipy)]), 11),
        "gem.spark": (lambda p: poly(p, [(cx - 200, top - 30), (cx - 180, top - 95), (cx - 115, top - 115), (cx - 180, top - 135), (cx - 200, top - 200),
                                          (cx - 220, top - 135), (cx - 285, top - 115), (cx - 220, top - 95)]), 12),
    }
    palette = [(0.69, 0.43, 0.08, 1), (0.91, 0.62, 0.15, 1), (1.0, 0.8, 0.32, 1), (1.0, 0.95, 0.7, 1), (0.55, 0.33, 0.05, 1),
               (1.0, 0.97, 0.82, 1), (0.03, 0.27, 0.42, 1), (0.47, 0.97, 0.98, 1), (0.31, 0.91, 0.94, 1), (0.16, 0.77, 0.89, 1),
               (0.08, 0.59, 0.78, 1), (0.05, 0.47, 0.7, 1), (1.0, 1.0, 1.0, 1)]
    order = [".notdef", "coin", "gem"] + list(layers) + list(gl)
    glyphs = {".notdef": glyph(lambda p: None), "coin": glyph(lambda p: poly(p, teeth)), "gem": glyph(gl["gem.outline"][0])}
    for nm, (fn, _) in list(layers.items()) + list(gl.items()):
        glyphs[nm] = glyph(fn)
    fb = FontBuilder(UPM, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap({0x024C: "coin", 0xE000: "gem"})
    fb.setupGlyf(glyphs)
    # (each glyph's left side bearing must be its own left edge, or FreeType shifts the layers apart)
    lsb = {}
    for g in order:
        gg = glyphs[g]
        gg.recalcBounds(None) if hasattr(gg, "coordinates") and gg.numberOfContours else None
        lsb[g] = getattr(gg, "xMin", 0) if gg.numberOfContours else 0
    fb.setupHorizontalMetrics({g: (W, lsb[g]) for g in order})
    fb.setupHorizontalHeader(ascent=ASC, descent=DESC)
    fb.setupNameTable({"familyName": "Drain Icons", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=ASC, sTypoDescender=DESC, usWinAscent=ASC, usWinDescent=-DESC)
    fb.setupPost()
    fb.setupCOLR({"coin": [(n, c) for n, (f, c) in layers.items()], "gem": [(n, c) for n, (f, c) in gl.items()]}, version=0)
    fb.setupCPAL([palette])
    os.makedirs(os.path.join(ROOT, "fonts"), exist_ok=True)
    out = os.path.join(ROOT, "fonts", "icons.ttf")
    fb.save(out)
    print("wrote", out)


if __name__ == "__main__":
    main()
