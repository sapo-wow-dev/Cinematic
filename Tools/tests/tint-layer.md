# Tint layer: test ledger
Goal: the tint colors the world, not what the game draws over it (names, damage numbers)
Code: Atmosphere/Tint.lua (CreateTint), Dev/TintLayerTest.lua, Tools/offline/tintlayer.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Where can a wash sit under nameplate names? | forever | only WorldFrame's own textures | rule forever.plate.draw-order |
| Q2 | Did moving the tint to WorldFrame (02d4df0) start coloring damage numbers? | forever | NO: every place colors them (WorldFrame texture BACKGROUND + OVERLAY, WorldFrame child, parentless frame all red numbers); the old UIParent frame sits over all of those | run 1 (qe41d) |
| Q3 | Any place keeps damage numbers clean? | forever | NO | rule forever.worldtext.under-every-wash |
| Q4 | Who shifts a name's color a little? Druid 255,124,10 set on our name drew 255,123,20 (q065e's shot WoWScrnShot_121526_070516), the panel on the same plate drew exact (20,20,26), chat text exact | forever | NOT our name styling or an overlay: plain text on a plate draws 255,123,20 just as our names do; the same text on WorldFrame is exact with CineMode on and off. Too small to see. Not read: a plate with Cinematic disabled | runs 3, 4 (qf326, qa58e) |

## Plan tree
Q4: plain text on the plate off too -> the game draws a plate's text so, nothing to fix. Only ours off -> ours: compare how DrawName sets it. WORLD off as well -> all WorldFrame text. UI off -> the shot itself.
Q2/Q3 no -> no layer fix. Clean numbers under a tint need our own copy of them over the wash (Combat Text Style already draws its own) or a lighter tint. User's call.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-11-23 | tintlayer (queue qe41d) | Q2, Q3 | the UIParent shot itself caught no number (between hits); the parentless frame, which also sits over WorldFrame, showed red ones |
| 2 | 2026-12-26 | tintlayer textcolor (queue q916f) | nothing | test bug: beside an NPC with its name up it kept waiting (asked the name's IsVisible and GetAlpha, and logged nothing it saw); now our own drawn flag, Steps.ServiceNames and a live count |
| 3 | 2026-12-26 | tintlayer textcolor (queue qf326) | plain text on WorldFrame, CineMode off: exact 255,124,10; plain text on a plate, CineMode on, none of our name styling: 255,123,20, the same as our names | our own name was at alpha 0 (the plate showed a title), so OURS caught nothing; and WORLD and PLATE differed in CineMode too: OFF and WORLDON added |
| 4 | 2026-12-26 | tintlayer textcolor (queue qa58e) | Q4: OURS and PLATE both 255,123,20, WORLDON exact | OFF (the game's plate, CineMode off) took the first plate, a faded one behind a wall: too faint to measure. Not worth another run |
