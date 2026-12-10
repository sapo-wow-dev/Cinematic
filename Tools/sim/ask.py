"""Bench first: a question about Cinematic's speed, garbage or behaviour,
answered on the replay bench before any game run (dev tool, 2026-12-02).

    python -I Tools/sim/ask.py "is Cinematic slower turning in a crowd since HEAD~3?"
    python -I Tools/sim/ask.py "garbage standing still in a city" --dry

It reads the question for:
  - the situation (turning, crowd, city, fight, still, moving, mounted,
    flying, taxi, group, dungeon, raid; retail): the recordings it plays are
    the ones that hold it (each recording's header.situation, written by
    /cine debug simhere; the older ones by name, KNOWN below);
  - what is asked (speed: slower, lag, ms, fps...; garbage: garbage, memory,
    KB...; behaviour: does, shows, hides, calls...; none named: all three);
  - "since <ref>" (or --ref): the code then, set against the code now
    (Tools/sim/compare.py); without one, the code now against HEAD.
Then it says plainly which recordings answer it, what the bench can't say
about it (Tools/sim/coverage.md's gaps for that situation, and what a
recording older than the recorder's last change lacks), which recording is
missing and the one queue command that makes it, and (unless --dry) runs
compare.py and, for garbage, Tools/sim/garbage.lua on each recording that
holds the game's own rows.
Exits 0 when some recording holds every part of the situation asked, 2 when
none does (the missing one is named), 1 on a run's failure.
"""
import argparse
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCENARIOS = os.path.join(ROOT, "Tools", "sim", "scenarios")
LUA_RUN = [sys.executable, "-I", os.path.join("Tools", "offline", "run.py")]

# Words of a question -> a situation tag.
TAGS = [
    ("turning", r"\bturn(s|ing|ed)?\b|\bcamera\b|\brotat\w*|\bspin\w*|\blook(ing)? around"),
    ("crowd", r"\bcrowd\w*|\bbusy\b|\bplates?\b|\bnameplates?\b|\bpeople\b|\bplayers around"),
    ("city", r"\bcity\b|\bcities\b|\bstormwind\b|\borgrimmar\b|\bironforge\b|\bundercity\b|\bcapital\b|\btown\b"),
    ("fight", r"\bfight\w*|\bcombat\b|\bpull\w*|\bmobs?\b|\bquest(ing)?\b|\bkill\w*"),
    ("still", r"\bstill\b|\bidle\b|\bstanding\b|\bstand\b|\bafk\b|\bnothing happen\w*"),
    ("moving", r"\bwalk\w*|\bmoving\b|\bmove\b|\brunning\b|\bstraf\w*|\bauto-?run\b"),
    ("mounted", r"\bmount(ed)?\b|\briding\b"),
    ("flying", r"\bfly(ing)?\b|\bflight\b|\bgryphon\b|\bskyrid\w*"),
    ("taxi", r"\btaxi\b|\bflight path\b|\bflightpath\b"),
    ("group", r"\bgroup\b|\bparty\b"),
    ("dungeon", r"\bdungeon\b|\binstance\b"),
    ("raid", r"\braid\b"),
]
METRICS = [
    ("speed", r"\bslow\w*|\bfast\w*|\blag\w*|\bms\b|\bfps\b|\bcpu\b|\bstutter\w*|\bhitch\w*|\bframe ?rate\b|\bspeed\b|\bcost\w*"),
    ("garbage", r"\bgarbage\b|\bmemory\b|\bkb\b|\balloc\w*|\bgc\b|\bmb\b"),
    ("behaviour", r"\bdoes\b|\bdo we\b|\bshow\w*|\bhide\w*|\bhidden\b|\bfade\w*|\bcalls?\b|\bbehav\w*|\bwhy\b|\bchang\w*"),
]
# The recordings from before header.situation (2026-12-02): their situation by
# what was played (Tools/sim/recording-guide.md, the calibration tests).
KNOWN = {
    "calibrate-city-forever": "city,crowd,still",
    "calibrate-flash-forever": "fight,moving",
    "calibrate-quest-forever": "fight,moving",
    "calibrate-still-forever": "still",
    "calibrate-turn-forever": "city,crowd,still,turning",
    "calibrate-turn-q38ed-forever": "city,crowd,still,turning",
    "calibrate-pool-forever": "fight,moving",
    # (q77f9 and q7b26, 2026-12-03: fights by mobs, the player's speed 9.2 and 0 recorded.)
    "calibrate-range-forever": "fight,moving",
    "calibrate-took-forever": "fight,moving",
    "calibrate-city-retail": "city,crowd,still",
    "calibrate-quest-retail": "fight,moving",
    "calibrate-range-retail": "fight,moving",
    "city-still-forever": "city,crowd,still",
    "city-walk-forever": "city,crowd,moving",
    "flight-forever": "flying,taxi,moving",
    "quest-solo-forever": "fight,moving",
    "dungeon-pull-retail": "dungeon,instance,group,fight",
}
# What the recorder started writing when (a recording older lacks it).
RECORDER_SINCE = [
    ("2026-12-02 23:00", "the movement keys (strafe, mouse steer, auto-run), the tooltip over a unit (SetUnit), the cast "
     "bars, extra action buttons, XP bars and the tooltip's health bar shown and hidden, and keys the test pressed for you"),
]
# What the bench can't say, by what's asked and the situation (Tools/sim/coverage.md).
LIMITS = {
    "speed": [
        "ms are estimates: Cinematic's Lua at the game's speed (callcost.lua's Lua probe) plus each call's measured "
        "cost to the game (callcost.lua, 'frame' kinds include the layout and drawing they set off); call kinds not "
        "measured there count 0",
        "Blizzard's own UI Lua isn't run: what Cinematic's calls set off in it (a SetPoint into a layout chain) isn't "
        "counted, except the nameplate layout pass (stood in)",
    ],
    "garbage": [
        "the game's own garbage (its C side, its UI Lua) isn't in it: only Cinematic's, set against the game's rows "
        "where the recording holds them (calibrate-* recordings, header.gameKb)",
    ],
    "behaviour": [
        "the game's frames are stand-ins: what Blizzard's code did to them comes from the recording (shown changes, "
        "bars, alpha, the calls Cinematic hooks); a frame the recording didn't map never changes",
    ],
    "turning": ["the camera itself isn't simulated: plates come and go as the recording had them"],
    "crowd": ["plates are built from the recording's first plate (one template for all)"],
    "fight": ["the combat log is closed on Forever (as in the game); retail's isn't recorded"],
    "moving": ["your position isn't played: what Cinematic reads of it is the recording's snapshot"],
    "city": [],
    "still": [],
    "flying": ["flight speed and the skyriding glide come from snapshots, not a model"],
    "taxi": [],
    "mounted": [],
    "group": ["group frames stand in from the frame map; a raid joined mid-recording isn't stood in"],
    "dungeon": ["only a retail recording holds a dungeon"],
    "raid": ["no recording holds a raid"],
}
# Never played on any recording (Tools/sim/coverage.md "never ran"): said when
# the question names them.
NEVER = [
    (r"\bchat\b|\btyp\w*|\bedit ?box", "typing in chat (the edit boxes' scripts): no recording types"),
    (r"\bgossip\b|\bquest (window|frame|dialog)|\btalk\w* to\b|\bnpc\b", "an NPC's gossip or quest window: no recording opens one (QuestTalk's hooks never ran)"),
    (r"\bedit mode\b", "Edit Mode: never opened on the bench"),
    (r"\bsettings\b|\boptions\b|\bmenu\b", "the game's Settings panel and Cinematic's own pages: not opened by any recording"),
    (r"\btalent\w*|\binspect\w*", "talents and inspecting: not recorded"),
    (r"\bminimap zoom\b|\bping\b", "the minimap's zoom and pings: not recorded"),
    (r"\bloot\w*|\bbags?\b|\bmerchant\b|\bvendor\b", "loot, bags and merchants: only in the fight recordings (few)"),
]


