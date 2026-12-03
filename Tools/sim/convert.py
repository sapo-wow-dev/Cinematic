"""Turns the recorder's recordings into scenario files for the replay bench
(Tools/sim-plan.md parts 1-2).

The recorder (Tools/sim/recorder, /simrec) saves each recording in
CinematicRecorderDB (its SavedVariables). This reads them and writes
Tools/sim/scenarios/<name>-<client>.lua, one table:

    return {
      header = { name, client, build, length, fps, held, ... },
      frames = { 16.6, 16.8, ... },         -- each frame's length, ms
      stream = {                            -- in time order
        { 0.012, "s", "target", "hp", 100 },        -- a fact that changed
        { 0.012, "e", "UNIT_HEALTH", "target" },    -- an event and its arguments
        { 0.020, "c", "COMBAT_LOG_EVENT_UNFILTERED", true, ... },  -- the combat log's payload, if read
        { 3.100, "m", "pull starts" },               -- a /simrec mark
      },
    }

Values: a secret is "?" (the bench hands back a secret there); a read that
errored is nil.

Names hidden, so a scenario can be committed: other players become
PlayerN (the same one each time), pets PetN, you "You"; player and pet
GUIDs become stand-ins (Player-0-N), a creature's keeps its type and NPC id
(Creature-0-0-0-0-<npc>-N); chat text becomes x's of the same length; a
known name inside any other text is swapped too. A raw recording never
leaves this PC (SavedVariables).

From the repo root:

    python -I Tools/sim/convert.py                 (every recording of every client)
    python -I Tools/sim/convert.py <name> ...      (those)
    python -I Tools/sim/convert.py --file <SavedVariables file> [name ...]
    python -I Tools/sim/convert.py --force ...     (a flagged recording too)
    python -I Tools/sim/convert.py --out <dir> ... (somewhere else than Tools/sim/scenarios)
    python -I Tools/sim/convert.py --selftest

A flagged recording (a setting that didn't take, other addons loaded, a
setting changed by something else) is refused unless --force: its events
aren't the game's alone.
"""
import glob
import json
import os
import re
import sys
import tempfile

import lupa.lua51 as lua51

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WOW = r"C:\Program Files (x86)\World of Warcraft"
CLIENT_DIRS = {"forever": "_forever_", "retail": "_retail_", "classic_era": "_classic_era_"}
OUT_DIR = os.path.join(ROOT, "Tools", "sim", "scenarios")

GUID = re.compile(r"^(Player|Pet|Creature|Vehicle|GameObject|Vignette)-[0-9A-Za-z-]+$")


def saved_files():
    """(client, path) for each client's recorder SavedVariables."""
    out = []
    for client, folder in CLIENT_DIRS.items():
        for path in glob.glob(os.path.join(WOW, folder, "WTF", "Account", "*", "SavedVariables", "CinematicRecorder.lua")):
            out.append((client, path))
    return out


def to_py(value):
    """A Lua table as a dict (nested ones too); anything else as it is."""
    if lua51.lua_type(value) == "table":
        return {k: to_py(v) for k, v in value.items()}
    return value


def listed(value):
    """A dict keyed 1..n (a Lua list) as a list, nested ones too."""
    if isinstance(value, dict):
        value = {k: listed(v) for k, v in value.items()}
        keys = list(value)
        if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
            return [value[k] for k in range(1, len(keys) + 1)]
    return value


def calibration_files():
    """(client, path) for each client's calibration minutes: the store's own
    saved file (CinematicCalibration.lua, since 2026-12-03), and the dev
    copy's (CinematicDev.lua, where they were before; empty once moved). The
    store comes last, so its minute wins over an old one of the same name."""
    out = []
    for client, folder in CLIENT_DIRS.items():
        for name in ("CinematicDev.lua", "CinematicCalibration.lua"):
            for path in glob.glob(os.path.join(WOW, folder, "WTF", "Account", "*", "SavedVariables", name)):
                out.append((client, path))
    return out


# Where the calibration minutes are, in the order looked for.
CALIBRATION_ROOTS = (("CinematicCalibrationDB", "simCalibration"), ("CinematicDB", "simCalibration"))


