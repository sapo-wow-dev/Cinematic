"""Which game events come with each change of a fact, over every recording.

Question it answers (2026-12-07, the update tick's walking pace): for each fact
Cinematic reads by polling while you walk (indoors, swimming, flying, falling,
speed, mounted, resting, zone, subzone, taxi), is there an event or a hooked
game call that comes with EVERY change, so it could wake us instead of a poll?

Reads Tools/sim/scenarios/*.lua: the recorder (Tools/sim/recorder) hears every
event (RegisterAllEvents), the hooked game calls ("h", e.g. JumpOrAscendStart,
ToggleRun), and reads your state every 0.2 s ("s", "player", ...), written
only when it changed. So a change seen at t happened in (t - 0.2, t]: an
event counts with it if it came in (t - WINDOW_BEFORE, t + WINDOW_AFTER].

Per fact:
  changes   how many changes all the recordings hold (none: not provable here)
  always    events/hooks that came with every change, with how often each
            fires with no change of that fact (noise: a wake for nothing)
  cover     the fewest events/hooks that together came with every change
            (greedy: changes covered / (extra fires + changes)), or what
            stays uncovered
  missed    changes no "always" candidate came with: the time and recording
Extra fires: that event's fires outside every window of that fact's changes.

Usage: python -I Tools/sim/eventcover.py [--fact indoors] [--detail]
       python -I Tools/sim/eventcover.py --probe <log.txt>   (simprobe's facts step: its
       "facts change|..." / "facts count|..." lines, Dev/SimProbeTest.lua; judged the same way,
       its windows +-0.3 s around a change read every frame)
"""
import argparse
import glob
import os
import re
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
SCENARIOS = os.path.join(HERE, "scenarios")
WINDOW_BEFORE = 0.25  # (the 0.2 s snapshot, and a little)
WINDOW_AFTER = 0.30   # (an event the game sends just after the flip: NEW_WMO_CHUNK)

# The facts, from the recorder's YOU list (SimCore.lua). speed is split into
# what the rules read: moving (> 0), fast (>= 12, Frames.lua facts.fast).
FACTS = ["indoors", "swimming", "flying", "falling", "mounted", "resting", "taxi", "zone", "subzone",
         "moving", "fast", "speed"]

LINE = re.compile(r'^\s*\{\s*([0-9.]+),\s*"([esh])",\s*(.*)\},?\s*$')
STR = re.compile(r'"((?:[^"\\]|\\.)*)"|([^,\s][^,]*)')


def fields(rest):
    out = []
    for m in STR.finditer(rest):
        out.append(m.group(1) if m.group(1) is not None else m.group(2).strip())
    return out


def value(text):
    if text in ("true", "false"):
        return text == "true"
    if text == "nil":
        return None
    try:
        return float(text)
    except ValueError:
        return text


def read(path):
    """events: [(t, name)], changes: {fact: [(t, old, new)]}, recorded: set of facts seen at all."""
    events, changes, last, recorded = [], defaultdict(list), {}, set()
    with open(path, encoding="utf-8", errors="replace") as f:
        for raw in f:
            m = LINE.match(raw)
            if not m:
                continue
            t, kind, rest = float(m.group(1)), m.group(2), m.group(3)
            parts = fields(rest)
            if not parts:
                continue
            if kind == "e":
                events.append((t, parts[0]))
            elif kind == "h":
                events.append((t, "h:" + parts[0]))
            elif kind == "s" and len(parts) >= 3 and parts[0] == "player":
                key, val = parts[1], value(parts[2])
                derived = [(key, val)]
                if key == "speed" and isinstance(val, float):
                    derived += [("moving", val > 0), ("fast", val >= 12)]
                for k, v in derived:
                    if k not in FACTS:
                        continue
                    recorded.add(k)
                    if k in last and last[k] != v:
                        changes[k].append((t, last[k], v))
                    last[k] = v
    return events, changes, recorded


def near(events, t):
    lo, hi = t - WINDOW_BEFORE, t + WINDOW_AFTER
    return {name for (et, name) in events if lo < et <= hi}


