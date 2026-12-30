"""Themes 2.0's kits, all 13 classes: the target's frame of nine of them, the minimap's ring, the zone's panel, the cast bar's frame and the
action bar's end (the user's own designs from our layout, 2026-12-29: Media/kit/<class>.jpg, druid.webp), cut out and tidied.
From the repo root: python Media/make_class_kit.py [class ...]      (all without one; about 25 s)
Textures/<Class>Target{Small,Tiny,Holes}.tga for NINE (the other four keep make_class_art.py's), <Class>MapRing.tga (512), <Class>MapSquare.tga (512: the same ring
laid along a square map's edge), <Class>ZonePanel.tga
(256x64), <Class>CastBar.tga (512x128), <Class>BarEnd.tga (256: the left one, the right one is flipped;
from Media/kit/<class>-end.jpg where there is one).
It prints the numbers for Style/Class/ClassFrames.lua (aim) and Style/Class/ClassKit.lua (LOOKS). Dev copy only (.pkgmeta).
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
PAD, W, H = 120, 2000, 1333          # every sheet at 2000x1333, PAD empty pixels at its left
FULL = 'paladin priest demonhunter evoker shaman warlock hunter deathknight'.split()
NINE = FULL + ['druid']
# Stone and steel as gray as the ground: never cut there.
SOLID=dict(paladin=[(90,800,295,320),(130,990,597,625),(200,930,660,760)],priest=[(560,806,972,1204),(380,806,1160,1204)],monk=[(560,902,1040,1146),(250,902,1112,1146)],shaman=[(620,804,975,1204)],rogue=[(540,904,1040,1150)])
# Small gaps the ground shows through.
GAP=dict(warlock=[(728,752,378,408)],monk=[(340,368,955,985),(282,308,985,1012)])
def cut(key):
    a=np.asarray(Image.open(os.path.join(HERE,'kit',key+'.jpg')).convert('RGB').resize((W,H),Image.LANCZOS)).astype(np.float32)/255
    # The gray: a smooth field through the picture's empty places.
    v,u=np.mgrid[:H,:W].astype(np.float32); x,y=u/W-.5,v/H-.5; B=np.stack([np.ones_like(x),x,y,x*x,y*y,x*y],-1)
    seed=np.zeros((H,W),bool); seed[:40]=seed[-60:]=True; seed[:,:10]=seed[:,-30:]=True; seed[500:560,:1100]=key in FULL
    med=np.median(a[seed],0); s=seed&(abs(a-med).max(2)<.05)
    for _ in range(2):
        f=np.stack([B@np.linalg.lstsq(B[s][::7],a[...,i][s][::7],rcond=None)[0] for i in range(3)],-1); dif=abs(a-f).max(2); s=dif<.03
    like=dif<.055
    for x0,x1,y0,y1 in SOLID.get(key,()): like[y0:y1,x0:x1]=False
    lab,n=nd.label(like); size=nd.sum(like,lab,range(n+1)); mean=nd.mean(dif,lab,range(n+1)); big=np.argmax(size)
    bg=(lab==big)|((size[lab]>60)&(np.asarray(mean)[lab]<.022)&(lab>0))
    for x0,x1,y0,y1 in GAP.get(key,()): bg[y0:y1,x0:x1]|=nd.binary_opening(dif[y0:y1,x0:x1]<.07)
    al=np.ones((H,W),np.float32); near=nd.binary_dilation(bg,iterations=3); lum,fl=a.mean(2),f.mean(2)
    t=np.clip((fl-lum)/(fl-.17),0,1); al=np.where(near,t,1); al[bg]=0
    c=np.where((near&(al>0))[...,None],np.clip((a-f*(1-al[...,None]))/np.maximum(al[...,None],.08),0,1),a)
    k=a.max(2)<.055; lab,n=nd.label(k); size=nd.sum(k,lab,range(n+1)); hole=k&(size[lab]>1500)
    hole=nd.binary_closing(hole,iterations=2)
    al*=1-nd.gaussian_filter(hole.astype(np.float32),.7)
    p=np.dstack([c*al[...,None],al]); return np.pad(p,((0,0),(PAD,0),(0,0))).astype(np.float32)
def cols(p,x0,x1,y0,y1,s0,s1):
    x0,x1,s0,s1=(n+PAD for n in (x0,x1,s0,s1)); n=s1-s0; x=np.arange(x0,x1); t=(x1-1-x if s0==x1 else x-x0)%(2*n); s=s0+np.where(t<n,t,2*n-1-t)
    new=p[y0:y1][:,s].copy(); w=np.clip((x-x0+1 if s0==x1 else np.minimum(x-x0+1,x1-x))/4,0,1)[None,:,None]; p[y0:y1,x0:x1]=p[y0:y1,x0:x1]*(1-w)+new*w
def shape(pts):
    m=Image.new('L',((W+PAD),H),0); ImageDraw.Draw(m).polygon([(x+PAD,y) for x,y in pts],fill=255); return nd.gaussian_filter(np.asarray(m).astype(np.float32)/255,.8)[...,None]
def move(p,pts,dx,fills):
    m=shape(pts); part=p*m
    for f in fills: cols(p,*f)
    part=np.roll(part,-dx,1); p[:]=part+p*(1-part[...,3:])
def crop(p,x0,x1,y0,y1):
    q=p[y0:y1,x0+PAD:x1+PAD].copy(); return q
# The action bar's end: where it stops at the right, so the ornament sits by the bar and not a long empty plate.
END=dict(rogue=(60,722,690,1180),monk=(120,815,800,1260),mage=(190,915,665,1155),warrior=(215,905,765,1250),
 paladin=(285,810,860,1260),hunter=(285,745,840,1225),evoker=(318,807,870,1222),demonhunter=(298,775,872,1232),deathknight=(300,807,910,1212),warlock=(228,622,815,1240),priest=(322,745,960,1212),shaman=(198,722,846,1275))
ZONE=dict(rogue=(1272,1852),hunter=(1275,1849),warlock=(1275,1851),demonhunter=(1281,1844))
def pieces(key):
    p=cut(key)
    if key=='shaman':
        cols(p,30,215,0,1,300,600); move(p,[(36,100),(212,100),(212,188),(196,192),(196,335),(190,420),(60,425),(36,300)],104,[(20,300,95,430,300,640)])
        p[95:430,PAD-120:PAD-119]=0
    if key=='paladin': move(p,[(58,93),(203,95),(172,158),(150,140),(125,165),(115,200),(131,242),(115,290),(130,332),(168,331),(203,391),(58,392),(26,242)],36,[(20,206,90,395,206,600)])
    if key=='demonhunter': cols(p,186,312,108,207,312,600)
    if key=='hunter': cols(p,161,306,98,207,306,680)
    if key=='evoker':
        t=np.linspace(0,6.283,40); pts=[(92+76*np.cos(i),333+76*np.sin(i)) for i in t]; move(p,pts,44,[(84,175,255,296,220,600),(84,175,296,388,220,600)]); p[388:410,PAD+70:PAD+180]=0
    if key=='warrior': __import__('make_warrior_target').red(p,PAD)
    r=dict(map=crop(p,1160,1975,312,1160),cast=crop(p,55,1065,*((560,800) if key in FULL else (160,415))))
    a,b=ZONE.get(key,(1255,1870)); r['zone']=crop(p,a,b,198,310)
    if key in ZONE:
        z=r['zone']; al=z[...,3]; edge=np.zeros_like(al)
        for i in range(3): edge[:,i]=edge[:,-1-i]=.8*al[:,i if i else 0]
        z[...,:3]*=(1-edge[...,None])
    x0,x1,y0,y1=END[key]; r['end']=crop(p,x0,x1,y0,y1); r['endbase']=(1207 if key in FULL else 1150)-y0
    if key=='demonhunter':
        e=r['end']; dark=np.zeros_like(e); dark[1055-y0:1118-y0,655-x0:]=(.13,.105,.1,1); r['end']=e+dark*(1-e[...,3:])
    if key=='mage':    # (its plinth's plain middle out)
        e=r['end']; r['end']=np.concatenate([e[:,:660-190],e[:,850-190:]],1)
    if key in FULL: r['target']=crop(p,-PAD,1150,45,525)
    return r


def druid():
    """Its own sheet (1248x832, another ground), then as the others."""
    a = np.asarray(Image.open(os.path.join(HERE, 'kit', 'druid.webp')).convert('RGB')).astype(np.float32) / 255
    p = DRUIDCUT(a)

    def cols(x0, x1, y0, y1, s0, s1):
        n = s1 - s0
        x = np.arange(x0, x1)
        t = (x - x0) % (2 * n)
        new = p[y0:y1][:, s0 + np.where(t < n, t, 2 * n - 1 - t)].copy()
        w = np.clip(np.minimum(x - x0 + 1, x1 - x) / 4, 0, 1)[None, :, None]
        p[y0:y1, x0:x1] = p[y0:y1, x0:x1] * (1 - w) + new * w
    p[34:64, 326:402, 3] = 0
    cols(133, 196, 62, 133, 197, 292)
    cols(292, 418, 62, 133, 197, 292)
    yy, xx = np.mgrid[:832, :1248]
    r = np.hypot(xx - 557.5, yy - 172.5)
    out = (xx > 518) & (xx < 596) & (yy > 265) & (yy < 340) & (np.hypot(xx - 640, yy - 254) > 48)
    p[..., 3] = np.where(out, p[..., 3] * np.clip(117 - r, 0, 1), p[..., 3])
    z = out & (r > 112) & (r < 117)
    p[z, :3] *= np.clip((117 - r[z]) / 5, .15, 1)[:, None]
    cols(849, 887, 128, 166, 892, 1060)
    cols(1066, 1097, 150, 167, 900, 1060)
    pre = np.dstack([p[..., :3] * p[..., 3:], p[..., 3]]).astype(np.float32)
    big = np.dstack([np.asarray(Image.fromarray(pre[..., i]).resize((W, 1333), Image.LANCZOS)) for i in range(4)]).clip(0, 1)
    big = np.pad(big, ((0, 0), (PAD, 0), (0, 0)))
    k = W / 1248

    def box(x0, y0, x1, y1):
        return crop(big, *(round(n * k) for n in (x0, x1, y0, y1)))
    r = dict(map=box(730, 205, 1220, 712), zone=box(806, 126, 1144, 194), cast=box(48, 354, 652, 482), end=box(118, 510, 503, 772))
    r['endbase'] = (754 - 510) * k
    r['target'] = untwine(crop(big, -PAD, 1150, 45, 540))
    r['mapat'], r['castat'] = (round(730 * k), round(205 * k)), (round(48 * k), round(354 * k))
    return r


def untwine(p):
    """The vine out of the Druid's name panel (the user, 2026-12-29: long names had the least room there): it still goes round the two rails and up
    past the top one; between them the panel's own wood, mirrored, dark along the post, and the lower rail where its leaf hung."""
    def soft(pts):
        m = Image.new('L', (p.shape[1], p.shape[0]), 0)
        ImageDraw.Draw(m).polygon(pts, fill=255)
        return nd.gaussian_filter(np.asarray(m).astype(np.float32) / 255, .9)[..., None]
    x = np.arange(p.shape[1])
    wood = p[:, np.where(x < 340, 680 - x, x)].copy()
    pts = [(250, 87), (338, 87), (338, 143), (242, 143), (229, 134), (232, 119), (241, 103)]
    m = soft(pts)
    v, u = np.mgrid[:p.shape[0], :p.shape[1]].astype(np.float32)
    far = np.clip((u - np.interp(v, [87, 103, 119, 134, 143], [250, 241, 232, 229, 242])) / 20, 0, 1)
    wood[..., :3] *= (.4 + .6 * far * (2 - far))[..., None]
    p = p * (1 - m) + wood * m
    rail = p[:, np.where(x < 268, 536 - x, x)].copy()
    m = soft([(241, 142), (268, 142), (268, 162), (247, 162), (241, 156)])
    return (p * (1 - m) + rail * m).astype(np.float32)


