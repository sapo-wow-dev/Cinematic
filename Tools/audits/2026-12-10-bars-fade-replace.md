# Windows: placed again when the bottom bars fade in or out (fix card)
Fix: with faded-out bars no longer counted (card 2026-12-10-bars-faded-dont-count.md), a window placed while the bars were faded stayed over them when they faded back in, and one lifted over them stayed up after they faded out; the speech-from-behind spot, placed once a session, stayed wherever the first line found the bars
Found by: checkup 2026-12-10 (the user's pick: keep the faded-bars fix and re-place on the fade)
Code: AddonSupport.lua: ns.BAR_SEEN, ns.OnBottomBarsSeen, ns.BarSeenChanged (new); Frames.lua: ApplyAlpha (a counted bar's write crossing ns.BAR_SEEN calls ns.BarSeenChanged); QoL/CenterPanels.lua: rollsGameSpot / rollsLifted (new), HookRollsPoint's hook, the bars-seen callback (the game's spot back, then PlaceRolls); Visions/RollWindow.lua, Visions/QuestTalk.lua, UI/Speech.lua: a bars-seen callback each
Clients: both
Base: 67bb0076

## Before / after
- Before: each window was placed clear of the bars only when it placed itself (shown, laid out, the game placing its roll holder). Bars fading in or out after that moved nothing.
- After: when Cinematic's own fade takes a bottom bar (or a frame holding one) across 0.05, once per crossing, every crossing in one frame coalesced into one call the next frame: the speech spot is worked out again (dropped: kept); the game's roll holder goes back to the game's own spot if ours had lifted it, then PlaceRolls lifts it clear of the bars seen now (a spot the player dropped: PlaceRolls keeps it); Roll Vision's panels (Quality of life left out) placed again by Place (OwnSpot / drag kept); Quest Talk's bubble (Cinematic placed: free, not dragged, not over a head) placed again by Place, its list in its own spot (not dragged) by PlacePanel. Subtitle cards: per card, left as they are.

## Who relies on the old behavior
(`python -I Tools/audit.py refs BottomBarsTop KeepAboveBars PlaceRolls PlaceSpot ApplyAlpha`, read every hit.)
- Players: CineMode players with rolls, Quest Talk or speech from behind up while the bars fade (hover, a fight, CineMode toggled): the windows now move with the bars. Dropped spots never move.
- Other features: Frames.lua's ApplyAlpha (every faded frame's write): one compare added, entry.barSeen (new field). CenterPanels' SetPoint hook now a closure: records the game's point (GetPoint(1)) on the game's own calls only (not inside placingRolls), then PlaceRolls as before. Emote Vision's card over the speech box goes with it.
- Other addons: an addon fading its own bars (Bartender4 / ElvUI fades) isn't Cinematic's fade: no call (those windows wait for their next placing).
- Tests that encode it: Tools/offline/windowsclearbars.lua, rollliftmatrix.lua (no fades: unchanged), hiddenalpha.lua (the fade itself: unchanged), barsfadedmatrix.lua (no fades: unchanged).

## States (the matrix)
The window (speech spot, the game's roll holder, Roll Vision's panels at Down) x the bars fading in after the placing or out after it (CineMode's own fade, ns.UpdateFrames) x Quality of life loaded or left out x client.
Test: Tools/offline/barsfadeagainmatrix.lua forever qol
Test: Tools/offline/barsfadeagainmatrix.lua forever noqol
Test: Tools/offline/barsfadeagainmatrix.lua retail qol
Test: Tools/offline/barsfadeagainmatrix.lua retail noqol
Test: Tools/offline/barsfadedmatrix.lua forever
Test: Tools/offline/barsfadedmatrix.lua retail
Test: Tools/offline/windowsclearbars.lua forever qol
Test: Tools/offline/rollliftmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bars-fade-again | window=rolls fade=out | bottom 119 | bottom 35 |
| bars-fade-again | window=rollpanel fade=out | bottom 119 | bottom 0 |
| bars-fade-again | window=rolls fade=in | bottom 35 | bottom 119 |
| bars-fade-again | window=rollpanel fade=in | bottom 0 | bottom 119 |

(Base moved to 67bb0076, the faded-bars card's commit: from there, bars fading back in lift the rolls again, which that commit alone left low. The speech cells give the same on that base: the matrix reads the lines' floor, which SpeechBehindSpot works out at each call, so the speech box's own spot placed again is not shown here: not proven offline.)
(fade=in cells: unchanged against the base, which counted faded bars and lifted at once; against the faded-bars fix alone they'd be "bottom 0 / 35 / 10" over the bars come back: this card is what lifts them.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: moves windows mid-roll / mid-conversation as the bars fade, which is the point, but a window can jump while the player reads it (one move per fade, not a slide). Not proven offline: Quest Talk's callback (needs a quest window up; its Place() also puts the bubble over a head if the mode is "head" and a plate is there now); Roll Vision's own callback (Visions/RollWindow.lua) only runs with ns.LiftRolls unset, and CenterPanels.lua sets it at load whether or not Quality of life is loaded, so offline (qol and noqol) and likely in game it never runs: CenterPanels moves both; the real game's GroupLootContainer point (put back from GetPoint(1) as the game left it); bars faded by a parent we fade (the walk up 8 parents); hover reveals (they go through the same ApplyAlpha). Bars faded by another addon's own code send no call.
Performance: Frames.lua's ApplyAlpha (runs per faded frame per frame while fading): one compare and a field read added, no call unless the frame crosses 0.05; a crossing: ns.BarSeenChanged walks up to ~13 named bars plus stand-ins, up to 8 parents each (no garbage), and if it's a bar, one C_Timer.After per frame of crossings; the re-places themselves run once per fade (each caller's existing placing code). CenterPanels' hook: a reused table filled on the game's own SetPoint (no garbage).