def load_db(path, root="CinematicRecorderDB", key="recordings"):
    """The recordings as Python: {name: {header, lines, frames}}. Default: the
    recorder's (CinematicRecorderDB.recordings); root="calibration": the
    calibration test's (CinematicCalibrationDB.simCalibration, or before
    2026-12-03 CinematicDB.simCalibration in the dev copy's file)."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    with open(path, encoding="utf-8", errors="replace") as handle:
        lua.execute(handle.read())
    roots = CALIBRATION_ROOTS if root == "calibration" else ((root, key),)
    db = None
    for root, key in roots:
        db = lua.globals()[root]
        if db is not None and db[key] is not None:
            break
    out = {}
    if db is None or db[key] is None:
        return out
    for name, rec in db[key].items():
        header = {k: to_py(v) for k, v in rec["header"].items()} if rec["header"] is not None else {}
        lines = [rec["lines"][i] for i in range(1, len(rec["lines"]) + 1)] if rec["lines"] is not None else []
        frames = [rec["frames"][i] for i in range(1, len(rec["frames"]) + 1)] if rec["frames"] is not None else []
        # (The game's frames mapped at the start: path -> facts. Older recordings have none.)
        frame_map = to_py(rec["frameMap"]) if rec["frameMap"] is not None else {}
        # (A nameplate's parts, the template the bench builds each plate from.)
        plate_map = to_py(rec["plateMap"]) if rec["plateMap"] is not None else {}
        # (The quest log and auras at the start: older recordings have none.)
        quest_log = listed(to_py(rec["questLog"])) if rec["questLog"] is not None else None
        auras = listed(to_py(rec["auras"])) if rec["auras"] is not None else None
        map_facts = listed(to_py(rec["mapFacts"])) if rec["mapFacts"] is not None else None
        spells = listed(to_py(rec["spells"])) if rec["spells"] is not None else None
        top_level = listed(to_py(rec["topLevel"])) if rec["topLevel"] is not None else None
        out[str(name)] = {"header": header, "lines": lines, "frames": frames, "frameMap": frame_map,
                          "plateMap": plate_map, "questLog": quest_log, "auras": auras, "mapFacts": map_facts,
                          "spells": spells, "topLevel": top_level}
    return out


def decode(text):
    """An event argument (the recorder's Encode) as a Python value; SECRET for "?"."""
    if text == "?":
        return SECRET
    if text == "x":
        return None
    if text.startswith("s:"):
        return text[2:]
    if text.startswith("n:"):
        return number(text[2:])
    if text.startswith("b:"):
        return text[2:] == "true"
    if text.startswith("j:"):
        # (A plain table, UNIT_AURA's updateInfo: its secrets stay "?", the
        # bench makes them secret again.)
        try:
            return json.loads(text[2:])
        except ValueError:
            return None
    return None  # (t, f: a table or function: not kept)


def number(text):
    try:
        value = float(text)
    except ValueError:
        return text
    return int(value) if value.is_integer() and "." not in text and "e" not in text.lower() else value


def fact(field, text):
    """A snapshot's text as a value: true/false, a number, "?" (secret), nil for "nil" or "!" (errored)."""
    if text == "?":
        return SECRET
    if text in ("nil", "!"):
        return None
    if text in ("true", "false"):
        return text == "true"
    if field == "xy":
        x, _, y = text.partition(",")
        return [number(x), number(y)]
    value = number(text)
    return value


class Secret:
    pass


SECRET = Secret()


class Hider:
    """Stand-ins for names and GUIDs, the same one each time."""

    def __init__(self):
        self.names = {}
        self.guids = {}
        self.counts = {"Player": 0, "Pet": 0, "Creature": 0}
        self.you_guid = None
        self.you_name = None

    def guid(self, value):
        if not isinstance(value, str) or not GUID.match(value):
            return value
        if value == self.you_guid:
            return "Player-0-1"
        if value in self.guids:
            return self.guids[value]
        kind = value.split("-", 1)[0]
        if kind in ("Player", "Pet"):
            self.counts[kind] += 1
            stand = "%s-0-%d" % (kind, self.counts[kind] + (1 if kind == "Player" else 0))
        else:
            parts = value.split("-")
            npc = parts[5] if len(parts) > 6 else "0"
            self.counts["Creature"] += 1
            stand = "%s-0-0-0-0-%s-%d" % (kind, npc, self.counts["Creature"])
        self.guids[value] = stand
        return stand

    def name(self, value, kind="Player"):
        if not isinstance(value, str) or value == "":
            return value
        base = value.split("-", 1)[0]
        if base == self.you_name:
            return "You"
        if base not in self.names:
            self.counts.setdefault(kind + "Name", 0)
            self.counts[kind + "Name"] += 1
            self.names[base] = "%s%d" % (kind, self.counts[kind + "Name"])
        return self.names[base]

    def text(self, value):
        """Any other text: known names swapped (whole words)."""
        if not isinstance(value, str) or not self.names:
            return value
        if value == self.you_name:
            return "You"
        out = value
        for real, stand in self.names.items():
            if real and real in out:
                out = re.sub(r"\b%s(-[A-Za-z']+)?\b" % re.escape(real), stand, out)
        if self.you_name and self.you_name in out:
            out = re.sub(r"\b%s(-[A-Za-z']+)?\b" % re.escape(self.you_name), "You", out)
        return out


def convert(name, rec):
    """(scenario dict, notes) for one recording."""
    header = dict(rec["header"])
    h = Hider()
    parsed = []
    unit_kind = {}  # unit -> "Player"/"Pet"/None from its guid
    # Pass 1: who's who (your GUID and name; players' and pets' names).
    for line in rec["lines"]:
        parts = line.split("\t")
        if len(parts) >= 5 and parts[1] == "s":
            unit, field, text = parts[2], parts[3], parts[4]
            if field == "guid":
                kind = text.split("-", 1)[0] if GUID.match(text) else None
                unit_kind[unit] = kind
                if unit == "player":
                    h.you_guid = text
            elif field == "name" and unit == "player":
                h.you_name = text
    for line in rec["lines"]:
        parts = line.split("\t")
        if len(parts) >= 5 and parts[1] == "s" and parts[3] == "name" and parts[2] != "player":
            kind = unit_kind.get(parts[2])
            if kind in ("Player", "Pet"):
                h.name(parts[4], kind)
        if len(parts) >= 5 and parts[1] == "e" and parts[2].startswith("CHAT_MSG_"):
            author = decode(parts[4]) if len(parts) > 4 else None
            if isinstance(author, str) and author:
                h.name(author)
    # Pass 2: the stream, hidden.
    unit_kind_now = {}
    for line in rec["lines"]:
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        t = number(parts[0])
        kind = parts[1]
        if kind == "s" and len(parts) >= 5:
            unit, field, text = parts[2], parts[3], parts[4]
            if unit == "cursor":
                if field == "focus":
                    # (What the mouse is over: "none", "world" or a frame's path.)
                    parsed.append((t, "s", "cursor", "focus", text))
                else:
                    parsed.append((t, "s", "cursor", None, fact("xy", text)))
                continue
            if unit.startswith("frame:"):
                # (A mapped game frame shown or hidden by the game.)
                parsed.append((t, "s", unit, field, fact(field, text)))
                continue
            value = fact(field, text)
            if field == "guid":
                unit_kind_now[unit] = text.split("-", 1)[0] if isinstance(value, str) and GUID.match(value) else None
                value = h.guid(value)
            elif field == "name":
                if unit == "player":
                    value = "You"
                elif unit_kind_now.get(unit) in ("Player", "Pet"):
                    value = h.name(value, unit_kind_now.get(unit))
                else:
                    value = h.text(value)
            elif isinstance(value, str) and field in ("zone", "subzone", "cast", "chan", "tipLine2"):
                value = h.text(value)
            parsed.append((t, "s", unit, field, value))
        elif kind in ("e", "c"):
            event = parts[2]
            rest = parts[3:]
            if kind == "c":
                ok = rest[0] == "ok"
                args = [ok] + [decode(x) for x in rest[1:]]
            else:
                args = [decode(x) for x in rest]
            def clean(value):
                # (A table's text hidden as an argument's: GUIDs, names.)
                if isinstance(value, dict):
                    return {k: clean(v) for k, v in value.items()}
                if isinstance(value, list):
                    return [clean(v) for v in value]
                if isinstance(value, str) and value != "?":
                    return h.guid(value) if GUID.match(value) else h.text(value)
                return value
            for i, value in enumerate(args):
                if isinstance(value, (dict, list)):
                    args[i] = clean(value)
                elif isinstance(value, str):
                    if GUID.match(value):
                        args[i] = h.guid(value)
                    elif kind == "e" and event.startswith("CHAT_MSG_") and i == 0:
                        args[i] = "x" * len(value)
                    elif kind == "e" and event.startswith("CHAT_MSG_") and i == 1:
                        args[i] = h.name(value)
                    else:
                        args[i] = h.text(value)
            parsed.append((t, kind, event) + tuple(args))
        elif kind in ("h", "u") and len(parts) >= 3:
            # A call of the game's code: a global function Cinematic hooks, or
            # "F:<path>:<method>" on a mapped frame. A frame argument stays
            # "F:<path>"; text is hidden as an event's is. "u": the same, its
            # caller not said (a secret stack), kept as "u".
            args = []
            # (A chat window's line: its text is anyone's words, kept only as
            # its length, as a chat event's message is.)
            chat_line = parts[2].endswith(":AddMessage")
            for x in parts[3:]:
                if x.startswith("F:"):
                    args.append(x)
                    continue
                value = decode(x)
                if isinstance(value, str):
                    if chat_line and not args:
                        value = "x" * len(value)
                    else:
                        value = h.guid(value) if GUID.match(value) else h.text(value)
                args.append(value)
            parsed.append((t, kind, parts[2]) + tuple(args))
        elif kind == "m" and len(parts) >= 3:
            parsed.append((t, "m", h.text(parts[2])))
    for key in ("zone", "subzone", "note", "name", "character"):  # (character: the recorder's, 2026-12-03)
        if isinstance(header.get(key), str):
            header[key] = h.text(header[key])
    header["converted"] = "Tools/sim/convert.py"
    notes = ["%d names, %d GUIDs hidden" % (len(h.names) + (1 if h.you_name else 0), len(h.guids) + (1 if h.you_guid else 0))]
    frame_map = {}
    for path, info in (rec.get("frameMap") or {}).items():
        frame_map[str(path)] = {str(k): (h.text(v) if isinstance(v, str) else v) for k, v in info.items()}
    plate_map = {}
    for path, info in (rec.get("plateMap") or {}).items():
        plate_map[str(path)] = {str(k): (h.text(v) if isinstance(v, str) else v) for k, v in info.items()}

    def hide(value):
        # (The quest log's and auras' text hidden as an event's is: GUIDs, names.)
        if isinstance(value, dict):
            return {str(k): hide(v) for k, v in value.items()}
        if isinstance(value, list):
            return [hide(v) for v in value]
        if isinstance(value, str) and value != "?":
            return h.guid(value) if GUID.match(value) else h.text(value)
        return value
    scenario = {"header": header, "frames": rec["frames"], "stream": parsed, "frameMap": frame_map,
                "plateMap": plate_map}
    if rec.get("questLog") is not None:
        scenario["questLog"] = hide(rec["questLog"]) if isinstance(rec["questLog"], list) else []
        tracked = sum(1 for e in scenario["questLog"] if isinstance(e, dict) and e.get("watchType") is not None
                      and not e.get("isHeader"))
        notes.append("quest log: %d entries, %d tracked" % (len(scenario["questLog"]), tracked))
    if rec.get("auras") is not None:
        auras = rec["auras"] if isinstance(rec["auras"], dict) else {}
        scenario["auras"] = {str(unit): hide(v) if isinstance(v, list) else [] for unit, v in auras.items()}
        notes.append("auras: " + (", ".join("%s %d" % (u, len(v)) for u, v in sorted(scenario["auras"].items()))
                                  or "none"))
    if isinstance(rec.get("mapFacts"), dict):
        scenario["mapFacts"] = hide(rec["mapFacts"])
        on_map = scenario["mapFacts"].get("questsOnMap")
        notes.append("map %s, %d quests on it" % (scenario["mapFacts"].get("mapID", "?"),
                                                  len(on_map) if isinstance(on_map, list) else 0))
    # (The Cooldown Manager's spells, keyed by spell ID: kept numbers, no names in them but the spells'.)
    if isinstance(rec.get("spells"), dict):
        scenario["spells"] = {int(k): v for k, v in rec["spells"].items() if isinstance(v, dict)}
        icons = sum(1 for info in frame_map.values() if isinstance(info, dict) and info.get("cooldownID") is not None)
        notes.append("Cooldown Manager: %d icons, %d spells" % (icons, len(scenario["spells"])))
    # (UIParent's children: its total and the ones the map doesn't have. Frame names only.)
    top = rec.get("topLevel")
    if isinstance(top, dict):
        frames_list = top.get("frames") if isinstance(top.get("frames"), list) else []
        scenario["topLevel"] = {"total": top.get("total") or 0,
                                "frames": [hide(f) for f in frames_list if isinstance(f, dict)]}
        notes.append("UIParent: %s children, %d not in the map" % (scenario["topLevel"]["total"],
                                                                     len(scenario["topLevel"]["frames"])))
    return scenario, notes


def lua_value(value):
    if value is SECRET:
        return '"?"'
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, (list, tuple)):
        return "{ " + ", ".join(lua_value(v) for v in value) + " }"
    if isinstance(value, dict):
        return "{ " + ", ".join("[%s] = %s" % (lua_value(k), lua_value(value[k])) for k in sorted(value, key=str)) + " }"
    text = str(value)
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "") + '"'


