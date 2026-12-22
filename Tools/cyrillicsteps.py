"""Queues /cine debug cyrillic with only the languages that need measuring.

Each language costs a Reload click (its pages are built once, in the language
Cinematic loaded in). So a run takes only:
  - step 6 (the nine tables kept: no Reload when queued),
  - a language whose Locales/<lang>.lua changed since it was last measured,
  - English (steps 8-9, the baseline) only when there's none yet, or asked
    for with --english (then every language too: layout code moves what every
    language measures). Code files changed since the baseline are listed, so
    you can tell: other sessions' edits share this checkout, so a change
    there alone doesn't mean the settings' layout moved.
The English baseline is kept in CinematicDB between runs (Dev/CyrillicTest.lua).

    python -I Tools/cyrillicsteps.py show                   what would be queued, and why
    python -I Tools/cyrillicsteps.py add --session "<title>" --note "<what>" [--english] [--all] [--langs deDE frFR]
    python -I Tools/cyrillicsteps.py done <id>              after reading that run's log: marks what it measured

State: Tools/tests/cyrillic-measured.json (file hashes of what was last measured).
"""
import argparse, json, pathlib, re, subprocess, sys

sys.stdout.reconfigure(encoding="utf-8")
ROOT = pathlib.Path(__file__).resolve().parent.parent
STATE = ROOT / "Tools" / "tests" / "cyrillic-measured.json"
LANGS = ["deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"]
# Step KEYS, never numbers: the queue refuses a number (it moves when a step is
# added before it, q87c5), and the keys are Dev/CyrillicTest.lua's own.
STEPS = {"enUS": ("toenUS", "builtenUS")}
for lang in LANGS:
    STEPS[lang] = ("to" + lang, "built" + lang)
KEEP_STEP = "keep"


def git(*args, stdin=None):
    return subprocess.run(["git", *args], cwd=ROOT, input=stdin, capture_output=True, text=True,
                          check=True).stdout


def hashes():
    """Each language file's hash, and one hash over every code file the pages
    could be built from (tracked or new; not Locales/, Dev/, Tools/, dot folders)."""
    paths = [p for p in git("ls-files", "-co", "--exclude-standard").splitlines()
             if p.endswith((".lua", ".xml", ".toc")) and not p.startswith((".", "Locales/", "Dev/", "Tools/"))
             and (ROOT / p).is_file()]
    paths.sort()
    blobs = git("hash-object", "--stdin-paths", stdin="\n".join(paths) + "\n").split()
    code = dict(zip(paths, blobs))
    langs = dict(zip(LANGS, git("hash-object", *[f"Locales/{lang}.lua" for lang in LANGS]).split()))
    return code, langs


def load():
    if STATE.exists():
        return json.loads(STATE.read_text(encoding="utf-8"))
    return {"measured": {}, "pending": {}}


def pick(args, state):
    code, langs = hashes()
    measured = state["measured"]
    why = []
    before = measured.get("code") or {}
    changed = sorted(p for p in set(code) | set(before) if code.get(p) != before.get(p))
    asked = args.english or args.all
    english = asked or not before
    if not before:
        why.append("English: no baseline yet")
    elif asked:
        why.append("English: asked for")
    if before and changed and not asked:
        shown = ", ".join(changed[:8]) + (f" and {len(changed) - 8} more" if len(changed) > 8 else "")
        why.append(f"code changed since the English baseline: {shown} (add --english if it moves the settings' layout)")
    if args.langs:
        chosen = [lang for lang in LANGS if lang in args.langs]
        why.append("languages asked for: " + " ".join(chosen))
    elif asked:
        chosen = list(LANGS)
        why.append("every language: measured against the new baseline")
    else:
        chosen = [lang for lang in LANGS if measured.get(lang) != langs[lang]]
        for lang in chosen:
            why.append(f"{lang}: Locales/{lang}.lua changed since it was measured"
                       if measured.get(lang) else f"{lang}: never measured")
    steps = [KEEP_STEP]
    if english:
        steps += STEPS["enUS"]
    for lang in chosen:
        steps += STEPS[lang]
    return steps, chosen, english, code, langs, why


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("show", "add"):
        p = sub.add_parser(name)
        p.add_argument("--english", action="store_true", help="measure English again (then every language)")
        p.add_argument("--all", action="store_true", help="every language, English too")
        p.add_argument("--langs", nargs="+", choices=LANGS, help="these languages only")
        if name == "add":
            p.add_argument("--session", required=True)
            p.add_argument("--note", required=True)
    p = sub.add_parser("done")
    p.add_argument("id")
    args = ap.parse_args()
    state = load()

    if args.cmd == "done":
        run = state["pending"].pop(args.id, None)
        if not run:
            sys.exit(f"no pending run {args.id} (pending: {', '.join(state['pending']) or 'none'})")
        for lang in run["langs"]:
            state["measured"][lang] = run["hashes"][lang]
        if run["english"]:
            state["measured"]["code"] = run["code"]
        STATE.write_text(json.dumps(state, indent=1) + "\n", encoding="utf-8")
        print(f"{args.id}: marked measured: {'English, ' if run['english'] else ''}{' '.join(run['langs']) or 'no language'}")
        return

    steps, chosen, english, code, langs, why = pick(args, state)
    for line in why:
        print("  " + line)
    reloads = (1 if english else 0) + len(chosen)
    if not chosen and not english:
        print("nothing changed since it was last measured: no run needed (--langs or --all to run anyway)")
        return
    print(f"steps: {' '.join(map(str, steps))}  ({reloads} Reload{'s' if reloads != 1 else ''})")
    if args.cmd == "show":
        return
    out = subprocess.run([sys.executable, "-I", str(ROOT / "Tools" / "testqueue.py"), "add", "cyrillic",
                          *map(str, steps), "--session", args.session, "--note", args.note, "--answers", args.note],
                         cwd=ROOT, capture_output=True, text=True)
    sys.stdout.write(out.stdout)
    sys.stderr.write(out.stderr)
    if out.returncode != 0:
        sys.exit(out.returncode)
    m = re.search(r"queued (q[0-9a-f]+)", out.stdout)
    if not m:
        sys.exit("queued, but no id in testqueue's answer: nothing recorded")
    state["pending"][m.group(1)] = {"langs": chosen, "english": english, "code": code,
                                    "hashes": {lang: langs[lang] for lang in chosen}}
    STATE.write_text(json.dumps(state, indent=1) + "\n", encoding="utf-8")
    print(f"after reading its log: python -I Tools/cyrillicsteps.py done {m.group(1)}")


if __name__ == "__main__":
    main()
