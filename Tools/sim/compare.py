"""Replay bench, before and after: the same recordings on the code at a git ref
and on the code as it is now, side by side (dev tool).

    python -I Tools/sim/compare.py [scenario ...] [--ref HEAD] [--files a.lua b.lua] [--profile NAME] [--profiled]
        [--toc CinematicDev.toc]

Each scenario (Tools/sim/scenarios/<name>.lua; default: city-still-forever,
calibrate-city-forever, calibrate-quest-forever) is played by Tools/sim/run.lua
twice: in a copy of this checkout with the --files put back as they are at
--ref (default: every Lua file changed since it, Tools/ left out), and here.
Cinematic's own profiling is off (as players run it) unless --profiled.

Says, per scenario:
  - whether Cinematic's calls into the game are the same (what a player sees:
    a change here is a change of behaviour, to explain or fix);
  - each job whose changes, game reads, frame reads (GetPoint and the like) or
    garbage moved, up or down, with its parts (cost moved from one job to
    another shows as one down and one up);
  - jobs that appeared or went;
  - the game's own work for our calls, ms a second, before and after, from what
    each call kind costs the game (Tools/sim/callcost.lua, measured in it by
    /cine debug simcalturn): "this change adds N ms a second of the game's work",
    and our ms a frame estimated;
  - the totals.
Exits 1 when the calls into the game differ in any scenario.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
import concurrent.futures

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_SCENARIOS = ["city-still-forever", "calibrate-city-forever", "calibrate-quest-forever"]
ROW = re.compile(r"\s+([\d.]+)\s+(\d+)%\s+(\d+)%\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+(.*?):\s")
PART = re.compile(r"([^,(]+?)(?: \(([\d.]+) reads/s, ([\d.]+) fread/s, ([\d.]+) KB/s\))?(?:, |$)")


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout


def changed_files(ref):
    names = git("diff", "--name-only", ref, "--", "*.lua").split()
    names += git("ls-files", "--others", "--exclude-standard", "--", "*.lua").split()
    return sorted({n for n in names if not n.startswith("Tools/")})


def make_old_tree(ref, files, into):
    """This checkout copied (tracked and untracked files, and the ignored
    game data the bench reads), the files put back as at ref."""
    listed = git("ls-files", "-co", "--exclude-standard", "-z").split("\0")
    ignored = [n for n in git("ls-files", "-o", "-i", "--exclude-standard", "--", "Tools/engine", "Tools/sim").splitlines()]
    for name in listed + ignored:
        if not name:
            continue
        src = os.path.join(ROOT, name)
        if os.path.isfile(src):
            dst = os.path.join(into, name)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(src, dst)
    for name in files:
        dst = os.path.join(into, name)
        try:
            old = subprocess.run(["git", "show", f"{ref}:{name}"], cwd=ROOT, capture_output=True, check=True).stdout
        except subprocess.CalledProcessError:
            if os.path.exists(dst):
                os.remove(dst)  # (new since ref: not there before)
            continue
        with open(dst, "wb") as out:
            out.write(old)


def saved_settings():
    """The dev copy's saved settings (CinematicDev.lua) under the Forever
    client's account folder, as Tools/sim/calibrate.lua finds them, or None."""
    base = r"C:\Program Files (x86)\World of Warcraft\_forever_\WTF\Account"
    found = None
    for top, _dirs, names in os.walk(base):
        if "CinematicDev.lua" in names and top.endswith("SavedVariables"):
            found = os.path.join(top, "CinematicDev.lua")
    return found


def recorded_since_login(scenario):
    path = os.path.join(ROOT, "Tools", "sim", "scenarios", scenario + ".lua")
    with open(path, encoding="utf-8", errors="replace") as f:
        m = re.search(r'\["sinceLogin"\] = "([\d.]+)"', f.read(20000))
    return m and float(m.group(1))


