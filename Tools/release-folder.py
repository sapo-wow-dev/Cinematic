"""A release in a folder of its own, so work goes on in the main folder while it
runs (the user, 2026-12-29). From the repo root:

    python -I Tools/release-folder.py start v2.1.81   freeze everything (uncommitted too) into the release folder
    python -I Tools/release-folder.py status          is a release folder open, and what would come back
    python -I Tools/release-folder.py bring           its fixes into the main folder's files now (to try them in game)
    python -I Tools/release-folder.py land            after the push: its fixes and its commits into main, folder removed
    python -I Tools/release-folder.py drop            the release was given up: remove the folder (after a bring)
    python -I Tools/release-folder.py selftest        on throwaway repos

start copies the main folder's files byte for byte to
.claude/worktrees/release, on the branch release/<version> at main's commit:
what's uncommitted here is uncommitted there. The main folder isn't touched.

bring and land change only what the release itself changed since the copy
(a 3-way merge per file), so edits made here meanwhile stay. A line both
changed is a conflict: nothing at all is written, each file is put with its
conflict marks under Tools/.cache/release-merge/, and after they're edited
there the same command goes on with them. --take-main <path> and
--take-release <path> settle a file whole (a picture, a deleted file).

A file the release left out (put back as it was in the last commit, or an
untracked one deleted there) stays as it is here.

land --not-pushed: tagged, but GitHub is down and the zip goes up by hand.

Before anything is written, the main folder's files, its index and main are
kept as refs/release-backup/<version>/files, /index and /main (until the next
start): `git show refs/release-backup/v2.1.81/files:Core.lua`.
Nothing here pushes; those refs and the frozen copy stay on this PC.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FOLDER = os.path.join(".claude", "worktrees", "release")
CACHE = os.path.join("Tools", ".cache")
# Git-ignored files the checks read: a copy goes along.
IGNORED = ("ChangelogCommits.dev.lua", "Dev/TestQueueList.lua", "Tools/engine/api", "Tools/tests/rehearse-limits.json")
# The checks' own notes: copied there, and back when nobody changed them here meanwhile.
NOTES = ("prerelease-times.json", "check-failures.tsv", "last-run.json", "reach.json", "release-plan.md",
         "cleanup-tag", "releases")


class Stop(Exception):
    pass


def git(root, *args, env=None, data=None, ok=(0,), raw=False):
    r = subprocess.run(["git", "-c", "core.quotePath=false", "-c", "core.safecrlf=false"] + list(args), cwd=root,
                       capture_output=True, input=data, env=dict(os.environ, **(env or {})))
    if ok is not None and r.returncode not in ok:
        raise Stop("git %s failed: %s" % (" ".join(args[:3]), r.stderr.decode("utf-8", "replace").strip()[-600:]))
    return r.stdout if raw else r.stdout.decode("utf-8", "surrogateescape").strip()


def rev(root, ref):
    return git(root, "rev-parse", "--verify", "-q", ref + "^{commit}", ok=None) or None


def main_root(root):
    common = git(root, "rev-parse", "--git-common-dir")
    return os.path.dirname(os.path.abspath(os.path.join(root, common)))


def index_path(root):
    return os.path.join(root, git(root, "rev-parse", "--git-path", "index"))


def files_tree(root):
    """The files on disk (untracked too, not ignored) as a tree id; the real index is only read."""
    fd, tmp = tempfile.mkstemp(prefix="cine-index-")
    os.close(fd)
    try:
        real = index_path(root)
        if os.path.exists(real):
            shutil.copyfile(real, tmp)
        else:
            os.remove(tmp)
        env = {"GIT_INDEX_FILE": tmp}
        git(root, "add", "-A", "--", ".", env=env)
        return git(root, "write-tree", env=env)
    finally:
        for path in (tmp, tmp + ".lock"):
            if os.path.exists(path):
                os.remove(path)


def entries(root, tree):
    """{path: (mode, blob)} of a tree."""
    out = {}
    for line in git(root, "ls-tree", "-r", "-z", tree, raw=True).decode("utf-8", "surrogateescape").split("\0"):
        if line:
            meta, path = line.split("\t", 1)
            mode, _, blob = meta.split(" ")
            out[path] = (mode, blob)
    return out


def blob_bytes(root, blob):
    return git(root, "cat-file", "blob", blob, raw=True)


def keep_tree(root, ref, tree, parent=None, note="release folder"):
    commit = git(root, "commit-tree", tree, *(["-p", parent] if parent else []), "-m", note)
    git(root, "update-ref", ref, commit)
    return commit


def digest(path):
    """A file's or folder's content as one id, None when it isn't there."""
    if os.path.isdir(path):
        return "|".join("%s:%s" % (n, digest(os.path.join(path, n))) for n in sorted(os.listdir(path)))
    if not os.path.exists(path):
        return None
    with open(path, "rb") as f:
        return hashlib.sha1(f.read()).hexdigest()


