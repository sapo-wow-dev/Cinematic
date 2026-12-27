"""Switch against reload, PASS or FAIL: changes settings in the simulated game and looks for what a fresh
login on the same settings has otherwise (Tools/offline/switchreload.lua). From the repo root:

    python -I Tools/offline/switchreload.py [forever|retail]   the release check's share
    python -I Tools/offline/switchreload.py --full             every change, on both profiles
    python -I Tools/offline/switchreload.py --selftest         this file's own checks, no game

    --jobs N         pieces at once (3)
    --mode M         settings (the checkboxes) or values (sliders, lists, picks): only that one
    --profile P      only that profile ("Cinema", "Blank Slate+forge")
    --words a,b      only the changes with one of these in their id or page
    --broken         each change written with nothing refreshed, the mistake this looks for: must FAIL
                     (each is first made alone to see what it writes: give it --words)
    --out DIR        every piece's whole output, a file each

A long run of it dies at random (heap corruption in the Lua process, cause not known; the same changes pass
run again), so it goes in pieces, each a process of its own, going on after the last finished batch when one
dies. A batch counts as finished only by its "N-M done" line. One that never finishes is named and FAILs.
It runs on a copy of the code as it was at the start: a file changed between the two logins read as a bug.
Exit 1 on a FAIL. Last: the known false alarms (KNOWN in the .lua) that didn't show, to take off the list.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LUA = "Tools/offline/switchreload.lua"
PROFILES = ("Blank Slate+forge", "Cinema")
PIECE = 150   # changes a process: 5 batches, so a crash costs little
TRIES = 3     # times one batch may die before it's named as never finished
STUCK = 900   # seconds a piece may take
# What a release runs: about half the changes on one profile, where the real finds so far were (the looks, the
# HUD's and nameplates' switches). --full is the rest.
SHORT = [("settings", "Blank Slate+forge", "style,nameplates,hud,cinemode,interface recolor,tooltips,duel vision"),
         ("values", "Blank Slate+forge", "style")]
CODE = ROOT   # where the pieces run (the copy's folder)
ART = (".tga", ".blp", ".png", ".jpg", ".ogg", ".mp3", ".wav", ".ttf", ".psd", ".zip", ".docx", ".pdf")
# (A change the planted break always shows with, on both clients.)
# (stylexx: a page is only drawn with "style" among the words; it names no setting itself.)
PLANT = ("brokenvalues", "Blank Slate+forge", "stylexx,uftexture")


def freeze():
    """A copy of the repo's files, uncommitted ones too, without the art and sounds."""
    folder = tempfile.mkdtemp(prefix="cine-switchreload-")
    names = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", "-z"], cwd=ROOT, stdout=subprocess.PIPE,
                           check=True).stdout.decode("utf-8").split("\0")
    for name in names:
        source = os.path.join(ROOT, name)
        if name and not name.lower().endswith(ART) and not name.startswith((".claude/", "Logs/")) and os.path.isfile(source):
            target = os.path.join(folder, name)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copyfile(source, target)
    return folder


def run_lua(client, mode, profile, span, words):
    """One piece: its exit code and output."""
    cmd = [sys.executable, "-I", "Tools/offline/run.py", LUA, client, mode, profile, span] + ([words] if words else [])
    try:
        got = subprocess.run(cmd, cwd=CODE, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             text=True, encoding="utf-8", errors="replace", timeout=STUCK)
        return got.returncode, got.stdout
    except subprocess.TimeoutExpired as e:
        out = e.stdout or b""
        return "stopped after %d s" % STUCK, out.decode("utf-8", "replace") if isinstance(out, bytes) else out


