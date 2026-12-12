"""The upgrade check: what this release changes for players who already have
the addon. From the repo root:

    python -I Tools/upgrade-check.py                 last tag -> working tree
    python -I Tools/upgrade-check.py v2.1.10         that version -> working tree
    python -I Tools/upgrade-check.py A B             commit A -> commit B
    python -I Tools/upgrade-check.py selftest        the comparing, on made-up saves

Players keep their saved settings across updates. Defaults are written into
them at the first load, so a changed default never reaches an existing
player, while a once-only update (Migrations.lua) or a new setting does. On
each client this loads the old version's code (git archive) on the stand-in
game (Tools/offline/upgrade-dump.lua) and then the new one on what it saved:
- as a player who installed the old version and changed nothing, with a saved
  copy of every built-in profile and of one of their own (each saved profile
  is compared by what it would put live, not by what it holds);
- as one who then turned every on/off setting the other way (their own
  choices: an update must keep them);
- as one who then moved every number;
- as you, on your own saved settings (Cinematic.lua, each client), if found;
and lists, per client:
  UPDATE    a new once-only update (Migrations.lua) that ran: what it does to
            values no sample player has can't be seen here, so it's read;
  CHANGED   a saved value the update rewrites (a once-only update): players
            see something other than what they had (their own choice too);
            "(saved profiles: ...)": one a saved profile comes back with, a
            changed default or built-in reaching it as it's switched to;
  NEW ON    a new setting that's on for existing players (a new feature
            they'll see without asking for it);
  NEW       other new settings, and what existing players start with when
            it isn't what a new install gets;
  DROPPED   a saved value the new code removes or no longer has a default
            for (a renamed setting with no update loses the player's choice);
  DEFAULT   a default that changed: new installs get it, existing players
            keep the old one (often meant; say so in the review);
  TYPE      a default whose kind changed (true -> "text"): old saved values
            of the old kind are still there for the new code to read;
  RELOAD    a value the new code changes again at every load (a load step
            that isn't once-only): players' choice keeps going back;
  FALLBACK  a code default in the diff (db.x or 12 -> or 16, ~= false ->
            == true): players who never set it see the new one.

Existing players' settings don't change unless it's declared (the user,
2026-12-12). Every line but DEFAULT and NEW has to be named, with why, in
Tools/upgrade-declared.txt, or it's "FAIL not declared" and exit 1 (as when
a version doesn't load or an update errors), which fails the release checks.
Needs lupa (pip install lupa).
"""
import glob
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "Tools"))
import runcache  # noqa: E402
WOW = os.environ.get("CINE_WOW", r"C:\Program Files (x86)\World of Warcraft")
CLIENTS = {"forever": "_forever_", "retail": "_retail_"}
TOC = "Cinematic.toc"  # (the player copy: what players run)
DUMP = "Tools/offline/upgrade-dump.lua"
FLAG = re.compile(r'^db\["[^"]*V\d+"\]$')
# Saved values that change by themselves (clocks, logs, counters): not the update's doing.
NOISE = re.compile(r'^db\["(log|errors?|errorLog|sweepLog|prereleaseLog|prerelease|profilerDigest|'
                   r'lastLogin|lastSeen|lastVersion|seenVersion|version|recap\w*|stats\w*|session\w*|addonsSeen)"\]')
LINE = re.compile(r'^((?:db|default|profile)\[.*?\]) = (.*)$')
PROFILE = re.compile(r'^profile\["((?:[^"\\]|\\.)*)"\](.*)$')
DECLARED = os.path.join(ROOT, "Tools", "upgrade-declared.txt")
GATED = ("UPDATE", "CHANGED", "NEW ON", "DROPPED", "TYPE", "RELOAD", "FALLBACK")


def git(*args, cwd=ROOT):
    return subprocess.run(["git"] + list(args), cwd=cwd, capture_output=True, text=True,
                          encoding="utf-8", errors="replace")


