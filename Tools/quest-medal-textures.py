"""Our own art for Quest Vision's medal (Tools/quest-vision-menu-plan.md), drawn here, no game art in it:
Textures/QuestMedal.tga (the coin, its groove empty), Textures/QuestMedalRing.tga (the gold that fills the groove),
Textures/QuestMedalHalfL.tga and QuestMedalHalfR.tga (its left and right half, for a mob with two objectives),
Textures/QuestMedalSplit.tga (the two bars between them), Textures/QuestSpeech.tga (the bubble on it for someone to talk to) and Textures/QuestShaft.tga (the light over a quest object).
python -I Tools/quest-medal-textures.py"""
import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = pathlib.Path(__file__).resolve().parent.parent / "Textures"
# (64: shown at about 28, and the game shrinks a .tga without smoothing it. At 128, with a hairline by the groove, the
# line broke into dots and the edge into steps. So: no line under 0.05 wide, every edge soft, and no bigger file.)
N, BIG = 64, 1024


def save(name, rgb, alpha):
    # Shrunk with the color weighted by its alpha, so no dark edge comes in.
    full = np.dstack([rgb * alpha[..., None], alpha * 255]).reshape(N, BIG // N, N, BIG // N, 4).mean(axis=(1, 3))
    a = full[..., 3:] / 255
    out = np.dstack([np.where(a > 0, full[..., :3] / np.maximum(a, 1e-6), 0), full[..., 3:]])
    Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), "RGBA").save(OUT / (name + ".tga"))


def edge(at, wide):  # (0 inside at, 1 outside it, over wide)
    return np.clip((r - at) / wide + 0.5, 0, 1)


y, x = np.mgrid[0:BIG, 0:BIG].astype(float)
x, y = (x - (BIG - 1) / 2) / (BIG / 2), (y - (BIG - 1) / 2) / (BIG / 2)
r, light = np.hypot(x, y), np.clip(0.5 - (x + y) * 0.45, 0, 1)
dark, lit = np.array([112, 72, 30]), np.array([246, 206, 128])
rim = dark + (lit - dark) * (light ** 1.3)[..., None]
coin = np.ones((BIG, BIG, 3)) * [15, 11, 8]
coin += (rim - coin) * edge(0.84, 0.05)[..., None]
coin += (np.array([16, 11, 7]) - coin) * edge(0.93, 0.035)[..., None]
save("QuestMedal", coin, 1 - edge(0.965, 0.055))
gold = np.ones((BIG, BIG, 3)) * [255, 207, 63]
gold += (np.array([255, 232, 140]) - gold) * np.clip(1 - np.abs(r - 0.765) / 0.075, 0, 1)[..., None]
groove = edge(0.685, 0.05) * (1 - edge(0.85, 0.05))
save("QuestMedalRing", gold, groove)
# (Split: a bar of the coin's own rim across the groove at the top and bottom, and the gold stopping short of it.
# QuestMarks.lua SPLIT_GAP is where the gold starts, as a part of the circle.)
for name, side in (("L", -x), ("R", x)):
    save("QuestMedalHalf" + name, gold, groove * np.clip((side - 0.115) / 0.05 + 0.5, 0, 1))
save("QuestMedalSplit", rim, edge(0.67, 0.05) * (1 - edge(0.88, 0.05)) * (1 - np.clip((np.abs(x) - 0.05) / 0.05 + 0.5, 0, 1)))


def speech(n=512):
    # In the way of the game's cursor icons beside it: a thick dark outline, lit from the top.
    shape = Image.new("L", (n, n))
    d = ImageDraw.Draw(shape)
    d.rounded_rectangle((60, 90, 452, 350), 110, fill=255)
    d.polygon([(130, 320), (110, 440), (250, 340)], fill=255)
    outline = shape.filter(ImageFilter.MaxFilter(29))
    ramp = np.linspace(0, 1, n)[:, None, None]
    body = (np.array([255, 252, 238]) * (1 - ramp) + np.array([214, 178, 112]) * ramp) * np.ones((n, n, 1))
    im = Image.merge("RGBA", (*Image.new("RGB", (n, n), (22, 15, 9)).split(), outline))
    im.paste(Image.fromarray(body.astype(np.uint8), "RGB"), (0, 0), shape)
    d = ImageDraw.Draw(im)
    for dot in (165, 256, 347):
        d.ellipse((dot - 26, 194, dot + 26, 246), fill=(92, 58, 24, 255))
    im = im.crop((46, 60, 466, 480))  # (square, the bubble as big in it as it goes)
    im.resize((128, 128), Image.LANCZOS).save(OUT / "QuestSpeech.tga")


def shaft(w=128, h=256):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x, up = (x - (w - 1) / 2) / (w / 2), 1 - y / (h - 1)
    wide = 0.30 + 0.12 * up
    a = 0.55 * np.exp(-(x / wide) ** 2 * 1.6) + 0.45 * np.exp(-(x / 0.09) ** 2)
    a *= np.clip(up * 9, 0, 1) * (1 - up) ** 1.15 * np.clip((1 - np.abs(x)) * 5, 0, 1)
    im = np.full((h, w, 4), 255, np.uint8)
    im[..., 3] = np.clip(a * 255, 0, 255)
    Image.fromarray(im, "RGBA").save(OUT / "QuestShaft.tga")


speech()
shaft()
