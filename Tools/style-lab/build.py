"""Builds Tools/style-lab/out/style-lab.html: every frame the Style pages can
preview, drawn by the addon's own code (dump.lua) in each style theme, on a
page you can look through and compare. From the repo root:

    python Tools/style-lab/build.py [retail|forever] [--only=hearth,rune]

The addon's own textures go in as they are. The game's art isn't ours to copy
(nor to reach from here), so anything of the game's is a stand-in drawn by
standin() below: the same shape and rough color, never the picture. Text uses
web fonts near the game's for the same reason.
"""
import base64
import datetime
import hashlib
import io
import json
import math
import os
import re
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw

# (Findings in Russian, Chinese and Korean print as they are: the console's own code page can't.)
sys.stdout.reconfigure(encoding="utf-8", errors="replace")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # (python -I leaves it out)
import atlascuts  # noqa: E402
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(HERE, "out")


def png(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def ours(path):
    """An Interface\\AddOns\\<addon>\\... texture of ours, or None."""
    m = re.match(r"(?i)interface\\addons\\[^\\]+\\(.+)$", path)
    if not m:
        return None
    rel = m.group(1).replace("\\", "/")
    for ext in ("", ".tga", ".blp", ".png"):
        full = os.path.join(ROOT, rel + ext)
        if os.path.isfile(full) and not full.endswith(".blp"):
            im = Image.open(full).convert("RGBA")
            if max(im.size) > 512:
                im.thumbnail((512, 512))
            return im
    return None


def vertical(top, bottom, w=64, h=32):
    y = np.linspace(0, 1, h)[:, None, None]
    a = np.array(top, dtype=float)
    b = np.array(bottom, dtype=float)
    rgba = (a * (1 - y) + b * y) * np.ones((h, w, 1))
    return Image.fromarray(rgba.astype(np.uint8), "RGBA")


def disc(size=128):
    im = Image.new("RGBA", (size * 2, size * 2), (0, 0, 0, 0))
    ImageDraw.Draw(im).ellipse((2, 2, size * 2 - 3, size * 2 - 3), fill=(255, 255, 255, 255))
    return im.resize((size, size), Image.LANCZOS)


def icon(name):
    """A stand-in spell icon: a painted square in a color from its name."""
    h = hashlib.md5(name.lower().encode()).digest()
    hue = h[0] / 255
    size = 64
    yy, xx = np.mgrid[0:size, 0:size] / (size - 1)
    r = np.sqrt((xx - 0.42) ** 2 + (yy - 0.38) ** 2)
    base = np.array([0.5 + 0.5 * math.cos(6.28 * (hue + k / 3)) for k in range(3)])
    base = 0.34 + 0.42 * base  # (quiet: a stand-in shouldn't shout over the theme)
    glow = np.clip(1.15 - r * 1.5, 0, 1)[..., None]
    rgb = base * (0.22 + 0.78 * glow) + glow ** 3 * 0.35
    edge = np.minimum.reduce([xx, yy, 1 - xx, 1 - yy])[..., None]
    rgb = rgb * np.clip(edge * 14, 0.35, 1)
    out = np.dstack([np.clip(rgb, 0, 1) * 255, np.full((size, size), 255.0)])
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def bar(kind="soft"):
    if kind == "game":
        return vertical((235, 235, 235, 255), (150, 150, 150, 255), 64, 16)
    return vertical((255, 255, 255, 255), (190, 190, 190, 255), 64, 16)


def panel(color=(20, 20, 26, 235)):
    return Image.new("RGBA", (8, 8), color)


def spark():
    u = np.linspace(-1, 1, 16)[None, :]
    v = np.linspace(-1, 1, 32)[:, None]
    a = np.exp(-(u / 0.3) ** 2) * (1 - v ** 4) * 255
    out = np.dstack([np.full(a.shape, 255.0)] * 3 + [a])
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def edge_strip():
    """A stand-in tooltip border (the page draws it as a line)."""
    return Image.new("RGBA", (8, 8), (160, 160, 170, 255))


def standin(name):
    low = name.lower()
    if "white8x8" in low:
        return Image.new("RGBA", (8, 8), (255, 255, 255, 255))
    if "portraitalphamask" in low or "circle" in low or "mask" in low:
        return disc()
    if "\\icons\\" in low or low.startswith("inv_") or low.startswith("spell_") or low.startswith("ability_"):
        return icon(name)
    if "spark" in low:
        return spark()
    if "background" in low or "-bg" in low or "dialogbox" in low:
        return panel()
    if any(k in low for k in ("statusbar", "-bar", "bar-", "fill", "barfill", "skills")):
        return bar("game")
    if "border" in low:
        return edge_strip()
    if "emptyslot" in low or "iconframe-slot" in low:
        return panel((30, 30, 34, 200))
    if "quickslot" in low or "iconframe" in low:
        return None  # (a button's ring: left out, the icon shows square)
    return None


def assets_of(shots):
    """Every texture the shots draw: ours as they are, the game's as stand-ins."""
    assets, missing = {}, {}
    for shot in shots:
        if not shot:
            continue
        for item in shot["items"]:
            for key in ("file", "atlas", "mask", "bg", "edge"):
                name = item.get(key)
                if not name or name in assets or name in missing:
                    continue
                # (A texture set by its file id, a number: no path to draw it from, a stand-in box.)
                if not isinstance(name, str):
                    print(f"menu lab: a texture set by file id {name} on {shot.get('page', '?')}: left as missing")
                    missing[str(name)] = True
                    continue
                # (No stand-in for it: the game's own from the art export, if this PC has it. The lab's page is out of git.)
                im = ours(name) or atlascuts.cut(name, game_art) or standin(name) or ("\\" in name and game_art(name) or None)
                if im is None:
                    missing[name] = True
                else:
                    assets[name] = png(im)
    return assets, sorted(missing)


# The Menu Lab's states (--menu-all): each a load of its own (the language and
# the gamepad UI are read as the addon loads).
# (German: the longest words; Russian: Cyrillic; Chinese: characters as wide as
# the font, breaking anywhere. French, Spanish, Italian, Portuguese: long
# phrases where German has one long word, e.g. the Friendly NPCs Kinds grid's
# "Banquiers et commissaires-priseurs" over its next column, 2026-12-11.
# long: every word 40% longer, menu_dump.lua's Long, the welcome window only:
# its fit before its translations exist.)
MENU_STATES = [("forever", ""), ("retail", ""), ("forever", "gamepad"), ("forever", "lang=deDE"),
               ("forever", "lang=ruRU"), ("forever", "lang=zhCN"), ("forever", "lang=frFR"),
               ("forever", "lang=esES"), ("forever", "lang=itIT"), ("forever", "lang=ptBR"),
               ("forever", "lang=koKR"), ("forever", "lang=zhTW"), ("forever", "lang=long")]
# (long is every page now, 2026-12-24: a new page's fit before its translations exist.)

# --menu-changed: the pages the work since the last commit touches, in the
# languages whose text differs most (long: 40% longer English; German: long
# words; French: long phrases; Russian: Cyrillic; Chinese, Korean: full-width).
CHANGED_LANGS = ["long", "deDE", "frFR", "ruRU", "zhCN", "koKR"]


def menu_name(client, state):
    tag = re.sub(r"[^\w]+", "-", state).strip("-")
    return "menu-lab-%s%s" % (client, "-" + tag if tag else "")


def same_finding(line):
    """A finding as the baseline compares it: a long list's "cut: 195 more" counts
    its rows off screen, which every newly supported addon changes. "over: A / B" is the
    same overlap whichever of the two is said first (it isn't the same one every run)."""
    line = re.sub(r"(: over: )(.+?) / (.+)$", lambda m: m[1] + " / ".join(sorted([m[2], m[3]])), line)
    return re.sub(r"(: cut: )\d+( more)$", r"\1N\2", line)


def git_out(*args):
    return subprocess.run(["git"] + list(args), cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                          errors="replace", stdin=subprocess.DEVNULL).stdout


def made_pages(source, lines):
    """The page keys a file with several pages in it (Make["HUD:buffs"] = function ... end) changed at these line
    numbers touches: the page a line is in; with one outside them all, a helper they share, every page the file makes."""
    spans, start, key = [], None, None
    for n, line in enumerate(source.splitlines(), 1):
        m = re.match(r'Make\["([^"]+)"\]\s*=', line)
        if m:
            start, key = n, m[1]
            if not re.search(r"\bfunction\b", line):
                spans.append((n, n, key))
                start = None
        elif start and re.match(r"end\b", line):
            spans.append((start, n, key))
            start = None
    hit = set()
    for n in lines:
        inside = {k for a, b, k in spans if a <= n <= b}
        hit |= inside or {k for _, _, k in spans}
    return hit


def changed_lines(diff):
    """{file: its changed line numbers now} from a git diff -U0."""
    out, name = {}, None
    for line in diff.splitlines():
        if line.startswith("+++ "):
            name = line[6:] if line.startswith("+++ b/") else None
        m = re.match(r"@@ -\S+ \+(\d+)(?:,(\d+))? @@", line)
        if m and name:
            first, count = int(m[1]), int(m[2] or 1)
            out.setdefault(name, []).extend(range(first, first + max(count, 1)))
    return out


def changed_pages(client):
    """The settings pages the work since the last commit (HEAD to the tree, and new
    files) touches, as their keys, plus
    "welcome" for the welcome window. A page is touched when its key or label, quoted, is in a
    changed Lua line, its name is in a changed file's name, or the line is in the part of a file that
    makes it (made_pages). A change to the lab's
    own layout check or window (menu_dump, frames, PageShots) touches every page."""
    files = [f for f in git_out("diff", "HEAD", "--name-only", "--ignore-cr-at-eol").splitlines() if f.endswith(".lua")]
    new = [f for f in git_out("ls-files", "--others", "--exclude-standard").splitlines() if f.endswith(".lua")]
    names = files + new
    # (The addon's own files: not the tools, the dev tests or the logs.)
    own = lambda f: not re.match(r"(Tools|Dev|Logs|\.claude)[\\/]", f)
    text = git_out("diff", "HEAD", "-U0", "--ignore-cr-at-eol", "--", "*.lua", ":!Tools", ":!Dev", ":!Logs")
    for f in filter(own, new):
        try:
            text += open(os.path.join(ROOT, f), encoding="utf-8", errors="replace").read()
        except OSError:
            pass
    listing = os.path.join(OUT, "menu-list-%s.json" % client)
    run = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", "Tools/style-lab/menu_dump.lua", client,
                          listing.replace("\\", "/"), "list"], cwd=ROOT, capture_output=True, text=True,
                         encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
    if run.returncode != 0:
        sys.exit(run.stderr or "menu_dump.lua list failed")
    pages = json.loads(open(listing, encoding="utf-8", errors="replace").read())["pages"]
    everything = any(re.search(r"style-lab[\\/](menu_dump|frames)|PageShots", f) for f in names)
    squash = lambda w: re.sub(r"[^a-z0-9]", "", w.lower())
    stems = [squash(os.path.splitext(os.path.basename(f))[0]) for f in filter(own, names)]
    low = text.lower()
    made = set()
    for f, at in changed_lines(text).items():
        try:
            made |= made_pages(open(os.path.join(ROOT, f), encoding="utf-8", errors="replace").read(), at)
        except OSError:
            pass
    hit = []
    for page in pages:
        words = {w for w in (page["label"], page["key"], page["name"]) if len(w) >= 5 and w != "Cinematic"}
        if everything or page["key"] in made or any(('"%s"' % w).lower() in low or ("'%s'" % w).lower() in low for w in words) or any(
                (len(squash(w)) >= 4 and squash(w) in stem) or (len(stem) >= 6 and stem in squash(w))
                for w in words for stem in stems):
            hit.append(page)
    # (Their English keys: menu_dump.lua knows a page by its English too, in any language.)
    keys = list(dict.fromkeys(p["key"] for p in hit))
    if everything or re.search(r"welcome", low + " ".join(filter(own, names)).lower()):
        keys.append("welcome")
    return hit, keys


