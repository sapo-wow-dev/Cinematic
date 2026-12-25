"""Art for Rounded and Hexagon action buttons (ActionBarStyle.lua), as make_action_rings.py makes Round's: for each,
ActionRounded... and ActionHex...: Mask (the icon's), Ring1 to 10 (the line round it, N pixels thick), Glow (casting,
pointed at, held down), Proc (a proc's band, reaching past the edge) and Band (where a proc's sparks show). And
ActionSparks.tga: the sparks, turned in game under a Band. 128x128, white on clear (tinted in game).
Our own, made from scratch here; usage: make_action_shapes.py Textures"""
import math
import os
import sys
from PIL import Image

N = 128
SQUARE = 41.0            # the icon on its 45 pixel button (2 in each side), as make_action_bevel.py
SCALE = N / SQUARE
SOFT = 1.0 * SCALE       # texture pixels an edge fades over: one screen pixel
CORNER = 10.0            # Rounded's corners, pixels
GLOW = 7.0               # how far in the glow fades, pixels
EDGE, SPREAD, PROC_IN, CORE = 20.5, 9.0, 10.0, 1.6  # a proc's band: make_action_rings.py's
OUT = sys.argv[1] if len(sys.argv) > 1 else "."


def rounded(x, y, half):
    """How far a point is outside the shape, half wide from its middle to its edge; negative: inside."""
    corner = CORNER / (SQUARE / 2) * half
    qx, qy = abs(x) - half + corner, abs(y) - half + corner
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - corner


def hexagon(x, y, half):
    """The same, a point at the top and one at the bottom, each half from the middle."""
    x, y, side = abs(x), abs(y), half * math.sqrt(3) / 2
    flat = max(x, x * 0.5 + y * math.sqrt(3) / 2) - side
    if flat <= 0:
        return flat
    best = 1e9
    for ax, ay, bx, by in ((side, 0, side, half / 2), (side, half / 2, 0, half)):
        t = min(1, max(0, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
        best = min(best, math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)))
    return best


def save(name, alpha):
    image = Image.new("RGBA", (N, N))
    image.putdata([(255, 255, 255, round(255 * min(1.0, max(0.0, alpha(x + 0.5 - N / 2, y + 0.5 - N / 2)))))
                   for y in range(N) for x in range(N)])
    image.save(os.path.join(OUT, name), compression=None)


def fade(past):
    return 0.5 - past / SOFT


HALF = N / 2 - SOFT / 2
WIDE = (N / 2) / (EDGE + SPREAD)  # texture pixels a button pixel is, on a proc's art


def glow(d):
    return 1 - d / SOFT if d > 0 else max(0.0, 1 + d / (GLOW * SCALE)) ** 2


def proc(d):
    d /= WIDE
    return 1.0 if abs(d) <= CORE else max(0.0, 1 - (abs(d) - CORE) / ((SPREAD if d > 0 else PROC_IN) - CORE)) ** 2.2


for name, shape in (("Rounded", rounded), ("Hex", hexagon)):
    save("Action%sMask.tga" % name, lambda x, y: fade(shape(x, y, HALF) + SOFT / 2))
    for size in range(1, 11):
        save("Action%sRing%d.tga" % (name, size),
             lambda x, y: fade(max(shape(x, y, HALF), -size * SCALE - shape(x, y, HALF))))
    save("Action%sGlow.tga" % name, lambda x, y: glow(shape(x, y, HALF) + SOFT / 2))
    save("Action%sProc.tga" % name, lambda x, y: proc(shape(x, y, EDGE * WIDE)))
    save("Action%sBand.tga" % name, lambda x, y: max(0.0, 1 - abs(shape(x, y, EDGE * WIDE)) / WIDE / 2.2) ** 1.5)


def sparks(x, y):
    """Three bright heads, each with a tail fading back 70 degrees."""
    angle = math.degrees(math.atan2(y, x)) % 360
    return max(max(0.0, 1 - ((120.0 * k - angle) % 360) / 70.0) ** 2 for k in range(3))


save("ActionSparks.tga", sparks)