def render(scenario):
    out = ["-- A recording made by the recorder (Tools/sim/recorder), names hidden by Tools/sim/convert.py.",
           "-- Its numbers are the game's own: the replay bench (Tools/sim/run.lua) plays it.",
           "return {", "\theader = {"]
    for key in sorted(scenario["header"]):
        value = scenario["header"][key]
        if key in ("length", "fps", "events", "bytes"):
            value = number(str(value))
        out.append("\t\t[%s] = %s," % (lua_value(key), lua_value(value)))
    out.append("\t},")
    out.append("\tframes = { " + ", ".join(lua_value(f) for f in scenario["frames"]) + " },")
    # (The game's frames mapped at the start: the bench's stand-ins.)
    out.append("\tframeMap = {")
    for path in sorted(scenario.get("frameMap") or {}):
        out.append("\t\t[%s] = %s," % (lua_value(path), lua_value(scenario["frameMap"][path])))
    out.append("\t},")
    # (A nameplate's parts: the bench builds each plate from them.)
    out.append("\tplateMap = {")
    for path in sorted(scenario.get("plateMap") or {}):
        out.append("\t\t[%s] = %s," % (lua_value(path), lua_value(scenario["plateMap"][path])))
    out.append("\t},")
    # (The quest log and auras at the start: Tools/sim/questsauras.lua.)
    if scenario.get("questLog") is not None:
        out.append("\tquestLog = {")
        for entry in scenario["questLog"]:
            out.append("\t\t%s," % lua_value(entry))
        out.append("\t},")
    if scenario.get("auras") is not None:
        out.append("\tauras = {")
        for unit in sorted(scenario["auras"]):
            out.append("\t\t[%s] = %s," % (lua_value(unit), lua_value(scenario["auras"][unit])))
        out.append("\t},")
    if scenario.get("mapFacts") is not None:
        out.append("\tmapFacts = %s," % lua_value(scenario["mapFacts"]))
    if scenario.get("topLevel") is not None:
        top = scenario["topLevel"]
        out.append("\ttopLevel = { total = %s, frames = {" % lua_value(top["total"]))
        for entry in top["frames"]:
            out.append("\t\t%s," % lua_value(entry))
        out.append("\t} },")
    if scenario.get("spells") is not None:
        out.append("\tspells = {")
        for spell in sorted(scenario["spells"]):
            out.append("\t\t[%d] = %s," % (spell, lua_value(scenario["spells"][spell])))
        out.append("\t},")
    out.append("\tstream = {")
    for entry in scenario["stream"]:
        # (A nil in an entry stays in its place: the cursor's field slot, an
        # event's missing argument. The bench reads them by index.)
        out.append("\t\t{ " + ", ".join(lua_value(v) for v in entry) + " },")
    out.append("\t},")
    out.append("}")
    return "\n".join(out) + "\n"