def DRUIDCUT(a):
    """-> its straight RGBA, holes empty: gray gone, a dark edge kept."""
    sat, lum = a.max(2) - a.min(2), a.mean(2)
    g = (sat < .045) & (lum > .62)
    lab, n = nd.label(g)
    bg = (nd.sum(g, lab, range(n + 1))[lab] > 7) & g
    ground = np.median(a[bg], 0)
    near = nd.binary_dilation(bg, iterations=4)
    al = np.ones(lum.shape, np.float32)
    t = np.clip((ground.mean() - lum) / (ground.mean() - .16), 0, 1)
    al = np.where(near & (sat < .16), t, al)
    al[bg] = 0
    c = np.where((near & (al < .999) & (al > 0))[..., None], np.clip((a - ground * (1 - al[..., None])) / np.maximum(al[..., None], .05), 0, 1), a)
    blk = a.max(2) < 18 / 255
    lab, n = nd.label(blk)
    hole = nd.binary_closing((nd.sum(blk, lab, range(n + 1))[lab] > 1200) & blk, iterations=2)
    return np.dstack([c, al * (1 - nd.gaussian_filter(hole.astype(np.float32), .6))])


Q = 1.2                     # the mock-ups' screen pixels a point: every size below is theirs
TARGET, RING, ZONEBAR, CAST = .2304 / Q, .3744 / Q, .3744 / Q, .3067 / Q
MAPMID = (1562.5, 729)


def tight(a, more=3):
    """-> the box round what's drawn, a few empty pixels round it."""
    y, x = np.where(a[..., 3] > .02)
    return (float(max(x.min() - more, 0)), float(max(y.min() - more, 0)), float(min(x.max() + more + 1, a.shape[1])), float(min(y.max() + more + 1, a.shape[0])))


def straight(a):
    return np.dstack([np.clip(a[..., :3] / np.maximum(a[..., 3:], 1 / 255), 0, 1), np.clip(a[..., 3], 0, 1)])


