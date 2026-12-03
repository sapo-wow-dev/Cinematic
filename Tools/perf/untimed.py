"""Every place Cinematic's code is run by the game that no profiler timer covers.

The profiler (Profiler.lua) times only code wrapped with ns.Profiled (and
update loops set by ns.SetOnUpdate / ns.FeatureLoop, which wrap themselves as
"loop File.lua:line"). Anything else the game runs for us (an event handler,
a hook, a timer's callback, a script) lands in the analyzer's "(not timed)":
the game's own figure for the addon minus our timed sections.

This lists each such entry point with file:line, what runs it (the events a
frame registers, the hooked function, the script), whether it is timed, and a
guess at how often it runs:
  hot   - can run many times a second in play (unit/combat/aura/power events,
          hooks on SetAlpha/SetPoint/Show..., OnUpdate scripts, tickers)
  some  - runs on play events now and then (target change, zone, quest log)
  cold  - settings UI, clicks, login, slash commands: not in a recording

    python -I Tools/perf/untimed.py               # untimed hot + some sites
    python -I Tools/perf/untimed.py --all         # every site, timed or not
    python -I Tools/perf/untimed.py --save        # writes Tools/perf/untimed.md
    python -I Tools/perf/untimed.py --check       # fails on a new untimed hot
                                                  # site not in untimed-known.txt
    python -I Tools/perf/untimed.py --known       # rewrites untimed-known.txt

The scan is by line, not a Lua parser: it reads the line a handler is set on
(and, for an event frame, the RegisterEvent lines naming the same frame). A
handler that is a plain call to a timed function counts as timed through it.
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SKIP_DIRS = {"Tools", "Libs", "Locales", "Release", "docs", ".git", ".claude", "Media", "Fonts", "Textures"}
KNOWN = os.path.join(ROOT, "Tools", "perf", "untimed-known.txt")
REPORT = os.path.join(ROOT, "Tools", "perf", "untimed.md")

# Files whose handlers are the settings UI, slash commands or tests: player-driven.
COLD_FILES = re.compile(r"^(Options|GameSettingsPage|ProfilerPage|WhatsNew|Changelog\w*|Slash\w*|SelfTest|"
                        r"LazyPageDefaults|Welcome|MinimapButton|Migrations)\.lua$|^(Style/Studio|UI/Rule|"
                        r"Profiles/|Dev/|UI/GridRows|UI/Keyboard|UI/SettingsSearch|QoL/KeyboardMap)|Page\w*\.lua$|Pages\.lua$")

HOT_EVENTS = re.compile(r"^(UNIT_(AURA|POWER\w*|HEALTH\w*|MAXHEALTH|MAXPOWER|SPELLCAST\w*|TARGET|COMBAT|FLAGS|"
                        r"THREAT\w*|ABSORB\w*|HEAL\w*|DISPLAYPOWER|MODEL_CHANGED|PORTRAIT_UPDATE|NAME_UPDATE|"
                        r"FACTION|CLASSIFICATION_CHANGED|LEVEL|RANGED_ATTACK_POWER|ATTACK\w*|STATS|RESISTANCES|"
                        r"INVENTORY_CHANGED|PET|ENTERED_VEHICLE|EXITED_VEHICLE|SPELL_HASTE|DAMAGE)|"
                        r"COMBAT_LOG_EVENT\w*|COMBAT_TEXT_UPDATE|SPELL_UPDATE_\w+|ACTIONBAR_UPDATE_\w+|"
                        r"ACTIONBAR_SLOT_CHANGED|NAME_PLATE_\w+|FORBIDDEN_NAME_PLATE_\w+|UPDATE_MOUSEOVER_UNIT|"
                        r"CURSOR_CHANGED|CURSOR_UPDATE|MODIFIER_STATE_CHANGED|PLAYER_STARTED_\w+|PLAYER_STOPPED_\w+|"
                        r"GLOBAL_MOUSE_\w+|BAG_UPDATE\w*|CHAT_MSG_\w+|PLAYER_TARGET_CHANGED|PLAYER_SOFT_\w+|"
                        r"PLAYER_FOCUS_CHANGED|PLAYER_REGEN_\w+|CVAR_UPDATE|UPDATE_SHAPESHIFT_\w+|"
                        r"CURRENT_SPELL_CAST_CHANGED|START_AUTOREPEAT_SPELL|STOP_AUTOREPEAT_SPELL|"
                        r"PLAYER_TOTEM_UPDATE|RUNE_POWER_UPDATE|LOSS_OF_CONTROL_\w+|QUEST_LOG_UPDATE|"
                        r"QUEST_WATCH_\w+|UNIT_QUEST_LOG_CHANGED|PLAYER_XP_UPDATE|UPDATE_EXHAUSTION|"
                        r"PLAYER_MOUNT_DISPLAY_CHANGED|PLAYER_IS_GLIDING_CHANGED|ITEM_LOCK\w*|"
                        r"UPDATE_INVENTORY_\w+|PET_BAR_UPDATE\w*|MIRROR_TIMER_\w+|GROUP_ROSTER_UPDATE|"
                        r"RAID_TARGET_UPDATE|PLAYER_FLAGS_CHANGED|CRITERIA_UPDATE|ENCOUNTER_\w+|"
                        r"TOOLTIP_DATA_UPDATE|SOFT_\w+|PLAYER_EQUIPMENT_CHANGED|UI_ERROR_MESSAGE|"
                        r"PLAYER_DAMAGE_DONE_MODS|PLAYER_ENTER_COMBAT|PLAYER_LEAVE_COMBAT)$")
COLD_EVENTS = re.compile(r"^(ADDON_LOADED|PLAYER_LOGIN|PLAYER_LOGOUT|VARIABLES_LOADED|PLAYER_ENTERING_WORLD|"
                         r"LOADING_SCREEN_\w+|EDIT_MODE_\w+|DISPLAY_SIZE_CHANGED|UI_SCALE_CHANGED|"
                         r"PLAYER_LEAVING_WORLD|SPELLS_CHANGED|LEARNED_SPELL\w*|TRAIT_\w+|"
                         r"PLAYER_TALENT_UPDATE|ACTIVE_TALENT_GROUP_CHANGED|PLAYER_SPECIALIZATION_CHANGED|"
                         r"CHARACTER_POINTS_CHANGED|SETTINGS_LOADED|PLAYER_LEVEL_UP|ZONE_CHANGED\w*|"
                         r"UPDATE_BINDINGS|PLAYER_CONTROL_\w+|CINEMATIC_\w+|PLAY_MOVIE|STOP_MOVIE|"
                         r"TAXIMAP_\w+|GOSSIP_\w+|QUEST_(DETAIL|PROGRESS|COMPLETE|GREETING|FINISHED|ACCEPTED|"
                         r"TURNED_IN|REMOVED)|MERCHANT_\w+|BANKFRAME_\w+|MAIL_\w+|AUCTION_\w+|TRADE_\w+|"
                         r"PLAYER_DEAD|PLAYER_ALIVE|PLAYER_UNGHOST|PLAYER_CAMPING|PLAYER_QUITING|"
                         r"LOGOUT_CANCEL|GAMEPAD_\w+|NEW_WMO_CHUNK|UPDATE_INSTANCE_INFO|ADDONS_UNLOADING|"
                         r"FIRST_FRAME_RENDERED|SPELLS_\w+|UPDATE_MACROS|PLAYER_MONEY|FRIENDLIST_UPDATE|"
                         r"CHANNEL_\w+|UPDATE_FACTION|HEARTHSTONE_\w+|BARBER_\w+|PLAYER_INTERACTION_\w+|"
                         r"UNIT_ENTERED_VEHICLE|UNIT_EXITED_VEHICLE|VEHICLE_\w+|UPDATE_VEHICLE_ACTIONBAR|"
                         r"UPDATE_BONUS_ACTIONBAR|UPDATE_OVERRIDE_ACTIONBAR|PLAYER_UPDATE_RESTING|"
                         r"UPDATE_UI_WIDGET|SOUNDKIT_\w+|SCREENSHOT_\w+|LFG_\w+|PARTY_\w+|READY_CHECK\w*|"
                         r"PLAYER_ROLES_ASSIGNED|PLAYER_CHOICE_\w+|ITEM_TEXT_\w+|PET_STABLE_\w+)$")

HOT_HOOKS = re.compile(r"^(SetAlpha|SetAlphaFromBoolean|SetPoint|ClearAllPoints|SetAllPoints|Show|Hide|SetShown|"
                       r"SetText|SetFormattedText|SetValue|SetMinMaxValues|SetStatusBarColor|SetVertexColor|"
                       r"SetTexture|SetAtlas|SetWidth|SetHeight|SetSize|SetScale|SetDesaturated|SetTextColor|"
                       r"SetFrameLevel|SetParent|SetCooldown\w*|Clear|SetTimerDuration|RefreshData|Layout|"
                       r"Update\w*|Refresh\w*|CompactUnitFrame_\w+|\w*Nameplate\w*|\w*NamePlate\w*|"
                       r"UnitFrame\w+|TextStatusBar_\w+|PlayerFrame_\w+|TargetFrame_\w+|ActionButton_\w+|"
                       r"\w*Aura\w*|\w*Buff\w*|\w*Health\w*|\w*Power\w*|\w*Mana\w*|CastingBarFrame_\w+|"
                       r"OnEvent|OnUpdate|SetUnit|SetSpell\w*|SetAction|AddLine|AddDoubleLine|"
                       r"SetCVar|SetShownFromBoolean|SetAlphaFromCurve|EnableMouse\w*|SetMouse\w*|"
                       r"\w*Tooltip\w*|QuestObjectiveTracker\w*|\w*Tracker\w*|Cast\w*|\w*Cooldown\w*)$")
HOT_SCRIPTS = {"OnUpdate", "OnShow", "OnHide", "OnValueChanged", "OnSizeChanged", "OnTooltipSetUnit",
               "OnTooltipSetItem", "OnTooltipSetSpell", "OnTooltipCleared", "OnEvent", "OnMinMaxChanged",
               "OnAttributeChanged", "OnCooldownDone"}
COLD_SCRIPTS = {"OnClick", "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp", "OnMouseWheel", "OnDragStart",
                "OnDragStop", "OnReceiveDrag", "OnKeyDown", "OnKeyUp", "OnChar", "OnTextChanged",
                "OnEnterPressed", "OnEscapePressed", "OnEditFocusGained", "OnEditFocusLost", "OnDoubleClick",
                "OnHyperlinkClick", "OnHyperlinkEnter", "OnHyperlinkLeave", "OnTabPressed",
                "OnVerticalScroll", "OnScrollRangeChanged", "OnGamePadButtonDown", "OnGamePadButtonUp",
                "OnGamePadStick", "OnMouseWheel", "PostClick", "PreClick"}

TIMED_START = re.compile(r"^\s*(ns\.Profiled|Profiled|ns\.Timed|ProfiledLoop)\s*\(")
SITE = re.compile(
    r"(?P<obj>[\w\.\[\]\"']+(?:\([^()]*\))?)\s*:\s*(?P<kind>SetScript|HookScript)\s*\(\s*\"(?P<script>\w+)\"\s*,\s*(?P<rest>.*)"
    r"|(?P<hsf>hooksecurefunc\s*\(|ns\.TimedHook\s*\(\s*\"[^\"]*\"\s*,)\s*(?P<hargs>.*)"
    r"|(?P<timer>C_Timer\.(?:After|NewTicker|NewTimer)\s*\(|ns\.Timed(?:After|Ticker)\s*\(\s*\"[^\"]*\"\s*,)"
    r"\s*(?P<targs>.*)"
    r"|(?P<cbobj>[\w\.]+)\s*:\s*RegisterCallback\s*\(\s*(?P<cargs>.*)"
    r"|(?P<hou>ns\.HookOnUpdate|ns\.SetOnUpdate|ns\.FeatureLoop)\s*\(\s*(?P<oargs>.*)")
REG = re.compile(r"(?P<obj>[\w\.\[\]]+)\s*:\s*Register(?:Unit)?Event\s*\(\s*\"(?P<ev>\w+)\"")
EVENT_WORD = re.compile(r"\"([A-Z][A-Z0-9_]{3,})\"")


def lua_files():
    for base, dirs, files in os.walk(ROOT):
        rel = os.path.relpath(base, ROOT).replace("\\", "/")
        top = rel.split("/")[0]
        if rel != "." and (top in SKIP_DIRS or rel.startswith(".")):
            dirs[:] = []
            continue
        dirs.sort()
        for name in sorted(files):
            if name.endswith(".lua"):
                yield (name if rel == "." else rel + "/" + name), os.path.join(base, name)


def strip_comment(line):
    # (Good enough: our code doesn't put "--" inside strings on handler lines.)
    i = line.find("--")
    return line if i < 0 else line[:i]


def split_args(text):
    """The call's arguments up to its closing paren, split at top-level commas
    (as far as this line goes)."""
    depth, cur, out, quote = 0, [], [], None
    for ch in text:
        if quote:
            cur.append(ch)
            if ch == quote:
                quote = None
            continue
        if ch in "\"'":
            quote = ch
            cur.append(ch)
        elif ch in "({[":
            depth += 1
            cur.append(ch)
        elif ch in ")}]":
            if depth == 0:
                out.append("".join(cur).strip())
                return out, True
            depth -= 1
            cur.append(ch)
        elif ch == "," and depth == 0:
            out.append("".join(cur).strip())
            cur = []
        else:
            cur.append(ch)
    out.append("".join(cur).strip())
    return out, False


class Index:
    """Names assigned a timed wrapper: `X = ns.Profiled(`, `ns.X = ns.Profiled(`."""

    def __init__(self, files):
        self.global_timed = set()   # "ns.X"
        self.local_timed = {}       # file -> {X}
        pat = re.compile(r"(?:local\s+)?(?P<name>[\w\.\[\]\"']+)\s*=\s*(?:ns\.Profiled|Profiled)\s*\(")
        pat2 = re.compile(r"(?P<name>[\w\.]+)\s*=\s*\w+\s+and\s+ns\.Profiled\s*\(")
        for rel, text in files.items():
            names = set()
            for line in text.splitlines():
                code = strip_comment(line)
                for m in list(pat.finditer(code)) + list(pat2.finditer(code)):
                    name = m.group("name")
                    names.add(name)
                    if name.startswith("ns."):
                        self.global_timed.add(name)
            # (an alias of a timed name: `ns.X = Y` with Y timed in this file)
            for m in re.finditer(r"^\s*(ns\.[\w\.]+)\s*=\s*([\w\.]+)\s*(?:--.*)?$", text, re.M):
                if m.group(2) in names:
                    names.add(m.group(1))
                    self.global_timed.add(m.group(1))
            self.local_timed[rel] = names

    def timed(self, rel, name):
        name = name.strip()
        if name.startswith("ns.") and name in self.global_timed:
            return True
        return name in self.local_timed.get(rel, ())


HANDLER_CALL = re.compile(r"^function\s*\([^)]*\)\s*(?:return\s+)?(?P<call>[\w\.:]+)\s*\(.*\)\s*end\s*$")


def handler_state(rel, handler, index, auto=False):
    """('timed' | 'untimed', how)"""
    h = handler.strip()
    if auto:
        return "timed", "loop wraps itself"
    if not h or h == "nil":
        return None, None
    if TIMED_START.match(h):
        return "timed", "ns.Profiled"
    if re.match(r"^[\w\.\[\]\"']+$", h):
        if index.timed(rel, h):
            return "timed", "assigned ns.Profiled"
        return "untimed", "named " + h
    m = HANDLER_CALL.match(h.rstrip(")").strip() + (")" if h.count("(") > h.count(")") else "")) or HANDLER_CALL.match(h)
    if m:
        call = m.group("call").replace(":", ".")
        if index.timed(rel, call):
            return "timed", "calls timed " + call
    return "untimed", "inline function" if h.startswith("function") else "expression"


def heat(rel, kind, target, events, obj=""):
    cold_file = bool(COLD_FILES.search(rel))
    if rel.startswith("Dev/"):
        return "cold"  # (the dev copy's tests: not in a player's play, nor a recording)
    if kind == "OnUpdate" or kind == "HookOnUpdate":
        return "hot"
    if kind == "event":
        if any(HOT_EVENTS.match(e) for e in events):
            return "hot"
        if events and all(COLD_EVENTS.match(e) for e in events):
            return "cold"
        return "cold" if cold_file else "some"
    if kind == "hook":
        if cold_file:
            return "cold"
        return "hot" if HOT_HOOKS.match(target) else "some"
    if kind == "script":
        if target in COLD_SCRIPTS or cold_file or obj in ("canvas", "content"):
            return "cold"
        return "hot" if target in HOT_SCRIPTS else "some"
    if kind == "ticker":
        return "cold" if cold_file else "hot"
    if kind == "timer":
        return "cold" if cold_file else "some"
    if kind == "callback":
        return "cold" if cold_file else "some"
    return "some"


NEAR = 60  # (lines: a frame's RegisterEvent lines taken as its own within this of its SetScript)


def event_lists(rel, lines):
    """Events registered per frame name in a file (last segment of the name),
    each with its line, and the names a few lines above a RegisterEvent(var)
    (a loop over a list)."""
    by_obj = {}
    for i, line in enumerate(lines):
        code = strip_comment(line)
        for m in REG.finditer(code):
            obj = m.group("obj").split(".")[-1]
            by_obj.setdefault(obj, []).append((i + 1, m.group("ev")))
        m = re.search(r"([\w\.]+)\s*:\s*Register(?:Unit)?Event\s*\(\s*[a-z_]\w*\s*[,)]", code)
        if m:
            obj = m.group(1).split(".")[-1]
            for j in range(max(0, i - 6), i + 1):
                for ev in EVENT_WORD.findall(strip_comment(lines[j])):
                    by_obj.setdefault(obj, []).append((i + 1, ev))
    return by_obj


def events_near(regs, obj, line):
    """The events a frame of that name registers near the line (several frames
    share a name like `watcher` in one file); all of them if none is near."""
    found = regs.get(obj, [])
    near = {ev for at, ev in found if abs(at - line) <= NEAR}
    return sorted(near or {ev for _, ev in found})


SHADOW = re.compile(r"local\s+(?P<names>[\w\s,]+?)\s*=\s*ns\.TimedFile\s*\(")
PLAIN_FRAME = re.compile(r"(?P<name>[\w\.\[\]\"']+)(?:\s*,\s*[\w\.]+)*\s*=\s*CreateFrame\s*\((?P<args>.*)")
TIMED_FRAME = re.compile(r"(?P<name>[\w\.\[\]\"']+)\s*=\s*ns\.TimedFrame\s*\(")


def file_shadow(lines):
    """What the file's ns.TimedFile line covers ({"CreateFrame", ...}), the
    names it gives plain frames (CreateFrame("Frame") with no template), and
    the names of frames made by ns.TimedFrame (timed whatever the file has)."""
    covered, plain, timed_frames = set(), set(), set()
    for line in lines:
        code = strip_comment(line)
        m = SHADOW.search(code)
        if m:
            names = [n.strip() for n in m.group("names").split(",")]
            for want, have in zip(("CreateFrame", "hooksecurefunc", "C_Timer"), names):
                if want == have:
                    covered.add(want)
        m = PLAIN_FRAME.search(code)
        if m:
            args, _ = split_args(m.group("args"))
            if args and args[0].strip("\"'").lower() == "frame" and (len(args) < 4 or args[3] in ("nil", "")):
                plain.add(m.group("name").split(".")[-1])
        for m in TIMED_FRAME.finditer(code):
            timed_frames.add(m.group("name").split(".")[-1])
    return covered, plain, timed_frames


SHADOW_SCRIPTS = {"OnEvent", "OnUpdate", "OnShow", "OnHide", "OnSizeChanged", "OnValueChanged", "OnAttributeChanged"}
# (Diagnostics.lua's own plumbing: setting a loop already timed.)
PLUMBING = {"wrapped", "loop.run", "set.wrapped", "want and loop.run or nil"}
# (ns.TimedHookScript("file", obj, "OnShow", fn) times fn itself: read as obj:HookScript("OnShow", fn).)
TIMED_SCRIPT = re.compile(r"ns\.Timed(?P<how>Hook|Set)Script\s*\(\s*\"[^\"]*\"\s*,\s*(?P<obj>[^,]+?)\s*,\s*")


def plumbing_lines(lines):
    """Modules.lua's ns.TimedFile block (its own SetScript, hooks and timers
    are the wrappers, not handlers): from `function ns.TimedFile` to the
    single-call helpers' last line."""
    first = last = 0
    for no, line in enumerate(lines, 1):
        if "function ns.TimedFile" in line and not first:
            first = no
        if line.lstrip().startswith("function ns.Timed"):
            last = no + 8
    return (first, last) if first else (0, -1)


