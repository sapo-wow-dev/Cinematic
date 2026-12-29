"""Offline checks must take the kit's helpers (Tools/offline/checkkit.lua), not make them again.

    python -I Tools/offline/checklint.py             check against the baseline (under a second or two)
    python -I Tools/offline/checklint.py --list      every copy, file:line
    python -I Tools/offline/checklint.py --selftest  the rules on code they must and must not count
    python -I Tools/offline/checklint.py --update    write the baseline (counts only go down: refused if one went up)
    python -I Tools/offline/checklint.py --update --adopt RULE   a NEW rule's first baseline: its counts as they stand

A ratchet like stepslint.py (that one is for Dev's in-game tests):
Tools/offline/checklint-baseline.txt holds, per file and rule, how many copies the
old checks still have. A file may have fewer (moving one to the kit, when it's
touched anyway), never more, and a new file starts at none. Exit 1 on any rise.

A copy that must differ from the kit's says why, on its first line or the one above:
    -- (own: <why the kit's won't do>)
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASELINE = os.path.join(HERE, "checklint-baseline.txt")
SKIP = {"checkkit.lua"}

LOCAL = re.compile(r"^([ \t]*)local function (\w+)\b(.*)$")
OWN = re.compile(r"\(own: [^\s)]")
# A stand-in timer that keeps the function to run later; one that runs it at once or drops it isn't a clock.
AFTER = re.compile(r"\bAfter\s*=\s*function\b")
KEEPS = re.compile(r"\+ 1\]\s*=|\btable\.insert\(")


def functions(lines):
    """(line number, name, text) of each `local function`: to the `end` at its own indent, or its one line."""
    for i, line in enumerate(lines):
        m = LOCAL.match(line)
        if not m:
            continue
        indent, name, rest = m.groups()
        last = i
        if not re.search(r"\bend\s*(--.*)?$", rest):
            closing = re.compile(re.escape(indent) + r"end\b")
            for j in range(i + 1, len(lines)):
                if closing.match(lines[j]):
                    last = j
                    break
        yield i + 1, name, "\n".join(lines[i:last + 1])


def kinds(name, body):
    """The rules a local function breaks."""
    if re.search(r"""["']PASS\b""", body) and re.search(r"""["']FAIL\b""", body) and body.count("\n") < 15:
        yield "own-check"
    elif re.match(r"Check$|Expect$", name) and re.search(r"(\w+) = \1 \+ 1", body) and "FAIL" in body:
        yield "own-check"
    if name.startswith("Click") and re.search(r"""GetScript\(["']OnClick["']\)\(""", body) and body.count("\n") < 6:
        yield "own-click"
    if name in ("Upvalue", "Up", "UpValue", "GetUpvalue") and "debug.getupvalue" in body:
        yield "own-upvalue"
    if "settingKey" in body and re.search(r"GetChildren|_children", body):
        yield "own-find"
    if name in ("Has", "Count") and re.search(r"\b\w+:find\(", body) and "ipairs(" in body and body.count("\n") < 8:
        yield "own-has"


USE = {
    "own-check": "Kit.Check(name, ok, detail) / Kit.Is / Kit.Near, and Kit.Done() at the end",
    "own-clock": "Kit.Clock(): clock.Install, clock.Advance(seconds), clock.RunWaiting()",
    "own-click": "Kit.Click(button)",
    "own-upvalue": "Kit.Upvalue(fn, name)",
    "own-find": "Kit.FindSetting(root, key)",
    "own-has": "Kit.Has(lines, text) / Kit.Count(lines, text)",
}


def copies(text):
    """[(line number, rule)] in one check's source."""
    lines = text.replace("\r\n", "\n").split("\n")

    def own(number):
        return any(OWN.search(line) for line in lines[max(0, number - 2):number])

    out = [(number, rule) for number, name, body in functions(lines) for rule in kinds(name, body) if not own(number)]
    for i, line in enumerate(lines):
        m = AFTER.search(line)
        if m and not own(i + 1):
            # (Its own body: to where it closes on this line, or the next two.)
            body = line[m.start():]
            if not re.search(r"\bend\b", body):
                body += "\n" + "\n".join(lines[i + 1:i + 3])
            if KEEPS.search(body):
                out.append((i + 1, "own-clock"))
    return sorted(out)


def scan(folder=HERE):
    found = {}
    for path in sorted(glob.glob(os.path.join(folder, "*.lua"))):
        name = os.path.basename(path)
        if name in SKIP:
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            for number, rule in copies(f.read()):
                found.setdefault((name, rule), []).append(number)
    return found


