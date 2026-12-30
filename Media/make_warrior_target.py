"""The Warrior's target frame (Themes 2.0; the user, 2026-12-29: "A, the axe"): its player frame's own iron rails and gold clasp, and the bar end's axe
at their end; and its red for the plates of its cast bar and zone's name ("Yes, all three"). Nothing to run here: make_class_art.py target warrior calls
frame(), make_class_kit.py warrior calls red()."""
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
GRAYS = np.array([.3, .59, .11], np.float32)
ROOM = 220                  # pixels more at the bars' end, for the axe
HAFT, TALL = 1424, 388      # the haft's middle, over the rails' ends, and its height: pixels of warrior_frame.png
# The axe on Media/kit/warrior-end.png's painted part, off its shield.
AXE = [(-9, 250), (60, 262), (92, 350), (96, 130), (176, 130), (176, 200), (161, 205), (160, 392), (181, 392), (191, 440), (190, 488), (191, 505),
       (191, 530), (100, 530), (60, 565), (-9, 565)]


def painting():
    return np.asarray(Image.open(os.path.join(HERE, 'warrior_frame.png')).convert('RGBA'), np.float32) / 255


def axe():
    """-> it, premultiplied, its haft's middle and half its height."""
    e = np.asarray(Image.open(os.path.join(HERE, 'kit', 'warrior-end.png')).convert('RGBA'), np.float32)[195:823, 414:1063] / 255
    m = Image.new('L', (e.shape[1] * 4, e.shape[0] * 4), 0)
    ImageDraw.Draw(m).polygon([(x * 4, y * 4) for x, y in AXE], fill=255)
    al = e[..., 3] * np.asarray(m.resize((e.shape[1], e.shape[0]), Image.LANCZOS), np.float32) / 255
    p, k = np.dstack([e[..., :3] * al[..., None], al])[134:560, :195], TALL / 390.
    size = (round(p.shape[1] * k), round(p.shape[0] * k))
    return np.dstack([np.asarray(Image.fromarray(p[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]).clip(0, 1), 139 * k, 193 * k


def frame(ground):
    """-> as make_class_plain.make: the picture, its holes, the name's room; ROOM pixels wider."""
    import make_class_plain as plain
    pic, hole, name = plain.make('warrior', ground)
    H, W = pic.shape[:2]
    v, u = np.mgrid[:H, :W].astype(np.float32)
    q, paint = plain.K['warrior'], painting()
    cx, cy, R = q['c']
    r, out = np.hypot(u - cx, v - cy), R + q['band']
    pre, old = (np.dstack([a[..., :3] * a[..., 3:], a[..., 3]]) for a in (paint, pic))
    bars, x = pre.copy(), np.arange(W)
    # The rails go on to the ring where the shield and the inner clasp are (long names ran into that one).
    for y0, y1, to, a, b in ((300, 452, 706, 706, 900), (452, 640, 700, 705, 1000), (640, 790, 660, 680, 1240)):
        bars[y0:y1] = pre[y0:y1][:, np.where(x < to, a + plain.pong(to - 1 - x, b - a), x).astype(int)]
    dark = np.zeros_like(bars)
    dark[(u > cx) & (u < 1404) & (v > 436) & (v < 650)] = (.03, .03, .035, 1)
    bars = plain.over(bars, dark)
    bars *= ((u > cx + 100) & (r > out - 3))[..., None] * (np.clip((v - 331) / 6, 0, 1) * np.clip((711 - v) / 8, 0, 1))[..., None]     # (no flame, no chain)
    bars = plain.over(plain.ink((r < out) & (r > R - 2)) * (r >= out - 1)[..., None], bars)
    p = np.where(((r < out + .5) | (u < cx + 100))[..., None], old, bars)
    for n in ('health', 'power'):
        p[hole[n]] = 0
    p = np.pad(p, ((0, 0), (0, ROOM), (0, 0)))
    p[:, HAFT + 1:] = 0
    a, mid, half = axe()
    a, mid = a[:, ::-1], a.shape[1] - mid
    lay, y, x = np.zeros_like(p), round(519 - half), round(HAFT - mid)
    lay[y:y + a.shape[0], x:x + a.shape[1]] = a
    shade = np.clip(1 - (nd.distance_transform_edt(lay[..., 3] < .5) - 4) / 16, 0, 1) * .55
    p[..., :3] *= 1 - (shade * (p[..., 3] > .5))[..., None]
    p = plain.over(plain.over(lay, plain.ink(lay[..., 3] > .5, 5)), p)
    pic = np.dstack([np.clip(p[..., :3] / np.maximum(p[..., 3:], 1 / 255), 0, 1), p[..., 3].clip(0, 1)]).astype(np.float32)
    return pic, {k: np.pad(m, ((0, 0), (0, ROOM))) for k, m in hole.items()}, (585, 1330, name[2])


def red(p, pad):
    """p: the kit's cut sheet, its colors at pad: the two brown plates take the frame's red, dark for dark and light for light."""
    src = painting()[372:420, 720:1320, :3].reshape(-1, 3)
    light = src @ GRAYS
    ramp = np.stack([b.mean(0) for b in np.array_split(src[np.argsort(light)], 48)])
    at = ramp @ GRAYS
    for x0, x1, y0, y1 in ((196, 924, 300, 362), (1312, 1812, 230, 284)):
        q = p[y0:y1, x0 + pad:x1 + pad]
        c = q[..., :3]
        hi = c.max(2)
        brown = np.clip((c[..., 0] / np.maximum(c[..., 2], .01) - 1.35) * 5, 0, 1) * np.clip((.66 - c[..., 1] / np.maximum(c[..., 0], .01)) * 14, 0, 1) * (hi > .03)
        lab, _ = nd.label(nd.binary_opening(brown > .5, iterations=4))
        plate = lab == np.argmax(np.bincount(lab.ravel())[1:]) + 1
        m = nd.gaussian_filter(nd.binary_fill_holes(nd.binary_dilation(plate, iterations=3)).astype(np.float32), 1)[..., None]
        y = c @ GRAYS
        y = y * np.median(light) / np.median(y[plate])
        new = np.stack([np.interp(y, at, ramp[:, i]) for i in range(3)], -1) * np.where(y > at[-1], y / at[-1], np.where(y < at[0], y / at[0], 1))[..., None]
        q[..., :3] = c * (1 - m) + new.clip(0, 1) * m
