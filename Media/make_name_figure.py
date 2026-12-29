"""Draws Textures/NameFigure.tga: a person seen from the front, on a soft shadow, for Name Style's Size and distance
preview (Plates/NamePage.lua). 106 units across and down: the body 100 high from the top, its feet's shadow under it.
python -I Media/make_name_figure.py"""
import os
from PIL import Image, ImageChops, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
SIZE, OVER = 128, 8
UNIT = SIZE * OVER / 106
BODY = (255, 255, 255)  # (tinted where it's drawn: with a nameplate, or without)


def at(x, y):
    return (x + 53) * UNIT, (y + 100.5) * UNIT


def curve(a, b, c, n=24):
    return [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * b[0] + t * t * c[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * b[1] + t * t * c[1])
            for t in (i / n for i in range(n + 1))]


big = (SIZE * OVER, SIZE * OVER)
body, shadow = Image.new("L", big, 0), Image.new("L", big, 0)
ImageDraw.Draw(shadow).ellipse([*at(-30, -5), *at(30, 5)], fill=80)
draw = ImageDraw.Draw(body)
draw.ellipse([*at(-10, -100), *at(10, -80)], fill=255)
half = [(23, -38), (15, -36), (12, -58), (13, 0), (2, 0), (0, -34)]
shape = curve((-19, -72), (0, -84), (19, -72)) + half + [(-x, y) for x, y in reversed(half[:-1])]
draw.polygon([at(*p) for p in shape], fill=255)
body, shadow = (m.resize((SIZE, SIZE), Image.LANCZOS) for m in (body, shadow))
alpha = ImageChops.lighter(body, shadow)
# (The color goes black only where the shadow alone is.)
color = Image.composite(Image.new("RGB", (SIZE, SIZE), BODY), Image.new("RGB", (SIZE, SIZE)), body.point(lambda v: min(255, v * 2)))
color.putalpha(alpha)
color.save(os.path.join(OUT, "NameFigure.tga"))
