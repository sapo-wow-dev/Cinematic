"""Several offline checks, three at a time, instead of a for loop running one
after another (17 h of one week's commands, 2026-12-13). From the repo root:

    python -I Tools/offline/many.py modules reload testkit
    python -I Tools/offline/many.py "welcomeforever retail" "check forever Cinematic.toc"
    python -I Tools/offline/many.py --clients followhud heldpartsmatrix
    python -I Tools/offline/many.py --in <old copy> --in . welcomeforever

Each is a script and its arguments, in quotes when it has any. A bare name is
Tools/offline/<name>.lua.

    --clients      each one twice, with forever and with retail after its name
    --in <folder>  run from this copy of the repo (several: each check in each)
    --at-once <n>  fewer at a time (three is the most, the user's rule)
    --limit <s>    stop a check still running after this long (1800: a few take 13 minutes)
    --all          every check's whole output, not only a failed one's lines

Prints a line per check as it ends, then a failed one's FAIL lines. Whole
outputs are kept in the folder the last line names. Exits 1 if any failed.

Only for checks that don't need each other: one reading what another writes
(modules.lua on, off, back) still goes in order, by hand.

Each run has run.py's 3 GB limit, and a new one waits while the PC has under
4 GB free (other sessions run checks too), so it can't fill the memory. The
three are the whole PC's: every session's many.py, audit.py and reach.py share
them (slot files in the temp folder). A commit's matrices don't queue.
"""
import concurrent.futures
import contextlib
import os
import re
import subprocess
import sys
import tempfile
import threading
import time

MOST = 3
KEEP_FREE = 4 * 2 ** 30
start_lock = threading.Lock()
count_lock = threading.Lock()
print_lock = threading.Lock()
running = [0]


def free_memory():
    """Bytes of memory free on the PC, or None where it can't tell."""
    if sys.platform == "win32":
        import ctypes

        class Status(ctypes.Structure):
            _fields_ = [("size", ctypes.c_ulong), ("load", ctypes.c_ulong)] + [
                (n, ctypes.c_ulonglong) for n in ("total", "free", "a", "b", "c", "d", "e")]
        s = Status()
        s.size = ctypes.sizeof(s)
        return s.free if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(s)) else None
    try:
        with open("/proc/meminfo") as f:
            return int(re.search(r"MemAvailable:\s+(\d+)", f.read()).group(1)) * 1024
    except (OSError, AttributeError):
        return None


def wait_for_room(free=free_memory, keep=None):
    """Until there's memory for one more (always, when none of ours runs)."""
    keep = KEEP_FREE if keep is None else keep
    with start_lock:
        while running[0] > 0:
            now = free()
            if now is None or now >= keep:
                break
            time.sleep(1)
        with count_lock:
            running[0] += 1


SLOTS = os.path.join(tempfile.gettempdir(), "cine-check-slots")


def lock_slot(path):
    """The open file holding the slot's lock, or None when another has it. The system lets go when the process
    ends, however it ends: nothing is ever left locked."""
    f = open(path, "a+b")
    try:
        if os.name == "nt":
            import msvcrt
            f.seek(0)
            msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return f
    except OSError:
        f.close()
        return None


def take_slot(folder=SLOTS, most=MOST, wait=1.0):
    """One of the PC's slots: three at a time over every session's many.py, audit.py and reach.py, not three
    each. A check a slot's holder starts (CINE_SLOT) takes none: it would wait on its own parent."""
    if os.environ.get("CINE_SLOT"):
        return None
    os.makedirs(folder, exist_ok=True)
    said = False
    while True:
        for n in range(most):
            held = lock_slot(os.path.join(folder, "slot%d" % n))
            if held:
                return held
        if not said:
            said = True
            print("waiting: %d checks already run on this PC (other sessions')" % most, file=sys.stderr, flush=True)
        time.sleep(wait)


@contextlib.contextmanager
def room():
    """A check runs inside this (Tools/audit.py's too)."""
    wait_for_room()
    held = None
    try:
        held = take_slot()
        yield
    finally:
        if held:
            held.close()
        with count_lock:
            running[0] -= 1


def stop(process):
    # (Its children too: a check's own runs go on without it otherwise.)
    if os.name == "nt":
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)], capture_output=True)
    else:
        process.kill()


def judge(code, output):
    """(passed, what to say, its bad lines): a FAIL or problem line, or an exit code but 0, fails."""
    lines = [l.strip() for l in output.splitlines()]
    bad = [l for l in lines if l == "FAIL" or l.startswith(("FAIL ", "FAIL\t", "problem\t"))]
    passed = sum(1 for l in lines if l.startswith(("PASS ", "ok ")))
    last = next((l for l in reversed(lines) if l), "printed nothing")
    if code != 0 or bad:
        return False, "%s, exit code %s" % ("%d failed, %d passed" % (len(bad), passed) if bad else last[:160], code), bad
    return True, "%d passed" % passed if passed else last[:160], bad