def menu(client, state, update, labels=None):
    """One Menu Lab: menu_dump.lua's pages drawn into out/<name>.html, its
    findings checked against menu-baseline-<name>.txt. Returns the new ones.
    labels (--menu-changed: page keys): the state is those pages only, checked against the
    full state's baseline for their lines, which this never writes."""
    name = menu_name(client, state)
    if labels:
        state += ",only=" + "|".join(k.lower() for k in labels)
        name += "-changed"
    dump = os.path.join(OUT, name + ".json")
    run = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", "Tools/style-lab/menu_dump.lua", client,
                          dump.replace("\\", "/"), state], cwd=ROOT, capture_output=True, text=True,
                         encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
    print("%s: %s" % (name, run.stdout.strip()))
    if run.returncode != 0:
        sys.exit(run.stderr or "menu_dump.lua failed")
    # (A finding's words are cut at 40 bytes in game too: a letter can come cut in two.)
    data = json.loads(open(dump, encoding="utf-8", errors="replace").read())
    data["built"] = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    shots = [s[v] for p in data["pages"] for s in p["states"] for v in ("window", "full")]
    data["assets"], data["missing"] = assets_of(shots)
    # (The Style Lab's drawing code, one copy: lab_template.html's, from its
    # fonts down to before its own page code.)
    lab = open(os.path.join(HERE, "lab_template.html"), encoding="utf-8").read()
    paint = lab.split("const DATA = /*DATA*/null;", 1)[1].split("\nconst state = ", 1)[0]
    template = open(os.path.join(HERE, "menu_template.html"), encoding="utf-8").read()
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = template.replace("/*PAINT*/", paint).replace("/*DATA*/null", blob)
    path = os.path.join(OUT, name + ".html")
    open(path, "w", encoding="utf-8").write(html)
    print("  %s, %.1f MB" % (path, len(html) / 1e6))

    lines = sorted({"%s%s: %s" % (p["label"], " > " + s["tabs"] if s.get("tabs") else "", f)
                    for p in data["pages"] for s in p["states"] for f in s["findings"]}
                   | {"%s: %s" % (p["label"], p["error"]) for p in data["pages"] if p.get("error")})
    base_path = os.path.join(HERE, "menu-baseline-%s.txt" % name[len("menu-lab-"):].removesuffix("-changed"))
    if labels:
        # (The page names in this language: the dump's own, the baseline's lines begin with them.)
        shown = [p["label"] for p in data["pages"]]
        mine = lambda line: any(line.startswith(l + ":") or line.startswith(l + " > ") for l in shown)
        base = {x for x in open(base_path, encoding="utf-8").read().splitlines() if mine(x)} \
            if os.path.isfile(base_path) else set()
        if not os.path.isfile(base_path):
            print("  (no baseline for %s yet: every finding counts as new)" % os.path.basename(base_path))
        had, have = {same_finding(l) for l in base}, {same_finding(l) for l in lines}
        new = [l for l in lines if same_finding(l) not in had]
        print("  %d findings: %d new" % (len(lines), len(new)))
        for line in new:
            print("  NEW " + line)
        return new
    if update or not os.path.isfile(base_path):
        open(base_path, "w", encoding="utf-8").write("".join(line + "\n" for line in lines))
        print("  baseline saved: %d findings in %s" % (len(lines), os.path.relpath(base_path, ROOT)))
        return []
    base = set(open(base_path, encoding="utf-8").read().splitlines())
    had, have = {same_finding(line) for line in base}, {same_finding(line) for line in lines}
    new = [line for line in lines if same_finding(line) not in had]
    gone = [line for line in base if line and same_finding(line) not in have]
    print("  %d findings: %d new, %d gone since the baseline" % (len(lines), len(new), len(gone)))
    for line in new:
        print("  NEW " + line)
    for line in sorted(gone)[:20]:
        print("  gone " + line)
    return new