def scan():
    files = {}
    for rel, path in lua_files():
        with open(path, encoding="utf-8", errors="replace") as fh:
            files[rel] = fh.read()
    index = Index(files)
    sites = []
    for rel, text in files.items():
        lines = text.splitlines()
        regs = event_lists(rel, lines)
        covered, plain, timed_frames = file_shadow(lines)
        plumbing = plumbing_lines(lines) if rel == "Modules.lua" else (0, -1)
        for no, line in enumerate(lines, 1):
            code = strip_comment(line)
            per_site = bool(TIMED_SCRIPT.search(code))
            if per_site:
                code = TIMED_SCRIPT.sub(lambda t: t.group("obj") + ":" + t.group("how") + "Script(", code)
            for m in SITE.finditer(code):
                site = {"file": rel, "line": no}
                if m.group("kind"):
                    script = m.group("script")
                    args, _ = split_args(m.group("rest"))
                    handler = args[0] if args else ""
                    if handler in ("nil", ""):
                        continue
                    obj = m.group("obj")
                    objkey = re.sub(r"\(.*\)$", "", obj).split(".")[-1]
                    if script in SHADOW_SCRIPTS and (("CreateFrame" in covered and objkey in plain)
                                                     or objkey in timed_frames):
                        site["state"], site["how"] = "timed", "file's ns.TimedFile"
                    if handler in PLUMBING and rel == "Diagnostics.lua":
                        site["state"], site["how"] = "timed", "loop wraps itself"
                    if per_site:
                        site["state"], site["how"] = "timed", "ns.Timed" + m.group("kind")
                    if script == "OnEvent":
                        events = events_near(regs, objkey, no)
                        site.update(kind="event", target=obj, events=events)
                    elif script == "OnUpdate":
                        site.update(kind="OnUpdate", target=obj + " OnUpdate", events=[])
                    else:
                        site.update(kind="script", target=script, obj=obj, events=[])
                    site["how_set"] = m.group("kind")
                elif m.group("hsf"):
                    args, _ = split_args(m.group("hargs"))
                    if len(args) >= 3 or (len(args) == 2 and not args[0].startswith("\"")):
                        target = args[1] if len(args) >= 3 else args[0]
                        handler = args[2] if len(args) >= 3 else args[1]
                        owner = args[0]
                    else:
                        target = args[0] if args else "?"
                        handler = args[1] if len(args) > 1 else ""
                        owner = ""
                    target = target.strip("\"'")
                    site.update(kind="hook", target=target, obj=owner, events=[], how_set="hooksecurefunc")
                    if "hooksecurefunc" in covered or m.group("hsf").startswith("ns.TimedHook"):
                        site["state"], site["how"] = "timed", "file's ns.TimedFile"
                elif m.group("timer"):
                    args, _ = split_args(m.group("targs"))
                    handler = args[1] if len(args) > 1 else ""
                    kind = "ticker" if "Ticker" in m.group("timer") else "timer"
                    if m.group("timer").startswith("ns.Timed"):
                        site["state"], site["how"] = "timed", "file's ns.TimedFile"
                    site.update(kind=kind, target=m.group("timer") + "(" + (args[0] if args else "") + ")",
                                events=[], how_set=m.group("timer"))
                    if "C_Timer" in covered:
                        site["state"], site["how"] = "timed", "file's ns.TimedFile"
                elif m.group("cbobj"):
                    args, _ = split_args(m.group("cargs"))
                    handler = args[1] if len(args) > 1 else ""
                    site.update(kind="callback", target=m.group("cbobj") + " " + (args[0] if args else ""),
                                events=[], how_set="RegisterCallback")
                else:
                    args, _ = split_args(m.group("oargs"))
                    handler = args[1] if len(args) > 1 else ""
                    if handler in ("nil", ""):
                        continue
                    which = m.group("hou")
                    kind = "HookOnUpdate" if which == "ns.HookOnUpdate" else "OnUpdate"
                    site.update(kind=kind, target=(args[0] if args else "?") + " (" + which + ")", events=[],
                                how_set=which)
                    site["state"], site["how"] = handler_state(rel, handler, index, auto=True)
                if "state" not in site:
                    site["state"], site["how"] = handler_state(rel, handler, index)
                if rel == "Modules.lua" and plumbing[0] <= no <= plumbing[1]:
                    site["state"], site["how"] = "timed", "the timing plumbing itself"
                if site["state"] is None:
                    continue
                site["handler"] = handler[:70]
                site["heat"] = heat(rel, site["kind"], site["target"], site.get("events", []), site.get("obj", ""))
                sites.append(site)
    return sites


