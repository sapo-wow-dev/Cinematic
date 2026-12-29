"""Text from the game or a translation is cut, by byte, where a letter can be 2-3 bytes long (B134).

    python -I Tools/offline/utf8lint.py             check against the baseline
    python -I Tools/offline/utf8lint.py --selftest  the rules against the code of the failure they were made for
    python -I Tools/offline/utf8lint.py --update    write the baseline (counts only go down: refused if one went up)
    python -I Tools/offline/utf8lint.py --list      every hit with file:line (for the audit)

B134 (2026-12-22): `word:sub(1, 1):upper() .. word:sub(2)` on a Russian emote name left half a letter, a box
in the game. Rules, on the shipped Lua files (not Dev/, Tools/, Libs/, the Locales' own tables):

  capital  `x:sub(1, 1):upper()` (or :lower()): use ns.UpperFirst(x)
  cut      `x:sub(1, n)` / `x:sub(-n)` / `x:sub(n)` on a text-like name (name, label, title, text, word,
           line, msg, str, tip, desc, header, who...) or on L[...]: use ns.Utf8Cut(x, n), or utf8 whole
           letters; a hit that is only ever ASCII (a key, a token, a hex id) carries `-- utf8: ascii (why)`

  dot      the "·" sign written out in a drawn text: use ns.DOT (B310: the game's Russian font has no such sign and
           draws a box). L["..."] is fine, Locales.lua changes it; ruRU.lua's own words may have no "·", "½" or "→".

A line with `utf8: ascii` is skipped. A ratchet like stepslint: Tools/offline/utf8lint-baseline.txt holds,
per file and rule, the hits reviewed and left; a file may have fewer, never more; a new file starts at none.
Exit 1 on any rise.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BASELINE = os.path.join(ROOT, "Tools", "offline", "utf8lint-baseline.txt")
SKIP_DIRS = {"Tools", "Dev", "Libs", "Locales", ".claude", ".git", "Logs", "out"}
TEXTY = r"(?:name|label|title|text|word|words|line|msg|message|str|tip|desc|description|header|who|caption|heading|about|note)"
# (`sub(1, #prefix) == prefix` is a prefix test, whole by construction: not a cut.)
SUB = r":sub\(\s*(?:1\s*,(?!\s*#[\w.]+\s*\))[^)]*|-\s*\d+|\d+\s*)\)"

RULES = {
    "capital": (re.compile(r":sub\(\s*1\s*,\s*1\s*\)\s*:(?:upper|lower)\(\)"), "ns.UpperFirst(text)"),
    "cut": (re.compile(r"(?:\b\w*" + TEXTY + r"\w*|\bL\[[^\]]*\]|\))" + SUB, re.I),
            "ns.Utf8Cut(text, n) (whole letters), or `-- utf8: ascii (why)` when it is only ever ASCII"),
    "dot": (re.compile(r'(?<!L\[)"(?:[^"\\]|\\.)*?(?:·|\\194\\183)(?:[^"\\]|\\.)*"'),
            "ns.DOT (Locales.lua: Russian has its own), or a sign the Russian font has"),
}


def hits(text):
    """(rule, line number, line) for each hit; a `utf8: ascii` line, a comment line and the `1, 1` capital
    (already its own rule) are not counted twice."""
    found = []
    for number, line in enumerate(text.split("\n"), 1):
        if "utf8: ascii" in line or line.lstrip().startswith("--"):
            continue
        code = line.split(" -- ")[0]
        capital = RULES["capital"][0].search(code)
        if capital:
            found.append(("capital", number, line))
            code = RULES["capital"][0].sub("", code)
        # (Whole quoted texts first, so a closing quote is never taken for an opening one.)
        for quoted in re.finditer(r'"(?:[^"\\]|\\.)*"', code):
            if RULES["dot"][0].fullmatch(quoted.group()) and not code[:quoted.start()].endswith("L["):
                found.append(("dot", number, line))
        for _ in RULES["cut"][0].finditer(code):
            found.append(("cut", number, line))
    return found


def files():
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.lua"), recursive=True)):
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        if rel.split("/")[0] in SKIP_DIRS or "/" not in rel and rel.startswith(("deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN")):
            continue
        yield rel, path


def count(listing=False):
    found = {}
    for rel, path in files():
        text = open(path, encoding="utf-8", errors="replace").read()
        for rule, number, line in hits(text):
            if rule == "dot" and rel == "Changelog.lua":
                continue  # (its texts are shown through L)
            found[(rel, rule)] = found.get((rel, rule), 0) + 1
            if listing:
                print(f"{rel}:{number}: {rule}: {line.strip()[:120]}")
    russian = open(os.path.join(ROOT, "Locales", "ruRU.lua"), encoding="utf-8").read()
    for number, line in enumerate(russian.split("\n"), 1):
        if boxed_russian(line):
            found[("Locales/ruRU.lua", "dot")] = found.get(("Locales/ruRU.lua", "dot"), 0) + 1
            if listing:
                print(f"Locales/ruRU.lua:{number}: dot: {line.strip()[:120]}")
    return found


def boxed_russian(line):
    """A Russian translation with a sign the game's Russian font lacks (rule forever.font.russian-no-middle-dot)."""
    words = re.match(r'L\["(?:[^"\\]|\\.)*"\] = (.*)', line)
    return bool(words and re.search(r"[·½→]|\\194\\18[39]", words.group(1)))


