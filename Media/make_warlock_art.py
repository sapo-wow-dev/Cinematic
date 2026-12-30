"""The Warlock's own steps in the class looks' art (the user, 2026-12-29): the great horn at its target frame's left end, that frame, the minimap ring
and the cast bar's horns in its player frame's violet, and the target's ring round its small frames' faces. Called by make_class_kit.py and
make_little_art.py (python Media/make_class_kit.py warlock, then python Media/make_little_art.py warlock). Dev copy only."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.interpolate import splev, splprep
from scipy.spatial import cKDTree

import make_class_kit as K

GRAY = np.array([.3, .59, .11], np.float32)
# The great horn on the painted bar end, with its spikes and iron collar and without wing and chain; the line down its middle, tip first.
HORN = [(107, 4), (122, 10), (140, 25), (152, 42), (162, 68), (166, 82), (165, 104), (163, 122), (152, 138), (149, 148), (137, 163), (122, 184), (121, 210), (122, 230),
        (134, 243), (143, 249), (161, 263), (171, 254), (188, 262), (205, 266), (221, 269), (227, 298), (220, 330), (208, 362), (190, 397), (180, 395), (168, 384), (150, 372),
        (136, 362), (110, 356), (98, 345), (76, 328), (62, 312), (55, 298), (38, 317), (34, 308), (47, 281), (38, 262), (24, 280), (5, 305), (2, 280), (20, 246), (5, 246),
        (10, 232), (38, 216), (36, 205), (41, 188), (38, 180), (14, 174), (22, 165), (48, 158), (58, 155), (74, 142), (70, 130), (60, 124), (66, 120), (88, 124), (108, 113),
        (110, 105), (120, 92), (124, 62), (120, 38)]
SPINE = [(107, 4), (131, 42), (143, 85), (131, 125), (103, 165), (82, 205), (84, 250), (113, 292), (158, 316), (212, 336)]
# Where that line goes on the target frame (the kit's pixels), and how thick the horn is there.
WAY, THICK = [(34, 48), (50, 94), (50, 154), (46, 214), (37.5, 274), (35, 334), (45, 378)], .66


def rough(n, s):
    return nd.gaussian_filter(n.astype(np.float32), s)[..., None]


def grid(a):
    v, u = np.mgrid[:a.shape[0], :a.shape[1]].astype(np.float32)
    return u - K.PAD, v + 45


def take(a, x, y):
    return np.dstack([nd.map_coordinates(a[..., i], [y - 45, x + K.PAD], order=1) for i in range(4)])


def line(points, n=1500):
    t, _ = splprep(np.array(points, float).T, s=0, k=3)
    c = np.array(splev(np.linspace(0, 1, n * 4), t)).T
    far = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]
    c = np.stack([np.interp(np.linspace(0, far[-1], n), far, c[:, i]) for i in (0, 1)], 1)
    g = np.gradient(c, axis=0)
    g /= np.hypot(*g.T)[:, None]
    return c, g, np.stack([-g[:, 1], g[:, 0]], 1)


def hookless(a):
    """The painted hook gone, and what it hid made good: the post, the corner (the top left one, flipped), the strap's ring (its own top, turned)."""
    x, y = grid(a)
    r = np.hypot(x - 145, y - 391)
    o = a.copy()
    o[(x < 61) | ((x < 146) & (y > 377) & ~((x > 112) & (y < 417) & (np.hypot(x - 143, y - 391) < 27)))] = 0
    post = (x >= 61) & (x < 87) & (y >= 322) & (y < 379)
    o = np.where(post[..., None], take(a, x, 320 + np.abs((y - 304) % 28 - 14)), o)
    o[(x >= 84) & (x < 112) & (y > 312) & (y < 360)] = 0
    rail = (x >= 84) & (x < 124) & (y >= 358) & (y < 379) & (r > 26)
    o = np.where(rail[..., None], take(a, 101 + np.abs((x - 84) % 24 - 12), np.minimum(y, 376.5)), o)
    corner = take(a, x, 102 + (379 - y) * 21 / 20) * ~((x > 84) & (y < 359))[..., None]
    w = (np.clip((100 - x) / 8, 0, 1) * ((x >= 61) & (x < 100) & (y >= 359 - np.clip(84 - x, 0, 9)) & (y <= 379)))[..., None]
    o = corner * w + o * (1 - w)
    left = (np.abs(np.degrees(np.arctan2(391 - y, x - 145))) >= 135) & (r > 12)
    o[left & (r < 28)] = 0
    ring = take(a, 145 + (391 - y), 391 + (x - 145))
    ring[..., :3] = np.where(ring[..., :1] > ring[..., 2:3] * 1.5, ring[..., 2:3], ring[..., :3])       # (the strap's red, come round with it)
    o[(x < 124) & (y > 379) & (r > 26)] = 0
    ring = ring * (left & (r < 27))[..., None]
    return ring + o * (1 - ring[..., 3:])


