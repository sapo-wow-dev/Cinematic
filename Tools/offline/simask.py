"""Tools/sim/ask.py, the bench-first command, read and routed right (dev tool check):

    python -I Tools/offline/simask.py

Each question's situation, what's asked and the ref, the recordings it picks
(the plainest that holds every part first), and the plain answer's lines:
what the bench can't say, the missing recording and its one queue command.
Runs nothing on the bench (ask.plan only).
"""
import importlib.util
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
spec = importlib.util.spec_from_file_location("ask", os.path.join(ROOT, "Tools", "sim", "ask.py"))
ask = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ask)

fails = 0


def check(name, ok, detail=""):
    global fails
    if not ok:
        fails += 1
    print(("PASS " if ok else "FAIL ") + name + (" (%s)" % detail if detail else ""))


def rec(name, tags, date="2026-12-03 10:00:00", client="forever", **header):
    return {"name": name, "tags": set(tags.split(",")), "client": client, "header": dict(date=date, **header)}


# A made-up shelf of recordings (the real one changes with each recording).
SHELF = [
    rec("calibrate-turn-forever", "city,crowd,still,turning", date="2026-12-02 20:12:17", gameKb="yes"),
    rec("calibrate-city-forever", "city,crowd,still", date="2026-12-02 10:33:35", gameKb="yes"),
    rec("calibrate-still-forever", "still", gameKb="yes"),
    rec("quest-solo-forever", "fight,moving", date="2026-12-01 07:25:51"),
    rec("dungeon-pull-retail", "dungeon,instance,group,fight", client="retail"),
]

q = ask.read_question("is Cinematic slower turning in a crowd since HEAD~3?")
check("situation read: turning and crowd", q["tags"] == ["turning", "crowd"], q["tags"])
check("what's asked: speed only", q["metrics"] == ["speed"], q["metrics"])
check("the ref after 'since'", q["ref"] == "HEAD~3", q["ref"])
lines, chosen, missing = ask.plan("x", q, SHELF)
check("plays the turning minute", [r["name"] for r in chosen] == ["calibrate-turn-forever"], [r["name"] for r in chosen])
text = "\n".join(lines)
check("says what it can't: the camera isn't simulated", "camera itself isn't simulated" in text)
check("says the recording is older than the recorder's change", "recorded before" in text and "calibrate-turn-forever" in text)

q = ask.read_question("garbage standing still")
lines, chosen, missing = ask.plan("x", q, SHELF)
check("garbage only", q["metrics"] == ["garbage"], q["metrics"])
check("the plainest recording first (still alone before the city's)", chosen and chosen[0]["name"] == "calibrate-still-forever",
      [r["name"] for r in chosen])

q = ask.read_question("garbage while strafing on a mount")
check("strafing reads as moving, a mount as mounted", set(q["tags"]) == {"moving", "mounted"}, q["tags"])
lines, chosen, missing = ask.plan("x", q, SHELF)
text = "\n".join(lines)
check("no recording: says so and names what's missing", not chosen and missing == ["mounted", "moving"], missing)
check("the closest one named with what it lacks", "closest: quest-solo-forever" in text and "lacks mounted" in text)
check("one queue command for simhere, auto-run asked for moving",
      "testqueue.py add simhere" in text and "press auto-run after Ready" in text)

q = ask.read_question("does chat typing lag in Stormwind")
check("a city by its name", "city" in q["tags"], q["tags"])
lines, chosen, missing = ask.plan("x", q, SHELF)
check("typing in chat said never played", any("never played: typing in chat" in line for line in lines))

q = ask.read_question("is the retail dungeon pull slower")
lines, chosen, missing = ask.plan("x", q, SHELF)
check("retail asked: retail's recordings only", q["client"] == "retail" and [r["name"] for r in chosen] == ["dungeon-pull-retail"],
      [r["name"] for r in chosen])

q = ask.read_question("is it slower?")
lines, chosen, missing = ask.plan("x", q, SHELF)
check("no situation named: the calibration minutes", chosen and all(r["name"].startswith("calibrate-") for r in chosen),
      [r["name"] for r in chosen])

# The real shelf reads: every recording has a situation and a client.
real = ask.recordings()
bare = [r["name"] for r in real if not r["tags"]]
check("every recording on the shelf has a situation (header.situation or KNOWN)", not bare, ", ".join(bare))

print("simask: all passed" if fails == 0 else "simask: %d failed" % fails)
sys.exit(1 if fails else 0)