def copy_any(src, dst):
    if os.path.isdir(src):
        shutil.copytree(src, dst, dirs_exist_ok=True)
    elif os.path.exists(src):
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(src, dst)


# --- the record of the open release -----------------------------------------

def state_path(root):
    return os.path.join(root, CACHE, "release-folder.json")


def read_state(root):
    try:
        with open(state_path(root), encoding="utf-8") as f:
            return json.load(f)
    except OSError:
        raise Stop("no release folder is open")


def write_state(root, state):
    os.makedirs(os.path.dirname(state_path(root)), exist_ok=True)
    tmp = state_path(root) + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(state, f, indent=1)
    os.replace(tmp, state_path(root))


def on_main(root):
    if git(root, "symbolic-ref", "-q", "HEAD", ok=None) != "refs/heads/main":
        raise Stop("the main folder isn't on main")
    for name in ("MERGE_HEAD", "CHERRY_PICK_HEAD", "rebase-merge", "rebase-apply"):
        if os.path.exists(os.path.join(root, git(root, "rev-parse", "--git-path", name))):
            raise Stop("a merge or rebase is going on in the main folder (%s)" % name)


# --- start -------------------------------------------------------------------

def start(root, version):
    if os.path.exists(state_path(root)):
        raise Stop("a release folder is already open (%s): land or drop it first" % read_state(root)["version"])
    on_main(root)
    folder, branch = os.path.join(root, FOLDER), "release/" + version
    # (An empty one, left by a remove that couldn't take the folder itself (v2.1.83): git adds the worktree into it.)
    if os.path.exists(folder) and not (os.path.isdir(folder) and not os.listdir(folder)):
        raise Stop("%s is there with no record of a release: look at it first" % folder)
    if rev(root, "refs/heads/" + branch):
        raise Stop("the branch %s is already there: look at it first" % branch)
    if git(root, "tag", "--list", version):
        raise Stop("%s is already tagged" % version)
    base = rev(root, "HEAD")
    git(root, "worktree", "add", "--no-checkout", "-b", branch, folder, base)
    try:
        git(folder, "read-tree", base)
        listed = git(root, "ls-files", "-c", "-o", "--exclude-standard", "-z", raw=True)
        paths = sorted(p for p in set(listed.decode("utf-8", "surrogateescape").split("\0")) if p)
        for d in {os.path.dirname(p) for p in paths}:
            os.makedirs(os.path.join(folder, d), exist_ok=True)

        def one(path):
            try:
                shutil.copy2(os.path.join(root, path), os.path.join(folder, path))
            except FileNotFoundError:  # (deleted here, not committed yet: deleted there too)
                pass
        with ThreadPoolExecutor(8) as pool:
            list(pool.map(one, paths))
        for path in IGNORED:
            copy_any(os.path.join(root, path), os.path.join(folder, path))
        notes = {}
        for name in NOTES:
            src = os.path.join(root, CACHE, name)
            notes[name] = digest(src)
            copy_any(src, os.path.join(folder, CACHE, name))
        os.makedirs(os.path.join(folder, CACHE), exist_ok=True)
        # Git-ignored and written by the settings page checks, which don't make it (v2.1.81: nine failed for it).
        os.makedirs(os.path.join(folder, "Tools", "style-lab", "out"), exist_ok=True)
        with open(os.path.join(folder, CACHE, "runs-at"), "w", encoding="utf-8") as f:
            f.write(os.path.join(root, CACHE, "runs"))
        # (The tree of the copy itself, not of the main folder: an edit made here meanwhile is then a later one.)
        tree = files_tree(folder)
        frozen = keep_tree(root, "refs/release-folder/" + version, tree, base, "release folder %s" % version)
    except BaseException:
        git(root, "worktree", "remove", "--force", folder, ok=None)
        git(root, "branch", "-D", branch, ok=None)
        raise
    git(root, "update-ref", "refs/release-folder/%s-original" % version, frozen)
    for ref in git(root, "for-each-ref", "--format=%(refname)", "refs/release-backup").split():
        git(root, "update-ref", "-d", ref)
    shutil.rmtree(os.path.join(root, CACHE, "release-merge"), ignore_errors=True)
    write_state(root, {"version": version, "folder": folder, "branch": branch, "base": base, "frozen": frozen,
                       "original": frozen, "notes": notes})
    print("release folder: %s\nbranch %s at %s, %d files copied" % (folder, branch, base[:8], len(paths)))


# --- the merge ----------------------------------------------------------------