def horned(a, end):
    """The painted target frame, premultiplied, with the bar end's great horn unbent along its left end."""
    m = Image.new('L', (end.shape[1] * 4, end.shape[0] * 4), 0)
    ImageDraw.Draw(m).polygon([(x * 4 + 2, y * 4 + 2) for x, y in HORN], fill=255)
    cut = end * (np.asarray(m.resize((end.shape[1], end.shape[0]), Image.BOX), np.float32) / 255)[..., None]
    (src, along, across), (to, along2, across2) = line(SPINE), line([(x + K.PAD, y - 45) for x, y in WAY])
    v, u = np.mgrid[:a.shape[0], :a.shape[1]].astype(np.float32)
    at = np.stack([u.ravel(), v.ravel()], 1)
    d, i = cKDTree(to).query(at, distance_upper_bound=95)
    near = np.isfinite(d)
    i = np.where(near, i, 0)
    off = at - to[i]
    q = src[i] + across[i] * ((off * across2[i]).sum(1) / THICK)[:, None] + along[i] * ((off * along2[i]).sum(1) / THICK)[:, None]
    h = np.dstack([(nd.map_coordinates(cut[..., k], [q[:, 1], q[:, 0]], order=1) * near).reshape(u.shape) for k in range(4)])
    a = hookless(a)
    a[..., :3] *= 1 - nd.gaussian_filter(nd.shift(h[..., 3], (4, 5)), 3.5)[..., None] * .7 * (a[..., 3:] > 0)
    return (h + a * (1 - h[..., 3:])).astype(np.float32)


def plum(light, tint=(1.0, .95, 1.16)):
    """The player frame's violet for each light: redder in the dark, paler in the light."""
    k = np.clip(light * 1.8, 0, 1)
    return np.array([1.10, .82, 1.24]) * (1 - k) + np.array(tint) * k


def lively(pic):
    """The finished target frame, straight colors: brighter violet horn, steel with harder light, a redder strap, and four burning cracks for two dim ones."""
    px = 1 / K.TARGET / 1.2
    o, al = pic[..., :3], pic[..., 3].astype(np.float32)
    x, y = grid(pic)
    ring, level, y0 = np.hypot(x - 895, y - 279), np.hypot(x - 1025, y - 406), (o @ GRAY)[..., None]
    c = K.match((o * al[..., None]).astype(np.float32), al, px, .55, .45, .30) / np.maximum(al, .02)[..., None]
    light = (c @ GRAY)[..., None] * .6 + y0 * .4
    red = rough(np.clip((o[..., 0] - o[..., 2] * 1.5) * 9, 0, 1), .3 * px)
    horn = rough((((ring < 192) & (ring > 140) & (x > 705)) | (x < 40) | ((x < 70) & (y < 300))) & (level > 70) & (np.hypot(x - 768, y - 155) > 46), .5 * px)
    violet = np.clip(np.clip((light - .2) * 1.25 + .27, 0, 1) * plum(light) + (o - y0) * .35, 0, 1)
    steel = np.clip(np.clip((light - .2) * 1.12 + .225, 0, 1) * np.array([1.01, .965, 1.07]) + (o - y0) * .4, 0, 1)
    new = steel * (1 - horn) + violet * horn
    new = new * (1 - red) + np.clip(o * np.array([1.22, 1.0, 1.08]) * np.clip(light / np.maximum(y0, .04), .7, 1.5), 0, 1) * red
    hot = ((o[..., 1] > .45) & (o[..., 1] > o[..., 0] * 1.25)).astype(np.float32)

    def turned(h, deg):
        t = np.radians(deg)
        u, v = np.cos(t) * (x - 895) + np.sin(t) * (y - 279), -np.sin(t) * (x - 895) + np.cos(t) * (y - 279)
        return nd.map_coordinates(h * (ring < 192) * (ring > 136), [v + 279 - 45, u + 895 + K.PAD], order=1) * (ring < 186) * (ring > 143) * (level > 72)
    hot = np.maximum(hot, np.maximum(turned(hot * (x > 895), 52), turned(hot * (x < 895), -62)))        # (the painted two, turned round the ring)
    new = new + np.clip(rough(hot, 2.3 * px) * 2.4, 0, .7) * np.array([.16, .52, .06]) * al[..., None]
    for soft, much, less, col in ((.5, 2.2, 0, (.22, .80, .06)), (.35, 3.2, 1.0, (.80, 1., .42))):
        m = np.clip(rough(hot, soft * px) * much - less, 0, 1)
        new = new * (1 - m) + np.array(col) * m
    flat = rough((level < 50) | ((x > 86) & (x < 735) & (y > 122) & (y < 184)), .4 * px)
    return np.dstack([np.clip(new * (1 - flat) + o * flat, 0, 1), al])