def run(job, limit, show_all):
    label, folder, args, path = job
    with room(), open(path, "wb") as f:
        began = time.time()
        p = subprocess.Popen([sys.executable, "-I", "Tools/offline/run.py"] + args, cwd=folder,
                             env=dict(os.environ, CINE_SLOT="1"),
                             stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT)
        try:
            code = p.wait(timeout=limit)
        except subprocess.TimeoutExpired:
            stop(p)
            p.wait()
            code = "none: stopped after %d s" % limit
    with open(path, encoding="utf-8", errors="replace") as f:
        output = f.read()
    good, text, bad = judge(code, output)
    with print_lock:
        print("%s %s (%.0f s): %s" % ("PASS" if good else "FAIL", label, time.time() - began, text))
        if show_all:
            print(output.rstrip())
        elif not good:
            # (No FAIL line: an error, its end says where.)
            for line in (bad or output.splitlines()[-12:])[:20]:
                print("    " + line[:300])
            if len(bad) > 20:
                print("    ... and %d more" % (len(bad) - 20))
        sys.stdout.flush()
    return good


def selftest():
    fails = 0

    def check(name, good):
        nonlocal fails
        fails += 0 if good else 1
        print("%s %s" % ("PASS" if good else "FAIL", name))
    check("a FAIL line fails, exit code 0 or not", not judge(0, "PASS a\nFAIL b\n")[0])
    check("an exit code fails with no FAIL line", not judge(1, "PASS a\n")[0])
    check("run.py's memory stop fails", not judge(3, "problem\tstopped: past 3 GB\n")[0])
    check("a dev test's echoed verdict isn't a failure", judge(0, "FAIL: 0 numbers drawn\nPASS a\n")[0])
    free = free_memory()
    check("free memory is read", free is None or 0 < free < 2 ** 42)
    answers = [1, 1, 10]
    running[0] = 1
    real, time.sleep = time.sleep, lambda s: None
    wait_for_room(lambda: answers.pop(0), 5)
    check("a second one waits for free memory", not answers and running[0] == 2)
    running[0] = 0
    wait_for_room(lambda: 0, 5)
    check("the only one never waits", running[0] == 1)
    time.sleep = real
    running[0] = 0
    folder, held_env = tempfile.mkdtemp(prefix="cine-slots-test-"), os.environ.pop("CINE_SLOT", None)
    a, b = take_slot(folder, 2), take_slot(folder, 2)
    check("two slots of two are taken, a third finds none", a and b
          and not any(lock_slot(os.path.join(folder, "slot%d" % n)) for n in range(2)))
    a.close()
    c = take_slot(folder, 2)
    check("a slot let go is taken again", c)
    b.close()
    c.close()
    os.environ["CINE_SLOT"] = "1"
    check("a slot holder's own check takes none", take_slot(folder, 2) is None)
    del os.environ["CINE_SLOT"]
    if held_env:
        os.environ["CINE_SLOT"] = held_env
    return fails


def main():
    argv, names, folders = sys.argv[1:], [], []
    at_once, limit, clients, show_all = MOST, 1800, False, False
    if argv == ["--selftest"]:
        sys.exit(1 if selftest() else 0)
    while argv:
        a = argv.pop(0)
        if a in ("--in", "--at-once", "--limit") and not argv:
            sys.exit("%s needs a value after it" % a)
        if a == "--in":
            folders.append(argv.pop(0))
        elif a == "--at-once":
            at_once = max(1, min(MOST, int(argv.pop(0))))
        elif a == "--limit":
            limit = float(argv.pop(0))
        elif a == "--clients":
            clients = True
        elif a == "--all":
            show_all = True
        elif a.startswith("--"):
            sys.exit("no option %s\n\n%s" % (a, __doc__))
        else:
            names.append(a)
    if not names:
        sys.exit(__doc__)
    out = tempfile.mkdtemp(prefix="cine-many-")
    jobs, missing = [], []
    for folder in folders or ["."]:
        for name in names:
            args = name.replace("\\", "/").split()
            if "/" not in args[0]:
                args[0] = "Tools/offline/" + re.sub(r"\.lua$", "", args[0]) + ".lua"
            if not os.path.isfile(os.path.join(folder, args[0])):
                missing.append(os.path.join(folder, args[0]))
                continue
            for client in ("forever", "retail") if clients else (None,):
                full = [args[0]] + ([client] if client else []) + args[1:]
                label = " ".join([os.path.basename(full[0])[:-4]] + full[1:])
                if folders:
                    label += " in " + folder
                path = os.path.join(out, "%02d-%s.txt" % (len(jobs) + 1, os.path.basename(full[0])[:-4]))
                jobs.append((label, folder, full, path))
    if missing:
        sys.exit("no such check: " + ", ".join(missing))
    began = time.time()
    with concurrent.futures.ThreadPoolExecutor(at_once) as pool:
        results = list(pool.map(lambda job: run(job, limit, show_all), jobs))
    failed = [job[0] for job, good in zip(jobs, results) if not good]
    print("%s in %.0f s; whole outputs in %s" % (
        "%d of %d FAILED (%s)" % (len(failed), len(jobs), ", ".join(failed)) if failed else
        "all %d passed" % len(jobs), time.time() - began, out.replace("\\", "/")))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