# The Emote Vision lab reads the game's own art from the client's export
# (the card looks are made of it: LootFrame\\LootToast...), at build time into
# out/ only: out/ is not committed, and nothing of the game's is copied into
# the repo. The other labs use stand-ins, as the notes above say.
ART_EXPORT = r"C:\Program Files (x86)\World of Warcraft\_forever_\BlizzardInterfaceArt"


def game_art(path):
    """A game texture path (Interface\\LootFrame\\LootToast) read from the art
    export, or None (no export, a sheet Pillow can't open)."""
    if not isinstance(path, str) or not path.lower().startswith("interface\\"):
        return None
    base = os.path.join(ART_EXPORT, *path.split("\\"))
    for ext in (".blp", ".BLP", ".tga"):
        if os.path.isfile(base + ext):
            try:
                raw = open(base + ext, "rb").read()
                if raw[:4] == b"BLP2" and raw[8] == 3:  # (plain BGRA: Pillow can't)
                    wide, tall = int.from_bytes(raw[12:16], "little"), int.from_bytes(raw[16:20], "little")
                    at = int.from_bytes(raw[20:24], "little")
                    return Image.frombytes("RGBA", (wide, tall), raw[at:at + wide * tall * 4], "raw", "BGRA")
                return Image.open(base + ext).convert("RGBA")
            except Exception:
                return None
    return None