def header(path):
    """The recording's header fields (the first table's plain ones)."""
    fields = {}
    with open(path, encoding="utf-8", errors="replace") as f:
        started = False
        for line in f:
            if not started:
                started = line.strip().startswith("header = {")
                continue
            if line.startswith("\t}"):
                break
            m = re.match(r'\t\t\["(\w+)"\] = "(.*)",\s*$', line)
            if m:
                fields[m.group(1)] = m.group(2)
            elif re.match(r'\t\t\["gameKb"\] = \{', line):
                fields["gameKb"] = "yes"
    return fields


def recordings():
    found = []
    for name in sorted(os.listdir(SCENARIOS)):
        if not name.endswith(".lua"):
            continue
        key = name[:-4]
        h = header(os.path.join(SCENARIOS, name))
        tags = h.get("situation") or KNOWN.get(key, "")
        client = h.get("client") or ("retail" if key.endswith("-retail") else "forever")
        found.append({"name": key, "tags": set(t for t in tags.split(",") if t), "client": client, "header": h})
    return found


def read_question(text):
    low = text.lower()
    tags = [tag for tag, rx in TAGS if re.search(rx, low)]
    if "taxi" in tags and "flying" not in tags:
        tags.append("flying")
    metrics = [m for m, rx in METRICS if re.search(rx, low)] or [m for m, _ in METRICS]
    ref = None
    m = re.search(r"\bsince\s+([\w./~^@{}-]+)", text)
    if m:
        ref = m.group(1).rstrip("?.,")
    client = "retail" if re.search(r"\bretail\b", low) else "forever"
    never = [why for rx, why in NEVER if re.search(rx, low)]
    return {"tags": tags, "metrics": metrics, "ref": ref, "client": client, "never": never}


