"""Lists the text no language has, plain strings looked up later too.

    python -I Tools/offline/locale_tables.py           how many each language lacks, and every English text once
    python -I Tools/offline/locale_tables.py --new     only text this copy has and HEAD doesn't
    python -I Tools/offline/locale_tables.py --check   that each shape of lookup below is still read right

Exit 1 when a language lacks any. The release skill's translations.py sees
only literal L["..."]: a tip in a table (tip = "Fades " .. "your UI") that a
row further down shows with L[def.tip] isn't one, so it stayed English in
every language (81 of the welcome window's texts in v2.1.55). This starts
from every lookup in the files players get (Cinematic.toc) and follows it back
to the strings it can be:

    L[def.tip]          every tip = "..." in that file
    L[a and b.x or "y"] each side of the and / or
    L[NAMES[id]]        the strings of NAMES = { ... } (ns.NAMES: in any file)
    L[title]            local title = "...", the list a for loop walks, or
                        what a call passes for the parameter
    ns.TranslateFields(list, "label", "tip")   those fields of that list
    ns.AddConflict({ label, about, tips })     Conflicts.lua looks them up

A field or name set from another one (tip = def.retailTip) is followed on.
Not followed: places in a row (L[entry[2]]), keys made by a function, page
names (RegisterSubpage) and What's new (Changelog.lua).
Tools/offline/locale_english.py sees those, by running the addon.
"""
import bisect
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
LANGS = ["deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"]
LOCALE_KEY = re.compile(r'^\s*L\[("(?:[^"\\]|\\.)*")\]\s*=', re.M)

TOKEN = re.compile(r"""
    (?P<long>--\[(?P<a>=*)\[.*?\](?P=a)\]|--[^\n]*|\s+)
  | (?P<block>\[(?P<b>=*)\[.*?\](?P=b)\])
  | (?P<str>"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')
  | (?P<num>0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)
  | (?P<name>[A-Za-z_]\w*)
  | (?P<op>\.\.\.|\.\.|==|~=|<=|>=|.)
""", re.X | re.S)
WORD = re.compile(r"[^\W\d_]{2}")
FORMAT = re.compile(r"%[-+#0]*\d*(?:\.\d+)?[sdifxXgcq%]|\|c\w{8}|\|r|\\n")
# Words for the code that a lookup can reach: "taxiOrbit", "CreateChatPanel", "HUD:bars", a picture's path, "slider".
CODE_WORD = re.compile(r"[a-z]+|\w*[a-z][A-Z]\w*|[\w ]+:[\w:]+|Interface\\.*|\(.*\)")
# Text that stays as it is in every language, whichever lookup reaches it.
LEFT_AS_IS = {
    # People and places in a page's preview.
    "Aelwyn", "Aerin", "Brakka", "Chen", "Darion", "Darkshore", "Elandra", "Gul'dan", "Kargash", "Malfurion", "Onyxia",
    "Pip", "Sylvanas", "Thandril", "Thornbrook", "Uther", "Valeera", "Varek", "Velmora",
    # Each language's own name, in the language list.
    "English", "Deutsch", "Español", "Français", "Italiano", "한국어", "Português (Brasil)", "Русский", "简体中文", "繁體中文",
    # The Edit Mode layout's own name (Tools/offline/locale_english.py keeps it too), and profiles long gone.
    "Personal Resource Centered", "Retail", "Forever",
    # A game option's name when the game has none, and a page's inner name with its label beside it.
    "Damage Meter", "Addon Find Frames", "Addon Not Running", "Addon Support Files",
    "UI Manager/Addons",
    # Only in a list of every setting made for us.
    "Enable Page (page header switch)",
    # Shown only while Cinematic is in English (Options.lua: the distance unit's popup).
    "Distances change after a reload. Reload now?",
    # What an Emote Vision button runs, as you'd type it.
    "CancelEmote()", "/stand", "/sit then /stand", "another emote, /wave",
    # The game's own words come first, ours only if it has none (QuestTalk.lua's G, WhatsNew.lua's months).
    "Rewards", "Choose your reward:", "You will be able to choose one of these rewards:", "You will also receive:",
    "You will receive:", "Experience:", "|cff0000ff(Play Movie)|r %s", "|cff0000ff(Quest)|r %s", "Quest Objectives",
    "Okay", "Decline", "Required items:", "Required Money:", "You must choose a reward.", "Complete Quest",
    "January", "February", "April", "May", "June", "July", "August", "September",
}
OPEN, CLOSE = {"{": "}", "(": ")", "[": "]"}, {"}", ")", "]"}
BINARY = {"and", "or", "..", "==", "~=", "<=", ">=", "<", ">", "+", "-", "*", "/", "%", "^"}
KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "for", "function", "if", "in", "local", "not", "or",
            "repeat", "return", "then", "until", "while"}
