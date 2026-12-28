"""A key of the Keyboard Map (QoL/KeyboardMap.lua): a rounded square, 32x32, white on clear (tinted in the game), drawn
bigger and shrunk so its corners stay smooth. The game cuts it in nine (SLICE pixels in from each side), so one picture
makes a key of any width with the same corners, and rounds its icon as a mask. A clear pixel all around: nothing bleeds.
Our own, made from scratch here; usage, from the repo root:
python -I Media/make_key_cap.py"""
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Textures", "KeyCap.tga")
SIZE, RADIUS, SS = 32, 6, 16  # (KeyboardMap.lua's SLICE, 8: past the corner)

shape = Image.new("L", (SIZE * SS, SIZE * SS), 0)
ImageDraw.Draw(shape).rounded_rectangle((0, 0, SIZE * SS - 1, SIZE * SS - 1), radius=RADIUS * SS, fill=255)
image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
image.putalpha(shape.resize((SIZE, SIZE), Image.BOX))
image.save(OUT)
print("wrote", OUT)
