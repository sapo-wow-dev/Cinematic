"""Themes 2.0's Warrior: a war blade round your player frame, drawn from scratch as one lit object (one height map, one
set of lights), none of it the game's. The user's approved picture, 2026-12-26, as the layers the game needs. From the
repo root: python Media/make_warrior_art.py
Textures/WarriorSword.tga (1024x256) and WarriorSwordSmall.tga (512x128): the sword, with holes for the face and the two
  bars; in the holes only the shade the ring and guard throw. The game draws a big picture small by skipping pixels, so
  the frame takes the one nearer its size on screen (Dev/ThemesTwoWarrior.lua).
Textures/WarriorHoles.tga (512x128): the holes in white, a hair wider: what's behind the sword is cut to it, so nothing
  shows through it in a fade.
Textures/WarriorFill.tga (16x64): a bar's fill, gray, tinted in the game.
It prints the boxes in points and the fill's colors, for the Lua's numbers. Dev copy only (.pkgmeta) until its release.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

Q = 1.0
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
W, H = 2480, 1240
w, h = int(W * Q), int(H * Q)
Y, X = np.mgrid[:h, :w].astype(np.float32)
X = (X + .5) / Q; Y = (Y + .5) / Q
CX, CY = 600., 665.                      # the portrait's middle
HOLE, ROUT = 236., 290.
DX, DY = X - CX, Y - CY
R = np.hypot(DX, DY); TH = np.arctan2(DY, DX)

G = lambda a, s: nd.gaussian_filter(a, s * Q)
def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * t

def noise(cell, seed, octv=4, gain=.5):
    out = np.zeros((h, w), np.float32); amp = 1; tot = 0
    for o in range(octv):
        c = cell / 2 ** o
        if c * Q < 1.5: break
        g = np.random.default_rng(seed * 31 + o).normal(size=(int(H / c) + 5, int(W / c) + 5)).astype(np.float32)
        out += amp * nd.map_coordinates(g, [Y / c + 1, X / c + 1], order=3 if c * Q > 6 else 1, mode='nearest')
        tot += amp * amp; amp *= gain
    return out / math.sqrt(tot)

def poly(*ps):
    im = Image.new('L', (w * 2, h * 2)); d = ImageDraw.Draw(im)
    for p in ps: d.polygon([(x * Q * 2, y * Q * 2) for x, y in p], fill=255)
    return np.asarray(im.resize((w, h), Image.BOX)) > 127
def ed(m): return (nd.distance_transform_edt(m) / Q).astype(np.float32)
def rrect(x0, y0, x1, y1, r):            # signed distance, inside is positive
    qx = np.abs(X - (x0 + x1) / 2) - (x1 - x0) / 2 + r; qy = np.abs(Y - (y0 + y1) / 2) - (y1 - y0) / 2 + r
    return -(np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r)

def blade(ang, r0, length, wid, curve=0., barb=0., at=None):
    """A forged spike: a curved middle line, thick at the root, sharp at the end."""
    a = math.radians(ang); L, Rr = [], []
    px, py = at if at else (CX + r0 * math.sin(a), CY - r0 * math.cos(a))
    n = 40
    for i in range(n + 1):
        t = i / n; b = a + math.radians(curve) * t
        if i: px += math.sin(b) * length / n; py -= math.cos(b) * length / n
        ww = wid * (1 - t) ** .8 * (1 + .22 * math.sin(t * math.pi))
        l = ww * (1 + barb * max(0, 1 - abs(t - .34) / .10)); r = ww
        L.append((px - math.cos(b) * l, py - math.sin(b) * l)); Rr.append((px + math.cos(b) * r, py + math.sin(b) * r))
    return L + Rr[::-1]

Z = np.full((h, w), -60., np.float32); A = np.zeros((h, w), bool)
# 1. The sword's parts. Materials: 0 steel, 1 old brass, 2 blackened iron, 3 leather
from scipy.interpolate import splprep, splev
MAT = np.zeros((h, w), np.int8)
def put(m, z, mat=0):
    global Z, A, MAT
    up_ = m & (z > Z); MAT = np.where(up_, mat, MAT).astype(np.int8); Z = np.where(up_, z, Z); A = A | m
def dome(x, y, r, z0, hh, mat=1):
    q = np.hypot(X - x, Y - y); put(q < r, z0 + hh * np.sqrt(np.clip(1 - (q / r) ** 2, 0, 1)), mat)
def curve(ps, n=60):
    t, _ = splprep(np.array(ps, float).T, s=0, k=min(3, len(ps) - 1)); return [tuple(p) for p in np.array(splev(np.linspace(0, 1, n), t)).T]

# the blade: one cutting edge below, a straight spine with a hook, clipped to the point
spine = [(765, 428), (1120, 423), (1500, 427), (1885, 421)] + curve([(1885, 421), (1945, 407), (1996, 356)], 14) + [(2030, 432)]
clip_ = curve([(2030, 432), (2120, 460), (2230, 482), (2320, 482), (2404, 452)])
belly = curve([(2404, 452), (2374, 578), (2302, 692), (2190, 790), (2050, 852), (1880, 882), (1640, 880), (1300, 864), (1060, 860)]) + curve([(1060, 860), (985, 870), (918, 930)], 14)
bl = spine + clip_ + belly + [(888, 890), (850, 850), (790, 840)]
inner = [(765, 452), (1935, 452)] + curve([(1935, 452), (2040, 478), (2150, 510), (2264, 524)]) + curve([(2264, 524), (2230, 602), (2158, 690), (2050, 760), (1920, 800), (1760, 816), (1560, 818), (1300, 816), (1060, 815)]) + [(970, 821), (922, 856), (888, 836), (780, 824)]
chips = [[(1392, 920), (1404, 854), (1424, 838), (1438, 854), (1466, 862), (1482, 920)], [(1742, 930), (1758, 872), (1786, 856), (1794, 930)],
         [(2168, 880), (2148, 796), (2168, 774), (2200, 782), (2244, 840)], [(2400, 640), (2314, 620), (2330, 598), (2410, 592)],
         [(1562, 408), (1572, 434), (1588, 438), (1602, 408)], [(2200, 450), (2214, 502), (2230, 506), (2256, 450)], [(1590, 930), (1602, 866), (1622, 930)]]
body = poly(bl)
for n_ in chips: body &= ~poly(n_)
mi = poly(inner) & body; do_ = np.minimum(ed(poly(bl)), ed(body) * 1.5); din = ed(~mi)
bevel = body & ~mi
prof = np.where(bevel, 36 * do_ / (do_ + din + .1), 36.)
di_ = ed(mi); prof = prof + 5 * np.exp(-((di_ - 3) / 4.) ** 2) * mi - 5 * np.exp(-((di_ - 13) / 4.) ** 2) * mi
put(body, 16 + prof, 0)

# thin black windows for the name, the health and the rage
NAME = rrect(800, 436, 1900, 522, 8); HP = rrect(800, 538, 1900, 700, 8); MP = rrect(800, 716, 1900, 796, 8)
for sd in (HP, MP):
    m = (sd > -9) & (sd <= 0); put(m, 52 + 10 * (1 - np.abs(sd + 4.5) / 4.5), 0)
    Z = np.where(sd > 0, 4., Z)
# the hilt seen from the side: a cord grip, an iron flange, a small brass nut
m = (X > 236) & (X < 330) & (np.abs(Y - CY) < 50)
put(m, 4 + 40 * np.sqrt(np.clip(1 - ((Y - CY) / 52) ** 2, 0, 1)) + 8 * np.abs(np.sin((X + (Y - CY) * .4) / 25 * math.pi)), 3)
m = poly([(202, CY - 58), (218, CY - 78), (244, CY - 66), (250, CY), (244, CY + 66), (218, CY + 78), (202, CY + 58), (194, CY)]); put(m, 18 + np.minimum(ed(m) * 1.3, 24), 0)
m = poly([(150, CY - 16), (172, CY - 34), (204, CY - 38), (204, CY + 38), (172, CY + 34), (150, CY + 16)]); put(m, 14 + np.minimum(ed(m) * 1.2, 26), 1)

# the cross-guard: two short, blunt brass lugs
for s in (-1, 1):
    F_ = lambda x, y: (x, CY + s * y)
    ps = [F_(738, 200), F_(742, 296), F_(757, 314), F_(812, 310), F_(826, 291), F_(820, 190)]
    if s > 0: ps = [(x - 8, y) for x, y in ps]
    m = poly(ps); d = ed(m); put(m, 60 + np.minimum(d * 1.15, 20) - 4 * np.exp(-((d - 23) / 2.2) ** 2), 1)
    dome(784 - 4 * (s > 0), CY + s * 280, 8, 78, 8, 0)

# the ring: thin blackened iron with a hairline of brass inside
do, di = ROUT - R, R - HOLE; m = (R < ROUT) & (R > HOLE)
z = np.where(di < 13, 26 * np.sqrt(np.clip(1 - ((di - 6) / 7.5) ** 2, 0, 1)), 8 + 24 * np.sqrt(np.clip(1 - ((do - 21) / 24) ** 2, 0, 1)))
put(m, 78 + z, np.where(di < 13, 1, 2))
Z = np.where(R <= HOLE, 4., Z); A = A | (R <= HOLE)
# the level's small ring, down on the left
LX, LY = CX - 196, CY + 208; q = np.hypot(X - LX, Y - LY); LV = 90; e = LV - q
put(q < LV, 104 + np.where(e < 14, 20 * np.sqrt(np.clip(1 - ((e - 7) / 8) ** 2, 0, 1)), np.where(e < 22, 16 * np.sqrt(np.clip(1 - ((e - 18) / 5) ** 2, 0, 1)), 0.)), np.where(e < 14, 2, 1))
MAT = np.where(e >= 22, 2, MAT)

glass = ((HP > 0) | (MP > 0)) & (Z < 20); face = (R <= HOLE) & (Z < 20); hole = np.zeros((h, w), bool)
gem = np.zeros((h, w), bool); iron = A & ~glass & ~face & ~hole
S0, GO, DK, LE = [(MAT == i) & iron for i in range(4)]
fl = lambda m: G(m.astype(np.float32), .8)
flat = mi & S0 & (Z < 60) & (R > ROUT); edgeS = bevel & S0 & (R > ROUT); trim = S0 & ~flat & ~edgeS

# 2. Surface: a hand-forged blade; long grinding marks on the edge, few but deep cuts
Zb = G(Z, 1.2)
n0, n1, n2, n3 = noise(210, 6, 3), noise(60, 1), noise(17, 2, 3), noise(5, 3, 2)
sc = Image.new('L', (w * 2, h * 2)); sd_ = ImageDraw.Draw(sc); rg = np.random.default_rng(11)
def cut(x, y, a, L, wd, f):
    p = np.array([math.cos(a), math.sin(a)]) * L / 2; o = np.array([-p[1], p[0]]) / (L / 2) * wd / 2; c_ = np.array([x, y])
    sd_.polygon([tuple(v * Q * 2) for v in (c_ - p, c_ + o, c_ + p, c_ - o)], fill=f)
for _ in range(70): cut(rg.uniform(850, 2400), rg.uniform(400, 1000), rg.normal(-.95, .35), rg.uniform(30, 150), rg.uniform(1.5, 4), int(rg.uniform(60, 170)))
for x, y, a, L in ((2050, 620, -.95, 220), (2010, 680, -.75, 150), (1180, 842, -.9, 80), (1236, 844, -1.0, 60), (1720, 848, -.8, 90), (2150, 580, -1.15, 110)): cut(x, y, a, L, 7, 255)
scr = np.asarray(sc.resize((w, h), Image.BOX)).astype(np.float32) / 255 * S0 * (R > ROUT) * (1 - .8 * (Y < 535) * (X < 1500))
pits = np.clip(noise(13, 7, 3) + .6 * n0 - 2.1, 0, 1)
def streak(ca, long_, wide, seed):
    c_, s_ = math.cos(ca), math.sin(ca); g_ = np.random.default_rng(seed).normal(size=(400, 400)).astype(np.float32); u_, v_ = X * c_ + Y * s_, -X * s_ + Y * c_; o = 0
    for k_, a_ in ((1, 1.), (2.1, .6), (4.3, .4)): o = o + a_ * nd.map_coordinates(g_, [v_ / wide * k_ % 390, u_ / long_ * k_ % 390], order=1, mode='wrap')
    return o / 1.25
st1, st2 = streak(-1.0, 260, 34, 3), streak(-.05, 420, 26, 5)      # across the edge, and along the flat
S = Zb + S0 * (n1 * .5 + n2 * .08 - scr * 4 - pits * 4) + GO * (n1 * 1.0 + n2 * .25) + DK * (n1 * .8 + n2 * .15) + LE * (n2 * .9 + n3 * .7)
S = G(S, .9)
edge = np.clip((Zb - G(Zb, 5)) / 5, 0, 1); cav = np.clip((G(Zb, 9) - Zb) / 12, 0, 1)

gy, gx = np.gradient(S * Q); nx, ny, nz = -gx, -gy, np.ones_like(gx)
l = np.sqrt(nx * nx + ny * ny + 1); nx /= l; ny /= l; nz /= l

def shadow(lx, ly, slope, reach, soft):
    out = np.zeros_like(Zb); zc = np.where(A, np.where(face, 10, Zb), -30.)
    for i in range(1, 27):
        t = reach * (i / 26) ** 1.4
        s = nd.shift(zc, (-ly * t * Q, -lx * t * Q), order=0, mode='constant', cval=-60)
        out = np.maximum(out, (s - zc - slope * t) / (soft + t * .12))
    return 1 - np.clip(G(np.clip(out, 0, 1), 2), 0, 1)
sh = shadow(-.62, -.785, .50, 170, 7)
ao = 1.
for s_, a_ in ((8, .55), (26, .55), (70, .4)): ao = ao * (1 - a_ * np.clip((G(Zb, s_) - Zb) / (s_ * .9), 0, 1))

def ggx(L, rough):
    L = np.array(L, float); L /= np.linalg.norm(L); hv = L + (0, 0, 1); hv /= np.linalg.norm(hv)
    nl = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1); nh = np.clip(nx * hv[0] + ny * hv[1] + nz * hv[2], 0, 1)
    a2 = rough ** 4; D = a2 / (math.pi * (nh * nh * (a2 - 1) + 1) ** 2); kk = (rough + 1) ** 2 / 8
    return nl, D * nl / (4 * (nl * (1 - kk) + kk) * (nz * (1 - kk) + kk) + 1e-3)
C = lambda *c: np.array(c, np.float32)
def lay(a, c): return a[..., None] * c

rx, ry = 2 * nz * nx, 2 * nz * ny; up = -ry
sky = .10 + .42 * sm(-.2, .9, up) + .30 * np.exp(-((up - .5) / .25) ** 2) + .10 * sm(.3, .95, rx)
rough = np.clip(.58 + .06 * n2 + .10 * cav + .15 * LE, .4, .9)
st = np.where(edgeS, st1, st2); tone = np.clip(1 + .16 * n0 + .17 * st * S0 + .06 * n1, .4, 1.6)
u_ = np.clip(do_ / (do_ + din + .1), 0, 1)                                    # 0 at the cutting edge, 1 where the flat starts
rust = np.clip(sm(-.1, 1.5, n0 * .75 + st * .40 + n1 * .25 + 1.3 * cav - .25) + .8 * pits, 0, 1)
STEEL, RUST = C(.150, .146, .142), C(.120, .060, .036)
f1 = mix(lay(tone, STEEL * .30), lay(tone, RUST * .52), (rust * .75)[..., None])           # the flat: dark, stained
f2 = mix(lay(tone, STEEL), lay(tone, RUST * .85), (rust * .34)[..., None]) * (.62 + .95 * np.clip(1 - u_, 0, 1) ** 1.3)[..., None]          # the ground edge: bare metal
f3 = mix(lay(tone, STEEL * .8), lay(tone, RUST), (rust * .35)[..., None])
br = mix(lay(tone, C(.135, .080, .028)), lay(tone, C(.085, .062, .036)), np.clip(rust * .9, 0, .85)[..., None])
br = br * np.where((R > ROUT) & (X > 650), .42, 1.)[..., None]                       # the guard: nearly black with age
F = lay(fl(flat), C(1, 1, 1)) * f1 + lay(fl(edgeS), C(1, 1, 1)) * f2 + lay(fl(trim), C(1, 1, 1)) * f3 + lay(fl(GO), C(1, 1, 1)) * br + lay(fl(DK) * tone, C(.042, .042, .045)) + lay(fl(LE) * tone, C(.06, .030, .018))
F = F * (1 + 2.0 * edge * np.clip(.7 + .6 * n1, .1, 1.5))[..., None]
lip_ = np.clip(G(scr, 1) - np.roll(G(scr, 1), (int(-3 * Q), int(-3 * Q)), (0, 1)), 0, 1)     # a lit rim on each cut
F = F * (1 - .6 * scr[..., None]) + lay(lip_, C(.13, .125, .115))
kl, ks = ggx((-.55, -.80, .80), rough); rl, rs = ggx((.8, .55, .35), rough)
col = F * (lay(ks * sh, C(.95, .93, .88)) + lay(kl * sh * 1.55, C(1, .97, .92)) + lay(sky * ao, C(.95, .98, 1.05)) + lay(rs * ao, C(.12, .10, .09)))
col *= (1 - .6 * cav)[..., None]
col *= (1 - .38 * flat * sm(545, 525, Y) * sm(1960, 1300, X))[..., None]                     # smoked darker where the name sits
src = np.zeros_like(Zb)
# painted, not rendered: flat dabs of tone with clean borders between them
def dabs(c, r_):
    n = max(1, round(r_ * Q)); k = n + 1; best = None
    lum = c.mean(-1); m1, m2 = nd.uniform_filter(lum, k), nd.uniform_filter(lum * lum, k); var = m2 - m1 * m1
    mean = np.stack([nd.uniform_filter(c[..., i], k) for i in range(3)], -1); o = n // 2 + n % 2; out = c; bv = np.full(lum.shape, 9e9)
    for a in (-o, o):
        for b_ in (-o, o):
            v = np.roll(var, (a, b_), (0, 1)); t = v < bv; bv = np.where(t, v, bv); out = np.where(t[..., None], np.roll(mean, (a, b_), (0, 1)), out)
    return out
col = np.where(iron[..., None], mix(col, dabs(col, 6), .7), col)
col = np.where(hole[..., None], lay(.010 + .012 * sm(0, 60, NAME), C(1, 1, 1.05)), col)

# 9. Liquid behind glass
def tube(sd, x0, x1, y0, y1, fill, deep, mid, hot, seed):
    global col
    v = (Y - y0) / (y1 - y0); s = np.clip(v * 2 - 1, -1, 1); hh = y1 - y0
    wx, wy = noise(150, seed, 3), noise(80, seed + 1, 3)
    def warped(cell, sd2, sx, a):
        n = np.random.default_rng(sd2).normal(size=(64, 256)).astype(np.float32); out = 0; amp = 1
        for o in range(4):
            out = out + amp * nd.map_coordinates(n, [(Y + wy * a) / cell * 2 ** o % 60, (X + wx * a * 1.6) / (cell * sx) * 2 ** o % 250], order=1, mode='wrap'); amp *= .52
        return out
    sw = warped(hh * .42, seed + 5, 3.2, 34); vein = np.exp(-(sw / .34) ** 2)
    end = x0 + (x1 - x0) * fill 
    liq = 1 - sm(-1.5, 1.5, X - end)
    thick = np.sqrt(np.clip(1 - s * s, 0, 1))
    body_ = lay(.30 + .70 * thick, deep) + lay(np.clip(.55 + .10 * sw, 0, 1.3) * thick ** 1.1, mid - deep) + lay(vein * thick * .0, hot)
    body_ += lay(np.exp(-((v - .80) / .13) ** 2) * .34, mid)                      # light gathers low in a tube
    near = np.exp(-np.clip(end - X, 0, None) / (hh * .16)); body_ += lay(near * thick * .15, hot)
    b = np.random.default_rng(seed + 9)
    for _ in range(0):
        bx, by, br = b.uniform(x0 + 30, x0 + (x1 - x0) * fill - 14), y0 + hh * b.uniform(.2, .8), b.uniform(2.2, 6.5) * hh / 160
        dq = np.hypot(X - bx, Y - by); body_ += lay(np.exp(-((dq - br) / 1.3) ** 2) * .5 + np.exp(-(np.hypot(X - bx + br * .4, Y - by + br * .4) / (br * .4)) ** 2) * .6, hot)
    empty = lay(.018 + .05 * np.exp(-((v - .86) / .10) ** 2) + .012 * thick, C(.3, .3, .32))
    c = mix(empty, body_, liq[..., None])
    c += lay(np.exp(-((X - end) / 2.6) ** 2) * thick * 1.2, hot + .15)
    c *= sm(-1, 13, sd)[..., None] * .92 + .08                                    # sunk in its well
    wob = 1 + .10 * wx
    hi = sm(.09, .13, v) * (1 - sm(.12, .36, v + .012 * wx)) * sm(4, 26, sd + 6)
    c += lay(hi * (.012 + .015 * (1 - np.clip((X - x0) / (x1 - x0), 0, 1))) * wob, C(.95, 1.05, 1.15))
    c += lay(np.exp(-((v - .93) / .03) ** 2) * .0, C(.5, .9, 1.2))
    rime = sm(.3, 1.6, noise(26, seed + 14, 5, .65) + 1.1 - sd / (hh * .06)) * .42 # ice creeping in from the lip
    c = mix(c, np.broadcast_to(C(.42, .60, .74), c.shape), (rime * 0)[..., None])
    c *= (.62 + .38 * sh)[..., None]
    col = np.where(((sd > 0) & (Z < 20))[..., None], c, col)
tube(HP, 860, 1900, 538, 700, .82, C(.012, .060, .008), C(.040, .235, .024), C(.16, .42, .09), 40)
tube(MP, 860, 1900, 716, 796, .45, C(.075, .006, .005), C(.34, .020, .014), C(.60, .10, .06), 60)

# Glow, exposure, out
bright = np.clip(col - .75, 0, 2) * A[..., None]
bloom = sum(np.stack([G(bright[..., i], s_) for i in range(3)], -1) * a_ for s_, a_ in ((6, .35), (22, .35), (60, .30)))
aa = G(A.astype(np.float32), .7); halo = np.clip(G(src * A, 26) * .55 + G(src * A, 70) * .45, 0, .5)
col = col + bloom; col = 1.18 * col
col = np.clip(col * (2.51 * col + .03) / (col * (2.43 * col + .59) + .14), 0, 1) ** (1 / 2.2)
shade = np.clip(G(np.roll(A.astype(np.float32), (int(12 * Q), int(6 * Q)), (0, 1)), 13) * .62, 0, 1)
line = 1 - sm(3, 10, nd.distance_transform_edt(~A) / Q); shade = np.maximum(shade, line * .9)
oa = np.clip(aa + (1 - aa) * (shade + halo * (1 - shade)), 0, 1)
out_rgb = (col * aa[..., None] + (1 - aa[..., None]) * lay(halo * (1 - shade), C(0, 0, 0))) / np.maximum(oa, 1e-4)[..., None]

# The layers. S: points to a pixel here, so the face's hole is the game's own portrait (60 points, middle at 54, 49).
S, BOX = .1203, (120, 325, 2480, 1015)
holes = (glass | face).astype(np.float32); hs = G(holes, .7)
dark = np.where(face, (1 - .75 * sm(HOLE * .80, HOLE, R)) * (.45 + .55 * sh), .62 + .38 * sh)
over = 1 - np.clip(dark, 0, 1) ** (1 / 2.2)
al = oa * (1 - hs) + over * hs
rgb = np.clip(out_rgb, 0, 1) * (oa * (1 - hs) / np.maximum(al, 1e-4))[..., None]
x0, y0, x1, y1 = BOX
def tga(a, size, name):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')
    if size: im = im.crop(BOX).resize(size, Image.LANCZOS)
    im.save(os.path.join(ROOT, 'Textures', name + '.tga'), compression=None)
pic = np.dstack([rgb, al])
tga(pic, (1024, 256), 'WarriorSword'); tga(pic, (512, 128), 'WarriorSwordSmall')
wide = (nd.distance_transform_edt(holes < .5) < 7).astype(np.float32)
tga(np.dstack([wide] * 4), (512, 128), 'WarriorHoles')
lit = col / np.clip(dark, .05, 1)[..., None] ** (1 / 2.2)         # (the shade is in the sword's holes: not twice)
band = lit[538:700, 1000:1600].mean(1); top = band.max(0); g = band[:, 1] / top[1]
g = np.interp((np.arange(64) + .5) / 64 * 162, np.arange(162) + .5, g)
tga(np.dstack([np.repeat(g[:, None], 16, 1)] * 3 + [np.ones((64, 16))]), None, 'WarriorFill')
at = lambda x, y: (54 + (x - CX) * S, 49 + (y - CY) * S)
print('sword', [round(v, 2) for v in at(x0, y0)], round((x1 - x0) * S, 2), round((y1 - y0) * S, 2), 'face', round(HOLE * S, 2))
for n_, a, b in (('health', 538, 700), ('power', 716, 796)): print(n_, [round(v, 2) for v in at(860, a)], round(1040 * S, 2), round((b - a) * S, 2))
print('name', [round(v, 2) for v in at(930, 487)], 'level', [round(v, 2) for v in at(LX, LY - 2)])
print('fill', top.round(3), lit[730:780, 900:1200].mean((0, 1)).round(3), 'empty', col[600:640, 1780:1860].mean((0, 1)).round(3))
