"""Checks each language's NPC-title words (Plates/PlateGuild.lua's
SERVICE_KINDS: Vendor, Repair, Trainer...) for words that would put a title in
the wrong kind.

A title fits every kind whose word is a substring of it (after string.lower,
A-Z only). So a kind's word found inside another kind's word is a clash: the
English avoids "weapon" in Vendor, as it is in Trainer's "weapon master".
Also flags empty words and the same word listed twice.

    python -I Tools/offline/locale_titlewords.py

Exit 1 on any clash. (Added 2026-12-06 with the translation audit.)
"""
import pathlib
import sys

import lupa.lua51 as lua51

sys.stdout.reconfigure(encoding="utf-8")
ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Tools" / "offline"))
import locale_unused as lu  # noqa: E402

# Each kind's English keys, as Plates/PlateGuild.lua writes them.
KINDS = {
    "Vendor": ["vendor,merchant,goods,supplies,supplier,provisions,provisioner,quartermaster,reagents,trader,"
               "armorer,weaponsmith,bowyer,gunsmith,butcher,baker,food,drink,wine",
               "armor,weapons,shield,bows,guns,axes,maces,swords,daggers,blades,staves,clothier,fletcher,"
               "tradesman,tradeswoman,bags,robes"],
    "Repair": ["repair"],
    "Trainer": ["trainer,weapon master"],
    "Profession": ["fish,cook,first aid,alchem,herbal,mining,miner,skinn,blacksmith,leatherwork,tailor,enchant,"
                   "engineer,jewelcraft,inscription,scribe,archaeolog"],
    "Flight": ["flight,gryphon master,wind rider master,hippogryph master,bat handler,dragonhawk master"],
    "Inn": ["innkeeper"],
    "Bank": ["banker,auctioneer,bank,auction"],
    "Stable": ["stable"],
}
# Pairs a title really can be both of (a profession's trainer is a Trainer and
# a Profession; a repair vendor is a Vendor too).
ALLOWED = {frozenset(p) for p in (("Trainer", "Profession"), ("Vendor", "Repair"), ("Vendor", "Profession"))}


def words_of(text):
    out = []
    for w in text.split(","):
        w = w.strip()
        out.append(w.lower() if w.isascii() else "".join(c.lower() if "A" <= c <= "Z" else c for c in w))
    return out


def main():
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    problems = 0
    for lang in ["enUS"] + lu.LANGS:
        if lang == "enUS":
            table = {}
        else:
            t = lu.load_table(lua, (ROOT / "Locales" / f"{lang}.lua").read_text(encoding="utf-8"), lang)
            table = {k: t[k] for k in t.keys()}
        kinds = {}
        for kind, keys in KINDS.items():
            ws = []
            for key in keys:
                ws += words_of(table.get(key, key))
            kinds[kind] = ws
        found = []
        for kind, ws in kinds.items():
            if "" in ws:
                found.append(f"{kind}: an empty word")
            dup = {w for w in ws if ws.count(w) > 1}
            if dup:
                found.append(f"{kind}: listed twice: {', '.join(sorted(dup))}")
        for a, wa in kinds.items():
            for b, wb in kinds.items():
                if a == b or frozenset((a, b)) in ALLOWED:
                    continue
                for x in wa:
                    for y in wb:
                        if x and x in y:
                            found.append(f"{a} word {x!r} is inside {b} word {y!r}")
        print(f"{lang}: {'ok' if not found else str(len(found)) + ' problems'}")
        for f in found:
            print("  " + f)
        problems += len(found)
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