def harder(pic, px, plate):
    """pic: the Shaman's finished target frame, straight; px: its pixels to one of the screen's; plate: the level's ground, left alone. -> painted over
    to match the player frame (the user, 2026-12-29: "Add the whole frame"): a dark outline, bright edges on the stone, a wider and hotter crack."""
    def rough(n, s):
        return nd.gaussian_filter(n.astype(np.float32), s)[..., None]
    o, al = pic[..., :3], pic[..., 3].astype(np.float32)
    t = tune(np.dstack([o * al[..., None], al]).astype(np.float32), px)
    c = match(t[..., :3].astype(np.float32), al, px, 1.25, .55, .30) / np.maximum(al, .02)[..., None]
    # The copper keeps its own orange: only its light and shadow are harder.
    y0, y1 = ((n @ np.array([.3, .59, .11]))[..., None] for n in (o, c))
    metal = rough(np.clip(((o.max(2) - o.min(2)) / np.maximum(o.max(2), .02) - .42) * 6, 0, 1) * (o.max(2) > .12), .6)
    c = c * (1 - metal) + np.clip(o * np.array([1.06, .96, .86]) * np.minimum(y1 * .72 + y0 * .28, .6) / np.maximum(y0, .04), 0, 1) * metal
    # As bright as it was (the user, 2026-12-29: "a lot darker than before"): each place's own light put back, but for the thin outline.
    def near(n):
        return rough(n[..., 0] * al, 3 * px) / np.maximum(rough(al, 3 * px), .05)
    c = c * (1 - .6 * (1 - metal)) + o * .6 * (1 - metal)       # (the stone's own middle grays: hard light alone left it near black)
    y1 = (c @ np.array([.3, .59, .11]))[..., None]
    c = np.clip(c * np.clip(near(y0) / np.maximum(near(y1), .02), 1, 2) * 1.08, 0, 1)
    v, u = np.mgrid[:al.shape[0], :al.shape[1]]
    strip = rough((u > 222) & (u < 852) & (v > 82) & (v < 134) & (y0[..., 0] < .2), .5 * px)      # (the name's strip: its own dark)
    c = c * (1 - strip) + o * strip
    c = np.where(plate[..., None], o, c)
    # The crack: wider, yellow in its middle, its light on the stone.
    red = o[..., 0] - o[..., 2]
    hot = ((o[..., 0] > .72) & (red > .5) & (o[..., 1] < .62) & (al > .9)).astype(np.float32)
    lab, n = nd.label(nd.binary_dilation(hot > 0, iterations=2))
    hot *= (nd.sum(hot, lab, range(n + 1))[lab] > 60) & (rough(red > .62, 2)[..., 0] > .25)
    c = c + np.clip(rough(hot, 2.6 * px) * 2.6, 0, .75) * np.array([.55, .2, .03])
    for soft, much, less, color in ((.45, 1.9, 0, (1, .45, .06)), (.4, 3.4, 1.1, (1, .9, .4))):
        m = np.clip(rough(hot, soft * px) * much - less, 0, 1)
        c = c * (1 - m) + np.array(color) * m
    return np.dstack([np.clip(c, 0, 1), al])


def livelier(pic, box, px, plate):
    """The Druid's finished target frame painted over to match its player frame (the user, 2026-12-29: "Repaint 3"): harder light and shadow and a dark
    outline, each thing in its own color, fresher green, a brighter gem. pic, px, plate: as harder's; box: round what's drawn."""
    # The white paper left in the gaps between the vines and the ring: out, its rim in the color beside it. (Not the pale rope at the ring's foot.)
    q, (v, u) = pic[..., :3], np.mgrid[:pic.shape[0], :pic.shape[1]]
    x, y = (u - box[0]) / (box[2] - box[0]), (v - box[1]) / (box[3] - box[1])
    pale = lambda least, most: (q.min(2) > least) & (q.max(2) - q.min(2) < most)
    paper = (x > .653) & ~((x > .767) & (x < .86) & (y > .783)) & pale(.5, .17) & (pic[..., 3] > .05)
    lab, n = nd.label(nd.binary_dilation(paper, iterations=2))
    gap = (nd.sum(paper, lab, range(n + 1)) >= 5)[lab] & (lab > 0) & pale(.3, .22)
    at = nd.distance_transform_edt(nd.binary_dilation(gap, iterations=2), return_distances=False, return_indices=True)
    al = (pic[..., 3] * (1 - np.clip(nd.gaussian_filter(gap.astype(np.float32), .7) * 1.5, 0, 1))).astype(np.float32)
    o, grays = q[at[0], at[1]], np.array([.3, .59, .11], np.float32)

    def rough(n, s):
        return nd.gaussian_filter(n.astype(np.float32), s)[..., None]

    def near(n):
        return rough(n[..., 0] * al, 3 * px) / np.maximum(rough(al, 3 * px), .05)
    y0 = (o @ grays)[..., None]
    c = match((o * al[..., None]).astype(np.float32), al, px, .55, .45, .30) / np.maximum(al, .02)[..., None]
    light = (c @ grays)[..., None] * .6 + y0 * .4
    c = np.clip(o * np.minimum(light / np.maximum(y0, .03), 2.4), 0, 1) * .7 + c * .3
    c = np.clip(c * np.clip(near(y0) / np.maximum(near((c @ grays)[..., None]), .02), 1, 1.8) * 1.03, 0, 1)      # (as bright as it was)
    green = rough(np.clip((o[..., 1] - o[..., 0] * .98) * 14, 0, 1) * (o[..., 1] > o[..., 2] * 1.25), .35 * px)
    gem = rough(np.clip((o[..., 2] - o[..., 1] - .12) * 8, 0, 1), .3 * px)
    for m, more in ((green, (1.08, 1.12, .96)), (gem, (1.18, 1.05, 1.18))):
        c = c * (1 - m) + np.clip(c * np.array(more), 0, 1) * m
    return np.where(plate[..., None], np.dstack([o, al]), np.dstack([np.clip(c, 0, 1), al]))


def polar(a, cx, cy):
    v, u = np.mgrid[:a.shape[0], :a.shape[1]].astype(np.float32)
    return np.hypot(u - cx, v - cy), np.degrees(np.arctan2(u - cx, cy - v)) % 360


def calmer(a):
    """The Paladin's target frame, premultiplied, with four studs on its ring in place of eight and none on the level's (the user, 2026-12-29): plain
    arcs of the same ring drawn over them, mirrored in from both sides."""
    def at(a, cx, cy, r, t):
        t = np.radians(t)
        return np.dstack([nd.map_coordinates(a[..., i], [cy - r * np.cos(t), cx + r * np.sin(t)], order=1) for i in range(4)])

    def plain(a, cx, cy, where, half, r0, r1):
        r, t = polar(a, cx, cy)
        d = (t - where + 180) % 360 - 180
        w = np.clip(d / 6 + .5, 0, 1)[..., None]
        new = at(a, cx, cy, r, where - 2 * half - d) * (1 - w) + at(a, cx, cy, r, where + 2 * half - d) * w
        m = (np.clip((half - abs(d)) / 1.5 + .5, 0, 1) * np.clip(r - r0, 0, 1) * np.clip(r1 - r, 0, 1))[..., None]
        return a * (1 - m) + new * m
    ring, level = (1015, 234), (1145, 361)
    a = a.copy()
    for where, to in ((45, 200), (225, 200), (315, 191.5)):
        a = plain(a, *ring, where, 10.5, 128, to)
    r, t = polar(a, *ring)
    tip = (r > 190.5) & (r < 215)                   # (the studs' tips, past the ring: out, or the name's panel over them)
    a[tip & (((t > 30) & (t < 60)) | ((t > 212) & (t < 235.5)))] = 0
    m = (nd.gaussian_filter((tip & (t > 303) & (t < 327)).astype(np.float32), .7) * (r > 190.5))[..., None]
    a = a * (1 - m) + np.roll(a, 45, 1) * m
    badge, far = a.copy(), polar(a, *level)[0]
    for where in (0, 90, 180, 270):
        badge = plain(badge, *level, where, 17, 50, 69)
    # Behind the level: the ring's other side.
    m = (np.clip((t - 101) / 2, 0, 1) * np.clip((170 - t) / 2, 0, 1) * (r > 125) * (r < 193))[..., None]
    a = a * (1 - m) + at(a, *ring, r, 360 - t) * m
    a = np.where((far < 95)[..., None] & (r > 192)[..., None], 0, a)
    m = np.clip(69.5 - far, 0, 1)[..., None]
    return (badge * m + a * (1 - m)).astype(np.float32)