def emote_lab(client, update, only=None):
    """The Emote Vision lab: emote_dump.lua's cards (every look, six cases)
    into out/emote-lab.html, its findings checked against
    emote-baseline-<client>.txt. Returns the new findings."""
    dump = os.path.join(OUT, "emote.json")
    cmd = [sys.executable, "-I", "Tools/offline/run.py", "Tools/style-lab/emote_dump.lua", client, dump.replace("\\", "/")]
    if only:
        cmd.append(only)
    run = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                         stdin=subprocess.DEVNULL)
    print(run.stdout.strip())
    if run.returncode != 0:
        sys.exit(run.stderr or "emote_dump.lua failed")
    data = json.load(open(dump, encoding="utf-8"))
    names = set()
    for look in data["looks"]:
        for case in look["cases"]:
            for item in case["items"]:
                for key in ("file", "atlas", "mask", "edge"):
                    if isinstance(item.get(key), str):
                        names.add(item[key])
    # Edge candidates for the page's side-by-side sheet: (name, edge file, edgeSize, inset).
    data["candidates"] = [
        {"name": "Tooltip border (now)", "edge": "Interface\\Tooltips\\UI-Tooltip-Border", "size": 14, "inset": 4},
        {"name": "Dialog border", "edge": "Interface\\DialogFrame\\UI-DialogBox-Border", "size": 16, "inset": 5},
        {"name": "Dialog gold border", "edge": "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", "size": 16, "inset": 5},
        {"name": "Dialog gold, larger", "edge": "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", "size": 24, "inset": 7},
    ]
    for cand in data["candidates"]:
        names.add(cand["edge"])
    assets, missing, real = {}, [], 0
    for name in sorted(names):
        im = ours(name) or game_art(name)
        if im is not None and not ours(name):
            real += 1
        im = im or standin(name)
        if im is None:
            missing.append(name)
        else:
            assets[name] = png(im)
    data["assets"], data["missing"] = assets, missing
    data["built"] = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    # (A finding's line for the baseline: its numbers left out, so a pixel more
    # or less isn't a new one.)
    def line(look, case, text):
        return "%s / %s: %s" % (look["id"], case["id"], re.sub(r"\d+(\.\d+)?", "N", text))
    lines = sorted({line(l, c, f) for l in data["looks"] for c in l["cases"] for f in c["findings"]})
    base_path = os.path.join(HERE, "emote-baseline-%s.txt" % client)
    new = []
    if update or not os.path.isfile(base_path):
        if not only:
            open(base_path, "w", encoding="utf-8").write("".join(x + "\n" for x in lines))
            print("baseline saved: %d findings in %s" % (len(lines), os.path.relpath(base_path, ROOT)))
    else:
        base = set(open(base_path, encoding="utf-8").read().splitlines())
        new = [x for x in lines if x not in base]
        gone = sorted(x for x in base if x and x not in set(lines) and (not only or x.startswith(only)))
        print("%d finding lines: %d new, %d gone since the baseline" % (len(lines), len(new), len(gone)))
        for x in new:
            print("  NEW " + x)
        for x in gone[:40]:
            print("  gone " + x)
    data["newCount"] = len(new)
    data["real"] = real
    lab = open(os.path.join(HERE, "lab_template.html"), encoding="utf-8").read()
    paint = lab.split("const DATA = /*DATA*/null;", 1)[1].split("\nconst state = ", 1)[0]
    template = open(os.path.join(HERE, "emote_template.html"), encoding="utf-8").read()
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = template.replace("/*PAINT*/", paint).replace("/*DATA*/null", blob)
    path = os.path.join(OUT, "emote-lab.html")
    open(path, "w", encoding="utf-8").write(html)
    print("%s, %.1f MB, %d assets (%d from the game's export), left out: %s" % (
        path, len(html) / 1e6, len(assets), real, ", ".join(missing) or "none"))
    return new


