# Nameplates: what you can't see no longer pushes what you can (fix card)
Fix: the game keeps plates apart by all that's on them; plates CineMode fades to nothing pushed the ones you see, all at once as a fight starts, and Quest Sense's light lifted plates while it was up
Found by: the user, 2026-12-26 (plates in random places, a flash at the start of a fight); measured in run q3bfd (B198)
Code: Plates/PlateClicks.lua: ns.PlateStack (new), Decide, Clicks.Full, its events; Visions/QuestMarks.lua: Drop, QuestSenseMarks
Clients: forever (retail: untouched, the call not proven there)
Base: e1b64051

## Before / after
- Before: a plate at alpha 0 keeps ~50 px of room; Quest Sense's light 192 px.
- After: no bar and no name to see: no room (a quest mark alone stays right over its unit, and may lie on a bar near it); Quest Sense's light: the plate's own room. A plate you see otherwise: the game's own measure, as before.

## Who relies on the old behavior
- Players: none saved. Plates you see are spaced as before.
- Other features: PlateSleep (its hidden frames aren't measured: no call for them out of a fight).
- Other addons: Better Blizz Plates, DaylightUI, EllesmereUI, ElvUI, FlareUI, Platynator set a box of their own: with one of them, or any addon that draws the plates, ours is never set.
- Tests that encode it: plateclicks, clicksfightmatrix, clickswalkmatrix (clicks as before).

## States (the matrix)
what shows (bar, name, mark, nothing), Quest Sense's light, asleep, when (calm, a fight's start, in one, the plate's next unit), a nameplate addon, client.
Test: Tools/offline/platestackmatrix.lua forever
Test: Tools/offline/platestackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-stack | client=forever shows=nothing addon=none | own | none |
| plate-stack | client=forever shows=mark addon=none | own | none |
| plate-stack | client=forever shows=bar light=yes addon=none | own | plate |
| plate-stack | client=forever shows=name light=yes addon=none | own | plate |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: every faded plate in CineMode on Forever. Proven in game out of a fight (run 4, q7407): a hidden box measures as nothing, and Quest Sense's light no longer lifts. In a fight the game takes the calls with no error or block (run 5, q666c), but where the plates then sit is NOT measured: Tools/tests/plate-stacking.md, Q5 and Q15.