def pick(asked, found):
    """Full matches (every tag), then the closest partial ones."""
    same = [r for r in found if r["client"] == asked["client"]]
    want = set(asked["tags"])
    full = [r for r in same if want <= r["tags"]]
    # (The fewest extra tags first: the plainest recording that holds it.)
    full.sort(key=lambda r: (len(r["tags"] - want), r["name"]))
    partial = sorted((r for r in same if r not in full and r["tags"] & want),
                     key=lambda r: (-len(r["tags"] & want), r["name"]))
    return full, partial


def recorder_lacks(rec):
    date = rec["header"].get("date", "")
    return [what for since, what in RECORDER_SINCE if date and date < since]


def plan(question, asked, found):
    """The plain answer: what plays it, what it can't say, what's missing. Returns (lines, scenarios, missing)."""
    out = ["question: " + question]
    out.append("reads as: situation %s; %s; %s; client %s" % (
        ", ".join(asked["tags"]) or "(none named: any)", " + ".join(asked["metrics"]),
        ("the code at %s against now" % asked["ref"]) if asked["ref"] else "uncommitted changes against HEAD",
        asked["client"]))
    full, partial = pick(asked, found)
    missing = None
    if not asked["tags"]:
        chosen = [r for r in found if r["client"] == asked["client"] and r["name"].startswith("calibrate-")][:3]
    else:
        chosen = full[:3]
    if chosen:
        out.append("plays: " + ", ".join("%s (%s)" % (r["name"], ",".join(sorted(r["tags"]))) for r in chosen))
    else:
        want = set(asked["tags"])
        missing = sorted(want)
        out.append("NO recording holds all of: %s" % ", ".join(missing))
        for r in partial[:3]:
            out.append("  closest: %s has %s, lacks %s" % (r["name"], ",".join(sorted(r["tags"] & want)),
                                                       ",".join(sorted(want - r["tags"]))))
    out.append("the bench can't say:")
    seen = set()
    for key in asked["metrics"] + asked["tags"]:
        for line in LIMITS.get(key, []):
            if line not in seen:
                seen.add(line)
                out.append("  - " + line)
    for why in asked["never"]:
        out.append("  - never played: " + why)
    for since, what in RECORDER_SINCE:
        old = [r["name"] for r in chosen if r["header"].get("date", "") < since]
        if old:
            out.append("  - recorded before %s (%s), so they lack: %s" % (since, ", ".join(old), what))
    if missing or any(recorder_lacks(r) for r in chosen) or asked["never"]:
        situation = ", ".join(missing or asked["tags"]) or "the situation asked"
        note = "situation: " + situation
        # (An addon can't move you: walking is your auto-run, one key after Ready.)
        if "moving" in (missing or asked["tags"]):
            note += "; press auto-run after Ready"
        out.append("to record it (one game run, hands off after Ready, anywhere the situation is):")
        out.append('  python -I Tools/testqueue.py add simhere --session "<this session>" --note "%s" --answers "record the situation: %s"' % (note, situation))
        out.append("  then: python -I Tools/sim/convert.py --calibration, and ask again")
    return out, chosen, missing


def run(cmd):
    print("$ " + " ".join(cmd), flush=True)
    done = subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL)
    return done.returncode


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("question")
    parser.add_argument("--ref", help="the code to set against (default: the question's 'since <ref>', else HEAD)")
    parser.add_argument("--dry", action="store_true", help="say what would be played and what can't be said; run nothing")
    parser.add_argument("--toc", help="CinematicDev.toc for the dev copy's features (compare.py --toc)")
    args = parser.parse_args(argv)
    asked = read_question(args.question)
    if args.ref:
        asked["ref"] = args.ref
    lines, chosen, missing = plan(args.question, asked, recordings())
    print("\n".join(lines), flush=True)
    if args.dry or not chosen:
        return 2 if missing else 0
    failed = False
    names = [r["name"] for r in chosen]
    if "speed" in asked["metrics"] or "behaviour" in asked["metrics"] or asked["ref"]:
        cmd = [sys.executable, "-I", os.path.join("Tools", "sim", "compare.py"), *names, "--ref", asked["ref"] or "HEAD"]
        if args.toc:
            cmd += ["--toc", args.toc]
        code = run(cmd)
        # (compare.py exits 1 when the calls into the game differ: an answer, not a failure.)
        if code not in (0, 1):
            failed = True
    if "garbage" in asked["metrics"]:
        for r in chosen:
            if r["header"].get("gameKb"):
                cmd = LUA_RUN + [os.path.join("Tools", "sim", "garbage.lua"), r["name"]]
                if args.toc:
                    cmd += ["--toc", args.toc]
                if run(cmd) != 0:
                    failed = True
            else:
                print("(%s holds no game garbage rows: garbage.lua skipped; a simhere recording has them)" % r["name"])
    if failed:
        return 1
    return 2 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
