"""Vitals lab: stills of every Vitals Vision theme at low health as LowHealth.lua's Apply draws them, all its
layers in its order (shadow, grade, swirl, our art, Blizzard art, heat, sparks, game effect), for both clients:
Forever has nine of Blizzard's files (LowHealth.lua's CLASSIC_FILES), so there most themes get the red edge tinted.
Between beats, no flash. Two scenes: day, and a dark dungeon.

  python -I Tools/vitals-lab/lab.py cache  <shots folder>     (once: one full texreel run's 208 shots, or a folder with
                                                         more and --first/--last WoWScrnShot times)
  python -I Tools/vitals-lab/lab.py stills [--keys a,b] [--scene day|dark]
  python -I Tools/vitals-lab/lab.py art                 (each texture alone, over a mid grey)

Output in out/now (not committed: it holds pictures of Blizzard's art). out/before: the stills from before the
redraw of 2026-12-24; sheet.py puts two folders side by side, and Tools/vitals-gallery's page is made of both."""
import argparse, functools, json, math, os, pathlib, random, re, sys
os.environ.setdefault("OMP_NUM_THREADS", "1")  # (a pool of its own: numpy's threads on top only fight it)
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = HERE / "out"
CACHE = OUT / "blizz"
ART = ROOT / "Textures" / "LowHealth"
W, H = 960, 540
FOREVER_FILES = {131140, 131141, 965906, 965907, 985799, 1273707, 1305137, 1305138, 1610628}
EDGE, WISPY = 131140, 1305138
SOLID = {1273161, 188526, 3308414, 166282, 984062}
OWN_COLORS = {6996936, 2159813, 2395778, 4529965, 5636772, 3522953, 2735672}
OPEN_TOP = {2144748, 3522955, 2395778}  # (frames open at the top, and flames from the bottom)
FX_EDGES = {164: 1803988, 258: 1803988, 129: 1803988, 137: 1803988}


def py(t):
    import lupa
    if lupa.lua_type(t) != "table":
        return t
    keys = list(t.keys())
    if not keys:
        return []
    if all(isinstance(k, int) for k in keys):
        return [py(t[k]) for k in sorted(keys)]
    return {str(k): py(v) for k, v in t.items()}


def load(client):
    """The themes, the defaults, patterns, effects and menu as plain Python."""
    import lupa
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    ns = lua.table()
    ns.isRetail = client == "retail"
    ns.Module = lua.eval("function(_, fn) fn() end")
    run = lua.eval("function(src, ns, name) local f = assert(load(src, name)) f('Cinematic', ns) end")
    for name in ("Atmosphere/ScreenEffectsData.lua", "Atmosphere/LowHealthThemes.lua"):
        run((ROOT / name).read_text(encoding="utf-8"), ns, name)
    lh = (ROOT / "Atmosphere/LowHealth.lua").read_text(encoding="utf-8")
    db = {}
    for key, value in re.findall(r"^DEFAULTS\.(lowHealth\w+) = (\S+)", lh, re.M):
        db[key] = value == "true" if value in ("true", "false") else value.strip('"') if value[0] == '"' else float(value)
    themes = {}
    for i in range(1, len(ns.LOW_HEALTH_THEMES) + 1):
        t = ns.LOW_HEALTH_THEMES[i]
        d = {k: py(t[k]) for k in ("key", "name", "edge", "body", "glow", "glowAlpha", "shadow", "flash", "pulse",
                                   "sparks", "swirl", "heat", "look", "effect")}
        if t.theirs:
            d["theirs"] = {"file": t.theirs[1], "own": t.theirs.own, "second": t.theirs.second}
        themes[t.key] = d
    patterns = {}
    for i in range(1, len(ns.LOW_HEALTH_BLIZZ_PATTERNS) + 1):
        p = ns.LOW_HEALTH_BLIZZ_PATTERNS[i]
        patterns[p[1]] = {"mask": p.mask, "own": bool(p.own), "tiles": p.tiles or 1, "paint": bool(p.paint),
                          "still": bool(p.still)}
    menu = []
    for i in range(1, len(ns.LOW_HEALTH_MENU) + 1):
        e = ns.LOW_HEALTH_MENU[i]
        for j in range(1, len(e[3]) + 1):
            menu.append({"class": e[2], "token": e[1], "spec": e[3][j][1], "key": e[3][j][2],
                         "retail": bool(e.retail or e[3][j].retail)})
    return {"client": client, "db": db, "themes": themes, "patterns": patterns, "menu": menu, "more": py(ns.LOW_HEALTH_MORE),
            "effects": {fx["id"]: fx for fx in py(ns.SCREEN_EFFECTS)}}