# How many names on from the lookup a string may be (tip, retailTip, "..."): past
# that it's mostly other things that happen to share a name.
STEPS = 2
CONFLICT_CALLS = {"AddConflict", "AddFeatureYield"}
# Fields that hold the code's own word for a thing: L[row.label or row.key] shows the label.
CODE_FIELDS = {"key", "id", "value", "kind", "setting", "type", "token", "page", "addon"}


def canon(quoted):
    """A quoted Lua string as the locale files write its key: in double quotes, no quotes around."""
    body = quoted[1:-1]
    if quoted[0] == "'":
        body = re.sub(r'\\.|"', lambda m: '\\"' if m.group() == '"' else m.group(), body, flags=re.S)
    # (A letter written as its bytes, "\194\183", is the letter itself in some files.)
    body = re.sub(r"(?:\\[12]\d\d)+", lambda m: bytes(int(n) for n in m.group()[1:].split("\\")).decode("utf-8", "replace"),
                  body)
    return body.replace("\\'", "'")


class Source:
    def __init__(self, path, text):
        self.path, self.t = path, []
        starts = [0] + [m.end() for m in re.finditer("\n", text)]
        for m in TOKEN.finditer(text):
            kind = m.lastgroup if m.lastgroup not in ("a", "b") else ("long" if m.group("long") else "block")
            if m.group("long") is None:
                self.t.append((kind, m.group(), bisect.bisect_right(starts, m.start())))
        self.match, self.inside, stack = {}, [None] * len(self.t), []
        for i, (kind, v, _) in enumerate(self.t):
            if kind == "op" and v in CLOSE and stack:
                self.match[stack.pop()] = i
            self.inside[i] = stack[-1] if stack else None
            if kind == "op" and v in OPEN:
                stack.append(i)
        self.index = {}
        for i, (kind, v, _) in enumerate(self.t):
            if kind == "name":
                self.index.setdefault(v, []).append(i)

    def v(self, i):
        return self.t[i][1] if 0 <= i < len(self.t) else ""

    def kind(self, i):
        return self.t[i][0] if 0 <= i < len(self.t) else ""

    def skip(self, i):
        """The token after this one, a bracketed group counting as one."""
        return self.match.get(i, i) + 1 if self.kind(i) == "op" and self.v(i) in OPEN else i + 1

    def expr(self, i):
        """The end of the expression starting at i."""
        want = True  # a value comes next
        while i < len(self.t):
            kind, v = self.kind(i), self.v(i)
            if v in ("not", "#") or (v == "-" and want):
                i += 1
                continue
            if v == "function":
                depth, i = 1, i + 1
                while i < len(self.t) and depth:
                    if self.kind(i) == "name":
                        depth += (self.v(i) in ("function", "do", "if", "repeat")) - (self.v(i) in ("end", "until"))
                    i += 1
                want = False
                continue
            if want:
                if kind == "op" and v not in OPEN and v != "..." or v in KEYWORDS:
                    return i
                i, want = self.skip(i), False
            elif v in BINARY:
                i, want = i + 1, True
            elif v in (".", ":"):
                i += 2
            elif v in ("[", "(", "{") or kind in ("str", "block"):
                i = self.skip(i)
            else:
                return i
        return i

    def items(self, opener):
        """A bracket's comma-separated parts: (key name or None, start, end)."""
        i, end, out = opener + 1, self.match.get(opener, opener), []
        while i < end:
            key, at = None, i
            if self.v(opener) == "{":
                if self.kind(i) == "name" and self.v(i + 1) == "=":
                    key, at = self.v(i), i + 2
                elif self.v(i) == "[" and self.v(self.skip(i)) == "=":
                    key, at = "[]", self.skip(i) + 1
            stop = self.expr(at)
            out.append((key, at, stop))
            i = max(stop, at)
            while i < end and self.v(i) not in (",", ";"):
                i = self.skip(i)
            i += 1
        return out

    def sides(self, i, end):
        """An expression's and / or sides, brackets around them taken off."""
        if self.v(i) == "(" and self.match.get(i) == end - 1:
            yield from self.sides(i + 1, end - 1)
            return
        start, j, found = i, i, []
        while j < end:
            if self.v(j) in ("and", "or") and self.kind(j) == "name":
                found.append((start, j, self.v(j)))
                start = j + 1
            j = self.skip(j)
        if not found:
            yield i, end
            return
        for a, b, word in found + [(start, end, "")]:
            # (What's left of an "and" is only asked about, never shown.)
            if word != "and":
                yield from self.sides(a, b)


