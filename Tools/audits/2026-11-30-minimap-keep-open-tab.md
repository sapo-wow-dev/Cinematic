# Minimap: Keep Open a tab inside Show Advanced (fix card)
Fix: Keep Open was its own icon tab beside Show Advanced; the user wants it a tab inside Show Advanced, so Show Advanced off stops it too
Found by: audit 2026-11-30 (the user: "should keep open be a tab in show advanced?" ... "Yes, move it")
Code: Frames.lua: ns.SHOW_IN_CHILDREN; Options.lua: CreateMinimapPanel; Style/StylePages.lua: SHOW_IN_TABS.minimap
Clients: both
Base: fd1b014

## Before / after
- Before: the Minimap icon's tabs were Show, Show Advanced and Keep Open. Keep Open had its own switch beside Show
  Advanced's: Show Advanced off, Keep Open still kept the minimap up (indoors, zones, a tracked quest, tracking).
- After: the icon's tabs are Show and Show Advanced. Show Advanced has three folder tabs: Reveal, Keep Open (its own
  switch still, minimapKeepOpen) and Dot names. Show Advanced off stops Keep Open too; its saved setting is kept.

## Who relies on the old behavior
(`python -I Tools/audit.py refs minimapKeepOpen`, every hit read.)
- Players: anyone with Show Advanced off and Keep Open on (Migrations step 26 split them on 2026-11-17, one off before
  = both off, so only a player who turned Show Advanced off after that and left Keep Open on). Their minimap now stays
  faded where Keep Open kept it up. Built-in profiles: Blank Slate and Subtle have minimapKeepOpen=false (no change).
- Other features: Frames.lua's frame pass reads ns.PageOn("minimapKeepOpen") (now under handleMinimap); Why.lua's
  AdvancedWaiting reads it the same way (consistent); Profiles/ProfileModules turns both off together (unchanged).
- Other addons: none (no Support/ hit).
- Tests that encode it: Tools/offline/perfgatesmatrix.lua (minimap-tracking: page=off keepOpen=on read the tracking
  list, reads=2; now reads=0), rulewords.lua and Dev/RuleWordsTest.lua (set and put back the setting only: kept).

## States (the matrix)
The Minimap icon's Show switch (showInMinimap), Show Advanced's (handleMinimap) and Keep Open's (minimapKeepOpen),
each on or off; the Interface hub's switch on. Each cell: Show Advanced and Keep Open as the frames read them.
Test: Tools/offline/minimapkeepopenmatrix.lua forever
Test: Tools/offline/minimapkeepopenmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| minimap-keep-open | show=on advanced=off keep=on | advanced=off keepOpen=on | advanced=off keepOpen=off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/perfgatesmatrix.lua | minimap-tracking page=off keepOpen=on | reads=2 | reads=0 | the user 2026-11-30: "Yes, OK it" |

## Risk
low: only a player with Show Advanced off and Keep Open on sees a change (their minimap fades where Keep Open kept it
up), and the user asked for exactly that. Pinned: every switch combination, both clients. Not proven offline: the
Keep Open tab's look and its switch in game (the Minimap page's tab rows, /cine debug dotname tabs and menu steps).