def write(name, client, rec, force):
    flags = rec["header"].get("flags") or ""
    if flags and not force:
        print("REFUSED %s (%s): flagged: %s (--force to convert it anyway)" % (name, client, flags))
        return False
    scenario, notes = convert(name, rec)
    os.makedirs(OUT_DIR, exist_ok=True)
    safe = re.sub(r"[^A-Za-z0-9_.-]", "_", name)
    path = os.path.join(OUT_DIR, "%s-%s.lua" % (safe, client))
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(render(scenario))
    h = scenario["header"]
    kinds = {}
    for entry in scenario["stream"]:
        if entry[1] == "e":
            kinds[entry[2]] = kinds.get(entry[2], 0) + 1
    top = sorted(kinds.items(), key=lambda kv: -kv[1])[:8]
    length = float(h.get("length") or 0) or 1
    print("%s (%s): %s s, %s fps, %d entries, %.1f events/s -> %s" % (name, client, h.get("length"), h.get("fps"),
          len(scenario["stream"]), sum(kinds.values()) / length, os.path.relpath(path, ROOT)))
    print("  most sent: " + ", ".join("%s %.1f/s" % (k, v / length) for k, v in top))
    print("  " + "; ".join(notes) + ("; flagged: " + flags if flags else ""))
    return True


