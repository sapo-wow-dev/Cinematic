"""Makes Craft Vision's own textures (Textures/CraftRing, CraftGlow, CraftFlare, CraftStreak, CraftFog, CraftDial .tga):
white art with the shape in the alpha, drawn added by the game. Ours, so sharp where the game's
128 px ping4, star4 and starburst are drawn up to 8 times their size. Run: python -I Tools/craft-textures.py"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Textures")


def save(name, alpha):
    a = np.clip(alpha, 0, 1)
    rgba = np.zeros(a.shape + (4,), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = (a * 255 + 0.5).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, name + ".tga"))
    print("wrote", name, a.shape[1], "x", a.shape[0])


def grid(n, m=None):
    m = m or n
    y, x = np.mgrid[0:m, 0:n].astype(np.float64)
    return (x - (n - 1) / 2) / (n / 2), (y - (m - 1) / 2) / (m / 2)


def main():
    # a ring: a bright thin line at 0.84 of the radius, a soft glow either side, nothing at the edge
    x, y = grid(512)
    r = np.hypot(x, y)
    d = r - 0.84
    ring = np.exp(-(d / 0.014) ** 2) + 0.35 * np.exp(-(d / 0.07) ** 2)
    ring *= np.clip((1 - r) / 0.12, 0, 1)
    save("CraftRing", ring)
    # a soft disc: smooth falloff, so a big faint glow has no shape (the game's star showed as an X)
    x, y = grid(128)
    r = np.hypot(x, y)
    t = np.clip(1 - r, 0, 1)
    save("CraftGlow", t * t * (3 - 2 * t) ** 1.0 * np.exp(-r * r * 1.5))
    # a circle mask for the item's icon: solid inside, a one-pixel soft edge
    x, y = grid(128)
    save("CraftCircle", np.clip((1 - np.hypot(x, y)) * 64 / 1.0, 0, 1))
    # a flare: a bright core, a long cross and two shorter diagonals, thin and fading
    x, y = grid(512)
    r = np.hypot(x, y)
    core = np.exp(-(r / 0.07) ** 2) + 0.35 * np.exp(-(r / 0.2) ** 2)
    rays = np.zeros_like(r)
    for ang, width, length in ((0, 0.012, 0.95), (np.pi / 2, 0.012, 0.95), (np.pi / 4, 0.008, 0.6), (-np.pi / 4, 0.008, 0.6)):
        u = x * np.cos(ang) + y * np.sin(ang)
        v = -x * np.sin(ang) + y * np.cos(ang)
        rays += np.exp(-(v / width) ** 2) * np.exp(-(np.abs(u) / (length * 0.45)) ** 2)
    save("CraftFlare", (core + 0.8 * rays) * np.clip((1 - r) / 0.1, 0, 1))
    # a streak: a spark's tail, bright at the head (the right), thin and tapering to the left
    x, y = grid(128, 32)
    head = (x + 1) / 2
    width = 0.12 + 0.5 * (1 - head)
    streak = np.exp(-(y / (0.18 * (0.25 + head))) ** 2) * head ** 2.2
    streak += 1.2 * np.exp(-(((x - 0.82) / 0.1) ** 2 + (y / 0.3) ** 2))
    del width
    save("CraftStreak", streak * np.clip((1 - np.abs(x)) / 0.05, 0, 1))
    # a stitch: a short plain dash of thread (even width, rounded ends, a faint twist), the same at both ends so it needs no head
    x, y = grid(128, 32)
    px, py = x * 64, y * 16
    dist = np.hypot(np.maximum(np.abs(px) - 46, 0), py)
    thread = np.clip((4.6 - dist) / 1.4, 0, 1) * (0.82 + 0.18 * np.sin(px * 0.85 + py * 1.3))
    save("CraftStitch", thread + 0.22 * np.exp(-(dist / 8) ** 2))
    # fog: two soft cloud puffs (smooth noise under a round falloff): no brush strokes, no sharp edges
    for i, seed in enumerate((7, 23)):
        rng = np.random.default_rng(seed)
        n = 256

        def blur(sig):  # (float noise, smoothed in the frequency domain: no 8-bit terraces)
            fx = np.fft.fftfreq(n)[:, None]
            fy = np.fft.fftfreq(n)[None, :]
            v = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-2 * (np.pi * sig) ** 2 * (fx ** 2 + fy ** 2))).real
            return (v - v.mean()) / (v.std() + 1e-9)

        f = blur(34) + 0.55 * blur(16) + 0.2 * blur(8)
        f = 1 / (1 + np.exp(-(1.6 * f + 1.0)))  # a soft lump, not a hard cut
        x, y = grid(n)
        r = np.hypot(x, y)
        fall = np.clip(1 - r, 0, 1) ** 1.6
        save("CraftFog%d" % i, f * fall * 0.9)
    # dials: rings with arcs, gaps and ticks, uneven round the circle so a turn can be seen (a plain ring looks the same turned)
    n = 256
    x, y = grid(n)
    r = np.hypot(x, y)
    th = np.arctan2(y, x)

    def band(r0, w):  # a soft-edged ring of radius r0
        return np.clip((w - np.abs(r - r0)) / 0.012, 0, 1)

    def arcs(spans):  # 1 inside any (start, end) in degrees
        d = np.zeros_like(r)
        for a0, a1 in spans:
            t = (np.degrees(th) - a0) % 360
            d = np.maximum(d, np.clip((((a1 - a0) % 360) - t) / 2.5, 0, 1) * np.clip(t / 2.5, 0, 1))
        return d

    fade = np.clip((1 - r) / 0.05, 0, 1)
    # dial 0: a thin outer ring, three arcs of unequal length inside it, 36 ticks between
    d0 = band(0.92, 0.01) * 0.8 + band(0.8, 0.028) * arcs([(10, 100), (140, 200), (240, 330)])
    ticks = (np.abs(((np.degrees(th) % 10) + 5) % 10 - 5) < 0.9) * ((r > 0.84) & (r < 0.9))
    d0 = d0 + ticks * 0.8
    save("CraftDial0", d0 * fade)
    # dial 1: a thin ring, a broken ring of dashes (long, short, long, short...) and a notch at the top
    dash = [(i * 30 + 2, i * 30 + (22 if i % 2 == 0 else 11)) for i in range(12)]
    d1 = band(0.9, 0.008) * 0.7 + band(0.76, 0.035) * arcs(dash)
    notch = (np.abs(np.degrees(th) + 90) < 1.6 + (r - 0.8) * 14) * ((r > 0.8) & (r < 0.97)) * (np.abs(np.degrees(th) + 90) < 6)
    save("CraftDial1", np.maximum(d1, notch * 0.9) * fade)


main()