def royal(pic, box, px, plate):
    """The Paladin's finished target frame in its player frame's own gold, silver and blue (the user, 2026-12-29: "Build it"): each metal takes the
    colors that one has there, dark for dark and light for light. pic, px, plate: as harder's; box: round what's drawn."""
    grays = np.array([.3, .59, .11], np.float32)

    def kinds(c):
        most = c.max(2)
        sat = (most - c.min(2)) / np.maximum(most, .02)
        gold = np.clip((sat - .30) * 8, 0, 1) * (c[..., 0] > c[..., 2] * 1.25)
        blue = np.clip((c[..., 2] / np.maximum(c[..., 0], .02) - 1.18) * 8, 0, 1) * (sat > .15)
        return gold, blue, np.clip(1 - gold - blue, 0, 1)
    own = np.asarray(Image.open(os.path.join(HERE, 'paladin_frame.png')).convert('RGBA'), np.float32) / 255
    solid, own = nd.binary_erosion(own[..., 3] > .95, iterations=6), own[..., :3]
    v, u = np.mgrid[:own.shape[0], :own.shape[1]]
    strip = (u > 745) & (u < 1350) & (v > 352) & (v < 408)      # (its name's panel)

    def colors(m):
        c = own[m]
        return np.stack([q.mean(0) for q in np.array_split(c[np.argsort(c @ grays)], 64)])
    (gold, blue, steel), (g, b, s) = kinds(own), kinds(pic[..., :3])
    looks = ((g, colors(solid & (gold > .8) & (u > 150)), .9), (b, colors(strip & (blue > .5)), .85),
             (s, colors(solid & (steel > .9) & (own.max(2) > .12)), .55))
    o, al = pic[..., :3], pic[..., 3].astype(np.float32)
    y = (match((o * al[..., None]).astype(np.float32), al, px, .55, .45, .30) / np.maximum(al, .02)[..., None]) @ grays * .5 + (o @ grays) * .5
    c = o.copy()
    for m, look, much in looks:
        there = np.sort(y[(m > .6) & (al > .95) & (o.max(2) > .10)])
        rank = np.searchsorted(there, y) / len(there) * 63
        new = np.dstack([np.interp(rank, np.arange(64), look[:, i]) for i in range(3)])
        t = (nd.gaussian_filter(m, .5) * much * np.clip((o.max(2) - .06) / .08, 0, 1))[..., None]
        c = c * (1 - t) + new * t
    gem = nd.gaussian_filter(((polar(pic, 158.5, 197)[0] < 22) & (g > .5)).astype(np.float32), .8)[..., None]
    c = c * (1 - gem) + np.clip(o * np.array([1.12, 1.06, .9]), 0, 1) * gem
    edge = np.clip(nd.distance_transform_edt(al > .5) / px, 0, 1.4)
    c = c * (.4 + .6 * np.clip((edge - .6) / .6, 0, 1))[..., None]
    return np.where(plate[..., None], pic, np.dstack([np.clip(c, 0, 1), al]))


# The Hunter's bones in its skull's yellow-green, and its rails and level ring in the gray steel of its player frame: the colors measured there.
BONE, IRON = np.array([1.003, 1.087, 1.05]), np.array([1.07, .98, .915])


def bones(o, al, px):
    """-> where the painted bones and fangs are, ending softly. o: straight colors."""
    hi, lo = o.max(2), o.min(2)
    s = (hi - lo) / np.maximum(hi, .02)
    m = (o[..., 0] >= o[..., 1]) & (o[..., 1] > o[..., 2] * 1.08) & (o[..., 1] > o[..., 0] * .82) & (s > .12) & (s < .58) & (hi > .42) & (al > .5)
    lab, n = nd.label(nd.binary_closing(m, iterations=2))
    big = nd.sum(m, lab, range(n + 1)) > 900
    return nd.gaussian_filter(nd.binary_fill_holes(big[lab] & (lab > 0)).astype(np.float32), .25 * px)[..., None]


def rugged(pic, px, iron, plate):
    """The Hunter's finished target frame painted over to match its player frame (the user, 2026-12-29: "Yes, your picks"): harder light and shadow, each
    thing in its own color; BONE and IRON. iron: where the green becomes steel (the portrait's ring stays green); px, plate: as harder's."""
    o, al, grays = pic[..., :3], pic[..., 3].astype(np.float32), np.array([.3, .59, .11], np.float32)

    def rough(n, s):
        return nd.gaussian_filter(n.astype(np.float32), s)[..., None]

    def light(c):
        return (c @ grays)[..., None]

    def near(n):
        return rough(n[..., 0] * al, 3 * px) / np.maximum(rough(al, 3 * px), .05)
    y0 = light(o)
    c = match((o * al[..., None]).astype(np.float32), al, px, .55, .45, .30) / np.maximum(al, .02)[..., None]
    y = light(c) * .6 + y0 * .4
    c = np.clip(o * np.minimum(y / np.maximum(y0, .03), 2.4), 0, 1) * .7 + c * .3
    c = np.clip(c * np.clip(near(y0) / np.maximum(near(light(c)), .02), 1, 1.8) * 1.03, 0, 1)      # (as bright as it was)
    m = bones(o, al, px)
    c = c * (1 - m) + np.clip(c * BONE, 0, 1) * m
    m = rough(np.clip((o[..., 1] - o[..., 0]) * 14, 0, 1) * iron, .3 * px)
    c = c * (1 - m) + np.clip(light(c) * 1.18 * IRON, 0, 1) * m
    return np.where(plate[..., None], pic, np.dstack([np.clip(c, 0, 1), al]))


STEEL = np.array([84, 82, 95], np.float32) / 255        # the Death Knight's player frame's, measured there


def frosted(a, name=''):
    """The Death Knight's piece in its player frame's purple-gray steel; the ice and the gem keep their blue, and the dark strips behind the names stay as
    dark (the user, 2026-12-29: "Build them"). a: straight colors."""
    c, al = a[..., :3], a[..., 3]
    steel = 1 - np.clip(((c[..., 2] - c[..., 0]) / np.maximum(c.max(2), .05) - .33) / .17, 0, 1)
    k = STEEL / c[(al > .8) & (steel > .95) & (c.mean(2) > 35 / 255)].mean(0)
    light = np.clip((c.mean(2, keepdims=True) - .2) / .12, 0, 1)
    k = k / k.mean() * (1 + (k.mean() - 1) * light)
    return np.dstack([np.clip(c * (1 + (k - 1) * steel[..., None]), 0, 1), al]).astype(np.float32)


def shorter(a, x0, x1, y0):
    """Premultiplied: what hangs under y0 between x0 and x1, half as long (the Death Knight's icicles under the target's face)."""
    a, part = a.copy(), a[y0:, x0:x1]
    n = part.shape[0]
    at = np.arange(n) * 2.
    low = np.clip(at.astype(int), 0, n - 2)
    new = part[low] * (1 - at + low)[:, None, None] + part[low + 1] * (at - low)[:, None, None]
    new[at >= n - 1] = 0
    a[y0:, x0:x1] = new
    return a