def load():
    base = {}
    if os.path.exists(BASELINE):
        with open(BASELINE, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith("#"):
                    name, rule, n = line.split()
                    base[(name, rule)] = int(n)
    return base


def rises(now, base):
    """{(file, rule): (was, is)} for every count over the baseline's."""
    return {k: (base.get(k, 0), n) for k, n in now.items() if n > base.get(k, 0)}


def selftest():
    def rules(code):
        return [rule for _, rule in copies(code)]

    check = ('local function Check(name, ok)\n\tif not ok then fails = fails + 1 end\n'
             '\tprint((ok and "PASS " or "FAIL ") .. name)\nend\n')
    cases = [
        ("a hand-made Check is counted", rules(check) == ["own-check"]),
        ("under any name", rules(check.replace("Check", "Expect")) == ["own-check"]),
        ("inside another function", rules("do\n" + "\n".join("\t" + l for l in check.split("\n")) + "\nend") == ["own-check"]),
        ("with Windows line ends", rules(check.replace("\n", "\r\n")) == ["own-check"]),
        ("printing only its FAILs", rules('local function Check(ok, text)\n\ttried = tried + 1\n'
                                          '\tif not ok then print("FAIL " .. text) end\nend') == ["own-check"]),
        ("not one that says why", rules("-- (own: the kit can't vouch for itself)\n" + check) == []),
        ("saying nothing isn't a why", rules("-- (own: )\n" + check) == ["own-check"]),
        ("not the kit's, given a short name", rules("local Check = Kit.Check\nKit.Done()") == []),
        ("not a helper on top of the kit's", rules('local function Row(key)\n\tKit.Check(key, Kit.FindSetting(p, key))\nend') == []),
        ("a list of timers is counted, once",
         rules("C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end") == ["own-clock"]),
        ("in a table, over lines", rules("C_Timer = {\n\tAfter = function(s, fn)\n\t\tqueue[#queue + 1] = fn\n\tend,\n}") == ["own-clock"]),
        ("not a timer that does nothing", rules("C_Timer.After = function() end\nlist[#list + 1] = 1") == []),
        ("not one that runs at once", rules("C_Timer.After = function(_, fn) fn() end") == []),
        ("a hand-made click is counted", rules('local function Click(b) b:GetScript("OnClick")(b, "LeftButton") end') == ["own-click"]),
        ("not one through the kit", rules("local function ClickRow(key) Kit.Click(Kit.FindSetting(p, key)) end") == []),
        ("a hand-made upvalue reader is counted",
         rules("local function Up(fn, name)\n\tfor i = 1, 80 do\n\t\tlocal n, v = debug.getupvalue(fn, i)\n\tend\nend") == ["own-upvalue"]),
        ("a hand-made search by setting is counted",
         rules("local function Walk(f)\n\tif f.settingKey == key then return f end\n"
               "\tfor _, c in ipairs({ f:GetChildren() }) do Walk(c) end\nend") == ["own-find"]),
        ("a hand-made look through a log is counted",
         rules("local function Has(log, text)\n\tfor _, line in ipairs(log) do\n\t\tif line:find(text) then return line end\n"
               "\tend\nend") == ["own-has"]),
        ("not another kind of Has", rules("local function Has(unit) return U[unit] ~= nil end") == []),
        ("a new file's copy is a rise", rises({("new.lua", "own-check"): 1}, {("old.lua", "own-check"): 1})
         == {("new.lua", "own-check"): (0, 1)}),
        ("the same or fewer isn't", rises({("a.lua", "own-check"): 1}, {("a.lua", "own-check"): 2}) == {}),
        ("with no baseline, all are", len(rises({("a.lua", "own-check"): 1}, {})) == 1),
        ("the kit is there", os.path.exists(os.path.join(HERE, "checkkit.lua"))),
    ]
    for name, ok in cases:
        print(("PASS " if ok else "FAIL ") + name)
    return 0 if all(ok for _, ok in cases) else 1


def main():
    if "--selftest" in sys.argv:
        return selftest()
    where = scan()
    now, base = {k: len(v) for k, v in where.items()}, load()
    if "--list" in sys.argv:
        for (name, rule), numbers in sorted(where.items()):
            for number in numbers:
                print("Tools/offline/%s:%d %s" % (name, number, rule))
        return 0
    rose = rises(now, base)
    files = len({name for name, _ in now})
    if "--update" in sys.argv:
        adopt = set(sys.argv[sys.argv.index("--adopt") + 1:]) if "--adopt" in sys.argv else set()
        rose = {k: v for k, v in rose.items() if k[1] not in adopt}
        if rose:
            print("refused: these went up (take the kit's, Tools/offline/checkkit.lua):")
            for (name, rule), (a, b) in sorted(rose.items()):
                print("  %s %s: %d -> %d" % (name, rule, a, b))
            return 1
        with open(BASELINE, "w", encoding="utf-8", newline="\n") as f:
            f.write("# Tools/offline/checklint.py: copies of checkkit.lua's helpers the old checks still make (only goes down)\n")
            for (name, rule), n in sorted(now.items()):
                f.write("%s %s %d\n" % (name, rule, n))
        print("baseline written: %d copies in %d files" % (sum(now.values()), files))
        return 0
    for (name, rule), (a, b) in sorted(rose.items()):
        lines = ", ".join(str(n) for n in where[(name, rule)])
        print("FAIL Tools/offline/%s: %s %d -> %d (line %s): use %s" % (name, rule, a, b, lines, USE[rule]))
    if rose:
        print("  (checkkit.lua's head shows how; one that must differ says why: -- (own: <why>))")
    gone = sum(n - now.get(k, 0) for k, n in base.items() if now.get(k, 0) < n)
    print("%s checklint: %d copies left in %d files%s" % (
        "FAIL" if rose else "PASS", sum(now.values()), files,
        "; %d fewer than the baseline (run --update to keep it)" % gone if gone and not rose else ""))
    return 1 if rose else 0


if __name__ == "__main__":
    sys.exit(main())
