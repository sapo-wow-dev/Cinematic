"""Cinematic performance analyzer: reads the profiler's saved recordings and
ranks what costs the most, with the code behind each and what to try.

    python Tools/perf/analyze.py                 # newest recording, any client
    python Tools/perf/analyze.py --client forever
    python Tools/perf/analyze.py --all            # every client's newest
    python Tools/perf/analyze.py --top 15 --no-save
    python Tools/perf/analyze.py --selftest       # the addon ranking's parser, offline

Reads CinematicDB.profiler (the Profiler page's / `/cine profiler` recording:
`last`, `digest`, `samples`) from each client's SavedVariables, keeps every
recording it sees in Tools/perf/history/ (so trends survive the game
overwriting `last`), and writes the report to Tools/perf/reports/.

What it ranks (see ISSUE KINDS in the report): steady cost per frame, hitches
(calls that take over a millisecond each), garbage, calls made too often,
time no timer covers, and changes against earlier recordings of the same
kind. It also ranks Cinematic among the addons loaded with it, from the
game's own figures saved with the recording (CinematicDB.profiler.addons). Each issue carries the function's source, what in its body looks costly
(tables, closures, strings, loops, game calls) and concrete things to try.
The /perf skill (.claude/skills/perf) reads this and then the code in full.
"""
import argparse
import glob
import json
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
WOW = r"C:\Program Files (x86)\World of Warcraft"
CLIENTS = {"forever": "_forever_", "retail": "_retail_", "classic": "_classic_era_"}
HISTORY = os.path.join(HERE, "history")
LOGIN_SETTLE = 180  # seconds after a /reload before a recording reads steady
REPORTS = os.path.join(HERE, "reports")

# ---------------------------------------------------------------- loading


def lua_runtime():
    try:
        import lupa
    except ImportError:
        sys.exit("needs lupa: pip install lupa")
    return lupa, lupa.LuaRuntime(unpack_returned_tuples=True)


def to_py(lupa, value, depth=0):
    """A Lua table as dicts/lists (array tables as lists)."""
    if lupa.lua_type(value) != "table" or depth > 12:
        return value
    keys = list(value.keys())
    if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [to_py(lupa, value[k], depth + 1) for k in range(1, len(keys) + 1)]
    return {str(k): to_py(lupa, value[k], depth + 1) for k in keys}


def read_profiler(path):
    """CinematicDB.profiler (and the log's cpu lines) from one SavedVariables file."""
    lupa, L = lua_runtime()
    with open(path, encoding="utf-8", errors="replace") as f:
        src = f.read()
    # (Only the profiler table and the log: the rest of the file is settings.
    # Running the whole file is simplest and fast enough, ~1 s for 6 MB.)
    L.execute(src)
    db = L.globals().CinematicDB
    if db is None:
        return None, []
    prof = to_py(lupa, db["profiler"]) if db["profiler"] is not None else None
    log = to_py(lupa, db["log"]) if db["log"] is not None else []
    bench = to_py(lupa, db["perfHistory"]) if db["perfHistory"] is not None else []
    read_profiler.bench = bench if isinstance(bench, list) else []
    return prof, log if isinstance(log, list) else []


def sv_files(client=None):
    out = []
    for name, folder in CLIENTS.items():
        if client and client != name:
            continue
        for path in glob.glob(os.path.join(WOW, folder, "WTF", "Account", "*", "SavedVariables", "Cinematic*.lua")):
            if path.endswith(".bak") or path.endswith(".old"):
                continue
            out.append((name, path))
    return out


STATE_RE = re.compile(r"(CineMode|normal UI), camera (\S+), (in combat|out of combat), (\w+), ([^,]+), "
                      r"(\d+) faded frames, (\d+) nameplates")


def parse_state(text):
    m = STATE_RE.search(text or "")
    if not m:
        return {}
    return {"mode": m.group(1), "camera": m.group(2), "combat": m.group(3) == "in combat", "group": m.group(4),
            "place": m.group(5), "faded": int(m.group(6)), "plates": int(m.group(7))}


def recording_from(client, path, prof):
    last = (prof or {}).get("last")
    if not isinstance(last, dict) or not last.get("sections"):
        return None
    rec = dict(last)
    rec["client"] = client
    rec["source"] = os.path.basename(path)
    rec["start"] = parse_state(last.get("startState"))
    rec["end"] = parse_state(last.get("endState"))
    rec["digest"] = prof.get("digest") if isinstance(prof.get("digest"), list) else []
    rec["samples"] = summarize_samples(prof.get("samples"))
    rec["addons"] = parse_addons(prof.get("addons"))
    return rec


ADDON_LINE = re.compile(r"^(.+?): now ([\d.]+), average ([\d.]+), worst ([\d.]+)$")
OURS = ("Cinematic", "CinematicDev")


def parse_addons(lines):
    """The Profiler page's line per loaded addon (ProfilerPage.lua AddonLines: the game's own figures, in ms a
    frame: now = RecentAverageTime, average = SessionAverageTime, worst = PeakTime) as dicts."""
    out = []
    for line in lines if isinstance(lines, list) else []:
        m = ADDON_LINE.match(str(line).strip())
        if m:
            out.append({"name": m.group(1), "now": float(m.group(2)), "average": float(m.group(3)),
                        "worst": float(m.group(4))})
    return out


def addon_rank(addons, top=5):
    """Lines on where Cinematic stands among the addons loaded with it, by the game's session average and its
    worst frame (ms, never %)."""
    if not addons:
        return []
    out = []
    by_avg = sorted(addons, key=lambda a: -a["average"])
    by_worst = sorted(addons, key=lambda a: -a["worst"])
    total = sum(a["average"] for a in addons)
    ours = [a for a in addons if a["name"] in OURS]
    for a in ours:
        out.append("- **%s: #%d of %d by the game's session average (%.3f ms a frame), #%d by its worst frame "
                   "(%.2f ms)**; all addons together %.3f ms a frame." % (
                       a["name"], by_avg.index(a) + 1, len(addons), a["average"], by_worst.index(a) + 1, a["worst"],
                       total))
    if not ours:
        out.append("- Cinematic isn't in the game's addon list for this recording.")
    if len([a for a in ours if a["average"] > 0]) > 1:
        out.append("- **Both Cinematic and CinematicDev were running**: each pays its own cost, so the figures "
                   "above count Cinematic twice. Record with one of them only.")
    out.append("- Loaded with it (%d): %s." % (len(addons), ", ".join(sorted(a["name"] for a in addons))))
    out.append("- (The game's figures are over the whole session, not just this recording; a deep recording's "
               "wrapper cost is in them.)")
    out.append("- Top %d by session average: %s." % (min(top, len(by_avg)), ", ".join(
        "%s %.3f" % (a["name"], a["average"]) for a in by_avg[:top])))
    return out


def addon_names(rec):
    """The addons the game listed with a recording (names), or None when it saved none."""
    addons = rec.get("addons")
    if not addons:
        return None
    return {a["name"] for a in addons}


def addon_set_warning(rec, prev):
    """A line when a recording and the one it is compared with ran with different addons: a cost across them
    mixes the change with the addon set (2026-12-23, Dylan.diff: 14 addons against 2 read as a 94% saving)."""
    now_set, prev_set = addon_names(rec), addon_names(prev)
    if now_set is None or prev_set is None:
        return None
    if now_set == prev_set:
        return None
    gone, new = sorted(prev_set - now_set), sorted(now_set - prev_set)
    bits = []
    if new:
        bits.append("now also: " + ", ".join(new[:6]) + (" ..." if len(new) > 6 else ""))
    if gone:
        bits.append("no longer: " + ", ".join(gone[:6]) + (" ..." if len(gone) > 6 else ""))
    return ("- **Different addons from that recording (%d now, %d then; %s): the change above mixes the code with "
            "the addon set. Prove a before/after in one session (Steps.AB, /cine debug ownsync gate), not across "
            "recordings.**" % (len(now_set), len(prev_set), "; ".join(bits)))


def summarize_samples(samples):
    """Per-second graph samples: how spiky the session was, per state."""
    if not isinstance(samples, dict):
        return None
    addon = samples.get("addon") or []
    state = samples.get("state") or []
    if not addon:
        return None
    vals = [v for v in addon if isinstance(v, (int, float))]
    if not vals:
        return None
    vals_sorted = sorted(vals)

    def pct(p):
        return vals_sorted[min(len(vals_sorted) - 1, int(len(vals_sorted) * p))]

    at = samples.get("at") or []
    doing = samples.get("doing") or []
    app = samples.get("app") or []
    by_state = {}
    by_doing = {}
    seconds = []
    for i, v in enumerate(addon):
        if not isinstance(v, (int, float)):
            continue
        s = state[i] if i < len(state) else None
        by_state.setdefault(str(s), []).append(v)
        d = doing[i] if i < len(doing) and isinstance(doing[i], (int, float)) else None
        a = app[i] if i < len(app) and isinstance(app[i], (int, float)) else None
        # (Each second kept: its time, ms a frame, the frame's ms, state, what you did. ProfilerPage.lua's
        # sampleDoing since 2026-12-06: moved 1, turned the camera 2, jumped 4, added up.)
        seconds.append([at[i] if i < len(at) else None, round(v, 4), round(a, 3) if a is not None else None, s, d])
        if s == 2 and d is not None:
            by_doing.setdefault(doing_word(d), []).append(v)
    out = {"count": len(vals), "mean": sum(vals) / len(vals), "p50": pct(0.5), "p90": pct(0.9), "p99": pct(0.99),
           "max": vals_sorted[-1], "by_state": {k: sum(v) / len(v) for k, v in by_state.items()}, "seconds": seconds}
    if by_doing:
        out["by_doing"] = {k: {"n": len(v), "mean": sum(v) / len(v), "p90": sorted(v)[min(len(v) - 1, int(len(v) * 0.9))],
                               "max": max(v)} for k, v in by_doing.items()}
    return out


DOING_ORDER = ("standing", "moving", "turning", "jumping")


def doing_word(d):
    """A second's doing (ProfilerPage.lua DoingWord), the busiest first."""
    d = int(d or 0)
    if d >= 4:
        return "jumping"
    if d >= 2:
        return "turning"
    if d >= 1:
        return "moving"
    return "standing"


STATE_NAMES = {1: "normal UI", 2: "CineMode", 3: "in a fight", 4: "settings open"}


START_RE = re.compile(r"cmd: /cine profiler(?! stop)|(Detailed )?CPU recording for \d+ seconds")


