# Style: a look goes off with its own feature's switch only (fix card)
Fix: an Interface look went back to the game's when any switch over its feature was off (the HUD's Standard Frames took every Interface look with it)
Found by: checkup 2026-12-11 (8e048f13..b8ef32a2)
Code: Core.lua: OneHeld (FeatureHeld, ns.Setting, ns.PageSetting, ns.FeatureHeldOff)
Clients: both
Base: 9145f3a5

## Before / after
- Before: with Interface > HUD's Standard Frames off (CineMode leaves the frames to the game), Unit, Personal Resource, Raid, Action Bar, Cooldown Manager, Bubbles and Minimap Style all went back to the game's look, their Style tabs greyed, though each feature's own Show was on.
- After: a look goes off only with its own feature's switch (Action Bars' Show, Unit Frames' Show...) or Enable Style, as the user picked at the checkup: "Feature's own switch only".

## Who relies on the old behavior
- Players: only unreleased code (813c496b, after v2.1.51): no released player has it.
- Other features: ns.Setting, ns.PageSetting, ns.FeatureHeldOff, Options.lua's HeldLine and Style tab greying all go through FeatureHeld: they now read the feature's own switch.
- Other addons: none.
- Tests that encode it: Tools/offline/lookfeature.lua sets each feature off (its own switch): unchanged. Its Chain() turns the switches over a feature on too: still fine. Dev/StyleLinksTest.lua flips Action Bars' Show (the feature's own): unchanged. Dev/Sweep.lua's TreeCheck follows the feature link: unchanged. The 20 offline checks that broke at 813c496b (the stand-in's fresh install has every page off till a profile is picked, so the HUD read off) pass again.

## States (the matrix)
The look (five with one feature: abStyle, ufStyle, minimapStyle, tooltipStyle, handlePlateStyle), its feature's own switch on/off, the switches over that feature on/off; client. The look's own switches and Enable Style on.
Test: Tools/offline/lookchainmatrix.lua forever
Test: Tools/offline/lookchainmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| look-chain | feature=on above=off | off/off/held | on/on/free |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: unreleased behavior (813c496b) narrowed to what the user picked. Not proven offline: a look's frames repaint when the HUD switch flips in game (they no longer need to: the look doesn't change).
