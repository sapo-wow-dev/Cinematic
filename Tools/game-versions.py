"""Every live game version, and the next ones expected, are in our .toc files,
or the game calls Cinematic
out of date and doesn't load it (B353: retail went to 12.1.7, we listed
12.1.0; the user's own client had "Load out of date AddOns" on, so no test
here could show it).

    python -I Tools/game-versions.py             the files as they are here
    python -I Tools/game-versions.py --ref HEAD  the committed ones (before a tag)
    python -I Tools/game-versions.py --fix       adds what's missing to every .toc
    python -I Tools/game-versions.py selftest

The live versions: Blizzard's public list (what the launcher reads), all
regions, as a patch can be out in one before another, plus the games installed
here.

The next ones (ahead()): the game takes a .toc's numbers one by one, with no
"any version", so the numbers a patch will likely have are listed before it is
out, and it doesn't stop Cinematic from loading. Guesses, but for a retail test
realm's version. A test realm's other newer versions are only named ("coming").

Exit 0: all listed. 1: one is missing, live or expected. 2: none missing, but a client's version
couldn't be read (no network and not installed here).
"""
import concurrent.futures
import os
import re
import subprocess
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD_INFO = r"C:\Program Files (x86)\World of Warcraft\.build.info"
URL = "https://us.version.battle.net/v2/products/%s/versions"
LIVE = {"wow": "Retail", "wowf": "Forever", "wow_classic_era": "Classic Era", "wow_anniversary": "Anniversary",
        "wow_classic": "Classic", "wow_classic_titan": "Titan (China)"}
TEST = {"wowt": "Retail PTR", "wowxptr": "Retail PTR 2", "wow_classic_ptr": "Classic PTR",
        "wow_classic_era_ptr": "Classic Era PTR"}
RETAIL_PATCHES = (0, 5, 7)  # retail's usual numbering: 12.1.0, 12.1.5, 12.1.7, 12.2.0
INTERFACE = re.compile(r"^(## Interface: *)([\d, ]+)", re.M)


def number(version):
    """12.1.7.71586 -> 120107, the way a .toc writes it."""
    major, minor, patch = version.split(".")[:3]
    return int(major) * 10000 + int(minor) * 100 + int(patch)


