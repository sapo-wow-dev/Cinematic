# Raid frames: the target outline and ready check mark go with their frame (fix card)
Fix: CineMode hiding the raid frames' (or raid-style party's) Players left your target's outline up alone, an empty gold box; the ready check mark the same
Found by: player case (Papyrus, Discord, 2026-12-11: "targeting a party member also makes the highlight border appear on the party frame even when its hidden", with Heal Vision off)
Code: Frames.lua: SortUnitFrame, SortRaidPart (entry.rsParty), the frames pass's and RowsCouldFade's follows mapping
Clients: both
Base: 1f674bdf

## Before / after
- Before: in CineMode with the Players row hidden, targeting a party or raid member showed its gold outline with nothing in it where the frame was; a ready check's tick or cross showed the same way. Both ignore their frame's alpha (the game's XML: ignoreParentAlpha) and have rows of their own (Target highlight, Ready check: Always ticked to start with), so the Players fade (FadeLooseParts) skipped them.
- After: they go only while their frame's row is up, as their rows' Always tip already says ("whenever its frame shows"): hidden with the Players row (the party's own Players row with Same as raid frames unticked), back with it (Mouseover, a fight, any column that brings Players up). Their own rows still hide them when unticked.

## Who relies on the old behavior
(`python -I Tools/audit.py refs followsRow raidtarget raidready selectionHighlight RaidReadyCheckIcon rspGroup`, every hit read.)
- Players: nobody can have wanted the old state: an outline or mark on a frame that isn't there. Built-in profiles Cinema and Shoulder Cam untick Target highlight and Ready check (cineShow and instanceShow false): unchanged, hidden either way. Migrations.lua raidTargetRowV1/raidReadyRowV1 only add the rows: unchanged.
- Other features: Heal Vision's own outline handling (Visions/HealVisionFrames.lua Outline, 36014719) skips a part CineMode is fading (Free): with Players hidden CineMode now fades the outline, so Heal Vision leaves it, as for any CineMode-faded part. Inspect (UI/Why.lua) explains a following frame already ("It goes with the Players row, which is hidden"). Keybinds: a key group forcing the Players row now forces the outline and mark with it (FrameForced reads followsRow), as it does the party's title.
- Other addons: none (Support/: 0 hits).
- Tests that encode it: none pins the old state. Tools/tests/heal-vision-auras.md:41 ("SelectionHighlight and ReadyCheckIcon ignore parent alpha (left alone)") is about Heal Vision's parts, not CineMode. Dev/PerfTest.lua:3678 notes raidready/SelectionHighlight alphas at every timer pass: see Risk (cost).

## States (the matrix)
CineMode on/off; the deciding Players row hidden or Always (the other row the opposite way, so following the wrong row shows); Target highlight Always or unticked; Same as raid frames or the party's own rows; the client. Outcome: frame, outline and mark alpha on screen.
Test: Tools/offline/raidoutlinematrix.lua forever
Test: Tools/offline/raidoutlinematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| raid-outline-follows | cine=on players=hidden target=always | frame=0 outline=1 mark=1 | frame=0 outline=0 mark=0 |
| raid-outline-follows | cine=on players=hidden target=off | frame=0 outline=0 mark=1 | frame=0 outline=0 mark=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/healauras.lua | the in-game test replayed | every healauras step | group whole parts fight outline (not cineoutline: CineMode's frames pass is raidoutlinematrix.lua's) | the user, 2026-12-11: "Yes, OK it" |

## Risk
Low: anyone grouped with the party or raid Players row hidden in CineMode, every time they target a member or a ready check runs: they see the box gone. Pinned: 16 cells per client, 12 unchanged (CineMode off, Players up, Target highlight unticked with Players up, both party modes). Cost: a following frame can't stand in the frames pass (walked each pass: up to 2 per raid frame, 80 in a 40-raid); only while CineMode fades frames, a table read and the follows check each, no tables made. Not proven offline: the game's own Show/Hide of the outline on target change mid-fade, Mouseover bringing Players (and now the outline) back, pets' frames (raidpets) and raid groups' members (inGroup): the kit step healauras cineoutline (retail follower dungeon) covers the party case in game.
