# Windows: the loot roll lift counts only bars under the rolls (fix card)
Fix: with Drag windows off and a bottom action bar moved to the top of the screen or up a side in Edit Mode, the loot rolls were lifted over that bar, off the screen or high on it (no Need/Greed to click)
Found by: checkup 2026-12-10 (427c61f3)
Code: QoL/CenterPanels.lua: BottomBarsTop, Across (new), PlaceRolls (the Drag windows off branch)
Clients: both
Base: 3b791f75

## Before / after
- Before: Drag windows off, a bottom bar (MainActionBar/MainMenuBar, MultiBarBottomLeft/Right) moved to the screen's top or right edge: the rolls' holder was set 15 over that bar's top, at the top of the screen or past it, not clamped.
- After: a bar counts only when its bottom is in the screen's lower half and it's across from the rolls (left/right overlap); a bar at the top or up a side doesn't, and the rolls stay at the game's spot. A lift that would put the holder past the screen's top isn't made. Bars low and across the middle (the 2026-12-09 case): lifted as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs BottomBarsTop PlaceRolls GroupLootContainer`, read every hit.)
- Players: nobody relies on rolls off the screen. Players with moved bars low and across the middle: unchanged.
- Other features: Visions/RollWindow.lua follows GroupLootContainer's top: it follows wherever the holder is, as before.
- Other addons: unchanged (the holder moves or not; frames' alpha untouched).
- Tests that encode it: Tools/offline/rollliftmatrix.lua (its card 2026-12-09-rolls-above-bars.md): the old 16 cells kept; new cells bars=top and bars=side added. Dev/RollSpotTest.lua step 2: bars low, unchanged.

## States (the matrix)
Drag windows on / off, a spot dropped or not, the bars moved low, in their spots, moved to the top, or up the right side, in a fight or not.
Test: Tools/offline/rollliftmatrix.lua forever
Test: Tools/offline/rollliftmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-lift | drag=off bars=top | * | game's spot |
| roll-lift | drag=off bars=side | * | game's spot |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Drag windows off with a bottom bar moved away from the bottom middle, only when a roll shows or goes. Pinned: every old cell unchanged, both clients. Not proven offline: the real bars' GetBottom/GetLeft in game; whether the lifted rolls cover the extra action button, encounter bar or talking head (they stack above the holder's old spot in BottomManagedFrameContainer); the lift on retail (only Forever was run). Questions in Tools/tests/roll-spot.md.
Performance: per placing of the holder (a roll shown or gone), per bar one GetBottom/GetLeft/GetRight more, the holder's GetLeft/GetRight/GetHeight; no tables, no strings; nothing per frame.
