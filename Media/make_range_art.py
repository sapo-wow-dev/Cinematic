"""Range Vision's two-layer art (Visions/RangeHint.lua, Visions/RangeLooks.lua):
a core drawn in white and tinted in game (the look's color), and over it a rim
kept in its own colors. Two kinds: the marks of light (chevron, dot, ring, the
reticle, the wave; light() below), whose "rim" is the line's white heart, and
the older ones, a gold metal rim made to sit beside the game's own.
Our own, made from scratch here; only the gold's colors were matched by eye to
the game's (its minimap arrows and gold rings).

  RangeArt_<shape>_<weight>_rim.tga   the metal: dark outline, rounded gold
  RangeArt_<shape>_<weight>_core.tga  lit from the top left, a bright glint
                                      in the rim layer (so it stays white)
     shape: chevron, double, dot, ring, bracket, arrow
     weight: thin, normal, bold
  RangeArt_reticlehook_<weight>_rim/core  the reticle's top row, left half (flipped)
  RangeArt_reticledot_<weight>_rim/core   its top row's dot, 32 x 32
  RangeArt_reticlerow<1-4>_<weight>_rim/core  its rows, 256 x 32, the 4th the shortest
  RangeArt_<shape>_glow.tga           a soft halo, the shape at 0.6 of it
  RangeArt_pill_rim/core.tga          the mark's background, a dark glass pill
  RangeArt_corner_<weight>_rim/core   a bracket's corner (top left; flipped)
  RangeArt_corner_gold.tga            a bracket's corner in solid gold, one piece
                                      (top left; its own colors), 64 x 64
  RangeArt_bead_rim/core.tga          the underline's tile (REPEAT, 32 x 32)
  RangeArt_wave_<weight>_rim/core     the ripple's ring, lying flat, 256 x 64:
                                      a soft line and its glow (tinted), and
                                      the line's white heart (no metal)
  RangeArt_reticleicon, _rippleicon   the two looks as an 18 px menu icon, 64 x 64

128 x 128, the shape where the old RangeMark art had it (same share of the
texture: sizes in the code still hold).
  RangeArt_portraitring_<weight>, _portraitarc_<weight>  the target frame's
                                      portrait ring, whole and a sixteenth of it
  RangeArt_portraitsweep_<weight>_core, _portraitdash_<weight>_core  its
                                      animations' streak and dashes (no rims)
Usage: python Media/make_range_art.py Textures [--reticle-only | --wave-only | --portrait-only | --cone-only | --gold-only]"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
N = 128
SS = 4  # supersampling

# The game's gold, darkest to brightest (matched by eye, see the header).
GOLD = np.array([
    (0.00, (22, 11, 6)),
    (0.18, (74, 50, 18)),
    (0.38, (138, 100, 30)),
    (0.58, (196, 152, 44)),
    (0.78, (236, 198, 78)),
    (1.00, (255, 246, 190)),
], dtype=object)
OUTLINE = np.array((16, 8, 4), float)
LIGHT = np.array((-0.55, -0.65, 0.52))  # (x right, y down, z out): from the top left
LIGHT = LIGHT / np.linalg.norm(LIGHT)

# Each weight: the whole stroke's half width and its rim's share, at 128 px.
WEIGHTS = {"thin": (6.5, 3.2), "normal": (9.5, 4.4), "bold": (12.5, 5.6)}

# Shapes, on the old 64 px grid (x2 here): polylines, or ("disc", r) / ("circle", r).
SHAPES = {
    "chevron": [[(8, 20), (32, 44), (56, 20)]],
    "double": [[(12, 12), (32, 30), (52, 12)], [(12, 32), (32, 50), (52, 32)]],
    "dot": ("disc", 10.0),
    "ring": ("circle", 18.0),
    "bracket": [[(22, 12), (12, 12), (12, 52), (22, 52)], [(42, 12), (52, 12), (52, 52), (42, 52)]],
    "arrow": [[(32, 54), (32, 14)], [(16, 30), (32, 14), (48, 30)]],
}


SHARP = True  # polylines as mitred polygons (the game's arrows are cut, not rounded)


def grid(w, h):
    ys, xs = np.mgrid[0:h * SS, 0:w * SS]
    return (xs + 0.5) / SS, (ys + 0.5) / SS


def seg_dist(px, py, a, b):
    ax, ay = a
    bx, by = b
    vx, vy = bx - ax, by - ay
    t = np.clip(((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy), 0, 1)
    return np.hypot(px - (ax + t * vx), py - (ay + t * vy))


def offset_polygon(points, half):
    """An open polyline as a filled polygon: sharp (mitred) corners, square ends."""
    pts = np.array(points, float)
    left, right = [], []
    for i, p in enumerate(pts):
        if i == 0:
            d = pts[1] - p
            n = np.array((-d[1], d[0])) / np.linalg.norm(d)
            off = n * half
        elif i == len(pts) - 1:
            d = p - pts[i - 1]
            n = np.array((-d[1], d[0])) / np.linalg.norm(d)
            off = n * half
        else:
            d1 = (p - pts[i - 1]) / np.linalg.norm(p - pts[i - 1])
            d2 = (pts[i + 1] - p) / np.linalg.norm(pts[i + 1] - p)
            n1 = np.array((-d1[1], d1[0]))
            n2 = np.array((-d2[1], d2[0]))
            m = n1 + n2
            m = m / np.linalg.norm(m)
            off = m * half / max(0.3, float(np.dot(m, n1)))
        left.append(p + off)
        right.append(p - off)
    return left + right[::-1]


def poly_depth(polys, w, h):
    """Inside distance (texture px, negative outside) of filled polygons."""
    from PIL import ImageDraw
    img = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(img)
    for poly in polys:
        d.polygon([(x * SS, y * SS) for x, y in poly], fill=255)
    mask = np.asarray(img) > 127
    inside = ndimage.distance_transform_edt(mask) / SS
    outside = ndimage.distance_transform_edt(~mask) / SS
    return np.where(mask, inside - 0.5 / SS, -outside + 0.5 / SS)


def depth_of(shape, half, w=N, h=N, scale=2.0):
    """How far inside the shape's outer edge each (supersampled) point is,
    texture pixels; negative outside."""
    px, py = grid(w, h)
    spec = SHAPES[shape] if isinstance(shape, str) else shape
    if isinstance(spec, tuple):
        kind, r = spec
        d = np.hypot(px - w / 2, py - h / 2)
        if kind == "disc":
            return r * scale * half / WEIGHTS["normal"][0] - d
        return half - np.abs(d - r * scale)
    if spec is SHAPES["arrow"]:
        # (The arrow: a shaft and a solid head, as the game's map arrows.)
        polys = [offset_polygon([(32 * scale, 54 * scale), (32 * scale, 24 * scale)], half),
                 [(32 * scale, 10 * scale - half * 0.4), (32 * scale + 15 * scale + half, 32 * scale),
                  (32 * scale - 15 * scale - half, 32 * scale)]]
        return poly_depth(polys, w, h)
    if SHARP:
        polys = [offset_polygon([(x * scale, y * scale) for x, y in line], half) for line in spec]
        return poly_depth(polys, w, h)
    d = np.full(px.shape, 1e9)
    for line in spec:
        for i in range(len(line) - 1):
            a = (line[i][0] * scale, line[i][1] * scale)
            b = (line[i + 1][0] * scale, line[i + 1][1] * scale)
            d = np.minimum(d, seg_dist(px, py, a, b))
    return half - d


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def gold(v):
    v = np.clip(v, 0, 1)
    out = np.zeros(v.shape + (3,))
    stops = [s for s, _ in GOLD]
    cols = [np.array(c, float) for _, c in GOLD]
    for i in range(len(stops) - 1):
        lo, hi = stops[i], stops[i + 1]
        m = (v >= lo) & (v <= hi)
        t = ((v - lo) / (hi - lo))[m][:, None]
        out[m] = cols[i] * (1 - t) + cols[i + 1] * t
    return out


def normals(height):
    gy, gx = np.gradient(height)
    n = np.dstack((-gx, -gy, np.ones_like(height)))
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def shrink(rgba, w, h):
    """Supersampled float RGBA (premultiplied) down to the texture, straight alpha."""
    a = rgba[..., 3:4]
    pre = np.concatenate((rgba[..., :3] * a, a), axis=2)
    small = pre.reshape(h, SS, w, SS, 4).mean(axis=(1, 3))
    alpha = small[..., 3:4]
    rgb = np.where(alpha > 1e-4, small[..., :3] / np.maximum(alpha, 1e-4), 0)
    out = np.concatenate((rgb, alpha * 255), axis=2)
    return Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), "RGBA")


def layers(depth, rim_w, px_per=1.0, glint_on=True):
    """depth: inside distance (texture px); rim_w: the rim's width. Gives the
    rim layer and the core layer, supersampled float RGBA."""
    aa = 0.5 / px_per
    inside = smooth(depth / (2 * aa) + 0.5)
    t = np.clip(depth / rim_w, 0, 1)  # 0 at the outer edge, 1 where the core starts
    # The rim: a rounded bead, lit from the top left.
    height = smooth(np.minimum(t, 1 - t) * 3.2) * rim_w * 0.45 * SS
    n = normals(height)
    lit = np.clip((n * LIGHT).sum(axis=2), -1, 1)
    spec = np.clip((n * np.array((-0.25, -0.35, 0.9)) / np.linalg.norm((-0.25, -0.35, 0.9))).sum(axis=2), 0, 1) ** 28
    tone = 0.08 + 0.70 * (lit * 0.5 + 0.5) ** 1.6 + 0.10 * smooth(np.minimum(t, 1 - t) * 3)
    rgb = gold(tone) + spec[..., None] * 90
    # The dark outline at the outer edge and the thin dark line next to the core.
    outline = 1 - smooth((depth - 0.6) / 1.0)
    seam = np.exp(-((depth - rim_w) / 0.7) ** 2) * 0.75
    rgb = rgb * (1 - outline[..., None]) + OUTLINE * outline[..., None]
    rgb = rgb * (1 - seam[..., None]) + OUTLINE * seam[..., None]
    core_cover = smooth((depth - rim_w) / 0.9 + 0.5)
    rim_a = inside * (1 - core_cover)
    # The core: a smooth dome, brighter top left; its glint goes in the rim layer.
    cd = np.clip(depth - rim_w, 0, None)
    reach = max(1.0, float(cd.max()))
    dome = np.sqrt(np.clip(cd / reach, 0, 1)) * reach * 0.9 * SS
    cn = normals(dome)
    clit = np.clip((cn * LIGHT).sum(axis=2), -1, 1)
    px, py = grid(depth.shape[1] // SS, depth.shape[0] // SS)
    top = smooth(1 - py / (depth.shape[0] / SS))  # (lit from above: dark toward the bottom)
    grey = 0.38 + 0.34 * (clit * 0.5 + 0.5) + 0.30 * top + 0.10 * np.clip(cd / reach, 0, 1)
    grey = grey * (1 - 0.45 * np.exp(-cd / 1.3))  # (a soft shadow under the rim)
    core = np.dstack((grey, grey, grey, smooth((depth - rim_w + 0.6) / 1.0) * inside))
    core[..., :3] = np.clip(core[..., :3], 0, 1) * 255
    glint = np.clip((cn * np.array((-0.35, -0.45, 0.82)) / np.linalg.norm((-0.35, -0.45, 0.82))).sum(axis=2), 0, 1) ** 40
    glint = glint * core_cover * inside * (0.85 if glint_on else 0)
    rim = np.dstack((rgb, rim_a))
    # (The glint: white, over the core, in the untinted layer.)
    total = rim_a + glint * (1 - rim_a)
    mixed = np.where(total[..., None] > 1e-4,
                     (rgb * rim_a[..., None] + 255 * glint[..., None] * (1 - rim_a[..., None]))
                     / np.maximum(total[..., None], 1e-4), rgb)
    # A soft shadow under the piece, down and right (it reads on a bright world).
    sh = ndimage.shift(inside, (1.2 * SS, 1.2 * SS), order=1, mode="constant")
    sh = ndimage.gaussian_filter(sh, 1.2 * SS) * 0.55 * (1 - inside)
    all_a = total + sh * (1 - total)
    mixed = np.where(all_a[..., None] > 1e-4, (mixed * total[..., None]) / np.maximum(all_a[..., None], 1e-4), 0)
    rim = np.dstack((mixed, all_a))
    return rim, core


def save(img, name):
    img.save(os.path.join(OUT, name + ".tga"), compression="tga_rle")


# Each glow's halo: (how much wider than the bold line, the wide blur's strength,
# the near blur's). The double's is narrower and fainter: at full strength it
# filled the gap between its two chevrons and read as one blob (run q57bb).
GLOW_SPREAD = {"double": (1.0, 1.05, 0.25)}


def glow(shape):
    grow, wide, near = GLOW_SPREAD.get(shape, (4.0, 1.7, 0.6))
    half = WEIGHTS["bold"][0] + grow
    fit = 0.6
    big = depth_of(shape, half)
    a = smooth(big / 1.0 + 0.5)
    a = a.reshape(N, SS, N, SS).mean(axis=(1, 3))
    img = Image.fromarray((a * 255).astype(np.uint8), "L")
    inner = round(N * fit)
    small = img.resize((inner, inner), Image.LANCZOS)
    canvas = Image.new("L", (N, N), 0)
    canvas.paste(small, ((N - inner) // 2, (N - inner) // 2))
    arr = np.asarray(canvas, float) / 255
    soft = ndimage.gaussian_filter(arr, 7) * wide + ndimage.gaussian_filter(arr, 2.5) * near
    soft = np.clip(soft, 0, 1)
    out = np.dstack((np.full((N, N), 255.0), np.full((N, N), 255.0), np.full((N, N), 255.0), soft * 255))
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def rounded_rect(w, h, r, inset):
    px, py = grid(w, h)
    cx = np.clip(px, r + inset, w - r - inset)
    cy = np.clip(py, r + inset, h - r - inset)
    return r - np.hypot(px - cx, py - cy)


def pill():
    """The mark's background: dark glass in a thin gold edge, cut in three in
    game (its round ends and a stretched middle). 64 x 32, as the old pill."""
    w, h = 64, 32
    depth = rounded_rect(w, h, 15, 1)
    rim, core = layers(depth, 2.4, glint_on=False)
    # (The glass: dark, lighter at its top edge; tinted black at the Opacity set.)
    px, py = grid(w, h)
    sheen = 0.70 + 0.30 * smooth(1 - (py - 2) / (h * 0.6))
    core[..., 0:3] = (sheen * 255)[..., None]
    return shrink(rim, w, h), shrink(core, w, h)


def corner(weight):
    """A bracket's corner, top left (flipped by texture coords for the others):
    two arms 0..1 of the texture, the stroke in from the edges. 32 x 32."""
    w = h = 32
    half, rim_w = {"thin": (2.6, 1.5), "normal": (3.6, 1.9), "bold": (4.8, 2.3)}[weight]
    m = half + 0.5
    spec = [[(w - 3, m), (m, m), (m, h - 3)]]
    depth = depth_of(spec, half, w, h, scale=1.0)
    rim, core = layers(depth, rim_w)
    return shrink(rim, w, h), shrink(core, w, h)


def corner_gold():
    """The brackets' Gold: a cut gold corner, top left, its arms narrowing to
    their ends; the one down shorter, so two fit on a plate's height. 64 x 64."""
    w = h = 64
    polys = [[(3, 3), (60, 3), (52, 10), (18, 13), (13, 18), (10, 34), (3, 41)]]
    depth = poly_depth(polys, w, h)
    inside = smooth(depth + 0.5)
    # Cut metal: a flat slope up from every edge to a ridge along the middle.
    n = normals(ndimage.gaussian_filter(np.clip(depth, 0, None) * SS * 0.8, SS * 0.35))
    lit = np.clip((n * LIGHT).sum(axis=2), 0, 1)
    rgb = gold(0.40 + 0.62 * lit)
    outline = (1 - smooth((depth - 0.9) / 1.1))[..., None]
    rgb = rgb * (1 - outline) + OUTLINE * outline
    # (A soft dark edge all round: it reads on grass, snow and the red bar.)
    sh = ndimage.gaussian_filter(inside, 1.1 * SS)
    sh = np.clip(sh * 1.3, 0, 1) * 0.6 * (1 - inside)
    a = inside + sh
    rgb = np.where(a[..., None] > 1e-4, rgb * inside[..., None] / np.maximum(a[..., None], 1e-4), 0)
    return shrink(np.dstack((rgb, a)), w, h)


