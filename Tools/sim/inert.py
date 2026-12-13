"""What a hub costs with its pages on and nothing changed from the game's,
against the same hub left out (Tools/sim/inert.lua runs each case on the
replay bench). The user's rule (2026-12-03): Style on with everything at the
game's look must cost nothing, and the same everywhere.

From the repo root:
  python -I Tools/sim/inert.py [--hub style,visions,atmosphere,cameras]
      [--scenario idle,calibrate-city-forever] [--client forever] [--case off]
      [--top 40] [--save Tools/audits/inert-<date>.txt] [--ref HEAD]
--ref: the addon's files as at that commit (a copy, as compare.py makes),
the tools as they are: for a checkout another session is mid-edit in.

Each hub, each scenario: the floor (leftout: the part left out), then
"inert" (its pages on, nothing changed), and "off" too with --case off.
Everything inert has that the floor doesn't: hooks set, events kept, loops
run, tickers left running, jobs (ms a frame, KB a second), and the game's
functions read more. PASS when inert adds nothing; else FAIL with the list,
by file. One process at a time (memory no-runaway-checks).
--gate (prerelease's): judged by cost, not by every row: FAIL when a case's
garbage is over the floor's by more than KB_GATE, or a loop or ticker runs
that Tools/sim/inert-known.txt doesn't list; the rows are still printed.
(Events and hooks still registered, each returning at once, are rows, not a
cost: 2026-12-03 every hub ended within 0.75 KB/s of its floor with 666 of
them, most rare or silent.)
"""
import argparse
import collections
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Below these, a job or a read is noise, not a cost (the bench's clock).
MS_FLOOR = 0.0005  # ms a frame
KB_FLOOR = 0.01  # KB a second
READ_FLOOR = 0.05  # calls a second
RUNS_FLOOR = 0.002  # runs a frame
KB_GATE = 1.0  # --gate: KB a second over the floor a case may cost


RUN_ROOT = ROOT  # (where the cases run: this checkout, or --ref's copy)


def run_case(scenario, client, hub, case):
    cmd = [sys.executable, "-I", os.path.join("Tools", "offline", "run.py"), os.path.join("Tools", "sim", "inert.lua"),
           scenario, client, hub, case]
    proc = subprocess.run(cmd, cwd=RUN_ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                          encoding="utf-8", errors="replace")
    if proc.returncode != 0:
        sys.exit("inert.lua %s %s %s %s failed:\n%s%s" % (scenario, client, hub, case, proc.stdout[-3000:],
                                                        proc.stderr[-3000:]))
    got = {"HOOK": collections.Counter(), "EVENT": collections.Counter(), "LOOP": {}, "TIMER": collections.Counter(),
           "JOB": {}, "INSIDE": set(), "READ": {}, "SET": {}}
    for line in proc.stdout.splitlines():
        parts = line.split("\t")
        kind = parts[0]
        if kind == "HOOK":
            got["HOOK"][parts[1]] += 1
        elif kind == "EVENT":
            got["EVENT"][parts[1] + "  " + parts[2]] += 1
        elif kind == "LOOP":
            got["LOOP"][parts[1]] = float(parts[2])
        elif kind == "TIMER":
            got["TIMER"][parts[1] + " every " + parts[2] + " s"] += 1
        elif kind == "JOB":
            got["JOB"][parts[1]] = (float(parts[2]), float(parts[3]), float(parts[4]))
            if parts[5] == "inside":
                got["INSIDE"].add(parts[1])
        elif kind == "READ":
            got["READ"][parts[1]] = float(parts[2])
        elif kind == "SET":
            got["SET"][parts[1]] = parts[2]
    return got


def owner(where):
    """The file a line names (Style/TooltipStyle.lua:391 -> Style/TooltipStyle.lua)."""
    head = where.split(" on ")[0].split("  ")[-1]
    return head.rsplit(":", 1)[0] if ":" in head else head


def diff(floor, inert):
    """What inert has over the floor: (kind, item, detail) rows."""
    rows = []
    for kind in ("HOOK", "EVENT", "TIMER"):
        for item, n in inert[kind].items():
            if "inert.lua" in item:
                continue  # (the probe's own call into the bench)
            extra = n - floor[kind].get(item, 0)
            if extra > 0:
                rows.append((kind, item, "x%d" % extra))
    for item, share in inert["LOOP"].items():
        extra = share - floor["LOOP"].get(item, 0.0)
        if extra > 0.001:
            rows.append(("LOOP", item, "%.1f%% of frames" % (extra * 100)))
    for item, (ms, kb, runs) in inert["JOB"].items():
        # (Counted, not timed: runs and garbage are the same each run, the
        # bench's clock isn't. A job the floor never ran counts at any size;
        # the probe's own timer (inert.lua) isn't the addon's.)
        if "inert.lua" in item:
            continue
        f_ms, f_kb, f_runs = floor["JOB"].get(item, (0.0, 0.0, 0.0))
        new = item not in floor["JOB"]
        if (new and (ms > MS_FLOOR or runs > 0)) or runs - f_runs > RUNS_FLOOR or kb - f_kb > KB_FLOOR:
            rows.append(("JOB", item, "+%.4f ms/frame  +%.2f KB/s  +%.2f runs/frame" % (ms - f_ms, kb - f_kb,
                                                                                    runs - f_runs)))
    for item, n in inert["READ"].items():
        extra = n - floor["READ"].get(item, 0.0)
        if extra > READ_FLOOR:
            rows.append(("READ", item, "+%.1f a second" % extra))
    return rows


KNOWN_FILE = os.path.join(ROOT, "Tools", "sim", "inert-known.txt")


def read_known(path):
    """Leftovers already looked at: (hub, kind, piece of the item) a line, tab
    or 2+ space separated, '#' a note. A row matching one is listed as KNOWN,
    not a FAIL (each with its why in the file; prerelease fails only on new)."""
    known = []
    if not path or not os.path.exists(path):
        return known
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.split("#", 1)[0].strip()
            if not line:
                continue
            parts = re.split(r"\t+| {2,}", line)
            if len(parts) >= 3:
                known.append((parts[0], parts[1].upper(), parts[2]))
    return known


def is_known(known, hub, kind, item):
    return any(h in (hub, "*") and k in (kind, "*") and piece in item for h, k, piece in known)


def totals(got):
    """Each job once: one run inside another is in that one's numbers already
    (until 2026-12-12 both were added, the same garbage counted twice)."""
    own = [v for name, v in got["JOB"].items() if name not in got["INSIDE"]]
    ms = sum(v[0] for v in own)
    kb = sum(v[1] for v in own)
    return ms, kb


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--hub", default="style")
    ap.add_argument("--scenario", default="idle,calibrate-city-forever")
    ap.add_argument("--client", default="forever")
    ap.add_argument("--case", default="", help="off: also run the master switch off")
    ap.add_argument("--top", type=int, default=60)
    ap.add_argument("--save", default="")
    ap.add_argument("--ref", default="")
    ap.add_argument("--known", default=KNOWN_FILE, help="leftovers listed, not failed ('' for none)")
    ap.add_argument("--gate", action="store_true", help="judge by cost: KB_GATE over the floor, or an unlisted loop/ticker")
    args = ap.parse_args()
    known = read_known(args.known)
    global RUN_ROOT
    if args.ref:
        import tempfile
        sys.path.insert(0, os.path.join(ROOT, "Tools", "sim"))
        import compare
        RUN_ROOT = tempfile.mkdtemp(prefix="cine-inert-")
        compare.make_old_tree(args.ref, compare.changed_files(args.ref), RUN_ROOT)
        print("addon files as at %s (a copy in %s)" % (args.ref, RUN_ROOT))
    out = []

    def say(text=""):
        out.append(text)
        print(text)

    failed = 0
    for hub in args.hub.split(","):
        for scenario in args.scenario.split(","):
            floor = run_case(scenario, args.client, hub, "leftout")
            cases = [("inert", run_case(scenario, args.client, hub, "inert"))]
            if "off" in args.case.split(","):
                cases.insert(0, ("off", run_case(scenario, args.client, hub, "off")))
            for case, got in cases:
                rows = diff(floor, got)
                old = [r for r in rows if is_known(known, hub, r[0], r[1])]
                rows = [r for r in rows if not is_known(known, hub, r[0], r[1])]
                f_ms, f_kb = totals(floor)
                g_ms, g_kb = totals(got)
                head = "== %s, %s, %s: %s against left out" % (hub, scenario, args.client, case)
                say(head)
                if old:
                    say("   KNOWN (%s): %d leftover%s: %s" % (os.path.basename(args.known), len(old),
                                                         "" if len(old) == 1 else "s",
                                                         "; ".join("%s %s" % (k, i) for k, i, _ in sorted(old))[:600]))
                say("   jobs in all: %.4f -> %.4f ms a frame (bench clock, a ranking), %.2f -> %.2f KB a second"
                    % (f_ms, g_ms, f_kb, g_kb))
                if case == "inert":
                    sets = got["SET"]
                    say("   saved: %d switches on%s" % (sum(1 for v in sets.values() if v == "true"),
                                                    ", %d ticks off" % sum(1 for v in sets.values() if v == "false")
                                                    if any(v == "false" for v in sets.values()) else ""))
                if not rows:
                    say("PASS %s %s %s: nothing over the part left out" % (hub, scenario, case))
                    say()
                    continue
                if args.gate:
                    running = [r for r in rows if r[0] in ("LOOP", "TIMER")]
                    over = g_kb - f_kb
                    if over <= KB_GATE and not running:
                        say("PASS %s %s %s: %+.2f KB a second over the floor (gate %.1f), no new loop or ticker; "
                            "%d rows below" % (hub, scenario, case, over, KB_GATE, len(rows)))
                        for kind, item, detail in sorted(rows)[:args.top]:
                            say("    %-5s %s  %s" % (kind, item, detail))
                        say()
                        continue
                    say("FAIL %s %s %s: %+.2f KB a second over the floor (gate %.1f)%s" % (
                        hub, scenario, case, over, KB_GATE,
                        "; new: " + "; ".join("%s %s" % (k, i) for k, i, _ in running) if running else ""))
                failed += 1
                by_kind = collections.Counter(r[0] for r in rows)
                say("FAIL %s %s %s: %s" % (hub, scenario, case,
                                           ", ".join("%d %s" % (n, k.lower() + ("s" if n > 1 else ""))
                                                     for k, n in sorted(by_kind.items()))))
                by_file = collections.defaultdict(list)
                for kind, item, detail in rows:
                    by_file[owner(item) if kind != "READ" else "(game reads)"].append((kind, item, detail))
                order = sorted(by_file.items(), key=lambda kv: (-len(kv[1]), kv[0]))
                shown = 0
                for file, items in order:
                    say("  %s (%d)" % (file, len(items)))
                    for kind, item, detail in sorted(items):
                        if shown >= args.top:
                            break
                        say("    %-5s %s  %s" % (kind, item, detail))
                        shown += 1
                say()
    if args.save:
        with open(os.path.join(ROOT, args.save), "w", encoding="utf-8") as fh:
            fh.write("\n".join(out) + "\n")
    say("%d FAILED" % failed if failed else "all PASS")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
