"""A CPU recording by feature: every timer filed under the feature it belongs to
(the same table the Profiler page's By feature tab reads, ProfilerFeatures.lua),
added up, biggest first, the shared engine and the unmapped apart.

    python -I Tools/perf/features.py                    # the newest recording in Tools/perf/history
    python -I Tools/perf/features.py --history Tools/perf/history/forever-1796664794.json
    python -I Tools/perf/features.py --kind city        # the newest one of a kind (fight, city, still)
    python -I Tools/perf/features.py --check            # every recording: fails while a timer over 0.3% is unmapped
    python -I Tools/perf/features.py --selftest

This reads ProfilerFeatures.lua's RULES lines (one rule a line) and files labels
the way ns.ProfileFeature does; Tools/offline/profilerfeatures.lua checks the two
agree. The update tick is split by its parts; what they don't name is "Update
tick: its own code and small parts", kept with the shared engine.
"""
import argparse
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
RULES_FILE = os.path.join(REPO, "ProfilerFeatures.lua")
HISTORY = os.path.join(HERE, "history")
SHARED = "Shared engine"
UNMAPPED = "Unmapped"
TICK = "Update tick"
REST_NAME = "Update tick: its own code and small parts"
CHECK_SHARE = 0.003  # a timer over this share of the recording unmapped fails --check
_RULE = re.compile(r'^\s*\{\s*"([^"]+)",\s*"(exact|prefix|has|file|fileend)",\s*"([^"]*)"\s*\},?\s*$')


def load_rules(path=RULES_FILE):
    rules = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = _RULE.match(line)
            if m:
                rules.append((m.group(1), m.group(2), m.group(3)))
    if not rules:
        raise SystemExit("no rules found in %s" % path)
    return rules


_FILE = re.compile(r"([A-Za-z0-9_]+)\.lua")


def feature_of(label, rules):
    """The feature a label belongs to, or None (as ns.ProfileFeature)."""
    name = label[3:] if label.startswith("ns.") else label
    m = _FILE.search(name)
    file = m.group(1) if m else None
    for feature, kind, text in rules:
        if kind == "exact":
            ok = name == text
        elif kind == "prefix":
            ok = name.startswith(text)
        elif kind == "has":
            ok = text in name
        elif kind == "file":
            ok = file == text
        else:  # fileend
            ok = file is not None and len(file) > len(text) and file.endswith(text)
        if ok:
            return feature
    return None


def rollup(rec, rules, approx=None):
    """[(feature, ms, [(label, ms)...])...] a frame, biggest first, shared and unmapped last (as ns.ProfileRollup).
    approx: a one-item list set to True when the recording has no own times (parts overlap)."""
    approx = approx if approx is not None else [False]
    by_name = {}
    order = []

    def put(label, ms):
        feature = feature_of(label, rules) or UNMAPPED
        if feature not in by_name:
            by_name[feature] = [0.0, []]
            order.append(feature)
        by_name[feature][0] += ms
        by_name[feature][1].append((label, ms))

    for section in rec.get("sections", []):
        kids = section.get("children") or []
        if section["name"] == TICK and kids:
            # (Each part's own time, what none of its parts covers: Profiler.lua kidMs. A recording saved
            # before that has none: its parts overlap (approx), a deep one's "ns.X" twin counted once.)
            seen = {c["name"] for c in kids}
            named = 0.0
            for c in kids:
                if c.get("own") is None:
                    approx[0] = True
            for c in kids:
                if c.get("own") is None and c["name"].startswith("ns.") and c["name"][3:] in seen:
                    continue
                ms = c["own"] if c.get("own") is not None else c["ms"]
                if ms > 0:
                    put(c["name"], ms)
                named += ms
            rest = section["own"] if section.get("own") is not None else section["ms"] - named
            if rest > 0:
                put(REST_NAME, rest)
        else:
            put(section["name"], section["ms"])
    out = []
    for feature in order:
        ms, parts = by_name[feature]
        parts.sort(key=lambda p: (-p[1], p[0]))
        out.append((feature, ms, parts))
    out.sort(key=lambda f: (f[0] == UNMAPPED, f[0] == SHARED, -f[1], f[0]))
    return out


