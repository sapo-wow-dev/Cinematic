# Raid Frames > Style, one page: build plan (2026-12-25, user on the mock: "Looks good")

Mock: Tools/raid-frames-one-page-mock.src.html (https://claude.ai/artifact/1rPNiHxgENnMAtkN6EsRAW). Pattern to copy:
Style/UnitPage.lua (the same page for Unit Frames) over Style/RowKit.lua.

## Files
- NEW Style/RaidPage.lua ("Raid Style"), after RaidStyle and RowKit in both TOCs.
- RaidStyle.lua: ns.CreateRaidStylePanel goes; View reads a group's settings one by one. MakeRaidStylePreview: check who else
  uses it before it goes. The dressing code stays as it is.
- Shared with the other page builds: Migrations.lua, Profiles, StylePages.lua, Options.lua, the TOCs. One build at a time.

## Saved settings
- rfOwn_<ID> stays as the gate; under it a setting counts only where set (nil = All's), as Unit Frames does. No DEFAULTS and no
  SHARED_STYLE entry for <key>_<ID>, rfBorder_<ID><part>.
- A border's size and color go with it. "Custom" and By health's "At full" share rfHealthR/G/B: keep that.
- Migration as Unit Frames': gate on -> drop what equals All's, keep the rest; gate off -> drop the copies. Looks must not change.
- Behind the bar (rfBack) shows only with a border other than the game's; its saved value stays either way.

## Check first
- Forever's exported UI code has no horizTopBorder... on a frame: only the group's borderFrame. What do "The game's" border and
  Interface Recolor's Frame color still reach there? Then retail, in game.
- The default green and the background's color, against a game shot.

## Checks
Matrix old look = new look per group over many saves; page views; party raid-style and not; upgrade-check; menu both clients +
--menu-changed; rulewalk; one game run per client with shots beside the mock.
