"""Every check that runs outside the game, before a release, in one go. From
the repo root:

    python -I Tools/prerelease.py            all of it (about 15 minutes; the first run after a new tag longer)
    python -I Tools/prerelease.py --fast     only the quick gate (about 100 s: luacheck, compile, TOCs, offline check,
                                             game settings, bug list, expectations changed)
    python -I Tools/prerelease.py --after-fast   all of it except the --fast set (a release's main run, after a
                                             --fast that passed on the same, unchanged tree)
    python -I Tools/prerelease.py --since <ref>   the re-run after fixes and translations: only notes, docs and
                                             locale files changed since <ref>: --fast; else every non-Lua check and
                                             of the Lua ones only those Tools/reach.py says the change can reach
                                             (its map; all of it with no map or a change it can't narrow)
    python -I Tools/prerelease.py ... --no-cleanup   with any of the above: the checks a release waits for (not the
                                             developer's baselines, speed benches or tools' selftests)
    python -I Tools/prerelease.py --cleanup  only those left out, after the tag (the cleanup skill)
    python -I Tools/prerelease.py --endings <test.lua ...>   the offline tests whose pass couldn't be told from their
                                             last line (the commit hook's question; under a second)
    python -I Tools/prerelease.py --game     only the in-game runs' results
    python -I Tools/prerelease.py --nogame   the in-game runs not read at all
    python -I Tools/prerelease.py --needgame each client needs a full in-game run of this code

Runs side by side, as many cores' worth at a time as the PC has, longest
first by each check's time last run (Tools/.cache/prerelease-times.json); the
last release's own runs are kept between runs (Tools/runcache.py). Each a
PASS or FAIL line with its own time, then one line for all of it:
- luacheck (baseline 0 warnings) and the Lua 5.1 compile of every .lua (the
  200-local cap and syntax, which luacheck misses);
- check-toc.py (dev TOC = release TOC + dev files, packaging);
- game-versions.py: every live game version, and the next ones expected, are in
  the TOCs (else the game calls the addon out of date and doesn't load it);
- local-room.py: files near Lua's 200-local cap (named, never a FAIL);
- the full offline check (Tools/offline/check.lua: the profile modules, the
  built-in profiles' settings, setting ids);
- the settings sweep on the stand-in game, both clients
  (Tools/offline/sweep.lua: new FAIL lines against its baseline);
- the once-only settings updates on your own saved settings (each client's
  Cinematic.lua and CinematicDev.lua, a copy: nothing is written there),
  every update run from scratch: none may error, and a second run may change
  nothing (an update its done-flag doesn't guard takes a setting at every
  login, as the Cities columns did before 0fd4d31);
- the upgrade check (Tools/upgrade-check.py): the last release's code and
  this one's on the same players' saved settings; what changes for existing
  players is listed (never a FAIL: the review judges it), only a version
  that doesn't load or an update that errors fails;
- the offline tests of fixed bugs (OFFLINE_TESTS: no FAIL line), and every
  other offline test found in Tools/offline (found_tests: one printing PASS /
  FAIL / ok lines that isn't an audit matrix), so none is left out;
- a setting changed while playing against a fresh login on the same settings
  (Tools/offline/switchreload.py: the short share; --full by hand);
- the game settings check (Tools/cvarcheck.py): every CVar and every write of
  one in the shipped code is in Tools/cvars-owned.txt with how the player's
  own value gets back; a new one fails until it is;
- the player impact scan (Tools/release-audit.py impact): player text,
  pages, /cine words, key bindings, CVars, TOC files, hooks and busy-event
  handlers added or gone since the last tag (listed, never a FAIL: the
  review raises each with the user), and the script's own selftest;
- other addons as installed against Support/ (Tools/addon-check.py: a name
  our support uses gone fails; what changed since its baseline is listed);
- the addon kit (Tools/addon-kit): every game frame our code touches against
  touchpoints.txt (a new one, a new file on one or a setting newly reaching
  one fails until --update), and the past addon misses replayed (each test
  must fail on the code before its fix and pass now), and the rule walk
  (every row's show logic for every rule word and tick column, against its
  baseline per client), with each tool's selftest (the rule walk's: each
  mutant must FAIL);
- the Menu Lab (Tools/style-lab/build.py --menu, a job for each of MENU_STATES): every settings page and tab laid out in the
  stand-in window; a finding its baseline lacks fails (--update there if it is meant);
- the small boxes' edge lines in the newest in-game /cine debug pilledge run of each client, read off its
  screenshots (Tools/edgeshot.py --latest): none, or older than the code, is listed, never a FAIL; a line not
  drawn in a run of this code FAILs;
- the audit kit (Tools/audit.py): its selftest, the matrix of each fix card new since the last tag
  run against that tag (a changed cell no card declares fails), and every
  test, ledger or rule expectation changed since the tag (listed, with
  whether its commit carried the user's OK; never a FAIL).
Then the last /cine prerelease runs on each client, read from the dev
copy's saved settings (after a /reload): their summary and NEW FAIL lines.
A run counts when it's newer than the last change to the code it checks
(player code, or its own Dev/Prerelease.lua and Dev/Sweep.lua). The runs are
optional (none, or an older one, is listed, never a FAIL; a run of this
code with a NEW FAIL still FAILs); --needgame makes a full run of this code
on each client a must, as before 2026-11-30.

--after-fail: the run after a failed one. Every check that failed, plus every
one that what changed since that run can reach (--since's narrowing, against
the tree that run checked), so a fix that breaks something else shows at once.
With --list it names them and runs nothing. Each run records its tree and
failures in Tools/.cache/last-run.json.

A check whose process dies of a corrupted heap (exit 0xc0000374) runs once more, and its line says so.

Exit 1 on any FAIL. Needs lupa (pip install lupa) and luacheck in ~/bin.
The game's folder: CINE_WOW, else C:/Program Files (x86)/World of Warcraft.
"""
import ast
import glob
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WOW = os.environ.get("CINE_WOW", r"C:\Program Files (x86)\World of Warcraft")
CLIENTS = {"forever": "_forever_", "retail": "_retail_"}
PY = sys.executable
CORES = os.cpu_count() or 4
# (--jobs N: that many checks at once, not one per core: with other work on
# the PC, 16 at once and a check gone wild froze it, the user 2026-12-03.)
if "--jobs" in sys.argv:
    CORES = max(1, int(sys.argv[sys.argv.index("--jobs") + 1]))
