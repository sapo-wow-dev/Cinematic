"""Cinematic's code changed since a recording's game loaded it.

    python -I Tools/sim/codechange.py --since "2026-12-03 06:20:00"

The game runs the code it loaded at its last /reload; the replay bench runs the
code on disk now. A job whose file was saved after that can't be weighed
against the minute (2026-12-03: RangeHint.lua saved 06:29, its loop "96% low"
on a minute recorded 06:23). Prints, tab separated:

    F <path> <when>    an addon Lua file (not Tools/) saved after --since
    N <name> <path>    a profiler name and its file: ns.Profiled("Name", ...),
                       a timed part (ns.ProfileAdd("Name", ...)), or a function
                       on ns (function ns.Name, ns.Name =), which the tick's
                       steps are named by. Only the first until 2026-12-12:
                       UpdateTint's row was weighed on changed code.

A file's time on disk, not its commit's: a commit made after the /reload can
hold changes saved before it, which the game ran. Times are local, as the
recorder's header dates are. Read by Tools/sim/codechange.lua.
"""
import argparse
import datetime
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SKIP_DIRS = {".git", "Tools", "Libs", "node_modules"}
PROFILED = re.compile(r'(?:Profiled|ProfileAdd)\(\s*"([^"]+)"')
ON_NS = re.compile(r'^[ \t]*(?:function ns\.(\w+)\s*\(|ns\.(\w+) = (?:function\b|\w+[ \t]*(?:--.*)?$))', re.M)


def addon_files():
    for folder, dirs, files in os.walk(ROOT):
        rel = os.path.relpath(folder, ROOT)
        if rel == ".":
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
        else:
            dirs[:] = [d for d in dirs if not d.startswith(".")]
        for name in files:
            if name.endswith(".lua"):
                path = os.path.join(folder, name)
                yield path, os.path.relpath(path, ROOT).replace("\\", "/")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--since", required=True, help='local time, "YYYY-MM-DD HH:MM:SS"')
    args = parser.parse_args()
    try:
        since = datetime.datetime.strptime(args.since, "%Y-%m-%d %H:%M:%S")
    except ValueError:
        print("bad --since: " + args.since, file=sys.stderr)
        return 2
    named, on_ns = set(), []
    for path, rel in addon_files():
        when = datetime.datetime.fromtimestamp(os.path.getmtime(path))
        if when > since:
            print("F\t%s\t%s" % (rel, when.strftime("%Y-%m-%d %H:%M:%S")))
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                text = f.read()
        except OSError:
            continue
        for name in PROFILED.findall(text):
            named.add(name)
            print("N\t%s\t%s" % (name, rel))
        if not rel.startswith("Dev/"):
            on_ns += [(a or b, rel) for a, b in ON_NS.findall(text)]
    # (A name profiled by hand keeps its own file.)
    for name, rel in dict.fromkeys(on_ns):
        if name not in named:
            print("N\t%s\t%s" % (name, rel))
    return 0


if __name__ == "__main__":
    sys.exit(main())