def key(site):
    """A site's name without its line number (lines move; this doesn't)."""
    h = re.sub(r"\s+", " ", site["handler"])[:40]
    return "%s | %s | %s | %s" % (site["file"], site["kind"], site["target"], h)


def describe(site):
    ev = site.get("events") or []
    what = site["target"]
    if site["kind"] == "event":
        what = "%s events: %s" % (site["target"], ", ".join(ev[:6]) + (" +%d" % (len(ev) - 6) if len(ev) > 6 else "")
                                   if ev else "(events set elsewhere)")
    elif site["kind"] == "script":
        what = "%s %s" % (site.get("obj", ""), site["target"])
    elif site["kind"] == "hook":
        what = "hook %s%s" % (site["obj"] + ":" if site.get("obj") else "", site["target"])
    return what


def main(argv):
    sites = scan()
    show_all = "--all" in argv
    untimed = [s for s in sites if s["state"] == "untimed"]
    if "--known" in argv:
        keys = sorted({key(s) for s in untimed if s["heat"] != "cold"})
        with open(KNOWN, "w", encoding="utf-8", newline="\n") as fh:
            fh.write("# Untimed hot/some handler sites accepted as they are (Tools/perf/untimed.py --check).\n")
            fh.write("# One a line: file | kind | target | handler start. Rewrite with --known.\n")
            for k in keys:
                fh.write(k + "\n")
        print("wrote %d to %s" % (len(keys), os.path.relpath(KNOWN, ROOT)))
        return 0
    if "--check" in argv:
        known = set()
        if os.path.exists(KNOWN):
            with open(KNOWN, encoding="utf-8") as fh:
                known = {l.rstrip("\n") for l in fh if l.strip() and not l.startswith("#")}
        new = [s for s in untimed if s["heat"] == "hot" and key(s) not in known]
        for s in new:
            print("UNTIMED %s:%d %s (%s): wrap it with ns.Profiled(\"<label>\", fn)" % (
                s["file"], s["line"], describe(s), s["how"]))
        print("untimed check: %d new hot site(s) not timed" % len(new))
        return 1 if new else 0

    order = {"hot": 0, "some": 1, "cold": 2}
    rows = sites if show_all else [s for s in untimed if s["heat"] != "cold"]
    rows.sort(key=lambda s: (order[s["heat"]], s["state"] != "untimed", s["file"], s["line"]))
    counts = {}
    for s in sites:
        counts[(s["heat"], s["state"])] = counts.get((s["heat"], s["state"]), 0) + 1
    out = ["# Untimed entry points (Tools/perf/untimed.py)", "",
           "Sites the game runs our code from: %d. Timed / untimed by heat:" % len(sites), ""]
    for h in ("hot", "some", "cold"):
        out.append("- %s: %d timed, %d untimed" % (h, counts.get((h, "timed"), 0), counts.get((h, "untimed"), 0)))
    out += ["", "| heat | state | site | what runs it | handler |", "|---|---|---|---|---|"]
    for s in rows:
        out.append("| %s | %s | %s:%d | %s | %s |" % (s["heat"], s["state"] + ("" if s["state"] == "untimed" else
                                                                             " (" + s["how"] + ")"),
                                                      s["file"], s["line"], describe(s).replace("|", "/"),
                                                      ("`" + s["handler"].replace("|", "/").replace("`", "'") + "`")))
    text = "\n".join(out) + "\n"
    if "--save" in argv:
        with open(REPORT, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        print("wrote %s (%d rows)" % (os.path.relpath(REPORT, ROOT), len(rows)))
        for line in out[2:7]:
            print(line)
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
