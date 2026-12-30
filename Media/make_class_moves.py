"""Themes 2.0, what moves on nine class frames (the user approved each one's preview, 2026-12-28): the game's pictures and the drawer's numbers.
From the repo root: python Media/make_class_moves.py [class ...]      then make_class_art.py <class>, which calls Cut below.
Media/moves/<class>.py is each preview's own script: the art, the timing, and frame(seconds), the approved picture this is held against
(python Media/make_class_moves.py check <class>: draws the game's files by the drawer's numbers and compares).
Textures/<Class><Piece>.tga, ...Small, ...Tiny. The numbers go between the marks in Style/Class/ClassFrames.lua. Dev copy only (.pkgmeta).

A piece: file, box in points (its middle is what it turns and grows about), layer (over the art 1 and up, under it -1 and down), add (light),
alpha (before its first step), mask, then its groups: { seconds a round, where in it it starts, steps }.
A step: kind, when, how long, two numbers, smoothing. fade from, to; move right, up; turn degrees (+ against the clock); grow by x, y; flip (32 pictures).
"""
import importlib
import os
import re
import sys
import time

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path[:0] = [HERE, os.path.join(HERE, 'moves')]
CLASSES = ('warlock', 'druid', 'paladin', 'mage', 'shaman', 'priest', 'evoker', 'monk', 'demonhunter')
TITLE = {'demonhunter': 'DemonHunter'}
SIZES = (('', 4, 0), ('Small', 2, 40), ('Tiny', 1, 70))
DOTS = 256 / 236                              # the smallest frame picture's pixels a point
EASE, OUT, IN = 'IN_OUT', 'OUT', 'IN'


def mod(key):
    return importlib.import_module(key)


def Cut(key, art):
    """The still picture without what moves on it."""
    m = mod(key)
    if key == 'warlock':
        return np.dstack([np.clip(m.ART, 0, 1), m.hA]).astype(np.float32)
    if key == 'shaman':
        art[:, :768, 3] = m.BASE[..., 3]
        return art
    if key in ('druid', 'mage', 'priest', 'monk'):
        a = np.clip(m.CUT[..., 3:], 0, 1)
        # (paint nobody sees keeps the painting's color, so nothing bleeds into an edge)
        return np.where(a > 1 / 255, np.dstack([np.clip(m.CUT[..., :3] / np.maximum(a, 1 / 255), 0, 1), a]), np.dstack([art[..., :3], a])).astype(np.float32)
    return art                                # (paladin, evoker, demonhunter: everything lies on it or under it)


def pow2(v, low=4, high=512):
    n = low
    while n < .85 * v and n < high:
        n *= 2
    return n


