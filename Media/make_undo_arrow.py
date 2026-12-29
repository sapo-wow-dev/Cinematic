"""Draws Textures/UndoArrow.tga: a curved arrow back, white, tinted where it's drawn (the settings pages' Undo,
Options.lua's menu.AddUndo). python -I Media/make_undo_arrow.py"""
import os
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
SIZE, OVER = 32, 8
U = SIZE * OVER / 16  # (drawn on 16 units, as it's shown)


def at(*p):
    return [v * U for v in p]


mask = Image.new("L", (SIZE * OVER, SIZE * OVER), 0)
draw = ImageDraw.Draw(mask)
W = 1.5
# (The shaft, the turn on the right, and its end back along the bottom.)
top, bottom, right = 5.6, 12.6, 10
draw.rectangle(at(3.2, top - W / 2, right, top + W / 2), fill=255)
r = (bottom - top) / 2
box = [right - r - W / 2, top - W / 2, right + r + W / 2, bottom + W / 2]
draw.arc(at(*box), -90, 90, fill=255, width=round(W * U))
draw.rectangle(at(6.2, bottom - W / 2, right, bottom + W / 2), fill=255)
draw.ellipse(at(6.2 - W / 2, bottom - W / 2, 6.2 + W / 2, bottom + W / 2), fill=255)
# (The head: two strokes with round ends.)
tip = (2.6, top)
for dy in (-3, 3):
    draw.line(at(*tip, tip[0] + 3, top + dy), fill=255, width=round(W * U))
    for x, y in (tip, (tip[0] + 3, top + dy)):
        draw.ellipse(at(x - W / 2, y - W / 2, x + W / 2, y + W / 2), fill=255)
mask = mask.resize((SIZE, SIZE), Image.LANCZOS)
art = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
art.putalpha(mask)
art.save(os.path.join(OUT, "UndoArrow.tga"))