def load():
    base = {}
    if os.path.exists(BASELINE):
        for line in open(BASELINE, encoding="utf-8"):
            line = line.strip()
            if line and not line.startswith("#"):
                name, rule, n = line.split()
                base[(name, rule)] = int(n)
    return base


def selftest():
    b134 = "return word:sub(1, 1):upper() .. word:sub(2)"
    cases = [
        ("B134's capital is counted", [h[0] for h in hits(b134)].count("capital") == 1),
        ("B134's capital is one hit, not also a cut of the same call", len(hits("x = label:sub(1, 1):upper()")) == 1),
        ("a text cut by byte is counted", len(hits("local short = title:sub(1, 20)")) == 1),
        ("a cut of L[...] is counted", len(hits('local s = L["Some words"]:sub(1, 5)')) == 1),
        ("a tail cut is counted", len(hits("local rest = label:sub(3)")) == 1),
        ("an ascii note exempts the line", len(hits("local k = name:sub(1, 3) -- utf8: ascii (a key)")) == 0),
        ("a key's cut is not counted", len(hits("local k = key:sub(1, 3)")) == 0),
        ("B310's dot is counted", [h[0] for h in hits('local SEPARATOR = " · "')] == ["dot"]),
        ("its bytes written out are counted", [h[0] for h in hits('S.DOT = "  \\194\\183  "')] == ["dot"]),
        ("a dot in L[...] is not counted", len(hits('x = L["%s · added by you"]:format(y) .. "z"')) == 0),
        ("ns.DOT is not counted", len(hits('x = "a" .. ns.DOT .. "b" -- (" · ")')) == 0),
        ("a dot in a Russian translation is counted", boxed_russian('L["%ds · Stop"] = "%d с · Стоп"')),
        ("a dot in only its English key is not", not boxed_russian('L["%ds · Stop"] = "%d с • Стоп"')),
        ("a comment is not counted", len(hits("-- label:sub(1, 20)")) == 0),
    ]
    bad = 0
    for name, ok in cases:
        bad += not ok
        print(("PASS " if ok else "FAIL ") + name)
    return 1 if bad else 0


def main():
    if "--selftest" in sys.argv:
        return selftest()
    if "--list" in sys.argv:
        count(listing=True)
        return 0
    now, base = count(), load()
    rose = {k: (base.get(k, 0), n) for k, n in now.items() if n > base.get(k, 0)} if base else {}
    if "--update" in sys.argv:
        if rose:
            print("refused: these went up (cut whole letters instead):")
            for (name, rule), (a, b) in sorted(rose.items()):
                print(f"  {name} {rule}: {a} -> {b}")
            return 1
        with open(BASELINE, "w", encoding="utf-8", newline="\n") as f:
            f.write("# Tools/offline/utf8lint.py: byte cuts of text the audit reviewed and left (only goes down)\n")
            for (name, rule), n in sorted(now.items()):
                f.write(f"{name} {rule} {n}\n")
        print(f"baseline written: {sum(now.values())} hits in {len({k[0] for k in now})} files")
        return 0
    for (name, rule), (a, b) in sorted(rose.items()):
        print(f"FAIL {name}: {rule} {a} -> {b}: use {RULES[rule][1]}")
    gone = sum(base.values()) - sum(min(base.get(k, 0), n) for k, n in now.items())
    print(f"{'FAIL' if rose else 'PASS'} utf8lint: {sum(now.values())} hits left in {len({k[0] for k in now})} files"
          f"{'; ' + str(gone) + ' fewer than the baseline (run --update to keep it)' if gone and not rose else ''}")
    return 1 if rose else 0


sys.exit(main())
