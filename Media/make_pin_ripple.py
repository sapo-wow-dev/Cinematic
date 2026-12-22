"""Rounded ring with a soft glow for the pin key's ripple (Frames.lua PinRipple):
256x256 (4 texture pixels to a screen unit, so the line is smooth, not blocky),
white, a rounded rectangle's outline 8 units in from the edge, its alpha falling
off each side, so the game can tint it and draw it added on. The code slices it
in nine (24 unit corners = 96 texture pixels), so the ring follows any frame's size
with its corners round. Our own, made from scratch here;
usage: make_pin_ripple.py Textures/PinRing.tga"""
import sys
from PIL import Image

N = 256
SCALE = N / 64.0   # texture pixels to a unit of the old 64 px layout
INSET = 8 * SCALE  # the ring's centre line, in from the edge
RADIUS = 14 * SCALE  # its corner radius
CORE = 0.75 * SCALE  # half the solid line's width (1.5 units wide)
FALL = 2.5 * SCALE   # the glow each side of it
OUT = sys.argv[1] if len(sys.argv) > 1 else "PinRing.tga"


def alpha(x, y):
    half = N / 2 - INSET
    qx = abs(x + 0.5 - N / 2) - (half - RADIUS)
    qy = abs(y + 0.5 - N / 2) - (half - RADIUS)
    outside = (max(qx, 0) ** 2 + max(qy, 0) ** 2) ** 0.5
    sd = outside + min(max(qx, qy), 0) - RADIUS
    t = max(0.0, 1 - max(0.0, abs(sd) - CORE) / FALL)
    return round(255 * t * t * (3 - 2 * t))


image = Image.new("RGBA", (N, N))
image.putdata([(255, 255, 255, alpha(x, y)) for y in range(N) for x in range(N)])
image.save(OUT)
