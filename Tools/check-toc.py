"""The dev TOC is the release TOC plus dev-only files, in the same order.

    python -I Tools/check-toc.py

Checks, exit 1 on any problem:
- every file the release TOC loads, the dev TOC loads too, in the same order
  (so players run the load order the dev copy is tested with);
- both TOCs list the same Interface and SavedVariables lines;
- every file only the dev TOC loads is left out of the package (.pkgmeta's
  ignore), so a test file never ships by mistake;
- every file either TOC names exists;
- every picture our code names by its whole path exists, and ships with the
  file naming it.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read_toc(name):
    files, meta = [], {}
    with open(os.path.join(ROOT, name), encoding="utf-8-sig") as f:
        for line in f:
            line = line.strip()
            m = re.match(r"## (Interface|SavedVariables|SavedVariablesPerCharacter): *(.*)", line)
            if m:
                meta[m.group(1)] = m.group(2).strip()
            elif line and not line.startswith("#"):
                # (A game type tag after the name, "File.lua [AllowLoadGameType mainline]", is not part of it.)
                files.append(re.sub(r"\s*\[[^\]]*\]\s*$", "", line).replace("\\", "/"))
    return files, meta


def pkgmeta_ignores():
    ignores = []
    with open(os.path.join(ROOT, ".pkgmeta"), encoding="utf-8") as f:
        for line in f:
            m = re.match(r"\s*-\s*(\S+)", line)
            if m:
                ignores.append(m.group(1).rstrip("/"))
    return ignores


def ignored(path, ignores):
    return any(path == i or path.startswith(i + "/") for i in ignores)


# A picture our code names by its whole path, "...\\Textures\\X": there, and in
# the package when the file naming it is. And none of a file that could ship in
# an ignored folder: Range Vision's click line drew with three of Wind Guide's,
# which is never packaged, so players would have got a click line with no art
# (audit 2026-12-12). A name put together from parts can't be read here.
# (Nor a folder, "...\\", or a numbered set's start, ActionRing1 to 10, or a
# family's, "RangeArt_" kept for the names joined to it: some picture starts so.)
PICTURE = re.compile(r'"\\\\Textures\\\\([\w\\]*\w)"(?!\s*\.\.)')


def pictures(release, dev, ignores):
    problems = []
    if not os.path.isdir(os.path.join(ROOT, "Textures")):
        return problems  # (the commit hook's copy has none)
    for f in dev:
        path = os.path.join(ROOT, f)
        if f.startswith("Dev/") or not f.endswith(".lua") or not os.path.exists(path):
            continue
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
        for name in sorted(set(PICTURE.findall(text))):
            name = "Textures/" + name.replace("\\\\", "/")
            files = [name + ext for ext in (".tga", ".blp", ".png") if os.path.exists(os.path.join(ROOT, name + ext))]
            folder = os.path.dirname(name)
            if not files and os.path.exists(os.path.join(ROOT, name + "1.tga")):
                continue
            if not files and name.endswith("_") and glob.glob(os.path.join(ROOT, glob.escape(name) + "*")):
                continue
            if not files:
                problems.append("%s: names %s, no such picture" % (f, name))
            elif f in release and all(ignored(each, ignores) for each in files):
                problems.append("%s: names %s, which .pkgmeta leaves out" % (f, name))
            elif folder != "Textures" and ignored(folder, ignores):
                problems.append("%s: names %s, in a folder .pkgmeta leaves out" % (f, name))
    return problems


def main():
    problems = []
    release, release_meta = read_toc("Cinematic.toc")
    dev, dev_meta = read_toc("CinematicDev.toc")
    for key in ("Interface", "SavedVariables", "SavedVariablesPerCharacter"):
        if release_meta.get(key) != dev_meta.get(key):
            problems.append("## %s differs: %r vs %r" % (key, release_meta.get(key), dev_meta.get(key)))
    missing = [f for f in release if f not in dev]
    for f in missing:
        problems.append("%s: in Cinematic.toc, not in CinematicDev.toc" % f)
    shared = [f for f in dev if f in release]
    expected = [f for f in release if f in dev]
    if shared != expected:
        for i, (a, b) in enumerate(zip(expected, shared)):
            if a != b:
                problems.append("load order differs from file %d: Cinematic.toc has %s where CinematicDev.toc has %s"
                                % (i + 1, a, b))
                break
    ignores = pkgmeta_ignores()
    # (ChangelogCommits.dev.lua is made by Tools/commits.sh and not kept in git:
    # the package never has it.)
    for f in dev:
        if f not in release and not ignored(f, ignores) and f != "ChangelogCommits.dev.lua":
            problems.append("%s: dev copy only, but not in .pkgmeta's ignore (it would ship)" % f)
    # (Range Vision's art ships since v2.1.56. Its names are put together in
    # code, so pictures() can't see them: every one on disk must be in the
    # package. Which ones the looks ask for: Tools/offline/rangehintplayer.lua.)
    art = os.path.join(ROOT, "Textures")
    for f in sorted(os.listdir(art)) if os.path.isdir(art) else ():  # (the commit hook's copy has none)
        if f.startswith("RangeArt_") and ignored("Textures/" + f, ignores):
            problems.append("Textures/%s: Range Vision draws it, but .pkgmeta leaves it out" % f)
    problems += pictures(release, dev, ignores)
    # (Dev/TestQueueList.lua is written by Tools/testqueue.py and not kept in git
    # either: a fresh checkout has none till a test is queued.)
    made = ("ChangelogCommits.dev.lua", "Dev/TestQueueList.lua")
    for f in set(release + dev):
        if f not in made and not os.path.exists(os.path.join(ROOT, f)):
            problems.append("%s: named in a TOC, no such file" % f)
    for p in problems:
        print("toc: " + p)
    print("toc: %d problems (%d release files, %d dev-only)" % (len(problems), len(release), len(dev) - len(shared)))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