# --- textures ---------------------------------------------------------------
_tex = {}


def ours(name):
    """(rgb, alpha) image of ours, or None."""
    if name not in _tex:
        path = ART / (name + ".tga")
        _tex[name] = Image.open(path).convert("RGBA") if path.exists() else None
    return _tex[name]


def blizz(file, client):
    if client == "forever" and file not in FOREVER_FILES:
        return None
    if ("b", file) not in _tex:
        path = CACHE / ("%d.png" % file)
        _tex["b", file] = Image.open(path).convert("RGBA") if path.exists() else None
    return _tex["b", file]


def arr(im):
    a = np.asarray(im, dtype=np.float32) / 255
    return a[..., :3], a[..., 3:4]


def spread(im, sx, sy):
    """An art sx by sy screens in size, from the middle: what the screen shows of it."""
    w, h = im.size
    box = (w * (0.5 - 0.5 / sx), h * (0.5 - 0.5 / sy), w * (0.5 + 0.5 / sx), h * (0.5 + 0.5 / sy))
    return arr(im.resize((W, H), Image.BICUBIC, box=box))


def smooth(t):
    return t * t * (3 - 2 * t)


def lay(img, rgb, a):
    a = np.asarray(a, np.float32)
    img *= 1 - a
    img += np.asarray(rgb, np.float32) * a
    np.clip(img, 0, 1, out=img)


def light(img, rgb, a):
    img += np.asarray(rgb, np.float32) * np.asarray(a, np.float32)
    np.clip(img, 0, 1, out=img)


@functools.lru_cache(None)
def scene(which):
    y = np.linspace(0, 1, H)[:, None, None]
    xs = np.linspace(0, 1, W)
    yy = np.linspace(0, 1, H)[:, None]
    Y, X = np.mgrid[0:H, 0:W]
    if which == "dark":
        # A dungeon hall: dark stone, a torch-lit floor in the middle.
        img = np.ones((H, W, 1)) * np.array([0.10, 0.095, 0.1]) * (1.1 - 0.3 * y)
        d = np.hypot((X - W / 2) / (W * 0.42), (Y - H * 0.68) / (H * 0.42))
        img = img + np.clip(1 - d, 0, 1)[..., None] ** 1.5 * np.array([0.26, 0.19, 0.12])
        pillars = (np.cos(xs * 2 * math.pi * 4) > 0.75)[None, :] & (yy < 0.7)
        img[pillars] *= 0.6
        figure = 0.05
    else:
        # (The gallery's: sky, hills, ground.)
        sky = np.array([0.42, 0.55, 0.68]) * (1 - y * 0.5) + np.array([0.75, 0.72, 0.62]) * y * 0.5
        ground = np.array([0.33, 0.36, 0.22]) * (1.15 - (y - 0.62))
        img = np.where(y < 0.62, sky, ground) * np.ones((H, W, 1))
        hill = 0.58 + 0.04 * np.sin(xs * 7) + 0.02 * np.sin(xs * 19 + 1)
        m = (yy > hill[None, :]) & (yy < 0.62)
        img[m] = img[m] * 0.6 + np.array([0.25, 0.32, 0.3]) * 0.4
        figure = 0.11
    cx, cy = W / 2, H * 0.66
    body = ((X - cx) / 26) ** 2 + ((Y - cy) / 70) ** 2 < 1
    head = ((X - cx) ** 2 + (Y - (cy - 85)) ** 2) < 20 ** 2
    img[body | head] = figure
    return np.clip(img, 0, 1).astype(np.float32)