def target(key, a, title):
    import make_class_art as A
    if key == 'paladin':
        a = calmer(a)
    if key == 'deathknight':
        a = shorter(a, *(round((x - 178) / TARGET + 893.5) + PAD for x in (152, 188)), round((86 - 49) / TARGET + 276.4) - 45)
    if key == 'warlock':
        a = __import__('make_warlock_art').horned(a, pieces(key)['end'])
    pic = straight(a)
    face = (872 if key == 'deathknight' else 895, 279)
    seeds = {'face': face, 'health': (405, 250), 'power': (405, 336), 'level': (1025, 406)}
    lab, _ = nd.label(pic[..., 3] < .5)
    hole = {k: lab == lab[y - 45, x + PAD] for k, (x, y) in seeds.items()}
    for k, m in hole.items():
        x, y = seeds[k]
        assert lab[y - 45, x + PAD] and not (m[0].any() or m[-1].any() or m[:, 0].any() or m[:, -1].any()), '%s: %s is open or shut' % (key, k)
    assert len({int(m.sum()) for m in hole.values()}) == 4, key + ': two holes run together'
    # The level's own ground, then the bars sunk in their frame.
    v, u = np.mgrid[:pic.shape[0], :pic.shape[1]].astype(np.float32)
    far = np.clip(np.hypot(u - PAD - 1025, v + 45 - 406) / 60, 0, 1)[..., None]
    ground = np.array(A.GROUND[key][0]) * (1 - far) + np.array(A.GROUND[key][1]) * far
    under = nd.binary_dilation(hole['level'], iterations=3)[..., None]
    pic = np.dstack([np.where(under, pic[..., :3] * pic[..., 3:] + ground * (1 - pic[..., 3:]), pic[..., :3]), np.where(under[..., 0], 1, pic[..., 3])])
    if key == 'paladin':        # (the bars' dark edge follows its plate's curve: the straight one left a black corner)
        import make_class_plain as plain
        straight_one, disc = plain.rounded, np.hypot(*np.mgrid[-9:10, -9:10]) <= 9
        plain.rounded = lambda m: nd.binary_opening(m, disc)
        A.bevel(pic, hole)
        plain.rounded = straight_one
    else:
        A.bevel(pic, hole)
    box = tight(pic)
    wide = (nd.distance_transform_edt(~(hole['health'] | hole['power'] | hole['face'])) < 4).astype(np.float32)
    if key == 'shaman':
        pic = harder(pic, (box[2] - box[0]) / 270, np.hypot(u - PAD - 1025, v + 45 - 406) < 54)
    if key == 'druid':
        pic = livelier(pic, box, (box[2] - box[0]) / 252.5, np.hypot(u - PAD - 1025, v + 45 - 406) < 50)
    if key == 'paladin':
        pic = royal(pic, box, (box[2] - box[0]) / 261, np.hypot(u - PAD - 1025, v + 45 - 406) < 50)
    if key == 'hunter':
        level, x, y = np.hypot(u - PAD - 1025, v + 45 - 406), abs(u - PAD - 1025), abs(v + 45 - 406)
        iron = ((np.hypot(u - PAD - 895, v + 45 - 279) > 186) & (u - PAD < 760)) | (level < 72) | (((x < 9) | (y < 9)) & (level < 90))
        pic = rugged(pic, (box[2] - box[0]) / 250, iron, level < 50)
    if key == 'deathknight':
        pic = frosted(pic)
    if key == 'evoker':         # (its gem: the red of the one on its player frame, it was pinker: the user, 2026-12-29)
        gem = (pic[..., 0] > pic[..., 1] * 1.9) & (pic[..., 0] > .18) & (pic[..., 3] > .05) & (u < box[0] + .3 * (box[2] - box[0]))
        gem = nd.gaussian_filter(gem.astype(np.float32), .8)[..., None]
        pic = np.dstack([pic[..., :3] * (1 - gem + np.array([.934, .985, .498]) * gem), pic[..., 3]])
    if key == 'warlock':
        pic = __import__('make_warlock_art').lively(pic)
    hard = key in ('shaman', 'druid', 'paladin', 'hunter', 'warlock')      # (painted over: hard enough as they are)
    A.tga(pic, (512, 256), title + 'TargetSmall', box, 20 if key == 'paladin' else 0 if hard else 40)
    A.tga(pic, (256, 128), title + 'TargetTiny', box, 30 if hard else 70)
    A.tga(np.dstack([wide] * 4), (512, 256), title + 'TargetHoles', box)

    def X(x):
        return 178 + (x - 893.5) * TARGET

    def Y(y):
        return 49 + (y - 276.4) * TARGET

    def flat(x0, y0, x1, y1):
        return '{ %.2f, %.2f, %.2f, %.2f }' % (X(x0), Y(y0), (x1 - x0) * TARGET, (y1 - y0) * TARGET)
    out = ['art = ' + flat(box[0] - PAD, box[1] + 45, box[2] - PAD, box[3] + 45)]
    for k in ('health', 'power'):
        y, x = np.where(hole[k])
        out.append('%s = %s' % (k, flat(x.min() - PAD, y.min() + 45, x.max() + 1 - PAD, y.max() + 46)))
    nx = {'shaman': 425, 'paladin': 430, 'hunter': 470, 'demonhunter': 430, 'deathknight': 400}.get(key, 415)
    ny = {'evoker': 163, 'priest': 164, 'deathknight': 166}.get(key, 155)
    out.append('name = { %.1f, %.1f, %.1f }' % (X(nx), 2 * min(nx - 90, 735 - nx) * TARGET, Y(ny)))
    y, x = np.where(hole['face'])
    out.append('faceAt = { %.1f, %.1f }, face = %.2f' % (X((x.min() + x.max() + 1) / 2 - PAD), Y((y.min() + y.max() + 1) / 2 + 45), (x.max() + 1 - x.min()) / 2 * TARGET + .7))
    out.append('level = { %.1f, %.1f }' % (X(1025), Y(406)))
    return 'aim = { %s },' % ', '.join(out)


# The square map's frame: the ring unrolled and laid along a square with round corners. A little longer than the ring, so it's stretched where
# it's plain: KEEP are the places that aren't (degrees from the top, clockwise: middle, half as wide), CORNER what belongs on a corner and isn't
# quite there on the ring.
MAPHALF, BEND = 99 / RING, 26 / RING
KEEP = dict(warrior=[(180, 9), (90, 9)], shaman=[(180, 12), (90, 10)], mage=[(180, 21)], evoker=[(180, 20)], warlock=[(180, 15)], demonhunter=[(180, 12)])
CORNER = dict(warrior={325: 315, 215: 225})