def bead():
    """The underline's tile: one gold-edged bead in a square, 32 x 32, REPEAT
    (the Dots setting is how many fit along the bar; Thickness its height)."""
    w, h = 32, 32
    px, py = grid(w, h)
    depth = 6.5 - seg_dist(px, py, (11, 16), (21, 16))
    rim, core = layers(depth, 2.4)
    return shrink(rim, w, h), shrink(core, w, h)


# The reticle (Visions/RangeLooks.lua's Reticle, 2026-12-04): a top row of two
# hooks round a dot, and rows under it that drop off a step at a time. Each
# row one piece of art (all on the same 256 x 32 canvas, the row's own width
# drawn inside it, so every row's line is as thick at one size); the top
# row's hook a 128 x 32 half, its left one (flipped for the right), its line
# 18 px short of the middle, where the dot goes. Lines of light since
# 2026-12-12 (light, above), brightest toward the middle.
RETICLE_WEIGHTS = {"thin": 1.8, "normal": 2.5, "bold": 3.4}  # the line's half width, px
RETICLE_ROWS = (60, 48, 38, 29)  # each row's reach from the middle, canvas px
RETICLE_GAP = 15  # each row's dashes stop this far from the middle (its bead between)


def stroke_depth(lines, half, w, h):
    """Polylines with round ends and joins: inside distance, texture px."""
    px, py = grid(w, h)
    d = np.full(px.shape, 1e9)
    for line in lines:
        for i in range(len(line) - 1):
            d = np.minimum(d, seg_dist(px, py, line[i], line[i + 1]))
    return half - d


