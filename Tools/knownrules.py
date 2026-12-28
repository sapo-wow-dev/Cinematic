"""The engine rules (Tools/engine/rules/*.lua) that speak about the game calls a kit test's steps use, printed as the
test is queued (Tools/testqueue.py add).

    python -I Tools/knownrules.py <test> [step ...] [--client retail]
    python -I Tools/knownrules.py --selftest

Why (2026-12-28): about a dozen post-mortems in ten days said a rule already written down would have saved the run
(q8908 read a nameplate's GetCenter, qef49 registered MINIMAP_PING: both rules were there). known.py finds them, when
someone thinks to ask. This asks by itself and shows a few: only rules that say something fails, for this client,
the rarest calls first, none the test already names by its id.
"""
import argparse
import collections
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import testscan  # noqa: E402

ROOT = testscan.ROOT
MOST = 3  # (rules shown)
COMMON = 0.12  # (a call in more of the dev tests than this share says nothing about this one)
FAILS = re.compile(r"\b(error(s|ed)?|can't|cannot|never|fails?|forbidden|blocked|restricted|protected|secret|does nothing"
                   r"|no-op|not on|unknown event)\b", re.I)


def load(root=ROOT):
    """[{id, clients, api, rule, fails, status}] of every rule."""
    out = []
    for path in sorted(glob.glob(os.path.join(root, "Tools", "engine", "rules", "*.lua"))):
        text = open(path, encoding="utf-8", errors="replace").read()
        for block in re.findall(r"\n  \{\n(.*?)\n  \},", text, re.S):
            def strings(name):
                m = re.search(r"\b%s = \{((?:[^{}\"]|\"(?:[^\"\\]|\\.)*\")*)\}" % name, block, re.S)
                return re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1)) if m else []

            def one(name):
                m = re.search(r"\b%s = \"((?:[^\"\\]|\\.)*)\"" % name, block)
                return m.group(1).replace('\\"', '"') if m else ""
            out.append({"id": one("id"), "clients": strings("clients"), "api": strings("api"), "rule": one("rule"),
                        "fails": strings("fails"), "status": one("status")})
    return out


WORD = re.compile(r"[:.]?[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*")


def names_in(code):
    """The names code uses, as a set: whole (C_Map.GetInfo), each part (GetInfo) and a method as ":Name"."""
    out = set()
    for word in set(WORD.findall(code)):
        method = word[0] in ":."
        parts = word.lstrip(":.").split(".")
        out.add(".".join(parts))
        out.update(parts)
        if method or len(parts) > 1:
            out.add(":" + parts[0 if method else -1])
    return out


def looked_for(api):
    """A rule's api name as names_in writes it, or None when it's too vague to look for."""
    name = re.sub(r"\(.*$", "", api).strip()
    if not re.match(r"^[\w.:]+$", name) or len(name) < 5:
        return None
    return ":" + name.split(":")[-1] if ":" in name else name


def corpus(root=ROOT):
    """{name: how many dev tests use it}, and how many tests. (Each file read once: a search of every file for each
    of 1274 calls took minutes.)"""
    count, files = collections.Counter(), sorted(glob.glob(os.path.join(root, "Dev", "*Test.lua")))
    for path in files:
        count.update(names_in(open(path, encoding="utf-8", errors="ignore").read()))
    return count, len(files)


def matching(code, whole, client, rules, texts, most=MOST):
    """[(rule, [its calls the code uses])], the rarest first, and how many in all. whole: the test's file (rules it
    names are left out)."""
    count, files = texts
    names, hits = names_in(code), []
    for r in rules:
        if client not in r["clients"] or r["id"] in whole or not (r["fails"] or FAILS.search(r["rule"])):
            continue
        used, weight = [], 0
        for api in r["api"]:
            name = looked_for(api)
            if not name or name not in names:
                continue
            share = count[name] / max(1, files)
            if share <= COMMON:
                used.append(api)
                weight += 1 - share / COMMON * 0.5
        if used:
            # (All of a rule's calls in the step says more than one of six.)
            hits.append((weight * (0.5 + len(used) / len(r["api"])), r, used))
    hits.sort(key=lambda h: (-h[0], h[1]["id"]))
    return [(r, used) for _, r, used in hits[:most]], len(hits)


def lines(test, keys=(), client="forever", root=ROOT):
    """What the queue prints for a run, [] when no rule fits."""
    path, code = testscan.step_code(test, set(keys), root)
    if not code:
        return []
    whole = open(os.path.join(root, path), encoding="utf-8", errors="ignore").read()
    hits, total = matching(code, whole, client or "forever", load(root), corpus(root))
    if not hits:
        return []
    out = ["known game rules about what these steps call (check the test against them%s):" % (
        "" if total <= len(hits) else "; %d more: known.py <call>" % (total - len(hits)))]
    for r, used in hits:
        text = r["rule"] if len(r["rule"]) <= 230 else r["rule"][:227].rsplit(" ", 1)[0] + "..."
        out.append("  %s [%s]: %s" % (r["id"], ", ".join(used[:3]), text))
    return out


def selftest():
    fails = []

    def check(name, ok, detail=""):
        print(("PASS " if ok else "FAIL ") + name + ((" (%s)" % detail) if detail and not ok else ""))
        if not ok:
            fails.append(name)
    rules, texts = load(), corpus()
    check("the rules are read: ids, clients and calls", len(rules) > 500 and all(r["id"] and r["clients"] for r in rules),
          str(len(rules)))

    def ids(code, client="forever", whole="", most=MOST):
        return [r["id"] for r, _ in matching(code, whole, client, rules, texts, most)[0]]
    # (The two runs this was made for, as their steps called it.)
    ping = ids('f:RegisterEvent("MINIMAP_PING")')
    check("qef49: MINIMAP_PING's rule is shown", "forever.minimap.ping-event-closed" in ping, str(ping))
    check("a rule the test names by id is left out",
          "forever.minimap.ping-event-closed" not in ids('f:RegisterEvent("MINIMAP_PING")',
                                                          whole="-- forever.minimap.ping-event-closed"))
    check("another client's rule isn't shown",
          all("retail" in r["clients"] for r, _ in matching("MINIMAP_PING SetCVar", "", "retail", rules, texts)[0]))
    check("plain code brings none", ids("local a = b + 1") == [])
    check("never more than %d" % MOST, len(ids(" ".join(a for r in rules for a in r["api"]))) == MOST)
    path, code = testscan.step_code("kitcheck", {"set"})
    check("one step's code: its own, not another's", "kit check" in code and "popupbox" not in code, path)
    print("%d failed" % len(fails) if fails else "all passed")
    return 1 if fails else 0


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("test", nargs="?")
    p.add_argument("steps", nargs="*")
    p.add_argument("--client", default="forever")
    p.add_argument("--selftest", action="store_true")
    o = p.parse_args()
    if o.selftest:
        return selftest()
    if not o.test:
        p.error("which test?")
    print("\n".join(lines(o.test, o.steps, o.client)) or "no rule about what these steps call")
    return 0


if __name__ == "__main__":
    sys.exit(main())