def since_login(log, rec):
    """Seconds from the last /reload or login to the recording's start, or
    None. The first minutes after one carry builds that end on their own
    (settings pages and slots made ahead), so a recording started then reads
    high. Saved with the recording since 2026-11-30 (Profiler.lua sinceLogin);
    older ones: from the log, the last start line (the command, not its stop;
    the page button's English line) after its "session: ----" line."""
    if isinstance(rec.get("sinceLogin"), (int, float)):
        return rec["sinceLogin"]
    start_line = None
    for i, line in enumerate(log):
        if isinstance(line, str) and START_RE.search(line):
            start_line = i
    if start_line is None:
        return None
    def secs(line):
        m = re.match(r"(\d\d):(\d\d):(\d\d)", line)
        return int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3)) if m else None
    started = secs(log[start_line])
    for line in reversed(log[:start_line]):
        if isinstance(line, str) and "session: ----" in line:
            at = secs(line)
            if at is not None and started is not None:
                return (started - at) % 86400
            return None
    return None


def save_history(rec):
    os.makedirs(HISTORY, exist_ok=True)
    key = "%s-%s.json" % (rec["client"], int(rec.get("finished") or 0))
    path = os.path.join(HISTORY, key)
    if not os.path.exists(path):
        with open(path, "w", encoding="utf-8") as f:
            json.dump(rec, f)
    return path


def load_history():
    out = []
    for path in sorted(glob.glob(os.path.join(HISTORY, "*.json"))):
        try:
            with open(path, encoding="utf-8") as f:
                out.append(json.load(f))
        except (OSError, ValueError):
            pass
    return out


SAMPLES = os.path.join(HISTORY, "samples")


def save_samples(client, prof):
    """Every saved set of the Profiler page's per-second samples, on its own
    (Tools/perf/history/samples/<client>-<savedAt>.json). Until 2026-12-07
    they were kept only beside a new recording (save_history skips a
    recording it has), so the seconds of a session with no new recording were
    lost. Each second: [at, our ms a frame, the frame's ms, state, doing, zone]
    (zone: ProfilerPage.lua's samples.zone into its zones list, since
    2026-12-07; None before)."""
    samples = (prof or {}).get("samples")
    if not isinstance(samples, dict) or not samples.get("addon"):
        return None
    zones = prof.get("zones") or []
    zone_of = samples.get("zone") or []
    cols = [samples.get(k) or [] for k in ("at", "addon", "app", "state", "doing")]
    seconds = []
    for i in range(len(cols[1])):
        row = [c[i] if i < len(c) else None for c in cols]
        z = zone_of[i] if i < len(zone_of) else None
        row.append(zones[z - 1] if isinstance(z, int) and 0 < z <= len(zones) else None)
        seconds.append(row)
    ats = [r[0] for r in seconds if isinstance(r[0], (int, float))]
    key = int(prof.get("savedAt") or (max(ats) if ats else 0))
    os.makedirs(SAMPLES, exist_ok=True)
    path = os.path.join(SAMPLES, "%s-%d.json" % (client, key))
    if not os.path.exists(path):
        with open(path, "w", encoding="utf-8") as f:
            json.dump({"client": client, "savedAt": key, "version": prof.get("version"), "seconds": seconds}, f)
    return path


def load_seconds():
    """Every archived second, each once: [client, at, ms, app, state, doing, zone, version]. A second
    kept in several saves (the page restores its samples after a /reload) takes the first save's
    version: the session that recorded it saved first. Old recordings' seconds (history/*.json,
    summarize_samples) have no zone or version."""
    out, seen = [], set()
    sets = []
    for path in glob.glob(os.path.join(SAMPLES, "*.json")):
        try:
            with open(path, encoding="utf-8") as f:
                d = json.load(f)
        except (OSError, ValueError):
            continue
        sets.append((d.get("savedAt") or 0, d.get("client"), d.get("version"),
                     [r[:6] for r in d.get("seconds") or [] if isinstance(r, list) and len(r) >= 6]))
    for rec in load_history():
        secs = (rec.get("samples") or {}).get("seconds") or []
        # (summarize_samples: [at, ms, app, state, doing].)
        sets.append((rec.get("finished") or 0, rec.get("client"), None,
                     [[r[0], r[1], r[2], r[3], r[4], None] for r in secs if isinstance(r, list) and len(r) >= 5]))
    sets.sort(key=lambda t: t[0])
    for _, client, version, rows in sets:
        for at, ms, app, state, doing, zone in rows:
            if not isinstance(at, (int, float)) or (client, at) in seen:
                continue
            seen.add((client, at))
            out.append([client, at, ms, app, state, doing, zone, version])
    return out


