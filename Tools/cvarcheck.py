"""Every game setting (CVar) the shipped code touches, and how the player's own
value gets back. From the repo root:

    python -I Tools/cvarcheck.py            the check (prerelease runs it, so every /checkup and /release)
    python -I Tools/cvarcheck.py new        the missing ledger lines, to classify and paste in
    python -I Tools/cvarcheck.py selftest

The user, 2026-12-12: "we should make sure anything we touch gets put back" and
"our release and checkup flag any new CVAR to make sure it gets reset", after
CineMode's nameplate settings stayed on for a player who removed the addon.

Tools/cvars-owned.txt is the ledger. Two kinds of line:

    name  | <setting> | <how>
    write | <file> | <the code line> | <how>

A line written the same more than once in a file ends " (x3)", so one more of it
counts as new. A setting name or a write in the shipped code (what Cinematic.toc loads) with no
line FAILs, and so does a line no longer in the code. "write" lines are what
catch a setting whose name is only in a variable. How:

    hold            through ns.CVarSet, ns.SaveCVar or the speed keeper: put
                    back by Core.lua's logout (logoutletgomatrix.lua tries every set)
    own <test>      its own code puts it back; <test>, in Tools/offline, proves
                    it: file.lua, or file.lua:word with a word the test has
    player <why>    the player's own pick, meant to stay
    session <why>   the game itself forgets it
    dev <why>       only in the dev copy, or a debug command
    read            never written (names only)

A setting held by a ns.CVarSet but listed as read FAILs. What it can't see: a
name built from pieces, unless its write is new too.
"""
import collections
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEDGER = "Tools/cvars-owned.txt"
HOWS = ("hold", "own", "player", "session", "dev", "read")

# Names where only a setting's name can be.
RE_CALL = re.compile(r'\b(?:SetCVar|GetCVar|GetCVarBool|GetCVarDefault|GetCVarInfo|SetCVarBitfield|GetCVarBitfield|'
                     r'SetTempCVar|SaveCVar|RestoreCVar|SetYourCVar|KeepYourCVar|HoldSpeed|IsCVarHeld|CVarHolder)'
                     r'\s*[(,]\s*"(\w+)"')
RE_PCALL = re.compile(r'pcall\(\s*(?:C_CVar\.)?(?:Set|Get)\w*CVar\w*\s*,\s*"(\w+)"')
RE_FIELD = re.compile(r'\b\w*cvar\w*\s*=\s*"(\w+)"', re.I)
# Names by their look, anywhere in quotes or as a table's key.
LOOK = (r'(?:nameplateShow|nameplateM|nameplate\w*Inset|UnitName[A-Z]|SoftTarget|Sound_[A-Z]|test_camera|'
        r'floatingCombatText|findYourself|raidFramesDisplay|WorldText[A-Z])')
RE_LOOK = re.compile(r'"(%s\w*)"|\b(%s\w*)\s*=\s*["\d]' % (LOOK, LOOK))
RE_WORD = re.compile(r'"(\w{4,})"|\b(\w{4,})\s*=\s*["\d]')
RE_WRITE = re.compile(r'\bSetCVar\w*\s*[(,]|\bSetTempCVar\s*[(,]|\bConsoleExec\s*[(,]|\bSetConsoleVariable\s*[(,]|'
                      r'=\s*(?:C_CVar\.)?SetCVar\w*\s*$')  # (the last: kept under another name)