def light(d, half, glow=1.0, reach=3.2, show=1.0):
    """A line (or a dot) of light, as the ripple's: d the distance from its
    middle, half its half width there, texture px (numbers or arrays). The core
    (tinted in game): the line, its glow, and a soft dark edge outside them, so
    it reads on bright ground too. The rim: its white heart. No metal.
    (2026-12-12, the user: the gold-rimmed marks "look cheap". At the 10 to 36
    px they show at, the rim was most of the mark.)"""
    half = np.maximum(half, 1e-3)
    line = np.exp(-np.maximum(d / half, 0) ** 4)  # (a flat middle, a soft edge)
    halo = np.exp(-(np.maximum(d, 0) / (half * reach)) ** 1.4) * 0.5 * glow
    lit = line + halo * (1 - line)
    dark = np.exp(-(np.maximum(d, 0) / (half * reach)) ** 2) * 0.75
    a = lit + dark * (1 - lit)
    grey = np.where(a > 1e-4, lit / np.maximum(a, 1e-4), 0) * 255
    heart = np.exp(-np.maximum(d / (half * 0.5), 0) ** 2) * 0.6
    white = np.full(np.shape(d), 255.0)
    return (np.dstack((white, white, white, heart * show)), np.dstack((grey, grey, grey, a * show)))