sys.path.insert(0, os.path.join(ROOT, "Tools"))
sys.path.insert(1, os.path.join(ROOT, "Tools", "offline"))  # (many.py: free memory)
HOME = os.path.expanduser("~")
# The fix cards' matrices (audit.py prerelease) run this many of their own tests at once; as one job it
# keeps this many cores, and starts first beside the others (2026-12-17: alone at the end it took 1035-1601 s
# of a 2208-2712 s run with half the PC idle).
FIXCARDS_CORES = max(2, min(8, CORES // 2))
# --fast: only these (about 100 s): what stops a broken load, a new game setting, an unlisted expectation.
FAST_PREFIXES = ("luacheck", "Lua 5.1 compile", "TOCs", "locals to spare", "offline check (profiles",
                 "game settings", "gamepad settings", "bug list", "expectations changed")
# --since <ref>: only files like these changed since it: the fast ones are all that can have gone wrong.
LIGHT_PREFIXES = ("Locales/", "docs/", "Tools/tests/", "Tools/checkups", "Tools/features/")
LIGHT_SUFFIXES = (".md",)  # (not .txt: the baselines, upgrade-declared.txt and cvars-owned.txt are checks' inputs)
# Run after the tag (cleanup_check), besides Tools/addon-kit/, Tools/sim/ and every selftest.
CLEANUP_SCRIPTS = {"Tools/style-lab/build.py", "Tools/uncovered.py", "Tools/addon-check.py", "Tools/edgeshot.py"} | {
    "Tools/offline/%s.lua" % name for name in (
        "simbench", "simcalibrate", "simcoverage", "simgarbage", "simprobe", "simrecorder", "simturn",
        "simturnchurn", "perftest", "pullframe", "walkreal", "pagecosttest", "panelpagematrix",
        "rangecopiescost")}
# Judged on the wall clock, so run with nothing beside them, last (perftest: about 5 s alone; 16 at a time its steps
# read 25 ms for 4-7 ms of work and it failed after v2.1.84).
ALONE_SCRIPTS = {"Tools/offline/perftest.lua"}


def light_only(paths):
    """True when every changed path is text that can't change what the game does: a locale file (its compile
    and luacheck are in the fast set; its keys by translations.py), notes, docs, ledgers. Nothing changed: True."""
    return all(p.replace("\\", "/").startswith(LIGHT_PREFIXES) or p.endswith(LIGHT_SUFFIXES) for p in paths)


def cleanup_check(argv):
    """True for a check that runs after the tag (the cleanup skill), not before it: the developer's baselines,
    the speed and garbage benches and the tools' own selftests (the user, 2026-12-19: releases out quicker).
    Nothing here reads existing players' saved settings or whether the addon loads."""
    script = next((a for a in argv if a.startswith("Tools/") and a != "Tools/offline/run.py"), "")
    return ("--selftest" in argv or "selftest" in argv or script in CLEANUP_SCRIPTS
            or script.startswith(("Tools/addon-kit/", "Tools/sim/")))


def release_part(jobs, argv):
    """--no-cleanup: the checks a release waits for. --cleanup: the others. Neither: every one."""
    if "--no-cleanup" in argv:
        return [j for j in jobs if not cleanup_check(j.cmd)]
    if "--cleanup" in argv:
        return [j for j in jobs if cleanup_check(j.cmd)]
    return jobs


def narrow(jobs, ref, paths):
    """The jobs a re-run since ref needs (Tools/reach.py rerun_plan; with no player code changed only the Lua
    checks that changed themselves, else what its map says): every one that isn't a Lua check (luacheck, the
    compile, the upgrade check, the kits, the updates on your saved settings...: all of it when code
    changed), and of the Lua checks only those the change can reach, those whose script or input changed and
    those with no map yet. The fix cards' matrices likewise (reach.py cards --since). Everything when the
    map can't say (no map, a changed file no check names)."""
    try:
        import reach
        items = reach.all_items(None, True)
        run, everything, why = reach.rerun_plan(ref, paths, items, lambda p: light_only([p]))
    except Exception as e:  # (a map that can't be read: never skip on a guess)
        print("prerelease: since %s: the reach map failed (%s: %s): running all of it" % (ref, type(e).__name__, e))
        return jobs
    lua = [j for j in jobs if j.key is not None]
    if everything:
        print("prerelease: since %s: running all of it: %s; %s" % (ref, why, everything))
        return jobs
    kept = [j for j in jobs if j.key is None or j.key in run]
    for j in kept:
        if j.name.startswith("fix cards' matrices"):
            j.cmd = [PY, "-I", "Tools/reach.py", "cards", "--since", ref]
    print("prerelease: since %s: %s: %d of %d Lua checks can reach what changed (%d skipped); every other check "
          "runs (why each: python -I Tools/reach.py since %s)" % (
              ref, why, sum(1 for j in kept if j.key is not None), len(lua), len(lua) - sum(
                  1 for j in kept if j.key is not None), ref))
    return kept


LAST_RUN = os.path.join(ROOT, "Tools", ".cache", "last-run.json")


def release_audit():
    spec = importlib.util.spec_from_file_location("release_audit", os.path.join(ROOT, "Tools", "release-audit.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def worktree_tree():
    """The working tree as a git tree id (release-audit.py's, the shared index untouched), None when git can't."""
    try:
        return release_audit().worktree_tree()
    except (Exception, SystemExit):
        return None


def read_last_run(path=LAST_RUN):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def save_last_run(jobs, tree, whole, path=LAST_RUN):
    """What --after-fail starts from: the tree the run checked and what failed. A partial run (--fast, --since)
    keeps the older tree, so what changed before it is still looked at; a failure stays until its check runs."""
    old = read_last_run(path) or {}
    ran = {j.name for j in jobs}
    failed = sorted({j.name for j in jobs if not j.ok} | (set(old.get("failed", [])) - ran))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"tree": tree if whole else old.get("tree"), "failed": failed}, f, indent=0)


def after_fail(jobs, record, paths, narrower=None):
    """The jobs a run after a failed one needs: every check that failed, and every one that what changed since
    that run can reach, as one run, so a fix that breaks something else shows now and not after the next full
    run (the user, 2026-12-19). All of them with nothing to go on."""
    if not record or not record.get("tree") or paths is None:
        print("prerelease: after a failure: no record of a whole run to go from: running all of it")
        return jobs
    failed = set(record.get("failed", []))
    reached = []
    if paths and light_only(paths):
        reached = [j for j in jobs if j.name.startswith(FAST_PREFIXES)]
    elif paths:
        cards = {j: list(j.cmd) for j in jobs if j.name.startswith("fix cards' matrices")}
        reached = (narrower or narrow)(list(jobs), record["tree"], paths)
        for job, cmd in cards.items():
            if job.name in failed:
                job.cmd = cmd  # (a failed matrix runs again whether or not the change reaches it)
    kept = [j for j in jobs if j.name in failed or j in reached]
    print("prerelease: after a failure: %d that failed, %d files changed since that run, %d checks to run of %d"
          % (len(failed), len(paths), len(kept), len(jobs)))
    for name in sorted(failed - {j.name for j in jobs}):
        print("prerelease: failed last time and is no longer a check: %s" % name)
    return kept


def changed_since(ref):
    """Paths changed since ref: commits, the working tree and untracked files. None when git can't say."""
    try:
        def git(*a):
            return subprocess.run(["git"] + list(a), cwd=ROOT, capture_output=True, text=True, check=True,
                                  stdin=subprocess.DEVNULL).stdout.split("\n")
        if git("cat-file", "-t", ref)[0] == "tree":  # (a run's record: untracked files are in it)
            now = worktree_tree()
            return None if now is None else sorted(p for p in git("diff", "--name-only", ref, now) if p.strip())
        return sorted({p for p in git("diff", "--name-only", ref) + git("ls-files", "-o", "--exclude-standard")
                       if p.strip()})
    except (OSError, subprocess.CalledProcessError):
        return None
# Offline tests of one fixed bug each, PASS/FAIL per check (any FAIL line fails it).
OFFLINE_TESTS = [
    ("Range Vision: icons go with their target and row, forever", "Tools/offline/rangelefticonsmatrix.lua", "forever"),
    ("Range Vision: icons go with their target and row, retail", "Tools/offline/rangelefticonsmatrix.lua", "retail"),
    ("Range Vision: the beacon follows the Layout tab, same target", "Tools/offline/rangelayoutreal.lua", "forever"),
    ("Range Vision: icons and distance in their place, forever",
     "Tools/offline/rangeyouiconsmatrix.lua", "forever"),
    ("Range Vision: icons and distance in their place, retail",
     "Tools/offline/rangeyouiconsmatrix.lua", "retail"),
    ("Range Vision: the beacon and arrows clear the nameplate's icons, forever",
     "Tools/offline/rangeplatelooksmatrix.lua", "forever"),
    ("Range Vision: the beacon and arrows clear the nameplate's icons, retail",
     "Tools/offline/rangeplatelooksmatrix.lua", "retail"),
    ("Range Vision: looks play when they should, in their own color, forever",
     "Tools/offline/rangeplaytimematrix.lua", "forever"),
    ("Range Vision: looks play when they should, in their own color, retail",
     "Tools/offline/rangeplaytimematrix.lua", "retail"),
    ("Hover groups follow a layout picked in Edit Mode, yours left alone", "Tools/offline/layoutgroupsmatrix.lua"),
    ("Gamepad UI: every game setting Cinematic holds, in and out of fights, gives yours back",
     "Tools/offline/gamepadcvarsmatrix.lua"),
    ("Personal Resource Display off card: Turn on clicked in a fight, nothing blocked", "Tools/offline/offcardfight.lua"),
    ("Reset page: Range Vision's looks, ranges and whens go back, forever",
     "Tools/offline/rangeresetmatrix.lua", "forever"),
    ("Reset page: every page resets its own Show in ticks, never another's, forever",
     "Tools/offline/showlistresetmatrix.lua", "forever"),
    ("Reset page: Range Vision's looks, ranges and whens go back, retail",
     "Tools/offline/rangeresetmatrix.lua", "retail"),
    ("Reset page: every page resets its own Show in ticks, never another's, retail",
     "Tools/offline/showlistresetmatrix.lua", "retail"),
    ("cards: the in-game step for a card taking only its own line passes on the stand-in",
     "Tools/offline/cardlinestep.lua"),
    ("cards: a card takes only its own line off the game's, never shown twice, forever",
     "Tools/offline/cardlineclearmatrix.lua", "forever"),
    ("cards: a fight's quest counts among red errors, secret and repeated lines, forever",
     "Tools/offline/cardlinetake.lua", "forever"),
    ("cards: a card takes only its own line off the game's, never shown twice, retail",
     "Tools/offline/cardlineclearmatrix.lua", "retail"),
    ("cards: a fight's quest counts among red errors, secret and repeated lines, retail",
     "Tools/offline/cardlinetake.lua", "retail"),
    ("left list: a line with lines under it opens on every click", "Tools/offline/listclick.lua"),
    ("Roll Vision: a Popup location from before its new default kept, every way settings come back, forever",
     "Tools/offline/rollplacedefaultmatrix.lua", "forever"),
    ("Roll Vision: a Popup location from before its new default kept, every way settings come back, retail",
     "Tools/offline/rollplacedefaultmatrix.lua", "retail"),
    ("loot rolls drag and stay where dropped with Drag windows on or Roll Vision on, else not, forever",
     "Tools/offline/rolldragmatrix.lua", "forever"),
    ("loot rolls drag and stay where dropped with Drag windows on or Roll Vision on, else not, retail",
     "Tools/offline/rolldragmatrix.lua", "retail"),
    ("Roll Vision's Dock button goes back to the place before Detach, not shown in the demo, forever",
     "Tools/offline/rolldockmatrix.lua", "forever"),
    ("Roll Vision's Dock button goes back to the place before Detach, not shown in the demo, retail",
     "Tools/offline/rolldockmatrix.lua", "retail"),
    ("raid frames: the target outline and ready check mark go with their hidden frame, forever",
     "Tools/offline/raidoutlinematrix.lua", "forever"),
    ("raid frames: the target outline and ready check mark go with their hidden frame, retail",
     "Tools/offline/raidoutlinematrix.lua", "retail"),
    ("page layout rules: past its box, controls on controls, empty box, grid column off its heading, forever",
     "Tools/offline/layoutrules.lua", "forever"),
    ("page layout rules: past its box, controls on controls, empty box, grid column off its heading, retail",
     "Tools/offline/layoutrules.lua", "retail"),
    ("Cursor Hide's driver runs only with work (Replace, or CineMode and its row), forever",
     "Tools/offline/cursorhidedrivermatrix.lua", "forever"),
    ("Cursor Hide's driver runs only with work (Replace, or CineMode and its row), retail",
     "Tools/offline/cursorhidedrivermatrix.lua", "retail"),
    ("login: no Calm Timer from its PLAYER_ALIVE or first health update, forever",
     "Tools/offline/loginresurrect.lua", "forever"),
    ("login: no Calm Timer from its PLAYER_ALIVE or first health update, retail",
     "Tools/offline/loginresurrect.lua", "retail"),
    ("cameras: \"You come back to life\" only after a death seen, not at a login, forever",
     "Tools/offline/alivemomentmatrix.lua", "forever"),
    ("cameras: \"You come back to life\" only after a death seen, not at a login, retail",
     "Tools/offline/alivemomentmatrix.lua", "retail"),
    ("settings pages made on first open: no errors while waiting, forever", "Tools/offline/lazyaudit.lua", "forever"),
    ("settings pages made on first open: no errors while waiting, retail", "Tools/offline/lazyaudit.lua", "retail"),
    ("every settings page made one at a time: none errors or runs away with memory, forever",
     "Tools/offline/lazymemory.lua", "forever"),
    ("every settings page made one at a time: none errors or runs away with memory, retail",
     "Tools/offline/lazymemory.lua", "retail"),
    ("search makes waiting pages over frames; hub switch makes only its pages", "Tools/offline/lazysearch.lua"),
    ("Damage Vision's welcome demo plays with the game's damage meter missing, off or on, forever",
     "Tools/offline/damagedemonometer.lua", "forever"),
    ("Damage Vision's welcome demo plays with the game's damage meter missing, off or on, retail",
     "Tools/offline/damagedemonometer.lua", "retail"),
    ("Leatrix Plus: its header on hover stays hidden after CineMode", "Tools/offline/leatrixheader.lua"),
    ("Leatrix Plus: the hidden map's mask stays blank beside its square one", "Tools/offline/leatrixmask.lua"),
    ("/cine debug leatrix passes on the stand-in", "Tools/offline/leatrixkit.lua"),
    ("/cine debug pagecost runs through the kit", "Tools/offline/pagecosttest.lua"),
    ("/cine debug memsize runs through the kit; the calibration store loads on demand",
     "Tools/offline/memsize.lua"),
    ("Turns off in: your own rule beside its switches, forever", "Tools/offline/exitrow.lua", "forever"),
    ("Turns off in: your own rule beside its switches, retail", "Tools/offline/exitrow.lua", "retail"),
    ("Exit CineMode: back at once and stays as its row ends", "Tools/offline/exitrowtick.lua"),
    ("nameplate previews: the game's own plate, dressed by the plates' code", "Tools/offline/gameplate.lua"),
    ("/cine debug platematch on the stand-in", "Tools/offline/platematch.lua"),
    ("plate layout: parts moved, kept, put back, hung, sized, balanced", "Tools/offline/platelayout.lua"),
    ("Smart rows within / past any yards: ids, rings, fights", "Tools/offline/platedistance.lua"),
    ("Enemies in yd: a look's cost, asleep on friendly plates, a slot event's read", "Tools/offline/nearlistcost.lua"),
    ("plate layout tab: builds, holds no keyboard till a part is pointed at", "Tools/offline/platelayoutpage.lua"),
    ("plate Quick tab: its switches On, Off, Custom, Undo, Reset, forever", "Tools/offline/platequick.lua", "forever"),
    ("plate Quick tab: its switches On, Off, Custom, Undo, Reset, retail", "Tools/offline/platequick.lua", "retail"),
    ("no addon's support runs with it not loaded; late loads followed, forever", "Tools/offline/noaddons.lua", "forever"),
    ("no addon's support runs with it not loaded; late loads followed, retail", "Tools/offline/noaddons.lua", "retail"),
    ("windows near the bottom clear of the action bars and on screen, forever",
     "Tools/offline/windowsclearbars.lua", "forever", "qol"),
    ("windows near the bottom clear of the action bars and on screen, Quality of life off, forever",
     "Tools/offline/windowsclearbars.lua", "forever", "noqol"),
    ("windows near the bottom clear of the action bars and on screen, retail",
     "Tools/offline/windowsclearbars.lua", "retail", "qol"),
    ("windows near the bottom clear of the action bars and on screen, Quality of life off, retail",
     "Tools/offline/windowsclearbars.lua", "retail", "noqol"),
    ("party flicker (DaylightUI range fade)", "Tools/offline/partyflicker.lua"),
    ("map pin: its own Reveal box, Shortest Path's journey pin left out", "Tools/offline/mappin.lua"),
    ("card wait (Rested card behind DaylightUI's zone title)", "Tools/offline/cardwait.lua"),
    ("Discovered card hides DaylightUI's Discovered line", "Tools/offline/discoveredline.lua"),
    ("Fights: secret anchor counts and refusing frames (issue #7)", "Tools/offline/fightpoints.lua"),
    ("loops off with their page off; page building waits for /cine debug loops", "Tools/offline/loopsoff.lua"),
    ("Heal Vision: its own Show in for unit frames and for nameplates", "Tools/offline/healtworules.lua"),
    ("tooltip Location row (zone apart from class)", "Tools/offline/tooltiplocation.lua"),
    ("tooltip No wait for quest mobs with a secret unit (fights)", "Tools/offline/tooltipnowait.lua"),
    ("tooltip cut: same lines, a fraction of the garbage (quest titles kept)", "Tools/offline/tooltipcutgarbage.lua"),
    ("tooltip cut matrix: lines cut by tooltip and part", "Tools/offline/tooltipcutmatrix.lua"),
    ("tooltipcut test's rows: a 4/15 objective whole, blanks counted", "Tools/offline/tooltipcutrows.lua"),
    ("You level up card: Cheer, Congratulate, Commend", "Tools/offline/youlevelemotes.lua"),
    ("Emote Vision guild card: on the guild list too (Forever's Horde Lilith), forever", "Tools/offline/emoteguild.lua", "forever"),
    ("Emote Vision guild card: on the guild list too, retail", "Tools/offline/emoteguild.lua", "retail"),
    ("Emote Vision: one Show in row over every moment, a row for each (boss kill's too), not bg for new installs, forever", "Tools/offline/emoteallrow.lua", "forever"),
    ("Emote Vision: one Show in row over every moment, retail", "Tools/offline/emoteallrow.lua", "retail"),
    ("Players by their whole name (Forever surnames): name key, duels, forever", "Tools/offline/forevernames.lua", "forever"),
    ("Players by their whole name: name key, duels, retail", "Tools/offline/forevernames.lua", "retail"),
    ("Auto-Hide UI: Mouseover groups on, and back on for players on it", "Tools/offline/autohidemouseover.lua"),
    ("Cooldown Manager grid: place groups and cells", "Tools/offline/cooldowngrid.lua"),
    ("cast bar other kind's look, forever", "Tools/offline/castlook.lua", "forever"),
    ("cast bar other kind's look, retail", "Tools/offline/castlook.lua", "retail"),
    ("preview match unit frames run, forever", "Tools/offline/unitmatch.lua", "forever"),
    ("preview match unit frames run, retail", "Tools/offline/unitmatch.lua", "retail"),
    ("Themes page has its own rotating preview, forever", "Tools/offline/themespreview.lua", "forever"),
    ("Themes page has its own rotating preview, retail", "Tools/offline/themespreview.lua", "retail"),
    ("Cast Bars pages show the unit frame over their cast bars, forever", "Tools/offline/castframe.lua", "forever"),
    ("Cast Bars pages show the unit frame over their cast bars, retail", "Tools/offline/castframe.lua", "retail"),
    ("Mac notch covers, forever", "Tools/offline/notchgap.lua", "forever"),
    ("Mac notch covers, retail", "Tools/offline/notchgap.lua", "retail"),
    ("Cards clear each MacBook's notch, forever", "Tools/offline/macnotch.lua", "forever"),
    ("Cards clear each MacBook's notch, retail", "Tools/offline/macnotch.lua", "retail"),
    ("The notchfit step's sum on its real run", "Tools/offline/notchfitwant.lua"),
    ("Far Service NPCs names fade behind walls, forever", "Tools/offline/servicefardim.lua", "forever"),
    ("Far Service NPCs names fade behind walls, retail", "Tools/offline/servicefardim.lua", "retail"),
    ("XP text font per character at login", "Tools/offline/xpfont.lua"),
    ("music volume never kept near 0", "Tools/offline/musicvolume.lua"),
    ("Shoulder Cam off in a fight: soft target given back after", "Tools/offline/shoulderfightoff.lua"),
    ("tabs off before their page is opened; Graphics+ tabs, forever", "Tools/offline/lazytabs.lua", "forever"),
    ("tabs off before their page is opened; Graphics+ tabs, retail", "Tools/offline/lazytabs.lua", "retail"),
    ("camera script played over another finishes it first", "Tools/offline/scriptreplace.lua"),
    ("a camera script's Stop puts the zoom back unless you scrolled", "Tools/offline/scriptstopzoom.lua"),
    ("minimap let go in a fight while parked full size", "Tools/offline/minimapfightpark.lua"),
    ("unit frame parts let go with their frame; a failed loop back with its feature", "Tools/offline/heldpartsletgo.lua"),
    ("PRD power fill: the game's newest put back after a form change, forever", "Tools/offline/prdformfill.lua", "forever"),
    ("PRD power fill: the game's newest put back after a form change, retail", "Tools/offline/prdformfill.lua", "retail"),
    ("audit: Chat tabs gate their rows; left-out errors; hover watch; slider with no value, forever", "Tools/offline/auditsettings.lua", "forever"),
    ("audit: Chat tabs gate their rows; left-out errors; hover watch; slider with no value, retail", "Tools/offline/auditsettings.lua", "retail"),
    ("addon support gated: Questie not in or switched off, DaylightUI keeper chained, bubble hooks", "Tools/offline/questiegate.lua"),
    ("plate fill's color back after a full-color theme, forever", "Tools/offline/platefullwhite.lua", "forever"),
    ("plate fill's color back after a full-color theme, retail", "Tools/offline/platefullwhite.lua", "retail"),
    ("By health: one curve, no garbage per health change", "Tools/offline/byhealthalloc.lua"),
    ("combat text past 120: font capped, words scaled, forever", "Tools/offline/combattextsize.lua", "forever"),
    ("combat text past 120: font capped, words scaled, retail", "Tools/offline/combattextsize.lua", "retail"),
    ("plates' guild line: no garbage per frame of a fade", "Tools/offline/guildlinealloc.lua"),
    ("every texture wrap mode is one the game knows", "Tools/offline/wrapmode.lua"),
    ("the Reload box drops a layout reason no longer true", "Tools/offline/reloadreason.lua"),
    ("a shared profile's lists of the wrong shape refused; Follow HUD undo safe", "Tools/offline/shareshape.lua"),
    ("cameras, fights and fades: safety stop, zoom max holds, raid auras, detached parts, boss end, corpse check, forever", "Tools/offline/fightsfades.lua", "forever"),
    ("cameras, fights and fades: safety stop, zoom max holds, detached parts, boss end, corpse check, retail", "Tools/offline/fightsfades.lua", "retail"),
    ("chat background partway doesn't keep the frame pass busy", "Tools/offline/chatbgsettle.lua"),
    ("game's zone text shows when no Zone card replaces it, forever", "Tools/offline/zonecardgame.lua", "forever"),
    ("game's zone text shows when no Zone card replaces it, retail", "Tools/offline/zonecardgame.lua", "retail"),
    ("a v2.1.23 share string or backup keeps its Cooldown Manager lines", "Tools/offline/cooldownoldshare.lua"),
    ("chat lines-only peeks only with the game's own chat", "Tools/offline/chatdefault.lua"),
    ("/cine debug chatdefault passes, game's chat and DaylightUI's", "Tools/offline/chatdefaultkit.lua"),
    ("combat text keeps the game's numbers as its rows say", "Tools/offline/combattextkeep.lua"),
    ("plate settings given back at logout: past a hold, the account's own value", "Tools/offline/givebackhold.lua"),
    ("combat text: a totem's hit matched to its cast", "Tools/offline/totemcast.lua"),
    ("totem test (/cine debug totemhit) steps and verdicts", "Tools/offline/totemhit.lua"),
    ("page snapshot (/cine debug pagestate) logs the preview and what hangs from it", "Tools/offline/pagestate.lua"),
    ("combat text page's Experimental notice, forever", "Tools/offline/combattextwarn.lua", "forever"),
    ("combat text page's Experimental notice, retail", "Tools/offline/combattextwarn.lua", "retail"),
    ("reloads through a secure /reload on Forever, forever", "Tools/offline/reload.lua", "forever"),
    ("reloads as before on retail, retail", "Tools/offline/reload.lua", "retail"),
    ("detached parts follow our fade (FlareUI's gryphons)", "Tools/offline/gryphons.lua"),
    ("loose parts survey (/cine debug loose) finds exactly the detached parts", "Tools/offline/loosesurvey.lua"),
    ("dead mob test (/cine debug deadmob) steps and verdicts", "Tools/offline/corpse.lua"),
    ("a logout forgets the last tab under each icon, forever", "Tools/offline/hublasttab.lua", "forever"),
    ("a logout forgets the last tab under each icon, retail", "Tools/offline/hublasttab.lua", "retail"),
    ("the Addons page: More, the frames you added, Find frames' tick, forever", "Tools/offline/addonspage.lua", "forever"),
    ("the Addons page: More, the frames you added, Find frames' tick, retail", "Tools/offline/addonspage.lua", "retail"),
    ("a settings page opened by name shows that page, the window open elsewhere or not, forever", "Tools/offline/pagebynamematrix.lua", "forever"),
    ("a settings page opened by name shows that page, the window open elsewhere or not, retail", "Tools/offline/pagebynamematrix.lua", "retail"),
    ("Skyriding Cam: each tab shows only its own slider names, retail", "Tools/offline/skyridetabsmatrix.lua", "retail"),
    ("the Follow HUD on for new players, everyone else keeps theirs, forever", "Tools/offline/followhudkeep.lua", "forever"),
    ("the Follow HUD on for new players, everyone else keeps theirs, retail", "Tools/offline/followhudkeep.lua", "retail"),
    ("every Style page links back to its settings (gear), and back again, forever", "Tools/offline/stylebacklinks.lua", "forever"),
    ("every Style page links back to its settings (gear), and back again, retail", "Tools/offline/stylebacklinks.lua", "retail"),
    ("Style left out: Visions General shows no palette", "Tools/offline/stylebacklinks.lua", "forever", "nostyle"),
    ("Allow offscreen nameplates: the old tick moved, Auto / Always / Never, forever", "Tools/offline/offscreenallow.lua", "forever"),
    ("Allow offscreen nameplates: the old tick moved, Auto / Always / Never, retail", "Tools/offline/offscreenallow.lua", "retail"),
    ("hover through a stand-in (Shoulder Cam's button over your player frame)", "Tools/offline/hoverstandin.lua"),
    ("an addon's frame that lets the mouse through is hovered by its area (B156), forever", "Tools/offline/addonrecthover.lua", "forever"),
    ("an addon's frame that lets the mouse through is hovered by its area (B156), retail", "Tools/offline/addonrecthover.lua", "retail"),
    ("Interface Recolor with Glass's HookScript on the chat tabs", "Tools/offline/glasshook.lua"),
    ("Questie's 40 quest item buttons fade with the Quest tracker row", "Tools/offline/questieitembuttons.lua"),
    ("addon test: steps that showed nothing skipped, frames never made can't pass", "Tools/offline/addontestsmarts.lua"),
    ("test kit (/cine debug kitcheck): steps, undo, stop, login put back", "Tools/offline/testkit.lua"),
    ("uncovered frames finder (/cine debug uncovered): the LB prompt on the party box listed, ours not", "Tools/offline/uncovered.lua"),
    ("Dot names: Name it / Reveal ticks, gather-only, unknown dots, learned names", "Tools/offline/dotnames.lua"),
    ("Nearby Dots: a quest of yours on the minimap isn't a node (no ore ping)", "Tools/offline/dotquest.lua"),
    ("old tests on the kit's logs (Dev/TestKitWrap.lua): context, run before kept, totals", "Tools/offline/testkitwrap.lua"),
    ("test queue (Dev/TestQueue.lua): offer, Run all, results apart, Stop queue, reload pickup, cut-off", "Tools/offline/testqueue.lua"),
    ("a part the Show-in rows let go comes back at the alpha it was given (theme's name strip)", "Tools/offline/parthold.lua"),
    ("the side-by-side test's probe finds every part on both target frames of you", "Tools/offline/selfpairprobe.lua"),
    ("the test box's timers: step, run, time left, took", "Tools/offline/testboxclock.lua"),
    ("a bar's numbers sized to fit their bar (the thin mana bar's)", "Tools/offline/bartextsize.lua"),
    ("mana words are whole numbers, never 338.00003051758 (secret mana after a cast)", "Tools/offline/wholemana.lua"),
    ("settings opened in a fight: the gamepad UI's blocked lines kept out of the dev box", "Tools/offline/quietblock.lua"),
    # (A profile each: 66 cells of a login or two, about 3 s a cell. All four in one took 12 to 15 minutes alone
    # and was stopped at 344 s, 4 times an older run's time. 2026-12-12.)
    ("Options > Nameplates through CineMode on and off, Balanced", "Tools/offline/panelpagematrix.lua", "profile=Balanced"),
    ("Options > Nameplates through CineMode on and off, Cinema", "Tools/offline/panelpagematrix.lua", "profile=Cinema"),
    ("Options > Nameplates through CineMode on and off, Shoulder Cam", "Tools/offline/panelpagematrix.lua",
     "profile=Shoulder_Cam"),
    ("Options > Nameplates through CineMode on and off, Auto-Hide UI", "Tools/offline/panelpagematrix.lua",
     "profile=Auto-Hide_UI"),
]


PASS_PRINT = re.compile(r'"\s*(PASS[ "%]|FAIL |ok  )|ALL PASS|all ok')
VERDICT_HELPERS = ("restclock.lua", "rangevisionenv.lua", "checkkit.lua")
CLIENT_ARG = re.compile(r'client\w*\s*=\s*[^\n]*arg\s+and\s+arg\[1\]')
# Offline files that print PASS/FAIL lines but aren't tests to run on their
# own: run above with their own arguments (the sweep per client, the check,
# the updates on your saved settings). A helper that matches goes here too.
NOT_RUN = {"sweep.lua", "check.lua", "migrate-test.lua", "matrix.lua",
           # (A stand-in; and a survey of 2026-12-16 whose rule the user turned back on 2026-12-18, f5594989.)
           "gamepadmode.lua", "tabswitchdupes.lua",
           # (Stand-ins dofile'd by tests: the rest-sleep matrices' clock, Range Vision's game.)
           "restclock.lua", "rangevisionenv.lua",
           # (The checks' shared helpers; checkkitcheck.lua is their test.)
           "checkkit.lua",
           # (Run through switchreload.py: a long run in one process dies at random.)
           "switchreload.lua"}


def found_tests():
    """Every other offline test (prints PASS / FAIL / ok lines, itself or through a helper in VERDICT_HELPERS,
    or an audit matrix no fix card names: a card's runs through Tools/audit.py prerelease), so a new test
    runs before a release without being listed by hand. Before 2026-11-23 only the hand list ran: 71 tests
    never did, 3 of them failing (prerelease audit); until 2026-12-19 a verdict printed by a helper or
    another way, and a matrix with no card, were still missed: 25, 2 of them failing. One whose client comes
    from arg[1] runs on both. Its name: the file's first comment line."""
    import audit
    listed = {each[1] for each in OFFLINE_TESTS}
    carded = {test for card in audit.all_cards() for test, _ in card["tests"]}
    helpers = {}
    for name in VERDICT_HELPERS:
        with open(os.path.join(ROOT, "Tools", "offline", name), encoding="utf-8", errors="replace") as f:
            helpers[name] = f.read()
    found = []
    for path in sorted(glob.glob(os.path.join(ROOT, "Tools", "offline", "*.lua"))):
        script = "Tools/offline/" + os.path.basename(path)
        if script in listed or os.path.basename(path) in NOT_RUN:
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
        if "Matrix.Run" in text:
            if script in carded:
                continue
        elif not PASS_PRINT.search(text + "".join(t for name, t in helpers.items() if name in text)):
            continue
        head = next((l[3:].strip() for l in text.splitlines() if l.startswith("-- ")), script)
        head = re.sub(r"\s*[(,]\s*(dev tool, )?(offline|Lua 5\.1)\b.*$", "", head).rstrip(" :,(") or script
        name = "%s (%s)" % (head, os.path.basename(path))
        if CLIENT_ARG.search(text):
            found += [("%s, %s" % (name, client), script, client) for client in CLIENTS]
        else:
            found.append((name, script))
    return found


def check_key(argv):
    """A Lua check's key in Tools/reach.py's map: its script and arguments (run.py's own name left off)."""
    return " ".join(argv[1:] if argv[:1] == ["Tools/offline/run.py"] else argv)


def lua_checks():
    """[(name, argv after python -I, judge, cores, limit)] every check of this run that runs Lua, so
    Tools/reach.py can map what each calls and --since can run only the ones a change reaches: the offline check,
    the sweeps, the setting-change runs (switchreload.py, a driver of many Lua runs), the stand-in game's cost
    gate, every listed and found test. Not in it, so never narrowed: the updates on your own saved settings
    (their input is outside the repo), luacheck, the compile, the TOCs, the upgrade check, the audit kit, the
    addon kits, the scanners and every tool's own selftest."""
    run = ["Tools/offline/run.py"]
    out = []
    for client, scene in (("forever", "calibrate-city-forever"), ("retail", "calibrate-city-retail")):
        out.append(("on but unchanged costs nothing, %s (Tools/sim/inert.py)" % client,
                    ["Tools/sim/inert.py", "--hub", "style,visions,atmosphere,cameras", "--scenario", scene,
                     "--client", client, "--case", "off", "--gate"], judge_test, 1, None))
    out.append(("offline check (profiles, ids)", run + ["Tools/offline/check.lua"], judge_check, 1, None))
    for client in CLIENTS:
        out.append(("offline sweep, %s" % client, run + ["Tools/offline/sweep.lua", client], judge_sweep, 1, None))
    for client in CLIENTS:
        out.append(("a setting changed while playing does what it does after a login, %s" % client,
                    ["Tools/offline/switchreload.py", client], judge_switch, 3, 1800))
    for name, script, *args in OFFLINE_TESTS + found_tests():
        out.append((name, run + [script] + args, judge_test, 1, None))
    return out


def menu_states():
    """build.py's MENU_STATES, read off its text (importing it needs its drawing libraries)."""
    with open(os.path.join(ROOT, "Tools", "style-lab", "build.py"), encoding="utf-8") as f:
        found = re.search(r"^MENU_STATES = (\[.*?\])", f.read(), re.S | re.M)
    return ast.literal_eval(found.group(1))


def lua_files():
    out = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard", "*.lua"],
                         cwd=ROOT, capture_output=True, text=True).stdout.split()
    return [f for f in out if not f.startswith((".claude/", "Release/")) and os.path.exists(os.path.join(ROOT, f))]


def saved_files(client, name):
    pattern = os.path.join(WOW, CLIENTS[client], "WTF", "Account", "*", "SavedVariables", name)
    return sorted(glob.glob(pattern))


def stop_tree(proc):
    """Stops a process and everything it started. On Windows proc.kill() stops only the one process: a check's
    own child (simcoverage.lua's io.popen of coverage.lua --stubs) kept running for 8 hours after its check
    was stopped at the time limit (2026-12-10). taskkill /T takes the whole tree."""
    if os.name == "nt":
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True, timeout=30)
    if proc.poll() is None:
        proc.kill()
    proc.wait()


