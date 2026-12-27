# Inspect on nameplates, names and units: test ledger
Goal: /cine why pick works on a nameplate, a name or a unit, with a card of why it shows or not (the user, 2026-12-27).
Code: UI/Why.lua (UnitUnderCursor, ExplainUnit, PlaceOver), Effects.lua (ns.PlateUnitWhy, ns.PlateItemsWhy(only)). Test: Dev/WhyTest.lua `whyunits`.
Offline: `python -I Tools/offline/many.py --clients whyunits whyunitskit`

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A plate or its name measured under the cursor? | all | NO | rule all.plate.position-unreadable |
| Q2 | The mouseover unit there under a frame whose mouse motion is off? | forever | YES (the minimap) | rule forever.minimap.mouseover-needs-the-mouse |
| Q3 | Our frame anchored over a plate drawn? | forever | YES (its health bar) | rule forever.softtarget.plate-and-box |
| Q4 | Same as Q2 under Inspect's full-screen layer, its clicks on? | forever | YES | run 2, rule forever.frame.motion-off-keeps-unit-and-click |
| Q5 | The click stays Inspect's (the target doesn't change)? | forever | YES | run 2, rule forever.frame.motion-off-keeps-unit-and-click |
| Q6 | The box on the whole plate and the card read well? | forever | Box YES; the card covered half of it, moved since (offline only) | run 2, the shot |
| Q7 | Retail | retail | open | not run (Forever first) |

## Plan tree
Q4 no: the layer takes no mouse at all over units, and the click is read by GLOBAL_MOUSE_DOWN (it would target the unit too).
Q5 no: the same way, or a click-only layer in a higher strata. Q6 no: another anchor (UnitFrame, the health bar). The log and shot tell which.

## Runs
- qb228 (Forever, run 1): answered nothing, stopped by the user. The picker took the game's Countdown frame (TimerTracker, setAllPoints, up and empty) everywhere, a gold box round the whole screen, so no unit was ever looked for. The offline rehearsals had an empty frame list. Fixed: frames over half the screen are skipped; whyunits.lua has a full-screen frame.
- q41bf (Forever, run 2): 3 pass, 0 fail, 0 errors, its shot opened (Bragok, Ratchet; the card in its new look by another session). Settled: Q4, Q5, the box of Q6. The card covered half the box and the name: it now stands 0.13 of the screen's width clear of the click. Checked offline (whyunits.lua), not seen in game.