class Out:
    def __init__(self, key):
        from make_class_art import LEFT, PX, S, TOP, at
        self.key, self.title, self.pieces, self.saved = key, TITLE.get(key, key.capitalize()), [], {}
        self.at, self.left, self.top, self.px, self.pt = at, LEFT, TOP, PX, S / PX

    def points(self, box):
        x0, y0, x1, y1 = box
        x, y = self.at(x0 / self.px + self.left, y0 / self.px + self.top)
        return [x, y, round((x1 - x0) * self.pt, 2), round((y1 - y0) * self.pt, 2)]

    def save(self, name, cells, w, h, add, sharpen, most, tiny):
        """cells: colors times alpha, or light to add (3 deep). w, h: a cell's size in points."""
        sheet = len(cells) > 1
        for suffix, by, sharp in SIZES:
            cw, ch = tiny if tiny and by == 1 else (pow2(w * DOTS * by, high=most[0]), pow2(h * DOTS * by, high=most[1]))
            across = 8 if sheet else 1
            im = Image.new('RGBA', (cw * across, ch * (len(cells) // across)))
            for i, c in enumerate(cells):
                if add:
                    c = np.dstack([c[..., :3], c[..., :3].max(-1)])
                p = np.dstack([np.asarray(Image.fromarray(c[..., j].astype(np.float32)).resize((cw, ch), Image.LANCZOS)) for j in range(4)])
                a = np.clip(p[..., :3].max(-1, keepdims=True) if add else p[..., 3:], 0, 1)
                seen = a > 1 / 255
                clear = c[..., :3].reshape(-1, 3).sum(0) / max(float(c[..., 3].sum()), 1e-6)       # (nothing's own color: its picture's)
                rgb = np.where(seen, np.clip(p[..., :3] / np.maximum(a, 1 / 255), 0, 1), np.clip(clear, 0, 1))
                q = Image.fromarray((np.dstack([rgb, a]) * 255 + .5).astype(np.uint8), 'RGBA')
                if sharp and sharpen:
                    s = q.convert('RGB').filter(ImageFilter.UnsharpMask(.8, sharp, 0))
                    s.putalpha(q.getchannel('A'))
                    q = s
                im.paste(q, (i % across * cw, i // across * ch))
            im.save(os.path.join(ROOT, 'Textures', name + suffix + '.tga'), compression=None)

    def piece(self, name, cells, box, *groups, layer=1, add=False, alpha=None, sharpen=False, most=(512, 512), tiny=None, mask=None, grown=(1, 1)):
        name = self.title + name
        b = self.points(box)
        if name not in self.saved:
            self.saved[name] = True
            cells = cells if isinstance(cells, list) else [cells]
            most = (min(most[0], 128), min(most[1], 128)) if len(cells) > 1 and most == (512, 512) else most
            for c in cells:                   # (nothing may be cut at its cell's side)
                edge = max(np.abs(c[:, 0]).max(), np.abs(c[:, -1]).max(), np.abs(c[0]).max(), np.abs(c[-1]).max())
                if edge > .06:
                    print('  %s: %.2f at its side' % (name, edge))
                    break
            self.save(name, cells, b[2], b[3], add, sharpen, most, tiny)
        gx, gy = grown
        b = [round(b[0] - b[2] * (gx - 1) / 2, 2), round(b[1] - b[3] * (gy - 1) / 2, 2), round(b[2] * gx, 2), round(b[3] * gy, 2)]
        self.pieces.append(dict(file=name, box=b, layer=layer, add=add, alpha=alpha, mask=mask, groups=[g for g in groups if g]))

    def lua(self):
        n = lambda v: ('%.3f' % v).rstrip('0').rstrip('.') if '.' in '%.3f' % v else '%d' % v
        n0 = lambda v: '0' if n(v) in ('-0', '') else n(v)
        out = []
        for p in self.pieces:
            s = '{ "%s", { %s }' % (p['file'], ', '.join(n0(v) for v in p['box']))
            s += ', layer = %d' % p['layer'] if p['layer'] != 1 else ''
            s += ', add = true' if p['add'] else ''
            s += ', alpha = ' + n0(p['alpha']) if p['alpha'] is not None else ''
            s += ', mask = "%s"' % p['mask'] if p['mask'] else ''
            for per, start, steps in p['groups']:
                s += ',\n\t\t{ %s, %s' % (n0(per), n0(start % per))
                line = 0
                for k, a, d, u, v, ease in steps:
                    q = '{ "%s", %s, %s' % (k, n0(a), n0(d)) + ('' if k == 'flip' else ', %s, %s' % (n0(u), n0(v))) + (', "%s"' % ease if ease else '') + ' }'
                    s += (',\n\t\t\t' if line % 5 == 0 and len(steps) > 3 else ', ') + q
                    line += 1
                s += ' }'
            out.append('\t' + s + ' },')
        return '\n'.join(out)


# ---- pictures and steps
def seen(p):
    return np.abs(p).max(-1) > .004


def tight(p, pivot=None, pad=4, scale=2):
    """The part of a (half size) picture that holds anything, and its box in the painting's pixels; with a pivot: that in its very middle."""
    y, x = np.nonzero(seen(p))
    x0, x1, y0, y1 = x.min() - pad, x.max() + 1 + pad, y.min() - pad, y.max() + 1 + pad
    if pivot:
        cx, cy = pivot[0] / scale, pivot[1] / scale
        rx, ry = int(np.ceil(max(cx - x0, x1 - cx))), int(np.ceil(max(cy - y0, y1 - cy)))
        x0, x1, y0, y1 = cx - rx, cx + rx, cy - ry, cy + ry
    w, h = int(round(x1 - x0)), int(round(y1 - y0))
    v, u = np.mgrid[:h, :w] + .0
    c = [v + y0, u + x0]
    q = np.dstack([nd.map_coordinates(p[..., j], c, order=1) for j in range(p.shape[2])])
    return q, tuple(t * scale for t in (x0, y0, x0 + w, y0 + h))


def around(cells, pad=4):
    """Several pictures of one place, in the box that holds them all."""
    m = np.max([np.abs(c).max(-1) for c in cells], 0)
    _, b = tight(np.dstack([m] * 3), pad=pad)
    x0, y0, x1, y1 = [int(v / 2) for v in b]
    big = [np.pad(c, ((8, 8), (8, 8), (0, 0))) for c in cells]
    return [c[y0 + 8:y1 + 8, x0 + 8:x1 + 8] for c in big], b


def turned(q, deg):
    """A picture turned about its middle, + to the way a clock goes."""
    a = np.radians(deg)
    h, w = q.shape[:2]
    v, u = np.mgrid[:h, :w] + .5
    u, v = u - w / 2, v - h / 2
    c = [v * np.cos(a) - u * np.sin(a) + h / 2 - .5, u * np.cos(a) + v * np.sin(a) + w / 2 - .5]
    return np.dstack([nd.map_coordinates(q[..., j], c, order=1) for j in range(q.shape[2])])


def fades(keys, ease=EASE, by=1.):
    return [('fade', a, b - a, u * by, v * by, ease) for (a, u), (b, v) in zip(keys, keys[1:])]


def turns(keys, by=1.):
    return [('turn', a, b - a, (v - u) * by, 0, EASE) for (a, u), (b, v) in zip(keys, keys[1:]) if abs(v - u) > 1e-6]


def there_and_back(kind, half, u, v=0):
    return [(kind, 0, half, u, v, EASE), (kind, half, half, -u, -v, EASE)]


def breath(per, lo, hi, start=0.):
    """Weakest at 0, strongest halfway; start: where in it it begins."""
    return (per, start, [('fade', 0, per / 2, lo, hi, EASE), ('fade', per / 2, per / 2, hi, lo, EASE)])


def showing(when, long, top=1.):
    """Seen only for a while."""
    return [('fade', when, long, top, top, None), ('fade', when + long, .01, 0, 0, None)]


def split(events, loop):
    """Where a round can begin so nothing runs over its end: how much later than the preview's 0."""
    if all(a + d < loop - .005 for a, d in events):
        return 0.
    for a, d in sorted(events):
        c = (a + d + .02) % loop
        if all((e - c) % loop + f < loop - .005 for e, f in events):
            return c
    raise ValueError('no room in the round')


def demonhunter(o):
    m = mod('demonhunter')
    for n, start in (('left', 0), ('right', 13 / 32)):
        x, y, w, h = m.FIREBOX[n]
        o.piece('Fire' + n.capitalize(), [m.fire(n, k) for k in range(32)], (x, y, x + w, y + h), (m.FIRELOOP, start * m.FIRELOOP, [('flip', 0, m.FIRELOOP, 0, 0, None)]))
    x, y, w, h = m.EYEBOX
    keys = [(t, .1 + .9 * (.5 - .5 * np.cos(np.pi * t / 2)) ** 1.3) for t in (0, 2, 4)]
    o.piece('Eyes', m.EYES, (x, y, x + w, y + h), (4, 0, fades(keys)), alpha=.1)
    for n in m.BLADES:
        x, y, w, h = m.GLINTBOX[n]
        at, long = m.START[n], m.LONG[n]
        o.piece('Glint' + n.capitalize(), [m.glint(n, k) for k in range(32)], (x, y, x + w, y + h), (m.LOOP, 0, [('flip', at, long, 0, 0, None)] + showing(at, long)), layer=2, alpha=0)


def priest(o):
    m = mod('priest')
    for n, per in (('left', 23), ('right', 27)):
        pivot, _, _, keys = m.TASSEL[n]
        q, b = tight(m.PIECE[n], pivot)
        by = (per if VARY else m.SWAYLOOP) / m.SWAYLOOP     # (rounds of their own, so the two never line up the same way)
        o.piece('Tassel' + n.capitalize(), turned(q, -keys[0][1]), b, (m.SWAYLOOP * by, 0, turns([(t * by, v) for t, v in keys])), sharpen=True)
    q, b = tight(m.GLOW)
    o.piece('Glow', q, b, breath(m.GLOWLOOP, .15, 1.), layer=2, add=True, alpha=.15)
    p = np.zeros((64, 64, 4), np.float32)
    m.mote(p, 64, 64, 1., 1.)
    mote, half = p[14:50, 14:50], 36          # (18 half pixels each way)
    for x, y, up, side, d, at, size, top in m.MOTES:
        c = split([(at, d)], m.LOOP)
        a = (at - c) % m.LOOP
        r, u = half * size, o.pt
        o.piece('Mote', mote, (x - r, y - r, x + r, y + r), (m.LOOP, -c, [
            ('move', a, d, 0, up * u, None), ('move', a, d / 2, side * u, 0, EASE), ('move', a + d / 2, d / 2, -.8 * side * u, 0, EASE),
            ('fade', a, d / 4, 0, top, EASE), ('fade', a + d / 2, d / 2, top, 0, EASE)]), layer=3, alpha=0)


def warlock(o):
    m = mod('warlock')
    b = (340, 690, 484, 810)
    o.piece('Eyeball', m.BALL, b, layer=-5, sharpen=True)
    times = sorted({t for t, _ in m.LOOKX} | {t for t, _ in m.LOOKY})
    look = [(t, m.key(t, m.LOOKX), m.key(t, m.LOOKY)) for t in times]
    for name, pic, layer, by in (('Iris', m.IRIS, -4, .75), ('Pupil', m.PUPIL, -3, 1.)):
        o.piece(name, pic, b, (m.LOOP, 0, [('move', a, e - a, (x1 - x0) * by * o.pt, -(y1 - y0) * by * o.pt, EASE) for (a, x0, y0), (e, x1, y1) in zip(look, look[1:]) if (x0, y0) != (x1, y1)]), layer=layer)
    # (a blink is a sheet, not two lids: they'd need a mask round the eye)
    at, long = m.SHUT[1][0], 1.
    lids = []
    for k in range(32):
        s, q = m.key(at + long * (k + .5) / 32, m.SHUT), np.zeros_like(m.BALL)
        for p, y in ((m.LOW, m.LOWWAY * (1 - s)), (m.UP, -m.UPWAY * (1 - s))):
            t = np.dstack([nd.shift(p[..., i], (y, 0), order=1) for i in range(4)])
            if p is m.UP:
                t[:max(0, int(-y))] = 0
            t = t * m.near[..., None]
            q = t + q * (1 - t[..., 3:])
        lids.append(q)
    lids[0] = lids[0] * 0
    lids[-1] = lids[-1] * 0
    o.piece('Blink', lids, b, (m.LOOP, 0, [('flip', at, long, 0, 0, None)] + showing(at, long)), layer=-2, alpha=0)
    for name, (z, p), seed, per in (('GlowEyes', m.GE, 1, 6.), ('GlowLeft', m.GL, 2, 6.), ('GlowRight', m.GR, 3, 4.)):
        v = np.random.default_rng(seed).uniform(.25, 1, int(per / .48))
        keys = [(per * i / len(v), v[i % len(v)]) for i in range(len(v) + 1)]
        o.piece(name, np.pad(p, ((2, 2), (2, 2), (0, 0))), (z[1].start * 2 - 4, z[0].start * 2 - 4, z[1].stop * 2 + 4, z[0].stop * 2 + 4), (per, 0, fades(keys)), alpha=keys[0][1])
    flip = lambda per, start: (per, start * per, [('flip', 0, per, 0, 0, None)])
    other = [c[:, ::-1] for c in m.CE]
    (x, y), w = m.EYE0, m.EYEW
    left, right = (x, y, x + w, y + 128), (804 - x - w, y, 804 - x, y + 128)
    o.piece('EyeFireLeft', m.CE, left, flip(4., 0), layer=2)
    o.piece('EyeFireRight', other, right, flip(4., 13 / 32), layer=2)
    # The light that runs up the cracks, and the eyes' flare at its end.
    for x, y, w, h, at, up, stays, down, top in m.RUNS:
        o.piece('CrackLight', m.LIGHT, (x - w / 2, y - h / 2, x + w / 2, y + h / 2), (m.RUN, 0, [('fade', at, up, 0, top, OUT), ('fade', at + up + stays, down, top, 0, EASE)]), alpha=0)
    flare = (m.RUN, 0, [('fade', m.EYESAT, .3, 0, 1, OUT), ('fade', m.EYESAT + 1, 1.3, 1, 0, EASE)])
    o.piece('FlareLeft', m.FLARE, left, flare, flip(3., 0), layer=3, alpha=0)
    o.piece('FlareRight', [c[:, ::-1] for c in m.FLARE], right, flare, flip(3., 0), layer=3, alpha=0)
    other = [c[:, ::-1] for c in m.CC]
    for x, y, r, wd, st, per, ph in m.CRACKS:
        o.piece('CrackFire' + ('Right' if x > 402 else 'Left'), m.CC if x > 402 else other, (x - wd * .75, y - wd * 2.5 + 4, x + wd * .75, y + wd * .5 + 4), flip(per, ph), layer=2, alpha=st)


def evoker(o):
    m = mod('evoker')
    q, b = tight(m.MOUTH)
    o.piece('Mouth', q, b, breath(6, .08, .42), alpha=.08)
    for (n, glows), per in zip(m.GLOWS.items(), (9.7, 11.3, 12.9, 10.3, 13.9)):
        q, b = tight(m.gems.PIC[n])
        c = split([(a, d) for a, d, _ in glows], m.LOOP)
        steps = [s for a, d, top in sorted(((a - c) % m.LOOP, d, t) for a, d, t in glows) for s in (('fade', a, d * .38, 0, top, EASE), ('fade', a + d * .38, d * .62, top, 0, EASE))]
        o.piece('Gem' + n.capitalize(), q, b, (max(per, steps[-1][1] + steps[-1][2] + .5) if VARY else m.LOOP, -c, steps), alpha=0)       # (a round of its own each)
    for x, y, dx, up, sway, size, per, st, life, top in m.EMBERS:
        c = split([(st, life)], per)
        a, u = (st - c) % per, o.pt
        s0, s1 = (.72, 1.27) if y > 300 else (1.5, .95)
        r = size * 2.5 / 2
        go = [('move', a, life, dx * u, up * u, None), ('move', a, life / 2, sway * u, 0, EASE), ('move', a + life / 2, life / 2, -sway * u, 0, EASE), ('grow', a, life, s1 / s0, s1 / s0, None),
              ('fade', a, life * .07, 0, top, None)]
        box = (x - r, y - r, x + r, y + r)
        o.piece('EmberCool', m.COOL, box, (per, -c, go + [('fade', a + life * .7, life * .3, top, 0, None)]), layer=2, alpha=0, grown=(s0, s0))
        o.piece('EmberHot', m.HOT, box, (per, -c, go + [('fade', a + life * .25, life * .45, top, top * .1, None), ('fade', a + life * .7, life * .05, top * .1, 0, None)]), layer=3, alpha=0, grown=(s0, s0))


def shaman(o):
    m = mod('shaman')
    T = 2 * np.pi
    for side, name in enumerate(('Left', 'Right')):
        o.piece('Lava' + name, [m.lava(side, k) for k in range(32)], m.SHOULDER[side][0], (m.LAVA, 0, [('flip', 0, m.LAVA, 0, 0, None)]), sharpen=True)
    for (n, _, _, (a, b, c, d), sec, ph, up, lean, _), f, l, (px, py) in zip(m.PART, m.FIELD, m.LAYER, m.MID):
        if not n.startswith('chip'):
            cells = []
            for k in range(32):
                s = T * (k / 32 + ph)
                g = np.radians(lean) * np.sin(s + 1.1)
                x, y = m.X[b:d, a:c], m.Y[b:d, a:c]
                dy, dx = f * (-up * (.45 - .55 * np.cos(s)) + g * (x - px)), -f * g * (y - py)
                cells.append(np.dstack([nd.map_coordinates(l[..., i], [y - b - dy, x - a - dx], order=1) for i in range(4)]))
            o.piece('Rock' + n.capitalize(), cells, (a, b, c, d), (sec, 0, [('flip', 0, sec, 0, 0, None)]), sharpen=True)
            continue
        q = np.zeros((m.H, m.W, 4), np.float32)
        q[b:d, a:c] = l
        q, box = tight(q, (px, py), scale=1)
        q = turned(q, lean * np.sin(1.1))
        box = [box[0], box[1] + .1 * up, box[2], box[3] + .1 * up]        # (at its lowest, where its round begins)
        # its lean runs 1.1 radians ahead of its rise: a part of a swing first, the rest of it last
        t0, t1 = (T / 4 - 1.1) / T * sec, (3 * T / 4 - 1.1) / T * sec
        top, low = -lean, lean
        now = -lean * np.sin(1.1)
        o.piece('Chip' + n.split()[1].capitalize(), q, box, (sec, ph * sec, there_and_back('move', sec / 2, 0, 1.1 * up * o.pt) + [
            ('turn', 0, t0, top - now, 0, OUT), ('turn', t0, t1 - t0, low - top, 0, EASE), ('turn', t1, sec - t1, now - low, 0, IN)]), sharpen=True)
    for i, ((z, g), (_, _, _, ts)) in enumerate(zip(m.GLOW, m.GEM), 1):
        on = [(t, m.RISE + m.FALL) for t in ts if t]
        c = split(on, m.LOOP)
        steps = [s for t in sorted((t - c) % m.LOOP for t, _ in on) for s in (('fade', t, m.RISE, 0, 1, EASE), ('fade', t + m.RISE, m.FALL, 1, 0, EASE))]
        q = np.zeros((m.H // 2, m.W // 2, 3), np.float32)
        q[z] = g
        q, b = tight(q)
        o.piece('Gem%d' % i, q, b, (m.LOOP, -c, steps), add=True, alpha=0)
    F = m.STEP
    for side, strikes in m.STRIKE.items():
        for t, i, j in strikes:
            for arc, at, flash in ((i, t, (.8, .55)), (j, t + 3 * F, (.9, .45, .18))):
                z, b = m.BOLT[side][arc]
                box = (z[1].start * 2 - 4, z[0].start * 2 - 4, z[1].stop * 2 + 4, z[0].stop * 2 + 4)
                o.piece('Bolt%s%d' % (side.capitalize(), arc), np.pad(b, ((2, 2), (2, 2), (0, 0))), box, (m.LOOP, 0, [('fade', at + F * k, F, v, v, None) for k, v in enumerate(flash)] + [('fade', at + F * len(flash), .01, 0, 0, None)]), layer=2, add=True, alpha=0)


def paladin(o):
    m = mod('paladin')
    for i, h in enumerate(m.HALO):
        q, b = tight(h)
        lo, hi = .85 * .18, .85 * .82
        o.piece('Halo%d' % (i + 1), q, b, breath(m.LOOP, lo, hi, m.LOOP / 2 * (1 - i)), layer=-9, alpha=lo)      # (behind the art, the bars and your face)
    q, b = tight(m.EYES)
    o.piece('Eyes', q, b, alpha=m.eyes(0))
    for n in m.SWORD:
        o.piece('Glint' + n.capitalize(), m.FLIP[n], m.SWORD[n][3], (m.LOOP, 0, [('flip', m.START[n], m.RUN, 0, 0, None)] + showing(m.START[n], m.RUN)), layer=2, add=True, alpha=0)
    m.BIG = True
    cells = [np.asarray(m.shimmer(np.float32(k / 31))) for k in range(32)]
    cells = [c.reshape(352, 2, 352, 2, 3).mean((1, 3)) for c in cells]
    o.piece('Shimmer', cells, m.SBOX, (m.LOOP, 0, [('flip', m.SSTART, m.SRUN, 0, 0, None)] + showing(m.SSTART, m.SRUN)), layer=3, add=True, alpha=0, most=(128, 256), tiny=(128, 128))


def druid(o):
    m = mod('druid')
    for n, (_, at, k, deg, late) in m.VINE.items():
        q, b = tight(m.PIECE[n], at)
        keys = m.BOUNCE[n]
        first = keys[0][1]
        grow = [('grow', a, e - a, 1, (1 + k * v) / (1 + k * u), EASE) for (a, u), (e, v) in zip(keys, keys[1:])]
        o.piece('Vine' + n.capitalize(), turned(q, deg * first), b, (m.LOOP, -late, grow), (m.LOOP, -late - .5, turns(keys, -deg)), layer=-1, sharpen=True, grown=(1, 1 + k * first))
    # the leaf bends in its own box (320, 40 to 484, 216); its stem has to be the picture's middle
    cells, r = [], m.RY - 40
    for p in m.LEAVES:
        q = np.zeros((r, 82, 4), np.float32)
        q[:88] = p
        cells.append(turned(q, m.SWAY[0][1]))
    o.piece('Leaf', cells, (320, 40, 484, 40 + 2 * r), (m.BEND, 0, [('flip', 0, m.BEND, 0, 0, None)]), (m.LOOP, 0, turns(m.SWAY, -1)), sharpen=True)
    for name, pic, keys in (('Moon', m.LIGHT, m.GLOWS['moon']), ('Gem', m.SHINE, m.GLOWS['gem'])):
        q, b = tight(pic)
        o.piece(name, q, b, (m.LOOP, 0, fades(keys)), layer=2, add=True, alpha=keys[0][1])


def mage(o):
    m = mod('mage')
    for i, (q, t) in enumerate(m.RUN, 1):
        p = np.zeros((m.H // 2, m.W // 2, 4), np.float32)
        p[m.ZR[1]:m.ZR[3], m.ZR[0]:m.ZR[2]] = q
        q, b = tight(p, pad=1)
        o.piece('Rune%d' % i, q, b, (m.ROUND, 0, [('fade', t, m.UP, 0, 1, None), ('fade', t + m.UP, m.DOWN, 1, 0, None)]), alpha=0)
    for n, (_, (dx, dy), per, ph, gper, gph, s) in m.CRYSTAL.items():
        go = (per, ph * per, there_and_back('move', per / 2, dx * o.pt, -dy * o.pt))
        q, b = tight(m.PIECE[n], pad=2)
        o.piece('Crystal' + n.capitalize(), q, b, go, layer=2, sharpen=True)
        q, b = tight(m.GLOW[n][..., :3])
        o.piece('Glow' + n.capitalize(), q, b, go, breath(gper, .05 * s, s, gph * gper), layer=3, add=True, alpha=.05 * s)
    for i, ((x, y, dx, dy, per, st, life, _, _), star) in enumerate(zip(m.SPARK, m.STAR), 1):
        c = split([(st, life)], per)
        a = (st - c) % per
        steps = [('move', a, life, dx * o.pt, -dy * o.pt, OUT)] + [('fade', a + u * life, (v - u) * life, p, q, None) for (u, p), (v, q) in zip(m.ALPHA, m.ALPHA[1:])]
        o.piece('Spark%d' % i, star, (x - 40, y - 40, x + 40, y + 40), (per, -c, steps), layer=4, alpha=0)


def monk(o):
    m = mod('monk')
    for s, n in ((-1, 'Left'), (1, 'Right')):
        cells, b = around(m.FEATHERS[s])
        when = m.GUST[s]
        # (at rest it's a picture of its own: the game shows a whole sheet while nothing turns it)
        o.piece('Feathers' + n + 'Rest', cells[0], b, (m.LOOP, 0, [q for a, d in when for q in (('fade', a, d, 0, 0, None), ('fade', a + d, .01, 1, 1, None))]), layer=-1, sharpen=True, alpha=1, most=(128, 128))
        o.piece('Feathers' + n, cells, b, (m.LOOP, 0, [q for a, d in when for q in [('flip', a, d, 0, 0, None)] + showing(a, d)]), layer=-1, sharpen=True, alpha=0)
    for n, (pivot, _) in m.HANG.items():
        q, b = tight(m.PIECE[n], pivot)
        keys = m.SWING[n]
        o.piece('Tassel' + n.capitalize(), turned(q, keys[0][1]), b, (m.LOOP, 0, turns(keys, -1)), sharpen=True)
    z = m.Z                                   # (the still mask, a pixel of nothing round it)
    mask = np.pad(m.MASK, 1)
    im = Image.fromarray(mask.astype(np.float32)).resize((254, 254), Image.LANCZOS)
    a = np.pad(np.clip(np.asarray(im), 0, 1), 1)
    a[0] = a[-1] = a[:, 0] = a[:, -1] = 0
    Image.fromarray((np.dstack([a] * 4) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(ROOT, 'Textures', 'MonkMistMask.tga'), compression=None)
    o.mask = o.points((z[1].start * 2 - 2, z[0].start * 2 - 2, z[1].stop * 2 + 2, z[0].stop * 2 + 2))
    for layer, n in enumerate('CBA', 2):
        (cx, cy), p, per, a0, lo, hi, bper, ph = m.L[n]
        r = p.shape[0]
        o.piece('Mist' + n, turned(p, a0) if a0 else p, (cx - r, cy - r, cx + r, cy + r), (per, 0, [('turn', 0, per, -360, 0, None)]), breath(bper, lo, hi, -ph * bper), layer=layer, alpha=lo, mask='MonkMistMask')


VARY = True
START, END = '-- (What make_class_moves.py writes, from here', '-- to here.)'


def write(outs):
    p = os.path.join(ROOT, 'Style', 'Class', 'ClassFrames.lua')
    lock = os.path.join(HERE, 'moves', '.writing')
    for _ in range(300):                      # (several run at once: one writes at a time)
        try:
            os.mkdir(lock)
            break
        except FileExistsError:
            time.sleep(.1)
    try:
        rewrite(p, outs)
    finally:
        os.rmdir(lock)


def rewrite(p, outs):
    s = open(p, encoding='utf8', newline='').read()
    nl = '\r\n' if '\r\n' in s else '\n'
    s = s.replace('\r\n', '\n')
    a, b = s.index(START), s.index(END)
    block = s[a:b]
    for o in outs:
        head = 'PIECES.%s = {' % o.key
        body = head + (' mask = { %s },' % ', '.join('%g' % v for v in o.mask) if hasattr(o, 'mask') else '') + '\n' + o.lua() + '\n}\n'
        if head in block:
            i = block.index(head)
            block = block[:i] + body + block[block.index('\n}\n', i) + 3:]
        else:
            block += body
    open(p, 'w', encoding='utf8', newline='').write((s[:a] + block + s[b:]).replace('\n', nl))


def drawn(o, sec, still, suffix=''):
    """The frame at a moment as the game draws it: the files, by the drawer's numbers (half the painting's size)."""
    files = {}
    H, W = still.shape[:2]
    k = 2 * o.pt                              # points a pixel here
    ox, oy = o.at(o.left, o.top)

    def tex(n):
        if n not in files:
            a = np.asarray(Image.open(os.path.join(ROOT, 'Textures', n + '.tga'))).astype(np.float32) / 255
            files[n] = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
        return files[n]
    ease = {None: lambda x: x, EASE: lambda x: .5 - .5 * np.cos(np.pi * x), OUT: lambda x: np.sin(np.pi * x / 2), IN: lambda x: 1 - np.cos(np.pi * x / 2)}

    def one(dst, p):
        al, x, y, deg, gx, gy, cell = 1. if p['alpha'] is None else p['alpha'], 0., 0., 0., 1., 1., None
        for per, start, steps in p['groups']:
            t = (sec + start) % per
            for kind, a, d, u, v, e in steps:
                if t < a:
                    continue
                q = ease[e](min((t - a) / d, 1)) if d else 1
                if kind == 'fade':
                    al = u + (v - u) * q
                elif kind == 'move':
                    x, y = x + u * q, y + v * q
                elif kind == 'turn':
                    deg += u * q
                elif kind == 'grow':
                    gx, gy = gx * (1 + (u - 1) * q), gy * (1 + (v - 1) * q)
                elif t < a + d:
                    cell = int((t - a) / d * 32)
        if al < .002:
            return
        im = tex(p['file'] + suffix)
        if any(s[0] == 'flip' for g in p['groups'] for s in g[2]):
            h, w = im.shape[0] // 4, im.shape[1] // 8
            i = cell or 0
            im = im[i // 8 * h:(i // 8 + 1) * h, i % 8 * w:(i % 8 + 1) * w]
        bx, by, bw, bh = p['box']
        cx, cy, w, h = (bx + bw / 2 + x - ox) / k, (by + bh / 2 - y - oy) / k, bw * gx / k, bh * gy / k
        r = np.hypot(w, h) / 2 + 2 if deg else None
        x0, x1, y0, y1 = [int(v) for v in ((cx - r, cx + r, cy - r, cy + r) if r else (cx - w / 2 - 1, cx + w / 2 + 2, cy - h / 2 - 1, cy + h / 2 + 2))]
        x0, x1, y0, y1 = max(x0, 0), min(x1, W), max(y0, 0), min(y1, H)
        yy, xx = np.mgrid[y0:y1, x0:x1] + .5
        a = np.radians(deg)                   # (+ against the clock)
        u, v = xx - cx, yy - cy
        u, v = u * np.cos(a) - v * np.sin(a), u * np.sin(a) + v * np.cos(a)
        c = [(v / h + .5) * im.shape[0] - .5, (u / w + .5) * im.shape[1] - .5]
        q = np.dstack([nd.map_coordinates(im[..., j], c, order=1) for j in range(4)]) * al
        if p['mask']:
            mk = np.asarray(Image.open(os.path.join(ROOT, 'Textures', p['mask'] + '.tga')))[..., 3] / 255.
            mx, my, mw, mh = o.mask
            q *= nd.map_coordinates(mk, [((yy * k + oy - my) / mh) * 256 - .5, ((xx * k + ox - mx) / mw) * 256 - .5], order=1)[..., None]
        d = dst[y0:y1, x0:x1]
        if p['add']:
            d[..., :3] += q[..., :3]
        else:
            d[:] = q + d * (1 - q[..., 3:])
    out = np.zeros_like(still)
    order = sorted(o.pieces, key=lambda p: p['layer'])
    for p in order:
        if p['layer'] < 0:
            one(out, p)
    out = still + out * (1 - still[..., 3:])
    for p in order:
        if p['layer'] > 0:
            one(out, p)
    return np.clip(out, 0, 1)


def check(o, moments=10):
    """The game's files against the approved preview, a round through: how far off, and a sheet of the worst."""
    m = mod(o.key)
    art = np.asarray(Image.open(os.path.join(HERE, o.key + '_frame.png')).convert('RGBA')).astype(np.float32) / 255
    art = Cut(o.key, art)
    still = np.dstack([art[..., :3] * art[..., 3:], art[..., 3]])
    still = still.reshape(512, 2, 768, 2, 4).mean((1, 3)).astype(np.float32)
    rows, worst = [], 0
    for i in range(moments):
        t = m.LOOP * (i + .37) / moments
        if o.key == 'monk':
            want, mist = m.painting(t), mod('mist').frame(t)
            want = mist + want * (1 - mist[..., 3:])
        else:
            want = m.frame(t)
        got = drawn(o, t, still)
        d = np.abs(np.clip(want, 0, 1) - got).max(-1)
        y, x = np.unravel_index(nd.uniform_filter(d, 9).argmax(), d.shape)
        rows.append((nd.uniform_filter(d, 9).max(), t, want, got, x, y))
        print('  %s %.2f s: mean %.4f, worst patch %.3f at %d, %d' % (o.key, t, d.mean(), rows[-1][0], 2 * x, 2 * y))
    rows.sort(key=lambda r: -r[0])
    sheet = Image.new('RGB', (1200, 1040))
    for i, (_, t, want, got, x, y) in enumerate(rows[:2]):
        for j, p in enumerate((want, got)):
            im = Image.fromarray((np.clip(p[..., :3] + .16 * (1 - p[..., 3:]), 0, 1) * 255).astype(np.uint8))
            sheet.paste(im.crop((0, 0, 400, 512)).resize((406, 520)), (j * 406, i * 520))
            x0, y0 = max(0, x - 40), max(0, y - 40)
            sheet.paste(im.crop((x0, y0, x0 + 80, y0 + 80)).resize((260, 260), 0), (830, i * 520 + j * 260))
    os.makedirs(os.path.join(ROOT, 'Tools', 'style-lab', 'out', 'nine'), exist_ok=True)
    sheet.save(os.path.join(ROOT, 'Tools', 'style-lab', 'out', 'nine', 'check-%s.png' % o.key))


if __name__ == '__main__':
    todo = sys.argv[1:]
    checking = 'check' in todo
    VARY = not checking
    outs = []
    for key in [k for k in todo if k in CLASSES] or CLASSES:
        o = Out(key)
        globals()[key](o)
        print(key, len(o.pieces), 'pieces,', len(o.saved), 'files')
        outs.append(o)
        if checking:
            check(o)
    if not checking and 'dry' not in todo:
        write(outs)
