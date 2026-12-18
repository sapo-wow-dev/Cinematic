"""Counts the screenshot files the shotrate test (Dev/ShotRateTest.lua) really made.

usage: python -I Tools/shotrate.py [log key] [client]
  log key: shotRateTestLog (default) or a queue copy, testQueue_<id>Log

Reads the SHOT lines of the saved log (each says the file name the game would give that call: the game names a file
by the second) and looks for each in the client's Screenshots folder. Per gap: calls, distinct names (the most files
there can be), files found. Names one second off count as found too (a call lands at the end of its frame).
"""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".claude", "skills", "test"))
import savedlogs  # noqa: E402

SHOT = re.compile(r"SHOT gap=([\d.]+) n=(\d+) call=(WoWScrnShot_\d+_\d+)")
BOX = re.compile(r"BOX (.*?): (WoWScrnShot_\d+_\d+)")


def shift(name, seconds):
    """The name `seconds` later (the game's clock is the time of day: wrap not handled across midnight)."""
    head, stamp = name.rsplit("_", 1)
    h, m, s = int(stamp[0:2]), int(stamp[2:4]), int(stamp[4:6])
    total = (h * 3600 + m * 60 + s + seconds) % 86400
    return "%s_%02d%02d%02d" % (head, total // 3600, total % 3600 // 60, total % 60)


def main():
    key = sys.argv[1] if len(sys.argv) > 1 else "shotRateTestLog"
    want = sys.argv[2] if len(sys.argv) > 2 else None
    for client, path in savedlogs.saved_files():
        if want and client != want:
            continue
        lines = savedlogs.log_tables(path).get(key)
        if not lines:
            continue
        folder = os.path.join(os.path.dirname(path).split(os.sep + "WTF")[0], "Screenshots")
        files = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(folder, "WoWScrnShot_*"))}
        print("== %s %s: %d files in %s" % (client, key, len(files), folder))
        blocks = {}
        for line in lines:
            m = SHOT.search(line)
            if m:
                blocks.setdefault(m.group(1), []).append(m.group(3))
        for gap, names in blocks.items():
            distinct = sorted(set(names))
            hit = [n for n in distinct if n in files]
            # (Not under its own name, but a second later: the call landed at the end of a frame.)
            late = [n for n in distinct if n not in files and shift(n, 1) in files]
            print("gap %s: %d calls, %d distinct names, %d files found under the name, %d a second later, %d missing"
                  % (gap, len(names), len(distinct), len(hit), len(late), len(distinct) - len(hit) - len(late)))
        for line in lines:
            m = BOX.search(line)
            if m:
                name = m.group(2)
                found = name if name in files else (shift(name, 1) if shift(name, 1) in files else None)
                print("box %s: %s" % (m.group(1), os.path.join(folder, found + ".png") if found else "no file"))
        return
    print("no %s in any saved file (the game saves on /reload or logout)" % key)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    main()
