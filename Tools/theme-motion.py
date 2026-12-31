"""Class themes: can what moves on each class's frame be SEEN to move? Every piece, HD and SD, from Style/Class/ClassFrames.lua's own numbers
and the game's own pictures, drawn over the frame at the smallest size it's shown (1 pixel a point, a 1920x1200 screen). The drawing was held
against real shots (q4e44, 2026-12-31): the Druid's vines fitted to 0.1 s.
"It plays" proves nothing: the Druid's vines played, and the user twice saw no motion (2026-12-29, 2026-12-31).
  python Tools/theme-motion.py [class ...]      about 10 s; exit 1 with a FAIL and each one that's hard to see
Two numbers, by what a piece does:
  it swings or bobs: how much of its round its farthest point goes 1 pixel a second or more. MOVING is from what the user saw and didn't:
      seen: the Shaman's chips 70 to 80%, the Hunter's arrow 70%; not seen: the Druid's vines 47 and 29%
  it glows, burns or flies: how many pixels change by OFF or more over its round (FEW, or half of a tiny one's own box)
Pieces of one name (MageRune1 to 13, the sparks) are one thing: its best counts.
"""
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LUA = os.path.join(ROOT, 'Style', 'Class', 'ClassFrames.lua')
FPS, OFF, BACK = 5, .12, .30
FEW, MOVING = 14, .6
EASE = {None: lambda x: x, 'IN_OUT': lambda x: .5 - .5 * np.cos(np.pi * x), 'OUT': lambda x: np.sin(np.pi * x / 2), 'IN': lambda x: 1 - np.cos(np.pi * x / 2)}


def plain(v):
    """A Lua table as a dict (its list part from 1)."""
    return {k: plain(x) for k, x in v.items()} if hasattr(v, 'items') else v


def looks():
    """Each class's still art and its pieces, the older flames and bits made into the same pieces."""
    import lupa
    text = open(LUA, encoding='utf-8').read()
    code = text[text.index('local PIECES = {}'):text.index('\nlocal WARRIOR = {')] + '\n'
    code += text[text.index('local BITS = {'):text.index('local function Piece(')]
    for name in re.findall(r'^local ([A-Z]+) = \{\n\taim', text, re.M):
        at = text.index('\nlocal %s = {\n\taim' % name) + 1
        code += text[at:text.index('\n}\n', at) + 3] + 'FOUND[#FOUND + 1] = %s\n' % name
    lua = lupa.LuaRuntime()
    lua.execute('FOUND = {}\n' + code + '\nALL, KEPT = PIECES, BITS')
    pieces, bits, out = plain(lua.globals().ALL), plain(lua.globals().KEPT), {}
    for look in plain(lua.globals().FOUND).values():
        key, moves, all_ = look['key'], look.get('moves'), []
        for one in [v for k, v in sorted((k, v) for k, v in pieces.get(key, {}).items() if k != 'mask')]:
            groups = [(g[1], g[2], [tuple(s.get(i) for i in range(1, 7)) for k, s in sorted(g.items()) if k > 2]) for k, g in sorted((k, g) for k, g in one.items() if isinstance(k, int) and k > 2)]
            all_.append(dict(file=one[1], box=list(one[2].values()), layer=one.get('layer', 1), add=one.get('add'), alpha=one.get('alpha', 1), mask=one.get('mask'), groups=groups))

        def bit(b):
            life, whole, fade, color, small, big, falls = [bits[b[1]].get(i) for i in range(1, 8)]
            at, top = b[8] - life, b[10]
            steps = [('move', at, life, b[4], b[5], 'IN' if falls else None), ('fade', at, whole, 0, top, None), ('fade', at + fade, life - fade, top, 0, None)]
            if small:
                steps.append(('size', at, life, small, big, None))
            all_.append(dict(file=b[1], box=[b[2] - b[6] / 2, b[3] - b[7] / 2, b[6], b[7]], layer=1, alpha=0, bit=True, color=list(color.values()) if color else None, groups=[(b[8], b[9], steps)]))
        for one in (moves or {}).get('flames', {}).values():
            steps, at = [], 0
            if one.get('swing'):
                for s in one['swing'].values():
                    steps.append(('turn', at, s[1], s[2], 0, 'IN_OUT'))
                    at += s[1]
            elif one.get('glow'):
                at = one[3]
                steps = [('fade', 0, at / 2, one['glow'], 1, 'IN_OUT'), ('fade', at / 2, at / 2, 1, one['glow'], 'IN_OUT')]
            else:
                at = one.get(3) or moves['loop']
                steps = [('flip', 0, at, None, None, None)]
            all_.append(dict(file=one[1], box=list(one[2].values()), layer=1, alpha=1, groups=[(at, one.get(4) or 0, steps)]))
            if one.get(5):
                bit(one[5])
        for one in (moves or {}).get('bits', {}).values():
            bit(one)
        out[key] = dict(frame=look['pictures'][len(look['pictures'])][2], sd=look['sd'], art=list(look['art'].values()), pieces=all_, mask=list(pieces.get(key, {}).get('mask', {}).values()))
    return out