def standing_report(seconds, client=None, min_seconds=20):
    """Standing still (nothing moved, turned or jumped; out of fights; settings closed), by
    client, zone, CineMode or not, and day: the game's figure for us, ms a frame, and the fps.
    The line asked for 2026-12-07 ("standing in stormwind cpu usage used to be really low but
    now its back to normal"): one situation lined up day by day, so a step back shows when."""
    groups = {}
    for c, at, ms, app, state, doing, zone, version in seconds:
        if client and c != client:
            continue
        if state not in (1, 2) or doing != 0 or not isinstance(ms, (int, float)) or not isinstance(app, (int, float)) \
                or app <= 0:
            continue
        day = time.strftime("%Y-%m-%d", time.localtime(at))
        g = groups.setdefault((c, zone or "(zone not saved)", state, day), {"ms": [], "app": [], "versions": []})
        g["ms"].append(ms)
        g["app"].append(app)
        if version and version not in g["versions"]:
            g["versions"].append(version)
    out = ["## Standing still, day by day (the Profiler page's seconds)", "",
           "Seconds with nothing moved, turned or jumped, out of fights, settings closed. The game's figure "
           "for us (what the readout shows, as ms). Days under %d s left out." % min_seconds, ""]
    rows = [(k, g) for k, g in groups.items() if len(g["ms"]) >= min_seconds]
    if not rows:
        out.append("None yet: the page saves its seconds on /reload or logout.")
        return "\n".join(out)
    # (Stormwind first: the case the line was made for; then by zone, mode, day.)
    rows.sort(key=lambda kg: (kg[0][0] or "", kg[0][1] != "Stormwind City", kg[0][1], kg[0][2], kg[0][3]))
    out.append("| Client | Zone | Mode | Day | ms a frame | median | 90th | % of frame | fps | Seconds | Version |")
    out.append("|---|---|---|---|---|---|---|---|---|---|---|")
    prev = {}
    for (c, zone, state, day), g in rows:
        ms = sorted(g["ms"])
        mean = sum(ms) / len(ms)
        app = sum(g["app"]) / len(g["app"])
        last = prev.get((c, zone, state))
        change = ""
        if last:
            pct = (mean - last) * 100 / last if last > 0 else 0
            if abs(mean - last) > 0.03 and abs(pct) > 15:
                change = " (%+.0f%%, %s)" % (pct, "higher" if pct > 0 else "lower")
        prev[(c, zone, state)] = mean
        out.append("| %s | %s | %s | %s | %.3f%s | %.3f | %.3f | %.1f%% | %.0f | %d | %s |" % (
            c, zone, STATE_NAMES.get(state, state), day, mean, change, ms[len(ms) // 2],
            ms[min(len(ms) - 1, int(len(ms) * 0.9))], sum(g["ms"]) * 100 / sum(g["app"]), 1000 / app, len(ms),
            ", ".join(g["versions"]) or "-"))
    return "\n".join(out)


# ---------------------------------------------------------------- source index

FUNC_RE = re.compile(r"^\s*(local\s+)?function\s+([\w.:]+)\s*\(", re.M)
ASSIGN_RE = re.compile(r"^\s*(ns(?:\.\w+)+)\s*=\s*(?:ns\.Profiled\([^,]+,\s*)?function\s*\(", re.M)
PROFILED_RE = re.compile(r"""ns\.Profiled\(\s*["']([^"']+)["']""")
PROFNAME_RE = re.compile(r"""ns\.ProfileName\(\s*([\w.]+)\s*,\s*["']([^"']+)["']""")


def lua_sources():
    files = []
    for root, dirs, names in os.walk(REPO):
        rel = os.path.relpath(root, REPO)
        parts = rel.replace("\\", "/").split("/")
        if parts[0] in (".git", "Tools", "Libs", "Release", "docs", ".claude"):
            dirs[:] = []
            continue
        for n in names:
            if n.endswith(".lua"):
                files.append(os.path.join(root, n))
    # (Sorted: the same answer on every disk, not os.walk's order.)
    return sorted(files, key=lambda f: os.path.relpath(f, REPO).replace("\\", "/"))


def strip_code(text):
    """Comments and strings blanked (same length, newlines kept) for scanning."""
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if text.startswith("--", i):
            m = re.match(r"--\[(=*)\[", text[i:])
            if m:
                close = "]" + m.group(1) + "]"
                j = text.find(close, i)
                j = n if j < 0 else j + len(close)
            else:
                j = text.find("\n", i)
                j = n if j < 0 else j
            out.append(re.sub(r"[^\n]", " ", text[i:j]))
            i = j
            continue
        m = re.match(r"\[(=*)\[", text[i:i + 10]) if c == "[" else None
        if m:
            close = "]" + m.group(1) + "]"
            j = text.find(close, i + 2)
            j = n if j < 0 else j + len(close)
            out.append(re.sub(r"[^\n]", " ", text[i:j]))
            i = j
            continue
        if c in "\"'":
            j = i + 1
            while j < n and text[j] != c and text[j] != "\n":
                j += 2 if text[j] == "\\" else 1
            j = min(n, j + 1)
            out.append(c + " " * (j - i - 2) + c if j - i >= 2 else text[i:j])
            i = j
            continue
        out.append(c)
        i += 1
    return "".join(out)


OPEN_RE = re.compile(r"\b(function|if|do|repeat|end|until)\b")


def body_end(clean, start):
    """Index just past the `end` that closes the function starting at start."""
    depth = 0
    for m in OPEN_RE.finditer(clean, start):
        w = m.group(1)
        if w in ("function", "if", "do", "repeat"):
            depth += 1
        else:
            depth -= 1
            if depth == 0:
                return m.end()
    return len(clean)


class Index:
    def __init__(self):
        self.defs = {}      # name -> [(file, line, start, end)]
        self.files = {}     # file -> (text, clean)
        self.labels = {}    # profiled label -> [(file, line)]
        self.locals_by_file = {}
        for path in lua_sources():
            try:
                with open(path, encoding="utf-8", errors="replace") as f:
                    text = f.read()
            except OSError:
                continue
            clean = strip_code(text)
            rel = os.path.relpath(path, REPO).replace("\\", "/")
            self.files[rel] = (text, clean)
            local_names = set()
            for m in FUNC_RE.finditer(clean):
                full = m.group(2)
                short = full.split(".")[-1].split(":")[-1]
                start = m.start(2) - len("function ") if True else m.start()
                start = clean.rfind("function", 0, m.end())
                end = body_end(clean, start)
                line = clean.count("\n", 0, m.start(2)) + 1
                for key in {full, short, "ns." + short if full.startswith("ns.") else full}:
                    self.defs.setdefault(key, []).append((rel, line, start, end))
                if m.group(1):
                    local_names.add(short)
            for m in ASSIGN_RE.finditer(clean):
                full = m.group(1)
                start = clean.find("function", m.start())
                end = body_end(clean, start)
                line = clean.count("\n", 0, m.start(1)) + 1
                self.defs.setdefault(full, []).append((rel, line, start, end))
                self.defs.setdefault(full.split(".")[-1], []).append((rel, line, start, end))
            for m in PROFILED_RE.finditer(text):
                line = text.count("\n", 0, m.start()) + 1
                self.labels.setdefault(m.group(1), []).append((rel, line))
                # (the function given to it, when inline: its body is the label's)
                fn_at = clean.find("function", m.end())
                nl = clean.find("\n", m.end())
                same_stmt = fn_at >= 0 and (fn_at < nl or nl < 0 or fn_at - m.end() < 40)
                if same_stmt and clean[m.end():fn_at].strip(" ,\t") == "":
                    end = body_end(clean, fn_at)
                    self.defs.setdefault(m.group(1), []).append((rel, line, fn_at, end))
                else:
                    arg = re.match(r"\s*,\s*([\w.]+)", clean[m.end():])
                    if arg:
                        self.labels.setdefault(m.group(1), []).append(("->", arg.group(1), rel, line))
            for m in PROFNAME_RE.finditer(text):
                line = text.count("\n", 0, m.start()) + 1
                self.labels.setdefault(m.group(2), []).append((rel, line))
                self.labels.setdefault(m.group(2), []).append(("->", m.group(1), rel, line))
            self.locals_by_file[rel] = local_names

    def find(self, name):
        """Definitions for a profiler row name ('ns.X', 'X', 'Update tick')."""
        seen, out = set(), []

        def add(d):
            if (d[0], d[1]) not in seen:
                seen.add((d[0], d[1]))
                out.append(d)
        # A label given a function by name (ns.Profiled("Vitals", Update)):
        # that function where the label is, not the first "Update" anywhere
        # (2026-11-28 audit: 17 of 107 labels traced to another file). An
        # ns.X: its own definition. A local: the nearest one above the label in
        # the label's file, else any in that file.
        for target in self.labels.get(name, []):
            if target[0] != "->" or len(target) < 4:
                continue
            arg, rel, line = target[1], target[2], target[3]
            if arg.startswith("ns."):
                for d in sorted(self.defs.get(arg, []), key=lambda d: (d[0].startswith("Dev/"), d[0], d[1])):
                    add(d)
                # (A field of a table on ns, ns.featureGate.Sync: the function
                # the table is built with, in the file that builds it.)
                parts = arg.split(".")
                if not self.defs.get(arg) and len(parts) == 3:
                    built = re.compile(r"ns\." + parts[1] + r"\s*=\s*\{[^}]*\b" + parts[2] + r"\s*=\s*(\w+)")
                    for f, (text, clean) in sorted(self.files.items()):
                        m = built.search(clean)
                        if m:
                            for d in self.defs.get(m.group(1), []):
                                if d[0] == f:
                                    add(d)
                continue
            short = arg.split(".")[-1]
            here = [d for d in self.defs.get(short, []) if d[0] == rel]
            above = [d for d in here if d[1] <= line]
            for d in sorted(above, key=lambda d: -d[1]) + sorted(here, key=lambda d: d[1]):
                add(d)
        keys = [name]
        if name.startswith("ns."):
            keys += [name[3:]]
        else:
            keys += ["ns." + name]
        for target in self.labels.get(name, []):
            if target[0] == "->":
                keys.append(target[1])
                keys.append(target[1].split(".")[-1])
        rest = []
        for k in keys:
            for d in self.defs.get(k, []):
                if (d[0], d[1]) not in seen and d not in rest:
                    rest.append(d)
        # (A Dev/ test's wrapper of the same name last: the real one first;
        # then by file and line, the same on every disk.)
        for d in sorted(rest, key=lambda d: (d[0].startswith("Dev/"), d[0], d[1])):
            add(d)
        if not out:
            for target in self.labels.get(name, []):
                if target[0] != "->":
                    out.append((target[0], target[1], None, None))
        return out


# Game calls that are known to cost (garbage, C round trips, secure work).
COSTLY_API = [
    "C_NamePlate.GetNamePlates", "C_NamePlate.GetNamePlateForUnit", "GetCVar", "SetCVar", "C_CVar.GetCVar",
    "C_CVar.SetCVar", "C_UnitAuras", "UnitAura", "AuraUtil", "C_QuestLog", "GetNumQuestLogEntries",
    "GetChildren", "GetRegions", "GetPoint", "GetNumPoints", "GetText", "GetStringWidth", "debugstack",
    "table.sort", "collectgarbage", "CreateFrame", "CreateTexture", "CreateFontString", "SetFont",
    "UnitGUID", "UnitName", "UnitIsUnit", "GetMouseFoci", "GetMouseFocus", "IsMouseOver", "GetCursorPosition",
    "C_Map", "C_Spell", "GetSpellInfo", "C_Item", "GetItemInfo", "C_Timer.After", "C_Timer.NewTimer",
    "SetPoint", "ClearAllPoints", "SetAlpha", "Show", "Hide", "SetShown", "issecretvalue", "pcall",
    "GetTime", "GetBuildInfo", "InCombatLockdown", "C_TooltipInfo", "GameTooltip",
]


def smells(clean, start, end):
    body = clean[start:end]
    inner = body[body.find("(") + 1:] if body else body
    found = {}

    def count(pattern):
        return len(re.findall(pattern, inner))

    found["lines"] = body.count("\n") + 1
    # (tables: "{" not part of a long string/comment, minus the empty-check
    # pattern `next(x)`)
    found["tables"] = count(r"(?<![\w\]\)])\{")
    found["closures"] = count(r"\bfunction\s*\(")
    found["strings"] = count(r"\.\.") + count(r":format\(") + count(r"string\.format") + count(r"tostring\(")
    found["loops"] = count(r"\bfor\b")
    found["pairs"] = count(r"\bpairs\(")
    found["settings"] = count(r"ns\.Setting\(") + count(r"ns\.db\.\w+")
    found["sorts"] = count(r"table\.sort|\bsort\(")
    found["wipes"] = count(r"\bwipe\(")
    nested = 0
    depth = 0
    for m in re.finditer(r"\b(for|while)\b|\bend\b|\b(function|if|repeat)\b|\buntil\b", inner):
        pass
    api = {}
    for name in COSTLY_API:
        c = len(re.findall(r"(?<![\w.])" + re.escape(name) + r"\b", inner))
        if not c and ":" not in name:
            c = len(re.findall(r":" + re.escape(name) + r"\(", inner)) if name[0].isupper() and "." not in name else 0
        if c:
            api[name] = c
    found["api"] = api
    calls = re.findall(r"(?<![\w.:])([A-Z]\w+)\s*\(", inner)
    found["local_calls"] = calls
    found["ns_calls"] = re.findall(r"\bns\.(\w+)\s*\(", inner)
    return found


# ---------------------------------------------------------------- analysis

def real_ms(rec):
    game = (rec.get("game") or {}).get("addon")
    overhead = 0.0
    if rec.get("deep"):
        calls = 0.0
        for s in rec.get("sections") or []:
            calls += s.get("calls", 0)
            for c in s.get("children") or []:
                calls += c.get("calls", 0)
        overhead = (rec.get("overhead") or 0) * calls
    measured = rec.get("total") or 0
    if game:
        return game - overhead, game, overhead
    return measured - overhead, None, overhead


def net_ms(row, rec):
    """A deep run's row without the profiler's wrappers: (net ms, wrapper ms).
    Every wrapped call run inside the row's calls has its whole wrapper inside
    the row's time (rows are flat: a part at any depth is listed straight under
    its section, so a section holds all of them, a part only those it ran
    itself). Its own wrapper is only partly inside its own time. Recordings
    from 2026-11-30 count both (Profiler.lua: nested, overheadIn); older ones:
    a section's nested taken as all its parts' calls, a part's as none, and
    its own wrapper counted whole. (Tools/perf/wrappertest.py: a synthetic
    recording against the truth.)"""
    if not rec.get("deep"):
        return row.get("ms", 0), 0.0
    per_call = rec.get("overhead") or 0
    inside = rec.get("overheadIn")
    inside = per_call if inside is None else inside
    nested = row.get("nested")
    if nested is None:
        nested = sum(c.get("calls", 0) for c in row.get("children") or []) if row.get("section") is None else 0
    wrappers = nested * per_call + row.get("calls", 0) * inside
    return max(0.0, row.get("ms", 0) - wrappers), wrappers


def settings_split(rec):
    """The untimed gap with our settings window open and closed, apart (ms a
    frame), or None for a recording made before 2026-12-07 (no "settings"):
    open, the game counts ~0.3 ms a frame no timer can, most of it drawing our
    page (/cine debug perf settingsopen, runs qd880 and qc9cb)."""
    s = rec.get("settings")
    if not isinstance(s, dict):
        return None
    out = {}
    for key in ("open", "closed"):
        side = s.get(key) or {}
        frames = side.get("frames") or 0
        game, ours = side.get("game"), side.get("ours")
        out[key] = {"frames": frames, "gap": (game - ours) if frames and game is not None and ours is not None
                    else None, "game": game}
    total = out["open"]["frames"] + out["closed"]["frames"]
    out["share"] = out["open"]["frames"] / total if total else 0.0
    return out


def settings_text(split):
    """One line for the report: where the untimed time fell."""
    if not split:
        return None
    if split["open"]["frames"] == 0:
        return "our settings window closed all through"
    def side(key):
        s = split[key]
        return "%.3f" % s["gap"] if s["gap"] is not None else "-"
    return ("our settings window open %.0f%% of frames: not timed %s ms a frame open, %s closed "
            "(open, most of it is the game drawing our page: no timer can see it)"
            % (split["share"] * 100, side("open"), side("closed")))


def untimed_gap(rec, game):
    """The game's figure minus the sections' (ms a frame): code no timer covers.
    In a deep run, a section's own wrapper is partly outside its time (and in
    the game's), so that part comes off; its parts' wrappers are inside the
    section times already, so they don't (before 2026-11-30 every wrapper came
    off, which hid real untimed code: wrappertest.py)."""
    gap = game - (rec.get("total") or 0)
    if not rec.get("deep"):
        return gap, 0.0
    per_call = rec.get("overhead") or 0
    inside = rec.get("overheadIn")
    outside = per_call - (inside if inside is not None else 0)
    wrappers = outside * sum(s.get("calls", 0) for s in rec.get("sections") or [])
    return gap - wrappers, wrappers


def rows(rec):
    """Every row with its section, deduplicating 'X' and 'ns.X' pairs (the
    step's own timer and the deep wrapper over the same call)."""
    out = []
    for s in rec.get("sections") or []:
        out.append(dict(s, section=None))
        seen = {}
        for c in s.get("children") or []:
            key = c["name"][3:] if c["name"].startswith("ns.") else c["name"]
            if key in seen:
                prev = seen[key]
                # keep the outer one (the larger time: the step timer includes the wrapper)
                if c.get("ms", 0) > prev.get("ms", 0):
                    prev.update(c)
                continue
            row = dict(c, section=s["name"])
            seen[key] = row
            out.append(row)
    return out


SLOW_RE = re.compile(r"at ([\d.]+) s: (.+?) ([\d.]+) ms, (in combat|out of combat), (CineMode|normal UI)"
                     r" \(fight (.+?)\)(?:, memory [-\d]+ KB: a collection ran in it)?: (.*)")


def slow_calls(rec):
    out = []
    in_slow = False
    for line in rec.get("lines") or []:
        if line.startswith("slow calls"):
            in_slow = True
            continue
        if in_slow:
            if not line.startswith("    "):
                break
            m = SLOW_RE.search(line)
            if not m:
                continue
            # (Since 2026-11-30 the line ends with " ; own: X 2.1, Y 0.9": each
            # one's time no part in it covers, the section's too: Profiler.lua
            # SlowOwn, from each part's start and end.)
            listed, _, own_text = m.group(7).partition(" ; own: ")

            def pairs(text):
                out_pairs = []
                for p in text.split(", "):
                    pm = re.match(r"(.+) ([\d.]+)$", p)
                    if pm:
                        out_pairs.append((pm.group(1), float(pm.group(2))))
                return out_pairs
            out.append({"at": float(m.group(1)), "section": m.group(2), "ms": float(m.group(3)),
                        "combat": m.group(4) == "in combat", "mode": m.group(5), "fight": m.group(6),
                        "gc": "collection ran" in line, "parts": pairs(listed),
                        "own": pairs(own_text) if own_text else None})
    return out


OWNER_RE = re.compile(r"^    (.+): (\d+) frames \((\d+) over 16 ms\), average ([\d.]+) ms, worst ([\d.]+) ms$")


def spike_owners(rec):
    """Frames over 5 ms by owner (Profiler.lua, since 2026-12-03): {"ours": [...],
    "game": [...], "frames": [lines]}, each owner {name, n, over16, avg, worst}."""
    out = {"ours": [], "game": [], "frames": []}
    block = None
    for line in rec.get("lines") or []:
        if line.startswith("frames over 5 ms by owner, ours"):
            block = "ours"
            continue
        if line.startswith("frames over 5 ms by owner, the game's"):
            block = "game"
            continue
        if line.startswith("frames over 5 ms, slowest first"):
            block = "frames"
            continue
        if not line.startswith("    "):
            block = None
            continue
        if block == "frames":
            out["frames"].append(line.strip())
        elif block:
            m = OWNER_RE.match(line)
            if m:
                out[block].append({"name": m.group(1), "n": int(m.group(2)), "over16": int(m.group(3)),
                                   "avg": float(m.group(4)), "worst": float(m.group(5))})
    return out


def game_spikes(rec):
    for line in rec.get("lines") or []:
        m = re.search(r"Over1Ms (\d+), Over5Ms (\d+), Over10Ms (\d+)", line)
        if m:
            return tuple(int(x) for x in m.groups())
    return None


def counts(rec):
    """count lines as a frame's share; from the total when the line has one
    (since 2026-11-30: a rare count read 0.000 a frame)."""
    out = {}
    frames = (rec.get("fps") or 0) * (rec.get("seconds") or 0)
    for line in rec.get("lines") or []:
        m = re.match(r"count (.+): ([\d.]+) a frame(?: \((\d+) in all\))?", line)
        if m:
            out[m.group(1)] = int(m.group(3)) / frames if m.group(3) and frames > 0 else float(m.group(2))
    return out


def fight_share(rec):
    """Share of the run's frames in a fight or its Calm Timer, from the
    profiler's counts (ns.SlowChecks' reasons), or None where not counted."""
    # (Out of CineMode the checks aren't asked every frame: the share is of
    # the frames they were asked on, all their reasons together.)
    c = counts(rec)
    keys = ("slow checks off: in a fight", "slow checks off: Calm Timer")
    asked = sum(v for k, v in c.items() if k.startswith("slow checks "))
    if asked <= 0:
        return None
    return sum(c.get(k, 0) for k in keys) / asked


MANY_PLATES = 20  # over this: the "20+ plates" kind, and "many plates" in coverage


def fights_of(rec):
    """"fights" or "calm": by the share of frames in a fight (or its Calm
    Timer), not the start: a run that starts calm and fights half the time is
    a fight run. Recordings without the counts: by the start. (One word for
    both: 2026-11-28 audit A7, older ones read "fight", newer "fights", and
    were never compared.)"""
    share = fight_share(rec)
    if share is None:
        return "fights" if (rec.get("start") or {}).get("combat") else "calm"
    return "fights" if share >= 0.15 else "calm"


def plates_of(rec):
    return max((rec.get("start") or {}).get("plates", 0), (rec.get("end") or {}).get("plates", 0))


def kind_of(rec):
    """A recording's kind, to compare like with like. Fights: fights_of.
    Place from the start."""
    st = rec.get("start") or {}
    plates = plates_of(rec)
    band = "0-5 plates" if plates <= 5 else ("6-20 plates" if plates <= MANY_PLATES else "20+ plates")
    # (Deep and normal runs apart: a deep one's figures carry its wrappers.)
    return "%s | %s | %s | %s | %s | %s | %s" % (rec.get("client"), "deep" if rec.get("deep") else "normal",
                                                 st.get("mode", "?"), fights_of(rec), st.get("place", "?"),
                                                 st.get("group", "?"), band)


HIDDEN_MS = 2.0  # a slow call's time no timer explains, worth naming


def slow_hidden(s):
    """[(name, ms)] of a slow call's time that no timed part explains.
    Recordings since 2026-11-30 say it (" ; own:", from each part's start and
    end): the section's own and each part's own. Older ones list parts flat,
    with nothing on what holds what, so only the least that's sure, and only
    when every part over 0.5 ms is listed (fewer than 5): the section's own,
    its ms minus all of them (parts inside others make it more, never less);
    and the biggest part's, minus every other part. (2026-11-28 audit A5:
    siblings were taken as its parts, and the section's own never named.)"""
    if s.get("own") is not None:
        return [(name, ms) for name, ms in s["own"] if ms >= HIDDEN_MS]
    parts = {}
    for pname, pms in s["parts"]:
        key = pname[3:] if pname.startswith("ns.") else pname
        parts[key] = max(parts.get(key, 0), pms)
    out = []
    if len(s["parts"]) >= 5:
        return out
    least = s["ms"] - sum(pms for _, pms in s["parts"])
    if least >= HIDDEN_MS:
        out.append((s["section"], least))
    ordered = sorted(parts.items(), key=lambda kv: -kv[1])
    if ordered:
        top_name, top_ms = ordered[0]
        least = top_ms - sum(v for _, v in ordered[1:])
        if least >= HIDDEN_MS:
            out.append((top_name, least))
    return out


class Issue:
    def __init__(self, kind, name, score, headline, detail, row=None, section=None):
        self.kind, self.name, self.score = kind, name, score
        self.headline, self.detail = headline, detail
        self.row, self.section = row, section
        self.defs, self.smell, self.tries = [], None, []


def analyze(rec, history, index, top):
    frames_per_s = rec.get("fps") or 60
    frame_ms = rec.get("frameMs") or 16.7
    real, game, overhead = real_ms(rec)
    deep = rec.get("deep")
    per_call_cost = (rec.get("overhead") or 0) if deep else 0
    issues = []
    all_rows = rows(rec)
    by_name = {}
    for r in all_rows:
        by_name.setdefault(r["name"], []).append(r)

    for r in all_rows:
        name = r["name"]
        ms = r.get("ms", 0)
        calls = r.get("calls", 0)
        avg = r.get("average", 0)
        worst = r.get("worst", 0)
        kb = r.get("kb", 0)
        net, own_overhead = net_ms(r, rec)
        where = r["section"] and ("under " + r["section"]) or "section"
        # Steady cost: what it takes off every frame.
        if net >= 0.02:
            issues.append(Issue("steady", name, net,
                                "%.3f ms a frame (%s)" % (net, where),
                                "%.2f calls a frame, %.4f ms a call%s" % (
                                    calls, avg, ", ~%.3f a frame taken off for the profiler's wrappers" % own_overhead
                                    if own_overhead > 0.002 else ""), r, r["section"]))
        total_calls = calls * frames_per_s * (rec.get("seconds") or 0)
        # One-offs (opening settings, a first build): listed apart, not ranked
        # with what costs every frame.
        if avg >= 1.0 and 0 < total_calls < 5:
            issues.append(Issue("oneoff", name, 0.0, "%.1f ms, %d call(s) in the run" % (avg, round(total_calls)),
                                "a one-off: matters only if it lands in play (a fight, a login burst)",
                                r, r["section"]))
        # (Deep runs: a loop over many rows calls wrapped ns functions per row,
        # ~1.5 us each, so a part like that reads several times its real cost.)
        # Hitches: each call over a millisecond is a visible bump.
        elif avg >= 1.0 and calls > 0:
            per_s = calls * frames_per_s
            issues.append(Issue("hitch", name, (avg - 1.0) * per_s / frames_per_s + avg / 10,
                                "%.2f ms a call, %.1f calls a second (worst %.2f)" % (avg, per_s, worst),
                                "every call is a long frame: split it over frames, or do less per call",
                                r, r["section"]))
        elif worst >= 5.0 and avg < 1.0:
            issues.append(Issue("spike", name, worst / 20,
                                "worst %.2f ms against %.3f average" % (worst, avg),
                                "a rare path is %dx the normal one: find what that call did" % (worst / max(avg, 0.001)),
                                r, r["section"]))
        # Garbage: collection runs in proportion to it. A section's own: its
        # KB minus its parts' (parts can sit in each other, so this is the
        # least it makes itself; 2026-11-28 audit A6: a section with any part
        # was never flagged).
        own_kb = kb
        if r["section"] is None and r.get("children"):
            own_kb = kb - sum(c.get("kb", 0) for c in r["children"])
        if own_kb >= 2.0:
            issues.append(Issue("garbage", name, own_kb / 20, "%.1f KB a second%s" % (
                                    own_kb, " of its own (%.1f with its parts)" % kb if own_kb != kb else ""),
                                "%.2f KB a call" % (own_kb / max(calls * frames_per_s, 0.001)), r, r["section"]))
        # Called too often: per-call costs add up, and the answer rarely changes.
        if calls >= 3 and avg < 0.01 and r["section"] is not None:
            issues.append(Issue("chatty", name, calls * max(avg, per_call_cost) / 2,
                                "%.1f calls a frame (%.0f a second)" % (calls, calls * frames_per_s),
                                "cheap alone; worth one answer a frame (or per change) if its inputs hold",
                                r, r["section"]))

    # Hidden time: slow calls whose timed parts don't add up.
    slows = slow_calls(rec)
    for s in slows:
        for hname, hidden in slow_hidden(s):
            issues.append(Issue("hidden", hname, hidden / 2,
                                "%.1f ms of a %.1f ms slow call no timer below it explains (at %.1f s, %s, %s%s)"
                                % (hidden, s["ms"], s["at"], "fight" if s["combat"] else "calm", s["mode"],
                                   ", a collection ran in it" if s["gc"] else ""),
                                "its local functions aren't timed: name them (ns.ProfileName) or time the "
                                "branches, then record again", None, s["section"]))
    # Unwrapped time: the game sees more than the timers.
    if game is not None:
        real_gap, gap_wrappers = untimed_gap(rec, game)
        if real_gap > 0.08:
            issues.append(Issue("unwrapped", "(not timed)", real_gap,
                                "%.3f ms a frame the game counts that no timer covers%s" % (
                                    real_gap, " (after the sections' own wrappers, %.3f)" % gap_wrappers
                                    if deep else ""),
                                settings_text(settings_split(rec)) if (settings_split(rec) or {}).get("share")
                                else "events, hooks and scripts not wrapped with ns.Profiled", None, None))

    # Against earlier recordings of the same kind.
    kind = kind_of(rec)
    same = [h for h in history if kind_of(h) == kind and h.get("finished") != rec.get("finished")
            and (h.get("finished") or 0) < (rec.get("finished") or 0)]
    trend = None
    if same:
        prev = max(same, key=lambda h: h.get("finished") or 0)
        prev_real = real_ms(prev)[0]
        trend = (prev, prev_real)
        # (By section and name: a part of the same name under another
        # section is another row. 2026-11-28 audit A4.)
        def row_key(r):
            return r["section"], r["name"][3:] if r["name"].startswith("ns.") else r["name"]
        prev_rows = {row_key(r): r for r in rows(prev)}
        # (Compared by ms a second, the work done: the same work over fewer
        # frames reads more a frame. 2026-11-30: a run at 78 fps read +0.13 ms
        # a frame on the tick against one at 113 fps, 32.7 vs 32.9 ms a
        # second. Shown as ms a frame at this run's fps.)
        fps_now, fps_prev = rec.get("fps") or 60, prev.get("fps") or 60
        for r in all_rows:
            p = prev_rows.get(row_key(r))
            if not p:
                continue
            now_s, prev_s = r.get("ms", 0) * fps_now, p.get("ms", 0) * fps_prev
            d = (now_s - prev_s) / fps_now
            dkb = r.get("kb", 0) - p.get("kb", 0)
            if d >= 0.02 or (d >= 0.01 and now_s > 2 * prev_s):
                issues.append(Issue("regression", r["name"], d * 2,
                                    "+%.3f ms a frame at this run's fps since %s (%.1f -> %.1f ms a second)" % (
                                        d, stamp(prev.get("finished")), prev_s, now_s),
                                    "same kind of recording: look at what changed in it", r, r["section"]))
            if dkb >= 5:
                issues.append(Issue("regression", r["name"], dkb / 20,
                                    "+%.1f KB a second since %s" % (dkb, stamp(prev.get("finished"))),
                                    "more garbage than the last recording of this kind", r, r["section"]))

    # Merge issues of the same name into one, keep the kinds.
    merged = {}
    for i in issues:
        key = i.name[3:] if i.name.startswith("ns.") else i.name
        m = merged.get(key)
        if not m:
            merged[key] = m = {"name": i.name, "score": 0.0, "issues": [], "section": i.section}
        m["score"] += i.score
        m["issues"].append(i)
    oneoffs = [m for m in merged.values() if all(i.kind == "oneoff" for i in m["issues"])]
    ranked = sorted((m for m in merged.values() if m not in oneoffs), key=lambda m: -m["score"])
    oneoffs.sort(key=lambda m: -m["issues"][0].row.get("average", 0))

    # Source and what to try for the top ones.
    for m in ranked[:top]:
        m["defs"] = index.find(m["name"]) if m["name"] != "(not timed)" else []
        m["smell"] = None
        for d in m["defs"]:
            if d[2] is not None:
                text, clean = index.files[d[0]]
                m["smell"] = smells(clean, d[2], d[3])
                m["smell"]["file"], m["smell"]["line"] = d[0], d[1]
                # the local functions it calls (time that hides from the profiler)
                locs = index.locals_by_file.get(d[0], set())
                m["smell"]["untimed_locals"] = sorted({c for c in m["smell"]["local_calls"] if c in locs})
                break
        m["tries"] = suggestions(m, rec)
    for m in oneoffs:
        m["defs"] = index.find(m["name"])
    return {"real": real, "game": game, "overhead": overhead, "frame_ms": frame_ms, "ranked": ranked,
            "oneoffs": oneoffs,
            "slows": slows, "trend": trend, "kind": kind, "spikes": game_spikes(rec), "counts": counts(rec),
            "owners": spike_owners(rec)}


def suggestions(m, rec):
    kinds = {i.kind for i in m["issues"]}
    s = m.get("smell") or {}
    api = s.get("api") or {}
    tries = []
    row = next((i.row for i in m["issues"] if i.row), None) or {}
    calls = row.get("calls", 0)
    if "hitch" in kinds:
        tries.append("Spread it: do a slice a frame (a cursor over the list, like ns.plates.RollStep), "
                     "or a coroutine with a ms budget (the settings builder's 3 ms a frame).")
        if s.get("loops", 0) >= 2:
            tries.append("It loops %d times in its body: find the loop over the biggest list (managed frames, "
                         "plates, children) and only visit what changed (dirty set from events)." % s["loops"])
    if "spike" in kinds:
        tries.append("Find the rare branch: the worst call is far above the average. Usual suspects: a first build, "
                     "a cache miss after an event, a list rebuilt from scratch. Warm it out of the hot path.")
    if "hidden" in kinds:
        locs = s.get("untimed_locals") or []
        tries.append("Time its parts: wrap %s with ns.Profiled/ns.ProfileName and record again; the slow call line "
                     "will then name the culprit." % (", ".join(locs[:8]) if locs else "its local helpers"))
    if "garbage" in kinds:
        if s.get("tables"):
            tries.append("%d table constructor(s) in its body: hoist constants to file level, reuse a scratch table "
                         "(wipe it), or return several values instead of a table." % s["tables"])
        if s.get("closures"):
            tries.append("%d closure(s) made per call: move them out as file-level functions taking arguments "
                         "(sort comparators especially)." % s["closures"])
        if s.get("strings"):
            tries.append("%d string build(s) (.., format, tostring): cache keys per input, or skip building "
                         "text unless a log line will use it." % s["strings"])
        if not (s.get("tables") or s.get("closures") or s.get("strings")):
            tries.append("No table/closure/string in its own body: the garbage is in what it calls "
                         "(game API returning tables, or helpers): check the children rows and the API list.")
    if "chatty" in kinds:
        tries.append("Called %.1f times a frame: cache the answer for the frame (stamp with the frame counter) "
                     "or until the event that changes it, and let callers read the cached value." % calls)
    if "steady" in kinds and not ({"hitch", "chatty"} & kinds):
        if s.get("settings", 0) >= 4:
            tries.append("%d setting reads per call: read them once into locals when settings change "
                         "(ns.OnSettingChanged style) instead of every call." % s["settings"])
        tries.append("Ask whether it must run every frame: an event, a pace (ns.Pace) or 'only while moving' gate "
                     "may cover it; see what its inputs are and when they change.")
    if "regression" in kinds:
        tries.append("It grew since the last recording of this kind: `git log -L` on its function, or diff "
                     "the files it calls, from that date.")
    if "unwrapped" in kinds:
        tries.append("Wrap the remaining OnUpdate/event handlers with ns.Profiled (look for SetScript(\"OnEvent\" "
                     "and ns.SetOnUpdate without it) so the time has a name.")
    heavy = [a for a in api if a in ("C_NamePlate.GetNamePlates", "GetChildren", "GetRegions", "debugstack",
                                     "table.sort", "C_UnitAuras", "C_QuestLog", "GetCVar", "C_CVar.GetCVar",
                                     "C_TooltipInfo", "CreateFrame")]
    if heavy:
        tries.append("Costly game calls in its body: %s. Each makes tables or crosses into C; cache the result "
                     "until its event (NAME_PLATE_UNIT_ADDED, CVAR_UPDATE, QUEST_LOG_UPDATE...)."
                     % ", ".join("%s x%d" % (a, api[a]) for a in heavy))
    return tries


# ---------------------------------------------------------------- coverage

def coverage(history, latest):
    """Which kinds of recording we have, and which are missing."""
    have = {}
    for h in history + latest:
        st = h.get("start") or {}
        # (Fights and plates as kind_of reads them: 2026-11-28 audit A7.)
        have.setdefault(h.get("client"), set()).add((
            fights_of(h),
            st.get("group", "solo") if st.get("group") in ("party", "raid") else "solo",
            "many plates" if plates_of(h) > MANY_PLATES else "few plates",
            st.get("mode", "?")))
    wanted = [("fights", "solo", "few plates", "CineMode"), ("fights", "party", "many plates", "CineMode"),
              ("calm", "solo", "many plates", "CineMode"), ("calm", "solo", "few plates", "normal UI"),
              ("fights", "solo", "few plates", "normal UI")]
    missing = {}
    for client in ("forever", "retail"):
        got = have.get(client, set())
        missing[client] = [w for w in wanted if w not in got]
    return have, missing


# ---------------------------------------------------------------- report


def stamp(t):
    try:
        return time.strftime("%Y-%m-%d %H:%M", time.localtime(int(t)))
    except (TypeError, ValueError, OSError):
        return "?"


def report(rec, res, cov_missing, top):
    out = []
    add = out.append
    st = rec.get("start") or {}
    add("# Cinematic performance report: %s, %s" % (rec["client"], stamp(rec.get("finished"))))
    add("")
    add("Recording: %s%.0f s, %.0f fps (%.2f ms a frame), %s." % (
        "deep, " if rec.get("deep") else "", rec.get("seconds", 0), rec.get("fps", 0), res["frame_ms"],
        rec.get("startState")))
    add("Kind: `%s`" % res["kind"])
    share = fight_share(rec)
    if share is not None:
        add("In a fight or its Calm Timer: %.0f%% of frames." % (share * 100))
    sl = rec.get("since_login")
    if sl is not None and sl < LOGIN_SETTLE:
        add("")
        add("**Started %d s after a /reload or login**: the login builds (settings slots and pages made ahead, "
            "one step a frame) may still run and read high (ns.SettingSlot, ns.MarkRowDefault, ns.ApplyModules "
            "rows). For steady figures, record %d s or more after one." % (sl, LOGIN_SETTLE))
    add("")
    add("## Headline")
    add("")
    real = res["real"]
    add("- **Real cost: %.3f ms a frame** (%.1f%% of the frame)%s." % (
        real, real * 100 / res["frame_ms"] if res["frame_ms"] else 0,
        "; game figure %.3f minus profiler wrapper %.3f" % (res["game"], res["overhead"])
        if res["game"] is not None else "; no game figure on this client"))
    st = settings_text(settings_split(rec))
    if st:
        add("- Not timed, by the settings window: %s." % st)
    add("- Garbage: %.1f KB a second." % (rec.get("kb") or 0))
    sp = res["spikes"]
    if sp:
        frames = (rec.get("seconds") or 0) * (rec.get("fps") or 0)
        add("- Our frames over 1 / 5 / 10 ms (game's count): %d / %d / %d of %d (%.1f%% over 5)." % (
            sp[0], sp[1], sp[2], frames, sp[1] * 100 / frames if frames else 0))
    add("- Worst measured frame: %.2f ms." % (rec.get("worst") or 0))
    rank = addon_rank(rec.get("addons"))
    if rank:
        add("")
        add("## Among your addons (the game's own figures)")
        add("")
        out.extend(rank)
        add("")
    if res["trend"]:
        prev, prev_real = res["trend"]
        fps_now, fps_prev = rec.get("fps") or 60, prev.get("fps") or 60
        add("- Last recording of this kind (%s): %.3f ms a frame at %.0f fps (%.1f ms a second), %.1f KB/s -> now "
            "%+.3f ms a frame at %.0f fps (%+.1f ms a second), %+.1f KB/s." % (
                stamp(prev.get("finished")), prev_real, fps_prev, prev_real * fps_prev, prev.get("kb") or 0,
                real - prev_real, fps_now, real * fps_now - prev_real * fps_prev,
                (rec.get("kb") or 0) - (prev.get("kb") or 0)))
        warn = addon_set_warning(rec, prev)
        if warn:
            add(warn)
    else:
        add("- No earlier recording of this kind in Tools/perf/history yet.")
    smp = rec.get("samples")
    if smp:
        add("- Per-second graph (%d s): mean %.3f, p90 %.3f, p99 %.3f, max %.3f ms a frame." % (
            smp["count"], smp["mean"], smp["p90"], smp["p99"], smp["max"]))
        # (By what you did, CineMode out of fights: the walk and turn against standing, 2026-12-06.)
        by_doing = smp.get("by_doing") or {}
        if by_doing:
            add("- By what you did (CineMode, out of fights; each second's game figure, ms a frame):")
            for word in DOING_ORDER:
                d = by_doing.get(word)
                if d:
                    add("    - %s: %d s, mean %.3f, p90 %.3f, worst %.3f" % (word, d["n"], d["mean"], d["p90"], d["max"]))
        else:
            add("- By what you did: not in this recording (ProfilerPage.lua marks it since 2026-12-06).")
        # (The worst seconds with their time: in the recording's window or before it, and what was going on.)
        secs = [x for x in (smp.get("seconds") or []) if isinstance(x[1], (int, float))]
        fin, length = rec.get("finished"), rec.get("seconds") or 0
        if secs and secs[0][0] is not None:
            add("- Worst seconds (the game's figure, ms a frame):")
            for x in sorted(secs, key=lambda x: -x[1])[:6]:
                t = x[0]
                inside = (fin is not None and t is not None and fin - length - 1 <= t <= fin + 1)
                fps = (" %.0f fps," % (1000.0 / x[2])) if x[2] else ""
                add("    - %s: %.3f,%s %s, %s, %s" % (
                    time.strftime("%H:%M:%S", time.localtime(int(t))) if t else "?", x[1], fps,
                    STATE_NAMES.get(x[3], str(x[3])), doing_word(x[4]) if x[4] is not None else "doing not marked",
                    "in the recording" if inside else "outside the recording"))
    if rec.get("digest"):
        add("")
        add("Digest:")
        add("")
        for line in rec["digest"]:
            if not str(line).startswith("minute "):
                add("    " + str(line))
    add("")
    add("## Biggest issues")
    add("")
    if rec.get("deep"):
        add("Deep recording: every ns function is wrapped (~%.1f us a call), so loops over many rows (the combat "
            "list's rows, the frames pass's entries) read several times their real cost, and so do their "
            "spikes. Confirm a spike with a normal run (`/cine profiler 120`) before fixing it." % (
                (rec.get("overhead") or 0) * 1000))
        add("")
    add("Score = rough ms a frame it costs or could save (hitches and garbage weighted up). "
        "Rows named both `X` and `ns.X` are one call.")
    add("")
    for n, m in enumerate(res["ranked"][:top], 1):
        add("### %d. %s  (score %.3f)" % (n, m["name"], m["score"]))
        add("")
        for i in m["issues"]:
            add("- **%s**: %s. %s" % (i.kind, i.headline, i.detail))
        s = m.get("smell")
        if s:
            add("- Source: `%s:%d` (%d lines). Body: %d tables, %d closures, %d string builds, %d loops "
                "(%d pairs), %d setting reads, %d sorts." % (
                    s["file"], s["line"], s["lines"], s["tables"], s["closures"], s["strings"], s["loops"],
                    s["pairs"], s["settings"], s["sorts"]))
            if s["api"]:
                add("- Game calls: %s." % ", ".join("%s x%d" % kv for kv in sorted(s["api"].items(),
                                                                                    key=lambda kv: -kv[1])))
            if s.get("untimed_locals"):
                add("- Untimed local helpers it calls: %s." % ", ".join(s["untimed_locals"][:12]))
            nsc = sorted(set(s["ns_calls"]))
            if nsc:
                add("- ns calls: %s." % ", ".join(nsc[:16]))
        elif m.get("defs"):
            add("- Source: %s" % ", ".join("`%s:%d`" % (d[0], d[1]) for d in m["defs"][:3]))
        elif m["name"] != "(not timed)":
            add("- Source: not found by name (a label: grep `ns.Profiled(\"%s\"`)." % m["name"])
        if m.get("tries"):
            add("- Try:")
            for t in m["tries"]:
                add("    - " + t)
        add("")
    if res["oneoffs"]:
        add("## One-off long calls")
        add("")
        for m in res["oneoffs"][:12]:
            i = m["issues"][0]
            src = ", ".join("`%s:%d`" % (d[0], d[1]) for d in m.get("defs", [])[:2])
            add("- %s: %s%s" % (m["name"], i.headline, " (%s)" % src if src else ""))
        add("")
    if res["slows"]:
        add("## Slow calls (over 8 ms)")
        add("")
        for s in res["slows"]:
            add("- at %.1f s, %s %.1f ms (%s, %s%s): %s" % (
                s["at"], s["section"], s["ms"], "fight" if s["combat"] else "calm", s["mode"],
                ", GC ran" if s["gc"] else "", ", ".join("%s %.1f" % p for p in s["parts"]) or "no timed parts"))
        add("")
    owners = res.get("owners") or {}
    if owners.get("ours") or owners.get("game"):
        add("## Frames over 5 ms by owner")
        add("")
        for key, label in (("game", "The game's figure (what its meter counts)"), ("ours", "Our timers' figure")):
            if owners.get(key):
                add("%s:" % label)
                add("")
                for o in owners[key]:
                    add("- %s: %d frames (%d over 16 ms), average %.1f ms, worst %.1f ms" % (
                        o["name"], o["n"], o["over16"], o["avg"], o["worst"]))
                add("")
        if owners.get("frames"):
            add("Worst frames:")
            add("")
            for f in owners["frames"]:
                add("- " + f)
            add("")
    if res["counts"]:
        add("## Counts")
        add("")
        for k, v in sorted(res["counts"].items()):
            add("- %s: %.3f a frame" % (k, v))
        add("")
    add("## Recordings still missing")
    add("")
    add("Each finds costs the others can't (fights wake Vitals and plates; parties bring frames; "
        "40 plates bring the plate passes).")
    add("")
    for client, miss in cov_missing.items():
        if miss:
            add("- %s: %s" % (client, "; ".join("%s / %s / %s / %s" % w for w in miss)))
        else:
            add("- %s: all kinds recorded." % client)
    add("")
    add("Record: `/cine profiler 120 deep` (the user plays as usual; the run saves on /reload or logout).")
    return "\n".join(out)


def bench_unlike(now, prev):
    """What makes two /cine debug perf runs of a step not like for like (the
    game build, CineMode, how many frames we fade, how many plates), as short
    texts; [] when they compare. A field an older run didn't save isn't
    checked. (2026-11-28 audit A8: any two were compared.)"""
    out = []
    # (The plate setup, Dev/TestKit.lua's r:PlateSetup: crowd or yours,
    # never compared across; runs before 2026-12-03 saved none and compare
    # with nothing that has one. And within one setup, the settings: a
    # crowd's max distance the game capped differently.)
    a, b = prev.get("plateSetup"), now.get("plateSetup")
    if a != b:
        out.append("plate setup %s vs %s" % (a or "unknown", b or "unknown"))
    elif a and prev.get("plateSettings") != now.get("plateSettings"):
        out.append("plate settings differ (%s)" % a)
    for key, what in (("build", "build"), ("inCine", "CineMode"), ("zone", "zone")):
        if now.get(key) is not None and prev.get(key) is not None and now[key] != prev[key]:
            out.append("%s %s vs %s" % (what, prev[key], now[key]))
    for key, what, near in (("plates", "plates", 2), ("managed", "faded frames", 5)):
        a, b = prev.get(key), now.get(key)
        if a is not None and b is not None and abs(a - b) > max(near, 0.25 * max(a, b)):
            out.append("%s %d vs %d" % (what, a, b))
    return out


def bench_report(runs):
    """/cine debug perf (Dev/PerfTest.lua) results: each step's latest run on
    each client against its run before, with the parts of the slowest."""
    out = ["## Benchmarks (/cine debug perf)", ""]
    if not runs:
        out.append("None yet: `/cine debug perf` (stand still; about a minute, nothing to do).")
        return "\n".join(out)
    by = {}
    for r in runs:
        if isinstance(r, dict) and r.get("step"):
            by.setdefault((r.get("client"), r["step"]), []).append(r)
    # (Change by the median too: one rare slow call, a cache rebuilt, moves
    # the average of 60 a lot and the median not at all.)
    out.append("| Client | Step | Now (ms a call) | p50 | p95 | Worst | KB a call | Before | Change | Median change |")
    out.append("|---|---|---|---|---|---|---|---|---|---|")
    lives = []
    for (client, step), rs in sorted(by.items(), key=lambda kv: (kv[0][0] or "", kv[0][1])):
        rs.sort(key=lambda r: r.get("at") or 0)
        now = rs[-1]
        if step == "questlive":
            lives.append((client, now))
            continue
        # (The latest earlier run like this one; else the latest, marked.)
        earlier = rs[:-1]
        like = [r for r in earlier if not bench_unlike(now, r)]
        prev = like[-1] if like else (earlier[-1] if earlier else None)
        unlike = bench_unlike(now, prev) if prev else []
        change = ""
        if prev and prev.get("avg"):
            pct = (now.get("avg", 0) - prev["avg"]) * 100 / prev["avg"]
            change = "%+.0f%%" % pct + (" (slower)" if pct > 15 else " (faster)" if pct < -15 else "")
        if unlike:
            change = "not like for like: %s" % ", ".join(unlike)
        median = ""
        if prev and prev.get("p50") and not unlike:
            mp = (now.get("p50", 0) - prev["p50"]) * 100 / prev["p50"]
            median = "%+.0f%%" % mp + (" (slower)" if mp > 15 else " (faster)" if mp < -15 else "")
        out.append("| %s | %s | %.3f | %.3f | %.3f | %.2f | %.2f | %s | %s | %s |" % (
            client, now.get("label", step), now.get("avg", 0), now.get("p50", 0), now.get("p95", 0),
            now.get("worst", 0), now.get("kbCall", 0),
            "%.3f (%s)" % (prev["avg"], stamp(prev.get("at"))) if prev and prev.get("avg") is not None
            else "-", change, median))
    for client, now in lives:
        out.append("")
        out.append("Quest walk held 10 s (%s, %s): %.0f passes (%.0f settled), the tracker walked %s and skipped %s; "
                   "the game put %.0f parts' alpha back, %.0f set, %.0f already so." % (
                       client, stamp(now.get("at")), now.get("walks", 0), now.get("settledWalks", 0),
                       "%.0f" % now["walked"] if "walked" in now else "?",
                       "%.0f" % now["skipped"] if "skipped" in now else "?", now.get("gameChanged", 0),
                       now.get("set", 0), now.get("alreadySo", 0)))
    slow = [rs[-1] for rs in by.values() if rs[-1].get("parts")]
    for r in sorted(slow, key=lambda r: -(r.get("avg") or 0))[:3]:
        out.append("")
        out.append("Parts of %s (%s):" % (r.get("label"), r.get("client")))
        for part in r["parts"][:8]:
            out.append("- %s: %.3f ms a %s, worst %.2f" % (part.get("name"), part.get("average") or 0,
                                                          "frame" if r.get("step") == "standing" else "call",
                                                          part.get("worst") or 0))
    return "\n".join(out)


def source_check():
    """Every ns.Profiled / ns.ProfileName label traced to its own file (or, for a
    function passed as ns.X, the file defining ns.X), the same whatever order
    the files are read in."""
    bad = []
    index = Index()
    real = lua_sources
    try:
        globals()["lua_sources"] = lambda: list(reversed(real()))
        backwards = Index()
    finally:
        globals()["lua_sources"] = real
    for label, targets in sorted(index.labels.items()):
        own = {t[0] for t in targets if t[0] != "->"}
        for t in targets:
            if t[0] == "->" and t[1].startswith("ns."):
                own |= {d[0] for d in index.defs.get(t[1], [])}
                # (ns.A.B: the file that builds ns.A.)
                parts = t[1].split(".")
                if len(parts) == 3:
                    own |= {f for f, (text, clean) in index.files.items()
                            if re.search(r"ns\." + parts[1] + r"\s*=\s*\{", clean)}
        found = index.find(label)
        if not found or found[0][0] not in own:
            bad.append("source of %r: %s, not in %s" % (label, found[0][:2] if found else None, sorted(own)))
        again = backwards.find(label)
        if [d[:2] for d in again] != [d[:2] for d in found]:
            bad.append("source of %r depends on the file order: %s / %s" % (
                label, found[0][:2] if found else None, again[0][:2] if again else None))
    if len(index.labels) < 50:
        bad.append("only %d labels found" % len(index.labels))
    return bad


def login_check():
    """since_login: a recording's start, not its stop; the Profiler page's button; the saved figure first."""
    bad = []
    session = "10:00:00 session: ---- Cinematic"
    cases = [
        ("command, then its stop", [session, "10:01:00 cmd: /cine profiler 120", "10:03:10 cmd: /cine profiler stop"],
         {}, 60),
        ("the page's button", [session, "10:00:40 CPU recording for 120 seconds: play as usual."], {}, 40),
        ("the page's button, deep", [session, "10:02:00 Detailed CPU recording for 60 seconds: play as usual."], {},
         120),
        ("saved with the recording", [], {"sinceLogin": 42.5}, 42.5),
        ("saved beats the log", [session, "10:09:00 cmd: /cine profiler"], {"sinceLogin": 30}, 30),
        ("no start", [session], {}, None),
    ]
    for what, log, rec, want in cases:
        got = since_login(log, rec)
        if got != want:
            bad.append("since_login, %s: %r, not %r" % (what, got, want))
    return bad


class _NoIndex:
    files, locals_by_file = {}, {}

    def find(self, name):
        return []


def _rec(sections, lines=(), finished=2000, **more):
    rec = {"client": "forever", "fps": 60, "frameMs": 16.7, "seconds": 120, "finished": finished,
           "sections": sections, "lines": list(lines), "start": {"mode": "CineMode", "plates": 3},
           "end": {"plates": 3}, "total": sum(s["ms"] for s in sections)}
    rec.update(more)
    return rec


def _row(name, ms, kb=0.0, children=None, calls=1.0):
    row = {"name": name, "ms": ms, "calls": calls, "average": ms / calls, "worst": ms, "kb": kb}
    if children is not None:
        row["children"] = children
    return row


def _issues(rec, history=()):
    res = analyze(rec, list(history), _NoIndex(), 50)
    return {(i.kind, i.name) for m in res["ranked"] + res["oneoffs"] for i in m["issues"]}


def analyze_check():
    """analyze(): regressions by section and name (A4), a slow call's hidden
    time (A5), a section's own garbage (A6). 2026-11-28 audit."""
    bad = []
    # A4: "Foo" under two sections, the same as before in each: no regression.
    def two(foo_x, foo_y, finished):
        return _rec([_row("X", 1.0, children=[_row("Foo", foo_x)]), _row("Y", 0.5, children=[_row("Foo", foo_y)])],
                    finished=finished)
    got = {k for k in _issues(two(0.5, 0.01, 2000), [two(0.5, 0.01, 1000)]) if k[0] == "regression"}
    if got:
        bad.append("A4: same rows as before, regressions %r" % sorted(got))
    got = {k for k in _issues(two(0.5, 0.2, 2000), [two(0.5, 0.01, 1000)]) if k[0] == "regression"}
    if got != {("regression", "Foo")}:
        bad.append("A4: Foo under Y grew 0.01 -> 0.2, regressions %r" % sorted(got))
    # The same work a second at a lower fps: no regression (2026-11-30).
    slow = _rec([_row("T", 0.42)], finished=2000, fps=78)
    fast = _rec([_row("T", 0.29)], finished=1000, fps=113)
    got = {k for k in _issues(slow, [fast]) if k[0] == "regression"}
    if got:
        bad.append("same ms a second at 78 vs 113 fps, regressions %r" % sorted(got))
    more = _rec([_row("T", 0.60)], finished=2000, fps=78)
    if ("regression", "T") not in _issues(more, [fast]):
        bad.append("more work a second (46.8 vs 32.8 ms) not a regression")
    # A5: slow calls.
    head = "    at 5.0 s: A %s ms, out of combat, CineMode (fight no fight change yet): "
    cases = [
        ("own: the section, a part and its part", "10.0", "B 6.0, C 3.0 ; own: A 4.0, B 3.0, C 3.0",
         {"A", "B", "C"}),
        ("own: nothing hidden", "9.0", "B 8.0 ; own: B 1.0, A 1.0", set()),
        ("old line: siblings, the section's own", "10.0", "B 4.0, C 4.0", {"A"}),
        ("old line: one part, its own and the section's", "12.0", "B 6.0", {"A", "B"}),
        ("old line: five parts listed (more may be): nothing sure", "20.0",
         "B 9.0, C 1.0, D 1.0, E 1.0, F 1.0", set()),
    ]
    for what, ms, parts, want in cases:
        rec = _rec([_row("A", 0.01)], lines=["slow calls (over 8 ms), slowest first:", head % ms + parts])
        got = {name for kind, name in _issues(rec) if kind == "hidden"}
        if got != want:
            bad.append("A5: %s: hidden %r, not %r" % (what, sorted(got), sorted(want)))
    # A6: a section's own garbage.
    for what, kb, kids, want in [("7 KB/s its own", 10.0, [3.0], True), ("all in its part", 10.0, [9.5], False),
                                 ("no parts", 3.0, None, True)]:
        rec = _rec([_row("S", 0.01, kb=kb, children=None if kids is None else [_row("P", 0.001, kb=k) for k in kids])])
        got = ("garbage", "S") in _issues(rec)
        if got != want:
            bad.append("A6: %s: section flagged %r, not %r" % (what, got, want))
    return bad


def kind_check():
    """kind_of and coverage read fights and plates alike (2026-11-28 audit A7)."""
    bad = []
    counted = ["count slow checks off: in a fight: 0.500 a frame", "count slow checks on: 0.500 a frame"]
    old = {"client": "forever", "start": {"mode": "CineMode", "combat": True, "plates": 3}, "end": {"plates": 3}}
    new = dict(old, start=dict(old["start"], combat=False), lines=counted)
    if kind_of(old) != kind_of(new):
        bad.append("A7: a fight run with and without the counts: %r / %r" % (kind_of(old), kind_of(new)))
    for plates, band, many in [(18, "6-20 plates", False), (25, "20+ plates", True)]:
        rec = dict(old, start=dict(old["start"], plates=plates))
        have, _ = coverage([rec], [])
        got_many = any(k[2] == "many plates" for k in have["forever"])
        if band not in kind_of(rec) or got_many != many:
            bad.append("A7: %d plates: kind %r, coverage many %r" % (plates, kind_of(rec), got_many))
    _, missing = coverage([old, new], [])
    if ("fights", "solo", "few plates", "CineMode") in missing["forever"]:
        bad.append("A7: a fight run doesn't fill coverage's solo fight in CineMode: %r" % missing["forever"])
    return bad


def bench_check():
    """--bench compares a step's run with an earlier like one (2026-11-28 audit A8)."""
    bad = []
    base = {"client": "forever", "step": "frames", "label": "Frames pass", "build": 16001, "inCine": True,
            "managed": 170, "plates": 5, "p50": 1.0, "p95": 1.2, "worst": 2.0, "kbCall": 0.1}
    like = dict(base, at=100, avg=1.0)
    other = dict(base, at=200, avg=3.0, plates=40)
    now = dict(base, at=300, avg=1.1)

    def row(text):
        return next((line for line in text.splitlines() if line.startswith("| forever | Frames pass")), "")
    got = row(bench_report([like, other, now]))
    if "1.000 (" not in got or "+10%" not in got:
        bad.append("A8: not compared with the like run (5 plates) over the latest (40): %r" % got)
    got = row(bench_report([other, now]))
    if "not like for like: plates 40 vs 5" not in got or "(faster)" in got:
        bad.append("A8: only an unlike run before: %r" % got)
    for what, change in [("build", {"build": 16002}), ("CineMode", {"inCine": False}),
                         ("faded frames", {"managed": 100})]:
        if not bench_unlike(dict(now, **change), like) or bench_unlike(dict(now, plates=6, managed=172), like):
            bad.append("A8: %s not told apart, or a near count told apart" % what)
    return bad


def standing_check():
    """The standing-still line (2026-12-07): only still seconds out of fights and settings, by
    zone and day, a rise past 0.03 ms and 15% marked, short days left out."""
    bad = []
    day1, day2 = 1796600000, 1796600000 + 86400
    secs = []
    for i in range(30):
        secs.append(["forever", day1 + i, 0.15, 10.0, 2, 0, "Stormwind City", "2.1.40"])
        secs.append(["forever", day2 + i, 0.30, 10.0, 2, 0, "Stormwind City", "2.1.41"])
        secs.append(["forever", day2 + 100 + i, 2.0, 10.0, 2, 1, "Stormwind City", "2.1.41"])  # moving
        secs.append(["forever", day2 + 200 + i, 2.0, 10.0, 4, 0, "Stormwind City", "2.1.41"])  # settings open
        secs.append(["forever", day2 + 300 + i, 2.0, 10.0, 3, 0, "Stormwind City", "2.1.41"])  # a fight
    for i in range(5):
        secs.append(["forever", day2 + 400 + i, 0.5, 10.0, 2, 0, "Elwynn Forest", "2.1.41"])  # too short
    text = standing_report(secs)
    rows = [line for line in text.splitlines() if line.startswith("| forever")]
    if len(rows) != 2 or "| 0.150 |" not in rows[0] or "0.300 (+100%, higher)" not in rows[1] \
            or "2.1.41" not in rows[1] or "Elwynn" in text or "| 1.5% |" not in rows[0]:
        bad.append("standing report: %r" % rows)
    return bad


def selftest():
    bad = []
    lines = ["CinematicDev: now 2.182, average 1.696, worst 216.87", "Cinematic: now 3.879, average 0.809, worst 112.35",
             "EllesmereUI: now 0.013, average 0.075, worst 85.79", "Bagnon: now 0.500, average 0.900, worst 300.00",
             "not an addon line"]
    got = parse_addons(lines)
    if [a["name"] for a in got] != ["CinematicDev", "Cinematic", "EllesmereUI", "Bagnon"] or got[3]["worst"] != 300.0:
        bad.append("parse %r" % got)
    rank = addon_rank(got, top=2)
    if not rank or "**CinematicDev: #1 of 4" not in rank[0] or "#2 by its worst frame (216.87 ms)" not in rank[0]:
        bad.append("rank dev %r" % rank)
    if "**Cinematic: #3 of 4" not in rank[1] or "all addons together 3.480 ms" not in rank[1]:
        bad.append("rank release %r" % rank)
    top = "Top 2 by session average: CinematicDev 1.696, Bagnon 0.900."
    if not any("Both Cinematic and CinematicDev" in r for r in rank) or top not in rank[-1]:
        bad.append("both / top %r" % rank)
    one = addon_rank(parse_addons(lines[1:4]))
    if any("Both" in r for r in one) or "#2 of 3" not in one[0]:
        bad.append("one copy %r" % one)
    if addon_rank([]) != [] or "isn't in" not in addon_rank(parse_addons(lines[2:3]))[0]:
        bad.append("empty / missing")
    bad += source_check()
    bad += login_check()
    bad += analyze_check()
    bad += kind_check()
    bad += bench_check()
    # Count lines: the total when given (a rare one read 0.000 a frame), the share when not.
    got = counts({"fps": 80, "seconds": 120, "lines": ["count frames pass down: totems: 0.000 a frame (3 in all)",
                                                        "count old style: 0.250 a frame"]})
    if abs(got.get("frames pass down: totems", 0) - 3 / 9600) > 1e-9 or got.get("old style") != 0.25:
        bad.append("counts: %r" % got)
    # Frames over 5 ms by owner (Profiler.lua's lines, 2026-12-03; as profilerspikeowners.lua makes them).
    got = spike_owners({"lines": [
        "frames over 5 ms by owner, ours figure (the frame's biggest section > its part with the most own time):",
        "    A > B: 2 frames (1 over 16 ms), average 9.0 ms, worst 17.5 ms",
        "frames over 5 ms by owner, the game's figure (the frame's biggest section > its part with the most own time):",
        "    (not timed: the game counted it, no timer of ours did): 1 frames (0 over 16 ms), average 9.0 ms, worst 9.0 ms",
        "frames over 5 ms, slowest first (sections over 0.3 ms, own time of their parts):",
        "    at 1.0 s: ours 6.0 ms, the game's 6.0 ms, out of combat, CineMode, owner A > B: A 6.0 (own: B 4.0, A 2.0)",
        "count x: 0.1 a frame"]})
    if ([(o["name"], o["n"], o["over16"], o["worst"]) for o in got["ours"]] != [("A > B", 2, 1, 17.5)]
            or got["game"][0]["name"] != "(not timed: the game counted it, no timer of ours did)"
            or len(got["frames"]) != 1 or not got["frames"][0].startswith("at 1.0 s")):
        bad.append("spike owners: %r" % got)
    # The untimed gap by the settings window (Profiler.lua's summary.settings, 2026-12-07).
    got = settings_split({"settings": {"open": {"frames": 25, "game": 0.9, "ours": 0.6},
                                       "closed": {"frames": 75, "game": 0.4, "ours": 0.36}}})
    if (abs(got["share"] - 0.25) > 1e-9 or abs(got["open"]["gap"] - 0.3) > 1e-9
            or abs(got["closed"]["gap"] - 0.04) > 1e-9 or "25%" not in settings_text(got)):
        bad.append("settings split: %r" % got)
    if settings_split({}) is not None or "closed all through" not in settings_text(
            settings_split({"settings": {"open": {"frames": 0}, "closed": {"frames": 9, "game": 1, "ours": 1}}})):
        bad.append("settings split, old or closed recordings")
    bad += standing_check()
    print("selftest: %s" % ("PASS" if not bad else "FAIL\n  " + "\n  ".join(bad)))
    return not bad


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--client", choices=list(CLIENTS))
    ap.add_argument("--all", action="store_true", help="a report per client")
    ap.add_argument("--top", type=int, default=12)
    ap.add_argument("--no-save", action="store_true", help="don't write history or the report file")
    ap.add_argument("--json", action="store_true", help="print the ranked issues as JSON")
    ap.add_argument("--history", help="analyze this history file instead of the newest recording")
    ap.add_argument("--bench", action="store_true", help="only the /cine debug perf benchmarks")
    ap.add_argument("--selftest", action="store_true", help="check the addon ranking's parser")
    ap.add_argument("--standing", action="store_true", help="only the standing-still line, day by day")
    args = ap.parse_args()
    if args.selftest:
        sys.exit(0 if selftest() else 1)

    if args.standing:
        for client, path in sv_files(args.client):
            try:
                prof, _ = read_profiler(path)
            except Exception as e:  # noqa: BLE001
                print("skipped %s: %s" % (path, e), file=sys.stderr)
                continue
            if not args.no_save:
                save_samples(client, prof)
        print(standing_report(load_seconds(), args.client))
        return

    if args.bench:
        runs = []
        for client, path in sv_files(args.client):
            try:
                read_profiler(path)
                runs += [r for r in read_profiler.bench if isinstance(r, dict)]
            except Exception as e:  # noqa: BLE001
                print("skipped %s: %s" % (path, e), file=sys.stderr)
        print(bench_report(runs))
        return
    latest = []
    bench_runs = []
    if args.history:
        with open(args.history, encoding="utf-8") as f:
            latest.append(json.load(f))
    else:
        for client, path in sv_files(args.client):
            try:
                prof, log = read_profiler(path)
            except Exception as e:  # noqa: BLE001 (a half-written file mid-save)
                print("skipped %s: %s" % (path, e), file=sys.stderr)
                continue
            bench_runs += [r for r in getattr(read_profiler, "bench", []) if isinstance(r, dict)]
            if not args.no_save:
                save_samples(client, prof)
            rec = recording_from(client, path, prof)
            if rec:
                rec["since_login"] = since_login(log, rec)
                latest.append(rec)
                if not args.no_save:
                    save_history(rec)
    if not latest:
        sys.exit("no profiler recording found: record with /cine profiler 120 deep, then /reload")
    history = load_history()
    if not args.all:
        latest = [max(latest, key=lambda r: r.get("finished") or 0)]
    index = Index()
    _, missing = coverage(history, latest)
    for rec in latest:
        res = analyze(rec, history, index, args.top)
        text = report(rec, res, missing, args.top) + "\n\n" + standing_report(
            load_seconds(), rec["client"]) + "\n\n" + bench_report(
            [r for r in bench_runs if r.get("client") == rec["client"]])
        if args.json:
            print(json.dumps([{"name": m["name"], "score": m["score"],
                               "kinds": [i.kind for i in m["issues"]],
                               "source": m.get("smell") and "%s:%d" % (m["smell"]["file"], m["smell"]["line"]),
                               "tries": m.get("tries")} for m in res["ranked"][:args.top]], indent=1))
        else:
            print(text)
        if not args.no_save:
            os.makedirs(REPORTS, exist_ok=True)
            path = os.path.join(REPORTS, "%s-%s.md" % (rec["client"], time.strftime(
                "%Y-%m-%d-%H%M", time.localtime(int(rec.get("finished") or time.time())))))
            with open(path, "w", encoding="utf-8") as f:
                f.write(text + "\n")
            print("\nreport: %s" % os.path.relpath(path, REPO), file=sys.stderr)


if __name__ == "__main__":
    main()