# A ring drawn thinner (the user, 2026-12-29: "make the minimap art thinner", 25 points beside the game's 10): how thick, in points; where its plain
# ring begins and ends as painted; its ornaments (degrees from the top, clockwise: middle, half as wide): they get smaller by as much both ways, so a
# round one stays round, and the plain stone between them is drawn out. The new ring begins at INNER, over the map's edge.
THIN = dict(shaman=(14, 94.3, 119.5, [(180, 12.5), (90, 10), (318, 10.5), (228, 10), (38, 7), (206, 5)]),
            paladin=(14, 96.2, 117.5, [(45.5, 19), (135, 19), (180, 7.5), (225.5, 19), (314.7, 19)]),
            demonhunter=(14, 97.4, 116.7, [(180, 11), (46.5, 17.5), (229, 18.5), (315, 42)]),      # (its gem, two straps, the horn)
            mage=(14, 97.3, 117.2, [(180, 21), (45, 9.5), (134.5, 9.5), (225.5, 9.5), (314.5, 9.5)]),      # (its crystal, four straps)
            evoker=(14, 96.4, 117.1, [(180, 8.5), (94.5, 26), (265.5, 26)]),      # (its gem, two bands of scales)
            warrior=(14, 96.8, 117.5, [(180, 8), (90, 8), (214.5, 8), (325, 8)] + [(at, 3) for at in (0, 28.5, 59, 121, 151, 239.5, 270, 300)]),      # (its knob, blocks, studs)
            hunter=(14, 96.2, 117, [(180, 9), (35, 12.5), (140, 15.5), (250.5, 13), (304.5, 28.5)]),      # (its knob, three straps, the fang)
            druid=(14, 96.4, 116.8, [(180, 8.5), (45, 10.5), (224.5, 10.5), (125, 24), (261.5, 16), (341.5, 17.5)]))     # (its gem, ropes, vines)
# (The Death Knight's gem, the middle of its ice, its rivets and its plates' joints.)
THIN['deathknight'] = (14, 96.3, 119.2, [(180, 7.5), (133.5, 8), (313.5, 8)] + [(at, 3) for at in (16, 31, 60, 75, 105, 119.5, 149, 164, 196, 211, 240, 255, 284.5, 299.5, 329, 344)]
                       + [(at, 2) for at in (23.5, 68, 111.8, 156.5, 204, 248, 291.8, 336.5)])
THIN['rogue'] = (14, 96.5, 117.4, [(42, 15.5), (140, 27), (180, 8.5), (225, 16.5), (273, 25.5)])      # (its four straps with the poison on them, its gem)
THIN['monk'] = (14, 94.1, 118.2, [(180, 8.5)] + [(at, 9.5) for at in (45, 135, 225.5, 314.5)])      # (its gem, its four jade blocks)
THIN['warlock'] = (14, 96.6, 117.4, [(180, 15), (43.5, 7.5), (86, 10.5), (220, 10.5), (317, 10.5)])      # (its gem, its clamp, its three cracks)
THIN['priest'] = (14, 96.8, 116.7, [(180, 7), (95, 29.5), (265, 29.5)])      # (its gem, its two bands of feathers)
INNER = 96.5


def thin(key, a, cx, cy):
    """-> the ring drawn thinner, and its middle."""
    if key not in THIN:
        return a, cx, cy
    thick, low, high, ornaments = THIN[key]
    f, n = thick / (high - low), 900
    v, u = np.mgrid[:n, :n] - n / 2.
    d, turn = np.hypot(u, v) * RING, np.degrees(np.arctan2(u, -v)) % 360
    knots = sorted((at + s * half * f, at + s * half) for at, half in ornaments for s in (-1, 1))
    to, was = [k for k, _ in knots], [w for _, w in knots]
    turn = np.radians(np.interp(turn, [to[-1] - 360] + to + [to[0] + 360], [was[-1] - 360] + was + [was[0] + 360]))
    r = (low + (d - INNER) / f) / RING
    out = np.dstack([nd.map_coordinates(a[..., i], [cy - r * np.cos(turn), cx + r * np.sin(turn)], order=1) for i in range(4)])
    out[r * RING < low - 14] = 0
    return out, n / 2, n / 2


def square(key, a, cx, cy):
    v, u = np.mgrid[:a.shape[0], :a.shape[1]]
    d, solid = np.hypot(u - cx, v - cy), a[..., 3] > .5
    on = [n for n in range(250, 400) if solid[(d >= n) & (d < n + 1)].mean() > .5]
    low, high = on[0], on[-1] + 1
    mean, mid = (low + high) / 2, MAPHALF + (high - low) / 2 - 6     # (it lies a little over the map's edge)
    side = mid - BEND
    eighth = side + BEND * np.pi / 4
    n = 1000
    y, x = np.mgrid[:n, :n].astype(np.float32) - n / 2
    ax, ay = abs(x), abs(y)
    bent, flat = (ax > side) & (ay > side), ax > ay
    qx, qy = ax - side, ay - side
    off = np.where(bent, np.hypot(qx, qy) - BEND, np.maximum(ax, ay) - mid)
    turn = np.arctan2(np.where(flat, qy, qx), np.maximum(np.where(flat, qx, qy), 1e-6))
    along = np.where(bent, side + BEND * turn, np.minimum(np.minimum(ax, ay), side))
    # How far along its edge, clockwise from the top's middle.
    middle = np.where(flat, np.where(x > 0, 2, 6), np.where(y > 0, 4, 0)) * eighth
    way = np.where(flat, np.where(x > 0, np.sign(y), -np.sign(y)), np.where(y > 0, -np.sign(x), np.sign(x)))
    s = (middle + way * along) % (8 * eighth)
    knots = {i * eighth: i * 45. for i in range(9)}
    for at, to in CORNER.get(key, {}).items():
        knots[to / 45 * eighth] = float(at)
    for at, half in KEEP.get(key, [(180, 10)]):
        for sign in (-1, 1):
            knots[at / 45 * eighth + sign * np.radians(half) * mean] = at + sign * half
    way = sorted(knots.items())
    turn = np.radians(np.interp(s, [k for k, _ in way], [t for _, t in way]) - 90)
    r = mean + off
    out = np.dstack([nd.map_coordinates(a[..., i], [cy + r * np.sin(turn), cx + r * np.cos(turn)], order=1) for i in range(4)])
    out[off < -(high - low) / 2 - 60] = 0
    b = tight(out)
    return out, b, 'square = { %.1f, %.1f, %.1f, %.1f }' % tuple(m * RING for m in (b[0] - n / 2, b[1] - n / 2, b[2] - b[0], b[3] - b[1]))


# The bar's end as a statue of its own, no plank (Media/kit/<class>-end.jpg, on its own layout: the bar's left edge at 1354, its bottom at 1211, 9.9 pixels
# a point; two blue blocks stand for the buttons). CLAWS: from where to the right it is drawn narrower, and how much, so its claws end on the bar's border.
# No window for the page arrows: they lie on the dark leather, as on the game's griffin, and the right end is the same picture mirrored (the user, 2026-12-29).
EDGE, FOOT, STEP, CLAWS = 1354, 1211, 7.6 * W / 1536, dict(demonhunter=(1312, .69), shaman=(1900, 1), druid=(1651, .38))
# AT: an older end with only its plank painted over, on a sheet of its own: the bar's edge (a little right of the sheet's: the plain part
# under the arrows), the bar's foot, pixels a point.
AT = dict(shaman=(EDGE, FOOT, STEP / .85), druid=(1692, 1171.9, 8 * W / 1536))     # (the step: 5.6 as painted, drawn at 70%, so its gem and antler are about as small as the frame's)
# Another older end repainted so: Media/kit/<class>-end.png, its ground already clear, and <class>-end.json: edge, foot and step as in AT, claws as in CLAWS.
# The player frames are the crisper paintings (the user, 2026-12-29: the ends "do not match the unit frame style"): the Shaman's is painted over to
# match: how much harder their small and their large light and shadow are, and how bright the whole is.
MATCH = dict(shaman=(1.2, .5, .37))