def plate_setup(scenario):
    """The recording's plate setup (Dev/TestKit.lua's r:PlateSetup: crowd or
    yours; header.plateSetup), or None for one made before 2026-12-03."""
    path = os.path.join(ROOT, "Tools", "sim", "scenarios", scenario + ".lua")
    with open(path, encoding="utf-8", errors="replace") as f:
        m = re.search(r'\["plateSetup"\] = "(\w+)"', f.read(20000))
    return m and m.group(1)


def play(tree, scenario, profile, plain, saved, settle):
    path = os.path.join(ROOT, "Tools", "sim", "scenarios", scenario + ".lua")
    cmd = [sys.executable, "-I", "Tools/offline/run.py", "Tools/sim/run.lua", path, "forever", "60", profile or "-",
           "plain" if plain else "profiled", saved or ""]
    # (A recording that says when after the login it began is played from
    # then; one that doesn't, from --settle on: past the profiles' warm-up.)
    if not recorded_since_login(scenario):
        cmd.append(str(settle))
    done = subprocess.run(cmd, cwd=tree, capture_output=True, text=True, stdin=subprocess.DEVNULL)
    return done.stdout + done.stderr


def section(text, start, stop):
    out, on = [], False
    for line in text.splitlines():
        if line.startswith(start):
            on = True
            continue
        if on and line.startswith(stop):
            break
        if on:
            out.append(line)
    return out


def unlined(name):
    """A job's name without its line numbers ("loop ShoulderCam.lua:3729"): the
    same loop on code with lines added above it is the same job."""
    return re.sub(r"(\.lua):-?\d+", r"\1", name)


def jobs(text):
    """job -> (runs/s, changes/s, reads/s, fread/s, KB/s); parts too, as their own.
    Names without line numbers; two of a name added together."""
    out, last = {}, None

    def put(name, values):
        was = out.get(name)
        out[name] = tuple(a + b for a, b in zip(was, values)) if was else values

    for line in section(text, "-- engine map", "-- errors"):
        m = ROW.match(line)
        if m:
            last = unlined(m.group(9))
            put(last, (float(m.group(1)), float(m.group(4)), float(m.group(6)), float(m.group(7)), float(m.group(8))))
            continue
        if "its parts:" in line and last:
            for p in PART.finditer(line.split("its parts:", 1)[1].strip()):
                name = p.group(1).strip()
                if name and p.group(2) is not None:
                    put(f"{last} > {unlined(name)}", (0.0, 0.0, float(p.group(2)), float(p.group(3)), float(p.group(4))))
    return out


WORK_ROW = re.compile(r"\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+(\S+) \((\w+)\)\s*$")


def game_work(text):
    """The bench report's "the game's work for our calls" (Tools/sim/callcost.lua's
    costs): (kind -> (calls/s, ms a call, ms a second), total ms a second, us
    estimated ms a frame), or None when the costs aren't measured."""
    if "-- the game's work for our calls (" not in text:
        return None
    kinds, total, us = {}, 0.0, None
    for line in section(text, "-- the game's work for our calls (", "-- "):
        m = WORK_ROW.match(line)
        if m:
            kinds[m.group(4)] = (float(m.group(1)), float(m.group(2)), float(m.group(3)))
            continue
        m = re.search(r"in all: ([\d.]+) ms a second", line)
        if m:
            total = float(m.group(1))
        m = re.search(r"us, estimated: ([\d.]+) ms a frame", line)
        if m:
            us = float(m.group(1))
    return kinds, total, us