class Merge:
    """What base -> theirs changed, put onto ours; every argument is a tree."""

    def __init__(self, root, stage, base, ours, theirs, choose, last=None, instead=None):
        self.root, self.stage, self.choose = root, stage, choose
        self.dir = os.path.join(root, CACHE, "release-merge", stage)
        self.changes, self.merged, self.conflicts, self.kept = {}, [], {}, []
        b, o, t = entries(root, base), entries(root, ours), entries(root, theirs)
        self.ours, self.theirs = o, t
        try:
            with open(os.path.join(self.dir, "conflicts.json"), encoding="utf-8") as f:
                self.asked = json.load(f)
        except OSError:
            self.asked = {}
        for path in sorted(p for p in set(b) | set(t) if b.get(p) != t.get(p)):
            was, here, there = b.get(path), o.get(path), t.get(path)
            if last is not None and there == last.get(path):
                self.kept.append(path)  # (left out of the release: back as committed, or not there at all)
            elif here == there:
                pass
            elif here == was:
                self.changes[path] = there
            elif instead and path in instead:
                self.changes[path] = instead[path]
            else:
                self.both(path, was, here, there)

    def both(self, path, was, here, there):
        if path in self.choose["main"]:
            return
        if path in self.choose["release"]:
            self.changes[path] = there
            return
        ids = [e and e[1] for e in (was, here, there)]
        file = os.path.join(self.dir, *path.split("/"))
        if self.asked.get(path) == ids and os.path.isfile(file):
            with open(file, "rb") as f:
                text = f.read()
            if not any(l.startswith((b"<<<<<<< ", b">>>>>>> ")) for l in text.splitlines()):
                blob = git(self.root, "hash-object", "-w", "--stdin", data=text.replace(b"\r\n", b"\n"))
                self.changes[path] = (there[0], blob)
                self.merged.append(path)
                return
            self.conflicts[path] = (ids, text)
            return
        if not here or not there:
            self.conflicts[path] = (ids, None)
            return
        with tempfile.TemporaryDirectory(prefix="cine-merge-") as tmp:
            names = []
            for name, entry in (("main", here), ("before", was), ("release", there)):
                names.append(os.path.join(tmp, name))
                with open(names[-1], "wb") as f:
                    f.write(blob_bytes(self.root, entry[1]) if entry else b"")
            r = subprocess.run(["git", "merge-file", "-p", "--diff3", "-L", "main folder", "-L", "before",
                                "-L", "release"] + names, cwd=tmp, capture_output=True)
        if r.returncode == 0:
            self.changes[path] = (there[0], git(self.root, "hash-object", "-w", "--stdin", data=r.stdout))
            self.merged.append(path)
        else:
            self.conflicts[path] = (ids, r.stdout if r.returncode < 128 else None)

    def write_conflicts(self):
        os.makedirs(self.dir, exist_ok=True)
        for path, (_, text) in self.conflicts.items():
            if text is not None:
                file = os.path.join(self.dir, *path.split("/"))
                os.makedirs(os.path.dirname(file), exist_ok=True)
                with open(file, "wb") as f:
                    f.write(text)
        with open(os.path.join(self.dir, "conflicts.json"), "w", encoding="utf-8") as f:
            json.dump(dict(self.asked, **{p: c[0] for p, c in self.conflicts.items()}), f, indent=1)


def stop_on_conflicts(merges):
    lines = []
    for m in merges:
        if m.conflicts:
            m.write_conflicts()
            what = "files" if m.stage == "files" else "commits made on main meanwhile"
            for path, (_, text) in sorted(m.conflicts.items()):
                lines.append("  CONFLICT (%s) %s: %s" % (what, path, (
                    "edit %s" % os.path.join(m.dir, *path.split("/")).replace("\\", "/")) if text is not None else
                    "deleted on one side, or not text: --take-main or --take-release"))
    if lines:
        raise Stop("both sides changed the same lines; nothing was written:\n%s\nThen the same command again."
                   % "\n".join(lines))


def write_files(root, folder, m):
    """m's changes into the main folder's files: all of them checked first, then written."""
    now = entries(root, files_tree(root))
    moved = [p for p in m.changes if now.get(p) != m.ours.get(p)]
    if moved:
        raise Stop("edited while merging, nothing was written; run it again: %s" % ", ".join(moved[:10]))
    if m.stage != "files":
        raise Stop("internal: not the files' merge")
    for path, entry in sorted(m.changes.items()):
        file = os.path.join(root, *path.split("/"))
        if entry is None:
            if os.path.exists(file):
                os.remove(file)
            continue
        there = os.path.join(folder, *path.split("/"))
        old = None
        if os.path.exists(file):
            with open(file, "rb") as f:
                old = f.read()
        if entry == m.theirs.get(path) and os.path.exists(there):
            with open(there, "rb") as f:  # (as it is there: line endings too)
                new = f.read()
        else:
            new = blob_bytes(root, entry[1])
            if old and b"\r\n" in old and b"\r\n" not in new:
                new = new.replace(b"\n", b"\r\n")
        os.makedirs(os.path.dirname(file), exist_ok=True)
        tmp = file + ".cine-new.tmp"
        with open(tmp, "wb") as f:
            f.write(new)
        os.replace(tmp, file)


def backup(root, version, files, index):
    head = rev(root, "HEAD")
    ref = "refs/release-backup/%s/" % version
    keep_tree(root, ref + "files", files, head, "files before the release came back")
    keep_tree(root, ref + "index", index, head, "index before the release came back")
    git(root, "update-ref", ref + "main", head)


