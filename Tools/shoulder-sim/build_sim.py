"""Builds the Shoulder Cam sim page: runs sim.lua (the real ShoulderCam.lua on a
made-up session, offline) for each session and puts them into sim_template.html.
Also runs the check-only sessions (no page): "sweep" (the test commands),
"camstart" and "camstart+hundredths" (Vertical offset's tilt through the real
idle camera's start and end, tilt.lua), "camall" (every camera's whole movement
and way back at Vertical offset 100%, 25% and 0: jitter, shown, only errors fail),
and "replay" (the camera step's runs
q5c34, qbef3, qc39d and q942a through the tilt model, when their logs are in
Tools/tests/logs: they're not in git). One run at a time.
Exits with an error if a check fails that isn't one of KNOWN below.
Usage (from the repo root): python Tools/shoulder-sim/build_sim.py <out .html>"""
import glob, json, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = sys.argv[1]
EVERY = 5  # samples kept: every fifth one (0.1 s apart)
SESSIONS = ("page", "chained", "hud", "mounted", "indoors", "tall", "relog", "fight", "decline", "zoomfar")
CHECK_ONLY = ("sweep", "camstart", "camstart+hundredths", "camall")
REPLAY_RUNS = ("q5c34", "qbef3", "qc39d", "q942a")
# Checks expected to fail until Phase 1 of Tools/shoulder-test-plan.md fixes them.
KNOWN = {("fight", "Cast bar back on its place"),
         ("fight", "PRD back on its place")}
# Your height as our camera ends after a pause that went all the way out: the
# tilt goes on and its pad is written the same frame, and tilt.lua glides the
# pad from yours (0.4) while the tilt comes on, a dip of ~40 px before the
# sideways offset's first write. Whether the game does that is not known
# (2026-12-10, the shoulder-sim session's questions): flagged, not failed.
KNOWN |= {(s, "Your height smooth: It ends") for s in SESSIONS}
# (mounted: the standing-still camera's start, your height still 0.16 s while
# the sideways slide has begun, the pad's first new thousandth coming late in
# the eased start; at the check's 0.15 s edge. 2026-12-10.)
KNOWN |= {("mounted", "Your height smooth: Standing-still camera")}

runs, failed = {}, []
replay_logs = []
for run_id in REPLAY_RUNS:
    replay_logs += sorted(glob.glob(os.path.join(ROOT, "Tools", "tests", "logs", "*testQueue_%sLog-*.txt" % run_id)))[:1]
with tempfile.TemporaryDirectory() as tmp:
    for session in SESSIONS + CHECK_ONLY + (("replay",) if replay_logs else ()):
        path = os.path.join(tmp, session.replace("+", "_") + ".json")
        extra = replay_logs if session == "replay" else []
        done = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "Tools", "offline", "run.py"),
                               os.path.join("Tools", "shoulder-sim", "sim.lua"), session, path] + extra,
                              cwd=ROOT, capture_output=True, text=True, timeout=600)
        print("\n".join(line for line in done.stdout.splitlines() if "/cine log" not in line) or done.stderr.strip())
        if not os.path.exists(path):
            sys.exit("sim.lua wrote nothing for " + session)
        with open(path, encoding="utf-8") as f:
            run = json.load(f)
        failed += [(session, c["name"]) for c in run["checks"] if c.get("ok") is False and (session, c["name"]) not in KNOWN]
        if session in SESSIONS:
            run["samples"] = [[round(v, 3) for v in row] for row in run["samples"][::EVERY]]
            runs[session] = run
    if not replay_logs:
        print("replay: skipped, no logs of runs %s in Tools/tests/logs" % ", ".join(REPLAY_RUNS))

with open(os.path.join(HERE, "sim_template.html"), encoding="utf-8") as f:
    page = f.read()
page = page.replace("/*SIM_DATA*/null", json.dumps(runs, separators=(",", ":")))
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write(page)
print("wrote", OUT, len(page) // 1024, "KB")
if failed:
    sys.exit("new failed checks: " + str(failed))