class Finder:
    def __init__(self, sources):
        self.files = [Source(p, s) for p, s in sources]
        self.found = {}  # key -> "file:line" of the string
        self.seen = {}  # what was followed -> from how many steps off
        self.steps = 0

    def run(self):
        for f in self.files:
            for i in f.index.get("L", []):
                if f.v(i + 1) == "[" and (f.v(i - 1) != "." or f.v(i - 2) == "ns") and (i + 1) in f.match:
                    self.value(f, i + 2, f.match[i + 1])
            for i in f.index.get("TranslateFields", []):
                if f.v(i + 1) == "(" and f.v(i - 2) != "function" and f.v(i - 3) != "function":
                    self.translate_fields(f, i + 1)
            for name in CONFLICT_CALLS:
                if any(f.v(i - 3) != "function" for i in f.index.get(name, [])):
                    self.conflicts(f)
        return self.found

    def keep(self, f, at, key):
        bare = FORMAT.sub("", key)
        if WORD.search(bare) and not CODE_WORD.fullmatch(bare) and key not in LEFT_AS_IS:
            self.found.setdefault(key, "%s:%d" % (f.path, f.t[at][2]))

    def value(self, f, i, end):
        """Every string the expression can be."""
        before = []  # (row.label or row.name: the name shows only where there's no label)
        for a, b in f.sides(i, end):
            parts = range(a, b)
            if a < b and all((f.kind(k) == "str") == ((k - a) % 2 == 0) and (f.kind(k) == "str" or f.v(k) == "..")
                             for k in parts) and (b - a) % 2:
                key = "".join(canon(f.v(k)) for k in parts if f.kind(k) == "str")
                self.keep(f, a, key)
            elif f.kind(a) == "name" and f.v(a) not in KEYWORDS and self.steps < STEPS:
                self.steps += 1
                self.reference(f, a, b, tuple(before))
                self.steps -= 1
                # (Not in "noRow and row.noRowText or row.text": the text shows beside a noRowText too.)
                if f.v(b - 2) == "." and not any(f.v(k) == "and" for k in range(i, b)):
                    before.append(f.v(b - 1))

    def reference(self, f, a, b, before=()):
        steps, i = [(None, f.v(a))], a + 1
        while i < b:
            if f.v(i) == "." and f.kind(i + 1) == "name":
                steps.append(("field", f.v(i + 1)))
                i += 2
            elif f.v(i) == "[":
                steps.append(("at", f.kind(i + 1) == "num" and f.skip(i) == i + 3))
                i = f.skip(i)
            else:
                return  # (a call, or joined with something only known in the game)
        kind, what = steps[-1]
        if kind is None:
            self.variable(f, a, what)
        elif kind == "field":
            if steps[0][1] == "ns" and len(steps) == 2:
                self.assigned(f, what, True, False)
            elif len(steps) == 2 and steps[0][1].isupper():
                self.assigned(f, steps[0][1], False, True, what)
            elif what in CODE_FIELDS:
                return
            else:
                self.field(f, what, None, before)
        elif not what and len(steps) >= 2 and steps[-2][0] != "at":
            shared = steps[0][1] == "ns"
            if len(steps) == (3 if shared else 2):
                self.assigned(f, steps[-2][1], shared, True)

    def once(self, *what):
        """Whether this is worth following: not yet, or only from further off."""
        before = self.seen.get(what, STEPS + 1)
        self.seen[what] = min(before, self.steps)
        return self.steps < before

    def field(self, f, name, within=None, before=()):
        if not self.once(f.path, "field", name, within, before):
            return
        for i in f.index.get(name, []):
            if f.v(i + 1) != "=" or (within and not within < i < f.match.get(within, 0)):
                continue
            row = f.inside[i]
            if f.v(i - 1) == ".":
                self.value(f, i + 2, f.expr(i + 2))
            elif row is not None and f.v(row) == "{":
                beside = {key for key, _, _ in f.items(row)}
                if not beside & {"dev", *before}:  # (dev = true: only in the dev copy)
                    self.value(f, i + 2, f.expr(i + 2))

    def strings_in(self, f, opener, only=None):
        for key, a, b in f.items(opener):
            if only is None or key == only:
                self.value(f, a, b)

    def assigned(self, f, name, shared, table, only=None):
        """NAME = "..." or, for a table, the strings straight inside NAME = { ... }."""
        if not self.once("ns" if shared else f.path, "assigned", name, table, only):
            return
        for g in self.files if shared else [f]:
            for i in g.index.get(name, []):
                if g.v(i + 1) != "=" or (g.v(i - 1) == ".") != shared or (
                        not shared and g.inside[i] is not None and g.v(g.inside[i]) == "{"):
                    continue
                if not table:
                    self.value(g, i + 2, g.expr(i + 2))
                elif g.v(i + 2) == "{":
                    self.strings_in(g, i + 2, only)

    def variable(self, f, at, name):
        """A plain name: what it's set to, what a loop gives it, or what calls pass for it."""
        if name.isupper() or len(name) > 3:
            self.assigned(f, name, False, False)
        # (The nearest line above that makes it: a for loop's or a function's.)
        for i in reversed([i for i in f.index.get(name, []) if i < at]):
            opener = f.inside[i]
            if opener is not None and f.v(opener) == "(" and f.v(i + 1) in (",", ")"):
                if f.v(opener - 1) == "function":
                    called, made = (f.v(opener - 3), opener - 3) if f.v(opener - 2) == "=" else (None, None)
                elif f.kind(opener - 1) == "name":
                    j = opener - 2
                    while f.v(j) in (".", ":"):
                        j -= 2
                    called, made = (f.v(opener - 1), opener - 1) if f.v(j) == "function" else (None, None)
                else:
                    called = None
                if called:
                    # (Several local functions can share a name: the calls after this one, up to the next.)
                    place = sum(1 for k in range(opener + 1, i) if f.v(k) == ",")
                    self.passed(f, called, place, made)
                    return
            elif f.v(i + 1) == "in" and f.v(i + 2) in ("pairs", "ipairs") and f.v(i + 3) == "(":
                if f.v(i + 4) == "{":
                    self.strings_in(f, i + 4)
                elif f.kind(i + 4) == "name" and f.v(i + 5) == ")":
                    self.assigned(f, f.v(i + 4), False, True)
                elif f.v(i + 4) == "ns" and f.v(i + 7) == ")":
                    self.assigned(f, f.v(i + 6), True, True)
                return

    def made(self, f, i):
        """Whether the name at i is where a function is made."""
        j = i - 1
        while f.v(j) in (".", ":"):
            j -= 2
        return f.v(j) == "function" or (f.v(i + 1) == "=" and f.v(i + 2) == "function")

    def passed(self, f, called, place, at):
        if not self.once(f.path, "passed", called, place, at):
            return
        for i in f.index.get(called, []):
            if i < at or f.v(i + 1) != "(" and not self.made(f, i):
                continue
            if self.made(f, i):
                if i > at:
                    return
                continue
            args = f.items(i + 1)
            if place < len(args):
                self.value(f, *args[place][1:])

    def translate_fields(self, f, opener):
        args = f.items(opener)
        if not args:
            return
        names = [canon(f.v(a)) for _, a, b in args[1:] if f.kind(a) == "str" and b == a + 1]
        a, b = args[0][1:]
        lists = []
        if f.v(a) == "ns" and b == a + 3:
            for g in self.files:
                for i in g.index.get(f.v(a + 2), []):
                    if g.v(i + 1) == "=" and g.v(i + 2) == "{":
                        lists.append((g, i + 2))
                    elif g.v(i - 1) == "." and g.v(i + 1) == "," and g.v(i + 2) == "{":
                        lists.append((g, i + 2))  # (table.insert(ns.LIST, { ... }))
        elif f.kind(a) == "name" and b == a + 1:
            lists = [(f, i + 2) for i in f.index.get(f.v(a), []) if f.v(i + 1) == "=" and f.v(i + 2) == "{"]
        for name in names:
            for g, i in lists:
                self.field(g, name, i)
            if not lists:
                self.field(f, name)

    def conflicts(self, f):
        """The rows of other addons' clashes: a table with a label and a group, not in the player's words yet."""
        if not self.once(f.path, "conflicts"):
            return
        for i in list(f.match):
            if f.v(i) != "{":
                continue
            items = {key: (a, b) for key, a, b in f.items(i) if key}
            if "label" not in items or "group" not in items or "translated" in items:
                continue
            for key in ("label", "about"):
                if key in items:
                    self.value(f, *items[key])
            if "tips" in items and f.v(items["tips"][0]) == "{":
                self.strings_in(f, items["tips"][0])


