"""Lists the text each language still shows in English.

Loads the addon offline once per language (Tools/offline/locale_english.lua,
one process each, one at a time), with every settings page built, and logs
each L[...] lookup that found no translation. A miss counts when its key is a
string the code holds (so names and numbers looked up through L don't) and has
words in it. This sees what the release script's L["..."] scan can't: text
translated through tables (ns.TranslateFields), page names, keys made at
load. It can't see text that never goes through L at all.

    python -I Tools/offline/locale_english.py              all nine
    python -I Tools/offline/locale_english.py ruRU zhCN    just those
    python -I Tools/offline/locale_english.py --show 20    list up to 20 per language

Exit 1 when any language shows English text. (Added 2026-12-06.)
"""
import pathlib
import re
import subprocess
import sys
import tempfile

sys.stdout.reconfigure(encoding="utf-8")
ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Tools" / "offline"))
import locale_unused as lu  # noqa: E402

# Shown in English on purpose: the Edit Mode layouts Cinematic makes keep
# their English names (the game shows them so in Edit Mode).
ENGLISH_ON_PURPOSE = {"Retail Inspired", "Personal Resource Centered"}
WORDS = re.compile(r"[A-Za-z]{2}")
FMT = re.compile(r"%[-+#0]*\d*(?:\.\d+)?[sdifxXgcq%]")


def misses(lang):
    with tempfile.TemporaryDirectory() as tmp:
        out = pathlib.Path(tmp) / "misses.txt"
        run = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", "Tools/offline/locale_english.lua", lang,
                              str(out)], cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                             encoding="utf-8", errors="replace", timeout=600)
        if run.returncode != 0 or not out.exists():
            raise SystemExit("%s: the offline load failed:\n%s" % (lang, (run.stdout + run.stderr)[-2000:]))
        text = out.read_text(encoding="utf-8", errors="replace")
    keys = set()
    for line in text.splitlines():
        keys.add(line.replace("\\n", "\n").replace("\\\\", "\\"))
    return keys


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    show = 0
    if "--show" in sys.argv:
        show = int(sys.argv[sys.argv.index("--show") + 1])
        args = [a for a in args if a != str(show)]
    langs = args or lu.LANGS
    strings = lu.code_strings()
    import lupa.lua51 as lua51
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    total = 0
    for lang in langs:
        t = lu.load_table(lua, (ROOT / "Locales" / f"{lang}.lua").read_text(encoding="utf-8"), lang)
        have = {k for k in t.keys()}
        english = sorted(k for k in misses(lang)
                         if k in strings and k not in have and k not in ENGLISH_ON_PURPOSE
                         and WORDS.search(FMT.sub("", k)))
        total += len(english)
        print("%s: %s" % (lang, "nothing in English" if not english else "%d shown in English" % len(english)))
        for k in english[:show or 5]:
            print("  %r" % k[:100])
    sys.exit(1 if total else 0)


if __name__ == "__main__":
    main()
