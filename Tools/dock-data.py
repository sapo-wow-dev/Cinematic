"""Writes Visions/DockData.lua (WoW Forever's boat, zeppelin and ferry berths) from the game's own tables.

    python -I Tools/dock-data.py TaxiPath.<build>.csv TaxiPathNode.<build>.csv

The two CSVs are the same wago.tools exports Tools/flight-data.py reads. A transport's path is the
list of points it sails; the points where it waits (Delay over 0, the harbor wait) are its berths.
Positions only: no names (the game's tables have none) and no times (the loop is measured in game,
Tools/tests/boat-cards.md). Run it again when a patch changes the paths.

Loc_0 and Loc_1 are in the order UnitPosition returns its first two numbers (checked in game:
Steamwheedle Port stood at -6935.7, -4946.2 against the table's -6933, -4951).
"""
import csv
import os
import re
import sys


def read(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def docks(points_csv):
    """PathID -> [(continent, x, y, wait seconds)] in the order the transport reaches them."""
    nodes = {}
    for r in read(points_csv):
        nodes.setdefault(int(r["PathID"]), []).append(r)
    out = {}
    for path, rows in nodes.items():
        rows.sort(key=lambda r: int(r["NodeIndex"]))
        waits = [(int(r["ContinentID"]), round(float(r["Loc_0"])), round(float(r["Loc_1"])), int(r["Delay"]))
                 for r in rows if int(r["Delay"]) > 0]
        if waits:
            out[path] = waits
    return out


def main():
    paths_csv, points_csv = sys.argv[1], sys.argv[2]
    found = re.search(r"(\d+\.\d+\.\d+\.\d+)", os.path.basename(points_csv))
    build_id = found.group(1) if found else "unknown"
    if not build_id.startswith("1."):
        sys.exit("Forever's builds start with 1.: this reads %s" % build_id)
    # The ends a path joins, where the table names them (the older ferries and ships; 0 = not named).
    joins = {int(r["ID"]): (int(r["FromTaxiNode"]), int(r["ToTaxiNode"])) for r in read(paths_csv)}
    found_docks = docks(points_csv)
    lines = []
    for path in sorted(found_docks):
        stops = ", ".join("{%d,%d,%d,%d}" % d for d in found_docks[path])
        lines.append("\t[%d] = { %s }, -- from node %d to node %d" % ((path, stops) + joins.get(path, (0, 0))))
    lua = """-- Written by Tools/dock-data.py from WoW Forever's own TaxiPath and TaxiPathNode tables
-- (build %s). Don't edit by hand. Read by BoatRide.lua.
-- Every transport path that waits: [path id] = the berths it stops at, in order, each
-- { map continent, x, y, wait seconds } with x, y as UnitPosition's first two numbers.
local _, ns = ...
if not ns.isForever then return end
ns.BOAT_DOCKS = {
%s
}
""" % (build_id, "\n".join(lines))
    target = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Visions", "DockData.lua")
    with open(target, "w", encoding="utf-8", newline="\r\n") as f:
        f.write(lua)
    print("%s: %d paths, %d berths, %d bytes" % (target, len(found_docks), sum(map(len, found_docks.values())),
                                               os.path.getsize(target)))


if __name__ == "__main__":
    main()
