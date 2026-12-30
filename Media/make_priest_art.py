"""The Priest's target frame, minimap ring, zone panel and cast bar in the stone of its own frame (the user, 2026-12-29: "Yes, build it"):
silver, violet in the shadows, a little of the wings' mint, and the name's strips in the banners' navy. make_class_kit.py calls it on the
files it has just written."""
import os

import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
LIGHT = np.array([.3, .59, .11], np.float32)


def stone(c):
    return np.clip((.055 - (c[..., 2] - c[..., 0])) / .03, 0, 1)


def tones():
    """-> the frame's own stone (its ring and its bars' rails), dark to light: how bright, and its colors."""
    f = np.asarray(Image.open(os.path.join(HERE, 'priest_frame.png')).convert('RGBA')).astype(np.float32) / 255
    y, x = np.mgrid[:f.shape[0], :f.shape[1]]
    r = np.hypot(x - 395, y - 543)
    ring = (r > 187) & (r < 214) & (x > 190) & (x < 600) & (y > 430) & (y < 745)
    rails = (x > 640) & (x < 1400) & (((y > 425) & (y < 441)) | ((y > 645) & (y < 664)))
    q = f[(ring | rails) & (f[..., 3] > .97) & (stone(f) > .5)][:, :3]
    q = q[np.argsort(q @ LIGHT)]
    bins = np.array([q[int(a * len(q)):max(int((a + .04) * len(q)), 1)].mean(0) for a in np.arange(0, 1, .04)])
    return bins @ LIGHT, bins


def silver(a, panel, light, bins):
    """a: colors and alpha, straight. panel: it has a name's strip."""
    c = a[..., :3]
    y, k = c @ LIGHT, max(a.shape) / 512.
    v = np.interp(y, [0, .2, .3, .45, .6, .75, .88, 1], [0, .13, .20, .31, .44, .61, .80, .92])
    v = np.clip(v + (y - nd.gaussian_filter(y, 2.5 * k)) * .55, 0, 1)
    n = np.stack([np.interp(v, light, bins[:, i]) for i in range(3)], -1)
    n = n * (np.maximum(v, .001) / np.maximum(n @ LIGHT, .02)).clip(0, 1.5)[..., None]
    dark = np.clip((.42 - v) / .25, 0, 1)[..., None]
    n = n * (1 - dark) + n * np.array([1.02, .93, 1.18]) * dark
    n = n * .72 + c * (v / np.maximum(y, .02))[..., None] * .28
    w = (stone(c) * np.clip((y - .05) / .08, 0, 1))[..., None]
    out = np.clip(n * w + c * (1 - w), 0, 1)
    if panel:
        g = nd.binary_opening((y < .40) & (a[..., 3] > .9), np.ones((5, 25)))
        lab, count = nd.label(g)
        g = lab == 1 + np.argmax(nd.sum(g, lab, range(1, count + 1)))
        g = nd.gaussian_filter(nd.binary_closing(g, iterations=3).astype(np.float32), .7)[..., None]
        shade = np.clip(nd.gaussian_filter(y, 1) / np.median(y[g[..., 0] > .9]), .45, 1.5)[..., None]
        out = out * (1 - g) + np.array([.105, .125, .235]) * shade * g
    return np.dstack([out, a[..., 3]])


def repaint():
    light, bins = tones()
    for name in ('TargetSmall', 'TargetTiny', 'MapRing', 'MapSquare', 'ZonePanel', 'CastBar'):
        path = os.path.join(HERE, '..', 'Textures', 'Priest' + name + '.tga')
        a = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255
        a = silver(a, name in ('ZonePanel', 'CastBar'), light, bins)
        Image.fromarray((a * 255 + .5).astype(np.uint8), 'RGBA').save(path, compression=None)
