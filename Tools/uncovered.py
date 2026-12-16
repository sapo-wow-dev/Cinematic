"""The game's on-screen frames that no Cinematic row names, from the game's
own UI code as exported (<client>/BlizzardInterfaceCode: the console's
`exportInterfaceFiles code`). The offline half of /cine debug uncovered
(Dev/Uncovered.lua), which only sees what's on screen when it's run: this
lists what you'd have to be in the right place to see. From the repo root:

    python -I Tools/uncovered.py             check against the saved list
    python -I Tools/uncovered.py --update    save what's uncovered now
    python -I Tools/uncovered.py --all       print every one, not only changes
    python -I Tools/uncovered.py --selftest  its own checks

What counts:
1. Frames the game puts on UIParent by name (XML parent="UIParent", Lua
   CreateFrame(kind, "Name", UIParent)), less windows (UIPanelWindows,
   UISpecialFrames, a UIPanelLayout, a window template, hidden + toplevel,
   dialog and tooltip strata) and the ones our code names (Tools/addon-kit/
   touchpoints.py reads our files the same way: comments and player text out).
2. Gamepad prompts (GamepadSharedUtility.CreatePromptedBindingFooter) hung
   on a frame that isn't a window, by name or through SetParentFrame(x)
   with x a local set a few lines above. These ride on a frame we may only
   fade the inside of: the LB prompt on CompactPartyFrame (2026-12-14) was
   one, so each is listed even when we name its frame, to look at once.

Saved in Tools/uncovered-<client>.txt (generated: --update). A frame left
alone on purpose goes in Tools/uncovered-ok.txt (hand kept: name, then why)
and leaves the list. FAIL: a frame or prompt not in the saved list (a game
patch added it, or we stopped naming it). One the list has that's now named
by our code or gone is a note: --update. No export: SKIP, exit 0.
"""
import importlib.util
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WOW = os.environ.get("CINE_WOW", r"C:\Program Files (x86)\World of Warcraft")
CLIENTS = {"forever": "_forever_", "retail": "_retail_"}
# Each client's game type, the words its .toc lines may name for it (the type
# and its family), and its [Game] folder. The export holds every game type's
# files (Classic, Mists, Plunderstorm...): only those a client loads count,
# 2026-12-16 (half the first list never loaded on Forever). Forever is
# "camelot" in the "mainline" family: its game runs Mainline's ContainerFrame
# (the bags' BackpackTokenFrame, seen in game, run q9b1e).
GAME_TYPES = {
    "forever": ("Camelot", {"camelot", "mainline"}),
    "retail": ("Standard", {"standard", "mainline"}),
}
FAMILY_FOLDER = "Mainline"
TOC_TAG = re.compile(r"\[(AllowLoadGameType|ExcludeLoadGameType)\s+([^\]]*)\]")
TOC_ANY_TAG = re.compile(r"\s*\[(?:Allow|Exclude)\w*\s[^\]]*\]")
TOC_HEADER = re.compile(r"^##\s*(AllowLoadGameType|ExcludeLoadGameType)\s*:\s*(.+)$")
XML_FILE = re.compile(r'<(?:Include|Script)\s+file="([^"]+)"', re.I)
OK_FILE = os.path.join(ROOT, "Tools", "uncovered-ok.txt")
FORMAT = 1

WINDOW_TEMPLATES = re.compile(r"PortraitFrameTemplate|ButtonFrameTemplate|BasicFrameTemplate|DefaultPanelTemplate|"
                              r"DialogTemplate|TooltipTemplate|PortraitFrameFlatTemplate|InsetFrameTemplate")
WINDOW_STRATA = {"DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP"}
XML_TAG = re.compile(r"<(\w+)\b([^>]*?)(/?)>")
ATTR = re.compile(r'(\w+)="([^"]*)"')
LUA_UIPARENT = re.compile(r'CreateFrame\(\s*"(\w+)"\s*,\s*"([A-Za-z_]\w+)"\s*,\s*UIParent\b')
LUA_WINDOW = re.compile(r'UIPanelWindows\[\s*"(\w+)"\s*\]|RegisterUIPanel\(\s*(\w+)|'
                        r'insert\(\s*UISpecialFrames\s*,\s*"(\w+)"')