def text(rec, rules, parts=4):
    approx = [False]
    feats = rollup(rec, rules, approx)
    total = sum(f[1] for f in feats)
    lines = ["%.3f ms a frame measured, %s%s" % (total, rec.get("client", "?"), ", deep" if rec.get("deep") else "")]
    if approx[0]:
        lines.append("(an older recording: its parts have no own times, so those inside the update tick overlap and "
                     "the features add up to more than the %.3f measured)" % rec.get("total", 0))
    lines.append("%-24s %8s %6s  %s" % ("feature", "ms/frame", "share", "biggest parts"))
    for feature, ms, ps in feats:
        top = ", ".join("%s %.3f" % (p[0], p[1]) for p in ps[:parts])
        lines.append("%-24s %8.4f %5.1f%%  %s" % (feature, ms, ms * 100 / total if total else 0, top))
    return "\n".join(lines)


def unmapped_over(rec, rules, share=CHECK_SHARE):
    """The unmapped timers over `share` of the recording: [(label, ms)]."""
    for feature, ms, ps in rollup(rec, rules):
        if feature == UNMAPPED:
            total = sum(f[1] for f in rollup(rec, rules))
            return [p for p in ps if total and p[1] / total > share]
    return []


def history_files():
    return sorted(glob.glob(os.path.join(HISTORY, "*.json")))


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def parity():
    """The Lua table (ns.ProfileFeature, ns.ProfileRollup) and this reader file every label of every
    saved recording the same way, and add the same features up. Needs lupa (Tools/offline/README.md)."""
    from lupa import LuaRuntime  # (not at the top: only this check needs it)
    lua = LuaRuntime(unpack_returned_tuples=True)
    chunk = lua.eval("function(path) local f = assert(loadfile(path)) local ns = {} f('Cinematic', ns) return ns end")
    ns = chunk(RULES_FILE)
    rules = load_rules()
    labels = set()
    recs = []
    for path in history_files():
        rec = load(path)
        recs.append(rec)
        for s in rec.get("sections", []):
            labels.add(s["name"])
            for c in s.get("children") or []:
                labels.add(c["name"])
    bad = []
    for label in sorted(labels):
        want = feature_of(label, rules)
        got = ns.ProfileFeature(label)
        if got != want:
            bad.append("%r: Lua %r, Python %r" % (label, got, want))
    to_lua = lua.eval("""function(t) local function conv(v)
        if type(v) ~= 'table' then return v end local o = {}
        for k, x in pairs(v) do o[k] = conv(x) end return o end return conv(t) end""")
    rolled = 0
    for rec in recs:
        if not rec.get("sections"):
            continue
        def row(r, kids):
            d = {"name": r["name"], "ms": r["ms"]}
            if r.get("own") is not None:
                d["own"] = r["own"]
            if kids:
                d["children"] = lua.table_from([row(c, False) for c in (r.get("children") or [])])
            return lua.table_from(d)
        summary = lua.table_from({"sections": lua.table_from([row(s, True) for s in rec["sections"]]),
                                  "total": rec.get("total", 0)})
        got = {}
        lst = ns.ProfileRollup(summary)[0]
        for i in range(1, len(lst) + 1):
            got[lst[i].name] = lst[i].ms
        want = {f[0]: f[1] for f in rollup(rec, rules)}
        rolled += 1
        if set(got) != set(want) or any(abs(got[k] - want[k]) > 1e-9 for k in want):
            bad.append("rollup differs for a recording of %s s: %r" % (rec.get("seconds"), sorted(set(got) ^ set(want))))
    print("features parity: %s (%d labels, %d recordings)" % ("PASS" if not bad else "FAIL\n  " + "\n  ".join(bad[:20]),
                                                           len(labels), rolled))
    return not bad