def process_alive(pid):
    """Whether a process id is running (Windows: tasklist; os.kill(pid, 0) there would stop it)."""
    if os.name == "nt":
        out = subprocess.run(["tasklist", "/FI", "PID eq %d" % pid, "/NH", "/FO", "CSV"],
                             capture_output=True, text=True).stdout
        return '"%d"' % pid in out
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


# A Lua check's process now and then dies of a corrupted heap, inside lupa's Lua 5.1, whatever it checks
# (2026-12-19; the collector stops load.lua made were most of it, not all). That one way out runs once more.
HEAP_CRASH = 0xC0000374


class Job:
    """One check as a process: its name, command, how to read its output, and how many cores it keeps busy
    (a check that runs its own side by side, like the audit kit's matrices). last: started after every other
    one; limit: its own time limit in seconds (limit_for's otherwise). Started by run_jobs."""

    def __init__(self, name, cmd, judge=None, cores=1, last=False, limit=None, key=None):
        self.name, self.cmd, self.judge, self.cores = name, cmd, judge, cores
        self.last, self.limit = last, limit
        self.key = key  # (a Lua check's key in Tools/reach.py's map; None for any other)
        self.proc = None
        self.crashed = False  # (ended by HEAP_CRASH once, and was started again)

    def start(self, folder):
        self.folder = folder
        # (Output to a file, not a pipe: a pipe nobody reads yet fills up and
        # stops the check.)
        self.started = time.time()
        self.log = open(os.path.join(folder, "%d.txt" % id(self)), "w+", encoding="utf-8", errors="replace")
        self.proc = subprocess.Popen(self.cmd, cwd=ROOT, stdout=self.log, stderr=subprocess.STDOUT,
                                     stdin=subprocess.DEVNULL)

    def done(self, limit=None):
        if self.proc.poll() is None:
            if limit is None or time.time() - self.started < limit:
                return False
            # (A check that never ends held the whole run: profilerpages.lua
            # looping on a half-done change, 2026-11-30.)
            stop_tree(self.proc)
            self.seconds = time.time() - self.started
            self.log.seek(0)
            tail = self.log.read().strip().splitlines()[-4:]
            self.log.close()
            self.ok, self.output = False, "\n".join(tail)
            self.detail = "stopped after %.0f s: never finished (stuck?)" % self.seconds
            if self.crashed:
                self.detail += " (crashed once, %s: run again)" % hex(HEAP_CRASH)
            return True
        self.seconds = time.time() - self.started
        self.log.seek(0)
        output = self.log.read()
        self.log.close()
        if not self.crashed and self.proc.returncode & 0xffffffff == HEAP_CRASH:
            self.crashed = True
            self.start(self.folder)
            return False
        ok = self.proc.returncode == 0
        detail = ""
        if self.judge:
            ok, detail = self.judge(ok, output)
        # (A process that crashed says nothing itself: a heap corruption read as a check stopping early.)
        if not ok and self.proc.returncode not in (0, 1):
            detail = "exit code %s: %s" % (hex(self.proc.returncode & 0xffffffff), detail)
        if self.crashed:
            detail += " (crashed once, %s: run again)" % hex(HEAP_CRASH)
        self.ok, self.output, self.detail = ok, output, detail
        return True


