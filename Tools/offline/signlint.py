"""Every sign the addon draws is one its font has: measured in the game, never assumed (B310).

    python -I Tools/offline/signlint.py              check: every sign used is on the list as ok (exit 1)
    python -I Tools/offline/signlint.py --write      the signs to measure into Dev/CyrillicTest.lua's block (after a new sign)
    python -I Tools/offline/signlint.py --take <id>  a run's results onto the list (queue: cyrillic signs)
    python -I Tools/offline/signlint.py --set <way> <U+XXXX> <ok|missing|wrong> "<why>"   what a shot showed
    python -I Tools/offline/signlint.py --selftest

B310 (2026-12-29): the game's Russian font has no "·", so every Russian line with one had a box for 8 weeks; the checks
before it looked for fonts with no Russian letters and for letters cut in half, never at a sign.

A line is drawn whole in one font, its alphabet's. So per way (a font a line can be drawn in), the signs that can stand in
such a line: those typed in the code, and those in that language's translations. A sign is any character past ASCII that
isn't one of the alphabet's own letters. Tools/offline/signs-measured.txt has each with its answer:
    ok       draws        missing  a box        wrong  another sign (Russian draws the half sign as S)
A sign not on it: measure it (--write, queue `cyrillic signs`, --take <id>, then look at its shot), or use one that is.
ns.DOT, ns.GO and ns.INTO (Locales.lua) are the dot and the arrows, each language's own; the dot has its own rule in utf8lint.py.
"""
import glob
import os
import re
import subprocess
import sys
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LIST = os.path.join(ROOT, "Tools", "offline", "signs-measured.txt")
TEST = os.path.join(ROOT, "Dev", "CyrillicTest.lua")
START, END = "-- SIGNS: written by Tools/offline/signlint.py --write\n", "-- SIGNS END\n"
SKIP_DIRS = {"Tools", "Dev", "Libs", "Locales", ".claude", ".git", "Logs", "out", "Media", "docs"}
# way: (the languages whose words are drawn in it, checked at a commit). The rest are measured to know, not held to.
WAYS = {
    "latin": (("deDE", "esES", "frFR", "itIT", "ptBR"), True),
    "russian": (("ruRU",), True),
    "korean": (("koKR",), True),       # (as a game in another language draws it)
    "korean2002": (("koKR",), False),  # (the file a Korean game has)
    "chinese": (("zhCN",), True),
    "taiwan": (("zhTW",), False),      # (its file, blei00d, is in no client here: can't be measured)
    "arial": (("ruRU",), False),       # (Arial Narrow: numbers and the Style pages' small words)
}
# Typed in the code to read a text or to name a key, not as part of a line in another alphabet.
NOT_DRAWN = {
    "UI/CooldownRing.lua": "\u00a0\u202f\u2009",  # (the thousands signs it reads past)
    "Visions/CombatVision.lua": "÷",              # (the one letter-like sign with no capital)
    "QoL/KeyboardMap.lua": "´²¨",                 # (keys' names: a key's one sign, never in a line)
}
LITERAL = re.compile(r'"(?:[^"\\\n]|\\.)*"')
READS = re.compile(r"[:.](?:gsub|find|match|gmatch)\($")
ENTRY = re.compile(r'^L\[("(?:[^"\\]|\\.)*")\] = (.*)$')


def words(literal):
    """A quoted Lua text's characters, its \\ddd bytes read."""
    return re.sub(r"(?:\\\d{1,3})+", lambda m: bytes(int(b) & 255 for b in re.findall(r"\\(\d{1,3})", m.group()))
                  .decode("utf-8", "ignore"), literal)


def own_letter(ch, way):
    if way in ("russian", "arial"):
        return "\u0400" <= ch <= "\u04ff"
    if way.startswith("korean"):
        return "\uac00" <= ch <= "\ud7a3" or "\u1100" <= ch <= "\u11ff" or "\u3130" <= ch <= "\u318f"
    if way in ("chinese", "taiwan"):
        return "\u3400" <= ch <= "\u9fff"
    return False


def signs(text):
    return {ch for ch in text if ord(ch) > 126 and unicodedata.category(ch) != "Cc"}


