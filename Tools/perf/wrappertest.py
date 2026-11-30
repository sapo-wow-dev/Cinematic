"""The analyzer's deep-run sums against the truth, from a synthetic recording.

    python -I Tools/perf/wrappertest.py

Tools/offline/profilersynth.lua runs the real Profiler.lua over known work: a
section A calling B 4 times, each B calling C 5 times (B and C listed flat
under A), and untimed work U; with each one's time unprofiled (the truth) and
the wall time of the whole (the game's figure). This checks analyze.py's
net_ms (each row without the profiler's wrappers) and untimed_gap (the time no
timer covers) come within ROW_TOL / GAP_TOL of it, and shows what the
2026-11-28 formulas gave (a row minus only its own wrappers; the gap minus
every wrapper). PASS or FAIL.
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import analyze  # noqa: E402

ROW_TOL = 0.25  # of the true time (os.clock's 1 ms ticks, averaged)
GAP_TOL = 0.5   # of U's true time


def synth():
    out = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", "Tools/offline/profilersynth.lua",
                          "forever", "deep"], cwd=REPO, capture_output=True, text=True, check=True).stdout
    truth = dict(zip("ABCU", map(float, re.search(r"TRUE A (\S+) B (\S+) C (\S+) U (\S+)", out).groups())))
    game = float(re.search(r"GAME (\S+)", out).group(1))
    whole, inside = map(float, re.search(r"CAL (\S+) (\S+)", out).groups())
    sections = []
    for section, name, ms, calls, nested in re.findall(r"ROW (\S+) (\S+) (\S+) (\S+) (\S+)", out):
        row = {"name": name, "ms": float(ms), "calls": float(calls)}
        if nested != "-":
            row["nested"] = float(nested)
        if section == "-":
            row["children"] = []
            sections.append(row)
        else:
            next(s for s in sections if s["name"] == section)["children"].append(row)
    rec = {"deep": True, "overhead": whole, "overheadIn": inside, "sections": sections,
           "total": sum(s["ms"] for s in sections), "game": {"addon": game}}
    return rec, truth, game


def main():
    rec, truth, game = synth()
    bad = []
    for r in analyze.rows(rec):
        net, _ = analyze.net_ms(r, rec)
        old = max(0.0, r["ms"] - rec["overhead"] * r["calls"])
        true = truth[r["name"]]
        ok = abs(net - true) <= ROW_TOL * true
        print("%s %s: net %.5f, true %.5f (%+.0f%%); 2026-11-28's formula %.5f (%+.0f%%)" % (
            "PASS" if ok else "FAIL", r["name"], net, true, (net - true) * 100 / true, old, (old - true) * 100 / true))
        if not ok:
            bad.append(r["name"])
    gap, _ = analyze.untimed_gap(rec, game)
    every = rec["overhead"] * sum(s["calls"] + sum(c["calls"] for c in s["children"]) for s in rec["sections"])
    old_gap = game - rec["total"] - every
    ok = abs(gap - truth["U"]) <= GAP_TOL * truth["U"]
    print("%s untimed: %.5f, true %.5f; 2026-11-28's formula %.5f" % ("PASS" if ok else "FAIL", gap, truth["U"],
                                                                   old_gap))
    if not ok:
        bad.append("untimed")
    # Old recordings (no nested / overheadIn): sections still take their parts' wrappers off.
    for s in rec["sections"]:
        s.pop("nested", None)
        for c in s["children"]:
            c.pop("nested", None)
    rec.pop("overheadIn")
    a = next(r for r in analyze.rows(rec) if r["name"] == "A")
    net, _ = analyze.net_ms(a, rec)
    ok = abs(net - truth["A"]) <= ROW_TOL * truth["A"]
    print("%s A from an older recording: net %.5f, true %.5f" % ("PASS" if ok else "FAIL", net, truth["A"]))
    if not ok:
        bad.append("A (old recording)")
    print("ALL PASSED" if not bad else "%d FAILED: %s" % (len(bad), ", ".join(bad)))
    return not bad


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