def faded(w, h, edge):
    """1 inside the texture, down to 0 over its last `edge` px: a glow never
    shows a straight cut."""
    px, py = grid(w, h)
    return smooth(np.minimum(np.minimum(px, w - px), np.minimum(py, h - py)) / edge)


def merge(*parts):
    """Pieces of light on one texture: at each point the strongest one's."""
    rim, core = parts[0]
    for r, c in parts[1:]:
        rim = np.where((r[..., 3] > rim[..., 3])[..., None], r, rim)
        # (By light, not by alpha: a piece's dark edge never covers another's line.)
        lit, was = c[..., 3] * c[..., 0], core[..., 3] * core[..., 0]
        core = np.where((lit > was)[..., None], c, core)
    return rim, core


def out(part, w, h, edge=3):
    keep = faded(w, h, edge)
    for layer in part:
        layer[..., 3] *= keep
    return shrink(part[0], w, h), shrink(part[1], w, h)


# The marks of light, 128 x 128, each weight's half width at its widest, px.
LIGHT_WEIGHTS = {"thin": 3.8, "normal": 5.4, "bold": 7.2}


def light_chevron(weight):
    """Points down (the trail flips it): widest and brightest at its point,
    thinning to its two ends."""
    px, py = grid(N, N)
    px = N / 2 + np.abs(px - N / 2)  # (its right half, mirrored: one crisp point)
    ax, ay, bx, by = 64.0, 86.0, 113.0, 43.0
    along = np.clip(((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
    d = np.hypot(px - (ax + along * (bx - ax)), py - (ay + along * (by - ay)))
    half = LIGHT_WEIGHTS[weight] * (1.12 - 0.78 * along)
    return out(light(d, half, show=1 - 0.45 * along ** 1.5), N, N)


def light_dot(weight):
    px, py = grid(N, N)
    r = np.hypot(px - N / 2, py - N / 2)
    return out(light(r, LIGHT_WEIGHTS[weight] * 3.4, glow=1.1, reach=1.5), N, N)


def light_ring(weight):
    """The click's ring, seen straight on; its radius 40 of 128."""
    px, py = grid(N, N)
    d = np.abs(np.hypot(px - N / 2, py - N / 2) - 40)
    return out(light(d, LIGHT_WEIGHTS[weight] * 0.85, reach=2.6), N, N)


LIGHT_SHAPES = {"chevron": light_chevron, "dot": light_dot, "ring": light_ring}


def light_stroke(w, h, points, half, dim):
    """A path of light: full at its last point, thinner and fainter (dim: its
    share there) toward its first."""
    px, py = grid(w, h)
    lengths = [np.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(points, points[1:])]
    best, where, done = np.full(px.shape, 1e9), np.zeros(px.shape), 0.0
    for (a, b), length in zip(zip(points, points[1:]), lengths):
        t = np.clip(((px - a[0]) * (b[0] - a[0]) + (py - a[1]) * (b[1] - a[1])) / length ** 2, 0, 1)
        d = np.hypot(px - (a[0] + t * (b[0] - a[0])), py - (a[1] + t * (b[1] - a[1])))
        where = np.where(d < best, (done + t * length) / sum(lengths), where)
        best, done = np.minimum(d, best), done + length
    return light(best, half * (0.62 + 0.38 * where), show=dim + (1 - dim) * where)


def reticle_hook(weight):
    w, h = 128, 32
    return out(light_stroke(w, h, [(10, 22), (19, 12), (110, 12)], RETICLE_WEIGHTS[weight], 0.45), w, h)


def reticle_row(row, weight):
    w, h = 256, 32
    half, reach, mid, y = RETICLE_WEIGHTS[weight], RETICLE_ROWS[row - 1], w / 2, h / 2
    px, py = grid(w, h)
    return out(merge(light_stroke(w, h, [(mid - reach, y), (mid - RETICLE_GAP, y)], half, 0.3),
                     light_stroke(w, h, [(mid + reach, y), (mid + RETICLE_GAP, y)], half, 0.3),
                     light(np.hypot(px - mid, py - y), half * 1.5, reach=2.0)), w, h)


def reticle_dot(weight):
    """The top row's dot, 32 x 32 (shown at half, as the rows)."""
    w = h = 32
    px, py = grid(w, h)
    return out(light(np.hypot(px - w / 2, py - h / 2), RETICLE_WEIGHTS[weight] * 2.0, reach=1.9), w, h)


# The ripple's ring (2026-12-12, the user: "this ripple looks a bit cheap": the
# gold-rimmed bold ring read as a plate). Drawn already lying flat, so its line
# isn't squashed thin in game at its top and bottom: 0.8 of the texture wide
# (the rest its glow), worked out at WAVE_W x WAVE_H, as big as it's shown.
WAVE_WEIGHTS = {"thin": 1.4, "normal": 2.3, "bold": 3.8}  # the line's half width, px
WAVE_W, WAVE_H = 250.0, 90.0


def wave(weight):
    w, h = 256, 64
    px, py = grid(w, h)
    x, y = (px / w - 0.5) * WAVE_W, (py / h - 0.5) * WAVE_H
    flat = WAVE_H / WAVE_W
    r = np.maximum(np.hypot(x, y / flat), 1e-3)
    reach = 0.4 * WAVE_W
    # (How fast r grows across the screen there: 1 at the sides, 1 / flat at
    # the top and bottom. d: the distance on screen, not along the ground.)
    steep = np.hypot(x, y / flat ** 2) / r
    d = (r - reach) / np.maximum(steep, 1e-3)
    half = np.hypot(WAVE_WEIGHTS[weight] / np.maximum(steep, 1), 0.8)
    line = np.exp(-(d / half) ** 2)
    heart = np.exp(-(d / (half * 0.6)) ** 2) * 0.8
    # The glow: trailing in behind the line, a little ahead of it.
    soft = np.where(r < reach, np.exp(-(reach - r) / (reach * 0.17)), np.exp(-(r - reach) / (reach * 0.055))) * 0.5
    edge = smooth((0.5 - np.maximum(np.abs(px / w - 0.5), np.abs(py / h - 0.5))) / 0.04)  # (none at the texture's edge)
    white = np.full(px.shape + (3,), 255.0)
    core = np.dstack((white, np.clip(line * 0.9 + soft * (1 - line), 0, 1) * edge))
    rim = np.dstack((white, heart * edge))
    return shrink(rim, w, h), shrink(core, w, h)


def reticle_icon():
    """The reticle as a menu icon: its hooks, dot and two rows, pulled together
    and thick enough to read at 18 px (its own art is 4 times wider than tall)."""
    w = h = 64
    px, py = grid(w, h)
    lines = [[(5, 30), (12, 20), (23, 20)], [(59, 30), (52, 20), (41, 20)],
             [(15, 36), (49, 36)], [(22, 49), (42, 49)]]
    parts = [light(-stroke_depth([line], 0, w, h), 3.0, reach=1.8) for line in lines]
    return out(merge(light(np.hypot(px - 32, py - 20), 4.6, reach=1.6), *parts), w, h, 2)


def ripple_icon():
    """The ripple as a menu icon: two rings lying flat, the outer one fainter."""
    w = h = 64
    px, py = grid(w, h)
    x, y = px - w / 2, (py - h / 2) / 0.5
    r = np.maximum(np.hypot(x, y), 1e-3)
    steep = np.hypot(x, y / 0.5) / r
    line = np.zeros(px.shape)
    for reach, half, strength in ((27.0, 2.6, 0.65), (14.0, 2.8, 1.0)):
        line = np.maximum(line, np.exp(-((r - reach) / np.maximum(steep, 0.2) / half) ** 2) * strength)
    white = np.full(px.shape + (3,), 255.0)
    return (shrink(np.dstack((white, line * 0.25)), w, h), shrink(np.dstack((white, line)), w, h))


# The target frame's portrait ring (2026-12-12): a line of light just inside the
# portrait's edge, its radius 50 of 128, shown about 60 px wide. A whole ring
# (the faint one it fills, and the glint), and one sixteenth of it, at the top,
# turned in game to each of its 16 places; its ends fade into its neighbors',
# so lit side by side they read as one line.
PORTRAIT_WEIGHTS = {"thin": 1.7, "normal": 2.4, "bold": 3.4}  # the line's half width, px
PORTRAIT_R, PORTRAIT_ARCS = 50, 16


def portrait_ring(weight, arc=False):
    px, py = grid(N, N)
    x, y = px - N / 2, py - N / 2
    show = 1.0
    if arc:
        half = np.pi / PORTRAIT_ARCS
        soft = np.radians(2.5)
        show = smooth((half + soft - np.abs(np.arctan2(x, -y))) / (2 * soft))
    return out(light(np.abs(np.hypot(x, y) - PORTRAIT_R), PORTRAIT_WEIGHTS[weight], reach=2.4, show=show), N, N)


def portrait_sweep(weight):
    """Sweep's and Chase's streak on the ring (2026-12-12): its head at the top,
    going clockwise, its tail thinning and fading over a quarter of the ring.
    (Wider than the ring: at its width it was lost on the lit part, run q45b2.)"""
    px, py = grid(N, N)
    x, y = px - N / 2, py - N / 2
    behind = np.degrees(np.arctan2(-x, -y))  # (degrees back from the top, against the clock)
    tail = np.clip(1 - behind / 100, 0, 1)
    show = np.where(behind >= 0, tail ** 1.3, 0) * smooth((behind + 3) / 4) + np.where(behind < 0, smooth((behind + 3) / 4), 0)
    half = PORTRAIT_WEIGHTS[weight] * np.where(behind < 0, 1.9, 0.8 + 1.1 * tail)
    return out(light(np.abs(np.hypot(x, y) - PORTRAIT_R), half, reach=2.4, show=show), N, N)


def portrait_dash(weight):
    """Turning dashes': the ring as 16 dashes, each half its sixteenth."""
    px, py = grid(N, N)
    x, y = px - N / 2, py - N / 2
    step = 2 * np.pi / PORTRAIT_ARCS
    off = np.abs((np.arctan2(x, -y) + step / 2) % step - step / 2)
    soft = np.radians(2.5)
    show = smooth((step / 4 + soft - off) / (2 * soft))
    return out(light(np.abs(np.hypot(x, y) - PORTRAIT_R), PORTRAIT_WEIGHTS[weight], reach=2.4, show=show), N, N)


def portraits():
    for weight in PORTRAIT_WEIGHTS:
        save(portrait_sweep(weight)[1], f"RangeArt_portraitsweep_{weight}_core")
        save(portrait_dash(weight)[1], f"RangeArt_portraitdash_{weight}_core")
        for name, arc in (("portraitring", False), ("portraitarc", True)):
            r, c = portrait_ring(weight, arc)
            save(r, f"RangeArt_{name}_{weight}_rim")
            save(c, f"RangeArt_{name}_{weight}_core")
    return 6 * len(PORTRAIT_WEIGHTS)


def waves():
    for weight in WAVE_WEIGHTS:
        r, c = wave(weight)
        save(r, f"RangeArt_wave_{weight}_rim")
        save(c, f"RangeArt_wave_{weight}_core")
    for name, (r, c) in (("reticleicon", reticle_icon()), ("rippleicon", ripple_icon())):
        save(r, f"RangeArt_{name}_rim")
        save(c, f"RangeArt_{name}_core")
    return 2 * len(WAVE_WEIGHTS) + 4


def cone():
    """Under you's Cone: a quarter circle opening up the screen, lying flat; its two sides and far edge soft lines, a
    faint fill. White, tinted in game. 128 x 128, drawn 1 by 0.66."""
    k = 4
    ys, xs = np.mgrid[0:N * k, 0:N * k]
    x, y = (xs + 0.5) / k - N / 2, N - 8 - (ys + 0.5) / k  # from its tip, up
    half, far = np.arctan2(52, 74), np.hypot(52, 74) * 1.12
    r, turn = np.hypot(x, y), np.abs(np.arctan2(x, y))
    # Distance to the outline: the sides, and the far arc.
    side = np.where(r * np.cos(half - turn) > 0, np.abs(r * np.sin(half - turn)), r)
    side = np.where(r > far, np.hypot(side, r - far), side)
    arc = np.where(turn <= half, np.abs(r - far), 1e3)
    d = np.minimum(side, arc)
    line = np.clip(3.2 - d, 0, 1) + 0.45 * np.exp(-(np.maximum(d - 2.2, 0) / 4.0) ** 2)
    fill = np.where((turn < half) & (r < far), 0.06 + 0.16 * (r / far) ** 2, 0)
    a = np.clip(np.maximum(line, fill), 0, 1)
    a = np.asarray(Image.fromarray((a * 255).astype(np.uint8), "L").resize((N, N), Image.BOX))
    white = np.full((N, N), 255, np.uint8)
    save(Image.fromarray(np.dstack((white, white, white, a)), "RGBA"), "RangeArt_cone")


def main():
    os.makedirs(OUT, exist_ok=True)
    if len(sys.argv) > 2 and sys.argv[2] == "--cone-only":
        cone()
        print(f"made 1 texture in {OUT}")
        return
    if len(sys.argv) > 2 and sys.argv[2] == "--gold-only":
        save(corner_gold(), "RangeArt_corner_gold")
        print(f"made 1 texture in {OUT}")
        return
    if len(sys.argv) > 2 and sys.argv[2] == "--wave-only":
        print(f"made {waves()} textures in {OUT}")
        return
    if len(sys.argv) > 2 and sys.argv[2] == "--portrait-only":
        print(f"made {portraits()} textures in {OUT}")
        return
    cone()
    count = waves() + portraits() + 1
    for weight in RETICLE_WEIGHTS:
        for name, (r, c) in (("reticlehook", reticle_hook(weight)), ("reticledot", reticle_dot(weight))):
            save(r, f"RangeArt_{name}_{weight}_rim")
            save(c, f"RangeArt_{name}_{weight}_core")
            count += 2
        for row in range(1, len(RETICLE_ROWS) + 1):
            r, c = reticle_row(row, weight)
            save(r, f"RangeArt_reticlerow{row}_{weight}_rim")
            save(c, f"RangeArt_reticlerow{row}_{weight}_core")
            count += 2
    if len(sys.argv) > 2 and sys.argv[2] == "--reticle-only":
        print(f"made {count} textures in {OUT}")
        return
    for shape in SHAPES:
        for weight, (half, rim_w) in WEIGHTS.items():
            if shape in LIGHT_SHAPES:
                r, c = LIGHT_SHAPES[shape](weight)
            else:
                rim, core = layers(depth_of(shape, half), rim_w)
                r, c = shrink(rim, N, N), shrink(core, N, N)
            save(r, f"RangeArt_{shape}_{weight}_rim")
            save(c, f"RangeArt_{shape}_{weight}_core")
            count += 2
        save(glow(shape), f"RangeArt_{shape}_glow")
        count += 1
    for name, (r, c) in (("pill", pill()), ("bead", bead())):
        save(r, f"RangeArt_{name}_rim")
        save(c, f"RangeArt_{name}_core")
        count += 2
    for weight in WEIGHTS:
        r, c = corner(weight)
        save(r, f"RangeArt_corner_{weight}_rim")
        save(c, f"RangeArt_corner_{weight}_core")
        count += 2
    save(corner_gold(), "RangeArt_corner_gold")
    count += 1
    print(f"made {count} textures in {OUT}")


if __name__ == "__main__":
    main()