FRAMES_LUA = os.path.join(ROOT, "Tools", "sim", "recorder", "Frames.lua")
BLIZZARD_DIR = os.path.join(ROOT, "Tools", "sim", "blizzard")
ADDRESS = re.compile(r"(^|\.)[0-9a-fA-F]{8,}(\.|$)")


def write_frames(maps, out=None):
    """After --calibration: per client, the game's frames the calibration
    mapped, merged (events joined), into Tools/sim/blizzard/<client>.lua (the
    bench's stand-ins for a scenario with no map of its own), and the roots
    reachable by name into the recorder's Frames.lua (what /simrec maps)."""
    # (--out: both files there instead, the repo's left alone: the offline proof's.)
    blizzard_dir = os.path.join(out, "blizzard") if out else BLIZZARD_DIR
    frames_lua = os.path.join(out, "Frames.lua") if out else FRAMES_LUA
    os.makedirs(blizzard_dir, exist_ok=True)
    roots = {}
    for client, merged_from in sorted(maps.items()):
        merged = {}
        for frame_map in merged_from:
            for path, info in frame_map.items():
                was = merged.get(path)
                if was is None:
                    merged[path] = dict(info)
                    continue
                events = set((was.get("events") or "").split()) | set((info.get("events") or "").split())
                was["events"] = " ".join(sorted(events))
                if info.get("root") == "true":
                    was["root"] = "true"
        path_out = os.path.join(blizzard_dir, "%s.lua" % client)
        lines = ["-- The game's frames on %s, as the calibration test mapped them (Dev/SimCalibrateTest.lua):" % client,
                 "-- the replay bench's stand-ins for a scenario that has no map of its own. Made by",
                 "-- python -I Tools/sim/convert.py --calibration. Don't edit.",
                 "return {"]
        for path in sorted(merged):
            lines.append("\t[%s] = %s," % (lua_value(path), lua_value(merged[path])))
        lines.append("}")
        with open(path_out, "w", encoding="utf-8", newline="\n") as handle:
            handle.write("\n".join(lines) + "\n")
        roots[client] = sorted(p for p, info in merged.items() if info.get("root") == "true" and not ADDRESS.search(p))
        print("frames (%s): %d mapped, %d roots by name -> %s" % (client, len(merged), len(roots[client]),
              os.path.relpath(path_out, ROOT)))
    # (The recorder's list keeps every client's: a client not calibrated this time keeps its old one.)
    old = {}
    if os.path.exists(frames_lua):
        lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        ns = lua.table()
        try:
            lua.execute(open(frames_lua, encoding="utf-8").read().replace("local _, ns = ...", "local ns = ..."), ns)
        except Exception:  # noqa: BLE001
            pass
        got = ns["SIM_FRAME_ROOTS"]
        if got is not None:
            for client, paths in got.items():
                old[str(client)] = [str(paths[i]) for i in range(1, len(paths) + 1)]
    old.update(roots)
    lines = ["-- The game's frames the recorder maps, per client: the frames Cinematic",
             "-- fades, by the paths the last calibration run found them at",
             "-- (Dev/SimCalibrateTest.lua). Made by python -I Tools/sim/convert.py",
             "-- --calibration. Don't edit.",
             "local _, ns = ...",
             "ns.SIM_FRAME_ROOTS = {"]
    for client in sorted(old):
        lines.append("\t%s = {" % client)
        for path in old[client]:
            lines.append("\t\t%s," % lua_value(path))
        lines.append("\t},")
    lines.append("}")
    with open(frames_lua, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")


def selftest():
    problems = []
    sv = r'''CinematicRecorderDB = {
["recordings"] = {
["t1"] = {
["header"] = { ["name"] = "t1", ["client"] = "forever", ["length"] = "2.0", ["fps"] = "60.0", ["flags"] = "",
  ["zone"] = "Stormwind City", ["note"] = "with Aldren", ["addons"] = "CinematicRecorder" },
["lines"] = {
"0.000\ts\tplayer\tguid\tPlayer-4395-0ABC",
"0.000\ts\tplayer\tname\tSapo",
"0.010\ts\tnameplate1\tguid\tPlayer-4395-0DEF",
"0.010\ts\tnameplate1\tname\tAldren",
"0.010\ts\tnameplate1\thp\t?",
"0.010\ts\tnameplate1\texists\ttrue",
"0.010\te\tNAME_PLATE_UNIT_ADDED\ts:nameplate1",
"0.020\ts\ttarget\tguid\tCreature-0-4395-0-1-1234-0000ABCD",
"0.030\te\tCHAT_MSG_SAY\ts:hello Sapo\ts:Aldren-Stormrage\ts:Common\tx\ts:Aldren\tn:0",
"0.040\te\tUNIT_HEALTH\ts:target",
"0.050\tc\tCOMBAT_LOG_EVENT_INTERNAL_UNFILTERED\tok\tn:12.5\ts:SWING_DAMAGE\tb:false\ts:Player-4395-0DEF\t?",
"0.060\tm\tAldren pulls",
"0.070\ts\tcursor\txy\t512,300",
"0.070\ts\tcursor\tfocus\tPlayerFrame",
"0.080\ts\tframe:TargetFrame\tshown\ttrue",
"0.090\th\tUnitFramePortrait_Update\tF:TargetFrame",
"0.090\th\tF:PlayerFrame.healthbar:SetValue\tn:250",
"0.095\th\tPlaySound\tn:567\ts:Aldren",
"0.097\tu\tF:PlayerFrame.healthbar:SetValue\tn:240",
"0.0975\tu\tF:ChatFrame1:AddMessage\ts:Aldren loots Linen\tn:1",
"0.098\te\tUNIT_AURA\ts:player\tj:{\"isFullUpdate\":false,\"addedAuras\":[{\"spellId\":1459,\"sourceGUID\":\"Player-4395-0ABC\",\"isHelpful\":true}]}",
},
["frames"] = { 16.6, 16.8 },
["frameMap"] = { ["PlayerFrame"] = { ["kind"] = "Button", ["name"] = "PlayerFrame", ["root"] = "true", ["shown"] = "true",
  ["rect"] = "10.0,600.0,232.0,100.0", ["events"] = "UNIT_HEALTH:player" } },
["plateMap"] = { ["UnitFrame.healthBar"] = { ["kind"] = "StatusBar", ["parent"] = "UnitFrame", ["path"] = "UnitFrame.healthBar" } },
["questLog"] = { { ["title"] = "Wetlands", ["isHeader"] = true },
  { ["title"] = "A quest for Aldren", ["questID"] = 101, ["isHeader"] = false, ["watchType"] = 0,
    ["objectives"] = { { ["text"] = "Wolves slain: 1/5", ["finished"] = false } } } },
["auras"] = { ["player"] = { { ["name"] = "Mark of the Wild", ["spellId"] = 1126, ["isHelpful"] = true, ["expiresIn"] = 100.5 } },
  ["target"] = {} },
["topLevel"] = { ["total"] = 3, ["frames"] = { { ["name"] = "WorldMapFrame", ["kind"] = "Frame", ["shown"] = false,
  ["kids"] = 4, ["regions"] = 2 }, { ["kind"] = "Frame", ["shown"] = true, ["kids"] = 0, ["regions"] = 1 } } },
["spells"] = { [8921] = { ["name"] = "Moonfire", ["cooldown"] = { ["duration"] = 0, ["isEnabled"] = true },
  ["costs"] = { { ["type"] = 0, ["cost"] = 30 } } } },
["mapFacts"] = { ["mapID"] = 1437, ["x"] = 0.5, ["y"] = 0.25, ["world00"] = { 100, 200 }, ["viewRadius"] = 150,
  ["questsOnMap"] = { { ["questID"] = 101, ["x"] = 0.4, ["y"] = 0.3 } } },
},
["t2"] = { ["header"] = { ["name"] = "t2", ["flags"] = "other addons loaded" }, ["lines"] = {}, ["frames"] = {} },
},
}
'''
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "CinematicRecorder.lua")
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(sv)
        db = load_db(path)
        if sorted(db) != ["t1", "t2"]:
            problems.append("load: %r" % sorted(db))
        scenario, _ = convert("t1", db["t1"])
        text = render(scenario)
        for leak in ("Sapo", "Aldren", "0ABC", "0DEF", "4395-0"):
            if leak in text:
                problems.append("leak: %s in the scenario" % leak)
        for want in ('"You"', '"Player1"', '"Player-0-1"', '"Player-0-2"', '"Creature-0-0-0-0-1234-1"', '"xxxxxxxxxx", "Player1"',
                     '{ 0.01, "s", "nameplate1", "hp", "?" }', '"COMBAT_LOG_EVENT_INTERNAL_UNFILTERED", true, 12.5',
                     '{ 0.06, "m", "Player1 pulls" }', '"cursor", nil, { 512, 300 }', "frames = { 16.6, 16.8 }",
                     '"cursor", "focus", "PlayerFrame" }', '"frame:TargetFrame", "shown", true }',
                     '"h", "UnitFramePortrait_Update", "F:TargetFrame" }', '"h", "F:PlayerFrame.healthbar:SetValue", 250 }',
                     '"h", "PlaySound", 567, "Player1" }', '"u", "F:PlayerFrame.healthbar:SetValue", 240 }',
                     '["UnitFrame.healthBar"] = { ["kind"] = "StatusBar"',
                     '"u", "F:ChatFrame1:AddMessage", "xxxxxxxxxxxxxxxxxx", 1 }',
                     '"UNIT_AURA", "player", { ["addedAuras"] = { { ["isHelpful"] = true, ["sourceGUID"] = "Player-0-',
                     '["spellId"] = 1459 } }, ["isFullUpdate"] = false }',
                     '["PlayerFrame"] = { ["events"] = "UNIT_HEALTH:player"',
                     '"exists", true', '"zone"] = "Stormwind City"', '"note"] = "with Player1"',
                     '"A quest for Player1"', '["questID"] = 101', '["watchType"] = 0',
                     '["objectives"] = { { ["finished"] = false, ["text"] = "Wolves slain: 1/5" } }',
                     '{ ["isHeader"] = true, ["title"] = "Wetlands" },',
                     '["player"] = { { ["expiresIn"] = 100.5, ["isHelpful"] = true, ["name"] = "Mark of the Wild"',
                     '["target"] = {  },',
                     'mapFacts = { ["mapID"] = 1437, ["questsOnMap"] = { { ["questID"] = 101, ["x"] = 0.4, ["y"] = 0.3 } }',
                     '["world00"] = { 100, 200 }',
                     'topLevel = { total = 3, frames = {',
                     '{ ["kids"] = 4, ["kind"] = "Frame", ["name"] = "WorldMapFrame", ["regions"] = 2, ["shown"] = false },',
                     '[8921] = { ["cooldown"] = { ["duration"] = 0, ["isEnabled"] = true }, ["costs"] = { { ["cost"] = 30'):
            if want not in text:
                problems.append("missing %s" % want)
        lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        try:
            loaded = lua.execute(text)
            if loaded["stream"] is None or len(loaded["stream"]) != len(scenario["stream"]):
                problems.append("the scenario doesn't load back whole")
        except Exception as err:  # noqa: BLE001
            problems.append("the scenario isn't Lua: %s" % err)
        out = tempfile.mkdtemp(dir=tmp)
        global OUT_DIR
        was, OUT_DIR = OUT_DIR, out
        try:
            if write("t2", "forever", db["t2"], force=False):
                problems.append("a flagged recording was converted")
        finally:
            OUT_DIR = was
    print("convert selftest: " + ("ok" if not problems else "FAIL\n  " + "\n  ".join(problems)))
    return not problems


