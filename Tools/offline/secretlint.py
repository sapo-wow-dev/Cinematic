"""Secret-guard ratchet (Group D of Tools/secret-guard-review.md). Source lint, no game, under a second.

    python -I Tools/offline/secretlint.py              check against the baseline (exit 1 on a rise)
    python -I Tools/offline/secretlint.py --list       every hit, file:line, per rule (to measure by eye)
    python -I Tools/offline/secretlint.py --selftest   recall on the known findings, false positives on guarded code
    python -I Tools/offline/secretlint.py --update     write the baseline (refused if a count went up)

Rule handler: in an event handler `function(self, event, unit, ...)`, the unit argument (or the arg named in
its third place) used as a table key, in == / ~= or as `unit:method` in the handler's first 10 lines, before
any line that names it in an issecretvalue / Known / Readable / Plain / Secret call. A type() check is no guard
(a secret keeps its type). Rule store: `x = <text>:GetText()` / `GetAlpha()` written to a table field or
upvalue with only a type() check on it in the next 4 lines.
Rules name and debugname (2026-12-20, Tools/audits/2026-12-19-secret-names.md): a frame's name can be
secret, so read it with ns.Name / ns.DebugName (Checks.lua). name = a GetName answer compared, used as
a key or given a method with no secret check; debugname = any GetDebugName call with none. Our own
frames' names are safe: those are what the baseline holds, and a new one still has to use ns.Name.
Written 2026-12-16; its recall and false positives are in Tools/audits/2026-12-16-secret-ratchet.md.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if "--root" in sys.argv:
    ROOT = os.path.abspath(sys.argv[sys.argv.index("--root") + 1])
BASELINE = os.path.join(ROOT, "Tools", "offline", "secretlint-baseline.txt")
SKIP_DIRS = ("Tools", "Dev", ".claude", "Logs", "Libs", "Locales")
HEADER = re.compile(r"function\s*\(\s*(\w+)\s*,\s*(\w+)\s*(?:,\s*(\w+))?[^)]*\)")
WINDOW = 40
UNIT_NAMES = ("unit", "unitTarget", "unitID", "token", "plateUnit")
GUARD = r"(?:issecretvalue|Known|Readable|Plain|Secret|IsSecret|NoteSecretSkip)\s*\(\s*%s\b"


def files():
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.lua"), recursive=True)):
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        if rel.split("/")[0] in SKIP_DIRS or rel.startswith("Tools/"):
            continue
        yield rel, path


def handler_hits(lines):
    """(line number, unit name) of event handlers using their unit before a guard."""
    hits = []
    for i, line in enumerate(lines):
        if "SetScript" not in line and "RegisterEvent" not in line and "OnEvent" not in line and "function(" not in line:
            continue
        m = HEADER.search(line)
        if not m or m.group(2) not in ("event", "e", "evt", "_") or not m.group(3):
            continue
        name = m.group(3)
        if name not in UNIT_NAMES:
            continue
        use = re.compile(r"\[\s*%s\s*\]|\b%s\s*[=~]=|[=~]=\s*%s\b|\b%s:\w+" % ((name,) * 4))
        guard = re.compile(GUARD % name)
        for j in range(i + 1, min(i + WINDOW + 1, len(lines))):
            body = lines[j]
            if re.search(r"^\s*--", body):
                continue
            if guard.search(body):
                break
            # a literal compare of the event name is not the unit; a compare with a string literal still needs a guard
            if use.search(body):
                hits.append((j + 1, name))
                break
    return hits


STORE = re.compile(r"^\s*([\w.\[\]]+)\s*=\s*[\w.:]+:(GetText|GetAlpha)\(\)\s*$")


def store_hits(lines):
    hits = []
    for i, line in enumerate(lines):
        m = STORE.match(line)
        if not m or m.group(1).startswith("local "):
            continue
        target = m.group(1)
        if not ("." in target or "[" in target):
            continue
        window = "\n".join(lines[i + 1:i + 5])
        if re.search(r"issecretvalue|Known\(|Readable\(|Plain\(|Secret\(", window + line):
            continue
        hits.append((i + 1, target))
    return hits


NAME_GUARD = r"(?:issecretvalue|Secret|IsSecret|Plain|Known|Readable|Named)\s*\("
NAME_CALL = r"(?:[\w.\]]+:GetName\(\)|pcall\(\s*[\w.]+\.GetName\b[^)]*\))"
NAME_USED = re.compile(r":GetName\(\)\s*(?:[=~]=|:\w)|[=~]=\s*[\w.]+:GetName\(\)|\[\s*[\w.]+:GetName\(\)\s*\]")
NAME_SET = re.compile(r"^\s*local\s+(?:\w+\s*,\s*)?(\w+)\s*=.*" + NAME_CALL)
NAME_WINDOW = 8


def code_of(line):
    return "" if line.lstrip().startswith("--") else line


def name_hits(lines):
    """A GetName answer compared, keyed or given a method before a secret check."""
    hits = []
    for i, raw in enumerate(lines):
        line = code_of(raw)
        if "GetName" not in line or re.search(NAME_GUARD, line):
            continue
        if NAME_USED.search(line):
            hits.append((i + 1, "GetName()"))
            continue
        m = NAME_SET.match(line)
        if not m:
            continue
        v = m.group(1)
        use = re.compile(r"\b%s\s*[=~]=|[=~]=\s*%s\b|\[\s*%s\s*\]|\b%s:\w" % ((v,) * 4))
        for j in range(i + 1, min(i + 1 + NAME_WINDOW, len(lines))):
            body = code_of(lines[j])
            if re.search(NAME_GUARD, body):
                break
            if use.search(body):
                hits.append((j + 1, v))
                break
    return hits


def debugname_hits(lines):
    """Any GetDebugName call with no secret check on it or just after."""
    hits = []
    for i, raw in enumerate(lines):
        if not re.search(r"[.:]GetDebugName\b", code_of(raw)):
            continue
        if re.search(NAME_GUARD, "\n".join(lines[i:i + 4])):
            continue
        hits.append((i + 1, "GetDebugName"))
    return hits


RULES = {"handler": handler_hits, "store": store_hits, "name": name_hits, "debugname": debugname_hits}


def scan(only=None):
    out = {}
    for rel, path in files():
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                lines = f.read().split("\n")
        except OSError:
            continue
        for rule, fn in RULES.items():
            for hit in fn(lines):
                out.setdefault((rel, rule), []).append(hit)
    return out


def read_baseline():
    out = {}
    if os.path.exists(BASELINE):
        for line in open(BASELINE, encoding="utf-8"):
            if line.startswith("#") or not line.strip():
                continue
            rel, rule, n = line.split()
            out[(rel, rule)] = int(n)
    return out


def selftest():
    bad = 0
    known = [
        # recall: the pattern of the real findings (U-E1..E3): unit used as a key or compared with no guard
        ('f:SetScript("OnEvent", function(self, event, unit)\n\tlocal x = kinds[unit]\nend)', 1),
        ('f:SetScript("OnEvent", function(_, event, unit)\n\tif unit == "player" then end\nend)', 1),
        ('f:SetScript("OnEvent", function(_, event, unit)\n\tif unit:find("^nameplate") then end\nend)', 1),
        # a type check is no guard
        ('f:SetScript("OnEvent", function(_, event, unit)\n\tif type(unit) == "string" and unit:find("^a") then end\nend)', 1),
        # clean: guarded first
        ('f:SetScript("OnEvent", function(_, event, unit)\n\tif issecretvalue(unit) then return end\n\tlocal x = kinds[unit]\nend)', 0),
        ('f:SetScript("OnEvent", function(_, event, unit)\n\tif not Known(unit) then return end\n\tif unit == "player" then end\nend)', 0),
        ('f:SetScript("OnEvent", function(_, event, unit)\n\tcall(unit)\nend)', 0),
    ]
    for code, want in known:
        got = len(handler_hits(code.split("\n")))
        if got != want:
            bad += 1
            print("FAIL handler: wanted %d, got %d for %r" % (want, got, code[:70]))
    stores = [("\tself.last = fs:GetText()\n\tif type(self.last) == 'string' then end", 1),
              ("\tself.last = fs:GetText()\n\tif issecretvalue(self.last) then end", 0),
              ("\tlocal t = fs:GetText()", 0)]
    for code, want in stores:
        got = len(store_hits(code.split("\n")))
        if got != want:
            bad += 1
            print("FAIL store: wanted %d, got %d for %r" % (want, got, code[:50]))
    names = [(name_hits, 'local name = frame:GetName()\nif name:find("^a") then end', 1),
             (name_hits, 'local name = frame:GetName()\nif name and db.ignored[name] then end', 1),
             (name_hits, 'local ok, name = pcall(frame.GetName, frame)\nif name == "x" then end', 1),
             (name_hits, 'if frame:GetName() ~= other then end', 1),
             (name_hits, 'local name = ns.Name(frame)\nif name:find("^a") then end', 0),
             (name_hits, 'local name = frame:GetName()\nif issecretvalue(name) then return end\nif name == "x" then end', 0),
             (name_hits, 'local name = frame:GetName()\nprint("frame " .. name)', 0),
             (debugname_hits, 'local name = region.GetDebugName and region:GetDebugName()\nreturn name', 1),
             (debugname_hits, 'local name = ns.DebugName(region)', 0)]
    for fn, code, want in names:
        got = len(fn(code.split("\n")))
        if got != want:
            bad += 1
            print("FAIL %s: wanted %d, got %d for %r" % (fn.__name__, want, got, code[:60]))
    print("selftest: %s" % ("all passed" if not bad else "%d failed" % bad))
    return bad


def main(argv):
    if "--selftest" in argv:
        return 1 if selftest() else 0
    found = scan()
    if "--list" in argv:
        total = {}
        for (rel, rule), hits in sorted(found.items()):
            for line, what in hits:
                print("%s %s:%d %s" % (rule, rel, line, what))
                total[rule] = total.get(rule, 0) + 1
        print(total)
        return 0
    counts = {k: len(v) for k, v in found.items()}
    base = read_baseline()
    if "--update" in argv:
        up = [k for k, n in counts.items() if n > base.get(k, 0)] if base else []
        if up and "--adopt" not in argv:
            print("refused: counts went up: %s" % up)
            return 1
        with open(BASELINE, "w", encoding="utf-8", newline="\n") as f:
            f.write("# Tools/offline/secretlint.py: unguarded event units, stored secrets and frame name reads left (only goes down)\n")
            for (rel, rule), n in sorted(counts.items()):
                f.write("%s %s %d\n" % (rel, rule, n))
        print("baseline written: %d files" % len(counts))
        return 0
    bad = 0
    for key, n in sorted(counts.items()):
        if n > base.get(key, 0):
            bad += 1
            for line, what in found[key]:
                print("FAIL %s %s:%d %s (baseline %d, now %d)" % (key[1], key[0], line, what, base.get(key, 0), n))
    print("secretlint: %s" % ("clean (%d hits in the baseline)" % sum(base.values()) if not bad else "%d files rose" % bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