class Part:
    """One client, mode and profile: its changes in pieces, and what came of them."""

    def __init__(self, client, mode, profile, words):
        self.client, self.mode, self.profile, self.words = client, mode, profile, words
        self.name = "%s %s %s%s" % (client, mode, profile, " (%s)" % words if words else "")
        self.total = None
        self.finds, self.missing, self.crashes = [], [], 0
        self.listed, self.here, self.seen = {}, set(), set()
        self.changed = 0
        self.gone = False  # (never got as far as its number of changes)

    def read(self, output):
        """A piece's lines; returns the last change of its last finished batch, or None."""
        done = None
        block = []  # (a batch's finds count once it's finished: its rerun tells them again)
        for line in output.splitlines():
            m = re.match(r"(\d+) changes to try; doing", line)
            if m:
                self.total = int(m.group(1))
            m = re.match(r"KNOWN (\d+) (here|not here|seen)(?: \| (.*))?$", line)
            if m:
                n = int(m.group(1))
                if m.group(2) == "seen":
                    self.seen.add(n)
                else:
                    self.listed[n] = m.group(3)
                    if m.group(2) == "here":
                        self.here.add(n)
            if line.startswith(("FIND ", "TOGETHER ", "DIFF setting")):
                block.append(line)
            m = re.match(r"\d+-(\d+) done$", line)
            if m:
                done = int(m.group(1))
                self.finds += block
                block = []
            m = re.match(r"changes: (\d+) changed their setting", line)
            if m:
                self.changed += int(m.group(1))
        return done, block


LOCK = threading.Lock()


def run_piece(part, at, stop, out, runner):
    """Changes at to stop, going on after each crash."""
    tries = 0
    while not part.gone and at <= min(stop, part.total or stop):
        code, output = runner(part.client, part.mode, part.profile, "%d-%d" % (at, stop), part.words)
        with LOCK:
            done, last = part.read(output)
            if out:
                name = re.sub(r"[^\w-]+", "_", "%s-%d-%d-%d" % (part.name, at, stop, tries)) + ".txt"
                with open(os.path.join(out, name), "w", encoding="utf-8") as f:
                    f.write(output + "\nexit %s\n" % code)
            if done is not None:
                at, tries = done + 1, 0
            if at > min(stop, part.total or stop) or part.total == 0:
                return
            part.crashes += 1
            # (Not even the number of changes: the same counts as a batch that dies.)
            if done is None:
                tries += 1
            if tries >= TRIES:
                part.finds += last
                end = min(at + 29, stop, part.total or stop)
                why = [l for l in output.splitlines() if l.strip()][-1:] or [""]
                part.missing.append("%d-%d (exit %s: %s)" % (at, end, code, why[0][:160]))
                at, tries = end + 1, 0
                if part.total is None:
                    part.gone = True


def run_parts(parts, jobs, out, runner=run_lua):
    """Every part's pieces, jobs at a time. (How many changes a part has is told by its first piece to end:
    the next ones start before that, and one past the end has nothing to do.)"""
    for part in parts:
        part.next = 1

    def Take():
        with LOCK:
            for part in parts:
                limit = jobs * PIECE if part.total is None else part.total
                if not part.gone and part.next <= limit:
                    part.next += PIECE
                    return part, part.next - PIECE
        return None

    def Work():
        while True:
            got = Take()
            if got:
                run_piece(got[0], got[1], got[1] + PIECE - 1, out, runner)
                continue
            # (None to take, but a part's number may still be to come.)
            if all(part.gone or part.total is not None for part in parts) and not Take_left():
                return
            time.sleep(0.05)

    def Take_left():
        with LOCK:
            return any(not part.gone and part.next <= (part.total or 0) for part in parts)
    workers = [threading.Thread(target=Work) for _ in range(jobs)]
    for w in workers:
        w.start()
    for w in workers:
        w.join()


def judge(part):
    """(ok, lines) for a part."""
    heads = [f for f in part.finds if f.startswith("FIND ")]
    lines = []
    if heads:
        lines.append("%d finds not on the known list: read the code, then fix it or list it" % len(heads))
        lines += [f[:400] for f in part.finds[:60]]
    if part.missing:
        lines.append("never finished, so not checked: changes " + "; ".join(part.missing))
    if not part.total:
        lines.append("no changes to try")
    elif not part.changed and not part.missing:
        lines.append("none of the %d changes changed its setting" % part.total)
    return not lines, lines


def main(argv):
    global CODE
    CODE = freeze()
    try:
        return check(argv)
    finally:
        shutil.rmtree(CODE, ignore_errors=True)