FILES = {}


def tex(name):
    if name not in FILES:
        a = np.asarray(Image.open(os.path.join(ROOT, 'Textures', name + '.tga')).convert('RGBA'), np.float32) / 255
        FILES[name] = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    return FILES[name]


def sample(im, box, X, Y, deg=0):
    """A picture laid in a box (points), read at these points, turned about its middle; made smaller, it's softened first as mipmaps would."""
    h, w = im.shape[:2]
    a = np.radians(deg)
    u, v = X - box[0] - box[2] / 2, Y - box[1] - box[3] / 2
    u, v = u * np.cos(a) - v * np.sin(a), u * np.sin(a) + v * np.cos(a)
    c = [(v / box[3] + .5) * h - .5, (u / box[2] + .5) * w - .5]
    return np.dstack([nd.map_coordinates(im[..., i], c, order=1) for i in range(im.shape[2])])


def soft(im, box):
    by = (max(im.shape[0] / box[3] / 2 - .5, 0), max(im.shape[1] / box[2] / 2 - .5, 0), 0)
    return nd.gaussian_filter(im, by) if by[0] > .1 or by[1] > .1 else im


def state(p, sec):
    al, x, y, deg, gx, gy, cell = p['alpha'], 0., 0., 0., 1., 1., 0
    for per, start, steps in p['groups']:
        t = (sec + start) % per
        for kind, a, d, u, v, e in steps:
            if t < a:
                continue
            q = EASE[e](min((t - a) / d, 1)) if d else 1
            if kind == 'fade':
                al = u + (v - u) * q
            elif kind == 'move':
                x, y = x + u * q, y + v * q
            elif kind == 'turn':
                deg += u * q
            elif kind == 'grow':
                gx, gy = gx * (1 + (u - 1) * q), gy * (1 + (v - 1) * q)
            elif kind == 'size':
                gx = gy = u + (v - u) * q
            elif t < a + d:
                cell = int((t - a) / d * 32)
    return al, x, y, deg, gx, gy, cell


