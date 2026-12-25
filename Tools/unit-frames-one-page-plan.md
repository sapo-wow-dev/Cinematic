# Unit Frames > Style, one page: build plan (2026-12-25, user: "looks great build")

Mock: Tools/unit-frames-one-page-mock.src.html (https://claude.ai/artifact/DPeqDZmXnJL1VN8RUJTRph). Pattern to copy:
Plates/NamePage.lua (page) over Style/RowKit.lua (rows). Same sizes, Undo, Esc, stands for the search, Record for Reset page.

## Files
- NEW Style/UnitPage.lua: both tabs' page code (two pages: "Unit Style", "Unit Cast Style"), after UnitStyle, PlateCastStyle,
  Studio and RowKit in both TOCs.
- UnitStyle.lua: old ns.CreateUnitStylePanel goes; View reads each frame's settings one by one.
- PlateCastStyle.lua: BuildCastPage stays for the nameplates only if still used; the two unit pages go.
- The "Player Cast Style" tab goes (one Cast Bars tab): Options.lua HUBS, StylePages.lua SHOW_IN_TABS + STYLE_PAGES,
  GeneralStyle.lua gallery, CombatBand.lua pages, Changelog.lua's old link, tests. Asked for by its old name, it opens
  Cast Bars at Your cast bar.

## Saved settings
- ufOwn_<ID> and plateCastOwn_<ID> stay as the gate (a theme picked still turns them off). Under them each setting
  counts only where set (nil = All's), as the nameplates' cast bars do since castPlateFollowsV1.
- So: no DEFAULTS and no SHARED_STYLE entry for <key>_<ID>, ufBorder_<ID><part> (a theme would write them all);
  "general" of its own resolved in View. Profiles, sharing, backups: ns.CastPlateDefault widened (it sits above Style's code).
- First own change with the gate off: parked copies cleared, gate on. Last own setting cleared: gate off.
- A border is one thing: its size and color come from where the border does, and are written with it.
- Migration (live, profiles, reset points, backups, deleted profiles, older shared codes; once): gate on -> drop what equals
  All's, keep the rest; gate off -> drop the copies. Looks must not change.
- Cast bars: new players' bars follow All (plateCastOn_<ID> true); every existing save gets false written where it had none.
- Your bar's width counts whatever its look: reset where it wasn't in effect.
- One switch, unitCastStyle, for the tab. Your bar's old switch (playerCastStyle): off while the tab is on = shown on your bar's
  page head till turned on. Tab off with yours on: tab on, target and boss set to the game's.

## Checks
Matrix old look = new look per frame over many saves (offline, old View against new); page views; upgrade-check; menu both
clients + --menu-changed; rulewalk; one game run per client with shots.
