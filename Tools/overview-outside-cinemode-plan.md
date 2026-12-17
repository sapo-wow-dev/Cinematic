# Overview: put Off / CineMode / Always back (B86)

Found 2026-12-17 from a support case (a player's screen dims in fights; asked
where "allow outside CineMode" for the letterbox is).

## What broke

- 325e8c4b (unreleased, next is v2.1.64) hid the four hub tabs of the Cinematic
  page (Options.lua:7304). Off / CineMode / Always (the `outsideCine*` ticks)
  were only built on those tabs (MakeChoices Options.lua:7606, box 7689).
- The Overview rows (UI/OverviewPage.lua, MakeToggle, ~line 346) have one on/off
  pill and no outside-CineMode code. So no menu control sets `outsideCineLetterbox`,
  `Tint`, `Vignette`, `Weather`, `Plates`, `Music`, `Cameras`, `Shoulder`,
  `Skyride`, `Heal`, `Damage`, `Vitals`, `Quest`, `Roll`, `Teleport`, `Duel`,
  `Emote`, `Cards`, `Death`.
- Tools/offline/hubcards.lua:575 still passes: it clicks the hidden tabs.

## Plan

1. Mock first (Tools/*-mock.html, as for the other menu looks): a row with the
   three-button segment (Off, CineMode, Always) in place of the pill, only on the
   pages with ticks; the rest keep the pill. Check it fits a row of a two-column
   tile and a long name in Spanish (the segment is ~150 px; the name has the rest).
   Ask the user to pick the look before building.
2. Share the logic, don't copy it: expose the page to ticks table (OUTSIDE,
   Options.lua:7513, TicksOf) and Picked/Choose (7544-7582) as ns functions,
   used by both the old tabs and the Overview rows. One name per thing.
3. Overview row: `row.ticks = ns.OutsideTicksOf(name)`; with ticks, build the
   segment (made once per row, with the row), painted in the same pass as the
   pill. Choose = same writes as now (`db[tick] = i == 3`,
   ns.FlipPageSwitch, ns.RefreshOutsideCine). Cameras held case
   (CAMERA_HELD, tickHeld) and Inert tips carried over.
4. Keep the saved keys and defaults as they are. No migration.

## Tests

- Tools/offline/hubcards.lua:575: click the Overview row's choices, not a hidden tab.
- Tools/offline/overview.lua: every page that has ticks has the three choices on
  its Overview row, and Always/CineMode set the right keys (Letterbox, Tint, Effects pair).
- Offline Menu Lab: the Overview drawn and layout-checked with the segments (build.py --menu-all).
- Dev overview kit test (Dev/OverviewPageTest.lua, not run in game yet): one click
  on Letterbox Always, key read back, undo. Both clients, gamepad mode set.
- Audit card (/audit): before/after, who relies on the old tabs.

## Performance

Built once per row at first pick, no per-frame work; a paint reads the tick key
(one table read per ticked row, no garbage); clicks run only on a click.

## Existing players

No setting changes. v2.1.63 players still have the hub tabs; v2.1.64 would
lose the control without this fix, so it should land before that release.