def export(ref, into):
    """The ref's files in a folder of their own, with today's dump script."""
    data = subprocess.run(["git", "archive", "--format=tar", ref], cwd=ROOT, capture_output=True).stdout
    if not data:
        sys.exit("upgrade check: can't read %s from git" % ref)
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        tar.extractall(into)
    os.makedirs(os.path.join(into, "Tools", "offline"), exist_ok=True)
    shutil.copy(os.path.join(ROOT, DUMP), os.path.join(into, DUMP))


def run(code, client, saved, out, saved_out=None, drop=(), flip=""):
    """flip: "" as saved, "flip" every on/off setting, "numbers" every number."""
    cmd = [sys.executable, "-I", os.path.join(ROOT, "Tools", "offline", "run.py"), DUMP, client, TOC, saved, out]
    if saved_out:
        cmd.append(saved_out)
    env = dict(os.environ, CINE_DROP_FLAGS=",".join(drop), CINE_FLIP="1" if flip == "flip" else "",
               CINE_NUMBERS="1" if flip == "numbers" else "", CINE_PICK="1" if saved == "fresh" else "")
    result = subprocess.run(cmd, cwd=code, capture_output=True, text=True, encoding="utf-8",
                            errors="replace", stdin=subprocess.DEVNULL, env=env)
    errors = [l for l in result.stdout.splitlines() if l.startswith("update failed")]
    if result.returncode != 0 or not os.path.exists(out):
        errors.append((result.stdout + result.stderr).strip().splitlines()[-1:] or ["didn't load"])
        errors = [e if isinstance(e, str) else e[0] for e in errors]
    return errors


def settled(code, client, saved, out, saved_out, drop=(), flip=""):
    """Loaded, saved, and loaded again: some load steps take two loads to
    settle (a setting worked out from others), which isn't the update's doing."""
    first = out + ".first"
    errors = run(code, client, saved, first + ".txt", first + ".lua", drop, flip)
    return errors or run(code, client, first + ".lua", out, saved_out)


def settled_old(sha, code, client, saved, out, saved_out, drop=(), flip=""):
    """settled() on the old version, kept between runs (runcache): the old
    commit's code is fixed, and what it loads (the saved file, by content,
    and today's run.py and dump script) is in the key."""
    inputs = [os.path.join(ROOT, "Tools", "offline", "run.py"), os.path.join(ROOT, DUMP)]
    k = sha and runcache.key("upgrade old", sha, client, saved == "fresh", list(drop), flip,
                             files=inputs + ([] if saved == "fresh" else [saved]))
    kept = runcache.get(k)
    if kept:
        for path, text in ((out, kept["out"]), (saved_out, kept["saved"])):
            with open(path, "w", encoding="utf-8", newline="") as f:
                f.write(text)
        return []
    errors = settled(code, client, saved, out, saved_out, drop, flip)
    if not errors:
        texts = []
        for path in (out, saved_out):
            with open(path, encoding="utf-8", newline="") as f:
                texts.append(f.read())
        runcache.put(k, {"out": texts[0], "saved": texts[1]})
    return errors


def read(path):
    """The settings (saved profiles' keys in with them) and the defaults."""
    db, defaults = {}, {}
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = LINE.match(line.rstrip("\n"))
            if m:
                (defaults if m.group(1).startswith("default") else db)[m.group(1)] = m.group(2)
    return db, defaults


def kind(value):
    if value in ("true", "false"):
        return "boolean"
    if value.startswith('"'):
        return "text"
    if value == "{}":
        return "list"
    return "number" if re.match(r"^-?[\d.]", value) else value


def top(path):
    return path.split("]")[0] + "]"


def reloads(before, after):
    """Values a second load of the same code changes again: lines, keys."""
    out, keys = [], set()
    for key in sorted(set(before) | set(after)):
        if before.get(key) != after.get(key) and not NOISE.match(key) and not PROFILE.match(key):
            out.append("RELOAD  %s: %s -> %s at the next load" % (key[2:], before.get(key), after.get(key)))
            keys.add(key)
    return out, keys