def main():
    args = sys.argv[1:]
    if args == ["--selftest"]:
        sys.exit(0 if selftest() else 1)
    force = "--force" in args
    args = [a for a in args if a != "--force"]
    out_given = "--out" in args
    if out_given:
        global OUT_DIR
        i = args.index("--out")
        OUT_DIR = os.path.abspath(args[i + 1])
        del args[i:i + 2]
    # --calibration: the calibration test's minutes (Dev/SimCalibrateTest.lua,
    # CinematicCalibrationDB.simCalibration in its own saved file), written as
    # calibrate-<step>-<client>.lua, the profiler's counts in the header.
    calibration = "--calibration" in args
    args = [a for a in args if a != "--calibration"]
    files = calibration_files() if calibration else saved_files()
    if args[:1] == ["--file"]:
        files = [("file", args[1])]
        args = args[2:]
    if not files:
        print("no saved file found (/simrec start, stop, then /reload; or /cine debug simcalfight or simcalcity, "
              "then /reload)")
        sys.exit(1)
    wanted = set(args)
    done = 0
    maps = {}
    for client, path in files:
        db = load_db(path, "calibration") if calibration else load_db(path)
        for name, rec in sorted(db.items()):
            if wanted and name not in wanted:
                continue
            c = rec["header"].get("client") or client
            out_name = ("calibrate-" + name) if calibration else name
            # (Calibration runs with Cinematic on by design: not flagged for it.)
            if write(out_name, c, rec, force or calibration):
                done += 1
                if calibration and rec.get("frameMap"):
                    maps.setdefault(c, []).append(rec["frameMap"])
    if maps:
        write_frames(maps, OUT_DIR if out_given else None)
    if not done:
        print("nothing converted")
    sys.exit(0 if done else 1)


if __name__ == "__main__":
    main()