# --- the drawing: Apply at full, between beats --------------------------------
def sprite(img, im, x, y, size, color, a, add, rot=0, flip=False):
    n = max(2, int(size))
    s = im.resize((n, n), Image.LANCZOS)
    if flip:
        s = s.transpose(Image.FLIP_LEFT_RIGHT)
    if rot:
        s = s.rotate(rot, resample=Image.BICUBIC)
    rgb, al = arr(s)
    x0, y0 = int(x - n / 2), int(y - n / 2)
    ax, ay, bx, by = max(0, x0), max(0, y0), min(W, x0 + n), min(H, y0 + n)
    if bx <= ax or by <= ay:
        return
    region = img[ay:by, ax:bx]
    rgb, al = rgb[ay - y0:by - y0, ax - x0:bx - x0] * np.array(color, np.float32), al[ay - y0:by - y0, ax - x0:bx - x0] * a
    (light if add else lay)(region, rgb, al)


def place(at, reach, sides, wide, rng):
    along = rng.random() if wide else 0.1 + 0.8 * rng.random()
    side = {"top": 1, "bottom": 2}.get(at) or (rng.randint(3, 4) if at == "sides" else rng.randint(1, 4))
    inset = (reach if side <= 2 else sides) * (0.4 + 0.7 * rng.random())
    return {1: (along, inset), 2: (along, 1 - inset), 3: (inset * 0.6, along), 4: (1 - inset * 0.6, along)}[side]


def sparks(img, theme, reach, sides, alpha, rng):
    live = []
    for info in theme.get("sparks") or []:
        life = sum(info["life"]) / 2
        n = (info.get("rate") or 0) / 60 * life
        if info["tex"].startswith("Bolt"):
            n = max(n, 1)  # (one caught in the still: they come a few a minute)
        live += [info] * int(n + rng.random())
    rng.shuffle(live)
    for info in live[:24]:
        drift = info["kind"] == "drift"
        share = 0.2 if drift else 1
        x, y = place(info.get("at"), reach * share, sides * share, drift, rng)
        life, size, t = rng.uniform(*info["life"]), rng.uniform(*info["size"]), rng.random()
        s, rot = t * life, 0
        kind = info["kind"]
        if kind == "flicker":
            a = 0.8
        elif kind == "twinkle":
            a = math.sin(math.pi * t)
        elif drift:
            x, y, size = x + (0.5 - x) * 0.03 * t, y + (0.5 - y) * 0.03 * t, size * (1 + 0.5 * t)
            a = min(1, s / 0.6, (life - s) / 1.2)
        elif kind in ("spiral", "orbit"):
            dx, dy = (x - 0.5) * W, (y - 0.5) * H
            r, turn = math.hypot(dx, dy), math.atan2(dy, dx)
            if kind == "spiral":
                r, turn, a = r * (1 - 0.65 * t * t), turn - 0.45 * 2 * math.pi * t, min(1, s / 0.3, (life - s) / 1.2)
            else:
                turn, a = turn - 0.35 * s, math.sin(math.pi * t)
            x, y, rot = 0.5 + r * math.cos(turn) / W, 0.5 + r * math.sin(turn) / H, -math.degrees(turn)
        else:
            y -= (info.get("speed") or 0.1) * s
            a = min(1, s / 0.3, (life - s) / 1.2)
        im = ours(info["tex"])
        if im and a > 0:
            sprite(img, im, x * W, y * H, size * H, info["color"], min(1, alpha * a), not info.get("flat"), rot,
                   rng.random() < 0.5 and not rot)


