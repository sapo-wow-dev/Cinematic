"""Textures/PointRing.tga and PointThing.tga: Mouse Look's mark by the pointer
(Camera/MouseLook.lua). White with a black rim, 64 x 64, tinted in game (the
rim stays black): a ring with four ticks for a unit, a rounded square with a
dot for a body or an object. Drawn 4 times the size, shrunk for soft edges.

  python -I Media/make_point_marks.py
"""
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
BIG = 256  # (4 times the file)
WHITE, BLACK = (255, 255, 255, 255), (0, 0, 0, 255)


def ring(draw):
    for color, grow in ((BLACK, 10), (WHITE, 0)):
        draw.ellipse((56 - grow, 56 - grow, 200 + grow, 200 + grow), outline=color, width=22 + grow * 2)
        for box in ((117, 16, 139, 76), (117, 180, 139, 240), (16, 117, 76, 139), (180, 117, 240, 139)):
            draw.rounded_rectangle((box[0] - grow, box[1] - grow, box[2] + grow, box[3] + grow), 10 + grow, fill=color)


def thing(draw):
    for color, grow in ((BLACK, 10), (WHITE, 0)):
        draw.rounded_rectangle((44 - grow, 44 - grow, 212 + grow, 212 + grow), 46 + grow, outline=color,
                               width=22 + grow * 2)
        draw.ellipse((102 - grow, 102 - grow, 154 + grow, 154 + grow), fill=color)


for name, paint in (("PointRing", ring), ("PointThing", thing)):
    image = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    paint(ImageDraw.Draw(image))
    image.resize((64, 64), Image.LANCZOS).save(os.path.join(OUT, name + ".tga"))
    print("wrote", name)
