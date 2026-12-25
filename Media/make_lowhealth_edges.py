"""Vitals Vision's edges, redrawn 2026-12-24 (LowHealthThemes.lua): our own, made from scratch here, soft edges only.
White or grey, tinted by the theme, like make_lowhealth.py's. (make_lowhealth.py's Soak, Smoke, Glow, Rime, Fur and Bolt
stay for themes players changed or made before.)

  python -I Media/make_lowhealth_edges.py [name...]     (from the addon folder; names: only those, by function below)

  Seep    (for Soak) blood or water soaking in: heavy and uneven, pooled dark at the rim; its light a wide wet sheen
  Shroud  (for Smoke) billowing smoke lit from inside: its light runs along the billows, so dark smoke shows in the dark
  Halo    (for Glow) a dark rim with the light burning on its inner side, in soft wisps
  Hoar    (for Rime) frost breathing in: a pale crust in soft feathers, no drawn crystals and no outline
  Pelt    (for Fur) soft strands reaching in, thick and uneven
  Bolt2   (for Bolt) a thin forked bolt with a soft light round it
  Heat    wide, uneven tongues of rising heat, tiling both ways (its mask, HeatMask, is make_lowhealth.py's)"""
import pathlib, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = pathlib.Path(__file__).resolve().parent.parent / "Textures" / "LowHealth"
W, H = 1024, 512