TIMES = os.path.join(ROOT, "Tools", ".cache", "prerelease-times.json")


def read_times():
    try:
        with open(TIMES, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


FAILURES = os.path.join(ROOT, "Tools", ".cache", "check-failures.tsv")


def record_failures(jobs, path=FAILURES):
    """A line per failed check (date, commit, name), kept: which checks ever catch something was written
    nowhere, so an audit of the checks had nothing to go on (2026-12-19)."""
    failed = [j.name for j in jobs if not j.ok]
    if not failed:
        return
    head = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True,
                          text=True).stdout.strip()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "a", encoding="utf-8") as f:
        for name in failed:
            f.write("%s\t%s\t%s\n" % (time.strftime("%Y-%m-%d %H:%M"), head, name))


def note_times(times, jobs):
    """Each check's time for the next run's order and limits. A stopped check keeps its old one. A failed one
    only ever raises it: one that crashed after 28 s set its own limit to the 3-minute least, and every later
    run stopped it there (2026-12-19)."""
    for job in jobs:
        if job.detail.startswith("stopped after"):
            continue
        seconds = round(job.seconds, 1)
        if job.ok or seconds > times.get(job.name, float("inf")):
            times[job.name] = seconds


def order(jobs, times):
    """Longest first, by each check's time last run (one never timed first of all: it could be long). With
    the longest started last, the run waits on it alone at the end (before 2026-11-30 all ~300 started at
    once on 16 cores: 630 s, against ~170 s of work a core). The ones marked last after all of them."""
    return sorted(jobs, key=lambda j: (j.last, -times.get(j.name, float("inf"))))


def limit_for(job, times):
    """A check's time limit: 4 times its last run, never under 3 minutes or over 20; 15 minutes never timed.
    One with a limit of its own: that."""
    if job.limit:
        return job.limit
    last = times.get(job.name)
    return 900 if last is None else min(1200, max(180, 4 * last))


KEEP_FREE = 4 * 2 ** 30  # (many.py's: a new check waits while the PC has under 4 GB free)


def memory_ok(running, free):
    """May one more job start? Always when none runs; else only with KEEP_FREE bytes free (None: can't tell).
    The fix cards' matrices now run beside the others, so this gate is shared by all of them (many.py's own
    counts only the runs of its own process)."""
    if not running:
        return True
    now = free()
    return now is None or now >= KEEP_FREE


def free_memory():
    try:
        import many
        return many.free_memory()
    except (ImportError, OSError, AttributeError):
        return None


# (A release waits ~11 min for the whole run to print anything, and its failures that need the user's OK, an
# upgrade line not declared or a changed expectation, were only asked after it, 2026-12-22. Each failure is
# now printed the moment its check ends, "NOW FAIL", with "[needs the user's OK]" for those three: the
# release watches for the line and asks while the rest runs. The end of the run prints them all again.)
ASK_JUDGES = ("judge_upgrade", "judge_since", "judge_audit")


def say_failed_now(job):
    if getattr(job, "ok", True):
        return
    ask = getattr(job.judge, "__name__", "") in ASK_JUDGES
    detail = (job.detail or last_line(job.output))[:300].replace("\n", " ")
    print("NOW FAIL%s  %s (%.0f s): %s" % (" [needs the user's OK]" if ask else "", job.name, job.seconds, detail))
    sys.stdout.flush()


def run_jobs(jobs, cores, folder, limits=None, free=None):
    """Start jobs in order, keeping at most `cores` cores busy (a job bigger than that runs alone) and the
    PC's free memory over KEEP_FREE; one past its limit (limits: {job: seconds}) is stopped and FAILs."""
    limits = limits or {}
    free = free or free_memory
    waiting, running = list(jobs), []
    while waiting or running:
        busy = sum(j.cores for j in running)
        while waiting and (not running or busy + waiting[0].cores <= cores) and memory_ok(running, free):
            job = waiting.pop(0)
            job.start(folder)
            running.append(job)
            busy += job.cores
        time.sleep(0.05)
        still = []
        for j in running:
            if j.done(limits.get(j)):
                say_failed_now(j)
            else:
                still.append(j)
        running = still


def last_line(output, starts=None):
    lines = [l for l in output.strip().splitlines() if l.strip()]
    if starts:
        lines = [l for l in lines if l.startswith(starts)] or lines
    return lines[-1].strip() if lines else ""


def judge_versions(ok, output):
    """Tools/game-versions.py: a missing version, live or expected, fails; a client that gave no answer is said, not failed (the
    release asks again right before its tag, and stops there)."""
    lines = [l.replace("game versions: ", "", 1) for l in output.splitlines()
             if " is missing from " in l or "NOT CHECKED" in l]
    total = last_line(output, "game versions:").replace("game versions: ", "", 1)
    return total.startswith("0 missing"), "; ".join([total] + lines)


def judge_luacheck(ok, output):
    total = last_line(output, "Total:")
    return ok and "0 warnings / 0 errors" in total, total


def judge_compile(ok, output):
    bad = [l for l in output.splitlines() if l.strip() and not l.rstrip().endswith(" ok")]
    return ok and not bad, ("%d files ok" % len(output.splitlines())) if not bad else "; ".join(bad[:5])


def judge_room(ok, output):
    # (Never a FAIL by itself: a file at the cap still loads. Each tight one is
    # named, so a session adding locals there sees it; a file that doesn't
    # compile fails here and in the compile above.)
    tight = [l.strip() for l in output.splitlines() if l[:3].strip().isdigit()]
    detail = last_line(output, "local room:")
    if tight:
        detail += "\n      " + "\n      ".join(tight)
    return ok, detail


def judge_check(ok, output):
    line = last_line(output, "profile modules:")
    return ok and "0 problems" in line, line


def judge_sweep(ok, output):
    lines = output.strip().splitlines()
    new = [l.strip() for l in lines if l.strip().startswith(("NEW ", "GONE "))]
    summary = last_line(output, "sweep ")
    detail = summary + ("".join("\n      " + l[:220] for l in new[:8]) if new else "")
    return ok, detail