def files_merge(root, state, choose, theirs=None):
    return Merge(root, "files", state["frozen"], files_tree(root), theirs or files_tree(state["folder"]), choose,
                 last=LastCommit(entries(root, state["base"]), entries(root, state["original"])))


class LastCommit:
    """For the left-out rule: a file's entry in the last commit, when the copy was made with it changed. A file
    that wasn't changed then can't be left out: putting it back is the release taking its own fix out again."""

    def __init__(self, base, frozen):
        self.base, self.frozen = base, frozen

    def get(self, path):
        if self.frozen.get(path) == self.base.get(path):
            return "never"
        return self.base.get(path)


def say_files(m):
    print("into the main folder: %d files (%d of them merged with edits made here)"
          % (len(m.changes), len(m.merged)))
    for path in m.merged:
        print("  MERGED %s" % path)
    for path in m.kept:
        print("  LEFT OUT of the release, unchanged here: %s" % path)


def bring(root, choose):
    state = read_state(root)
    on_main(root)
    theirs = files_tree(state["folder"])
    m = files_merge(root, state, choose, theirs)
    stop_on_conflicts([m])
    if m.changes:
        backup(root, state["version"], files_of(root, m), git(root, "write-tree"))
        write_files(root, state["folder"], m)
    # (What's here now is where the next bring or land starts from.)
    state["frozen"] = keep_tree(root, "refs/release-folder/" + state["version"], theirs, state["base"])
    write_state(root, state)
    say_files(m)


def files_of(root, m):
    """The tree m merged onto."""
    fd, tmp = tempfile.mkstemp(prefix="cine-index-")
    os.close(fd)
    os.remove(tmp)
    try:
        env = {"GIT_INDEX_FILE": tmp}
        put_entries(root, m.ours, env)
        return git(root, "write-tree", env=env)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)


def put_entries(root, changes, env):
    zero = "0" * 40
    lines = ["%s %s\t%s" % (e[0], e[1], p) if e else "0 %s\t%s" % (zero, p) for p, e in changes.items()]
    git(root, "update-index", "-z", "--index-info", env=env,
        data=("\0".join(lines) + "\0").encode("utf-8", "surrogateescape") if lines else b"")


def tree_with(root, tree, changes):
    fd, tmp = tempfile.mkstemp(prefix="cine-index-")
    os.close(fd)
    os.remove(tmp)
    try:
        env = {"GIT_INDEX_FILE": tmp}
        git(root, "read-tree", tree, env=env)
        put_entries(root, changes, env)
        return git(root, "write-tree", env=env)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)


def land(root, choose, pushed=True):
    state = read_state(root)
    on_main(root)
    version, folder = state["version"], state["folder"]
    tip, head = rev(root, "refs/heads/" + state["branch"]), rev(root, "HEAD")
    if git(root, "tag", "--list", version) == "" or rev(root, version) != tip:
        raise Stop("%s isn't tagged at %s yet" % (version, state["branch"]))
    if pushed:
        remote = rev(root, "refs/remotes/origin/main")
        if not remote or subprocess.run(["git", "merge-base", "--is-ancestor", tip, remote], cwd=root).returncode:
            raise Stop("%s isn't pushed yet: land comes after the push" % version)

    theirs = files_tree(folder)
    m = files_merge(root, state, choose, theirs)
    merges, new = [m], tip
    if subprocess.run(["git", "merge-base", "--is-ancestor", head, tip], cwd=root).returncode:
        # Commits were made on main meanwhile. A file wholly committed there is merged as the file here is.
        there = entries(root, head)
        whole = {p: e for p, e in m.changes.items() if there.get(p) == m.ours.get(p)}
        c = Merge(root, "commits", git(root, "merge-base", head, tip), head, tip, choose, instead=whole)
        merges.append(c)
        new = None
    stop_on_conflicts(merges)

    index = git(root, "write-tree")
    if new is None:
        tree = tree_with(root, head, merges[1].changes)
        new = git(root, "commit-tree", tree, "-p", head, "-p", tip, "-m", "Merge %s into main" % version)
    # What another session had staged stays staged, unless the release has it (or a later version of it).
    staged = Merge(root, "staged", head, new, index, {"main": (), "release": ()})
    new_index = tree_with(root, new, staged.changes)

    backup(root, version, files_of(root, m), index)
    write_files(root, folder, m)
    state["frozen"] = keep_tree(root, "refs/release-folder/" + version, theirs, state["base"])
    write_state(root, state)
    git(root, "update-ref", "-m", "land %s" % version, "refs/heads/main", new, head)
    if git(root, "write-tree") != index:
        print("NOTE: something was staged while landing; the index was left alone: check git status")
    else:
        git(root, "read-tree", new_index)
        git(root, "update-index", "-q", "--refresh", ok=None)
    say_files(m)
    print("main: %s -> %s%s" % (head[:8], new[:8], "" if new == tip else " (a merge: main had commits of its own)"))
    notes_back(root, state)
    remove(root, state)


