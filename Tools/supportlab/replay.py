"""Support Lab replay (plan section 11.3, step 1): run the clues again on frames the
game recorded, with no game.

  python -I Tools/supportlab/replay.py            replay the newest saved log, print each addon's score
  python -I Tools/supportlab/replay.py --gaps     also every gap line
  python -I Tools/supportlab/replay.py --check    fail unless the replay of the code that wrote the log matches the log

The in-game test (/cine debug supportlab) writes one SLREC line per candidate frame
(shown, size, anchor, row guess, parent chain, whether our support follows it). Here
they go to Dev/SupportLab.lua unchanged, so a clue change is scored in seconds. The
first replay of a log made by the same code must equal the log's own SL lines (--check).
"""
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import gaps  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
FIELDS = ["name", "shown", "w", "h", "rel", "row", "rowWhy", "chain", "refuses", "reveal", "followed", "left"]


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_value(key, v):
    if v == "":
        return None
    if key in ("shown", "refuses", "followed", "left"):
        return "true" if v == "1" else "false"
    if key in ("w", "h"):
        try:
            return repr(float(v))
        except ValueError:
            return None
    return lua_str(v)


def read_log(saved):
    text = Path(saved).read_text(encoding="utf-8", errors="replace")
    block = text.split('["supportLabLog"]', 1)[1]
    block = block[:block.index("\n\t},") if "\n\t}," in block else len(block)]
    return [gaps.unescape(m) for m in re.findall(r'"((?:SL|SLGAP|SLREC)\|(?:[^"\\]|\\.)*)"', block)]


def records_file(lines):
    per = {}
    for line in lines:
        if line.startswith("SL|"):
            per.setdefault(line.split("|")[1], [])
    for line in lines:
        if not line.startswith("SLREC|"):
            continue
        parts = line.split("|")
        addon, vals = parts[1], parts[2:]
        vals += [""] * (len(FIELDS) - len(vals))
        rec = ["%s = %s" % (k, lv) for k, v in zip(FIELDS, vals) if (lv := lua_value(k, v)) is not None]
        rec.append('named = true')
        per.setdefault(addon, []).append("{ " + ", ".join(rec) + " }")
    out = ["return {"]
    for addon, recs in sorted(per.items()):
        out.append('\t[%s] = {\n\t\t%s\n\t},' % (lua_str(addon), ",\n\t\t".join(recs)))
    out.append("}")
    return "\n".join(out), len(per)


def replay(lines):
    body, n = records_file(lines)
    if not n:
        sys.exit("no SLREC lines in the log: run /cine debug supportlab with this build first")
    with tempfile.TemporaryDirectory() as tmp:
        f = Path(tmp) / "records.lua"
        f.write_text(body, encoding="utf-8")
        env = dict(os.environ, CINE_RECORDS=str(f))
        r = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", "Tools/offline/supportlabreplay.lua"],
                           cwd=ROOT, env=env, capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stdout + r.stderr)
    return [l for l in r.stdout.splitlines() if l.startswith(("SL|", "SLGAP|", "SLV|"))]


def summary(lines):
    out = {}
    for l in lines:
        if l.startswith("SL|"):
            p = l.split("|")
            out[p[1]] = dict(kv.split("=", 1) for kv in p[2:] if "=" in kv)
    return out


def table(new):
    """Each verdict (sure / ask / leave) against what our hand support decided: handled, left alone, or nobody."""
    import backtest
    cross = {}
    truth = {}
    for l in new:
        if not l.startswith("SLV|"):
            continue
        _, addon, name, verdict, row, clues = l.split("|")
        if addon not in truth:
            truth[addon] = backtest.truth_for(addon)
        handled, left = truth[addon]
        kind = "handled" if backtest.matches(name, handled) else "left" if backtest.matches(name, left) else "nobody"
        key = (verdict, clues.replace("size", "size").split(",")[0] if False else verdict)
        cross[(verdict, kind)] = cross.get((verdict, kind), 0) + 1
    print(f'\n{"auto verdict":14}{"hand handles":>14}{"hand leaves":>13}{"not decided":>13}')
    for v in ("sure", "ask", "leave"):
        print(f'{v:14}{cross.get((v, "handled"), 0):>14}{cross.get((v, "left"), 0):>13}{cross.get((v, "nobody"), 0):>13}')


def main():
    saved = sys.argv[sys.argv.index("--saved") + 1] if "--saved" in sys.argv else gaps.newest_saved()
    if not saved:
        sys.exit("no supportLabLog in any saved variables")
    lines = read_log(saved)
    new = replay(lines)
    got = summary(new)
    was = summary([l for l in lines if l.startswith("SL|")])
    print(f'{"addon":24}{"score":>7}{"same":>6}{"miss":>6}{"diff":>6}{"extra":>7}{"ask":>5}{"right":>7}   (in-game score)')
    for a, g in sorted(got.items()):
        w = was.get(a, {})
        print(f'{a:24}{g["score"]:>7}{g["same"]:>6}{g["missed"]:>6}{g["differs"]:>6}{g["extra"]:>7}{g["asked"]:>5}{g.get("right", "0"):>7}   ({w.get("score", "-")})')
    if "--table" in sys.argv:
        table(new)
    if "--gaps" in sys.argv:
        print("\n".join(l for l in new if l.startswith("SLGAP|")))
    if "--check" in sys.argv:
        bad = [a for a, g in got.items() if a in was and (g["same"], g["missed"], g["differs"], g["extra"], g["asked"]) !=
               (was[a]["same"], was[a]["missed"], was[a]["differs"], was[a]["extra"], was[a]["asked"])]
        print("replay matches the game: " + ("yes" if not bad else "NO: " + ", ".join(bad)))
        if bad:
            sys.exit(1)


if __name__ == "__main__":
    main()