# The Range Vision lab's stand-ins for the game's art its looks can pick
# (RangeLooks.lua's GAME_ART): the same shape and rough color, drawn here,
# never the game's picture. Each in a 128 px box, pointing as the art does
# (src L: the left one, pointing right; the beacon's arrow points down).
def range_art(name):
    low = name.lower()
    S = 128
    im = Image.new("RGBA", (S * 2, S * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    gold, white, red = (240, 196, 80, 255), (255, 255, 255, 255), (220, 60, 50, 255)

    def ring(width, color, gap=None, uneven=False):
        for i in range(0, 360, 3):
            if gap and gap[0] <= i < gap[1]:
                continue
            w = width * (1.8 if uneven and 30 <= i < 150 else 1)
            d.arc((24, 24, S * 2 - 24, S * 2 - 24), i, i + 4, fill=color, width=int(w))

    def chevron(color, pointing="right", box=(40, 40, 216, 216)):
        l, t, r, b = box
        mx, my = (l + r) / 2, (t + b) / 2
        pts = {"right": [(l, t), (r, my), (l, b), (l + (r - l) * 0.35, my)],
               "up": [(l, b), (mx, t), (r, b), (mx, b - (b - t) * 0.35)],
               "down": [(l, t), (mx, b), (r, t), (mx, t + (b - t) * 0.35)]}[pointing]
        d.polygon(pts, fill=color)

    if low == "gamepad-largecursor":
        chevron(gold)
    elif low == "gamepad-largecursor-white":
        chevron(white)
    elif low == "radial_wheel_select_pointer":
        d.polygon([(150, 100), (200, 128), (150, 156)], fill=gold)  # (a small sliver of its square: scale 2)
    elif low == "gamepad-targeting-overlay":
        ring(10, gold)
        for x0, y0, x1, y1 in ((128, 24, 128, 70), (128, 186, 128, 232), (24, 128, 70, 128), (186, 128, 232, 128)):
            d.line((x0, y0, x1, y1), fill=gold, width=12)
    elif low == "gamepad-mapquestlog-cursor-diamond-gold":
        d.polygon([(128, 20), (236, 128), (128, 236), (20, 128)], fill=gold)
        d.polygon([(128, 20), (128, 236), (20, 128)], fill=(255, 230, 150, 255))  # (its left lit: a squeeze shows)
    elif low == "adventures-target-indicator":
        chevron(gold, "down")
    elif low == "gamepad-targeting-hostile":
        ring(14, red)
    elif low in ("npe_arrowup", "navigation-tracked-arrow"):
        d.polygon([(128, 24), (220, 130), (160, 130), (160, 232), (96, 232), (96, 130), (36, 130)], fill=gold)
    elif low in ("ui-hud-actionbar-pageuparrow-up", "gamepad-targeting-up"):
        chevron(gold, "up")
    elif low == "charactercreate-ring-select":
        ring(8, gold)
    elif low == "powerswirlanimation-yellowring":
        ring(12, (255, 220, 90, 255), uneven=True)
    elif low == "spinner_ring":
        ring(14, (230, 230, 230, 255), gap=(300, 360))
    elif "ui-minimap-ping-expand" in low:
        ring(16, (255, 255, 200, 200))
    elif low.endswith("\\ping4"):
        return disc(S)
    elif "corner" in low:
        d.rectangle((16, 16, 240, 56), fill=gold)
        d.rectangle((16, 16, 56, 240), fill=gold)
    else:
        return None
    return im.resize((S, S), Image.LANCZOS)


def range_lab(client, update, only=None):
    """The Range Vision lab: range_dump.lua's looks over time into
    out/range-lab.html, its findings checked against range-baseline-<client>.txt."""
    dump = os.path.join(OUT, "range.json")
    cmd = [sys.executable, "-I", "Tools/offline/run.py", "Tools/style-lab/range_dump.lua", client, dump.replace("\\", "/")]
    if only:
        cmd.append(only)
    run = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                         stdin=subprocess.DEVNULL)
    print(run.stdout.strip())
    if run.returncode != 0:
        sys.exit(run.stderr or "range_dump.lua failed")
    data = json.load(open(dump, encoding="utf-8"))
    names = set()
    for look in data["looks"]:
        for scene in look["scenes"].values():
            for frame in scene["frames"]:
                for item in frame:
                    for key in ("file", "atlas", "mask"):
                        if isinstance(item.get(key), str):
                            names.add(item[key])
    assets, missing = {}, []
    for name in sorted(names):
        im = ours(name) or range_art(name) or standin(name)
        if im is None:
            missing.append(name)
        else:
            assets[name] = png(im)
    data["assets"] = assets
    data["built"] = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    # (A finding's line for the baseline: no times or numbers, so a small change
    # in timing doesn't count as new.)
    def line(look, scene, f):
        # (clickBeams[3].core#2 -> clickBeams#2: a second click's own part.)
        part = re.sub(r"\.\w+(?=#|$)", "", re.sub(r"\[\w+\]", "", f.get("tag") or "")).split(".")[0]
        return "%s %s: %s %s" % (look["id"], scene, f["kind"], part)
    lines = sorted({line(l, s, f) for l in data["looks"] for s, sc in l["scenes"].items() for f in sc["findings"]})
    data["total"] = sum(len(sc["findings"]) for l in data["looks"] for sc in l["scenes"].values())
    base_path = os.path.join(HERE, "range-baseline-%s.txt" % client)
    new = []
    if update or not os.path.isfile(base_path):
        if not only:
            open(base_path, "w", encoding="utf-8").write("".join(x + "\n" for x in lines))
            print("baseline saved: %d findings in %s" % (len(lines), os.path.relpath(base_path, ROOT)))
    else:
        base = set(open(base_path, encoding="utf-8").read().splitlines())
        new = [x for x in lines if x not in base]
        gone = sorted(x for x in base if x and x not in set(lines) and (not only or only in x))
        print("%d finding lines: %d new, %d gone since the baseline" % (len(lines), len(new), len(gone)))
        for x in new:
            print("  NEW " + x)
        for x in gone[:40]:
            print("  gone " + x)
    data["newCount"] = len(new)
    data["note"] = ("Drawn by the looks' own preview code (Visions/RangeLooks.lua, ns.RangeLookPreview: the live looks' "
                    "draws) on the offline stand-in, 60 frames a second, animation groups played (frames.lua). "
                    "The game's art is a drawn stand-in (build.py range_art): its shape and rough color, not its "
                    "padding or exact size (atlas sizes read 64 x 64 here), so overlaps of the game's art are near, not "
                    "exact. The camera's looks (Breathe, Lean) and Self highlight are the game's own drawing: not here. "
                    "Left out (no stand-in): %s." % (", ".join(missing) or "nothing"))
    template = open(os.path.join(HERE, "range_template.html"), encoding="utf-8").read()
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = template.replace("/*DATA*/null", blob)
    path = os.path.join(OUT, "range-lab.html")
    open(path, "w", encoding="utf-8").write(html)
    print("%s, %.1f MB, %d assets, left out: %s" % (path, len(html) / 1e6, len(assets), ", ".join(missing) or "none"))
    return new


def craft_lab(client, update, only=None):
    """The Craft Vision lab: craft_dump.lua's looks (the addon's own Stamp calls) into
    out/craft-lab.html with the game's own textures (read from the art export into out/
    only), its findings checked against craft-baseline-<client>.txt. Returns the new findings."""
    dump = os.path.join(OUT, "craft.json")
    cmd = [sys.executable, "-I", "Tools/offline/run.py", "Tools/style-lab/craft_dump.lua", client, dump.replace("\\", "/")]
    if only:
        cmd.append(only)
    run = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                         stdin=subprocess.DEVNULL)
    print(run.stdout.strip())
    if run.returncode != 0:
        sys.exit(run.stderr or "craft_dump.lua failed")
    data = json.load(open(dump, encoding="utf-8"))
    # the game's textures: one PNG per file; each piece's crop in pixels
    assets, dims, missing = {}, {}, []
    for t in data["textures"]:
        f = t["file"]
        if f in assets or f in missing:
            continue
        im = ours(f) or game_art(f)  # (ours first: Textures/Craft*.tga; else the game's, from the export)
        if im is None:
            missing.append(f)
        else:
            assets[f], dims[f] = png(im), im.size
    data["assets"] = assets
    # how far each texture is blown up: the crop's pixels against the largest size drawn
    tex = data["textures"]
    top = {c["id"]: {} for c in data["cases"]}      # case -> texture -> [largest ratio, largest size]
    used = {}                                        # texture -> looks
    for look in data["looks"]:
        for case, runc in look["runs"].items():
            for frame in runc["frames"]:
                for p in frame:
                    t = tex[p[0]]
                    if t["file"] not in dims or t.get("icon"):
                        continue
                    w0, h0 = dims[t["file"]]
                    cw, ch = max(1.0, (t["r"] - t["l"]) * w0), max(1.0, (t["b"] - t["t"]) * h0)
                    ratio = max(p[6] / cw, p[7] / ch)
                    cur = top[case].get(p[0])
                    if not cur or ratio > cur[0]:
                        top[case][p[0]] = [ratio, max(p[6], p[7])]
                    used.setdefault(p[0], set()).add(look["id"])
    def tname(i):
        t = tex[i]
        w0, h0 = dims.get(t["file"], (0, 0))
        base = t["file"].split("\\")[-1]
        crop = ""
        if (t["r"] - t["l"]) < 0.999 or (t["b"] - t["t"]) < 0.999:
            crop = " [%d,%d]" % (round(t["l"] * w0), round(t["t"] * h0))
        return base + crop
    rows = []
    for i, t in enumerate(tex):
        if t["file"] not in dims or t.get("icon"):
            continue
        w0, h0 = dims[t["file"]]
        cw, ch = round((t["r"] - t["l"]) * w0), round((t["b"] - t["t"]) * h0)
        w, p = top["world"].get(i), top["page"].get(i)
        rows.append({"name": tname(i), "native": "%d x %d" % (cw, ch), "world": "%d" % w[1] if w else "-",
                     "xw": round(w[0], 1) if w else 0, "page": "%d" % p[1] if p else "-",
                     "xp": round(p[0], 1) if p else 0, "looks": ", ".join(sorted(used.get(i, [])))})
    data["texTable"] = rows
    # findings: the dump's, and every piece of art drawn over 2 times its pixels in a case
    finds = []
    for look in data["looks"]:
        for f in look["findings"]:
            finds.append((look["id"], f["case"], f["kind"], "", f["detail"]))
        seen = set()
        for case, runc in look["runs"].items():
            for frame in runc["frames"]:
                for p in frame:
                    t = tex[p[0]]
                    if t["file"] not in dims or t.get("icon"):
                        continue
                    w0, h0 = dims[t["file"]]
                    cw, ch = max(1.0, (t["r"] - t["l"]) * w0), max(1.0, (t["b"] - t["t"]) * h0)
                    # (CraftGlow and CraftFog are smooth gradients: blowing them up costs nothing.)
                    if max(p[6] / cw, p[7] / ch) > 2 and (case, p[0]) not in seen and "CraftGlow" not in t["file"] and "CraftFog" not in t["file"]:
                        seen.add((case, p[0]))
                        finds.append((look["id"], case, "soft art", tname(p[0]),
                                      "drawn up to %.1fx its pixels" % top[case][p[0]][0]))
    # (The page's list: one line for each kind and part, its worst case and every look that has it.)
    groups = {}
    for a, b, c, d, e in finds:
        g = groups.setdefault((c, d), {"looks": set(), "worst": e, "cases": set()})
        g["looks"].add(a)
        g["cases"].add(b)
        if e > g["worst"] and e.startswith("drawn up to"):
            g["worst"] = e
    data["findingsText"] = [["%s %s:" % (c, d), "%s; %s (%s)" % (g["worst"], ", ".join(sorted(g["looks"])),
                                                              ", ".join(sorted(g["cases"])))]
                            for (c, d), g in sorted(groups.items())]
    lines = sorted({("%s %s: %s %s" % (a, b, c, d)).strip() for a, b, c, d, _ in finds})
    base_path = os.path.join(HERE, "craft-baseline-%s.txt" % client)
    new = []
    if update or not os.path.isfile(base_path):
        if not only:
            open(base_path, "w", encoding="utf-8").write("".join(x + "\n" for x in lines))
            print("baseline saved: %d findings in %s" % (len(lines), os.path.relpath(base_path, ROOT)))
    else:
        base = set(open(base_path, encoding="utf-8").read().splitlines())
        new = [x for x in lines if x not in base]
        gone = sorted(x for x in base if x and x not in set(lines) and (not only or only in x))
        print("%d finding lines: %d new, %d gone since the baseline" % (len(lines), len(new), len(gone)))
        for x in new:
            print("  NEW " + x)
        for x in gone[:40]:
            print("  gone " + x)
    data["built"] = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    data["note"] = ("Drawn by Dev/CraftVision.lua's own code (the same Stamp calls the game makes) on a recording canvas, "
                    "20 frames a second; textures are the game's own files from the art export (read into out/ only, "
                    "never into the repo), tinted and added as the game does. The world is a 1920 x 1080 screen with the "
                    "effect at its hands spot; a UI unit is counted as one pixel. Not here: the character, the scene, the "
                    "camera, the cast bar.%s" % ((" Missing textures: " + ", ".join(missing)) if missing else ""))
    template = open(os.path.join(HERE, "craft_template.html"), encoding="utf-8").read()
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = template.replace("/*DATA*/null", blob)
    path = os.path.join(OUT, "craft-lab.html")
    open(path, "w", encoding="utf-8").write(html)
    print("%s, %.1f MB, %d textures files" % (path, len(html) / 1e6, len(assets)))
    return new


