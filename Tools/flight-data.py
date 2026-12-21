"""Writes Camera/FlightData.lua (WoW Forever's flight path lengths) or, for a Retail build (12.x),
Camera/FlightDataRetail.lua, from the game's own tables.

    python -I Tools/flight-data.py TaxiPath.<build>.csv TaxiPathNode.<build>.csv

The two CSVs are wago.tools' exports of the client's build. Tools/tests/flight-estimate.md has how
close the lengths come to timed flights. Run it again when a game patch changes flight paths.
"""
import csv
import math
import os
import re
import sys

TOGETHER = 100 # yd: the way into a stop and the way out of it this close are the same stretch...
STEP = 15      # ...walked back from the stop in steps of this
MIN_SAVED = 30 # yd: a corner saving less than a second isn't kept
# Retail's flights cut less at a stop than Forever's: half the retraced stretch puts 7 logged flights
# within about 4% (whole: up to 14% off). Fitted on those flights, not yet checked on others.
RETAIL_SHARE = 0.5
# Retail routes the lengths get wrong (about 15% long: the flight cuts past Fairbreeze), with the
# seconds they took, both ways: [(from, to)].
RETAIL_TIMED = {(3134, 3131): 89.2, (3131, 3134): 88.7}


def read(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def spline(xyz, steps=16):
    """Length of the Catmull-Rom curve through the points, ends doubled."""
    c = [xyz[0]] + xyz + [xyz[-1]]
    total, last = 0.0, xyz[0]
    for i in range(1, len(c) - 2):
        p0, p1, p2, p3 = c[i - 1], c[i], c[i + 1], c[i + 2]
        for s in range(1, steps + 1):
            t = s / steps
            q = tuple(0.5 * (2 * p1[d] + (p2[d] - p0[d]) * t + (2 * p0[d] - 5 * p1[d] + 4 * p2[d] - p3[d]) * t * t
                             + (3 * p1[d] - p0[d] - 3 * p2[d] + p3[d]) * t ** 3) for d in range(3))
            total += math.dist(last, q)
            last = q
    return total


def dense(p):
    out = [p[0]]
    for a, b in zip(p, p[1:]):
        n = max(1, int(math.dist(a, b) / STEP))
        out += [tuple(a[d] + (b[d] - a[d]) * k / n for d in range(3)) for k in range(1, n + 1)]
    return out


def length(p):
    return sum(math.dist(a, b) for a, b in zip(p, p[1:]))


def corner(a, b):
    """Yards saved flying through a stop: where b (out of it) retraces a (into it), the flight turns
    across instead of going in and out. Only the unbroken stretch from the stop: paths that cross
    again further out don't count."""
    back, out = dense(a)[::-1], dense(b)[:200]
    i = j = 0
    for k, p in enumerate(back):
        d, m = min((math.dist(p, q), m) for m, q in enumerate(out))
        if d <= TOGETHER:
            i, j = k, m
        elif math.dist(p, back[0]) > 2 * TOGETHER:
            break
    if not i:
        return 0.0
    return max(0.0, length(back[:i + 1]) + length(out[:j + 1]) - math.dist(back[i], out[j]))


def load(paths_csv, points_csv):
    """(from, to) -> the path's points, for every path that stays on one map."""
    points = {}
    for r in read(points_csv):
        points.setdefault(int(r["PathID"]), []).append(
            (int(r["NodeIndex"]), float(r["Loc_0"]), float(r["Loc_1"]), float(r["Loc_2"]), int(r["ContinentID"])))
    edges, fares = {}, {}
    for r in read(paths_csv):
        pair, fare = (int(r["FromTaxiNode"]), int(r["ToTaxiNode"])), int(r["Cost"])
        rows = sorted(points.get(int(r["ID"]), []))
        # (Free ones too: Auberdine and Rut'theran cost nothing. Two paths for one pair: the paid one.)
        if 0 in pair or len(rows) < 2 or len({q[4] for q in rows}) > 1 or fare <= fares.get(pair, -1):
            continue
        fares[pair], edges[pair] = fare, [q[1:4] for q in rows]
    return edges


def build(edges):
    yards = {pair: spline(p) for pair, p in edges.items()}
    out = {}
    for a, b in edges:
        out.setdefault(a, []).append(b)
    corners = {}
    for a, b in edges:
        for d in out.get(b, []):
            if d != a:
                saved = corner(edges[a, b], edges[b, d])
                if saved >= MIN_SAVED:
                    corners[a, b, d] = saved
    return yards, corners


def entries(table, per_line=8):
    items = ["[%d]=%d," % kv for kv in sorted(table.items())]
    return "\n".join("\t\t" + " ".join(items[i:i + per_line]) for i in range(0, len(items), per_line))


def main():
    paths_csv, points_csv = sys.argv[1], sys.argv[2]
    found = re.search(r"(\d+\.\d+\.\d+\.\d+)", os.path.basename(points_csv))
    build_id = found.group(1) if found else "unknown"
    # Forever's builds start with 1. (Retail's: 12.): each client has its own file, Retail's only loaded there.
    forever = build_id.startswith("1.")
    name, flag = ("FlightData.lua", "isForever") if forever else ("FlightDataRetail.lua", "isRetail")
    yards, corners = build(load(paths_csv, points_csv))
    measured = ""
    if not forever:
        corners = {k: v * RETAIL_SHARE for k, v in corners.items()}
        measured = ("\t-- Seconds flown, for the routes the lengths get wrong: [from * 10000 + to].\n"
                    "\tns.FLIGHT_SECONDS = {\n\t\t%s\n\t}\n") % " ".join(
            "[%d]=%.1f," % (a * 10000 + b, v) for (a, b), v in sorted(RETAIL_TIMED.items()))
    lua = """-- Written by Tools/flight-data.py from %s's own TaxiPath and TaxiPathNode tables
-- (build %s). Don't edit by hand. For ns.EstimateFlightSeconds (Camera.lua).
local _, ns = ...
ns.Module("cameras", function() -- (only with Cameras loaded, Modules.lua)
	if not ns.%s then return end
	-- Yards along the path from one flight master to the next: [from * 10000 + to], node ids.
	ns.FLIGHT_YARDS = {
%s
	}
	-- Yards saved flying through a stop without landing: [(from * 10000 + stop) * 10000 + to].
	ns.FLIGHT_CORNERS = {
%s
	}
%send)
""" % ("WoW Forever" if forever else "Retail", build_id, flag,
       entries({a * 10000 + b: round(v) for (a, b), v in yards.items()}),
       entries({(a * 10000 + b) * 10000 + d: round(v) for (a, b, d), v in corners.items()}, 6),
       measured)
    target = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Camera", name)
    with open(target, "w", encoding="utf-8", newline="\r\n") as f:
        f.write(lua)
    print("%s: %d paths, %d corners, %d bytes" % (target, len(yards), len(corners), os.path.getsize(target)))


if __name__ == "__main__":
    main()