def in_code(source, name=""):
    """(the signs typed in drawn texts, the signs in L["..."] keys) of one file."""
    typed, keys = set(), set()
    for line in source.split("\n"):
        if not signs(line) and not re.search(r"\\\d", line):
            continue
        for m in LITERAL.finditer(line):
            before = line[:m.start()]
            if "--" in LITERAL.sub("", before):
                break
            found = signs(words(m.group()))
            if before.endswith("L["):
                keys |= found
            elif not READS.search(before.rstrip()) and "gsub(" not in line:
                # (Letters typed in the code are words to look for, or a language's name: never in another's line.)
                typed |= {ch for ch in found if unicodedata.category(ch)[0] != "L"} - set(NOT_DRAWN.get(name, ""))
    return typed, keys


def shipped():
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.lua"), recursive=True)):
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        if rel.split("/")[0] not in SKIP_DIRS:
            yield rel, open(path, encoding="utf-8", errors="replace").read()


def used():
    """{(way, sign): where first seen}"""
    typed, keys, out = {}, {}, {}
    for rel, source in shipped():
        a, b = in_code(source, rel)
        if rel == "Changelog.lua":  # (shown through L)
            a, b = set(), a | b
        for ch in a:
            typed.setdefault(ch, rel)
        for ch in b:
            keys.setdefault(ch, rel)
    typed.pop("·", None)  # (utf8lint's dot rule refuses it in the code)
    for way, (langs, _) in WAYS.items():
        here = dict(typed)
        if way == "latin":
            here.update({ch: rel for ch, rel in keys.items() if ch not in here})
        if way not in ("russian", "arial"):
            here["·"] = "Locales/Locales.lua (ns.DOT)"
        if way not in ("chinese", "taiwan"):
            here["»"] = here["›"] = "Locales/Locales.lua (ns.GO, ns.INTO)"
        for lang in langs:
            for number, line in enumerate(open(os.path.join(ROOT, "Locales", lang + ".lua"), encoding="utf-8"), 1):
                m = ENTRY.match(line.rstrip("\n"))
                if m:
                    for ch in signs(words(m.group(2))):
                        here.setdefault(ch, f"Locales/{lang}.lua:{number}")
        out.update({(way, ch): where for ch, where in here.items() if not own_letter(ch, way)})
    return out


def load():
    known = {}
    if os.path.exists(LIST):
        for line in open(LIST, encoding="utf-8"):
            if line.strip() and not line.startswith("#"):
                way, code, answer, why = (line.split("#")[0].split() + ["", ""])[:3] + [line.split("#", 1)[-1].strip()]
                known[(way, chr(int(code[2:], 16)))] = (answer, why)
    return known


def save(known):
    with open(LIST, "w", encoding="utf-8", newline="\n") as f:
        f.write("# Tools/offline/signlint.py: each sign in each font, as the game draws it. ok, missing (a box), wrong (another sign)\n")
        for (way, ch), (answer, why) in sorted(known.items(), key=lambda e: (list(WAYS).index(e[0][0]), e[0][1])):
            f.write(f"{way} U+{ord(ch):04X} {answer} # {why}\n")


def block(need, known):
    """The test's table: way -> answer -> its signs, as bytes (a narrow space can't be read in a source)."""
    out = [START, "local SIGNS = {\n"]
    for way in WAYS:
        by = {}
        for w, ch in set(need) | set(known):
            if w == way:
                by.setdefault(known.get((w, ch), ("new",))[0], []).append(ch)
        rows = []
        for answer in ("ok", "missing", "wrong", "new"):
            if by.get(answer):
                text = "".join("".join(f"\\{b}" for b in ch.encode("utf-8")) for ch in sorted(by[answer]))
                rows.append(f'\t\t{answer} = "{text}",\n')
        out.append(f"\t{way} = {{\n{''.join(rows)}\t}},\n")
    return "".join(out + ["}\n", END])


def write_block(need, known):
    raw = open(TEST, encoding="utf-8", newline="").read()
    text = raw.replace("\r\n", "\n")
    i, j = text.index(START), text.index(END) + len(END)
    text = text[:i] + block(need, known) + text[j:]
    open(TEST, "w", encoding="utf-8", newline="").write(text.replace("\n", "\r\n") if "\r\n" in raw else text)