def notes_back(root, state):
    for name, was in state["notes"].items():
        here, there = os.path.join(root, CACHE, name), os.path.join(state["folder"], CACHE, name)
        if name == "releases":  # (one log per release: only this one's)
            name = os.path.join(name, state["version"] + ".log")
            here, there = os.path.join(root, CACHE, name), os.path.join(state["folder"], CACHE, name)
            was = digest(here)
        if digest(here) == was:
            copy_any(there, here)
    copy_any(os.path.join(state["folder"], "Release"), os.path.join(root, "Release"))


def remove(root, state):
    """The folder and its branch away. Everything in it is here by now, or was given up."""
    r = subprocess.run(["git", "worktree", "remove", "--force", state["folder"]], cwd=root, capture_output=True)
    if r.returncode and os.path.exists(state["folder"]):
        print("NOTE: the release folder is still there (a file in it is open?): %s\n"
              "      later: git worktree remove --force %s" % (r.stderr.decode("utf-8", "replace").strip(), FOLDER))
    else:
        git(root, "branch", "-D", state["branch"], ok=None)
    for ref in (state["version"], state["version"] + "-original"):
        git(root, "update-ref", "-d", "refs/release-folder/" + ref, ok=None)
    shutil.rmtree(os.path.join(root, CACHE, "release-merge"), ignore_errors=True)
    os.remove(state_path(root))


def drop(root):
    state = read_state(root)
    m = files_merge(root, state, {"main": (), "release": ()})
    if m.changes or m.conflicts:
        raise Stop("the release folder has %d changes the main folder doesn't: bring them first"
                   % (len(m.changes) + len(m.conflicts)))
    tip = rev(root, "refs/heads/" + state["branch"])
    if tip and tip != state["base"]:
        git(root, "update-ref", "refs/release-backup/%s/commits" % state["version"], tip)
        print("its commits are kept as refs/release-backup/%s/commits" % state["version"])
    notes_back(root, state)
    remove(root, state)
    print("release folder removed; the main folder wasn't touched")


def status(root):
    state = read_state(root)
    tip = rev(root, "refs/heads/" + state["branch"])
    print("%s: %s, %s commits of its own; main has %s new since" % (
        state["version"], state["folder"], git(root, "rev-list", "--count", state["base"] + ".." + tip),
        git(root, "rev-list", "--count", state["base"] + "..HEAD")))
    m = files_merge(root, state, {"main": (), "release": ()})
    say_files(m)
    for path in m.conflicts:
        print("  CONFLICT %s" % path)


# --- selftest -------------------------------------------------------------------

class Repo:
    """A throwaway main folder with an origin, some work committed, some staged, some not."""

    def __init__(self, top):
        self.origin, self.root = os.path.join(top, "origin.git"), os.path.join(top, "main")
        subprocess.run(["git", "init", "-q", "--bare", self.origin], check=True, capture_output=True)
        subprocess.run(["git", "init", "-q", self.root], check=True, capture_output=True)
        self.g("symbolic-ref", "HEAD", "refs/heads/main")
        for k, v in (("user.name", "Player"), ("user.email", "player@example.com"), ("core.autocrlf", "true"),
                     ("core.hooksPath", "no-hooks")):
            self.g("config", k, v)
        self.g("remote", "add", "origin", self.origin)
        self.lines = ["line %d" % i for i in range(1, 41)]
        self.put(".gitignore", "Tools/.cache/\nRelease/\n.claude/worktrees/\n")
        for name in ("a.lua", "b.lua", "c.lua", "gone.lua", "left.lua"):
            self.put(name, self.text())
        self.put("crlf.lua", self.text().replace("\n", "\r\n"))
        self.put("art.tga", b"\0\1\2art")
        self.g("add", "-A")
        self.g("commit", "-qm", "first")
        self.g("push", "-q", "origin", "main")
        self.put("a.lua", self.text({5: "a uncommitted"}))
        self.put("left.lua", self.text({5: "half done"}))
        self.put("scratch.txt", "scratch\n")
        self.put("new.lua", "new file\n")
        self.put("b.lua", self.text({5: "b staged"}))
        self.g("add", "b.lua")
        start(self.root, "v1.0.1")
        self.folder = os.path.join(self.root, FOLDER)

    def g(self, *a, at=None):
        return git(at or self.root, *a)

    def text(self, edits=None):
        return "\n".join((edits or {}).get(i, l) for i, l in enumerate(self.lines, 1)) + "\n"

    def put(self, name, text, there=False):
        path = os.path.join(self.folder if there else self.root, *name.split("/"))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(text if isinstance(text, bytes) else text.encode())

    def get(self, name, there=False):
        path = os.path.join(self.folder if there else self.root, *name.split("/"))
        if not os.path.exists(path):
            return None
        with open(path, "rb") as f:
            return f.read().decode("latin-1")

    def release(self, *names, push=True):
        """Commit the release (all but left.lua and scratch.txt), tag and push it from its folder."""
        self.g("add", *(names or ("a.lua", "b.lua", "new.lua")), at=self.folder)
        self.g("commit", "-qm", "the release", at=self.folder)
        self.g("tag", "-a", "v1.0.1", "-m", "v1.0.1", at=self.folder)
        if push:
            self.g("push", "-q", "--atomic", "origin", "release/v1.0.1:main", "v1.0.1", at=self.folder)
        return rev(self.root, "refs/heads/release/v1.0.1")

    def dirty(self):
        out = git(self.root, "status", "--porcelain", raw=True).decode()
        return sorted(l for l in out.splitlines() if l)

    def land(self, main=(), release=()):
        land(self.root, {"main": main, "release": release})


