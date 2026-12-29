"""Results of runs on a fixed commit's code (the last release's), kept between
runs so a check doesn't redo them: the audit kit's old-code matrices
(Tools/audit.py) and the upgrade check's old-version loads
(Tools/upgrade-check.py). The last tag's code doesn't change until the next
release, so every prerelease run after the first reuses them.

A key is the commit's id plus everything else the run reads that isn't in
that commit (today's harness and test files, by content, and its arguments):
change any of them and it runs again. Only good runs are kept (a run that
errored or printed nothing runs again next time).

Kept in Tools/.cache/runs (git-ignored, never packaged); entries unused for
30 days are dropped. CINE_NOCACHE=1 runs everything and keeps nothing.
"""
import hashlib
import json
import os
import subprocess
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "Tools", ".cache", "runs")
try:  # (A release's own folder, Tools/release-folder.py, uses the main folder's kept runs: its first run isn't from scratch.)
    with open(os.path.join(ROOT, "Tools", ".cache", "runs-at"), encoding="utf-8") as _f:
        DIR = _f.read().strip() or DIR
except OSError:
    pass
KEEP_SECONDS = 30 * 24 * 3600
_pruned = []


def off():
    return bool(os.environ.get("CINE_NOCACHE"))


def commit(ref):
    """ref's commit id, or None when it isn't one (the working tree, a folder)."""
    if not ref or ref in ("worktree", "staged") or os.path.isdir(ref):
        return None
    out = subprocess.run(["git", "rev-parse", "--verify", "-q", ref + "^{commit}"], cwd=ROOT,
                         capture_output=True, text=True)
    return out.stdout.strip() or None


def key(*parts, files=()):
    h = hashlib.sha256()
    for part in parts:
        h.update(repr(part).encode("utf-8"))
        h.update(b"\0")
    for path in files:
        try:
            with open(path, "rb") as f:
                h.update(f.read())
        except OSError:
            h.update(b"<no file>")
        h.update(b"\0")
    return h.hexdigest()[:40]


def _path(k):
    return os.path.join(DIR, k + ".json")


def get(k):
    if off() or not k:
        return None
    try:
        with open(_path(k), encoding="utf-8") as f:
            value = json.load(f)
        os.utime(_path(k))  # (used: kept another 30 days)
        return value
    except (OSError, ValueError):
        return None


def put(k, value):
    if off() or not k:
        return
    os.makedirs(DIR, exist_ok=True)
    tmp = _path(k) + ".%d-%d.tmp" % (os.getpid(), threading.get_ident())
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(value, f)
    os.replace(tmp, _path(k))
    if not _pruned:
        _pruned.append(True)
        now = time.time()
        for name in os.listdir(DIR):
            path = os.path.join(DIR, name)
            try:
                if now - os.path.getmtime(path) > KEEP_SECONDS:
                    os.remove(path)
            except OSError:
                pass