FOOTER = re.compile(r'CreatePromptedBindingFooter\(\s*([^,()]+?)\s*(?:,\s*"?([^")]*)"?)?\s*\)')
SET_PARENT = re.compile(r"(\w+)\s*:\s*SetParentFrame\(\s*([\w.]+)\s*\)")
NAME = re.compile(r"\b([A-Z][A-Za-z0-9_]{3,})\b")
NOT_HUD = {"UIParent", "WorldFrame", "GlueParent", "GameTooltip", "CreateFrame", "FRAME"}


def touchpoints():
    path = os.path.join(ROOT, "Tools", "addon-kit", "touchpoints.py")
    spec = importlib.util.spec_from_file_location("touchpoints", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def game_files(base):
    for dirpath, _, files in os.walk(base):
        for name in sorted(files):
            low = name.lower()
            if low.endswith(".xml") or low.endswith(".lua"):
                yield os.path.join(dirpath, name)


def scan_xml(text, rel, frames):
    """Top-level named frames on UIParent: name -> (file, why a window or None)."""
    for m in XML_TAG.finditer(text):
        attrs = dict(ATTR.findall(m.group(2)))
        if attrs.get("parent") != "UIParent" or attrs.get("virtual") == "true" or "name" not in attrs:
            continue
        name = attrs["name"]
        if "$" in name:
            continue
        window = None
        inherits = attrs.get("inherits", "")
        if WINDOW_TEMPLATES.search(inherits):
            window = "window template " + WINDOW_TEMPLATES.search(inherits).group(0)
        elif attrs.get("frameStrata") in WINDOW_STRATA:
            window = attrs["frameStrata"] + " strata"
        elif attrs.get("hidden") == "true" and attrs.get("toplevel") == "true":
            window = "hidden + toplevel"
        elif m.group(3) != "/":
            # (Its own block: an attribute naming a panel layout makes it a window.)
            close = text.find("</%s>" % m.group(1), m.end())
            block = text[m.end():close if close > 0 else m.end() + 4000]
            if "UIPanelLayout-" in block[:6000]:
                window = "UIPanelLayout"
        frames.setdefault(name, (rel, window))


def resolve(lines, index, var):
    """A local set a few lines above (local raidFrame = a and B or C): the expression."""
    for back in range(index, max(-1, index - 15), -1):
        m = re.search(r"\blocal\s+%s\s*=\s*(.+)$" % re.escape(var), lines[back])
        if m:
            return m.group(1).strip()
    return None


def scan_lua(text, rel, frames, windows, prompts):
    for kind, name in LUA_UIPARENT.findall(text):
        frames.setdefault(name, (rel, "tooltip" if kind == "GameTooltip" else None))
    for a, b, c in LUA_WINDOW.findall(text):
        windows.add(a or b or c)
    if "CreatePromptedBindingFooter" not in text:
        return
    lines = text.split("\n")
    footers = {}  # field -> prompt
    for i, line in enumerate(lines):
        if "function GamepadSharedUtility.CreatePromptedBindingFooter" in line:
            continue
        m = FOOTER.search(line)
        if m:
            field = re.search(r"([\w.]+)\s*=\s*GamepadSharedUtility\.CreatePromptedBindingFooter", line)
            prompt = {"file": rel, "line": i + 1, "label": (m.group(2) or "").strip() or "(no name)",
                      "on": [m.group(1).strip()], "moves": []}
            prompts.append(prompt)
            if field:
                footers[field.group(1).split(".")[-1]] = prompt
    # (Moves anywhere in the file: RaidTargetDPAD.lua moves its footer above
    # the function that makes it.)
    for i, line in enumerate(lines):
        for target, arg in SET_PARENT.findall(line):
            prompt = footers.get(target.split(".")[-1])
            if prompt is None:
                continue
            expr = resolve(lines, i, arg) if "." not in arg else arg
            prompt["moves"].append("%s (:%d)" % (expr or arg, i + 1))
            prompt["on"].append(expr or arg)


def kind_ok(kind, words, kinds):
    """A toc tag's verdict: AllowLoadGameType needs one of ours, Exclude none."""
    named = {w.strip().lower() for w in words.split(",") if w.strip()}
    hit = bool(named & kinds)
    return hit if kind == "AllowLoadGameType" else not hit


def loaded_files(base, client):
    """The files a client loads: each addon's .toc lines its game type passes
    ([Family] and [Game] folders filled in), and what their XML includes.
    Paths relative to base, lower case, with /."""
    game_folder, kinds = GAME_TYPES[client]
    loaded = set()

    def follow(rel):
        key = rel.lower()
        if key in loaded:
            return
        loaded.add(key)
        if not key.endswith(".xml"):
            return
        path = os.path.join(base, rel)
        if not os.path.exists(path):
            return
        here = os.path.dirname(rel)
        for inc in XML_FILE.findall(read(path)):
            follow(os.path.normpath(os.path.join(here, inc.replace("\\", "/"))).replace("\\", "/"))

    for addon in sorted(os.listdir(base)):
        folder = os.path.join(base, addon)
        if not os.path.isdir(folder):
            continue
        for toc in sorted(f for f in os.listdir(folder) if f.lower().endswith(".toc")):
            lines = read(os.path.join(folder, toc)).splitlines()
            header_ok = True
            for line in lines:
                m = TOC_HEADER.match(line.strip())
                if m and not kind_ok(m.group(1), m.group(2), kinds):
                    header_ok = False
            if not header_ok:
                continue
            for line in lines:
                line = line.strip()
                if not line or line.startswith("#"):
                    continue
                if not all(kind_ok(k, w, kinds) for k, w in TOC_TAG.findall(line)):
                    continue
                file = TOC_ANY_TAG.sub("", line).strip()
                file = file.replace("[Family]", FAMILY_FOLDER).replace("[Game]", game_folder).replace("\\", "/")
                if file:
                    follow(addon + "/" + file)
    return loaded


def collect(base, client=None):
    frames, windows, prompts = {}, set(), []
    loads = loaded_files(base, client) if client else None
    for path in game_files(base):
        rel = os.path.relpath(path, base).replace("\\", "/")
        if loads is not None and rel.lower() not in loads:
            continue  # (another game type's file: never loads on this client)
        text = read(path)
        if path.lower().endswith(".xml"):
            scan_xml(text, rel, frames)
        else:
            scan_lua(text, rel, frames, windows, prompts)
    return frames, windows, prompts


def load_ok():
    ok = {}
    if os.path.exists(OK_FILE):
        for line in read(OK_FILE).splitlines():
            line = line.strip()
            if line and not line.startswith("#"):
                name, _, why = line.partition(" ")
                ok[name] = why.strip()
    return ok


def entries(frames, windows, prompts, ours, ok):
    """The list: key -> line. Frames: 'frame Name'; prompts: 'prompt Label'."""
    out, skipped = {}, {"window": 0, "ours": 0, "ok": 0}
    hud = set()
    # (Not a HUD frame a prompt can ride on: the screen itself, tooltips, windows, words that aren't frames.)
    not_hud = set(NOT_HUD) | set(windows)
    for name, (rel, window) in sorted(frames.items()):
        if window or name in windows:
            skipped["window"] += 1
            not_hud.add(name)
            continue
        hud.add(name)
        if name in ok:
            skipped["ok"] += 1
        elif name in ours or tp.family(name) in ours:
            skipped["ours"] += 1
        else:
            out["frame " + name] = "%s" % rel
    for prompt in prompts:
        names = {n for expr in prompt["on"] for n in NAME.findall(expr)}
        on = sorted(n for n in names if (n in hud or n in ours) and n not in not_hud)
        if not on:
            continue  # (on a window, self or a frame we can't tell: the windows' own prompts)
        key = "prompt %s on %s" % (prompt["label"], "/".join(on))
        if key in ok or prompt["label"] in ok:
            skipped["ok"] += 1
            continue
        out[key] = "%s:%d%s" % (prompt["file"], prompt["line"],
                                ", moved by SetParentFrame(" + "; ".join(prompt["moves"]) + ")" if prompt["moves"] else "")
    return out, skipped


def saved_path(client):
    return os.path.join(ROOT, "Tools", "uncovered-%s.txt" % client)


def load_saved(client):
    path = saved_path(client)
    if not os.path.exists(path):
        return None
    keys = {}
    for line in read(path).splitlines():
        if line and not line.startswith("#"):
            key, _, where = line.partition("\t")
            keys[key] = where
    return keys


def save(client, out):
    with open(saved_path(client), "w", encoding="utf-8", newline="\n") as f:
        f.write("# Generated by Tools/uncovered.py --update: the game's on-screen frames no row names, and its gamepad\n")
        f.write("# prompts hung on HUD frames. Never edit by hand; a frame left alone on purpose: Tools/uncovered-ok.txt.\n")
        f.write("# format %d\n" % FORMAT)
        for key in sorted(out):
            f.write("%s\t%s\n" % (key, out[key]))


tp = None


def run(update, show_all):
    global tp
    tp = touchpoints()
    ours = tp.code_names()
    ok = load_ok()
    bad, ran = 0, 0
    for client, folder in CLIENTS.items():
        base = os.path.join(WOW, folder, "BlizzardInterfaceCode", "Interface", "AddOns")
        if not os.path.isdir(base):
            print("uncovered %s: SKIP, no BlizzardInterfaceCode export (in game: exportInterfaceFiles code)" % client)
            continue
        ran += 1
        frames, windows, prompts = collect(base, client)
        out, skipped = entries(frames, windows, prompts, ours, ok)
        print("uncovered %s: %d on UIParent by name (%d windows, %d named by our code, %d left alone on purpose), "
              "%d gamepad prompts; %d uncovered" % (client, len(frames), skipped["window"], skipped["ours"],
                                                    skipped["ok"], len(prompts), len(out)))
        if update:
            save(client, out)
            print("  saved %s" % os.path.relpath(saved_path(client), ROOT))
            continue
        saved = load_saved(client)
        if saved is None:
            print("  FAIL no saved list: run with --update")
            bad += 1
            continue
        for key in sorted(out):
            if key not in saved:
                bad += 1
                print("  FAIL new: %s (%s)" % (key, out[key]))
            elif show_all:
                print("  %s (%s)" % (key, out[key]))
        for key in sorted(saved):
            if key not in out:
                print("  note: no longer uncovered (named by our code, left alone or gone): %s; --update" % key)
    if not ran:
        return 0
    return 1 if bad else 0


def selftest():
    global tp
    tp = touchpoints()
    fails = 0

    def check(name, cond, detail=""):
        nonlocal fails
        if not cond:
            fails += 1
        print(("PASS " if cond else "FAIL ") + name + ((" (%s)" % (detail,)) if detail else ""))

    frames, windows, prompts = {}, set(), []
    scan_xml('<Frame name="HudThing" parent="UIParent"><Layers/></Frame>'
             '<Frame name="BigWindow" parent="UIParent" inherits="PortraitFrameTemplate"/>'
             '<Frame name="Hidden" parent="UIParent" hidden="true" toplevel="true"/>'
             '<Frame name="Panel" parent="UIParent"><Attributes><Attribute name="UIPanelLayout-defined"/></Attributes></Frame>'
             '<Frame name="Virtual" parent="UIParent" virtual="true"/>'
             '<Frame name="NamedByUs" parent="UIParent"/>', "x.xml", frames)
    check("a HUD frame on UIParent kept", frames.get("HudThing") == ("x.xml", None), frames.get("HudThing"))
    check("a window template marked", frames["BigWindow"][1] is not None)
    check("hidden + toplevel marked", frames["Hidden"][1] is not None)
    check("a panel layout marked", frames["Panel"][1] == "UIPanelLayout", frames["Panel"])
    check("a virtual one left out", "Virtual" not in frames)
    scan_lua('Foo = CreateFrame("Frame", "LuaHud", UIParent)\nUIPanelWindows["LuaWin"] = {}\n'
             'Win2 = CreateFrame("Frame", "LuaWin", UIParent)\n', "y.lua", frames, windows, prompts)
    check("a Lua frame on UIParent kept", "LuaHud" in frames)
    check("a UIPanelWindows entry read", "LuaWin" in windows)
    # The LB prompt's shape (Blizzard_GamepadTargeting/RaidPartyTargeting/RaidTargetDPAD.lua).
    scan_lua("function M:UpdateVisibility()\n\tlocal inRaid = IsInRaid();\n"
             "\tlocal raidFrame = inRaid and CompactRaidFrameContainer or CompactPartyFrame;\n"
             "\tself.raidTargetingFooter:SetParentFrame(raidFrame);\nend\n"
             "function M:SetupFooter()\n"
             "\tself.raidTargetingFooter = GamepadSharedUtility.CreatePromptedBindingFooter(self, \"RaidTargetingFooter\");\n"
             "end\n"
             "\tself.footer = GamepadSharedUtility.CreatePromptedBindingFooter(self, \"WindowFooter\");\n",
             "z.lua", frames, windows, prompts)
    frames["CompactPartyFrame"] = ("p.xml", None)
    lb = [p for p in prompts if p["label"] == "RaidTargetingFooter"]
    check("a prompt read", len(lb) == 1, len(lb))
    out, _ = entries(frames, windows, prompts, {"NamedByUs", "CompactPartyFrame", "CompactRaidFrameContainer"}, {})
    keys = sorted(out)
    # (SetParentFrame before the footer is made, in the file: the move is read
    # only once the footer's field is known, so this one reads the footer only.)
    check("a HUD frame not named by us listed", "frame HudThing" in out and "frame LuaHud" in out, keys)
    check("windows, virtual and ours not", not any(k in out for k in ("frame BigWindow", "frame Hidden", "frame Panel",
                                                                     "frame NamedByUs", "frame LuaWin")), keys)
    check("a prompt on a window's self not listed", not any("WindowFooter" in k for k in keys), keys)
    prompts2 = []
    scan_lua("function M:SetupFooter()\n"
             "\tself.raidTargetingFooter = GamepadSharedUtility.CreatePromptedBindingFooter(self, \"RaidTargetingFooter\");\n"
             "end\nfunction M:UpdateVisibility()\n"
             "\tlocal raidFrame = inRaid and CompactRaidFrameContainer or CompactPartyFrame;\n"
             "\tself.raidTargetingFooter:SetParentFrame(raidFrame);\nend\n", "z2.lua", {}, set(), prompts2)
    out2, _ = entries(frames, windows, prompts2, {"CompactPartyFrame", "CompactRaidFrameContainer"}, {})
    check("the LB prompt listed on the party box, though we name the box",
          "prompt RaidTargetingFooter on CompactPartyFrame/CompactRaidFrameContainer" in out2, sorted(out2))
    out3, skipped = entries(frames, windows, prompts2, {"CompactPartyFrame"}, {"RaidTargetingFooter": "why"})
    check("left alone on purpose: out of the list", not any(k.startswith("prompt") for k in out3)
          and skipped["ok"] == 1, sorted(out3))
    # The real export, when there is one: the LB prompt must be in it.
    base = os.path.join(WOW, CLIENTS["forever"], "BlizzardInterfaceCode", "Interface", "AddOns")
    if os.path.isdir(base):
        frames, windows, prompts = collect(base, "forever")
        out, _ = entries(frames, windows, prompts, tp.code_names(), {})
        hit = [k for k in out if k.startswith("prompt RaidTargetingFooter on ")]
        check("Forever's export: the LB prompt listed", len(hit) == 1, hit)
        # What Forever loads (the .toc lines and their XML includes), 2026-12-16.
        loads = loaded_files(base, "forever")
        for rel, want, why in (
                ("Blizzard_GamepadTargeting/RaidPartyTargeting/RaidTargetDPAD.lua", True, "camelot only: loads"),
                ("Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua", True, "[Family] mainline: loads"),
                ("Blizzard_UIPanels_Game/Camelot/ContainerFrame.lua", True, "[Game] camelot: loads"),
                ("Blizzard_EncounterWarnings/EncounterWarnings.xml", False, "standard only: not"),
                ("Blizzard_ItemBeltFrame/ItemBeltFrame.xml", False, "plunderstorm only: not"),
                ("Blizzard_FrameXML/Mists/WorldStateFrame.xml", False, "a Mists line: not"),
                ("Blizzard_BattlefieldMap/Classic/Blizzard_BattlefieldMap.xml", False, "another family's folder: not"),
                ("Blizzard_GarrisonUI/Mainline/Blizzard_GarrisonShipyardUI.xml", False, "excludes camelot: not")):
            check("Forever's loads: %s (%s)" % (rel, why), (rel.lower() in loads) == want)
        check("Forever: a frame only another game type has is left out", "frame CriticalEncounterWarnings" not in out
              and "frame ItemBeltFrame" not in out)
    else:
        print("SKIP Forever's export: none on this PC")
    print("uncovered selftest: %s" % ("all PASS" if not fails else "%d FAIL" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--selftest" in args:
        sys.exit(selftest())
    sys.exit(run("--update" in args, "--all" in args))
