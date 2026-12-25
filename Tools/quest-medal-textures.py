"""Our own art for Quest Vision's medal (Tools/quest-vision-menu-plan.md), drawn here, no game art in it:
Textures/QuestMedal.tga (the coin, its groove empty), Textures/QuestMedalRing.tga (the gold that fills the groove),
Textures/QuestSpeech.tga (the bubble on it for someone to talk to) and Textures/QuestShaft.tga (the light over a quest object).
python -I Tools/quest-medal-textures.py"""
import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = pathlib.Path(__file__).resolve().parent.parent / "Textures"
N, BIG = 128, 512


def save(name, rgb, alpha):
    # Shrunk with the color weighted by its alpha, so no dark edge comes in.
    full = np.dstack([rgb * alpha[..., None], alpha * 255]).reshape(N, BIG // N, N, BIG // N, 4).mean(axis=(1, 3))
    a = full[..., 3:] / 255
    out = np.dstack([np.where(a > 0, full[..., :3] / np.maximum(a, 1e-6), 0), full[..., 3:]])
    Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), "RGBA").save(OUT / (name + ".tga"))


y, x = np.mgrid[0:BIG, 0:BIG].astype(float)
x, y = (x - (BIG - 1) / 2) / (BIG / 2), (y - (BIG - 1) / 2) / (BIG / 2)
r, light = np.hypot(x, y), np.clip(0.5 - (x + y) * 0.45, 0, 1)
dark, lit = np.array([74, 46, 20]), np.array([246, 206, 128])
rim = dark + (lit - dark) * (light ** 1.6)[..., None]
coin = np.ones((BIG, BIG, 3)) * [15, 11, 8]
coin[r > 0.69] = rim[r > 0.69] * 0.8
coin[r > 0.72] = [14, 10, 7]
coin[r > 0.88] = rim[r > 0.88]
coin[r > 0.95] = [16, 11, 7]
save("QuestMedal", coin, (r < 0.985).astype(float))
gold = np.ones((BIG, BIG, 3)) * [255, 207, 63]
gold[(r > 0.775) & (r < 0.825)] = [255, 242, 184]
save("QuestMedalRing", gold, ((r > 0.725) & (r < 0.875)).astype(float))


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