def layer(look, p, sec, X, Y, sd):
    al, x, y, deg, gx, gy, cell = state(p, sec)
    if al < .002:
        return None
    name = p['file'] + ('SD' if sd else 'Tiny')
    if p.get('bit') or not os.path.exists(os.path.join(ROOT, 'Textures', name + '.tga')):
        name = p['file']
    im = tex(name)
    if any(s[0] == 'flip' for g in p['groups'] for s in g[2]):
        h, w = im.shape[0] // 4, im.shape[1] // 8
        im = im[cell // 8 * h:(cell // 8 + 1) * h, cell % 8 * w:(cell % 8 + 1) * w]
    bx, by, bw, bh = p['box']
    w, h = bw * gx, bh * gy
    q = sample(soft(im, (0, 0, w, h)), (bx + bw / 2 + x - w / 2, by + bh / 2 - y - h / 2, w, h), X, Y, deg) * al
    if p.get('color'):
        q[..., :3] *= p['color']
    if p.get('mask'):
        q *= sample(tex(p['mask'])[..., 3:], look['mask'], X, Y)
    return q


def measure(look, p, sd):
    """(pixels that look different a second later at its liveliest, how much of the round it's half LEAST or more, seconds a round)"""
    per = max(g[0] for g in p['groups'])
    n = int(np.ceil(per * FPS))
    s = [state(p, i / FPS) for i in range(n)]
    bx, by, bw, bh = p['box']
    r = max(np.hypot(bw * a[4], bh * a[5]) / 2 if a[3] else max(bw * a[4], bh * a[5]) / 2 for a in s) + 1
    xs, ys = [a[1] for a in s], [-a[2] for a in s]
    Y, X = np.mgrid[np.floor(by + bh / 2 + min(ys) - r):np.ceil(by + bh / 2 + max(ys) + r), np.floor(bx + bw / 2 + min(xs) - r):np.ceil(bx + bw / 2 + max(xs) + r)] + .5
    still = sample(soft(tex(look['sd'] if sd else look['frame']), look['art']), look['art'], X, Y)

    def put(dst, q, add):
        if q is not None:
            if not add:
                dst *= 1 - q[..., 3:]
            dst += q[..., :3]
    order = sorted(look['pieces'], key=lambda o: o['layer'])
    rest = {id(o): layer(look, o, 0, X, Y, sd) for o in order if o is not p}      # (the others hold still: what it moves itself)
    shots = np.empty((n,) + X.shape + (3,), np.float32)
    for i in range(n):
        c = np.full(X.shape + (3,), BACK, np.float32)
        over = False
        for o in order:
            if o['layer'] > 0 and not over:
                put(c, still, False)
                over = True
            put(c, layer(look, p, i / FPS, X, Y, sd) if o is p else rest[id(o)], o.get('add'))
        if not over:
            put(c, still, False)
        shots[i] = np.clip(c, 0, 1)
    change = int(((shots.max(0) - shots.min(0)).max(-1) >= OFF).sum())
    kinds = {t[0] for g in p['groups'] for t in g[2]}
    swings = not p.get('bit') and not p.get('add') and kinds <= {'turn', 'move', 'grow'} and p['alpha'] == 1
    return change, min(FEW, .5 * bw * bh), travels(look, p, s, sd) if swings else None, per


def travels(look, p, states, sd):
    """(its share of the round at 1 pixel a second or more, its liveliest second, the most it's away from anywhere it was), of what isn't under the art"""
    im = tex(p['file'] + ('SD' if sd else 'Tiny'))
    h, w = im.shape[:2]
    bx, by, bw, bh = p['box']
    v, u = np.nonzero(im[..., 3] > .5)
    u, v = ((u + .5) / w - .5) * bw, ((v + .5) / h - .5) * bh
    if p['layer'] < 0:
        art = sample(tex(look['sd'] if sd else look['frame']), look['art'], (bx + bw / 2 + u)[None], (by + bh / 2 + v)[None])[0, :, 3]
        u, v = u[art < .5], v[art < .5]
    if not len(u):
        return 0., 0., 0.
    at = []
    for _, x, y, deg, gx, gy, _ in states:
        a = np.radians(deg)
        at.append([x + u * gx * np.cos(a) + v * gy * np.sin(a), v * gy * np.cos(a) - u * gx * np.sin(a) - y])
    at = np.array(at)
    a_second = np.percentile(np.hypot(*np.moveaxis(np.roll(at, -FPS, 0) - at, 1, 0)), 98, axis=1)
    reach = max(np.percentile(np.hypot(*np.moveaxis(at - at[i], 1, 0)), 98, axis=1).max() for i in range(0, len(at), 3))
    return float((a_second >= 1).mean()), float(a_second.max()), float(reach)


def one(job):
    key, look = job
    rows = []
    for sd in (False, True):
        for i, p in enumerate(look['pieces']):
            if not p['groups']:       # (a still part under one that moves: the Warlock's eyeball)
                continue
            rows.append((sd, i, p['file'], bool(p.get('bit')), measure(look, p, sd)))
    return key, rows


def main():
    every, bad = looks(), []
    todo = [k for k in sys.argv[1:] if k in every] or list(every)
    with ProcessPoolExecutor(min(6, os.cpu_count() or 2)) as pool:
        for key, rows in pool.map(one, [(k, every[k]) for k in todo]):
            names = {}
            for sd, i, name, bit, m in rows:
                names.setdefault(re.sub(r'\d+$', '', name), {}).setdefault(sd, []).append(m)
            print(key)
            for name, by in names.items():
                say, hard = [], False
                for sd in (False, True):
                    n, few, goes, per = max(by[sd], key=lambda m: (m[2] or (0,))[0] * 1e6 + m[0] / m[1])
                    if goes:
                        say.append('%s moving %3d%% of %4.1f s, up to %.1f px a second, %.1f px in all' % ('SD' if sd else 'HD', goes[0] * 100, per, goes[1], goes[2]))
                        hard = hard or goes[0] < MOVING
                    else:
                        say.append('%s %4d px change' % ('SD' if sd else 'HD', n))
                        hard = hard or n < few
                print('  %-22s x%-2d %s%s' % (name, len(by[False]), '   '.join(say), '   HARD TO SEE' if hard else ''))
                if hard:
                    bad.append(name)
    print(('FAIL %d hard to see move: ' % len(bad) + '' + ', '.join(bad)) if bad else 'PASS everything that moves can be seen to')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