def effect_look(fx):
    def scaled(c):
        s = c[3] if len(c) > 3 else 1
        return [min(v * s, 1) for v in c[:3]]
    chroma = lambda c: max(c) - min(c)
    bright = lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
    m, a = scaled(fx["multiply"]), scaled(fx["add"])
    white = chroma(m) < 0.12 and chroma(a) < 0.12 and bright(m) > 0.85 and bright(a) > 0.85
    color = np.array(m if chroma(m) > chroma(a) else a)
    if chroma(m) >= 0.12 and chroma(a) < 0.12 and bright(a) > 0.85:
        color = (color + 1) / 2
    return color, 0.35 if color.min() > 0.6 else 1, (1 - bright(m)) * 0.25 if max(m) < 0.5 else 0, white


def tiled(im, tw, th, rng, still=False):
    rgb, al = arr(im.resize((max(2, tw), max(2, th)), Image.LANCZOS))
    th, tw = al.shape[:2]
    oy, ox = rng.randrange(th), rng.randrange(tw)
    if still:
        oy, ox = 0, 0
    reps = (H // th + 2, W // tw + 2, 1)
    return np.tile(rgb, reps)[oy:oy + H, ox:ox + W], np.tile(al, reps)[oy:oy + H, ox:ox + W]


def game_effect(img, data, theme, alpha, rng):
    info = theme.get("effect")
    fx = info and data["effects"].get(info["id"])
    if not fx or data["client"] != "retail":
        return
    color, glow, darkness, white = effect_look(fx)
    layers = fx["layers"]
    edge = FX_EDGES.get(info["id"]) or (layers[0][0] if layers else None)
    shape = edge and blizz(edge, "retail")
    inset = (info.get("reach", 0.5) - 0.5) * 2 * 0.33
    m = np.ones((H, W, 1), np.float32)
    if shape:
        if inset > 0:
            dx, dy = int(inset * W / 2), int(inset * H / 2)
            m[dy:H - dy, dx:W - dx] = arr(shape.resize((W - 2 * dx, H - 2 * dy), Image.LANCZOS))[1]
        else:
            m = spread(shape, 1 - inset, 1 - inset)[1]
    a = alpha * info.get("alpha", 1) * 0.9
    lay(img, color, 0.15 * glow * m * a)
    lay(img, np.zeros(3), darkness * m * a)
    for layer in layers[1:3]:
        file, su, sv = layer[:3]
        im = file not in SOLID and blizz(file, "retail")
        if not im:
            continue

        def reps(s, across):
            s = abs(s) or 1
            return s * 768 * (W / H if across else 1) if s < 0.05 else s
        rgb, al = tiled(im, int(W / reps(su, True)), int(H / reps(sv, False)), rng)
        light(img, rgb * color, al * 0.6 * glow * m * a)
    over = fx["overlay"] and blizz(fx["overlay"], "retail")
    if over:
        rgb, al = arr(over.resize((W, H), Image.LANCZOS))
        light(img, rgb * (1 if fx["overlay"] in OWN_COLORS else color), al * (0.6 if white else glow) * m * a)


def pick_of(data, theme, look):
    """LowHealth.lua's TheirsPick."""
    client, pick = data["client"], theme.get("theirs")
    has = lambda f: client == "retail" or f in FOREVER_FILES
    file = look["lowHealthGamePattern"]
    if file == "auto":
        file = pick["file"] if pick else EDGE
    file = int(file)
    p = data["patterns"].get(file, {})
    mask, own = p.get("mask"), p.get("own", False)
    if look["lowHealthGameMask"] not in ("auto", "none"):
        mask = int(look["lowHealthGameMask"])
    if look["lowHealthGamePattern"] == "auto" and pick and pick.get("own") is not None:
        own = pick["own"]
    if not pick:
        own = False
    if look["lowHealthGameColors"] != "auto":
        own = look["lowHealthGameColors"] == "own"
    fallback = {"file": EDGE, "mask": None, "tiles": 1, "own": False, "paint": False, "second": None}
    if not has(file):
        return fallback
    if mask and not has(mask):
        mask = WISPY
    second = pick and pick.get("second")
    return {"file": file, "mask": mask, "tiles": p.get("tiles", 1), "own": own, "paint": p.get("paint", False),
            "second": second if second and mask and has(second) else None}


def render(data, key, which="day", only=None):
    """The theme's still. only: a set of layers to draw ("shadow", "ours", "theirs", "swirl", ...), else all."""
    theme, rng = data["themes"][key], random.Random(key)
    look = dict(data["db"])
    look.update(theme.get("look") or {})
    on = lambda name: only is None or name in only
    img = scene(which).copy()
    Y, X = np.mgrid[0:H, 0:W]
    reach, sides = look["lowHealthReach"], look["lowHealthReachSides"]
    if on("shadow"):
        color = np.array(theme["shadow"]) * look["lowHealthRed"]
        for d in ((Y / H) / reach, (1 - Y / H) / reach, (X / W) / sides, (1 - X / W) / sides):
            a = np.interp(d, [0, 0.55, 1], [1, 0.35, 0]) * look["lowHealthDark"]
            lay(img, color, a[..., None])
        grade = 1 + (np.array([0.6, 0.63, 0.68]) + (np.array(theme["flash"]) - [0.6, 0.63, 0.68]) * 0.3 - 1) * 0.5
        img *= grade.astype(np.float32)
    if on("swirl"):
        corner = 0.5 * math.hypot(W, H)
        for info in theme.get("swirl") or []:
            im = ours(info["tex"])
            half = corner * max((1.15 - (1.15 - 0.37) * info["reach"]) / 0.36, 1.02)
            n = im.width / (2 * half)  # (the texture's pixels in one of the screen's)
            c = im.rotate(rng.uniform(0, 360), resample=Image.BICUBIC)
            mid = im.width / 2
            rgb, a = arr(c.resize((W, H), Image.BICUBIC, box=(mid - W / 2 * n, mid - H / 2 * n, mid + W / 2 * n, mid + H / 2 * n)))
            a = a * look["lowHealthSwirlAlpha"] * info["alpha"] * 0.9
            (lay if info["tex"] == "Vortex" else light)(img, rgb * np.array(info["color"], np.float32), a)
    scale = lambda r: max(1, 1.2 + (1 - 1.2) * r)
    alpha = look["lowHealthBloodAlpha"]
    if on("ours") and theme.get("edge") and alpha > 0:
        sx, sy = scale(look["lowHealthBloodReachSides"]), scale(look["lowHealthBloodReach"])
        body, glow = ours(theme["edge"]), ours(theme["edge"] + "Glow")
        if body and theme.get("body"):
            rgb, a = spread(body, sx, sy)
            lay(img, rgb * np.array(theme["body"], np.float32), a * alpha)
        if glow and theme.get("glow"):
            rgb, a = spread(glow, sx, sy)
            light(img, rgb * np.array(theme["glow"], np.float32), a * min(1, alpha * (theme.get("glowAlpha") or 1) * 0.8))
    if on("theirs") and look["lowHealthGameAlpha"] > 0:
        p = pick_of(data, theme, look)
        sx, sy = scale(look["lowHealthGameReachSides"]), scale(look["lowHealthGameReach"])
        color = np.array([1, 1, 1] if p["own"] else theme.get("glow") or theme.get("flash"), np.float32)
        a = look["lowHealthGameAlpha"] * 0.85
        for file, more in ((p["file"], 1), (p["second"], 0.6)):
            im = file and blizz(file, data["client"])
            if not im:
                continue
            tiles = p["tiles"] if more == 1 else data["patterns"].get(file, {}).get("tiles", 1)
            if file == EDGE:
                rgb, al = spread(im, sx, sy)
            else:
                rgb, al = tiled(im, int(W / tiles), int(W / tiles), rng, data["patterns"].get(file, {}).get("still"))
            own = p["own"] if more == 1 else data["patterns"].get(file, {}).get("own")
            if not own:
                rgb = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
                rgb = rgb[..., None] * color
            if p["mask"] and blizz(p["mask"], data["client"]):
                al = al * spread(blizz(p["mask"], data["client"]), sx, sy)[1]
            (lay if p["paint"] and more == 1 else light)(img, rgb, al * a * more)
    if on("heat") and theme.get("heat"):
        info = theme["heat"]
        h = int(H * 0.55 * info.get("reach", 1))
        mask = arr(ours("HeatMask").resize((W, h), Image.LANCZOS))[1]
        for tiles, how in ((4, 1), (7, 0.6)):
            rgb, al = tiled(ours("Heat"), W // tiles, W // tiles, rng)
            light(img[H - h:], rgb[H - h:] * np.array(info["color"], np.float32), al[H - h:] * mask * info["alpha"] * alpha * how * 0.8)
    if on("sparks"):
        sparks(img, theme, reach, sides, alpha, rng)
    if on("effect"):
        game_effect(img, data, theme, alpha, rng)
    return img


def picture(img):
    return Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))