def selftest():
    bad = []
    rules = load_rules()
    cases = {
        "Camera/Director.lua timer": "Camera director", "loop PlateParts.lua:2971": "Nameplates",
        "ns.UpdatePlates": "Nameplates", "UpdateReadyOnly": "Cooldown icons", "frames pass: targets": "Fading UI",
        "Shoulder Cam follower": "Shoulder Cam", "Vitals": "Vitals", "Visions/CardMoments.lua hook AddMessage": "Card moments",
        "Update tick": "Shared engine", REST_NAME: "Shared engine", "Dev/PerfTest.lua timer": "Dev tests",
        "loop NpcNamesTest.lua:740": "Dev tests", "a label nobody mapped": None,
    }
    for label, want in cases.items():
        got = feature_of(label, rules)
        if got != want:
            bad.append("%r -> %r, wanted %r" % (label, got, want))
    rec = {"sections": [
        {"name": "Update tick", "ms": 0.30, "children": [
            {"name": "UpdatePlates", "ms": 0.05}, {"name": "ns.UpdatePlates", "ms": 0.05},
            {"name": "UpdateFrames", "ms": 0.10}]},
        {"name": "Vitals", "ms": 0.02}, {"name": "Some new label", "ms": 0.01}]}
    got = {f[0]: round(f[1], 4) for f in rollup(rec, rules)}
    want = {"Nameplates": 0.05, "Fading UI": 0.10, "Shared engine": 0.15, "Vitals": 0.02, "Unmapped": 0.01}
    if got != want:
        bad.append("rollup %r, wanted %r" % (got, want))
    if [f[0] for f in rollup(rec, rules)][-2:] != ["Shared engine", "Unmapped"]:
        bad.append("order: shared then unmapped last")
    total = sum(f[1] for f in rollup(rec, rules))
    if abs(total - 0.33) > 1e-9:
        bad.append("the features add to %.4f, the sections to 0.33 (a deep twin counted once, the rest kept)" % total)
    # With own times (Profiler.lua kidMs) the parts don't overlap: they and the tick's own add to the tick.
    own = {"sections": [
        {"name": "Update tick", "ms": 0.30, "own": 0.05, "children": [
            {"name": "UpdateFrames", "ms": 0.10, "own": 0.06}, {"name": "UpdatePlates", "ms": 0.05, "own": 0.05},
            {"name": "frames pass: targets", "ms": 0.04, "own": 0.04}, {"name": "tick: pace", "ms": 0.02, "own": 0.02},
            {"name": "ns.UpdatePlates", "ms": 0.05, "own": 0.0}]}]}
    approx = [False]
    got = {f[0]: round(f[1], 4) for f in rollup(own, rules, approx)}
    if got != {"Fading UI": 0.10, "Nameplates": 0.05, "Shared engine": 0.07} or approx[0]:
        bad.append("rollup with own times %r" % got)
    approx = [False]
    rollup(rec, rules, approx)
    if not approx[0]:
        bad.append("a recording with no own times isn't marked approximate")
    print("features selftest: %s" % ("PASS" if not bad else "FAIL\n  " + "\n  ".join(bad)))
    return not bad


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--history")
    ap.add_argument("--kind", help="the newest recording whose state says this (city, fight, still...)")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--parity", action="store_true", help="the Lua table and this reader agree on every saved recording")
    ap.add_argument("--deep", action="store_true", help="--check deep recordings too")
    ap.add_argument("--parts", type=int, default=4)
    args = ap.parse_args()
    if args.selftest:
        sys.exit(0 if selftest() and parity() else 1)
    if args.parity:
        sys.exit(0 if parity() else 1)
    rules = load_rules()
    if args.check:
        weight = {}
        n = 0
        for path in history_files():
            rec = load(path)
            # (A deep recording times every ns function: hundreds of helper names, not features' timers.)
            if not rec.get("sections") or (rec.get("deep") and not args.deep):
                continue
            n += 1
            for label, ms in unmapped_over(rec, rules):
                weight[label] = max(weight.get(label, 0), ms)
        for label, ms in sorted(weight.items(), key=lambda x: -x[1]):
            print("UNMAPPED %.4f ms  %s" % (ms, label))
        print("%d recordings checked, %d unmapped timers over %.1f%%" % (n, len(weight), CHECK_SHARE * 100))
        sys.exit(1 if weight else 0)
    files = [args.history] if args.history else history_files()
    if args.kind:
        files = [p for p in files if args.kind.lower() in (load(p).get("startState") or "").lower()]
    if not files:
        sys.exit("no recording found")
    path = files[-1]
    print(path)
    print(text(load(path), rules, args.parts))


if __name__ == "__main__":
    main()