def game_work_lines(old_text, new_text):
    """What the change costs the game, from the calls' costs measured in it
    (Tools/sim/callcost.lua): its work for our calls before and after, the
    kinds that moved, and our ms a frame estimated."""
    before, after = game_work(old_text), game_work(new_text)
    if not before or not after:
        return ["  the game's work for our calls: not measured yet (Tools/sim/callcost.lua; /cine debug simcalturn)"]
    kb, tb, ub = before
    ka, ta, ua = after
    moves = []
    for kind in sorted(set(kb) | set(ka), key=lambda k: -abs(ka.get(k, (0, 0, 0))[2] - kb.get(k, (0, 0, 0))[2])):
        cb, ca = kb.get(kind, (0.0, 0.0, 0.0)), ka.get(kind, (0.0, 0.0, 0.0))
        delta = ca[2] - cb[2]
        if abs(delta) >= 0.0005 or abs(ca[0] - cb[0]) >= 0.1:
            cost = ca[1] or cb[1]
            moves.append(f"{kind} {cb[0]:.1f} -> {ca[0]:.1f}/s x {cost:.4f} ms = {delta:+.3f} ms a second")
    lines = [f"  the game's work for our calls: {tb:.3f} -> {ta:.3f} ms a second ({ta - tb:+.3f})"
             + (": " + "; ".join(moves) if moves else ": no kind moved")]
    if ub is not None and ua is not None:
        lines.append(f"  us, estimated (our Lua at the game's speed and the calls' own): {ub:.3f} -> {ua:.3f} ms a frame "
                     f"({ua - ub:+.3f})")
    return lines


def moved(before, after, threshold_share, threshold_abs):
    return abs(after - before) > max(threshold_abs, threshold_share * max(before, after))


def compare(scenario, old_text, new_text):
    say = []
    calls_old = section(old_text, "-- calls into the game", "-- blocked")
    calls_new = section(new_text, "-- calls into the game", "-- blocked")
    same = calls_old == calls_new
    say.append(f"== {scenario}")
    errors = section(new_text, "-- errors", "-- ")
    if errors and errors[0].strip() != "none":
        say.append("  bench errors on the new code: " + "; ".join(e.strip() for e in errors[:5]))
    if same:
        say.append("  calls into the game: the same")
    else:
        say.append("  calls into the game: DIFFERENT (a change of behaviour)")
        old_set, new_set = set(calls_old), set(calls_new)
        for line in sorted(old_set - new_set):
            say.append("    before: " + line.strip())
        for line in sorted(new_set - old_set):
            say.append("    after:  " + line.strip())
    b, a = jobs(old_text), jobs(new_text)
    ups, downs = [], []
    for name in sorted(set(b) | set(a)):
        vb, va = b.get(name), a.get(name)
        if vb is None or va is None:
            v = va or vb
            if v[2] + v[3] + v[4] > 1 or v[1] > 0:
                say.append(f"  {'new' if vb is None else 'gone'}: {name} ({v[2]:.0f} reads/s, {v[3]:.0f} fread/s, "
                           f"{v[4]:.1f} KB/s, {v[1]:.1f} changes/s)")
            continue
        notes = []
        if moved(vb[1], va[1], 0.02, 0.05):
            notes.append(f"changes {vb[1]:.1f} -> {va[1]:.1f}/s")
        if moved(vb[2], va[2], 0.10, 20):
            notes.append(f"reads {vb[2]:.0f} -> {va[2]:.0f}/s")
        if moved(vb[3], va[3], 0.10, 20):
            notes.append(f"frame reads {vb[3]:.0f} -> {va[3]:.0f}/s")
        if moved(vb[4], va[4], 0.10, 1.0):
            notes.append(f"garbage {vb[4]:.1f} -> {va[4]:.1f} KB/s")
        if notes:
            weight = (va[2] + va[3] + va[4] * 10) - (vb[2] + vb[3] + vb[4] * 10)
            (ups if weight > 0 else downs).append(f"    {name}: " + ", ".join(notes))
    if downs:
        say.append("  cheaper:")
        say.extend(downs)
    if ups:
        say.append("  dearer (cost moved here, or new work):")
        say.extend(ups)
    say.extend(game_work_lines(old_text, new_text))
    totals = [sum(v[i] for k, v in d.items() if " > " not in k) for d in (b, a) for i in (1, 2, 3, 4)]
    g = lambda text: (re.search(r"garbage: ([\d.]+) KB a second", text) or [None, "?"])[1]
    say.append(f"  totals: changes {totals[0]:.1f} -> {totals[4]:.1f}/s, reads {totals[1]:.0f} -> {totals[5]:.0f}/s, "
               f"frame reads {totals[2]:.0f} -> {totals[6]:.0f}/s, garbage {g(old_text)} -> {g(new_text)} KB/s")
    return same, say