# --- how it reads: numbers beside the eye's judgement ---------------------------
def measures(base, img):
    """edge: how far the edges' brightness falls below the scene's (1: black); tint: how colored the edge band is
    (0-1); hue; middle: how much the middle third changed (it should stay clear)."""
    Y, X = np.mgrid[0:H, 0:W]
    d = np.minimum(np.minimum(X / W, 1 - X / W) * 1.3, np.minimum(Y / H, 1 - Y / H))
    band, mid = d < 0.1, (abs(X / W - 0.5) < 0.17) & (abs(Y / H - 0.45) < 0.17)
    lum = lambda a: a @ np.array([0.3, 0.59, 0.11])
    mean = img[band].mean(axis=0)
    import colorsys
    hue, sat, val = colorsys.rgb_to_hsv(*[float(v) for v in mean])
    return {"dark": round(float(1 - lum(img)[band].mean() / lum(base)[band].mean()), 2),
            "sat": round(sat, 2), "hue": round(hue * 360), "val": round(val, 2),
            "middle": round(float(abs(lum(img) - lum(base))[mid].mean()), 3)}


# --- commands ---------------------------------------------------------------
def cache_one(job):
    file, black, grey = job
    def shot(path):
        im = Image.open(path).convert("RGB")
        im.draft("RGB", (1280, 720))
        a = np.asarray(im.resize((1024, 576), Image.LANCZOS), dtype=np.float32) / 255
        crop = int(118 * 576 / 1440)
        return a.copy(), crop
    (b, crop), (g, _) = shot(black), shot(grey)
    # What the shots don't show: the strip under the reel's label box, and the corner under a tooltip of the game's.
    # An edge (its middle empty) is the same all round: the strip is its bottom, flipped. A pattern repeats: the strip
    # runs from its bottom row (which it follows, tiled) into the row below the strip.
    lit = g if np.abs(g - b).mean() < 0.1 else np.abs(g - 0.5) + b
    edge = lit[230:330, 400:620].mean() < 0.35 * lit[-25:, 100:800].mean()
    for a in (b, g):
        h, w = a.shape[:2]
        cy, cx = int(h * 0.83), int(w * 0.91)
        fade = np.minimum(np.linspace(0, 6, h - cy)[:, None], np.linspace(0, 6, w - cx)[None, :]).clip(0, 1)[..., None]
        a[cy:, cx:] = a[cy:, cx:] * (1 - fade) + a[cy:, :w - cx][:, ::-1] * fade
        if edge:
            top = a[-crop - 2:][::-1]
            if file in OPEN_TOP:
                top = np.repeat(a[crop + 2:crop + 3], crop + 2, axis=0)
            else:
                # (often thinner above than below: squeezed until it meets the row under the strip)
                rows, under = lit[::-1, 200:-200].mean(axis=(1, 2)), lit[crop + 2:crop + 6, 200:-200].mean()
                n = min(range(crop + 2, 3 * crop), key=lambda i: abs(rows[i] - under) + 0.0005 * i)
                strip = Image.fromarray((a[-n:][::-1] * 255).astype(np.uint8))
                top = np.asarray(strip.resize((w, crop + 2), Image.LANCZOS), dtype=np.float32) / 255
            a[:crop + 2] = top
            near, mix = gaussian_filter1d(a[:3 * crop], 5, axis=0), np.exp(-((np.arange(3 * crop) - crop - 2) / 9.0) ** 2)
            a[:3 * crop] += (near - a[:3 * crop]) * mix[:, None, None]  # (no line where the two meet)
        else:
            t = smooth(np.linspace(0, 1, crop))[:, None, None]
            a[:crop] = a[-crop:][::-1] * (1 - t) + a[crop:2 * crop][::-1] * t
    alpha = np.clip(1 - (g - b).mean(axis=2) / 0.5, 0, 1)
    rgb = np.clip(b / np.maximum(alpha, 1 / 255)[..., None], 0, 1)
    Image.fromarray((np.dstack([rgb, alpha]) * 255).astype(np.uint8), "RGBA").save(CACHE / ("%d.png" % file))
    return file, bool(edge)