def refused(call, word):
    try:
        call()
    except Stop as e:
        return word in str(e)
    return False


def t_quiet(r):
    """Nothing happened on main meanwhile."""
    before = (r.dirty(), r.g("write-tree"))
    yield "start leaves the main folder and its index alone", before[0] == [
        " M a.lua", " M left.lua", "?? new.lua", "?? scratch.txt", "M  b.lua"] and "b staged" in r.g("show", ":b.lua")
    yield "the copy is byte for byte, uncommitted work in it", all(
        r.get(n) == r.get(n, True) for n in ("a.lua", "crlf.lua", "new.lua", "scratch.txt", "art.tga"))
    yield "a second start is refused", refused(lambda: start(r.root, "v1.0.2"), "already open")
    r.put("c.lua", r.text({9: "release fix"}), True)
    r.put("crlf.lua", r.text({9: "release fix"}).replace("\n", "\r\n"), True)
    r.put("art.tga", b"\0\1\2new art", True)
    r.put("fixnew.lua", "made by the release\n", True)
    os.remove(os.path.join(r.folder, "gone.lua"))
    yield "drop refuses to lose the release's changes", refused(lambda: drop(r.root), "bring them first")
    yield "land refuses before the tag", refused(r.land, "isn't tagged")
    tip = r.release("a.lua", "b.lua", "new.lua", "c.lua", "crlf.lua", "art.tga", "fixnew.lua", "gone.lua", push=False)
    yield "land refuses before the push", refused(r.land, "isn't pushed")
    r.g("push", "-q", "--atomic", "origin", "release/v1.0.1:main", "v1.0.1", at=r.folder)
    r.land()
    yield "main is the release's own commit, no merge", rev(r.root, "HEAD") == tip == rev(r.root, "origin/main")
    yield "only what the release left out is still uncommitted", r.dirty() == [" M left.lua", "?? scratch.txt"]
    yield "fixes, a new file, a deleted one and a picture came over", (
        "release fix" in r.get("c.lua") and r.get("fixnew.lua") and r.get("gone.lua") is None
        and r.get("art.tga").endswith("new art"))
    yield "line endings kept", "release fix\r\n" in r.get("crlf.lua") and "\r" not in r.get("c.lua")
    yield "folder, branch and record are gone", not os.path.exists(r.folder) and not rev(
        r.root, "refs/heads/release/v1.0.1") and not os.path.exists(state_path(r.root))


def t_edits(r):
    """Edits here meanwhile, some in files the release fixed."""
    r.put("c.lua", r.text({9: "release fix"}), True)
    r.put("crlf.lua", r.text({9: "release fix"}).replace("\n", "\r\n"), True)
    r.release("a.lua", "b.lua", "new.lua", "c.lua", "crlf.lua")
    r.put("a.lua", r.text({5: "a uncommitted", 30: "a later"}))
    r.put("c.lua", r.text({30: "c later"}))
    r.put("crlf.lua", r.text({30: "crlf later"}).replace("\n", "\r\n"))
    r.put("later.lua", "begun during the release\n")
    os.remove(os.path.join(r.root, "gone.lua"))
    r.land()
    yield "both sides' edits in one file", r.get("c.lua") == r.text({9: "release fix", 30: "c later"})
    yield "the same in a CRLF file", r.get("crlf.lua") == r.text(
        {9: "release fix", 30: "crlf later"}).replace("\n", "\r\n")
    yield "later work is what's uncommitted, no more", r.dirty() == [
        " D gone.lua", " M a.lua", " M c.lua", " M crlf.lua", " M left.lua", "?? later.lua", "?? scratch.txt"]
    diff = [l for l in r.g("diff", "-U0", "a.lua").splitlines() if l[:1] in "+-" and l[:3] not in ("+++", "---")]
    yield "a.lua's diff is the later edit alone", diff == ["-line 30", "+a later"]
    yield "the files before are kept", "c later" in r.g("show", "refs/release-backup/v1.0.1/files:c.lua") and (
        "release fix" not in r.g("show", "refs/release-backup/v1.0.1/files:c.lua"))