def ahead(product, newest):
    """The numbers this client's next patches will likely have, from its newest live one."""
    if product == "wow":
        minor, patch = newest // 100, newest % 100
        coming = [minor * 100 + p for p in RETAIL_PATCHES if p > patch]
        return (coming + [(minor + 1) * 100 + p for p in RETAIL_PATCHES])[:3]
    if product == "wowf":  # (a young game: its small patches, and the next bigger one)
        return [newest + 1, newest + 2, (newest // 100 + 1) * 100]
    return [newest + 1]


def expected(live):
    """{number: client name} not live yet: ahead() of each client read, and a retail test realm's version."""
    out = {}
    for product, name in LIVE.items():
        if live.get(product):
            for n in ahead(product, max(map(number, live[product]))):
                out[n] = name
    newest = max(map(number, live.get("wow", ())), default=0)
    for product in ("wowt", "wowxptr"):
        for n in map(number, live.get(product, ())):
            if newest and n > newest:
                out[n] = "Retail"
    return out


def table(text, column):
    """The rows of one of Blizzard's lists ("Name!TYPE:0|..." first), as (row dict) with plain names."""
    lines = [line for line in text.splitlines() if line.strip() and not line.startswith("#")]
    if not lines or column not in lines[0]:
        return []
    names = [c.split("!")[0] for c in lines[0].split("|")]
    return [dict(zip(names, line.split("|"))) for line in lines[1:]]


def versions_in(text):
    return {r["VersionsName"] for r in table(text, "VersionsName") if re.match(r"\d+\.\d+\.\d+", r["VersionsName"])}


def fetch(product):
    try:
        with urllib.request.urlopen(URL % product, timeout=10) as r:
            return versions_in(r.read().decode("utf-8", "replace"))
    except (OSError, ValueError):
        return set()


def installed(text):
    out = {}
    for r in table(text, "Product"):
        if re.match(r"\d+\.\d+\.\d+", r.get("Version", "")):
            out.setdefault(r["Product"], set()).add(r["Version"])
    return out


def interfaces(text):
    m = INTERFACE.search(text)
    return [int(n) for n in re.findall(r"\d+", m.group(2))] if m else []


def with_added(text, missing):
    """The .toc text with each missing number put before the first of its own game (same major version)."""
    listed = interfaces(text)
    for n in sorted(missing):
        at = next((i for i, have in enumerate(listed) if have // 10000 == n // 10000 and have < n), len(listed))
        listed.insert(at, n)
    return INTERFACE.sub(lambda m: m.group(1) + ", ".join(map(str, listed)), text, count=1)


def judge(live, tocs):
    """(problems, products not read) for {product: versions} and {file: numbers}."""
    problems = []
    for product, name in LIVE.items():
        for version in sorted(live.get(product, ())):
            files = [f for f, have in tocs.items() if number(version) not in have]
            if files:
                problems.append((number(version), "%s is on %s: %d is missing from %s"
                                 % (name, version, number(version), ", ".join(files))))
    for n, name in sorted(expected(live).items()):
        files = [f for f, have in tocs.items() if n not in have]
        if files:
            problems.append((n, "%s's next version, expected: %d is missing from %s" % (name, n, ", ".join(files))))
    return problems, [LIVE[p] for p in LIVE if not live.get(p)]


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, check=True).stdout.decode("utf-8")


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8", newline="") as f:
        return f.read()


def main():
    ref = sys.argv[sys.argv.index("--ref") + 1] if "--ref" in sys.argv else None
    files = [f for f in git("ls-files", "*.toc").splitlines() if f]
    tocs = {f: interfaces(git("show", "%s:%s" % (ref, f)) if ref else read(f)) for f in files}
    everything = list(LIVE) + list(TEST)
    with concurrent.futures.ThreadPoolExecutor(len(everything)) as pool:
        live = dict(zip(everything, pool.map(fetch, everything)))
    try:
        with open(BUILD_INFO, encoding="utf-8") as f:
            here = installed(f.read())
    except OSError:
        here = {}
    for product in LIVE:
        live[product] = live[product] | here.get(product, set())
    problems, unread = judge(live, tocs)
    if problems and "--fix" in sys.argv and not ref:
        missing = {n for n, _ in problems}
        for f in files:
            text = read(f)
            fixed = with_added(text, missing - set(tocs[f]))
            if fixed != text:
                with open(os.path.join(ROOT, f), "w", encoding="utf-8", newline="") as out:
                    out.write(fixed)
                print("game versions: added to %s" % f)
        tocs = {f: interfaces(read(f)) for f in files}
        problems, unread = judge(live, tocs)
    for _, text in problems:
        print("game versions: " + text)
    ours = set.intersection(*map(set, tocs.values()))
    newest = max(map(number, live["wow"]), default=0)
    for product, name in TEST.items():
        for version in sorted(live[product]):
            # (A test realm left on an old build says nothing.)
            if number(version) not in ours and (number(version) > newest or not product.startswith(("wowt", "wowx"))):
                print("game versions: coming: %s has %s (%d)" % (name, version, number(version)))
    if unread:
        print("game versions: NOT CHECKED, no answer and not installed here: " + ", ".join(unread))
    print("game versions: %d missing, %d of %d live clients checked" % (len(problems), len(LIVE) - len(unread), len(LIVE)))
    return 1 if problems else 2 if unread else 0


def selftest():
    answer = ("Region!STRING:0|BuildConfig!HEX:16|BuildId!DEC:4|VersionsName!String:0\n## seqn = 1\n"
              "us|a|71586|12.1.7.71586\neu|a|71000|12.1.5.71000\n")
    info = "Branch!STRING:0|Version!STRING:0|Product!STRING:0\nus|1.60.1.71619|wowf\nus|12.1.7.71586|wow\n"
    old = "## Interface: 120100, 38000, 16001\r\n## Title: X\r\n"
    alive = {p: {"1.60.1.1"} for p in LIVE}
    alive["wow"] = {"12.1.7.71586"}
    full = [120107, 16001] + list(expected(alive))
    checks = [
        ("a version as a .toc writes it", number("12.1.7.71586") == 120107 and number("1.15.9.7") == 11509),
        ("every region's version is read", versions_in(answer) == {"12.1.7.71586", "12.1.5.71000"}),
        ("an error page is no answer", versions_in("<html>not found</html>") == set()),
        ("the installed games are read", installed(info) == {"wowf": {"1.60.1.71619"}, "wow": {"12.1.7.71586"}}),
        ("B353: 12.1.7 live, 120100 listed: found", 120107 in [n for n, _ in judge(alive, {"a": interfaces(old)})[0]]),
        ("listed: no problem", judge(alive, {"a": full}) == ([], [])),
        ("missing from one file of two: found", [n for n, _ in judge(alive, {"a": full, "b": full[1:]})[0]] == [120107]),
        ("a client with no answer is said", judge({**alive, "wow_classic": set()}, {"a": full})[1] == ["Classic"]),
        ("retail's next three", ahead("wow", 120107) == [120200, 120205, 120207]
         and ahead("wow", 120100) == [120105, 120107, 120200]),
        ("Forever's and Classic Era's next", ahead("wowf", 16001) == [16002, 16003, 16100]
         and ahead("wow_classic_era", 11509) == [11510]),
        ("an expected one missing: found", [n for n, _ in judge(alive, {"a": [n for n in full if n != 120205]})[0]] == [120205]),
        ("a test realm's new expansion is expected, its old build isn't",
         130000 in expected({**alive, "wowxptr": {"13.0.0.1"}}) and 120105 not in expected({**alive, "wowt": {"12.1.5.1"}})),
        ("no answer for a client: nothing expected of it", expected({}) == {}),
        ("--fix puts it by its own game, line ends kept",
         with_added(old, {120107, 38002}) == "## Interface: 120107, 120100, 38002, 38000, 16001\r\n## Title: X\r\n"),
    ]
    for name, good in checks:
        print("%s  %s" % ("PASS" if good else "FAIL", name))
    bad = sum(1 for _, good in checks if not good)
    print("game versions selftest: %s" % ("all passed" if not bad else "%d FAILED" % bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(selftest() if "selftest" in sys.argv else main())