def check(argv):
    def value(flag):
        return argv[argv.index(flag) + 1] if flag in argv else None
    clients = [c for c in ("forever", "retail") if c in argv] or ["forever", "retail"]
    jobs, out = int(value("--jobs") or 3), value("--out")
    if out:
        os.makedirs(out, exist_ok=True)
    full, broken, words = "--full" in argv, "--broken" in argv, value("--words")
    picked = full or broken or words or value("--mode") or value("--profile")
    if picked:
        modes = [value("--mode")] if value("--mode") else ["settings", "values"]
        profiles = [value("--profile")] if value("--profile") else list(PROFILES) if full else [PROFILES[0]]
        plan = [(("broken" if m == "settings" else "brokenvalues") if broken else m, p, words)
                for p in profiles for m in modes]
    else:
        plan = SHORT
    failed, began = 0, time.time()
    for client in clients:
        t = time.time()
        parts = [Part(client, mode, profile, which) for mode, profile, which in plan]
        # (A clean run means nothing if a break isn't seen.)
        plant = None if picked else Part(client, *PLANT)
        run_parts(parts + ([plant] if plant else []), jobs, out)
        for part in parts:
            ok, lines = judge(part)
            failed += not ok
            print("%s %s: %s changes, %s tried and took%s" % (
                "PASS" if ok else "FAIL", part.name, part.total, part.changed,
                ", went on after %d crashes" % part.crashes if part.crashes else ""))
            for line in lines:
                print(("FAIL   " if line.startswith("FIND ") else "     ") + line)
        if plant:
            ok = any(f.startswith("FIND ") for f in plant.finds)
            failed += not ok
            print("%s %s: a planted break is found (%s)" % ("PASS" if ok else "FAIL", client, PLANT[2]))
        if not broken:
            for n in sorted(set().union(*(p.here for p in parts)) - set().union(*(p.seen for p in parts))):
                print("NOTE %s: known alarm %d didn't show in this run: %s" % (client, n, parts[0].listed[n][:200]))
            if full:
                for n in sorted(set(parts[0].listed) - set().union(*(p.here for p in parts))):
                    print("NOTE %s: known alarm %d names no change there is: %s" % (client, n, parts[0].listed[n][:200]))
        print("     %s: %.0f s" % (client, time.time() - t))
        sys.stdout.flush()
    print("switch against reload: %s, %.0f s" % ("%d FAILED" % failed if failed else "all passed", time.time() - began))
    return 1 if failed else 0


def selftest():
    """The going on after crashes and the judging, on made-up runs."""
    failed = 0

    def say(name, good):
        nonlocal failed
        failed += not good
        print("%s %s" % ("PASS" if good else "FAIL", name))

    def fake(total, dies=None, find=(), changed=True):
        ran = []

        def runner(client, mode, profile, span, words):
            a, b = (int(x) for x in span.split("-"))
            ran.append(a)
            lines = ["%d changes to try; doing %d to %d" % (total, a, min(b, total)), "KNOWN 1 here | x"]
            for i in range(a, min(b, total) + 1, 30):
                stop = min(i + 29, b, total)
                if i in find:
                    lines += ["FIND setting s%d | k" % i, "DIFF setting s%d | k | a | b" % i]
                if dies and dies(i, ran.count(a), a):
                    return 127, "\n".join(lines)
                lines.append("%d-%d done" % (i, stop))
            lines.append("changes: %d changed their setting, 0 didn't: " % (min(b, total) - a + 1 if changed else 0))
            return 0, "\n".join(lines)
        part = Part("forever", "values", "p", None)
        run_parts([part], 2, None, runner)
        return part, judge(part)[0]
    part, ok = fake(400)
    say("a clean run passes, every change tried", ok and part.changed == 400 and not part.crashes)
    part, ok = fake(400, dies=lambda i, n, a: i == 211 and a != 211)
    say("a piece that dies goes on from its last finished batch", ok and part.crashes == 1)
    part, ok = fake(400, dies=lambda i, n, a: i == 211)
    say("a batch that always dies FAILs and is named, the rest run",
        not ok and len(part.missing) == 1 and part.missing[0].startswith("211-240") and part.changed > 0)
    part, ok = fake(400, dies=lambda i, n, a: True)
    say("one that never gets through a batch FAILs", not ok and part.missing)
    part, ok = fake(400, find=(181,))
    say("a find FAILs", not ok and len(part.finds) == 2)
    part, ok = fake(400, find=(211,), dies=lambda i, n, a: i == 211 and a != 211)
    say("a find of a batch that died is told once", not ok and len(part.finds) == 2)
    part, ok = fake(0)
    say("no changes to try FAILs", not ok)
    part, ok = fake(30, changed=False)
    say("changes that change nothing FAIL", not ok)
    return failed


if __name__ == "__main__":
    sys.exit(1 if (selftest() if "--selftest" in sys.argv else main(sys.argv[1:])) else 0)