def tune(p, px):
    """p: the finished end, premultiplied; px: its pixels to one of the 256 file's. -> the Shaman's stone and copper in the frame's own colors (slate
    shadows, pale green-blue lights, brighter metal), the lava's glow on the stone by it. (The user, 2026-12-29: "still looks stylistically different".)"""
    al = p[..., 3:]
    c = np.where(al > .02, p[..., :3] / np.maximum(al, .02), 0)
    light = (c @ np.array([.299, .587, .114]))[..., None]
    sat = ((c.max(2) - c.min(2)) / np.maximum(c.max(2), .02))[..., None]
    gray, t = np.clip((.34 - sat) * 7, 0, 1), np.clip((light - .22) / .35, 0, 1)
    stone = np.clip(light * (np.array([.86, .87, 1.10]) * (1 - t) + np.array([.86, 1.03, .98]) * t) * (.90 + .10 * t), 0, 1)
    hot = ((c[..., 0] > .75) & (sat[..., 0] > .65) & (al[..., 0] > .5))[..., None]
    glow = np.clip(nd.gaussian_filter(hot[..., 0].astype(np.float32), 6 * px) * 2.2, 0, .55)[..., None]
    copper = np.clip((sat - .42) * 6, 0, 1) * ~hot
    c = c * (1 - gray) + (stone * .8 + c * .2) * gray
    c = c * (1 - copper) + np.clip(c * np.array([1.16, 1.13, 1.0]), 0, 1) * copper
    return np.dstack([np.clip(c + glow * np.array([.42, .17, .03]) * ~hot, 0, 1) * al, al])


def match(c, al, px, small, large, light):
    """c: premultiplied; px: how many of its pixels are one on the screen. -> harder light and shadow, fewer soft steps, a dark outline."""
    def soft(n, s):
        return nd.gaussian_filter(n * al, s * px, truncate=3) / np.maximum(nd.gaussian_filter(al, s * px, truncate=3), .05)
    c = c / np.maximum(al, .02)[..., None]
    y = c @ np.array([.3, .59, .11], np.float32)
    near = soft(y, .9)
    t = np.clip((np.clip(y + small * (y - near) + large * (near - soft(y, 4)), 0, 1) - .33) * 1.12 + light, .015, 1)
    c = np.clip(c * np.clip(t / np.maximum(y, .03), 0, 2.2)[..., None], 0, 1)
    m = c.mean(2, keepdims=True)
    c = np.clip(m + (c - m) * 1.12, 0, 1)
    c = c * .6 + np.round(c * 14) / 14 * .4
    inside = np.clip(nd.distance_transform_edt(al > .5) / px, 0, 1.4)      # (a line a little over a screen pixel wide)
    return c * (.4 + .6 * np.clip((inside - .8) / .6, 0, 1))[..., None] * al[..., None]


def keyed(key):
    """-> a painted end without its gray and blue: its colors (premultiplied) and what is solid."""
    a = np.asarray(Image.open(os.path.join(HERE, 'kit', key + '-end.jpg')).convert('RGB').resize((W, H), Image.LANCZOS)).astype(np.float32) / 255
    blue = (a[..., 2] > .6) & (a[..., 2] - a[..., 0] > .45) & (a[..., 2] - a[..., 1] > .3)
    # The gray: a smooth field through all that is near it.
    v, u = np.mgrid[:H, :W].astype(np.float32)
    x, y = u / W - .5, v / H - .5
    B = np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)
    s = abs(a - np.median(a[:60], (0, 1))).max(2) < .06
    for _ in range(2):
        f = np.stack([B @ np.linalg.lstsq(B[s][::17], a[..., i][s][::17], rcond=None)[0] for i in range(3)], -1)
        dif = abs(a - f).max(2)
        s = dif < .03
    lab, n = nd.label(dif < .06)
    ground = np.isin(lab, np.where(nd.sum(dif < .06, lab, range(n + 1)) > (40 if key == 'druid' else 400))[0]) & (dif < .06)      # (the Druid's gaps are small, and nothing on it is gray)
    if key == 'druid':
        ground |= nd.binary_dilation(blue, iterations=5)
    if key == 'shaman':
        # Its rock is nearly the ground's gray: only what is open to the picture's border counts (through gaps wider than 6 pixels), and a closed gap
        # that is as flat as the ground.
        ground |= nd.binary_dilation(blue, iterations=3)
        lab, n = nd.label(nd.binary_erosion(ground, iterations=3, border_value=1))
        flat, size = nd.mean(dif < .025, lab, range(n + 1)), np.bincount(lab.ravel())
        keep = [i for i in range(1, n + 1) if i in lab[0] or i in lab[:, 0] or i in lab[-1] or size[i] > 50 and flat[i] > .85]
        ground &= nd.binary_dilation(np.isin(lab, keep), iterations=6)
    ground |= blue
    lab, n = nd.label(nd.binary_opening(~ground, iterations=4))
    main = lab == np.argmax(np.bincount(lab.ravel())[1:]) + 1
    body = ~ground & nd.binary_dilation(main, iterations=7)
    al = nd.gaussian_filter(nd.binary_erosion(body, iterations=2).astype(np.float32), 1)
    core = nd.binary_erosion(body, iterations=4)                # (the edge's own colors: from just inside it)
    at = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
    return a[at[0], at[1]] * al[..., None], al


def statue(key, title):
    clear = os.path.join(HERE, 'kit', key + '-end.png')
    if os.path.exists(clear):
        with open(clear[:-3] + 'json') as f:
            at = json.load(f)
        (edge, foot, step), (x0, n) = (at['edge'], at['foot'], at['step']), at['claws']
        a = np.asarray(Image.open(clear).convert('RGBA')).astype(np.float32) / 255
        a = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
        a = np.dstack([np.asarray(Image.fromarray(a[..., i]).resize((W, H), Image.LANCZOS)) for i in range(4)]).clip(0, 1)
        c, al = a[..., :3], a[..., 3]
    else:
        (edge, foot, step), (x0, n) = AT.get(key, (EDGE, FOOT, STEP)), CLAWS[key]
        c, al = keyed(key)
    way = np.arange(W, dtype=np.float32)
    way = np.where(way < x0, way, x0 + (way - x0) / n)
    left, part = np.clip(way.astype(int), 0, W - 2), np.clip(way - way.astype(int), 0, 1)[:, None]
    p = np.dstack([c, al])
    p = p[:, left] * (1 - part) + p[:, left + 1] * part
    c, al = p[..., :3], p[..., 3]
    if key in MATCH:
        c = match(c, al, STEP / Q, *MATCH[key])        # (as it was painted, whatever size it's drawn at)
    # A soft shadow round it, a little down and to the right: it stands in front of the bar.
    dark = np.roll(nd.gaussian_filter(al, 16), (8, 8), (0, 1)) * .6
    dark[:8] = 0        # (the foot's, come round to the top)
    if key == 'priest':         # (its banner's shadow ends before the buttons)
        dark *= np.clip((edge + 8.6 * step - np.arange(W)) / (1.5 * step), 0, 1)
    out = np.dstack([c, al + dark * (1 - al)])
    b = tight(out)
    if key == 'warlock':        # (75 points wide: out of 256 it would be grainy, as the Paladin's was)
        __import__('make_class_art').tga(straight(out), (128, 128), title + 'BarEnd', b, 40)
        return 'bar = { %.1f, %.1f, %.1f, %.1f }' % ((b[2] - b[0]) / step, (b[3] - b[1]) / step, (b[3] - foot) / step, (b[2] - edge) / step)
    if key == 'shaman':
        out = tune(out, (b[2] - b[0]) / 256)
    A = __import__('make_class_art')
    # (The Hunter's, 95 points wide: out of 256 its feathers came out jagged, as the Paladin's did.)
    A.tga(straight(out), (128, 128) if key == 'hunter' else (256, 256), title + 'BarEnd', b, 40)
    if key == 'deathknight':    # (78 points wide)
        A.tga(straight(out), (128, 128), title + 'BarEnd', b, 40)
    if key == 'priest':         # (95 points wide)
        A.tga(straight(out), (128, 128), title + 'BarEnd', b, 40)
    if key == 'rogue':          # (92 points wide: out of 256 its bottle was grainy in the game, qb8b4)
        A.tga(straight(out), (128, 128), title + 'BarEnd', b, 40)
    return 'bar = { %.1f, %.1f, %.1f, %.1f }' % ((b[2] - b[0]) / step, (b[3] - b[1]) / step, (b[3] - foot) / step, (b[2] - edge) / step)


