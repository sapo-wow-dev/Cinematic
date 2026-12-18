"""Tools/offline/modules.lua's whole set, three chains at a time, a line as each
phase starts-and-ends, a limit on each, a total at the end. From the repo root:

    python -I Tools/offline/modulesall.py                 every part x both tocs x both clients
    python -I Tools/offline/modulesall.py --quick         forever + Cinematic.toc only (work in progress)
    python -I Tools/offline/modulesall.py --part style --part qol
    python -I Tools/offline/modulesall.py --limit 300     seconds a phase may run (default 600)
    python -I Tools/offline/modulesall.py --selftest

A chain is one (part, toc, client): on, then off from what on left, then back,
each its own run.py run (modules.lua's phases read what the last wrote), so a
failure names its chain. Chains don't need each other, so three go at once (many.py's
memory wait and 3 GB per run apply). A phase past its limit is stopped and
printed as "STUCK: ...". Exit 1 on anything but ok.

It replaced the one-after-another io.popen loop in modules.lua, which printed
nothing as it went and had no limit (2026-12-18).
"""
import concurrent.futures
import os
import subprocess
import sys
import tempfile
import threading
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import many  # noqa: E402

PARTS = ["visions", "cameras", "style", "atmosphere", "qol", "both", "all"]
TOCS = ["Cinematic.toc", "CinematicDev.toc"]
CLIENTS = ["forever", "retail"]
PHASES = ["on", "off", "back"]
print_lock = threading.Lock()


def say(text):
    with print_lock:
        print(text)
        sys.stdout.flush()


def phase_result(part, phase, client, toc, code, output):
    """(ok, short text): ok only with exit 0 and the child's own ok line."""
    want = "modules %s %s %s %s: ok" % (part, phase, client, toc)
    lines = output.splitlines()
    problems = [l for l in lines if l.startswith("modules %s %s %s %s:" % (part, phase, client, toc)) and l != want]
    if code == 0 and want in lines and not problems:
        return True, "ok"
    if problems:
        return False, "; ".join(p.split(": ", 1)[-1] for p in problems[:3]) + (
            " (+%d more)" % (len(problems) - 3) if len(problems) > 3 else "")
    tail = [l.strip() for l in lines if l.strip()][-3:]
    return False, "exit %s, no ok line; last: %s" % (code, " | ".join(tail)[:300])


def run_phase(part, phase, client, toc, tmp, limit):
    args = ["Tools/offline/modules.lua", phase, client, toc, tmp, part]
    began = time.time()
    with tempfile.TemporaryFile() as f:
        with many.room():
            p = subprocess.Popen([sys.executable, "-I", "Tools/offline/run.py"] + args,
                                 stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT)
            try:
                code = p.wait(timeout=limit)
            except subprocess.TimeoutExpired:
                many.stop(p)
                p.wait()
                code = None
        f.seek(0)
        output = f.read().decode("utf-8", "replace")
    took = time.time() - began
    if code is None:
        return False, "STUCK: no end after %d s" % limit, took
    ok, text = phase_result(part, phase, client, toc, code, output)
    return ok, text, took


def run_chain(chain, limit):
    part, toc, client = chain
    fd, tmp = tempfile.mkstemp(prefix="cine-modules-", suffix=".lua")
    os.close(fd)
    tmp = tmp.replace("\\", "/")
    good = True
    try:
        for phase in PHASES:
            label = "%s %s %s %s" % (part, toc, client, phase)
            ok, text, took = run_phase(part, phase, client, toc, tmp, limit)
            say("%s %s (%.0f s): %s" % ("PASS" if ok else "FAIL", label, took, text))
            if not ok:
                good = False
                break  # (off reads what on wrote, back what off wrote)
    finally:
        try:
            os.remove(tmp)
        except OSError:
            pass
    return good


def globals_check():
    """modules.lua's load-time globals scan (once, not per chain)."""
    p = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", "Tools/offline/modules.lua", "globals"],
                        capture_output=True, text=True, stdin=subprocess.DEVNULL)
    out = p.stdout + p.stderr
    ok = p.returncode == 0 and "modules globals: ok" in out
    say("%s globals (read at load): %s" % ("PASS" if ok else "FAIL", "ok" if ok else out.strip()[-400:]))
    return ok


def selftest():
    fails = 0

    def check(name, good):
        nonlocal fails
        fails += 0 if good else 1
        say("%s %s" % ("PASS" if good else "FAIL", name))
    ok_line = "modules atmosphere on forever Cinematic.toc: ok"
    check("ok line and exit 0 passes", phase_result("atmosphere", "on", "forever", "Cinematic.toc", 0, ok_line + "\n")[0])
    check("exit 1 fails even with an ok line", not phase_result("atmosphere", "on", "forever", "Cinematic.toc", 1, ok_line)[0])
    check("no ok line fails", not phase_result("atmosphere", "on", "forever", "Cinematic.toc", 0, "noise\n")[0])
    bad = "modules atmosphere on forever Cinematic.toc: page gone\n"
    check("a problem line fails and is named",
          phase_result("atmosphere", "on", "forever", "Cinematic.toc", 1, bad) == (False, "page gone"))
    check("a problem line fails even beside an ok line",
          not phase_result("atmosphere", "on", "forever", "Cinematic.toc", 0, ok_line + "\n" + bad)[0])
    return fails


def main():
    argv, parts, limit, quick = sys.argv[1:], [], 600.0, False
    if argv == ["--selftest"]:
        sys.exit(1 if selftest() else 0)
    while argv:
        a = argv.pop(0)
        if a in ("--part", "--limit") and not argv:
            sys.exit("%s needs a value after it" % a)
        if a == "--part":
            part = argv.pop(0)
            if part not in PARTS:
                sys.exit("no part %s (%s)" % (part, ", ".join(PARTS)))
            parts.append(part)
        elif a == "--limit":
            limit = float(argv.pop(0))
        elif a == "--quick":
            quick = True
        else:
            sys.exit("no option %s\n\n%s" % (a, __doc__))
    chains = [(p, t, c) for p in (parts or PARTS) for t in (TOCS[:1] if quick else TOCS)
              for c in (CLIENTS[:1] if quick else CLIENTS)]
    began = time.time()
    say("modules: %d chains of on, off, back, three at a time, %d s a phase" % (len(chains), limit))
    results = [globals_check()]
    with concurrent.futures.ThreadPoolExecutor(many.MOST) as pool:
        results += list(pool.map(lambda c: run_chain(c, limit), chains))
    failed = results.count(False)
    say("modules: %s in %.0f s" % ("%d of %d FAILED" % (failed, len(results)) if failed else
                                  "all %d ok" % len(results), time.time() - began))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