def t_conflict(r):
    """The same line on both sides, a picture on both sides, a file deleted here."""
    r.put("c.lua", r.text({9: "release fix"}), True)
    r.put("b.lua", r.text({5: "b staged", 20: "clean fix"}), True)
    r.put("art.tga", b"\0\1\2theirs", True)
    r.put("gone.lua", r.text({3: "fixed"}), True)
    r.release("a.lua", "b.lua", "new.lua", "c.lua", "art.tga", "gone.lua")
    r.put("c.lua", r.text({9: "my edit"}))
    r.put("art.tga", b"\0\1\2mine")
    os.remove(os.path.join(r.root, "gone.lua"))
    before = (r.dirty(), files_tree(r.root), r.g("write-tree"), rev(r.root, "HEAD"))
    yield "conflicts are refused", refused(r.land, "c.lua")
    yield "and nothing at all was written", before == (
        r.dirty(), files_tree(r.root), r.g("write-tree"), rev(r.root, "HEAD"))
    marked = os.path.join(CACHE, "release-merge", "files", "c.lua").replace("\\", "/")
    yield "the marked file shows both", "my edit" in r.get(marked) and "release fix" in r.get(marked)
    yield "marks still in it: refused again", refused(lambda: r.land(main=("art.tga", "gone.lua")), "c.lua")
    r.put(marked, r.text({9: "both of them"}))
    r.put("c.lua", r.text({9: "my edit", 33: "and another"}))
    yield "edited here since: the old answer isn't used", refused(
        lambda: r.land(main=("art.tga", "gone.lua")), "c.lua")
    r.put(marked, r.text({9: "both of them", 33: "and another"}))
    r.land(main=("art.tga",), release=("gone.lua",))
    yield "settled: the edited file, mine, the release's", (
        r.get("c.lua") == r.text({9: "both of them", 33: "and another"}) and r.get("art.tga").endswith("mine")
        and "fixed" in r.get("gone.lua") and "clean fix" in r.get("b.lua"))


def t_commits(r):
    """Commits on main meanwhile: new work, and work that was already in the copy."""
    r.put("c.lua", r.text({9: "release fix"}), True)
    r.put("a.lua", r.text({5: "a uncommitted", 6: "release fix"}), True)
    tip = r.release("a.lua", "b.lua", "new.lua", "c.lua")
    r.put("later.lua", "later\n")
    r.g("add", "later.lua")
    r.g("commit", "-qm", "later", "--", "later.lua")
    r.put("a.lua", r.text({5: "a uncommitted", 30: "a later"}))  # (the copy's work, committed here as well)
    r.g("commit", "-qm", "a again", "--", "a.lua")
    mine = rev(r.root, "HEAD")
    r.put("c.lua", r.text({30: "c later"}))
    r.land()
    yield "a merge of both, the release's commit second", r.g("log", "-1", "--format=%P").split() == [mine, tip]
    yield "nothing committed is lost", r.g("show", "HEAD:a.lua") + "\n" == r.text(
        {5: "a uncommitted", 6: "release fix", 30: "a later"}) and r.g("show", "HEAD:later.lua") == "later" and (
        "release fix" in r.g("show", "HEAD:c.lua") and "b staged" in r.g("show", "HEAD:b.lua"))
    yield "uncommitted: only what was", r.dirty() == [" M c.lua", " M left.lua", "?? scratch.txt"]
    yield "main can be pushed on top", r.g("push", "origin", "main") is not None and rev(
        r.root, "origin/main") == rev(r.root, "HEAD")


def t_commit_conflict(r):
    """A commit on main in the lines the release fixed, with more of that file uncommitted."""
    r.put("c.lua", r.text({9: "release fix"}), True)
    r.release("a.lua", "b.lua", "new.lua", "c.lua")
    r.put("c.lua", r.text({9: "my commit"}))
    r.g("commit", "-qm", "mine", "--", "c.lua")
    r.put("c.lua", r.text({9: "my commit", 30: "more"}))
    head = rev(r.root, "HEAD")
    yield "asked for the file and for the commit", refused(r.land, "(commits made on main meanwhile) c.lua") and (
        rev(r.root, "HEAD") == head)
    r.put("Tools/.cache/release-merge/files/c.lua", r.text({9: "both", 30: "more"}))
    r.put("Tools/.cache/release-merge/commits/c.lua", r.text({9: "both"}))
    r.land()
    yield "each settled as edited", r.get("c.lua") == r.text({9: "both", 30: "more"}) and (
        r.g("show", "HEAD:c.lua") + "\n" == r.text({9: "both"}))


def t_staged(r):
    """Staged here: the copy's own work, and something staged since."""
    r.release()
    r.put("c.lua", r.text({30: "staged since"}))
    r.g("add", "c.lua")
    r.land()
    yield "work the release has isn't staged any more; later work still is", r.dirty() == [
        " M left.lua", "?? scratch.txt", "M  c.lua"]


