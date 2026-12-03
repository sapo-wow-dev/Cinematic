# Recent allies plan (Forever only)

The game shows recent allies' names over heads in a light blue. In CineMode our
name-only plates replace those names, so the blue is lost. This brings it back,
on by default: a Recent allies row on Name Style (the look) and on the Names
grid's Players tab (Show in). Ledger: Tools/features/requests.md, 2026-12-03.

## What the probes settled (/cine debug recentallies, Forever, Stormwind)

- qd565: the list is ready at load; IsRecentAllyByGUID is yes for every ally on it,
  no for you and a made-up GUID; 0.0003 ms a call, no garbage.
- q9349: the game's color table has RECENT_ALLY_FONT_COLOR = 0.325, 0.788, 1 (#53c9ff).
- q9de2: stateData.currentLocation is the ally's zone, as GetRealZoneText words it
  ("Burning Steppes" vs your "Stormwind City"); offline allies read "Offline".
- Engine rule: forever.recent-allies (Tools/engine/rules/nameplates-units.lua).

## Gate

Both rows only where `not ns.isRetail` and C_RecentAllies.IsRecentAllyByGUID exist;
on retail they're left out of NAME_ROWS / NAME_GROUPS (hidden, not greyed).

## 1. Name Style (look), Plates/NameRowLook.lua

- NAME_ROWS: { key = "RecentAllies", label = L["Recent allies"], parent = "Friends" },
  after Group members' minions.
- Defaults of its own, not "inherit" (on by default; Default and Reset bring it back):
  Colour = true, Friends = "ally". So class colors set on Friendly players or
  Default don't cover allies, as the game's names don't.
- PlateParts FRIEND_COLOURS.ally = RECENT_ALLY_FONT_COLOR (fallback 0.325, 0.788, 1);
  the choice "Recent ally blue" on the row's Friendly players color.
- NameRowOf: with no row edited (NameRowsOwn false) only a friendly player that's an
  ally is sorted (to RecentAllies), everything else stays "all" as today. With rows
  edited, KindRow checks it after the group check. Kept per plate as now; a secret
  GUID falls back to Friends and isn't kept.
- RECENT_ALLIES_CACHE_UPDATE / RECENT_ALLY_DATA_UPDATED: wipe the rows, redraw names.
- NAME_COLOR_PARTS (Style/Studio/Frames/Names.lua and Options.lua):
  RecentAllies = { class = true, Friends = true }. Preview SAMPLES / SPOTS: a sample.

## 2. Names grid (Show in), Effects.lua

- NAME_GROUPS: { key = "RecentAllies", label = L["Recent allies"], indent = true,
  plate = true, plateOnly = true, unitRow = true, cvars = {}, ofKind = "Friends" },
  after Group members' rows; GROUP_SECTION players; Players and Friendly tab lists.
- Core: nameAlwaysRecentAllies = true (on by default) and the row in the
  nameCombat / nameIn / nameGroup / nameAlways default lists.
- InUnitRow("RecentAllies"): kind Friends and an ally, by a [guid] = bool table
  wiped on the list events (plate passes never call the game). UnitRowActive: true
  while the row is ticked and an ally is here (below). unitRowLevel.RecentAllies.
- GROUP_NAME_ROWS renamed UNIT_NAME_ROWS (no longer only the group's), RecentAllies
  added: the name loop (:3167) and /cine why (:4011).
- Plates: FRIEND_ROWS.allies = { "RecentAllies" }; FriendWants / FriendPlayersHere
  turn friendly player plates on for it ONLY while an online ally's currentLocation
  is your GetRealZoneText (else nothing changes: no plates, no cost). Worked out from
  a kept count, made on the list events and ZONE_CHANGED_NEW_AREA, not per pass
  (GetRecentAllies builds a table). Location nil (hidden): counts as here.

## Tests

- Offline: extend Tools/offline/guildlinestylematrix.lua (loads NameRowLook): ally
  row + #53c9ff; stranger Default; group member stays Group members; secret GUID
  falls back, not kept; class colors on parents don't cover it; Show in turns plates
  on only with an online ally in your zone; both clients (retail: no rows).
- In game: recentallies step 4, CineMode on, gamepad false: a friendly player plate
  near you made an ally for the test (IsRecentAllyByGUID and the list stubbed, put
  back), our name reads #53c9ff, other players' don't, the Show in row brings only
  that name up and friendly player plates come on only with the "ally" in your zone.
  Needs a friendly player near (Stormwind).
- turnlag with an ally "in your zone" (stubbed) to measure the plate cost.

## Not known

- Whether currentLocation updates live as an ally moves (an event, or only on asking:
  TryRequestRecentAlliesData). Seen: Calmetwe read "Wetlands" at 14:45 (qf29f) and
  "Dun Morogh" at 14:50 (q6c48), with /reloads between, so it changes across a
  reload; within a step no ally moved and no RECENT_ALLY_DATA_UPDATED came (0 events).
  If it goes stale, re-ask on zone change.
- Whether IsRecentAllyByGUID answers for plates in fights (secret GUIDs).
- Whether the game's names use RECENT_ALLY_FONT_COLOR exactly (by its name).

## Built (2026-12-03)

As above, with these changes: no Nameplates-grid unit row (unitRowLevel) for it (that shows
whole plates); the Names row's level waits for ns.RecentAllyHere instead. FriendPlayersHere
unchanged (out of CineMode / in instances our names aren't on plates). The test's ally is
ns.recentAllyStandIn (never C_RecentAllies swapped: taint). The gate ns.RECENT_ALLIES_ON is in
Core.lua (Effects.lua loads before NameRowLook.lua). In game recentallies 4 q6c48 7/7: frame
time camera still 12.6 ms elsewhere vs 12.2 ms here (5 plates, Wetlands). Duel Vision (on by
default) holds friendly player plates in CineMode once on, so the gate saves little for most.

## Performance

- Look: one call per friendly player plate as it comes up, kept; no garbage.
- Show in: kept table reads per plate; friendly player plates only while an online
  ally is in your zone, so a city with no ally there costs nothing new.