def main():
    # (Page names in Russian or Chinese: the Windows console's code page can't print them.)
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    # (--range: the Range Vision lab, range_dump.lua. A second word: only the
    # looks whose id has it (beacon, click-ring). Exit 1 on a finding the
    # baseline doesn't have; --update saves this run's as the baseline.)
    if "--range" in sys.argv:
        os.makedirs(OUT, exist_ok=True)
        new = range_lab(args[0] if args else "forever", "--update" in sys.argv, args[1] if len(args) > 1 else None)
        if new:
            sys.exit("Range Vision lab: %d new findings (look at them; --update if they're meant)" % len(new))
        return
    # (--craft: the Craft Vision lab, craft_dump.lua. A second word: only the looks
    # whose id has it (cooking). Exit 1 on a finding the baseline doesn't have.)
    if "--craft" in sys.argv:
        os.makedirs(OUT, exist_ok=True)
        new = craft_lab(args[0] if args else "forever", "--update" in sys.argv, args[1] if len(args) > 1 else None)
        if new:
            sys.exit("Craft Vision lab: %d new findings (look at them; --update if they're meant)" % len(new))
        return
    # (--emote: the Emote Vision lab, emote_dump.lua. A second word: only the
    # looks whose id has it. Exit 1 on a finding the baseline doesn't have.)
    if "--emote" in sys.argv:
        os.makedirs(OUT, exist_ok=True)
        new = emote_lab(args[0] if args else "forever", "--update" in sys.argv, args[1] if len(args) > 1 else None)
        if new:
            sys.exit("Emote Vision lab: %d new findings (look at them; --update if they're meant)" % len(new))
        return
    # (--menu: the Menu Lab, every settings page and tab (menu_dump.lua). A
    # state after the client (lang=deDE,gamepad,cine,only=words); --menu-all
    # runs MENU_STATES. Exit 1 on a finding the baseline doesn't have;
    # --update saves this run's as the baseline.)
    if "--menu-changed" in sys.argv:
        # (the pages this work touched, in CHANGED_LANGS, or langs=a,b; seconds, not --menu-all's 90.)
        os.makedirs(OUT, exist_ok=True)
        client = args[0] if args and not args[0].startswith("langs=") else "forever"
        langs = next((a[6:].split(",") for a in sys.argv if a.startswith("langs=")), CHANGED_LANGS)
        hit, labels = changed_pages(client)
        if not labels:
            print("Menu Lab (changed): no settings page touched since the last commit")
            return
        print("Menu Lab (changed): %s" % ", ".join(labels))
        new = []
        for lang in langs:
            new += menu(client, "lang=" + lang, False, labels)
        if new:
            sys.exit("Menu Lab (changed): %d new findings (look at them; --menu-all --update if they're meant)" % len(new))
        return
    if "--menu" in sys.argv or "--menu-all" in sys.argv:
        os.makedirs(OUT, exist_ok=True)
        update = "--update" in sys.argv
        if "--menu-all" in sys.argv:
            runs = MENU_STATES
        else:
            runs = [(args[0] if args else "forever", args[1] if len(args) > 1 else "")]
        new = []
        for client, state in runs:
            new += menu(client, state, update)
        if new:
            sys.exit("Menu Lab: %d new findings (look at them; --update if they're meant)" % len(new))
        return
    # (--cdm: the Cooldown Manager grid's states, cdm_dump.lua, into cdm-lab.html.)
    cdm = "--cdm" in sys.argv
    client = args[0] if args else "retail"
    os.makedirs(OUT, exist_ok=True)
    dump = os.path.join(OUT, "cdm.json" if cdm else "dump.json")
    script = "Tools/style-lab/cdm_dump.lua" if cdm else "Tools/style-lab/dump.lua"
    # (--game-parts: frames from a game template get its real parts, from the game's code export:
    # Tools/engine/templates.py, Tools/offline/templateparts.lua.)
    extra = ["parts"] if "--game-parts" in sys.argv and not cdm else []
    # (--only=hearth,rune: those style themes alone, into style-lab-only.html; the whole page stays as it was.)
    only = next((a[7:] for a in sys.argv if a.startswith("--only=")), None) if not cdm else None
    if only:
        dump = os.path.join(OUT, "dump-only.json")
        extra = (extra or ["-"]) + [only]
    run = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", script, client,
                          dump.replace("\\", "/")] + extra, cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                         stdin=subprocess.DEVNULL)
    print(run.stdout.strip())
    if run.returncode != 0:
        sys.exit(run.stderr or "dump.lua failed")
    data = json.load(open(dump, encoding="utf-8"))

    assets, missing = {}, {}
    for shots in data["shots"].values():
        for shot in shots.values():
            if not shot:
                continue
            for item in shot["items"]:
                for key in ("file", "atlas", "mask", "bg", "edge"):
                    name = item.get(key)
                    if not name or name in assets or name in missing:
                        continue
                    # (The housing art Hearthside is drawn with, Style/ThemeGameArt.lua: from the art export.)
                    housing = name.lower().startswith("interface\\housing\\")
                    im = game_art(name) if housing else ours(name) or standin(name)
                    if im is None:
                        missing[name] = True
                    else:
                        assets[name] = png(im)
    data["assets"] = assets
    data["missing"] = sorted(missing)
    print("%d assets, %d left out: %s" % (len(assets), len(missing), ", ".join(sorted(missing))[:300]))

    template = open(os.path.join(HERE, "lab_template.html"), encoding="utf-8").read()
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = template.replace("/*DATA*/null", blob)
    path = os.path.join(OUT, "cdm-lab.html" if cdm else "style-lab-only.html" if only else "style-lab.html")
    open(path, "w", encoding="utf-8").write(html)
    print("%s, %.1f MB" % (path, len(html) / 1e6))


if __name__ == "__main__":
    main()
