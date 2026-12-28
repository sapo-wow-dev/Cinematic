"""The offline tryout of a kit test before it is queued: the chosen steps played outside the game on a copy of the
player's saved settings (Tools/offline/rehearse.lua), and the findings judged.

    python -I Tools/rehearse.py <test> [step ...] [--client retail]     try a test, as `testqueue.py add` does
    python -I Tools/rehearse.py --limits [<test>]                       the offline limits learned so far
    python -I Tools/rehearse.py --selftest

Why (2026-12-28): of 1166 game runs in ten days, 329 were wasted, 212 of them on a bug in the test. /test asked for
an offline run before queueing; nothing checked that it was done.

What counts against a run: a FAIL verdict or a Lua error in a step. What doesn't, "game only":
  - a wait only the player or the game can end, and what the step does after it;
  - a step marked gameOnly = "why" in the test, or --game-only "<step>: why" on the add;
  - an error over something the stand-in hasn't got (its placeholder table, a game constant);
  - a learned limit: the same words failed offline for a run whose step then passed in the game
    (Tools/tests/rehearse-limits.json, written by `testqueue.py wait`; this PC only, like the history).
A learned limit holds for those words only: a new failure in the same step still counts. A test that needs another
addon is not tried. The tryout can't see secret values, protected calls, real text or the camera.
"""
import argparse
import glob
import json
import os
import re
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
LIMITS = os.path.join(ROOT, "Tools", "tests", "rehearse-limits.json")
KEPT = os.path.join(ROOT, "Tools", ".cache", "rehearsals")  # (each queued run's findings, till its result)
WOW = os.environ.get("CINE_WOW", r"C:\Program Files (x86)\World of Warcraft")
FOLDERS = {"forever": "_forever_", "retail": "_retail_"}
WALL = 40  # (real seconds the steps get)
KEEP_DAYS = 14

# An error the stand-in made: its placeholder is a table, and it has no game constants (ERR_QUEST_...).
STAND_IN = re.compile(r"got table\)|with table\b|table with\b|a table value|global '[A-Z][A-Z0-9_]+' \(a nil value\)"
                      r"|no end after \d+ s")


def saved_file(client):
    """The newest saved settings of the dev copy on a client, or None."""
    found = glob.glob(os.path.join(WOW, FOLDERS.get(client, "?"), "WTF", "Account", "*", "SavedVariables",
                                   "CinematicDev.lua"))
    return max(found, key=os.path.getmtime) if found else None


def key_of(test, step, text):
    """A finding's words with its numbers out, so a limit holds when only a number moved."""
    return "%s|%s|%s" % (test, step, re.sub(r"-?\d+(?:\.\d+)?", "#", text).strip().lower()[:200])


def parse(output):
    """[(step, kind, words)] from rehearse.lua's lines."""
    out = []
    for line in output.splitlines():
        part = line.split("\t", 3)
        if len(part) == 4 and part[0] == "R":
            out.append((part[1], part[2], part[3]))
    return out


def play(test, words, client="forever", saved=None, wall=WALL):
    """Plays a test: (findings, why it couldn't be tried or "")."""
    if client not in FOLDERS:
        return [], "no stand-in for " + client
    saved = saved or saved_file(client) or "-"
    cmd = [sys.executable, "-I", "Tools/offline/run.py", "Tools/offline/rehearse.lua", client, test,
           ",".join(words) or "-", saved.replace("\\", "/")]
    env = dict(os.environ, CINE_REHEARSE_SECONDS=str(wall))
    try:
        p = subprocess.run(cmd, cwd=ROOT, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=wall + 40)
    except subprocess.TimeoutExpired:
        return [], "it didn't end in %d s" % (wall + 40)
    except OSError as exc:
        return [], str(exc)
    found = parse(p.stdout)
    if not any(kind == "TOOK" or kind in ("GAMEONLY", "NOTEST") and step == "run" for step, kind, _ in found):
        tail = [line for line in (p.stdout + p.stderr).splitlines() if line.strip()][-2:]
        return found, "the stand-in stopped: " + " / ".join(tail)[:300]
    return found, ""


def load_limits(path=LIMITS):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def waivers(text, steps):
    """--game-only "step: why; step: why" as ({step: why}, problem or ""). A step without a real why is refused."""
    out = {}
    for part in filter(None, (p.strip() for p in (text or "").split(";"))):
        step, _, why = part.partition(":")
        step, why = step.strip(), why.strip()
        if steps and step not in steps:
            return {}, "--game-only names %r, no step of this test" % step
        if len(why.split()) < 3:
            return {}, "--game-only %s: say what only the game can show, in a few words" % step
        out[step] = why
    return out, ""