def judge_test(ok, output):
    # (PASS lines or "ok" ones (servicefardim's), or none but an all-passed end
    # (enginerules' OK, shelforder's ALL PASS); any FAIL line or exit 1 fails.)
    lines = [l.strip() for l in output.splitlines()]
    # (A test's own FAIL line is "FAIL <name>" or a bare "FAIL"; "FAIL: ..." is
    # a dev test's verdict text the test echoes and checks on purpose, as
    # totemhit.lua does with "FAIL: 0 numbers drawn", 2026-11-23.)
    failed = [l for l in lines if l == "FAIL" or l.startswith(("FAIL ", "FAIL\t"))]
    passed = sum(1 for l in lines if l.startswith(("PASS ", "ok ")))
    if failed or not ok:
        return False, "; ".join(failed[:4]) or last_line(output)
    if passed:
        return True, "%d checks passed" % passed
    end = last_line(output)
    # ("x forever: 1673 checks, 0 fail": 10 tests that passed failed two releases for these words, 2026-12-27. A
    # count of nothing, "0 checks, 0 fail", still fails: the test checked nothing.)
    if re.search(r"(?i)^all pass\b|all passed|all pass$|all ok$|^\d+ checks, 0 failed$|^ok$|"
                 r"(?<![\d.,])[1-9]\d* \w+, 0 (fail|fails|failed|failures?)$", end):
        return True, end
    return False, "no PASS lines and no all-passed end: " + end


# What a test's source must hold for judge_test to know a pass: a PASS or ok line, an all-passed end, or a count
# with its failures ("%d checks, %d fail").
VERDICT_TEXT = re.compile(r"""["'\[]\s*(PASS[\s"'%:]|ok  ?)|all pass|all ok|["']ok["']|%d \w+, (%d|0) fail""", re.I)


def no_verdict(paths, root=ROOT):
    """The offline tests among paths whose source has no ending judge_test knows as a pass, so a run that passes
    would FAIL at the release (rangeplaterows.lua ended "49 passed", v2.1.79). The commit hook asks, for the
    tests it commits: --endings <files>."""
    helpers = {}  # (a helper's text, and its functions that print a verdict: one only counts when called)
    for name in VERDICT_HELPERS:
        full = os.path.join(root, "Tools", "offline", name)
        if os.path.isfile(full):
            with open(full, encoding="utf-8", errors="replace") as f:
                helpers[name] = f.read()
    printers = {name: [m.group(1) for part in re.split(r"\n(?=function )", t) if VERDICT_TEXT.search(part)
                       for m in [re.match(r"function \w+\.(\w+)", part)] if m] for name, t in helpers.items()}
    out = []
    for path in paths:
        path = path.replace("\\", "/")
        full = os.path.join(root, path)
        if not re.match(r"^Tools/offline/[^/]+\.lua$", path) or os.path.basename(path) in NOT_RUN \
                or not os.path.isfile(full):
            continue
        with open(full, encoding="utf-8", errors="replace") as f:
            text = f.read()
        whole = text + "".join(t for name, t in helpers.items() if name in text)
        called = any(re.search(r"\.%s\(" % fn, text) for name in helpers if name in text for fn in printers[name])
        if "Matrix.Run" not in text and PASS_PRINT.search(whole) and not VERDICT_TEXT.search(text) and not called:
            out.append(path)
    return out


def judge_switch(ok, output):
    # (Its NOTE lines too: known false alarms that no longer show, to take off its list.)
    ok, detail = judge_test(ok, output)
    return ok, detail + "".join("\n      " + l[:220] for l in output.splitlines() if l.startswith("NOTE "))


def judge_audit(ok, output):
    # (A changed cell no fix card declares, or a cell the test pins
    # differently: each FAIL line with the cells under it.)
    lines = output.splitlines()
    shown = [l.rstrip() for l in lines if l.startswith("FAIL")]
    detail = last_line(output, "audit matrices")
    return ok, detail + "".join("\n      " + l[:220] for l in shown[:12])


def judge_since(ok, output):
    # (Never a FAIL: the review shows each one, and whether its commit had the user's OK.)
    lines = output.splitlines()
    shown = [l.strip() for l in lines if l.startswith("  ")]
    detail = last_line(output, "expectations changed")
    return True, detail + "".join("\n      " + l[:220] for l in shown[:20])


def judge_impact(ok, output):
    # (Never a FAIL: each line is a flag the release review raises with the user. All shown.)
    lines = [l.strip() for l in output.splitlines() if l.startswith("  ")]
    return ok, last_line(output, "impact scan:") + "".join("\n      " + l[:220] for l in lines)


def judge_addons(ok, output):
    lines = output.splitlines()
    shown = [l.strip() for l in lines if l.startswith(("FAIL", "MISS", "NOTE", "      +", "      -"))]
    detail = last_line(output, "addon check:")
    return ok, detail + "".join("\n      " + l[:220] for l in shown[:16])


def judge_migrate(ok, output):
    # (Also a second run that changes anything: an update not guarded by its done-flag.)
    failed = [l for l in output.splitlines() if l.startswith("update failed")]
    if failed:
        return False, "; ".join(failed[:3]) + (" (and %d more)" % (len(failed) - 3) if len(failed) > 3 else "")
    line = last_line(output)
    return ok, line.split(" lines written")[0] + " lines" if " lines written" in line else line


UPGRADE_FILE = os.path.join(tempfile.gettempdir(), "cine-upgrade-check.txt")
# (What an existing player gets changed: every one shown. Before 2026-11-23
# the first 30 of ~200 lines were, mostly dropped settings, so a changed
# default (planted: tooltipFadeTime 0.2 -> 2) never reached the review.)
UPGRADE_SHOWN = ("FAIL", "  UPDATE", "  CHANGED", "  DEFAULT", "  TYPE", "  RELOAD", "  FALLBACK", "  NEW ON")
UPGRADE_COUNTED = (("  DROPPED", "dropped"), ("  NEW ", "new"))


def judge_upgrade(ok, output):
    lines = output.splitlines()
    try:
        with open(UPGRADE_FILE, "w", encoding="utf-8") as f:
            f.write(output)
    except OSError:
        pass
    # (Each once, with how many of its runs, both clients and each kind of
    # player, it came up in.)
    seen = {}
    for l in lines:
        if l.startswith(UPGRADE_SHOWN):
            seen[l.strip()] = seen.get(l.strip(), 0) + 1
    shown = [k + ("   (x%d)" % n if n > 1 else "") for k, n in seen.items()]
    counted = []
    for prefix, word in UPGRADE_COUNTED:
        unique = {l.strip() for l in lines if l.startswith(prefix) and not l.startswith(UPGRADE_SHOWN)}
        if unique:
            counted.append("%d %s" % (len(unique), word))
    detail = last_line(output, "upgrade check:") + " (all of it: %s)" % UPGRADE_FILE
    detail += "".join("\n      " + l[:220] for l in shown)
    if counted:
        detail += "\n      and " + ", ".join(counted) + " settings (in the file)"
    return ok, detail


# The dev copy's files the in-game /cine prerelease runs on: a change to another dev-only file doesn't make
# its run stale.
PRERELEASE_DEV = {"Dev/Prerelease.lua", "Dev/Sweep.lua"}


def toc_files(toc):
    with open(os.path.join(ROOT, toc), encoding="utf-8", errors="replace") as f:
        return {l.strip().replace("\\", "/") for l in f if l.strip() and not l.startswith("#")}


def dev_only_files():
    """Files only the dev copy loads (CinematicDev.toc, not Cinematic.toc), but for the in-game run's own: a
    change to one (a dev tool) doesn't make the in-game runs stale. Before 2026-11-30 any change did, and
    other sessions' dev-tool commits (108 of the commits in 10 days) kept asking for another ~8 min run."""
    return sorted(toc_files("CinematicDev.toc") - toc_files("Cinematic.toc") - PRERELEASE_DEV)


def last_code_change():
    """When the code the in-game runs check last changed: its last commit, or a file changed since (not
    Tools/, docs/ or .claude/: they don't run in the game; not a dev-only file but the in-game run's own). As
    "YYYY-MM-DD HH:MM", the in-game runs' own clock."""
    outside = ["--", ".", ":!Tools", ":!docs", ":!.claude", ":!*.md"] + [":!" + f for f in dev_only_files()]
    stamp = subprocess.run(["git", "log", "-1", "--format=%cd", "--date=format-local:%Y-%m-%d %H:%M"] + outside,
                           cwd=ROOT, capture_output=True, text=True).stdout.strip()
    changed = subprocess.run(["git", "diff", "HEAD", "--name-only"] + outside, cwd=ROOT, capture_output=True,
                             text=True).stdout.split()
    changed += subprocess.run(["git", "ls-files", "--others", "--exclude-standard"] + outside, cwd=ROOT,
                              capture_output=True, text=True).stdout.split()
    for path in changed:
        full = os.path.join(ROOT, path)
        if os.path.exists(full):
            stamp = max(stamp, time.strftime("%Y-%m-%d %H:%M", time.localtime(os.path.getmtime(full))))
    return stamp