def cache(folder, first, last):
    CACHE.mkdir(parents=True, exist_ok=True)
    lh = (ROOT / "Atmosphere/LowHealth.lua").read_text(encoding="utf-8")
    at = lh.index("local EDGE_SCOUT = {")
    order = [int(x) for x in re.findall(r"\{ (\d+), \"", lh[at:lh.index("\n}", at)])]
    shots = sorted(p for p in pathlib.Path(folder).iterdir() if p.suffix.lower() == ".jpg"
                   and (not first or first <= p.stem[len("WoWScrnShot_"):] <= last))
    if len(shots) != 2 * len(order):
        sys.exit("need one full texreel run: %d shots, %d textures" % (len(shots), len(order)))
    jobs = [(f, shots[2 * i], shots[2 * i + 1]) for i, f in enumerate(order)]
    with ProcessPoolExecutor(8) as pool:
        done = list(pool.map(cache_one, jobs))
    print("cached", len(done), "of Blizzard's textures; edges:", " ".join(str(f) for f, edge in done if edge))


def still(job):
    client, which, keys = job
    data = load(client)
    base, out = scene(which), {}
    folder = OUT / "now"
    folder.mkdir(parents=True, exist_ok=True)
    for key in keys:
        img = render(data, key, which)
        picture(img).save(folder / ("%s-%s-%s.jpg" % (key, client, which)), quality=88)
        out[key] = measures(base, img)
    return client, which, out