def read_probe(path, per, only):
    """simprobe's facts step log into per (as the recordings fill it). Its counts are
    whole-step fires, so a change's own fire comes off to give the extra fires."""
    changes, counts = [], {}
    with open(path, encoding="utf-8", errors="replace") as f:
        for raw in f:
            line = raw.strip()
            i = line.find("facts change|")
            if i >= 0:
                parts = line[i:].split("|")
                if len(parts) >= 7:
                    fact, old, new, t = parts[1], parts[2], parts[3], float(parts[4])
                    got = {x for x in parts[5].split(",") if x} | {x for x in parts[6].split(",") if x}
                    changes.append((fact, old, new, t, got))
                continue
            i = line.find("facts count|")
            if i >= 0:
                parts = line[i:].split("|")
                if len(parts) >= 3 and parts[2].strip().isdigit():
                    counts[parts[1]] = int(parts[2])
    for fact, old, new, t, got in changes:
        if only and fact not in only:
            continue
        p = per.setdefault(fact, {"changes": [], "with": defaultdict(int), "total": defaultdict(int), "files": 0})
        p["files"] = 1
        p["changes"].append(("probe", t, old, new, got))
        for ev in got:
            p["with"][ev] += 1
    for fact, p in per.items():
        if p["files"] and p["changes"] and p["changes"][0][0] == "probe":
            for ev, n in counts.items():
                p["total"][ev] = max(0, n - p["with"].get(ev, 0))
    return len(changes)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fact", action="append", help="only these facts")
    ap.add_argument("--detail", action="store_true", help="every change with its events")
    ap.add_argument("--top", type=int, default=6)
    ap.add_argument("--probe", help="a simprobe facts step log instead of the recordings")
    args = ap.parse_args()
    if args.probe:
        per = {}
        n = read_probe(args.probe, per, set(args.fact or []))
        print(f"probe log {args.probe}: {n} change(s); an event counts within 0.3 s either side")
        report(per, sorted(per), args)
        return
    facts = args.fact or FACTS
    files = sorted(glob.glob(os.path.join(SCENARIOS, "*.lua")))
    per = {fact: {"changes": [], "with": defaultdict(int), "total": defaultdict(int), "files": 0} for fact in facts}
    for path in files:
        events, changes, recorded = read(path)
        name = os.path.basename(path)
        for fact in facts:
            if fact not in recorded:
                continue
            p = per[fact]
            p["files"] += 1
            times = [t for (t, _, _) in changes.get(fact, [])]
            # (Extra fires: outside every window of this fact's changes.)
            for et, ev in events:
                if not any(t - WINDOW_BEFORE < et <= t + WINDOW_AFTER for t in times):
                    p["total"][ev] += 1
            for (t, old, new) in changes.get(fact, []):
                got = near(events, t)
                p["changes"].append((name, t, old, new, got))
                for ev in got:
                    p["with"][ev] += 1
    print(f"{len(files)} recordings; an event counts with a change in ({-WINDOW_BEFORE:+.2f} s, {WINDOW_AFTER:+.2f} s]")
    report(per, facts, args)


def report(per, facts, args):
    for fact in facts:
        p = per[fact]
        n = len(p["changes"])
        print(f"\n## {fact}: {n} change(s) in {p['files']} recording(s)")
        if n == 0:
            print("   none recorded: not provable from the recordings")
            continue
        always = [ev for ev, c in p["with"].items() if c == n]
        def noise(ev):
            return p["total"][ev]
        # The fewest events that together came with every change.
        left, cover = set(range(n)), []
        while left and len(cover) < 4:
            # (Changes it covers against its extra fires: an event firing
            # thousands of times for nothing is a poll, not a wake.)
            pick = max(p["with"], key=lambda ev: sum(1 for i in left if ev in p["changes"][i][4]) / (noise(ev) + n))
            hit = {i for i in left if pick in p["changes"][i][4]}
            if not hit:
                break
            cover.append(pick)
            left -= hit
        line = " + ".join(f"{ev} ({noise(ev)} extra)" for ev in cover)
        print(f"   cover: {line}" + (f"; {len(left)} change(s) still uncovered" if left else ": every change"))
        always.sort(key=noise)
        if always:
            for ev in always[:args.top]:
                print(f"   always: {ev}  (fires {noise(ev)} more times with no {fact} change)")
        else:
            print("   always: none")
        best = sorted(((c, ev) for ev, c in p["with"].items() if c < n), key=lambda x: (-x[0], noise(x[1])))
        for c, ev in best[:args.top]:
            print(f"   {c}/{n}: {ev}  (fires {noise(ev)} more times with no {fact} change)")
        if always:
            continue
        lead = best[0][1] if best else None
        for (name, t, old, new, got) in p["changes"]:
            if args.detail or (lead and lead not in got):
                shown = ", ".join(sorted(got)) if args.detail else "without " + str(lead)
                print(f"   - {name} {t:.2f} s {old} -> {new}: {shown}")


if __name__ == "__main__":
    main()
