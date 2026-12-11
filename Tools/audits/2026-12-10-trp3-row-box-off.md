# Names: the TRP3 players row is hidden with Total RP 3's Addon Support box off (fix card)
Fix: with Total RP 3 on for the character but its box unticked on the Addons page, the Names grid still had the TRP3 players row (it did nothing: every path into TRP3 is gated by ns.AddonUp)
Found by: checkup 2026-12-10
Code: Support/TotalRP3.lua: ns.TRP3_NAMES_ON (read again at our ADDON_LOADED; the row taken out of ns.NAME_GROUPS and ns.UNIT_NAME_ROWS with the box off)
Clients: both
Base: a918ded0

## Before / after
- Before: ns.TRP3_NAMES_ON = ns.AddonWillLoad("totalRP3") runs as our files load, before CinematicDB is in, so AddonSupport.lua's OffAtLoad answers "not off" (saved settings not in yet). Effects.lua then makes the row. Box unticked: the row is there, greyed by nothing, doing nothing.
- After: at our own ADDON_LOADED (the saved settings in, before any menu is built), the box is read: unticked, ns.TRP3_NAMES_ON goes false and the row leaves the Names grid and the unit rows: hidden, not greyed (the user's rule). Ticked, or Total RP 3 off: as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TRP3_NAMES_ON TRP3Players`, read every hit.)
- Players: those with Total RP 3 on and its box unticked: the row goes. Its saved ticks (nameAlways/KeepTRP3Players) are kept, unused, and back with the box.
- Other features: Effects.lua's wants.trp3 (reads ns.TRP3_NAMES_ON per pass: now false), ns.IsTRP3Player / ns.TRP3PlayersHere (already off through ns.AddonUp); Migrations' loops over NAME_GROUPS run before (Core's ADDON_LOADED frame is made first): unchanged, harmless. Options.lua 13267 and Core.lua's name-row key lists name the key, not the row: unchanged.
- Other addons: Total RP 3's setup (WhenAddonLoads) already skips with its box off (OnLoaded).
- Tests that encode it: Tools/offline/trp3support.lua (box ticked, default: unchanged), Dev/TotalRP3SupportTest.lua (skips without the row).
- Same gap elsewhere (not fixed here): Support/DaylightUI.lua:537 `if ns.AddonWillLoad("DaylightUI_Chat")` is read as files load too: with DaylightUI_Chat on and its box unticked, the Bubble Style page is still taken away and the bubbles style still yields to it.

## States (the matrix)
Total RP 3 on / off for the character x its box ticked / unticked (in the saved settings as the game gives them: in at our ADDON_LOADED, not as files load) x client. Each cell: the row in the Names grid, in the unit rows, ns.TRP3_NAMES_ON.
Test: Tools/offline/trp3rowmatrix.lua forever on unticked
Test: Tools/offline/trp3rowmatrix.lua retail on unticked
(The row is made as the files load, so each state is its own load, its own run. The kit wants every declared cell changed in every Test: run, so the unchanged states are run plainly, pins only: `run.py Tools/offline/trp3rowmatrix.lua <client> on ticked` and `... off ticked`, both clients, all PASS, and 0 changed since a918ded0 by `audit.py diff ... --base a918ded0`.)

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| trp3-row | trp3=on box=unticked part=names-grid | listed | none |
| trp3-row | trp3=on box=unticked part=unit-rows | listed | none |
| trp3-row | trp3=on box=unticked part=on | true | false |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with Total RP 3 on and its box unticked; the row did nothing for them. Not proven offline: the real event order (the matrix's saved settings arrive in a frame made before ours, as the game sets them before ADDON_LOADED); no code builds the Names grid before our ADDON_LOADED (Options pages are made later, lazily).
Performance: once at load: one frame, one ADDON_LOADED, unregistered after; with the box off two short list walks. Nothing per frame or per plate.