def selftest():
    """The in-game gate on made-up saved settings: no run, an older full run, a newer one, one with a NEW FAIL,
    --nogame. PASS/FAIL per check."""
    global WOW
    real, failed = WOW, 0
    for name, output, want in (("a test's FAIL line fails it", "PASS a\nFAIL b\n", False),
                               ("an echoed 'FAIL: ...' verdict text doesn't", "PASS a\nFAIL: 0 drawn\nALL PASS\n", True),
                               ("an all-passed end with its counts passes", "ALL PASS: 3 pass, 0 fail\n", True),
                               ("a count of checks with none failed passes", "63 checks, 0 failed\n", True),
                               ("a count with one failed doesn't", "63 checks, 1 failed\n", False)):
        got = judge_test(True, output)[0]
        print("%s  test lines: %s" % ("PASS" if got == want else "FAIL", name))
        failed += 0 if got == want else 1
    run = ('{ kind = "%s", when = "%s", finished = true, summary = "s", new = {%s}, '
           'results = { ["x"] = { detail = "d" } } }')
    old, new = run % ("full", "2026-11-23 09:00", ""), run % ("full", "2026-11-23 11:00", "")
    newfail = run % ("full", "2026-11-23 11:00", '"x"')
    cases = [
        ("--needgame: no run FAILs", "", "2026-11-23 10:00", "need", False),
        ("--needgame: a full run older than the code FAILs", old, "2026-11-23 10:00", "need", False),
        ("--needgame: a full run newer than the code passes", new, "2026-11-23 10:00", "need", True),
        ("--needgame: a newer full run with a NEW FAIL FAILs", newfail, "2026-11-23 10:00", "need", False),
        ("--needgame: only an older quick run, no full, FAILs", run % ("quick", "2026-11-23 09:00", ""),
         "2026-11-23 10:00", "need", False),
        ("optional (the default): no run isn't a FAIL", "", "2026-11-23 10:00", "optional", True),
        ("optional: a run older than the code isn't a FAIL", old, "2026-11-23 10:00", "optional", True),
        ("optional: a newer run with a NEW FAIL still FAILs", newfail, "2026-11-23 10:00", "optional", False),
        ("--nogame: never a FAIL", "", "2026-11-23 10:00", "skip", True),
    ]
    for name, ok, output, want in [
        ("judge: ok lines pass (servicefardim's)", True, "ok   1 x\nok   2 y\nx: all passed\n", True),
        ("judge: an OK end passes (enginerules')", True, "360 rules\nOK\n", True),
        ("judge: ALL PASS end passes (shelforder's)", True, "shelf order: a\nALL PASS\n", True),
        ("judge: no PASS lines and no all-passed end fails", True, "did something\n", False),
        ("judge: a FAIL line fails, exit 0 or not", True, "PASS a\nFAIL b\n", False),
        ("judge: exit 1 fails", False, "PASS a\n", False),
    ]:
        good = judge_test(ok, output)[0] == want
        failed += 0 if good else 1
        print("%s %s" % ("PASS" if good else "FAIL", name))
    sample = ("  DROPPED [\"a\"] (was 1)\n" * 40 + "  CHANGED [\"x\"]: 1 -> 2\n  CHANGED [\"x\"]: 1 -> 2\n"
              "  DEFAULT [\"tooltipFadeTime\"]: 0.2 -> 2 (existing players keep 0.2)\n  NEW     [\"n\"] = false\n"
              "upgrade check: 44 things change for existing players\n")
    _, shown = judge_upgrade(True, sample)
    good = ("DEFAULT [\"tooltipFadeTime\"]" in shown and "CHANGED [\"x\"]: 1 -> 2   (x2)" in shown
            and "DROPPED" not in shown and "1 dropped, 1 new" in shown)
    failed += 0 if good else 1
    print("%s judge: a changed default shown past 40 dropped lines; repeats once; dropped/new counted" % (
        "PASS" if good else "FAIL"))
    # Side by side: longest first (never-timed before all), the core budget kept, a big job alone.
    jobs = [Job(n, [PY, "-c", "import time; time.sleep(0.4)"], cores=c) for n, c in
            (("a", 1), ("b", 1), ("c", 1), ("big", 3), ("new", 1))]
    good = [j.name for j in order(jobs, {"a": 1, "b": 9, "c": 5, "big": 2})] == ["new", "b", "c", "big", "a"]
    failed += 0 if good else 1
    print("%s side by side: longest first, a never-timed check before all" % ("PASS" if good else "FAIL"))
    end = Job("end", [], cores=2, last=True, limit=1800)
    good = order([end] + jobs, {"end": 99, "a": 1})[-1] is end and limit_for(end, {"end": 965}) == 1800
    failed += 0 if good else 1
    print("%s side by side: one marked last after all the others, its own time limit" % ("PASS" if good else "FAIL"))
    # --since / --fast: only text that can't change the game is light; a baseline .txt, code or a toc is not.
    good = (light_only(["Locales/deDE.lua", "Tools/tests/free-look.md", "docs/a.md", "Changelog.md"])
            and light_only([]) and not light_only(["Locales/deDE.lua", "Options.lua"])
            and not light_only(["Tools/upgrade-declared.txt"]) and not light_only(["Cinematic.toc"])
            and not light_only(["Tools/offline/sweep-baseline-forever.txt"]))
    failed += 0 if good else 1
    print("%s --since: locale files, notes and docs are light; code, tocs and baseline .txt files are not" % (
        "PASS" if good else "FAIL"))
    names = ["luacheck", "Lua 5.1 compile (1/3)", "TOCs", "offline check (profiles, ids)", "game settings: x",
             "bug list: well formed", "expectations changed since the last release", "offline sweep, forever",
             "fix cards' matrices vs the last release (Tools/audits)", "upgrade check (existing players' settings)"]
    kept = [n for n in names if n.startswith(FAST_PREFIXES)]
    good = kept == names[:7]
    failed += 0 if good else 1
    for text, want in (("headsplacesmatrix forever: 1673 checks, 0 fail", True), ("t: 1220 cells, 0 FAIL", True),
                       ("t: 12 checks, 1 fail", False), ("t: 12 checks, 10 fail", False), ("0 checks, 0 fail", False),
                       ("49 passed", False), ("FAIL x\n12 checks, 0 fail", False)):
        good = judge_test(True, text)[0] == want and not judge_test(False, text)[0]
        failed += 0 if good else 1
        print("%s a test's end %r is %s" % ("PASS" if good else "FAIL", text, "a pass" if want else "no pass"))
    made = tempfile.mkdtemp(prefix="cine-prerelease-selftest-")
    try:
        os.makedirs(os.path.join(made, "Tools", "offline"))
        for name, text in (("bare", 'print("FAIL " .. n)\nprint(n .. " passed")\n'),
                           ("count", 'print("FAIL " .. n)\nprint(("%d checks, %d fail"):format(n, f))\n'),
                           ("lines", 'print((ok and "PASS " or "FAIL ") .. n)\n'), ("helper", "return {}\n")):
            with open(os.path.join(made, "Tools", "offline", name + ".lua"), "w") as f:
                f.write(text)
        good = no_verdict(["Tools/offline/%s.lua" % n for n in ("bare", "count", "lines", "helper", "gone")]
                          + ["Core.lua"], made) == ["Tools/offline/bare.lua"]
    finally:
        shutil.rmtree(made, ignore_errors=True)
    failed += 0 if good else 1
    print("%s --endings names a test whose pass can't be told, and no other file" % ("PASS" if good else "FAIL"))
    print("%s --fast keeps the quick gate and leaves the sweeps, the fix cards and the upgrade check" % (
        "PASS" if good else "FAIL"))
    # --since narrows the Lua checks to what a change reaches: the list of them, and what is kept.
    checks = lua_checks()
    keys = [check_key(argv) for _, argv, *_ in checks]
    scripts = {a for _, argv, *_ in checks for a in argv}
    good = (len(keys) == len(set(keys)) and all(e[1] in scripts for e in OFFLINE_TESTS)
            and "Tools/offline/sweep.lua" in scripts and "Tools/offline/check.lua" in scripts
            and "Tools/offline/switchreload.py" in scripts and "Tools/sim/inert.py" in scripts
            and check_key(["Tools/offline/run.py", "Tools/offline/x.lua", "forever"]) == "Tools/offline/x.lua forever"
            and not any("migrate-test" in a for a in scripts))
    failed += 0 if good else 1
    print("%s --since: every listed and found test, the sweeps, the check, switchreload and the cost gate have a "
          "key; the updates on your saved settings have none" % ("PASS" if good else "FAIL"))
    import reach
    real_plan, real_rerun = reach.since_plan, reach.rerun_plan
    real_items = reach.all_items
    tiny = {"format": 2, "tests": {}, "checks": {"Tools/offline/m.lua": {"X.lua": {0}}}, "known": {"X.lua": ["f"]},
            "bodies": {"X.lua": [reach.fn_hashes("function f()\nend\n")[0].get("function f()" + reach.SEP + "1")]},
            "tops": {"X.lua": reach.fn_hashes("function f()\nend\n")[1]},
            "sums": {"X.lua": reach.text_sha("function f()\nend\n")}, "scripts": {}}
    work = tempfile.mkdtemp(prefix="cine-prerelease-selftest-")
    os.makedirs(os.path.join(work, "Tools", "offline"))
    for n in ("m", "u"):
        with open(os.path.join(work, "Tools", "offline", n + ".lua"), "w") as f:
            f.write("print('PASS')\n")
    tree = reach.ToolTree(work, ["Tools/offline/m.lua", "Tools/offline/u.lua"])
    fake_items = [("Tools/offline/m.lua", ["Tools/offline/run.py", "Tools/offline/m.lua"], False),
                  ("Tools/offline/u.lua", ["Tools/offline/run.py", "Tools/offline/u.lua"], False)]
    tiny["scripts"]["Tools/offline/m.lua"] = tree.closure_sha(*fake_items[0][:2])
    reach.all_items = lambda *a: fake_items
    reach.rerun_plan = lambda ref, paths, items, light: real_plan(
        ref, paths, items, light, tiny, lambda r, p: {"X.lua": "function f()\nend\n"}, tree, "", lambda r, p: "") + (
        "the map",)
    try:
        mapped = Job("m", [], key="Tools/offline/m.lua")
        unknown = Job("u", [], key="Tools/offline/u.lua")
        other = Job("luacheck", [])
        cards = Job("fix cards' matrices vs the last release (Tools/audits)", [PY, "-I", "Tools/audit.py", "prerelease"])
        kept = narrow([mapped, unknown, other, cards], "R", ["Core.lua"])
        good = ([j.name for j in kept] == ["u", "luacheck", cards.name] and cards.cmd[2:4] == ["Tools/reach.py", "cards"])
        failed += 0 if good else 1
        print("%s --since: a mapped check the change can't reach is skipped; one with no map yet, a non-Lua "
              "check and the fix cards (now only the matrices reached) stay" % ("PASS" if good else "FAIL"))
        kept = narrow([mapped, unknown, other], "R", ["Tools/offline/m.lua"])
        good = [j.name for j in kept] == ["m", "u", "luacheck"]
        failed += 0 if good else 1
        print("%s --since: a check whose own script changed runs" % ("PASS" if good else "FAIL"))
        kept = narrow([mapped, unknown, other], "R", ["Tools/offline/new-baseline.txt"])
        good = len(kept) == 3
        failed += 0 if good else 1
        print("%s --since: a baseline no check names runs everything" % ("PASS" if good else "FAIL"))
        reach.rerun_plan = lambda ref, paths, items, light: ({"Tools/offline/u.lua": "changed"}, None, "none shipped")
        kept = narrow([mapped, unknown, other], "R", ["Tools/offline/u.lua"])
        good = [j.name for j in kept] == ["u", "luacheck"]
        failed += 0 if good else 1
        print("%s --since: no player code changed: only the check that changed and the non-Lua ones" % (
            "PASS" if good else "FAIL"))
    finally:
        reach.rerun_plan, reach.all_items = real_rerun, real_items
        shutil.rmtree(work, ignore_errors=True)
    split = [Job(n, [PY, "-I"] + argv) for n, argv in (
        ("upgrade", ["Tools/upgrade-check.py"]),
        ("upgrade selftest", ["Tools/upgrade-check.py", "selftest"]),
        ("sweep", ["Tools/offline/run.py", "Tools/offline/sweep.lua", "forever"]),
        ("menu", ["Tools/style-lab/build.py", "--menu", "forever", ""]),
        ("rulewalk", ["Tools/addon-kit/rulewalk.py"]),
        ("bench", ["Tools/offline/run.py", "Tools/offline/simbench.lua"]))]
    good = ([j.name for j in release_part(split, ["--no-cleanup"])] == ["upgrade", "sweep"]
            and [j.name for j in release_part(split, ["--cleanup"])] == ["upgrade selftest", "menu", "rulewalk", "bench"]
            and release_part(split, []) == split)
    failed += 0 if good else 1
    print("%s --no-cleanup keeps what a release waits for, --cleanup the rest, neither all" % (
        "PASS" if good else "FAIL"))
    good = (memory_ok([], lambda: 0) and memory_ok([1], lambda: None) and memory_ok([1], lambda: KEEP_FREE)
            and not memory_ok([1], lambda: KEEP_FREE - 1))
    failed += 0 if good else 1
    print("%s memory gate: a start always with nothing running, else only with %d GB free" % (
        "PASS" if good else "FAIL", KEEP_FREE >> 30))
    # The fix cards' shape: a job keeping half the cores, started first, with the small ones beside it.
    half = Job("half", [PY, "-c", "import time; time.sleep(0.6)"], cores=2)
    small = [Job("s%d" % i, [PY, "-c", "import time; time.sleep(0.3)"]) for i in range(4)]
    run_jobs(order(small + [half], {"half": 99, "s0": 1, "s1": 1, "s2": 1, "s3": 1}), 4, tempfile.mkdtemp(prefix="cine-prerelease-selftest-"))
    beside = sum(1 for j in small if j.started < half.started + half.seconds and half.started < j.started + j.seconds)
    good = half.ok and all(j.ok for j in small) and half.started <= min(j.started for j in small) and beside >= 2
    failed += 0 if good else 1
    print("%s a job keeping half the cores starts first and the small ones run beside it (%d did)" % (
        "PASS" if good else "FAIL", beside))
    # A short-of-memory PC holds new starts back, and one more starts when there is room.
    gate = {"free": 0}
    held = [Job("m%d" % i, [PY, "-c", "import time; time.sleep(%s)" % ("2.5" if i == 0 else "0.2")]) for i in range(3)]
    threading.Timer(1.0, lambda: gate.update(free=KEEP_FREE * 2)).start()
    run_jobs(held, 3, tempfile.mkdtemp(prefix="cine-prerelease-selftest-"), None, lambda: gate["free"])
    good = all(j.ok for j in held) and held[1].started - held[0].started >= 0.8
    failed += 0 if good else 1
    print("%s with the PC short of memory the next check waits for it (waited %.1f s)" % (
        "PASS" if good else "FAIL", held[1].started - held[0].started))
    folder = tempfile.mkdtemp(prefix="cine-prerelease-selftest-")
    run_jobs(jobs, 2, folder)
    spans = [(j.started, j.started + j.seconds, j) for j in jobs]
    most = max(sum(o.cores for s2, e2, o in spans if s2 < e and s < e2) for s, e, _ in spans)
    big = next(sp for sp in spans if sp[2].name == "big")
    alone = not any(s < big[1] and big[0] < e for s, e, j in spans if j.name != "big")
    good = all(j.ok for j in jobs) and most <= 3 and alone and sum(
        1 for s, e, j in spans if j.cores == 1 and any(s < e2 and s2 < e for s2, e2, o in spans if o is not j
                                                       and o.cores == 1)) > 0
    failed += 0 if good else 1
    print("%s side by side: 2 cores' worth at a time, two small ones together, the 3-core one alone%s" % (
        "PASS" if good else "FAIL", "" if good else " (most %d, alone %s)" % (most, alone)))
    import contextlib
    import io
    nope = Job("nope", [PY, "-c", "print('FAIL x')"], judge_test)
    def stand_in(ok, output):
        return ok, "FAIL not declared"
    stand_in.__name__ = "judge_upgrade"  # (the real one writes the player's upgrade file)
    upg = Job("upg", [PY, "-c", "print('x'); raise SystemExit(1)"], stand_in)
    fine = Job("fine", [PY, "-c", "print('PASS a')"], judge_test)
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        run_jobs([nope, upg, fine], 3, folder)
    lines = buf.getvalue().splitlines()
    good = (sum(l.startswith("NOW FAIL  nope") for l in lines) == 1
            and sum(l.startswith("NOW FAIL [needs the user's OK]  upg") for l in lines) == 1
            and not any("fine" in l for l in lines))
    failed += 0 if good else 1
    print("%s a failing check prints NOW FAIL as it ends, [needs the user's OK] for the upgrade, since and "
          "card checks, and a passing one nothing%s" % ("PASS" if good else "FAIL", "" if good else ": %r" % lines))
    stuck = Job("stuck", [PY, "-c", "import time; time.sleep(30)"])
    run_jobs([stuck], 2, folder, {stuck: 0.5})
    good = not stuck.ok and stuck.detail.startswith("stopped after") and stuck.seconds < 10
    failed += 0 if good else 1
    print("%s a check past its time limit is stopped and FAILs (one that never ends held a whole run)" % (
        "PASS" if good else "FAIL"))
    # Its children go too: a check's own child process (simcoverage.lua's io.popen, through cmd /c as there)
    # outlived its stopped check by 8 hours (2026-12-10).
    pidfile = os.path.join(folder, "grandchild.pid")
    sleeper = [sys.executable, "-c", "import time; time.sleep(60)"]
    if os.name == "nt":
        sleeper = 'cmd /c ""%s" -c "import time; time.sleep(60)""' % sys.executable  # (cmd drops the outer pair)
    spawn = ("import subprocess, sys, time; p = subprocess.Popen(%r);"
             " open(sys.argv[1], 'w').write(str(p.pid)); time.sleep(60)") % (sleeper,)
    parent = Job("stuck parent", [PY, "-c", spawn, pidfile])
    run_jobs([parent], 2, folder, {parent: 3})
    try:
        with open(pidfile) as f:
            child = int(f.read())
    except (OSError, ValueError):
        child = None
    left = child is not None and process_alive(child)
    good = child is not None and not left and not parent.ok
    failed += 0 if good else 1
    print("%s a stopped check's own child processes are stopped with it%s" % (
        "PASS" if good else "FAIL", "" if good else " (child %s, still running %s)" % (child, left)))
    if left:
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(child)] if os.name == "nt" else ["kill", str(child)],
                       capture_output=True)
    timed = {"ran": 100.0, "crashed": 100.0, "slower": 100.0, "hung": 100.0}
    made = []
    for name, ok, seconds, detail in (("ran", True, 30, ""), ("crashed", False, 28, ""), ("slower", False, 140, ""),
                                      ("hung", False, 400, "stopped after 400 s"), ("new crash", False, 5, ""),
                                      ("new", True, 7, "")):
        job = Job(name, [])
        job.ok, job.seconds, job.detail = ok, seconds, detail
        made.append(job)
    note_times(timed, made)
    good = timed == {"ran": 30, "crashed": 100.0, "slower": 140, "hung": 100.0, "new": 7}
    failed += 0 if good else 1
    print("%s times kept: a crashed check can't shorten its own limit" % ("PASS" if good else "FAIL"))
    crash = Job("crash", [PY, "-c", "import os; os._exit(3)"], judge_test)
    run_jobs([crash], 2, folder)
    good = not crash.ok and crash.detail.startswith("exit code 0x3: ")
    failed += 0 if good else 1
    print("%s a check that ends some other way than PASS or FAIL names its exit code" % ("PASS" if good else "FAIL"))
    if os.name == "nt":
        # (The first run of each leaves a mark; "once" passes its second, "twice" crashes again.)
        dies = ("import os, sys\n"
                "if sys.argv[2] == 'twice' or not os.path.exists(sys.argv[1]):\n"
                "    open(sys.argv[1], 'w').close()\n"
                "    os._exit(%d)\n"
                "print('PASS ran')") % (HEAP_CRASH - 2 ** 32)
        once, twice = (Job(n, [PY, "-c", dies, os.path.join(folder, n + ".mark"), n], judge_test)
                       for n in ("once", "twice"))
        run_jobs([once, twice], 2, folder)
        good = (once.ok and once.detail == "1 checks passed (crashed once, 0xc0000374: run again)"
                and not twice.ok and twice.detail.startswith("exit code 0xc0000374: ")
                and twice.detail.endswith("(crashed once, 0xc0000374: run again)")
                and not crash.crashed)
        failed += 0 if good else 1
        print("%s a check that dies of a corrupted heap runs once more, only that way out, and only once" % (
            "PASS" if good else "FAIL"))
    kept_at = os.path.join(folder, "failures.tsv")
    passed = Job("fine", [])
    passed.ok = True
    record_failures([passed, stuck], kept_at)
    record_failures([passed], kept_at)
    with open(kept_at, encoding="utf-8") as f:
        rows = f.read().splitlines()
    good = len(rows) == 1 and rows[0].endswith("\tstuck")
    failed += 0 if good else 1
    print("%s a failed check is written down, a passing one isn't" % ("PASS" if good else "FAIL"))
    # --after-fail: what failed and what the change since can reach; a failure stays until its check runs.
    last = os.path.join(folder, "last-run.json")
    a, b, c = Job("a", []), Job("b", []), Job("luacheck", [])
    cards = Job("fix cards' matrices vs the last release", ["whole"])
    a.ok, b.ok, c.ok, cards.ok = False, True, True, False
    save_last_run([a, b, c, cards], "T1", True, last)
    record = read_last_run(last)

    def reaches_b(jobs, ref, paths):
        for j in jobs:
            if j is cards:
                j.cmd = ["narrowed"]
        return [j for j in jobs if j is b or j is cards]

    good = (record == {"tree": "T1", "failed": sorted(["a", cards.name])}
            and after_fail([a, b, c, cards], record, [], reaches_b) == [a, cards]
            and after_fail([a, b, c, cards], record, ["Frames.lua"], reaches_b) == [a, b, cards]
            and cards.cmd == ["whole"]
            and after_fail([a, b, c, cards], record, ["docs/x.md"], reaches_b) == [a, c, cards]
            and after_fail([a, b], None, ["Frames.lua"]) == [a, b] and after_fail([a, b], record, None) == [a, b])
    c.ok = True
    save_last_run([c], "T2", False, last)  # (a partial run: the tree and the other failures stay)
    good = good and read_last_run(last) == record
    a.ok = True
    save_last_run([a], "T3", True, last)
    good = good and read_last_run(last) == {"tree": "T3", "failed": [cards.name]}
    failed += 0 if good else 1
    print("%s after a failure: the failed checks and what the change reaches; a failure stays until it is run" % (
        "PASS" if good else "FAIL"))
    good = (limit_for(stuck, {}) == 900 and limit_for(stuck, {"stuck": 3}) == 180
            and limit_for(stuck, {"stuck": 100}) == 400 and limit_for(stuck, {"stuck": 1152}) == 1200)
    failed += 0 if good else 1
    print("%s time limits: 4x its last run, 3 minutes at least, 15 never timed" % ("PASS" if good else "FAIL"))
    shutil.rmtree(folder, ignore_errors=True)
    # The kept runs (runcache): a changed input file is a new key; kept and read back; CINE_NOCACHE keeps nothing.
    import runcache
    real_dir = runcache.DIR
    runcache.DIR = tempfile.mkdtemp(prefix="cine-runcache-selftest-")
    try:
        src = os.path.join(runcache.DIR, "test.lua")
        with open(src, "w") as f:
            f.write("a")
        k1 = runcache.key("x", "abc", files=[src])
        runcache.put(k1, {"output": "CELL m | k: 1"})
        with open(src, "w") as f:
            f.write("b")
        k2 = runcache.key("x", "abc", files=[src])
        os.environ["CINE_NOCACHE"] = "1"
        off = runcache.get(k1)
        del os.environ["CINE_NOCACHE"]
        good = (k1 != k2 and runcache.get(k1) == {"output": "CELL m | k: 1"} and runcache.get(k2) is None
                and off is None and runcache.commit("worktree") is None and runcache.commit("HEAD"))
        failed += 0 if good else 1
        print("%s kept runs: a changed file is a new key, kept runs read back, CINE_NOCACHE skips them" % (
            "PASS" if good else "FAIL"))
    finally:
        shutil.rmtree(runcache.DIR, ignore_errors=True)
        runcache.DIR = real_dir
    dev = set(dev_only_files())
    good = ("Dev/DotNameTest.lua" in dev and "Dev/Prerelease.lua" not in dev and "Dev/Sweep.lua" not in dev
            and "Frames.lua" not in dev and not any(f.endswith(".toc") for f in dev))
    failed += 0 if good else 1
    print("%s in-game runs: a dev tool's change doesn't make them stale; player code and the run's own do" % (
        "PASS" if good else "FAIL"))
    found = {script for _, script, *_ in found_tests()}
    # (An audit matrix is a file that runs Matrix.Run, not one with "matrix" in its name: the rest-sleep
    # tests tickrestmatrix, camerarestmatrix and clickswalkmatrix are plain PASS/FAIL tests.)
    def is_matrix(script):
        with open(os.path.join(ROOT, script), encoding="utf-8", errors="replace") as f:
            return "Matrix.Run" in f.read()
    import audit
    carded = {test for card in audit.all_cards() for test, _ in card["tests"]}
    good = ("Tools/offline/followhud.lua" in found and not any(is_matrix(s) and s in carded for s in found)
            and "Tools/offline/grouprevealmatrix.lua" in found and "Tools/offline/cdmrestmatrix.lua" in found)
    failed += 0 if good else 1
    print("%s found tests: a test not in the list is run (followhud), a matrix with no fix card and one whose "
          "helper prints its verdicts too, no carded matrix" % ("PASS" if good else "FAIL"))
    global last_code_change
    real_since = last_code_change
    try:
        for name, runs, since, mode, want in cases:
            WOW = tempfile.mkdtemp(prefix="cine-prerelease-selftest-")
            for client, folder in CLIENTS.items():
                saved = os.path.join(WOW, folder, "WTF", "Account", "A", "SavedVariables")
                os.makedirs(saved)
                with open(os.path.join(saved, "CinematicDev.lua"), "w", encoding="utf-8") as f:
                    f.write("CinematicDB = { prerelease = { %s = { %s } } }\n" % (client, runs))
            last_code_change = lambda since=since: since  # noqa: E731
            rows = game_results(mode == "skip", required=mode == "need")
            passed = all(ok is not False for _, ok, _ in rows)
            good = passed == want
            failed += 0 if good else 1
            print("%s %s%s" % ("PASS" if good else "FAIL", name, "" if good else ": " + repr(rows)))
            shutil.rmtree(WOW, ignore_errors=True)
    finally:
        WOW, last_code_change = real, real_since
    return failed