def judge(test, found, limits, waived=()):
    """Sorts the findings: {"bad": [...], "limits": [...], "waived": [...], "standin": [...], "waits": [...],
    "passed": n, "skips": [...]}, each entry (step, kind, words)."""
    out = {"bad": [], "limits": [], "waived": [], "standin": [], "waits": [], "skips": [], "passed": 0}
    for step, kind, text in found:
        if kind == "PASS":
            out["passed"] += 1
        elif kind in ("WAIT", "STUCK", "LATE", "GAMEONLY"):
            out["waits"].append((step, kind, text))
        elif kind == "SKIP":
            out["skips"].append((step, kind, text))
        elif kind in ("FAIL", "CRASH"):
            where = ("standin" if STAND_IN.search(text) else "waived" if step in waived
                     else "limits" if key_of(test, step, text) in limits else "bad")
            out[where].append((step, kind, text))
        elif kind == "HANG":
            out["standin"].append((step, kind, text))
    return out


def say(test, sorted_, why="", took=None):
    """The lines a tryout prints."""
    if why:
        return ["tryout: not judged, %s" % why]
    s = sorted_
    lines = ["tryout: %d check(s) passed, %d failed%s" % (s["passed"], len(s["bad"]),
                                                       ", %.0f s" % took if took is not None else "")]
    for step, kind, text in s["bad"]:
        lines.append("  %s %s: %s" % ("ERROR in" if kind == "CRASH" else "FAIL", step, text[:300]))
    only = []
    for step, kind, text in s["waits"]:
        only.append("%s (%s)" % (step, {"WAIT": "waits: ", "LATE": "", "STUCK": "", "GAMEONLY": ""}[kind] + text[:70]))
    for step, _, _ in s["standin"]:
        only.append("%s (the stand-in lacks something it reads)" % step)
    for name, label in (("limits", "known offline limit"), ("waived", "your --game-only")):
        steps = sorted({step for step, _, _ in s[name]})
        only += ["%s (%s)" % (step, label) for step in steps]
    if only:
        lines.append("  game only: " + "; ".join(dict.fromkeys(only)))
    if not s["passed"] and not s["bad"]:
        lines[0] = "tryout: nothing in this run could be judged offline"
    if s["skips"]:
        lines.append("  skipped itself: " + "; ".join("%s (%s)" % (step, text[:90]) for step, _, text in s["skips"][:6]))
    return lines


def problem(s):
    """Why the run is refused, or ""."""
    if not s["bad"]:
        return ""
    steps = sorted({step for step, _, _ in s["bad"]})
    return ("the test fails offline (above): %s. Fix the test or the code. If only the game can show it, mark the step "
            "gameOnly = \"why\" in the test, or add --game-only \"%s: <what only the game shows>\"."
            % (", ".join(steps), steps[0]))


def keep(qid, test, client, s, folder=None):
    """The findings that didn't stop the run, kept till its result (learn)."""
    folder = folder or KEPT
    os.makedirs(folder, exist_ok=True)
    for name in os.listdir(folder):
        full = os.path.join(folder, name)
        if name.endswith(".json") and time.time() - os.path.getmtime(full) > KEEP_DAYS * 86400:
            os.remove(full)
    with open(os.path.join(folder, qid + ".json"), "w", encoding="utf-8") as f:
        json.dump({"test": test, "client": client, "failed": s["waived"] + s["limits"]}, f)


VERDICT = re.compile(r"verdict (PASS|FAIL|SKIP) ([^:]+): ")


def learn(qid, lines, folder=None, path=LIMITS):
    """A finished run's game log against its tryout: a check waved through offline whose step passed in the game (a
    PASS, no FAIL) is a limit from now on; a step that failed in the game too is told, and its limit dropped."""
    kept = os.path.join(folder or KEPT, qid + ".json")
    try:
        with open(kept, encoding="utf-8") as f:
            was = json.load(f)
    except (OSError, ValueError):
        return []
    good, bad = set(), set()
    for line in lines:
        m = VERDICT.search(line)
        if m:
            {"PASS": good, "FAIL": bad}.get(m.group(1), set()).add(m.group(2))
    limits, out, new, dropped = load_limits(path), [], 0, 0
    for step, _, text in was.get("failed", []):
        k = key_of(was["test"], step, text)
        if step in bad:
            out.append("the tryout already failed step %s offline, and the game did too: %s" % (step, text[:160]))
            dropped += limits.pop(k, None) is not None
        elif step in good and k not in limits:
            limits[k] = {"run": qid, "at": time.strftime("%Y-%m-%d")}
            new += 1
    if new or dropped:
        tmp = path + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(limits, f, indent=0, sort_keys=True)
        os.replace(tmp, path)
    if new:
        out.append("tryout: %d offline limit(s) learned from this run" % new)
    os.remove(kept)
    return out


