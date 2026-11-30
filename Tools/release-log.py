"""A release's timeline: when each /release step started, so "why is the
release slow" starts from numbers (2026-11-30: one release sat 8.5 h waiting
on an answer nobody saw; nothing recorded it). From the repo root:

    python -I Tools/release-log.py add v2.1.39 "step 3 checks"   a step starts now
    python -I Tools/release-log.py show v2.1.39                  each step's time, and the total
    python -I Tools/release-log.py show                          the last few releases, one line each

Kept in Tools/.cache/releases/ (git-ignored). A step lasts until the next one;
"waiting on you" steps count apart, so the total says how much was the
release's own work.
"""
import glob
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "Tools", ".cache", "releases")
WAIT_WORDS = ("waiting on you", "review stop", "asked")


def path(version):
    return os.path.join(DIR, "%s.log" % version)


def read(version):
    rows = []
    with open(path(version), encoding="utf-8") as f:
        for line in f:
            stamp, _, step = line.rstrip("\n").partition("\t")
            rows.append((float(stamp), step))
    return rows


def show(version):
    rows = read(version)
    work = wait = 0.0
    lines = []
    for (start, step), (end, _) in zip(rows, rows[1:]):
        took = end - start
        waiting = any(w in step.lower() for w in WAIT_WORDS)
        wait += took if waiting else 0
        work += 0 if waiting else took
        lines.append("  %s  %6.1f min  %s%s" % (time.strftime("%H:%M", time.localtime(start)), took / 60, step,
                                                "  (waiting on you)" if waiting else ""))
    if rows:
        lines.append("  %s  %s" % (time.strftime("%H:%M", time.localtime(rows[-1][0])), rows[-1][1]))
    return lines, work, wait


def main():
    args = sys.argv[1:]
    if len(args) >= 3 and args[0] == "add":
        os.makedirs(DIR, exist_ok=True)
        with open(path(args[1]), "a", encoding="utf-8") as f:
            f.write("%.0f\t%s\n" % (time.time(), " ".join(args[2:])))
        return 0
    if len(args) == 2 and args[0] == "show":
        if not os.path.exists(path(args[1])):
            print("release log: nothing kept for %s" % args[1])
            return 1
        lines, work, wait = show(args[1])
        print("\n".join(lines))
        print("release log %s: %.0f min of work, %.0f min waiting on you" % (args[1], work / 60, wait / 60))
        return 0
    if args == ["show"]:
        for p in sorted(glob.glob(os.path.join(DIR, "*.log")), key=os.path.getmtime)[-6:]:
            version = os.path.basename(p)[:-4]
            _, work, wait = show(version)
            print("%-10s %5.0f min of work, %5.0f min waiting on you" % (version, work / 60, wait / 60))
        return 0
    if args == ["selftest"]:
        return selftest()
    print(__doc__)
    return 1


def selftest():
    global DIR
    import tempfile
    real, DIR = DIR, tempfile.mkdtemp(prefix="cine-release-log-")
    try:
        with open(path("v0"), "w", encoding="utf-8") as f:
            f.write("0\tstep 1 where things stand\n600\treview stop: waiting on you\n4200\tstep 13 commit\n4500\tdone\n")
        lines, work, wait = show("v0")
        good = work == 900 and wait == 3600 and len(lines) == 4 and "(waiting on you)" in lines[1]
        print("%s release log: work and waiting counted apart, a step lasts until the next" % (
            "PASS" if good else "FAIL"))
        return 0 if good else 1
    finally:
        import shutil
        shutil.rmtree(DIR, ignore_errors=True)
        DIR = real


if __name__ == "__main__":
    sys.exit(main())