def find(sources):
    """{ key: "file:line" } of the text looked up through L, from (path, text) pairs."""
    return Finder(sources).run()


# A file of each shape, the text that should be found in it, and what shouldn't.
CHECKS = [
    ("a field, joined", 'local rows = { { key = "fade", tip = "Fades " ..\n\t"your UI" } }\nText(L[rows[1].tip])',
     ["Fades your UI"]),
    ("a field set from another", 'local d = { { tip = "One", retailTip = "Two", other = "Three" } }\n'
     'd = { tip = d[1].retailTip }\nText(L[d.tip])', ["One", "Two"]),
    ("and / or", 'local c = { text = "A one", noRowText = "A two", gone = "A three" }\n'
     'Text(L[noRow and c.noRowText or c.text])\nText(L[c.state or "Ready now"])', ["A one", "A two", "Ready now"]),
    ("a name only where there's no label", 'local t = { { name = "Inner page", label = "Shown" }, { name = "Alone" } }\n'
     'Text(L[t.label or t.name])', ["Shown", "Alone"]),
    ("a table by key", 'local WHY = { taxi = "On a flight", [2] = "Casting" }\nText(L[WHY[why] or "Busy"])',
     ["On a flight", "Casting", "Busy"]),
    ("a parameter", 'local WHEN = { a = "Plays in fights" }\nlocal function Row(title, when)\n\tText(L[when])\nend\n'
     'Row("Not looked up", WHEN[x])', ["Plays in fights"]),
    ("a loop", 'local LINES = { "First line" }\nfor _, line in ipairs(LINES) do Text(L[line]) end\n'
     'for _, head in ipairs({ "Some head" }) do Text(L[head]) end', ["First line", "Some head"]),
    ("TranslateFields", 'ns.LIST = { { label = "Label", note = "Left alone" } }\nns.TranslateFields(ns.LIST, "label")',
     ["Label"]),
    ("another addon's clash", 'ns.AddConflict({ key = "x", addon = "Y", label = "Tooltip look", group = "style",\n'
     'about = "How it " .. "looks", tips = { ours = "Ours it is" } })', ["Tooltip look", "How it looks", "Ours it is"]),
    ("a clash already in the player's words", 'ns.AddConflict({ label = name, group = "x", translated = true, about = "No" })',
     []),
    ("only in the dev copy", 'local t = { { tip = "For us", dev = true }, { tip = "For all" } }\nText(L[t.tip])', ["For all"]),
    ("never looked up", 'local t = { tip = "Plain words" }\nText(t.tip)', []),
    ("looked up where it's written", 'local t = { tip = L["Plain words"] }\nText(t.tip)\nText(L["Two " .. "parts"])',
     ["Plain words", "Two parts"]),
    ("in a comment", '-- L["Not this"]\n--[[ L["Nor this"] ]]', []),
    ("the code's own words", 'local t = { { name = "taxiOrbit" }, { name = "Interface\\\\Icons\\\\X" }, { name = "%d%%" } }\n'
     'Text(L[t.name])', []),
    ("quotes", "local t = { tip = 'Say \"hi\", it\\'s fine' }\nText(L[t.tip])", ['Say \\"hi\\", it\'s fine']),
]