def game_results(skipped=False, required=False):
    """The last /cine prerelease runs per client and kind, from the dev copy's saved settings. Optional since
    2026-11-30 (the user: "dont need to run it every release"): no run, or one older than the code, is
    shown (----), never a FAIL; a run of this code with a NEW FAIL still FAILs. required (--needgame): each
    client needs a finished full run after the last code change, as before. --nogame: not even read."""
    if skipped:
        return [("in game, %s" % client, None, "skipped this time (--nogame)") for client in CLIENTS]
    missing = False if required else None
    try:
        import lupa.lua51 as lua51
    except ImportError:
        return [("in-game runs", False, "lupa isn't installed (pip install lupa)")]
    since = last_code_change()
    rows = []
    for client in CLIENTS:
        files = saved_files(client, "CinematicDev.lua")
        if not files:
            rows.append(("in game, %s" % client, missing, "no CinematicDev.lua saved settings found"))
            continue
        for path in files:
            lua = lua51.LuaRuntime(unpack_returned_tuples=True)
            env = lua.eval("{}")
            chunk = lua.eval("function(text, env) local f = assert(loadstring(text)) setfenv(f, env) f() end")
            with open(path, encoding="utf-8", errors="replace") as f:
                chunk(f.read(), env)
            db = env["CinematicDB"]
            store = db and db["prerelease"]
            runs = store and store[client]
            if not runs or len(runs) == 0:
                rows.append(("in game, %s" % client, missing, "no /cine prerelease run yet (optional)"))
                continue
            latest = {}
            for i in range(1, len(runs) + 1):
                latest[runs[i]["kind"]] = runs[i]
            if "full" not in latest:
                rows.append(("in game, %s, full" % client, missing, "no full /cine prerelease run yet (optional)"))
            for kind in ("full", "quick", "guided"):
                each = latest.get(kind)
                if not each:
                    continue
                if str(each["when"]) < since:
                    # (A run of older code: it proves nothing about this one.)
                    rows.append(("in game, %s, %s" % (client, kind), missing if kind == "full" else None,
                                 "%s (%s): older than the last code change (%s) (optional)" % (
                                     each["summary"], each["when"], since)))
                    continue
                new = each["new"]
                names = [new[i] for i in range(1, len(new) + 1)] if new else []
                results = each["results"]
                lines = []
                for name in names[:10]:
                    detail = results[name] and results[name]["detail"]
                    lines.append("NEW FAIL %s%s" % (name, (": " + str(detail)[:160]) if detail else ""))
                ok = bool(each["finished"]) and not names
                detail = "%s (%s)" % (each["summary"], each["when"]) + "".join("\n      " + l for l in lines)
                rows.append(("in game, %s, %s" % (client, kind), ok, detail))
    return rows


