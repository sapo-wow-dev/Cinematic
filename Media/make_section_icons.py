"""Icons for the Nameplate Style pages' section bar (Options.lua's FolderTabs, look D):
Quick (a bolt), Default (a plate's bar), Layout (a cross with arrows), Auras (three
squares), Cast bar (a bar with a notch), Smart (a star). 64x64 white strokes on a
see-through background, tinted in the game. Our own, drawn from scratch here; usage:
make_section_icons.py Textures"""
import os
import sys
from PIL import Image, ImageDraw

N, S = 64, 4  # drawn this many times bigger, then shrunk, for smooth edges
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
W = (255, 255, 255, 255)
LINE = 5 * S


def canvas():
    img = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def p(*xy):
    return [v * S for v in xy]


def save(img, name):
    img.resize((N, N), Image.LANCZOS).save(os.path.join(OUT, name + ".tga"))


img, d = canvas()
d.polygon(p(36, 4, 12, 36, 30, 36, 26, 60, 52, 26, 34, 26, 38, 4), fill=W)
save(img, "SectionQuick")

img, d = canvas()
d.rounded_rectangle(p(6, 20, 58, 44), radius=8 * S, outline=W, width=LINE)
d.rounded_rectangle(p(12, 26, 36, 38), radius=3 * S, fill=W)
save(img, "SectionDefault")

img, d = canvas()
d.line(p(32, 8, 32, 56), fill=W, width=LINE)
d.line(p(8, 32, 56, 32), fill=W, width=LINE)
for tip in ((32, 4, 24, 14, 40, 14), (32, 60, 24, 50, 40, 50), (4, 32, 14, 24, 14, 40), (60, 32, 50, 24, 50, 40)):
    d.polygon(p(*tip), fill=W)
save(img, "SectionLayout")

img, d = canvas()
for box in ((6, 6, 28, 28), (36, 6, 58, 28), (6, 36, 28, 58)):
    d.rounded_rectangle(p(*box), radius=4 * S, outline=W, width=LINE)
d.rounded_rectangle(p(36, 36, 58, 58), radius=4 * S, fill=W)
save(img, "SectionAuras")

img, d = canvas()
d.rounded_rectangle(p(4, 22, 60, 42), radius=5 * S, outline=W, width=LINE)
d.rectangle(p(8, 26, 38, 38), fill=W)
d.line(p(18, 14, 18, 50), fill=W, width=LINE)
save(img, "SectionCast")

img, d = canvas()
d.polygon(p(32, 4, 39, 23, 60, 24, 44, 37, 49, 58, 32, 47, 15, 58, 20, 37, 4, 24, 25, 23), fill=W)
save(img, "SectionSmart")
