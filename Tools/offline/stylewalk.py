"""Every control of the one-page Style pages, PASS or FAIL (stylewalk.lua says what's checked), three at a time through
many.py's slots. From the repo root:

    python -I Tools/offline/stylewalk.py forever               all eleven pages, several minutes
    python -I Tools/offline/stylewalk.py retail unit cast      only these pages
    python -I Tools/offline/stylewalk.py forever --keys        only "every setting has a control" (name and combattext take minutes each)
    python -I Tools/offline/stylewalk.py forever --real raid   the game's own frames follow (switchreload.lua's follows)

After a change to a page: that page alone. Everything at /checkup.
Pages: action unit cast raid personal tooltip minimap name plate combattext selftext. Exit 1 on a FAIL.
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# page: (parts its walk goes in, its object's name, parts the real frames' check goes in)
PAGES = {"action": (1, "actionPage", 1), "unit": (4, "unitPage", 3), "cast": (3, "castPage", 3), "raid": (1, "raidPage", 2),
         "personal": (1, "personalPage", 1), "tooltip": (1, "tooltipPage", 1), "minimap": (1, "minimapPage", 1),
         "name": (4, "namePage", 4), "plate": (4, "platePage", 3), "combattext": (8, "combatTextPage", 2),
         "selftext": (2, "selfTextMenu", 2)}


def main():
    words = sys.argv[1:]
    keys, real = "--keys" in words, "--real" in words
    words = [w for w in words if not w.startswith("--")]
    clients = [w for w in words if w in ("forever", "retail")]
    pages = [w for w in words if w not in clients]
    if not clients or any(p not in PAGES for p in pages):
        print(__doc__)
        return 2
    checks = []
    for client in clients:
        for page in pages or PAGES:
            parts, name, frames = PAGES[page]
            if real:
                checks += ["switchreload %s follows %s %d/%d" % (client, name, n, frames) for n in range(1, frames + 1)]
                continue
            checks.append("stylewalk %s %s keys" % (client, page))
            if not keys:
                checks += ["stylewalk %s %s %d/%d" % (client, page, n, parts) for n in range(1, parts + 1)]
    return subprocess.run([sys.executable, "-I", os.path.join(ROOT, "Tools", "offline", "many.py"), "--limit", "400"] + checks,
                          cwd=ROOT).returncode


if __name__ == "__main__":
    sys.exit(main())