def violet(a, where, px, horn=False):
    """A piece, premultiplied: its plum in the target ring's violet, the green as it is. where: only there; px: its pixels to one of the file's;
    horn: only what is plum there, not the steel round it."""
    al = a[..., 3:]
    c = a[..., :3] / np.maximum(al, 1 / 255)
    light = (c @ GRAY)[..., None]
    m = (1 - np.clip((c[..., 1] - np.maximum(c[..., 0], c[..., 2])) * 12, 0, 1)) * where
    if horn:
        red = nd.gaussian_filter(((c[..., 0] - c[..., 1]) / np.maximum(light[..., 0], .05) * (al[..., 0] > .5)).astype(np.float32), 2.5 * px)
        m = m * np.clip((red - .10) / .08, 0, 1)
    m = rough(m, px)
    seen = np.clip(light * 7, 0, 1)
    new = np.clip(np.clip((light - .2) * 1.35 + .215, 0, 1) * plum(light, (.97, .95, 1.12)) + (c - light) * .35, 0, 1) * seen + c * (1 - seen)
    return np.dstack([(c * (1 - m) + new * m) * al, al]).astype(np.float32)


def ringed(a, cx, cy):
    """The minimap's ring; its iron clamp and its gem's mount stay iron."""
    v, u = np.mgrid[:a.shape[0], :a.shape[1]]
    t = np.degrees(np.arctan2(u - cx, cy - v)) % 360
    b = K.tight(a)
    return violet(a, ~((np.abs(t - 43.5) < 8.5) | (np.abs(t - 180) < 9)), (b[2] - b[0]) / 512)


def ended(a, part, dots):
    """The cast bar or the zone's panel: the horn at both its ends, part of its width each."""
    b = K.tight(a)
    x = (np.arange(a.shape[1]) - b[0]) / (b[2] - b[0])
    return violet(a, ((x < part) | (x > 1 - part))[None], (b[2] - b[0]) / dots, True)


# ---- the small frames
# Stretches of the target's ring (degrees from the top, clockwise), one after another round the face: no clamp, no level, a crack in every other one.
ROUND, TURN, WIDE = [(326, 417), (266, 298), (157, 236), (266, 298), (236, 298)], -22, 4.4


def small_ring(px, py, cx, cy, face, samp):
    """The target frame's own ring round a small frame's face, WIDE points."""
    saved = []
    A = __import__('make_class_art')
    real, A.tga = A.tga, lambda pic, size, name, *_: saved.append(pic) if name.endswith('Small') else None
    r = K.pieces('warlock')
    try:
        K.target('warlock', r['target'], 'Warlock')
    finally:
        A.tga = real
    a = np.dstack([saved[0][..., :3] * saved[0][..., 3:], saved[0][..., 3]]).astype(np.float32)
    x, y = px - cx, py - cy
    ends = np.r_[0, np.cumsum([b - a_ for a_, b in ROUND])]
    q = (np.degrees(np.arctan2(x, -y)) - TURN) % 360 * ends[-1] / 360
    i = np.clip(np.searchsorted(ends, q, 'right') - 1, 0, len(ROUND) - 1)
    s = np.array([a_ for a_, _ in ROUND])[i] + q - ends[i]
    d, t = np.hypot(x, y) - face, np.radians(s)
    r = np.clip(145 + 3.5 * np.cos(np.radians(s - 30)) + d / WIDE * 45, 130, 205)      # (the painted ring is a little off its middle)
    g = samp(a, 895 + K.PAD + r * np.sin(t), 279 - 45 - r * np.cos(t)) * (np.clip((WIDE + .9 - d) * 8, 0, 1) * np.clip((d + .5) * 8, 0, 1))[..., None]
    e = (np.clip((WIDE + .15 - d) * 3 + .5, 0, 1) * np.clip((d + .35) * 3 + .5, 0, 1))[..., None]
    under = np.dstack([np.ones(d.shape + (3,), np.float32) * np.array([.085, .065, .10]) * e, e]).astype(np.float32)
    return g + under * (1 - g[..., 3:])


def green_eyes(art):
    """The skull's eyes, red in the painting, in the green the player frame's have."""
    v, u = np.mgrid[:art.shape[0], :art.shape[1]]
    c = art[..., :3]
    hot = rough(np.clip((c[..., 0] - c[..., 2] * 1.6 - .12) * 5, 0, 1) * ((v > 280) & (v < 372) & (u > 310) & (u < 480)), 1.)
    core = np.clip((c[..., 1:2] - .35) * 2.5, 0, 1)
    new = np.clip(c.max(2, keepdims=True) * (np.array([.24, .95, .10]) * (1 - core) + np.array([.80, 1., .42]) * core) * 1.05, 0, 1)
    return np.dstack([c * (1 - hot) + new * hot, art[..., 3]]).astype(np.float32)
