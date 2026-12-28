"""Chat Style's art (Style/ChatStyle.lua): backgrounds the game's chat window draws in place of its flat one, so they
keep its color, opacity and fades. White on clear, colored by the game. Our own, made from scratch here.
  ChatSoft   the background, fading out to the right over its last 45 %
  ChatRound  a rounded square, 64x64, corners 8: the game cuts it in nine (SLICE in ChatStyle.lua, 12 in from each side)
Usage, from the repo root: python -I Media/make_chat_art.py"""
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Textures")
WIDE, HIGH, SOLID = 512, 8, 0.55

soft = Image.new("L", (WIDE, HIGH), 255)
for x in range(WIDE):
    at = max(0.0, (x / (WIDE - 1) - SOLID) / (1 - SOLID))
    ImageDraw.Draw(soft).line((x, 0, x, HIGH), fill=round(255 * (1 - at)))

SIZE, RADIUS, SS = 64, 8, 16
round_ = Image.new("L", (SIZE * SS, SIZE * SS), 0)
ImageDraw.Draw(round_).rounded_rectangle((0, 0, SIZE * SS - 1, SIZE * SS - 1), radius=RADIUS * SS, fill=255)
round_ = round_.resize((SIZE, SIZE), Image.BOX)

for name, alpha in (("ChatSoft", soft), ("ChatRound", round_)):
    image = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    image.putalpha(alpha)
    image.save(os.path.join(OUT, name + ".tga"))
    print("wrote", name)