def stills(only, scenes):
    jobs = []
    for client in ("forever", "retail"):
        data = load(client)
        keys = [k for k in data["themes"] if k != "blank" and (not only or k in only)]
        for which in scenes:
            for n in range(3):
                if keys[n::3]:
                    jobs.append((client, which, keys[n::3]))
    result = {}
    with ProcessPoolExecutor(min(12, len(jobs))) as pool:
        for client, which, out in pool.map(still, jobs):
            result.setdefault(client + " " + which, {}).update(out)
    path = OUT / "measures-now.json"
    old = json.loads(path.read_text()) if path.exists() else {}
    for k, v in result.items():
        old.setdefault(k, {}).update(v)
    path.write_text(json.dumps(old, indent=1))
    print("stills:", sum(len(v) for v in result.values()), "in", OUT / "now")


def art():
    folder = OUT / "art-now"
    folder.mkdir(parents=True, exist_ok=True)
    for path in sorted(ART.glob("*.tga")):
        im = Image.open(path).convert("RGBA")
        back = Image.new("RGBA", im.size, (70, 78, 84, 255))
        back.alpha_composite(im)
        back.convert("RGB").save(folder / (path.stem + ".png"))
    print("art in", folder)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("what", choices=["cache", "stills", "art"])
    p.add_argument("folder", nargs="?")
    p.add_argument("--first")
    p.add_argument("--last")
    p.add_argument("--keys", default="")
    p.add_argument("--scene", choices=["day", "dark"])
    a = p.parse_args()
    if a.what == "cache":
        cache(a.folder, a.first, a.last)
    elif a.what == "art":
        art()
    else:
        stills([k for k in a.keys.split(",") if k], [a.scene] if a.scene else ["day", "dark"])
