"""The Rogue's, Monk's, Mage's and Warrior's target frames, dressed (the user, 2026-12-29: 'some target frames look really basic'). Their sheets
(Media/kit/<class>.jpg) hold no target's frame, so theirs were bare rails (make_class_plain.py). Now what their sheets do hold is put on them: a dagger,
tied bamboo, the crystal's gold work or an axe down the left end, and the minimap ring's paint on the Mage's ring
(the others' own rings are bolder than their minimap's). None much taller than the ring: all the art was too much here once.
dress(key, pic, hole) -> the same picture, as on the target's side (flipped). make_class_art.py target calls it.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

MAPMID = (1562.5, 729)
ROOM = 300          # pixels more at the bars' end, for what sticks out there
# ring: the minimap's paint on it. pts: the ornament's outline on the sheet (loose where nothing lies beside it). turn: degrees, against the clock.
# tall: its height on the frame, points. at: how far its right edge goes in over the bars' left end, how far its middle is under the frame's middle.
# close: its shadow on the frame it lies against, points wide.
DRESS = dict(
    rogue=dict(tall=70, at=(2, 0), turn=-14, close=2.6, pts=[(101, 166), (106, 216), (121, 249), (123, 262), (121, 276), (131, 305), (138, 299), (152, 305), (153, 317), (141, 325),
        (149, 345), (157, 380), (162, 389), (161, 407), (122, 402), (122, 393), (131, 382), (128, 363), (111, 335), (103, 347), (80, 332), (80, 322), (106, 323), (88, 308), (60, 250), (60, 220), (83, 180)]),
    monk=dict(tall=72, at=(1.5, 0), turn=0, pts=[(60, 200), (132.5, 200), (131, 380), (134, 384), (134, 400), (60, 400)]),
    mage=dict(ring=True, tall=56, at=(11.5, 0), turn=0, pts=[(118, 210), (181, 210), (172, 234), (160, 229), (132, 229), (124, 238), (134, 262), (141, 272), (134, 284), (146, 300), (134, 316),
        (141, 328), (129, 345), (125, 362), (132, 371), (160, 371), (166, 364), (181, 390), (118, 390), (70, 300)]),
    warrior=dict(tall=55, at=(1.4, 0), turn=14.9, pts=[(506, 765), (520, 812), (511, 836), (494, 839), (457, 968), (427, 1008), (441, 1018), (430, 1100),
        (425, 1110), (420, 1128), (393, 1138), (369, 1117), (375, 1087), (302, 1093), (272, 1130), (258, 1098), (258, 992), (278, 954), (325, 893), (374, 860), (380, 939), (359, 962), (359, 1003), (388, 1017),
        (390, 1006), (400, 1006), (404, 956), (443, 826), (450, 786)]))


def over(top, under):
    return top + under * (1 - top[..., 3:])


def ink(a, wide=5):
    """The dark line and the small shadow round a part."""
    d = nd.distance_transform_edt(a < .5)
    k = np.maximum(np.clip(wide + .5 - d, 0, 1) * .92, np.clip(1 - (d - wide) / 11, 0, 1) * .3)
    return np.dstack([k * .035, k * .03, k * .04, k])


def dress(key, pic, hole, pt):
    """pt: points a pixel. pic: straight colors, 0..1."""
    q = DRESS.get(key)
    if not q:
        return pic
    import make_class_kit as kit
    import make_class_plain as plain
    sheet = kit.cut(key)
    h, w = pic.shape[:2]
    p = np.dstack([pic[..., :3] * pic[..., 3:], pic[..., 3]])
    v, u = np.mgrid[:h, :w].astype(np.float32)
    cx, cy, R = plain.K[key]['c']
    cx, band = w - 1 - cx, plain.K[key]['band']
    if q.get('ring'):
        x0, y0 = MAPMID[0] + kit.PAD, MAPMID[1]
        t = np.radians(np.arange(0, 360, 1))
        near = np.array([[sheet[int(y0 + r * np.sin(a)), int(x0 + r * np.cos(a)), 3] > .5 for a in t] for r in range(280, 400)]).mean(1)
        on = np.where(near > .5)[0] + 280
        low, high = on[0], on[-1] + 1
        r, a = np.hypot(u - cx, v - cy), np.arctan2(v - cy, u - cx)
        far = low + (r - R) * (high - low) / band
        ring = np.dstack([nd.map_coordinates(sheet[..., i], [y0 + far * np.sin(a), x0 + far * np.cos(a)], order=1) for i in range(4)])
        ring[(r < R - 3) | (r > R + band * 1.7)] = 0
        plate = np.pad(plain.plate(key), ((0, 0), (0, ROOM)))[:, ::-1]
        keep = p * nd.gaussian_filter(nd.binary_dilation(plate, iterations=5).astype(np.float32), .8)[..., None]
        p[(r > R - 4) & (r < R + band + 6)] = 0
        shade = ink(ring[..., 3] > .5)
        shade[r < R] = 0
        p = over(keep, over(over(ring, shade), p))
    # The ornament: cut out, turned, sized.
    xs, ys = zip(*q['pts'])
    x0, x1, y0, y1 = int(min(xs)) - 80, int(max(xs)) + 80, int(min(ys)) - 60, int(max(ys)) + 60
    x0 = max(x0, -kit.PAD)
    m = Image.new('L', ((x1 - x0) * 4, (y1 - y0) * 4), 0)
    ImageDraw.Draw(m).polygon([((x - x0) * 4, (y - y0) * 4) for x, y in q['pts']], fill=255)
    m = np.asarray(m.resize((x1 - x0, y1 - y0), Image.LANCZOS)).astype(np.float32) / 255
    o = sheet[y0:y1, x0 + kit.PAD:x1 + kit.PAD] * nd.gaussian_filter(m, .5)[..., None]
    if q['turn']:
        o = np.dstack([nd.rotate(o[..., i], q['turn'], order=1) for i in range(4)]).clip(0, 1)
    ys, xs = np.where(o[..., 3] > .3)
    o = o[ys.min() - 2:ys.max() + 3, xs.min() - 2:xs.max() + 3]
    k = q['tall'] / pt / o.shape[0]
    size = (round(o.shape[1] * k), round(o.shape[0] * k))
    o = np.dstack([np.asarray(Image.fromarray(o[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]).clip(0, 1)
    bars = (hole['health'] | hole['power'])[:, ::-1]
    left = np.where(bars.any(0))[0][0]
    rows = np.where((p[..., 3] > .5)[:, int(left) + 200])[0]
    mid = (rows[0] + rows[-1]) / 2 + q['at'][1] / pt
    x, y = round(left + q['at'][0] / pt - size[0]), round(mid - size[1] / 2)
    lay = np.zeros_like(p)
    lay[max(y, 0):y + size[1], max(x, 0):x + size[0]] = o[max(-y, 0):, max(-x, 0):][:h - max(y, 0)]
    if key == 'monk':                             # (its old side of bamboo is under the new post; the lower one ends in it)
        p[:, :max(x + 4, 0)] = 0
    if q.get('close'):                            # (only on what's painted: none on the bars or beside the frame)
        dark = np.clip(1 - (nd.distance_transform_edt(lay[..., 3] < .5) - 5) * pt / q['close'], 0, 1) * .75
        p[..., :3] *= 1 - dark[..., None]
    p = over(over(lay, ink(lay[..., 3])), p)
    a = np.clip(p, 0, 1)
    return np.dstack([np.clip(a[..., :3] / np.maximum(a[..., 3:], 1 / 255), 0, 1), a[..., 3]]).astype(np.float32)