def compare(before, after, fresh_new, unstable=()):
    """Lines for one player: their settings before and after the update."""
    out = []
    flags = quiet = 0
    profiles = {}  # (a line -> the saved profiles it's in)
    for key in sorted(set(before) | set(after)):
        if FLAG.match(key):
            if key not in before:
                flags += 1
                out.append("UPDATE  %s" % key[4:-2])
            continue
        in_profile = PROFILE.match(key)
        if in_profile:
            line = profile_change(key, in_profile.group(2), before.get(key), after.get(key), after)
            if line:
                profiles.setdefault(line, []).append(in_profile.group(1))
            continue
        if key.startswith('db["profiles"]'):
            continue  # (what a copy holds: what it puts live is compared instead, above)
        if NOISE.match(key) or key in unstable:
            continue
        was, now = before.get(key), after.get(key)
        if was == now:
            continue
        name = key[2:]
        if was is None:
            fresh = fresh_new.get(key)
            if now == "true":
                out.append("NEW ON  %s = true%s" % (name, "" if fresh in (None, now) else
                                                    "   (new installs get %s)" % fresh))
            elif fresh not in (None, now):
                out.append("NEW     %s = %s   (new installs get %s)" % (name, now, fresh))
            else:
                quiet += 1
        elif now is None:
            # (An empty table that got entries: its children are listed, it isn't gone.)
            if was == "{}" and any(k.startswith(key + "[") for k in after):
                continue
            out.append("DROPPED %s (was %s)" % (name, was))
        else:
            out.append("CHANGED %s: %s -> %s" % (name, was, now))
    for line, names in profiles.items():
        if line not in out:  # (the live settings' too: said already)
            out.append("%s   (saved profiles: %s)" % (line, ", ".join(names)))
    if quiet:
        out.append("(and %d new settings that start off or as for new installs)" % quiet)
    return out, flags


def profile_change(key, name, was, now, after):
    """One setting a saved profile puts live, before and after: its line, or None."""
    live = "db" + name
    if was == now or NOISE.match(live):
        return None
    if was is None:
        # (New: only one that's on here while the live settings have it off, an
        # update that missed the saved copies.)
        return "NEW ON  %s = true" % name if now == "true" and after.get(live) != "true" else None
    if now is None:
        if was == "{}" and any(k.startswith(key + "[") for k in after):
            return None
        return "DROPPED %s (was %s)" % (name, was)
    return "CHANGED %s: %s -> %s" % (name, was, now)


def ident(line):
    """A line as it's declared: 'CHANGED ["a"]["b"]: 1 -> 2   (note)' -> 'CHANGED a.b: 1 -> 2'."""
    line = re.sub(r" {3}\((?:new installs get|saved profiles:).*\)$", "", line.strip())
    kind_ = next((k for k in GATED if line.startswith(k + " ")), None)
    if not kind_:
        return None
    rest = line[len(kind_):].strip()
    path = re.match(r'(?:\[(?:"(?:[^"\\]|\\.)*"|[^\]]*)\])+', rest)
    if path:
        parts = re.findall(r'\[(?:"((?:[^"\\]|\\.)*)"|([^\]]*))\]', path.group(0))
        rest = ".".join(a or b for a, b in parts) + rest[path.end():]
    return "%s %s" % (kind_, rest)