def problems(need, known):
    out = []
    for (way, ch), where in sorted(need.items()):
        answer = known.get((way, ch), ("not measured",))[0]
        if WAYS[way][1] and answer != "ok":
            out.append(f"{where}: U+{ord(ch):04X} {unicodedata.name(ch, '?').lower()} in {way}: {answer}")
    return out


def take(run):
    log = subprocess.run([sys.executable, "-I", os.path.join(ROOT, ".claude", "skills", "test", "read_log.py"),
                          "testQueue_" + run], capture_output=True, cwd=ROOT).stdout.decode("utf-8", "replace")
    known, count = load(), 0
    for way, rest in re.findall(r"SIGNS (\w+):((?: U\+[0-9A-F]+=\w+)+)", log):
        for code, answer in re.findall(r"U\+([0-9A-F]+)=(\w+)", rest):
            key = (way, chr(int(code, 16)))
            answer = "missing" if answer == "same" else "ok"
            if "shot" in known.get(key, ("", ""))[1]:
                continue  # (what a shot showed stands: a sign can be just as wide as the box)
            known[key] = (answer, "run " + run)
            count += 1
    if not count:
        print("no SIGNS lines in run " + run)
        return 1
    save(known)
    write_block(used(), known)
    print(f"{count} answers from run {run}; missing: " +
          (", ".join(f"{w} U+{ord(c):04X}" for (w, c), a in sorted(known.items()) if a[0] == "missing") or "none"))
    return 0


def selftest():
    drawn = in_code('fs:SetText("a \\194\\183 b") x = L["1½ min"] y = z:find("°") -- "→"')
    fixture = {("russian", "½"): "Locales/ruRU.lua:1", ("russian", "»"): "x", ("arial", "½"): "x"}
    cases = [
        ("B310's dot, as bytes, is a drawn sign", drawn[0] == {"·"}),
        ("a key's sign is English only", drawn[1] == {"½"}),
        ("a comment's and a search's are not drawn", "→" not in drawn[0] and "°" not in drawn[0]),
        ("a letter typed in the code isn't a sign", in_code('x = "Français ждать"')[0] == set()),
        ("Russian letters are not signs in Russian", own_letter("ж", "russian") and not own_letter("ж", "latin")),
        ("a sign nobody measured is refused", len(problems(fixture, {("russian", "»"): ("ok", "")})) == 1),
        ("a sign the font lacks is refused", len(problems({("russian", "·"): "x"}, {("russian", "·"): ("missing", "")})) == 1),
        ("a sign it draws wrong is refused", len(problems({("russian", "½"): "x"}, {("russian", "½"): ("wrong", "")})) == 1),
        ("a measured one passes", not problems({("russian", "»"): "x"}, {("russian", "»"): ("ok", "")})),
    ]
    for name, ok in cases:
        print(("PASS " if ok else "FAIL ") + name)
    return 0 if all(ok for _, ok in cases) else 1


def main():
    args = sys.argv[1:]
    if "--selftest" in args:
        return selftest()
    if args[:1] == ["--take"]:
        return take(args[1])
    need, known = used(), load()
    if args[:1] == ["--set"]:
        way, code, answer, why = args[1:5]
        assert way in WAYS and answer in ("ok", "missing", "wrong"), "way or answer unknown"
        known[(way, chr(int(code[2:], 16)))] = (answer, "shot: " + why)
        save(known)
        write_block(need, known)
        return 0
    if "--write" in args:
        write_block(need, known)
        print("written; not measured: %d" % sum(k not in known for k in need))
        return 0
    bad = problems(need, known)
    for line in bad:
        print("FAIL " + line)
    text = open(TEST, encoding="utf-8").read()
    if START in text and block(need, known) not in text:
        print("FAIL Dev/CyrillicTest.lua's signs are behind: run --write")
        bad.append("block")
    if bad:
        print("(use a sign on Tools/offline/signs-measured.txt, or measure it: this file's head says how)")
    print(f"{'FAIL' if bad else 'PASS'} signlint: {len(need)} signs in {len(WAYS)} fonts, {len(bad)} to look at")
    return 1 if bad else 0


sys.exit(main())