RE_QUOTED = re.compile(r'"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'')
RE_SET = re.compile(r'\bns\.CVarSet\(')


def code_of(line):
    """The line without its comment (a -- inside quotes kept)."""
    quote = None
    i = 0
    while i < len(line):
        c = line[i]
        if quote:
            if c == "\\":
                i += 1
            elif c == quote:
                quote = None
        elif c in "\"'":
            quote = c
        elif line.startswith("--", i):
            return line[:i]
        i += 1
    return line


def known_names():
    """{lower: name} from the game's own lists on this PC (Tools/engine/cvars.py); {} without them."""
    out = {}
    for path in glob.glob(os.path.join(ROOT, "Tools", "engine", "api", "*-cvars.txt")):
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                parts = line.split("\t")
                if parts[0] == "cvar":
                    out[parts[1].lower()] = parts[1]
    return out


def names_in(text, known):
    """Every setting name in a file's code."""
    found = set()
    for line in text.splitlines():
        code = code_of(line)
        for pattern in (RE_CALL, RE_PCALL, RE_FIELD, RE_LOOK):
            for m in pattern.finditer(code):
                found.add(next(g for g in m.groups() if g))
        for m in RE_WORD.finditer(code):
            word = m.group(1) or m.group(2)
            # (A plain word, portal or linear, is also some setting's name: only ones that look like a name.)
            if word.lower() in known and (re.search(r"[a-z][A-Z]|_", word)):
                found.add(word)
    return found


def held_in(text):
    """The names inside this file's ns.CVarSet(...) calls."""
    code = "\n".join(code_of(l) for l in text.splitlines())
    found = set()
    for m in RE_SET.finditer(code):
        depth, i = 1, m.end()
        while i < len(code) and depth:
            depth += {"(": 1, ")": -1}.get(code[i], 0)
            i += 1
        for k in re.finditer(r"\b(\w{4,})\s*=\s*\"[^\"]*\"", code[m.end():i]):
            found.add(k.group(1))
    return found


def writes_in(text):
    """Each write, its code with the spaces evened out."""
    out = []
    for line in text.splitlines():
        code = code_of(line)
        if RE_WRITE.search(RE_QUOTED.sub('""', code)):  # (a hook's "SetCVar" is only its name)
            out.append(" ".join(code.split()))
    return out


def shipped(read):
    """Cinematic.toc's code files, through read(path) -> text or None."""
    out = []
    for line in (read("Cinematic.toc") or "").splitlines():
        line = line.strip().lstrip("﻿").replace("\\", "/")
        if line.endswith(".lua") and not line.startswith(("#", "Locales/", "Dev/")):
            out.append(line)
    return out


def scan(read, known):
    """(names {lower: name}, held {lower}, writes Counter{(file, code)}) of a tree."""
    names, held, writes = {}, set(), collections.Counter()
    for path in shipped(read):
        text = read(path)
        if not text or "CVar" not in text and not known:
            continue
        for name in names_in(text, known):
            names.setdefault(name.lower(), name)
        held |= {n.lower() for n in held_in(text)}
        for code, n in collections.Counter(writes_in(text)).items():
            writes[(path, code + (" (x%d)" % n if n > 1 else ""))] = n
    return names, held, writes


def flags(old_read, new_read):
    """For Tools/release-audit.py impact: what a release starts or stops touching."""
    known = known_names()
    (a, _, wa), (b, _, wb) = scan(old_read, known), scan(new_read, known)
    out = ["CVAR     GONE  %s" % a[k] for k in sorted(set(a) - set(b))]
    out += ["CVAR     NEW   %s" % b[k] for k in sorted(set(b) - set(a))]
    out += ["CVAR     NEW   write in %s: %s" % k for k in sorted(wb) if wb[k] > wa.get(k, 0)]
    return out


def parse(text):
    """(names {lower: (name, how)}, writes {(file, code): how}, bad lines)."""
    names, writes, bad = {}, {}, []
    for n, line in enumerate((text or "").splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        # (A write's code may have a | of its own: the file first, the how last.)
        kind, _, rest = line.partition(" | ")
        body, _, how = rest.rpartition(" | ")
        if kind.strip() == "name" and body:
            names[body.strip().lower()] = (body.strip(), how.strip())
        elif kind.strip() == "write" and " | " in body:
            path, _, code = body.partition(" | ")
            writes[(path.strip(), code.strip())] = how.strip()
        else:
            bad.append("%s:%d: not a ledger line: %s" % (LEDGER, n, line[:100]))
    return names, writes, bad


def judge(found, ledger, read):
    """The problems, one line each."""
    names, held, writes = found
    led_names, led_writes, out = ledger
    out = list(out)
    for k in sorted(set(names) - set(led_names)):
        out.append("NEW setting %s: how does the player's own get back?" % names[k])
    for k in sorted(set(writes) - set(led_writes)):
        out.append("NEW write in %s: %s" % k)
    for k in sorted(set(led_names) - set(names)):
        out.append("no longer in the code: name | %s" % led_names[k][0])
    for k in sorted(set(led_writes) - set(writes)):
        out.append("no longer in the code: write | %s | %s" % k)
    hows = [("name %s" % led_names[k][0], led_names[k][1], k) for k in sorted(led_names)]
    hows += [("write %s: %s" % k, led_writes[k], None) for k in sorted(led_writes)]
    for what, how, name in hows:
        word, _, rest = how.partition(" ")
        if word not in HOWS or (word == "read" and name is None):
            out.append("%s: \"%s\" isn't one of %s" % (what, how, ", ".join(HOWS)))
        elif word == "read" and name in held:
            out.append("%s: listed as read, but a ns.CVarSet writes it" % what)
        elif word == "own":
            test, _, has = rest.partition(" ")[0].partition(":")
            text = read("Tools/offline/" + test) if test else None
            if text is None:
                out.append("%s: no test Tools/offline/%s" % (what, test or "(none named)"))
            elif has and has not in text:
                out.append("%s: Tools/offline/%s has no \"%s\"" % (what, test, has))
        elif word in ("player", "session", "dev") and not rest:
            out.append("%s: say why after \"%s\"" % (what, word))
    return out


def read_file(path):
    try:
        with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
            return f.read()
    except OSError:
        return None


def check():
    known = known_names()
    found = scan(read_file, known)
    ledger = parse(read_file(LEDGER))
    if not known:
        # (Without the game's list some names can't be told: their lines aren't stale.)
        for k in set(ledger[0]) - set(found[0]):
            del ledger[0][k]
    problems = judge(found, ledger, read_file)
    for p in problems:
        print("FAIL  " + p)
    if problems:
        print("Give each its line in %s (how: Tools/cvarcheck.py's top). A new write: ns.CVarSet or ns.SaveCVar "
              "instead, else a writer in Tools/offline/cvarputbackmatrix.lua." % LEDGER)
    count = collections.Counter(how.split(" ")[0] for _, how in ledger[0].values())
    print("%s  game settings: %d named, %d writes, every one with a way back (%s)%s" % (
        "FAIL" if problems else "PASS", len(found[0]), sum(found[2].values()),
        ", ".join("%d %s" % (count[h], h) for h in HOWS if count[h]),
        "" if known else "; the game's own list isn't on this PC, names matched by their look only"))
    return not problems


def new():
    found = scan(read_file, known_names())
    names, writes, _ = parse(read_file(LEDGER))
    for k in sorted(set(found[0]) - set(names)):
        print("name | %s | %s" % (found[0][k], "hold" if k in found[1] else "?"))
    for path, code in sorted(set(found[2]) - set(writes)):
        print("write | %s | %s | ?" % (path, code))


def selftest():
    fails = []

    def ok(name, cond):
        print("%s  %s" % ("PASS" if cond else "FAIL", name))
        if not cond:
            fails.append(name)
    files = {
        "Cinematic.toc": "## Interface: 1\nA.lua\nDev\\T.lua\nLocales\\x.lua\n",
        "A.lua": 'local S = ns.CVarSet("x", "y", { values = { nameplateShowAll = "1" } })\n'
                 'SetCVar("farclip", v) -- SetCVar("inComment", 1)\n'
                 'pcall(SetCVar, cvar, value)\n'
                 'hooksecurefunc("SetCVar", fn)\n'
                 'local k = { cvar = "rippleDetail" }\n'
                 'print("portal", "shadowRt")\n',
        "Dev/T.lua": 'SetCVar("devOnly", 1)\n',
        "Tools/offline/t.lua": "fishing",
    }
    known = {"portal": "portal", "shadowrt": "shadowRt"}
    found = scan(files.get, known)
    ok("names: a set's, a call's, a field's, a known one", set(found[0]) == {"nameplateshowall", "farclip",
                                                                            "rippledetail", "shadowrt"})
    ok("a set's names are held", found[1] == {"nameplateshowall"})
    ok("writes: calls and pcalls, no hooks, no comments", set(found[2]) == {
        ("A.lua", 'SetCVar("farclip", v)'), ("A.lua", "pcall(SetCVar, cvar, value)")})
    good = ('name | nameplateShowAll | hold\nname | farclip | own t.lua:fishing\nname | rippleDetail | player a slider\n'
            'name | shadowRt | read\nwrite | A.lua | SetCVar("farclip", v) | own t.lua\n'
            'write | A.lua | pcall(SetCVar, cvar, value) | hold\n')

    def run(text):
        return judge(found, parse(text), files.get)
    ok("all listed: nothing to say", run(good) == [])
    again = dict(files, **{"A.lua": files["A.lua"] + "pcall(SetCVar, cvar, value)\n"})
    ok("the same write once more fails", any("NEW write in A.lua: pcall(SetCVar, cvar, value) (x2)" in p
                                             for p in judge(scan(again.get, known), parse(good), files.get)))
    ok("SetCVar kept under another name is a write", writes_in("local Set = SetCVar") == ["local Set = SetCVar"])
    ok("a new setting fails", any("NEW setting farclip" in p for p in run(good.replace(
        "name | farclip | own t.lua:fishing\n", ""))))
    ok("a new write fails", any("NEW write in A.lua: pcall" in p for p in run(good.replace(
        "write | A.lua | pcall(SetCVar, cvar, value) | hold\n", ""))))
    ok("a line no longer in the code fails", any("no longer" in p for p in run(good + "name | oldOne | hold\n")))
    ok("a held one listed as read fails", any("ns.CVarSet writes it" in p for p in run(good.replace(
        "nameplateShowAll | hold", "nameplateShowAll | read"))))
    ok("a missing test fails", any("no test" in p for p in run(good.replace("own t.lua:", "own gone.lua:"))))
    ok("a writer its test doesn't have fails", any('has no "nope"' in p for p in run(good.replace(
        "t.lua:fishing", "t.lua:nope"))))
    ok("player with no why fails", any("say why" in p for p in run(good.replace("player a slider", "player"))))
    ok("an unclassified line fails", any("isn't one of" in p for p in run(good.replace("shadowRt | read",
                                                                                     "shadowRt | ?"))))
    before = dict(files, **{"A.lua": 'SetCVar("farclip", v)\nGetCVar("oldOne")\n'})
    said = flags(before.get, files.get)
    ok("impact: new names, gone names, new writes", "CVAR     NEW   rippleDetail" in said
       and "CVAR     GONE  oldOne" in said and "CVAR     NEW   write in A.lua: pcall(SetCVar, cvar, value)" in said
       and not any("farclip" in l for l in said))
    print("cvarcheck selftest: %s" % ("%d FAILED" % len(fails) if fails else "all passed"))
    return not fails


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "selftest":
        sys.exit(0 if selftest() else 1)
    if what == "new":
        new()
        sys.exit(0)
    sys.exit(0 if check() else 1)