def selftest():
    import tempfile
    fails = []

    def check(name, ok):
        print(("PASS " if ok else "FAIL ") + name)
        if not ok:
            fails.append(name)
    found = parse("noise\nR\ta\tPASS\tfine\nR\ta\tFAIL\t3 up, 2 wanted\nR\tb\tCRASH\tx.lua:1: attempt to call a nil value\n"
                  "R\tc\tCRASH\tx.lua:2: bad argument #2 to 'min' (number expected, got table)\n"
                  "R\td\tCRASH\tx.lua:3: attempt to index global 'ERR_INV_FULL' (a nil value)\nR\te\tWAIT\tHit any mob\n")
    s = judge("t", found, {})
    check("a FAIL and a script error count, a wait and the stand-in's own errors don't",
          [x[0] for x in s["bad"]] == ["a", "b"] and [x[0] for x in s["standin"]] == ["c", "d"] and s["passed"] == 1
          and problem(s) != "")
    check("a global function of ours that is nil still counts",
          judge("t", [("a", "CRASH", "x.lua:1: attempt to call global 'Helper' (a nil value)")], {})["bad"] != [])
    lim = {key_of("t", "a", "9 up, 7 wanted"): {}}
    s2 = judge("t", found, lim, {"b": "why"})
    check("a learned limit holds with other numbers, a waived step passes, nothing is left", not s2["bad"]
          and len(s2["limits"]) == 1 and len(s2["waived"]) == 1 and problem(s2) == "")
    check("other words in the same step still count", judge("t", [("a", "FAIL", "the page is shut")], lim)["bad"] != [])
    check("--game-only: a step with no why, or an unknown step, is refused",
          waivers("a: yes", ["a"])[1] and waivers("z: only the game draws it", ["a"])[1]
          and waivers("a: only the game draws it", ["a"]) == ({"a": "only the game draws it"}, ""))
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "limits.json")
        keep("q1", "t", "forever", s2, tmp)
        said = learn("q1", ["1 verdict PASS a: fine", "2 verdict FAIL b: broken"], tmp, path)
        now = load_limits(path)
        check("learned from the game: a step that passed there is a limit, one that failed there is told and isn't",
              list(now) == [key_of("t", "a", "3 up, 2 wanted")] and any("step b" in line for line in said))
        keep("q2", "t", "forever", judge("t", found, now, {"b": "why"}), tmp)
        learn("q2", ["1 verdict FAIL a: broken"], tmp, path)
        check("a limit whose step then fails in the game is dropped", load_limits(path) == {})
        check("a run with no tryout kept: nothing said", learn("q3", ["1 verdict PASS a: x"], tmp, path) == [])
    # The real thing: the kit's own check, played through.
    got, why = play("kitcheck", ["set", "wait", "cinemode"], saved="-")
    s = judge("kitcheck", got, {})
    check("kitcheck's set, cinemode and wait steps pass on the stand-in" + (": " + why if why else ""),
          not why and s["passed"] >= 3 and not s["bad"])
    print("%d failed" % len(fails) if fails else "all passed")
    return 1 if fails else 0


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("test", nargs="?")
    p.add_argument("steps", nargs="*")
    p.add_argument("--client", default="forever", choices=sorted(FOLDERS))
    p.add_argument("--game-only", default="")
    p.add_argument("--limits", action="store_true")
    p.add_argument("--selftest", action="store_true")
    o = p.parse_args()
    if o.selftest:
        return selftest()
    if o.limits:
        for k, v in sorted(load_limits().items()):
            if not o.test or k.startswith(o.test + "|"):
                print("%s  (%s %s)" % (k, v.get("run"), v.get("at")))
        return 0
    if not o.test:
        p.error("which test?")
    waived, bad = waivers(o.game_only, None)
    if bad:
        print("tryout: " + bad)
        return 1
    began = time.time()
    found, why = play(o.test, o.steps, o.client)
    s = judge(o.test, found, load_limits(), waived)
    print("\n".join(say(o.test, s, why, time.time() - began)))
    return 1 if s["bad"] else 0


if __name__ == "__main__":
    sys.exit(main())