def make(key):
    import make_class_art as A
    title, full = A.TITLE.get(key, key.capitalize()), key in NINE
    r = druid() if key == 'druid' else pieces(key)
    out = [target(key, r['target'], title)] if full else []
    row = []

    a, (mx, my) = r['map'], r.get('mapat', (1160, 312))
    a, cx, cy = thin(key, a, MAPMID[0] - mx, MAPMID[1] - my)
    if key == 'deathknight':
        a = frosted(straight(a))
        a[..., :3] *= a[..., 3:]
    if key == 'warlock':
        a = __import__('make_warlock_art').ringed(a, cx, cy)
    b = tight(a)
    A.tga(straight(a), (512, 512), title + 'MapRing', b, 30)
    flat, fb, said = square(key, a, cx, cy)
    A.tga(straight(flat), (512, 512), title + 'MapSquare', fb, 30)
    v, u = np.mgrid[:a.shape[0], :a.shape[1]]
    d = np.hypot(u - cx, v - cy)
    solid = a[..., 3] > .5
    inside = [(solid & (abs(d - n) < 1)).sum() / max((abs(d - n) < 1).sum(), 1) for n in range(280, 345)]
    row.append('ring = { %.1f, %.1f, %.1f, %.1f }' % ((b[0] - cx) * RING, (b[1] - cy) * RING, (b[2] - b[0]) * RING, (b[3] - b[1]) * RING))
    row.append(said)
    hole = next((280 + i for i, n in enumerate(inside) if n > .5), 0) * RING

    a = r['zone'] if key != 'warlock' else __import__('make_warlock_art').ended(r['zone'], .08, 256)
    b = tight(a, 2)
    k = ZONEBAR * (.6 * 1.13 / (W / 1248) / .3744 if key == 'druid' else 1)
    A.tga(frosted(straight(a)) if key == 'deathknight' else straight(a), (256, 64), title + 'ZonePanel', b, 40)
    row.append('zone = { %.1f, %.1f }' % ((b[2] - b[0]) * k, (b[3] - b[1]) * k))

    a, (cx, cy) = r['cast'], r.get('castat', (55, 560 if key in FULL else 160))
    b, mid, name = tight(a), 646 if full else 269, 709 if full else 332
    if key == 'hunter':
        c = straight(a)
        m = bones(c[..., :3], c[..., 3], (b[2] - b[0]) / 300)
        a = np.dstack([np.clip(c[..., :3] * (1 - m + BONE * m), 0, 1) * c[..., 3:], c[..., 3]])
    if key == 'warlock':
        a = __import__('make_warlock_art').ended(a, .12, 512)
    if key == 'druid':
        mid, name = 402 * W / 1248, 442 * W / 1248
    A.tga(frosted(straight(a)) if key == 'deathknight' else straight(a), (512, 128), title + 'CastBar', b, 40)
    row.append('cast = { %.1f, %.1f, %.1f, %.1f, %.1f }' % ((b[0] + cx - 560) * CAST, (b[1] + cy - mid) * CAST, (b[2] - b[0]) * CAST, (b[3] - b[1]) * CAST, (name - mid) * CAST))
    y, x = np.where((a[..., 3] < .5) & (nd.label(a[..., 3] < .5)[0] == nd.label(a[..., 3] < .5)[0][int(mid - cy), int(560 - cx)]))
    bar = tuple(round(float(n) * CAST, 1) for n in (x.min() + cx - 560, x.max() + 1 + cx - 560, y.min() + cy - mid, y.max() + 1 + cy - mid))

    if key == 'priest':
        __import__('make_priest_art').repaint()
    if key in CLAWS or os.path.exists(os.path.join(HERE, 'kit', key + '-end.png')):
        row.append(statue(key, title))
        out.append('\t%s = { %s },' % (key, ', '.join(row)))
        return key, '\n'.join(out)
    a, k = r['end'], (.3838 if full else .2706) / Q * (.7 if key == 'paladin' else 1)       # (the user, 2026-12-29: "70%", after 55%)
    b = tight(a, 2)
    b = (b[0], b[1], float(a.shape[1]), b[3])                   # (its right edge meets the bar)
    # (The Paladin's, about 117 pixels wide on the screen: at 95, out of 256, it was grainy in the game, q6627.)
    A.tga(straight(a), (128, 128) if key == 'paladin' else (256, 256), title + 'BarEnd', b, 25 if key == 'paladin' else 40)
    row.append('bar = { %.1f, %.1f, %.1f }' % ((b[2] - b[0]) * k, (b[3] - b[1]) * k, (b[3] - r['endbase']) * k))
    out.append('\t%s = { %s },' % (key, ', '.join(row)))
    out.append('   (hole of the ring %.1f points; the cast bar\'s: %s)' % (hole, bar))
    return key, '\n'.join(out)


if __name__ == '__main__':
    # (A plain white one, to cut a bar to its own box: as a mask an 8x8 one would fade out over a sixteenth of the bar.)
    Image.new('RGBA', (256, 32), (255,) * 4).save(os.path.join(HERE, '..', 'Textures', 'ClassSolid.tga'), compression=None)
    # (The dark behind a colored name: even to its ends, soft only at the very edge. Media: ThemesTwoWarrior's Named.)
    soft = lambda n, r: (lambda t: t * t * (3 - 2 * t))(np.clip(np.minimum(np.linspace(0, 1, n), np.linspace(1, 0, n)) / r, 0, 1))
    dark = Image.new('RGBA', (128, 16), (255,) * 4)
    dark.putalpha(Image.fromarray((np.outer(soft(16, .28), soft(128, .07)) * 255).astype('uint8')))
    dark.save(os.path.join(HERE, '..', 'Textures', 'ClassNameDark.tga'), compression=None)
    with ProcessPoolExecutor(4) as pool:
        for key, text in pool.map(make, sys.argv[1:] or FULL + ['druid', 'rogue', 'monk', 'mage', 'warrior']):
            print('--', key)
            print(text)
