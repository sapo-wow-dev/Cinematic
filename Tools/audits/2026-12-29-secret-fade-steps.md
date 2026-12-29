# A player frame fading out under secret health: in the cheap steps (fix card)
Fix: while such a frame faded out, the whole frames pass ran every tick of the fade.
Found by: the frame pass plan 2026-12-29 (0, 34 and 75 of 205 to 241 passes in three recordings)
Code: Frames.lua: UpdateFrames (tickTables.fadeOnly), ns.UpdateFadingFrames
Clients: both (secret health or power: Forever, and Retail where the game hides it)
Base: d74c3a2a

## Before / after
- Before: nothing a player sees; the whole pass each tick of the fade.
- After: the pass that starts the fade is whole, the steps carry it and end on the game's curve. A change of health or power still brings the whole pass. The whole pass kept with the ease refused (ns.secretEaseOff), a layout change, a preview, the death fade, immersive. ns.perfOld.secretFade: as before.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: Keep up's shares and Fade to, the ease (UI/PersonalResources.lua), mouseover on a hurt frame.
- Other addons: a player frame of an addon's own (EllesmereUI, FlareUI): secretease "ownsteps".
- Tests that encode it: secretease, fadecheap, unitpartsfade (kept).

## States (the matrix)
the game's frame or an addon's own, every pass whole or the steps in between; each cell is secretease.lua's whole walk.
Test: Tools/offline/secretfadematrix.lua
secretease.lua "steps" and "ownsteps": hurt, healed, hurt halfway out, ticks through the fade, a fight starting and ending, CineMode off and on, Fade to, fade times at 0, the mouse on and off, health and mana both secret, the curve refused, an addon's frame. Broken on purpose ("broken": the steps leave the curve out): fails.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| secret-fade | passes=steps | right, never stepped | right, stepped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the steps draw what the pass draws, by the same call. Real secret health in game (q6243, forever): in the steps, on the curve at the end.