def main():
    parser = argparse.ArgumentParser(description="The replay bench on the code at a ref and now, side by side.")
    parser.add_argument("scenarios", nargs="*", default=DEFAULT_SCENARIOS)
    parser.add_argument("--ref", default="HEAD")
    parser.add_argument("--files", nargs="*", help="put back as at --ref (default: every Lua file changed since it)")
    parser.add_argument("--profile", default=None,
                        help="a profile to play with (default: your saved settings as they are; none found, Shoulder Cam)")
    parser.add_argument("--fresh", action="store_true", help="a fresh install, not your saved settings")
    parser.add_argument("--profiled", action="store_true", help="Cinematic's own profiling on, as a CPU recording")
    parser.add_argument("--settle", type=float, default=60,
                        help="seconds after the login a recording without its own sinceLogin starts (default 60)")
    parser.add_argument("--keep", help="build the old copy here and keep it (default: a temporary folder)")
    parser.add_argument("--dump", default=None,
                        help="keep each side's whole bench report here (<scenario>.before.txt, .after.txt): every "
                             "job's runs a second and ms, for what the summary leaves out")
    parser.add_argument("--toc", default=None,
                        help="the file list the bench loads (default Cinematic.toc; CinematicDev.toc for the dev "
                             "copy's features, Range Vision among them)")
    args = parser.parse_args()
    files = args.files if args.files is not None else changed_files(args.ref)
    if not files:
        print(f"nothing changed since {args.ref} outside Tools/: both runs would be the same code")
        return 0
    saved = None if args.fresh else saved_settings()
    if args.toc:
        os.environ["CINE_BENCH_TOC"] = args.toc  # (Tools/sim/run.lua reads it; both copies played with it)
    profile = args.profile or (None if saved else "Shoulder Cam")
    print(f"before: {args.ref} for {', '.join(files)}; after: the files as they are now")
    print(f"settings: {'your saved ones (' + saved + ')' if saved else 'a fresh install'}"
          f"{', profile ' + profile if profile else ''}; Cinematic's profiling {'on' if args.profiled else 'off'}")
    tree = args.keep or tempfile.mkdtemp(prefix="cine-before-")
    try:
        if args.keep and os.path.isdir(tree):
            shutil.rmtree(tree)
        os.makedirs(tree, exist_ok=True)
        make_old_tree(args.ref, files, tree)
        plain = not args.profiled
        jobs_ = []
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            for scenario in args.scenarios:
                jobs_.append((scenario, pool.submit(play, tree, scenario, profile, plain, saved, args.settle),
                              pool.submit(play, ROOT, scenario, profile, plain, saved, args.settle)))
            all_same = True
            # (Before and after play one recording: one plate setup by
            # construction. Scenarios are reported each on its own, never
            # summed, but say each one's setup, loudly when they differ.)
            setups = {scenario: plate_setup(scenario) or "not saved" for scenario in args.scenarios}
            if len(set(setups.values())) > 1:
                print("PLATE SETUPS DIFFER between these scenarios (%s): read each on its own, never together"
                      % ", ".join("%s %s" % kv for kv in setups.items()))
            for scenario, old, new in jobs_:
                print("plate setup of %s: %s" % (scenario, setups[scenario]))
                if args.dump:
                    os.makedirs(args.dump, exist_ok=True)
                    for side, text in (("before", old.result()), ("after", new.result())):
                        with open(os.path.join(args.dump, f"{scenario}.{side}.txt"), "w", encoding="utf-8") as out:
                            out.write(text)
                same, lines = compare(scenario, old.result(), new.result())
                all_same = all_same and same
                print("\n".join(lines))
    finally:
        if not args.keep:
            shutil.rmtree(tree, ignore_errors=True)
    return 0 if all_same else 1


if __name__ == "__main__":
    sys.exit(main())