def smoothstep(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(h, w, size, seed, octaves=4, wrap=False, tall=1):
    """Smooth noise, 0-1 (mean 0.5), its largest lumps about size pixels; tall: stretched downward."""
    rng, total, amp = np.random.default_rng(seed), np.zeros((h, w)), 1.0
    for _ in range(octaves):
        n = gaussian_filter(rng.standard_normal((h, w)), (size * tall, size), mode="wrap" if wrap else "reflect")
        total += n / n.std() * amp
        size, amp = max(size / 2, 0.8), amp * 0.5
    return np.clip(0.5 + total / total.std() * 0.18, 0, 1)


def warped(a, dx, dy):
    y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    return map_coordinates(a, [y + dy, x + dx], order=1, mode="reflect")


Y, X = np.mgrid[0:H, 0:W]
x, y = X / (W - 1) * 2 - 1, Y / (H - 1) * 2 - 1
R = (np.abs(x) ** 3.2 + np.abs(y) ** 3.2) ** (1 / 3.2)  # (1 mid-edge, more in the corners)


def save(name, grey, alpha, levels=48, half=False):
    if half:  # (soft all over: half size is plenty, and a quarter of the file)
        grey, alpha = (np.asarray(Image.fromarray(np.asarray(a, np.float32)).resize((W // 2, H // 2), Image.LANCZOS))
                       for a in (grey, alpha))
    grey, alpha = (np.round(np.clip(a, 0, 1) * levels) / levels for a in (grey, alpha))
    grey = np.where(alpha > 0, grey, 0)
    g = (grey * 255 + 0.5).astype(np.uint8)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.dstack([g, g, g, (alpha * 255 + 0.5).astype(np.uint8)]), "RGBA").save(
        OUT / (name + ".tga"), compression="tga_rle")


def streaks(seed, across, along, turn=0.0):
    """Noise drawn out toward the middle: across and along its lumps' sizes; turn: leaning to one side."""
    angle = np.arctan2(y, x * 1.6) / (2 * np.pi) + 0.5
    n = noise(512, 4096, across, seed, 3, wrap=True, tall=along / across)
    return map_coordinates(n, [np.clip(R, 0, 1.4) / 1.4 * 511, ((angle + turn * R) % 1) * 4096], order=1, mode="grid-wrap")


def seep():
    big, mid = noise(H, W, 60, 1, 2), noise(H, W, 24, 2, 3)
    drift = noise(H, W, 40, 3, 2) - 0.5
    lobes = warped(big, drift * 90, np.roll(drift, 200, 1) * 90)
    inside = R - (0.77 - (lobes - 0.5) * 0.36 - (mid - 0.5) * 0.10)
    body = smoothstep(-0.07, 0.15, inside)
    depth = smoothstep(0.0, 0.36, inside)
    grey = 0.95 - 0.66 * depth + (mid - 0.5) * 0.36
    save("Seep", grey, body * (0.40 + 0.58 * depth), half=True)
    # the sheen: wide, on the wet front, stronger where it runs thick, gone at the rim
    sheen = np.exp(-((inside - 0.09) / 0.095) ** 2) * (0.25 + 0.75 * smoothstep(0.36, 0.68, lobes * 0.55 + mid * 0.45))
    save("SeepGlow", np.ones_like(R), sheen * 0.8, half=True)


def shroud():
    a, b = noise(H, W, 75, 11, 2) - 0.5, noise(H, W, 75, 12, 2) - 0.5
    puffs = warped(noise(H, W, 42, 13, 4), a * 150, b * 150)
    puffs = gaussian_filter(puffs, 2.5)
    big = noise(H, W, 85, 14, 2)
    inside = R - (0.72 - (big - 0.5) * 0.30 - (puffs - 0.5) * 0.46)
    body = smoothstep(-0.10, 0.26, inside)
    # lit from the middle: the side of a billow that faces it is bright
    soft = gaussian_filter(puffs, 7)
    gy, gx = np.gradient(soft)
    d = np.hypot(x * 1.8, y) + 1e-6
    lit = gx * x * 1.8 / d + gy * y / d
    lit = np.clip(0.5 + lit / (lit.std() * 5), 0, 1)
    depth = smoothstep(0.05, 0.5, inside)
    save("Shroud", 0.42 + 0.75 * (lit - 0.5) + 0.7 * (puffs - 0.5) - 0.22 * depth, body * (0.62 + 0.36 * depth), half=True)
    edge = np.exp(-((inside - 0.14) / 0.16) ** 2)
    save("ShroudGlow", np.ones_like(R), edge * smoothstep(0.30, 1.0, lit * 0.6 + puffs * 0.45) * 0.85, half=True)


def halo():
    big, wisps = noise(H, W, 90, 21, 3), streaks(22, 60, 110, 0.05)
    fine = noise(H, W, 40, 24, 4)
    reach = R + (big - 0.5) * 0.24 + (wisps - 0.5) * 0.10
    save("Halo", 0.55 + 0.5 * (big - 0.5), smoothstep(0.62, 1.04, reach) ** 1.2 * 0.92, half=True)
    light = smoothstep(0.52, 0.84, reach) ** 1.3 * (1 - 0.74 * smoothstep(0.86, 1.10, reach))
    save("HaloGlow", np.ones_like(R), light * (0.45 + 0.65 * smoothstep(0.25, 0.8, 0.55 * wisps + 0.45 * fine)) * 0.95, half=True)


def hoar():
    big = noise(H, W, 70, 31, 3)
    bend = (noise(H, W, 45, 34, 2) - 0.5) * 40
    feathers = gaussian_filter(warped(streaks(32, 30, 60), bend, bend), 3)
    clumps, grain = noise(H, W, 26, 36, 3), noise(H, W, 4, 35, 2)
    frost = 0.40 * feathers + 0.44 * clumps + 0.16 * grain
    inside = R - (0.76 - (big - 0.5) * 0.26 - (frost - 0.5) * 0.26)
    body = smoothstep(-0.11, 0.26, inside)
    depth = smoothstep(0, 0.4, inside)
    save("Hoar", 0.74 + 1.0 * (frost - 0.5) - 0.34 * depth, body * (0.45 + 0.47 * depth))
    save("HoarGlow", np.ones_like(R), np.exp(-((inside - 0.08) / 0.12) ** 2) * (0.45 + 0.55 * smoothstep(0.34, 0.68, frost)) * 0.75, half=True)


def pelt():
    big = noise(H, W, 80, 41, 3)
    bend = (noise(H, W, 60, 44, 1) - 0.5) * 30
    locks, hairs = streaks(42, 34, 70, 0.05), streaks(43, 14, 60, 0.05)
    strands = gaussian_filter(warped(0.68 * locks + 0.32 * hairs, bend, bend), 7)
    inside = R - (0.77 - (big - 0.5) * 0.30 - (strands - 0.5) * 0.22)
    body = smoothstep(-0.09, 0.20, inside)
    depth = smoothstep(0.02, 0.42, inside)
    save("Pelt", 0.66 + 0.95 * (strands - 0.5) - 0.38 * depth, body * (0.5 + 0.47 * depth), half=True)
    save("PeltGlow", np.ones_like(R), np.exp(-((inside - 0.10) / 0.12) ** 2) * (0.42 + 0.58 * smoothstep(0.32, 0.72, strands)) * 0.85, half=True)


def bolt2():
    n = 256
    rng, acc = np.random.default_rng(57), np.zeros((n * 2, n * 2))

    def path(p, q, rough):
        pts = [np.array(p, float), np.array(q, float)]
        while rough > 0.7:
            out = [pts[0]]
            for a, b in zip(pts, pts[1:]):
                d = b - a
                out += [(a + b) / 2 + np.array([-d[1], d[0]]) / (np.hypot(*d) + 1e-6) * rng.normal(0, rough), b]
            pts, rough = out, rough * 0.55
        return pts

    def stroke(pts, power, fade):
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            k = power * (1 - fade * i / len(pts))
            for t in np.linspace(0, 1, max(2, int(np.hypot(*(b - a)) * 2))):
                px, py = a + (b - a) * t
                if 0 <= px < 2 * n - 1 and 0 <= py < 2 * n - 1:
                    acc[int(py), int(px)] = max(acc[int(py), int(px)], k)
    main = path((280, 24), (232, 486), 42)
    stroke(main, 1, 0.35)
    for at, dx, dy, power in ((0.28, 120, 120, 0.55), (0.5, -130, 110, 0.6), (0.68, 80, 100, 0.4)):
        p = main[int(at * len(main))]
        stroke(path(p, p + (dx, dy), 18), power, 0.9)
    core = gaussian_filter(acc, 1.3)
    glow = sum(gaussian_filter(acc, s) / gaussian_filter(acc, s).max() * k for s, k in ((5, 0.34), (16, 0.24)))
    a = np.clip(core / core.max() * 1.15 + glow, 0, 1)
    yy, xx = np.mgrid[0:2 * n, 0:2 * n] / (2 * n - 1) * 2 - 1
    a *= smoothstep(1.0, 0.8, np.maximum(abs(xx), abs(yy)))
    a = np.asarray(Image.fromarray(a.astype(np.float32)).resize((n, n), Image.LANCZOS))
    save("Bolt2", np.ones((n, n)), a, 64)


def heat():
    n = 512
    a = noise(n, n, 34, 61, 3, wrap=True) - 0.5
    tongues = noise(n, n, 15, 62, 3, wrap=True, tall=4)
    yy, xx = np.mgrid[0:n, 0:n]
    t = map_coordinates(tongues, [yy, xx + a * 80], order=1, mode="grid-wrap")
    big = noise(n, n, 60, 63, 1, wrap=True)
    save("Heat", np.ones((n, n)), smoothstep(0.42, 0.95, t * 0.75 + big * 0.4) * 0.95, 32)


ALL = {f.__name__: f for f in (seep, shroud, halo, hoar, pelt, bolt2, heat)}


def make(name):
    ALL[name]()


if __name__ == "__main__":
    names = sys.argv[1:] or list(ALL)
    with ProcessPoolExecutor(min(7, len(names))) as pool:
        list(pool.map(make, names))
    print("made", " ".join(names), "in", OUT)