def main():
    # (Redirected to a file, Windows prints in cp1252 and a U+FFFD in a check's output threw at the very end,
    # 2026-12-22: the summary line was lost. UTF-8 with replacement never throws.)
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    if "--help" in sys.argv or "-h" in sys.argv:  # (it ran every check: a second run beside the first, 2026-12-26)
        print(__doc__)
        return
    if "--endings" in sys.argv:
        bad = no_verdict(sys.argv[sys.argv.index("--endings") + 1:])
        for path in bad:
            print("%s: a run that passes would FAIL at the release: it prints no PASS line and no ending "
                  "prerelease.py knows. End it with \"all passed\", or \"<n> checks, 0 fail\"." % path)
        sys.exit(1 if bad else 0)
    if "--selftest" in sys.argv:
        sys.exit(1 if selftest() else 0)
    only_game = "--game" in sys.argv
    jobs = []
    if not only_game:
        lua = [PY, "-I", "Tools/offline/run.py"]
        luacheck = os.path.join(HOME, "bin", "luacheck.exe")
        jobs.append(Job("luacheck", [luacheck, "."], judge_luacheck))
        # (In parts: Windows caps a command line at 32767 characters, and
        # every .lua's name on one passed that at 1147 files, 2026-12-09:
        # WinError 206, the whole run stopped before any check.)
        compile_cmd = [PY, os.path.join(HOME, "bin", "luacompile.py")]
        parts, part, size = [], [], 0
        for f in lua_files():
            if part and size + len(f) + 3 > 24000:
                parts.append(part)
                part, size = [], 0
            part.append(f)
            size += len(f) + 3
        if part:
            parts.append(part)
        for i, part in enumerate(parts, 1):
            name = "Lua 5.1 compile" if len(parts) == 1 else "Lua 5.1 compile (%d/%d)" % (i, len(parts))
            jobs.append(Job(name, compile_cmd + part, judge_compile))
        jobs.append(Job("TOCs", [PY, "-I", "Tools/check-toc.py"], lambda ok, out: (ok, last_line(out))))
        jobs.append(Job("TOCs: every live and coming game version listed", [PY, "-I", "Tools/game-versions.py"], judge_versions))
        jobs.append(Job("game version check's own checks (Tools/game-versions.py selftest)",
                        [PY, "-I", "Tools/game-versions.py", "selftest"], judge_test))
        jobs.append(Job("locals to spare (Lua's 200 cap)", [PY, "-I", "Tools/local-room.py"], judge_room))
        # (On but unchanged = off, Tools/inert-plan.md: each hub's pages on with
        # nothing picked cost what the part left out does; leftovers already
        # looked at are in Tools/sim/inert-known.txt, a new one fails. The sweeps,
        # the setting-change runs and the tests: all in lua_checks.)
        for name, argv, judge, cores, limit in lua_checks():
            alone = not ALONE_SCRIPTS.isdisjoint(argv)
            jobs.append(Job(name, [PY, "-I"] + argv, judge, cores=CORES + 1 if alone else cores, last=alone, limit=limit,
                            key=check_key(argv)))
        jobs.append(Job("switch against reload's own checks (Tools/offline/switchreload.py --selftest)",
                        [PY, "-I", "Tools/offline/switchreload.py", "--selftest"], judge_test))
        jobs.append(Job("prerelease's own checks (the in-game gate)", [PY, "-I", "Tools/prerelease.py", "--selftest"],
                        judge_test))
        jobs.append(Job("audit kit's own checks (Tools/audit.py selftest)", [PY, "-I", "Tools/audit.py", "selftest"],
                        judge_test))
        # (audit.py runs its own tests side by side, FIXCARDS_CORES at once. Beside all the others it was
        # stopped at 20 minutes and no release saw its answer, 2026-12-11, so it kept the PC alone at the end:
        # 1035-1601 s with half the cores idle. Now it starts first (the longest) with its cores reserved, the
        # others fill the rest, and run_jobs' memory gate holds a start back while the PC is short of memory.
        # Its limit is 3600 s: alone it took 31 minutes (2026-12-17, 795 tests), more beside the others.)
        # (Only the cards new since the last release, the user 2026-12-19: the full set was 3260 s of a 3367 s
        # run. Every card's: python -I Tools/audit.py prerelease --all, when wanted.)
        import audit
        new = audit.card_runs(audit.new_cards(audit.all_cards(), audit.changed_paths(audit.last_tag())))
        cards_cores = max(1, min(FIXCARDS_CORES, len(new)))
        jobs.append(Job("fix cards' matrices, new cards vs the last release (Tools/audits)",
                        [PY, "-I", "Tools/audit.py", "prerelease"], judge_audit, cores=cards_cores, limit=3600))
        jobs.append(Job("expectations changed since the last release", [PY, "-I", "Tools/audit.py", "since"],
                        judge_since))
        jobs.append(Job("upgrade check (existing players' settings)", [PY, "-I", "Tools/upgrade-check.py"],
                        judge_upgrade))
        jobs.append(Job("upgrade check's own checks (Tools/upgrade-check.py selftest)",
                        [PY, "-I", "Tools/upgrade-check.py", "selftest"], judge_test))
        jobs.append(Job("release audit's own checks (Tools/release-audit.py selftest)",
                        [PY, "-I", "Tools/release-audit.py", "selftest"], judge_test))
        jobs.append(Job("release log's own checks (Tools/release-log.py selftest)",
                        [PY, "-I", "Tools/release-log.py", "selftest"], judge_test))
        jobs.append(Job("release folder's own checks (Tools/release-folder.py selftest)",
                        [PY, "-I", "Tools/release-folder.py", "selftest"], judge_test))
        jobs.append(Job("bug list's own checks (Tools/bugs.py selftest)",
                        [PY, "-I", "Tools/bugs.py", "selftest"], judge_test))
        jobs.append(Job("bug list: well formed, its commits in the history (Tools/bugs.py)",
                        [PY, "-I", "Tools/bugs.py", "check"], lambda ok, out: (ok, last_line(out))))
        jobs.append(Job("game settings: every one Cinematic touches gets put back (Tools/cvarcheck.py)",
                        [PY, "-I", "Tools/cvarcheck.py"], judge_test))
        jobs.append(Job("game settings check's own checks (Tools/cvarcheck.py selftest)",
                        [PY, "-I", "Tools/cvarcheck.py", "selftest"], judge_test))
        jobs.append(Job("gamepad settings check's own checks (Tools/padcheck.py selftest)",
                        [PY, "-I", "Tools/padcheck.py", "selftest"], judge_test))
        jobs.append(Job("gamepad settings: each use says what it does with the gamepad UI on (Tools/padcheck.py)",
                        [PY, "-I", "Tools/padcheck.py"], judge_test))
        jobs.append(Job("player impact scan (labels, pages, commands, keys, CVars, hooks, load)",
                        [PY, "-I", "Tools/release-audit.py", "impact"], judge_impact))
        jobs.append(Job("other addons vs our support", [PY, "-I", "Tools/addon-check.py"], judge_addons))
        # (The Menu Lab, every settings page and tab in the stand-in window, 6 states: a finding the baseline lacks
        # fails. The layout bugs it sees cost in-game runs, 2026-12-06; never in a prerelease before 2026-12-18.)
        # (A job a state, each a load of its own anyway: as one job the states ran one after another, 489 s.)
        for state_client, state in menu_states():
            jobs.append(Job("Menu Lab: every settings page, %s (Tools/style-lab/build.py --menu)" % (
                " ".join((state_client, state)).strip()),
                            [PY, "-I", "Tools/style-lab/build.py", "--menu", state_client, state],
                            lambda ok, out: (ok, last_line(out)), limit=1200))
        # (The small boxes' edge lines in the newest in-game /cine debug pilledge run, read off its screenshots:
        # none, or older than the code, is listed and never a FAIL; a run of this code with a line not drawn FAILs.)
        for edge_client in CLIENTS:
            jobs.append(Job("small box edge lines in the last in-game run, %s (Tools/edgeshot.py)" % edge_client,
                            [PY, "-I", "Tools/edgeshot.py", "--latest", edge_client],
                            lambda ok, out: (ok, last_line(out))))
        jobs.append(Job("the game's on-screen frames no row names vs Tools/uncovered-<client>.txt (Tools/uncovered.py)",
                        [PY, "-I", "Tools/uncovered.py"], lambda ok, out: (ok, last_line(out))))
        jobs.append(Job("uncovered frames check's own checks (Tools/uncovered.py --selftest)",
                        [PY, "-I", "Tools/uncovered.py", "--selftest"], judge_test))
        jobs.append(Job("addon kit: game frames we touch vs Tools/addon-kit/touchpoints.txt",
                        [PY, "-I", "Tools/addon-kit/touchpoints.py"], lambda ok, out: (ok, last_line(out)), cores=4))
        jobs.append(Job("addon kit: past addon misses replayed (Tools/addon-kit/misses)",
                        [PY, "-I", "Tools/addon-kit/misses.py"], lambda ok, out: (ok, last_line(out)), cores=4))
        jobs.append(Job("addon kit: rule walk, every row x word x tick vs its baseline (both clients)",
                        [PY, "-I", "Tools/addon-kit/rulewalk.py"], lambda ok, out: (ok, last_line(out)), cores=2))
        # (diff.py's: the probes run offline with no addon and with DaylightUI's
        # chat, each way a run can't be judged refused.)
        for kit in ("touchpoints", "misses", "rulewalk", "diff"):
            jobs.append(Job("addon kit: %s.py's own checks" % kit, [PY, "-I", "Tools/addon-kit/%s.py" % kit,
                                                                     "--selftest"], judge_test))
        scratch = tempfile.mkdtemp(prefix="cine-prerelease-")
        for client in CLIENTS:
            for name, toc in (("Cinematic.lua", "Cinematic.toc"), ("CinematicDev.lua", "CinematicDev.toc")):
                for path in saved_files(client, name):
                    out = os.path.join(scratch, "%s-%s.txt" % (client, name))
                    jobs.append(Job("updates on your %s %s" % (client, name),
                                    lua + ["Tools/offline/migrate-test.lua", client, toc, path, out], judge_migrate))
        fast = "--fast" in sys.argv
        tree = worktree_tree()  # (taken before the run: what changes during it counts next time)
        if "--after-fail" in sys.argv:
            record = read_last_run()
            since = record and record.get("tree")
            jobs = after_fail(jobs, record, changed_since(since) if since else None)
        elif "--since" in sys.argv:
            ref = sys.argv[sys.argv.index("--since") + 1]
            paths = changed_since(ref)
            if paths is None:
                print("prerelease: git can't list what changed since %s: running all of it" % ref)
            elif light_only(paths):
                print("prerelease: since %s only notes, docs and locale files changed (%d): the fast checks "
                      "are enough" % (ref, len(paths)))
                fast = True
            else:
                jobs = narrow(jobs, ref, paths)
        if fast:
            jobs = [j for j in jobs if j.name.startswith(FAST_PREFIXES)]
        elif "--after-fast" in sys.argv:
            # The release's main run, right after a passed --fast on the same tree: not run twice.
            jobs = [j for j in jobs if not j.name.startswith(FAST_PREFIXES)]
        jobs = release_part(jobs, sys.argv)
        print("prerelease: %d checks, %d at a time, longest first%s..." % (
            len(jobs), CORES, "" if not fast else " (fast set only)"))
        sys.stdout.flush()
        if "--list" in sys.argv:
            print("\n".join(j.name for j in jobs))
            shutil.rmtree(scratch, ignore_errors=True)
            return
        began = time.time()
        times = read_times()
        run_jobs(order(jobs, times), CORES, scratch, {job: limit_for(job, times) for job in jobs})
        note_times(times, jobs)
        os.makedirs(os.path.dirname(TIMES), exist_ok=True)
        with open(TIMES, "w", encoding="utf-8") as f:
            json.dump(times, f, indent=0, sort_keys=True)
        record_failures(jobs)
        save_last_run(jobs, tree, whole=not (fast or "--since" in sys.argv or "--cleanup" in sys.argv))

    failed = 0
    for job in jobs:
        mark = "PASS" if job.ok else "FAIL"
        failed += 0 if job.ok else 1
        print("%s  %s (%.0f s): %s" % (mark, job.name, job.seconds, job.detail))
        if not job.ok and not job.detail:
            print("      " + "\n      ".join(job.output.strip().splitlines()[-8:]))
    if not only_game:
        shutil.rmtree(scratch, ignore_errors=True)
        slow = sorted(jobs, key=lambda j: -j.seconds)[:3]
        print("prerelease: took %.0f s; longest: %s" % (time.time() - began, ", ".join(
            "%s %.0f s" % (j.name.split(" (")[0], j.seconds) for j in slow)))
    for name, ok, detail in game_results("--nogame" in sys.argv, required="--needgame" in sys.argv):
        mark = "PASS" if ok else ("----" if ok is None else "FAIL")
        failed += 1 if ok is False else 0
        print("%s  %s: %s" % (mark, name, detail))
    print("prerelease: %s" % ("all passed" if failed == 0 else "%d FAILED" % failed))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