def declared(text, counts):
    """The declarations in text under a "since <tag>" counts(tag) says yes to:
    [(pattern, the line)], and what's wrong with the file."""
    out, wrong, on = [], [], False
    for number, line in enumerate(text.splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        since = re.match(r"^since (\S+)$", line)
        if since:
            on = counts(since.group(1))
            continue
        what, _, why = line.partition(" | ")
        what = re.sub(r"\s+", " ", what.strip())
        if not what.startswith(tuple(k + " " for k in GATED)) or len(why.strip()) < 10:
            wrong.append("line %d: not '<KIND> <setting>[: was -> now] | why'" % number)
            continue
        if what.startswith("CHANGED ") and " -> " not in what:
            wrong.append("line %d: CHANGED needs ': was -> now'" % number)
            continue
        if not re.sub(r"[*\s]", "", what.split(" ", 2 if what.startswith("NEW ON") else 1)[-1].split(":")[0]):
            wrong.append("line %d: names no setting" % number)
            continue
        if on:
            # (* stands for anything; with no value given, any value.)
            pattern = ".*".join(re.escape(p) for p in what.split("*"))
            out.append((re.compile("^" + pattern + r"(?:$|: | = | \()"), what))
    return out, wrong


def undeclared(lines, entries):
    """The gated lines no entry names, each once; and the entries used."""
    missing, used = {}, set()
    for line in lines:
        name = ident(line)
        if not name:
            continue
        hits = [what for pattern, what in entries if pattern.match(name)]
        used.update(hits)
        if not hits:
            missing.setdefault(name, line.strip())
    return list(missing.values()), used


def compare_defaults(old, new, saved_before, saved_after):
    out = []
    for key in sorted(set(old) & set(new)):
        if old[key] == new[key] or saved_after.get("db" + key[7:]) == new[key]:
            continue  # (an update brings existing players the new one too: CHANGED above)
        name = key[7:]
        if kind(old[key]) != kind(new[key]) and "{}" not in (old[key], new[key]):
            out.append("TYPE    %s: %s -> %s (saved %s values are still there)" %
                       (name, old[key], new[key], kind(old[key])))
        else:
            out.append("DEFAULT %s: %s -> %s (existing players keep %s)" % (name, old[key], new[key], old[key]))
    for key in sorted(set(old) - set(new)):
        if ("db" + key[7:]) in saved_before and top(key) == key:
            out.append("DROPPED %s: no default any more (players' saved %s stays, unread?)" %
                       (key[7:], saved_before["db" + key[7:]]))
    return out


FALLBACK = re.compile(r'\b(?:db|DB|saved|settings|s|d)\.(\w+)\s*(or\s*([-\w."\']+)|~=\s*false|==\s*true)')


def fallbacks(old_ref, new_ref):
    """Code defaults (x or 12, ~= false) that changed in the diff, by setting."""
    args = ["diff", "-U0", old_ref] + ([new_ref] if new_ref else []) + ["--", "*.lua", ":!Dev/*", ":!Tools/*",
                                                                        ":!Locales/*"]
    removed, added = {}, {}
    for line in git(*args).stdout.splitlines():
        if not line[:1] in "+-" or line.startswith(("+++", "---")):
            continue
        for m in FALLBACK.finditer(line):
            where = removed if line[0] == "-" else added
            where.setdefault(m.group(1), set()).add(re.sub(r"\s+", " ", m.group(2)))
    out = []
    for key in sorted(set(removed) & set(added)):
        gone, came = removed[key] - added[key], added[key] - removed[key]
        if gone and came:
            out.append("FALLBACK %s: %s -> %s" % (key, " / ".join(sorted(gone)), " / ".join(sorted(came))))
    return out


def selftest():
    """compare() on made-up saves: what it must and mustn't call DROPPED."""
    before = {'db["markNames"]': "{}", 'db["gone"]': "{}", 'db["old"]': "true"}
    after = {'db["markNames"]["npc"]': '""'}
    lines, _ = compare(before, after, {})
    checks = [
        ("an empty table that got entries isn't DROPPED",
         not any('["markNames"]' in l and l.startswith("DROPPED") for l in lines)),
        ("an empty table that's gone is DROPPED", 'DROPPED ["gone"] (was {})' in lines),
        ("a gone value is DROPPED", 'DROPPED ["old"] (was true)' in lines),
    ]
    flags, count = compare({}, {'db["aV1"]': "true"}, {})
    checks.append(("a new once-only update is an UPDATE line", flags == ["UPDATE  aV1"] and count == 1))
    was = {'db["x"]': "1", 'profile["Mine"]["x"]': "1", 'profile["B"]["x"]': "1"}
    lines, _ = compare(was, dict(was, **{'profile["Mine"]["x"]': "2"}), {})
    checks.append(("a changed default that reaches a saved profile is CHANGED",
                   lines == ['CHANGED ["x"]: 1 -> 2   (saved profiles: Mine)']))
    lines, _ = compare(was, {k: "2" for k in was}, {})
    checks.append(("live and saved profiles alike: once", lines == ['CHANGED ["x"]: 1 -> 2']))
    lines, _ = compare(was, dict(was, **{'db["n"]': "false", 'profile["Mine"]["n"]': "true"}), {'db["n"]': "false"})
    checks.append(("a new setting off live but on in a saved profile is NEW ON", any(
        l.startswith('NEW ON  ["n"] = true') for l in lines)))
    text = ('since v1\nCHANGED a: 1 -> 2 | old release reason\nsince v2\nCHANGED b: "x" -> "y" | a good reason\n'
            'DROPPED c.* | a good reason\nNEW ON d | a good reason\n')
    entries, wrong = declared(text, lambda tag: tag == "v2")
    line = 'CHANGED ["b"]: "x" -> "y"'
    left = lambda *l: undeclared(l, entries)[0]
    checks += [
        ("the file reads, and only the release's own part counts", not wrong and len(entries) == 3),
        ("a declared change passes, in saved profiles too", not left(line, line + "   (saved profiles: A, B)")),
        ("the same setting changed from another value fails", left('CHANGED ["b"]: "left" -> "y"') != []),
        ("another setting fails", left('CHANGED ["b2"]: "x" -> "y"') != []),
        ("a part of a name isn't the name", left('NEW ON  ["dd"] = true') != []),
        ("an older release's declaration doesn't count", left('CHANGED ["a"]: 1 -> 2') != []),
        ("a * covers a table's keys", not left('DROPPED ["c"]["k"] (was 1)')),
        ("NEW ON with a note", not left('NEW ON  ["d"] = true   (new installs get false)')),
        ("DEFAULT and NEW need none", not left('DEFAULT ["q"]: 1 -> 2 (existing players keep 1)', 'NEW     ["q"] = 1')),
        ("no why, no values or no name is refused", len(declared(
            "since v2\nCHANGED a: 1 -> 2\nCHANGED a | a good reason\nDROPPED * | a good reason", bool)[1]) == 3),
    ]
    for name, ok in checks:
        print("%s %s" % ("PASS" if ok else "FAIL", name))
    return all(ok for _, ok in checks)


def main():
    if sys.argv[1:] == ["selftest"]:
        sys.exit(0 if selftest() else 1)
    refs = [a for a in sys.argv[1:] if not a.startswith("-")]
    old_ref = refs[0] if refs else git("describe", "--tags", "--abbrev=0").stdout.strip()
    new_ref = refs[1] if len(refs) > 1 else None
    scratch = tempfile.mkdtemp(prefix="cine-upgrade-")
    failed = []
    findings = 0
    gate = []  # (every player's lines, for the declarations)
    try:
        old_code = os.path.join(scratch, "old")
        old_sha = runcache.commit(old_ref)
        export(old_ref, old_code)
        new_code = ROOT
        if new_ref:
            new_code = os.path.join(scratch, "new")
            export(new_ref, new_code)
        print("upgrade check: %s -> %s, %s" % (old_ref, new_ref or "working tree", TOC))
        defaults_done = False
        for client, folder in CLIENTS.items():
            f = lambda name: os.path.join(scratch, "%s-%s" % (client, name))
            # A player who installed the old version and changed nothing.
            errors = settled_old(old_sha, old_code, client, "fresh", f("old.txt"), f("old.lua"))
            errors += run(new_code, client, f("old.lua"), f("upgraded.txt"), f("upgraded.lua"))
            errors += run(new_code, client, f("upgraded.lua"), f("reloaded.txt"))
            errors += run(new_code, client, "fresh", f("new.txt"))
            if errors:
                failed += ["%s: %s" % (client, e) for e in errors]
                continue
            before, old_defaults = read(f("old.txt"))
            after, _ = read(f("upgraded.txt"))
            fresh, new_defaults = read(f("new.txt"))
            old_flags = {k[6:-2] for k in before if FLAG.match(k)}
            unstable, keys = reloads(after, read(f("reloaded.txt"))[0])
            lines, flags = compare(before, after, fresh, keys)
            lines += unstable
            print("\n%s, a player on %s with no changes of their own (%d new once-only updates ran):" %
                  (client, old_ref, flags))
            print("".join("  %s\n" % l for l in lines) or "  nothing changes\n", end="")
            findings += len(lines)
            gate += lines
            if not defaults_done:
                lines = compare_defaults(old_defaults, new_defaults, before, after)
                print("\ndefaults (%s):" % client)
                print("".join("  %s\n" % l for l in lines) or "  none changed\n", end="")
                findings += len(lines)
                gate += lines
                defaults_done = True
            # A player who turned every on/off setting the other way, and one who moved every number.
            for how, who in (("flip", "turned every on/off setting the other way"), ("numbers", "moved every number")):
                errors = settled_old(old_sha, old_code, client, f("old.lua"), f("flip-old.txt"), f("flip-old.lua"),
                                     flip=how)
                errors += run(new_code, client, f("flip-old.lua"), f("flip-new.txt"), f("flip-new.lua"))
                errors += run(new_code, client, f("flip-new.lua"), f("flip-again.txt"))
                if errors:
                    failed += ["%s, a player who %s: %s" % (client, who, e) for e in errors]
                    continue
                flipped = read(f("flip-new.txt"))[0]
                unstable, keys = reloads(flipped, read(f("flip-again.txt"))[0])
                lines, _ = compare(read(f("flip-old.txt"))[0], flipped, fresh, keys)
                lines = [l for l in lines if l.startswith(("CHANGED", "DROPPED", "NEW ON"))] + unstable
                print("\n%s, a player on %s who %s:" % (client, old_ref, who))
                print("".join("  %s\n" % l for l in lines) or "  nothing of theirs changes\n", end="")
                findings += len(lines)
                gate += lines
            # You, with your own settings: the old and the new version each
            # load them as they are, but for the done-flags this release adds
            # (taken off, so its updates run as they will for players).
            new_flags = {k[6:-2] for k in fresh if FLAG.match(k)}
            for path in sorted(glob.glob(os.path.join(WOW, folder, "WTF", "Account", "*", "SavedVariables",
                                                      "Cinematic.lua"))):
                drop = sorted(new_flags - old_flags)
                errors = settled_old(old_sha, old_code, client, path, f("mine-old.txt"), f("mine-old.lua"), drop)
                errors += run(new_code, client, path, f("mine-new.txt"), f("mine-new.lua"), drop)
                errors += run(new_code, client, f("mine-new.lua"), f("mine-again.txt"))
                if errors:
                    failed += ["%s, your settings: %s" % (client, e) for e in errors]
                    continue
                mine = read(f("mine-new.txt"))[0]
                unstable, keys = reloads(mine, read(f("mine-again.txt"))[0])
                lines, _ = compare(read(f("mine-old.txt"))[0], mine, fresh, keys)
                lines = [l for l in lines if l.startswith(("CHANGED", "DROPPED"))] + unstable
                print("\n%s, your own settings (%s):" % (client, path.split("Account")[1].split("SavedVariables")[0]
                                                         .strip("\\/")))
                print("".join("  %s\n" % l for l in lines) or "  nothing of yours changes\n", end="")
                findings += len(lines)
                gate += lines
        lines = fallbacks(old_ref, new_ref)
        print("\ncode defaults in the diff:")
        print("".join("  %s\n" % l for l in lines) or "  none changed\n", end="")
        findings += len(lines)
        gate += lines
    finally:
        shutil.rmtree(scratch, ignore_errors=True)
    # (A part counts when its tag is the old version or came after it.)
    def counts(tag):
        return tag == old_ref or git("merge-base", "--is-ancestor", old_ref, tag).returncode == 0
    with open(DECLARED, encoding="utf-8") as f:
        entries, wrong = declared(f.read(), counts)
    failed += ["Tools/upgrade-declared.txt " + w for w in wrong]
    missing, used = undeclared(gate, entries)
    failed += ["not declared: " + re.sub(r"\s+", " ", line) for line in missing]
    print("\ndeclared changes (Tools/upgrade-declared.txt): %d, %d of them seen" % (len(entries), len(used)))
    for _, what in entries:
        if what not in used:
            print("  (declared, not seen: %s)" % what)
    if missing:
        print("Existing players' settings don't change unless declared: keep their value (a once-only update, saved\n"
              "profiles too), or with the user's OK add a line to Tools/upgrade-declared.txt.")
    for e in failed:
        print("FAIL " + e)
    print("\nupgrade check: %s" % ("%d FAILED" % len(failed) if failed else
                                     "%d things change for existing players" % findings))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
