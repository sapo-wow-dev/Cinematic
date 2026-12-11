# Cards: the subtitle style goes up clear of the action bars (fix card)
Fix: a card in the subtitle style sits at 0.16 of the screen's height, with its line under it; on a UI about 768 tall (UI scale 1 at 16:9), or with three rows of bars, its words sat on the bottom action bars. Now the shared rule (ns.BarsLift) moves it up just over the bars under it
Found by: the windows-clear-bars plan's left-alone list (Tools/features/windows-clear-bars.md), worked out from the code, then the sweep
Code: Visions/CombatVision.lua: Setup (a subtitle on the real screen, not in a bar, not moved by its own offsets: lifted by ns.BarsLift)
Clients: both
Base: 9f973e8e

## Before / after
- Before: a subtitle card's words at 0.16 of the height (123 on a 768-tall UI), its line under them lower still: over the bars by 9 with two rows and 57 with three on a 768-tall UI, and by 7 with three rows on a 1080-tall one (the sweep).
- After: the same spot when nothing's under it; with bars under it, up till its lowest line is 15 over them (never past the screen's top). In a bar, the lower third, a card moved by its own offsets, and the Cards page's preview: unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs combatStyle subtitle`, read the hits in Visions/.)
- Players: subtitle cards with no bars under them (bars hidden in CineMode, moved, or a big UI): unchanged. With bars shown under them: the card goes up by the overlap plus 15.
- Other features: Cards in a row (ns.ShiftCard) move along x only: unchanged. The toast push skips subtitles: unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/carddrawmatrix.lua (no bar stand-ins: no lift, unchanged); Tools/offline/windowsclearbars.lua (new rows card-subtitle, card-subtitle-768).

## States (the matrix)
The windows-clear-bars sweep's new rows: a subtitle card with a line under it, on a 1920 x 1080 UI and a 1366 x 768 one, x every bar layout x Drag windows off / on, with Quality of life loaded and left out.
Test: Tools/offline/windowsclearbars.lua forever qol
Test: Tools/offline/windowsclearbars.lua forever noqol
Test: Tools/offline/windowsclearbars.lua retail qol
Test: Tools/offline/windowsclearbars.lua retail noqol
Test: Tools/offline/carddrawmatrix.lua forever
Test: Tools/offline/carddrawmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| windows-clear-bars | window=card-subtitle | * | clear |
| windows-clear-bars | window=card-subtitle-768 | * | clear |

## Expectations changed
None.

## Risk
low: one card style, only where it overlapped the bars. Not proven: the real game's subtitle text height (the stand-in measures text near enough), a secret name's width (a fixed 0.3 of the width then). (The stand-in's F.SetUISize went in first, 9f973e8e, so the base runs the 768 rows on the old card code.)
Performance: per card shown, never per frame: one GetStringWidth, at most one GetStringHeight, ns.BarsLift (up to 13 named bars plus the stand-ins, four edges each), no tables, strings or closures; only for the subtitle style on the real screen.
