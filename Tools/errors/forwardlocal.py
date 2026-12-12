"""A name used above its own `local` line (known.lua: lua-local-before-defined).

In Lua a name read before its `local` line is a global, so a call to a local
function written further down calls nil. luacheck catches it (W113) unless the
name is also a known global (Lua's own or one in .luacheckrc), e.g. a local
`time` or `IsHarmfulSpell` added under a line that read the game's. This runs
luacheck with no whitelist and flags every global read whose name gets a
`local` further down the same file.

A use that means the real global gets `-- dont-ok: lua-local-before-defined`
on its line. Exit 1 on any hit.

It also flags a field set on one of our tables above the line that makes the
table (known.lua: lua-table-before-made): `function ns.plates.X()` at the left
edge, with `ns.plates = {` further down the same file. The file stops loading
there. luacheck can't see it: ns is a plain table to it.

Usage: python -I Tools/errors/forwardlocal.py [luacheck path] [file.lua ...]
With files (the pre-commit hook passes the staged changed ones), only those:
a hit is within one file, so the others can't have a new one (~1 s, where
every file took ~32 s).
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MARK = "dont-ok: lua-local-before-defined"
LINE = re.compile(r"^(.+?):(\d+):\d+: \(W11[1-3]\).*?'([^']+)'\s*$")

TABLE_MARK = "dont-ok: lua-table-before-made"
# (Left edge only: those lines run as the file loads, in order.)
FIELD = re.compile(r"^(?:function\s+(ns\.\w+)[.:]\w|(ns\.\w+)(?:\.\w+|\[[^\]]+\])[\w.\[\]]*\s*=(?!=))")
MADE = re.compile(r"^(ns\.\w+)\s*=(?!=)")


def early_fields(src):
    """(line, table, line it's made at) for each field set above its table's line."""
    made = {}
    for i, line in enumerate(src, 1):
        m = MADE.match(line)
        if m:
            made.setdefault(m.group(1), i)
    out = []
    for i, line in enumerate(src, 1):
        m = FIELD.match(line)
        name = m and (m.group(1) or m.group(2))
        if name and made.get(name, 0) > i and TABLE_MARK not in line:
            out.append((i, name, made[name]))
    return out


def lua_files(only):
    if only:
        return only
    out = subprocess.run(["git", "ls-files", "*.lua"], cwd=ROOT, capture_output=True, text=True).stdout.split("\n")
    return [f for f in out if f and not f.startswith(("Release/", ".claude/", "Libs/"))
            and os.path.exists(os.path.join(ROOT, f))]


def selftest():
    cases = [
        (["function ns.plates.Held()", "end", "ns.plates = { level = 1 }"], 1),
        (["ns.plates.x = 1", "ns.plates = {}"], 1),
        (["ns.plates = {}", "function ns.plates.Held()", "end"], 0),
        (["function ns.Held()", "\tns.plates.x = 1", "end", "ns.plates = {}"], 0),
        (["function ns.other.Held()", "end"], 0),
        (["ns.plates.x = 1 -- " + TABLE_MARK, "ns.plates = {}"], 0),
    ]
    bad = [src for src, want in cases if len(early_fields(src)) != want]
    for src in bad:
        print("forwardlocal selftest: wrong on %r" % src)
    print("forwardlocal selftest: %s" % ("FAIL" if bad else "ok"))
    return 1 if bad else 0


def main():
    if sys.argv[1:] == ["selftest"]:
        return selftest()
    luacheck = sys.argv[1] if len(sys.argv) > 1 else "luacheck"
    only = [f for f in sys.argv[2:] if f.endswith(".lua") and os.path.exists(os.path.join(ROOT, f))]
    if len(sys.argv) > 2 and not only:
        return 0  # (files given, none of them Lua: nothing to check)
    out = subprocess.run(
        [luacheck] + (only or ["."]) + ["--no-config", "--std", "lua51", "--codes", "--formatter", "plain",
                                        "--exclude-files", "Release/*", ".claude/*", "Libs/*"],
        cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
    files, hits = {}, []
    for line in out.splitlines():
        m = LINE.match(line)
        if not m:
            continue
        path, at, name = m.group(1), int(m.group(2)), m.group(3)
        if path not in files:
            with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
                files[path] = f.read().splitlines()
        src = files[path]
        if MARK in src[at - 1]:
            continue
        decl = re.compile(r"^\s*local\s+(function\s+%s\b|[\w\s,]*\b%s\b[\w\s,]*(=|$))"
                          % (re.escape(name), re.escape(name)))
        for i in range(at, len(src)):
            if decl.search(src[i]):
                hits.append("%s:%d: %s is read here as a global, but a local %s is made at line %d"
                            % (path, at, name, name, i + 1))
                break
    early = []
    for path in lua_files(only):
        with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
            for at, name, made in early_fields(f.read().splitlines()):
                early.append("%s:%d: a field is set on %s here, but %s is made at line %d"
                             % (path, at, name, name, made))
    for hit in hits + early:
        print(hit)
    if early:
        print("forwardlocal: %d field(s) set above the line that makes their table: move them below it, or mark"
              " the line '-- %s' if an earlier file made it" % (len(early), TABLE_MARK))
    if hits:
        print("forwardlocal: %d name(s) used above their local line: move the local up, or mark the line"
              " '-- %s' if it means the real global" % (len(hits), MARK))
    return 1 if hits or early else 0


if __name__ == "__main__":
    sys.exit(main())
