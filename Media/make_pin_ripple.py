"""Rounded ring with a soft glow for the pin key's ripple (Frames.lua PinRipple):
64x64, white, a rounded rectangle's outline 8 px in from the edge, its alpha
falling off each side, so the game can tint it and draw it added on. The code
slices it in nine (24 px corners), so the ring follows any frame's size with
its corners round. Our own, made from scratch here;
usage: make_pin_ripple.py Textures/PinRipple.tga"""
import sys
from PIL import Image

N = 64
INSET = 8      # the ring's centre line, in from the edge
RADIUS = 14    # its corner radius
CORE = 1.5     # half the solid line's width
FALL = 6.0     # the glow each side of it
OUT = sys.argv[1] if len(sys.argv) > 1 else "PinRipple.tga"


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
