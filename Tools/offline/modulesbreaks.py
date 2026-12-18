"""Deliberate breaks for the modules check (modulesall.py): each is a copy of
the addon with ONE thing broken that the check must catch, run through the
check, and it must FAIL (and say something that names the break). A break the
check lets through fails here. From the repo root:

    python -I Tools/offline/modulesbreaks.py              every break
    python -I Tools/offline/modulesbreaks.py frame-off    one by name
    python -I Tools/offline/modulesbreaks.py --list

The copy is the tracked files (working-tree versions) plus Tools/offline/
modulesall.py, in a temp folder; the real files are never touched.
2026-12-18, when the check was made fast: the list the rewrite had to keep failing.
"""
import os
import shutil
import subprocess
import sys
import tempfile

# name: (file, anchor text that occurs once, how to break: replacement for the
#        anchor ("{a}" = the anchor itself), part to run, text the output must show)
BREAKS = {
    # Atmosphere's file makes a frame outside its gate: runs with Atmosphere left out.
    "frame-off": ("Atmosphere/Music.lua", 'ns.Module("atmosphere", function()',
                  'CreateFrame("Frame")\n{a}', "atmosphere", "made while left out: frame from"),
    # A file loaded either way reads a Cameras key binding global as it loads.
    "global-at-load": ("Core.lua", "local function OnUpdate(_, elapsed)\n",
                       "local _breakGlobal = Cinematic_CameraWheel\n{a}", "cameras", "reads Cinematic_CameraWheel"),
    # Always-loaded code (Core's main tick) reads a name Atmosphere defines.
    "leak-into-part": ("Core.lua", "local function OnUpdate(_, elapsed)\n",
                       "{a}\tlocal _breakLeak = ns.HideTintWash\n", "atmosphere", "still calls into atmosphere"),
    # A Style file, loaded with Atmosphere left out, calls into Atmosphere's code at load.
    "style-calls-atmosphere": ("Plates/PlateThemes.lua", 'ns.Module("style", function()',
                               "ns.musicKeep.Idle()\n{a}", "atmosphere", "attempt to index field 'musicKeep'"),
    # The control: nothing broken, must PASS (a copy that fails by itself would make every break look caught).
    "control": ("Core.lua", "local function OnUpdate(_, elapsed)\n", "{a}", "atmosphere", None),
}


def make_copy(folder):
    # (Tracked and new files not ignored: another session's new file in the toc is part of the addon.)
    tracked = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
                             capture_output=True, check=True).stdout.decode().split("\0")
    for path in tracked + ["Tools/offline/modulesall.py"]:
        if path and os.path.isfile(path):
            os.makedirs(os.path.dirname(os.path.join(folder, path)) or folder, exist_ok=True)
            shutil.copy2(path, os.path.join(folder, path))


def run_break(name, folder):
    path, anchor, how, part, want = BREAKS[name]
    full = os.path.join(folder, path)
    with open(full, encoding="utf-8", newline="") as f:
        text = f.read()
    anchor_text = anchor.replace("\n", "\r\n") if "\r\n" in text else anchor
    if text.count(anchor_text) != 1:
        return False, "anchor not found once in %s (the file changed: update this break)" % path
    new = how.replace("{a}", anchor)
    if "\r\n" in text:
        new = new.replace("\n", "\r\n")
    with open(full, "w", encoding="utf-8", newline="") as f:
        f.write(text.replace(anchor_text, new))
    p = subprocess.run([sys.executable, "-I", "Tools/offline/modulesall.py", "--quick", "--part", part,
                        "--limit", "300"], cwd=folder, capture_output=True, text=True, stdin=subprocess.DEVNULL)
    out = p.stdout + p.stderr
    if want is None:
        return (True, "passed, as a copy with nothing broken must") if p.returncode == 0 else (
            False, "the unbroken copy FAILED: %s" % out.strip()[-300:])
    if p.returncode == 0:
        return False, "the check PASSED the break"
    if want not in out:
        return False, "failed, but not naming the break (wanted %r): %s" % (want, out.strip()[-300:])
    return True, "caught"


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--list" in sys.argv:
        for name, spec in BREAKS.items():
            print("%s: %s in %s, part %s" % (name, spec[1].strip()[:40], spec[0], spec[3]))
        return
    for n in names:
        if n not in BREAKS:
            sys.exit("no break %s (%s)" % (n, ", ".join(BREAKS)))
    failed = 0
    folder = tempfile.mkdtemp(prefix="cine-breaks-")
    try:
        make_copy(folder)
        for name in names or BREAKS:
            path = BREAKS[name][0]
            try:
                ok, text = run_break(name, folder)
            finally:
                shutil.copy2(path, os.path.join(folder, path))  # (put back for the next)
            failed += 0 if ok else 1
            print("%s %s: %s" % ("PASS" if ok else "FAIL", name, text))
            sys.stdout.flush()
    finally:
        shutil.rmtree(folder, ignore_errors=True)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