def t_bring(r):
    """A fix tried here before the release ends, then the landing; a file left out by putting it back."""
    r.put("c.lua", r.text({9: "release fix"}), True)
    r.put("left.lua", r.text(), True)
    os.remove(os.path.join(r.folder, "scratch.txt"))
    head = rev(r.root, "HEAD")
    bring(r.root, {"main": (), "release": ()})
    yield "bring: the fix is here, no commit, nothing left out is lost", (
        "release fix" in r.get("c.lua") and rev(r.root, "HEAD") == head and "half done" in r.get("left.lua")
        and r.get("scratch.txt") == "scratch\n")
    r.put("c.lua", r.text({9: "release fix", 30: "after the try"}))
    r.put("c.lua", r.text({9: "release fix, better"}), True)
    r.put("b.lua", r.text({5: "b staged", 7: "tried"}), True)
    r.put("gone.lua", r.text({7: "tried"}), True)
    bring(r.root, {"main": (), "release": ()})
    r.put("gone.lua", r.text(), True)
    r.release("a.lua", "b.lua", "new.lua", "c.lua")
    r.land()
    yield "then land brings only what came after", r.get("c.lua") == r.text(
        {9: "release fix, better", 30: "after the try"}) and "tried" not in r.get("gone.lua") and r.dirty() == [
        " M c.lua", " M left.lua", "?? scratch.txt"]


def t_github_down(r):
    """Tagged, never pushed: the zip was uploaded by hand."""
    land_it = lambda: land(r.root, {"main": (), "release": ()}, pushed=False)
    yield "not even tagged: refused", refused(land_it, "isn't tagged")
    tip = r.release(push=False)
    r.put("Release/Cinematic-v1.0.1.zip", b"zip", True)
    land_it()
    yield "landed without the push, the zip kept", rev(r.root, "HEAD") == tip and (
        r.get("Release/Cinematic-v1.0.1.zip") == "zip")


def t_drop(r):
    """A release given up."""
    r.put("c.lua", r.text({9: "release fix"}), True)
    r.g("add", "c.lua", at=r.folder)
    r.g("commit", "-qm", "never went out", at=r.folder)
    bring(r.root, {"main": (), "release": ()})
    before = files_tree(r.root)
    drop(r.root)
    yield "dropped: files kept, folder gone, its commits kept aside", (
        files_tree(r.root) == before and not os.path.exists(r.folder)
        and rev(r.root, "refs/release-backup/v1.0.1/commits") is not None)
    start(r.root, "v1.0.1")
    yield "and another can start", os.path.exists(r.folder)
    drop(r.root)
    os.makedirs(r.folder)
    start(r.root, "v1.0.1")
    yield "in an empty folder left behind too", os.path.exists(os.path.join(r.folder, "c.lua"))
    drop(r.root)
    os.makedirs(r.folder)
    with open(os.path.join(r.folder, "mine.txt"), "w") as f:
        f.write("mine")
    yield "a folder with a file in it stops it, the file kept", refused(
        lambda: start(r.root, "v1.0.1"), "no record") and os.path.exists(os.path.join(r.folder, "mine.txt"))


def selftest():
    import contextlib
    import io
    tests = [f for n, f in sorted(globals().items()) if n.startswith("t_")]
    top = tempfile.mkdtemp(prefix="cine-release-folder-")

    def one(test):
        rows = []
        try:
            os.makedirs(os.path.join(top, test.__name__))
            for name, good in test(Repo(os.path.join(top, test.__name__))):
                rows.append((bool(good), name))
        except Exception as e:  # (a crash is a FAIL of that test, the others go on)
            import traceback
            rows.append((False, "stopped: %s %s" % (e, traceback.format_exc()[-700:])))
        return test, rows
    out = io.StringIO()
    try:
        with contextlib.redirect_stdout(out), ThreadPoolExecutor(4) as pool:
            done = list(pool.map(one, tests))
    finally:
        def writable(call, path, _):  # (git's objects are read-only on Windows)
            os.chmod(path, 0o700)
            call(path)
        shutil.rmtree(top, onerror=writable)
    failed = total = 0
    for test, rows in done:
        for good, name in rows:
            total, failed = total + 1, failed + (not good)
            print("%s %s: %s" % ("PASS" if good else "FAIL", test.__name__[2:], name))
    print("release-folder selftest: %d checks, %d fail" % (total, failed))
    return 1 if failed else 0


def main():
    args, choose, plain = sys.argv[1:], {"main": [], "release": []}, []
    pushed = "--not-pushed" not in args
    args = [a for a in args if a != "--not-pushed"]
    while args:
        a = args.pop(0)
        if a in ("--take-main", "--take-release") and args:
            choose[a[7:]].append(args.pop(0).replace("\\", "/"))
        else:
            plain.append(a)
    if plain == ["selftest"]:
        return selftest()
    try:
        root = main_root(HERE)
        if len(plain) == 2 and plain[0] == "start":
            start(root, plain[1])
        elif plain == ["bring"]:
            bring(root, choose)
        elif plain == ["land"]:
            land(root, choose, pushed)
        elif plain in (["drop"], ["status"]):
            {"drop": drop, "status": status}[plain[0]](root)
        else:
            print(__doc__)
            return 2
    except Stop as e:
        print("release-folder: %s" % e)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