def check():
    """Whether every shape above is read right; prints those that aren't."""
    wrong = 0
    for name, text, want in CHECKS:
        got = find([("check.lua", text)])
        if set(got) != set(want):
            wrong += 1
            print("table text: %s: found %s, not %s" % (name, sorted(got), sorted(want)))
    print("table text: %d of %d shapes read right" % (len(CHECKS) - wrong, len(CHECKS)))
    return wrong == 0


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                          errors="replace", check=True).stdout


def shipped(old=False):
    """The (path, text) of each Lua file players get, less the languages (as it was at HEAD: old)."""
    toc = (ROOT / "Cinematic.toc").read_text(encoding="utf-8")
    paths = [line.strip().replace("\\", "/") for line in toc.splitlines() if not line.startswith("#")]
    at_head = set(git("ls-tree", "-r", "--name-only", "HEAD").splitlines()) if old else ()
    changed = set(git("diff", "--name-only", "HEAD").splitlines()) if old else ()
    for path in paths:
        if path.endswith(".lua") and not path.startswith("Locales/") and (not old or path in at_head):
            text = git("show", "HEAD:" + path) if path in changed else None
            yield path, text if text is not None else (ROOT / path).read_text(encoding="utf-8", errors="replace")


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    if "--check" in sys.argv:
        sys.exit(0 if check() else 1)
    found = find(shipped())
    if "--new" in sys.argv:
        before = find(shipped(old=True))
        found = {key: where for key, where in found.items() if key not in before}
    lacking = {}  # key -> the languages without it
    for lang in LANGS:
        have = {canon(k) for k in LOCALE_KEY.findall((ROOT / "Locales" / (lang + ".lua")).read_text(encoding="utf-8"))}
        missing = [key for key in found if key not in have]
        print("%s: %d of %d missing" % (lang, len(missing), len(found)))
        for key in missing:
            lacking.setdefault(key, []).append(lang)
    for key, langs in lacking.items():
        print('%s  L["%s"]%s' % (found[key], key, "" if len(langs) == len(LANGS) else "  (%s)" % " ".join(langs)))
    sys.exit(1 if lacking else 0)


if __name__ == "__main__":
    main()
