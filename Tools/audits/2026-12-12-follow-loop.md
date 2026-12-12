# Show in rows: two rows going by each other froze the game (fix card)
Fix: the Player frame set to follow the Pet frame, or the Totem timers once those follow None, froze the game, and again at every login as the choice is saved
Found by: checkup 2026-12-12
Code: Frames.lua: ns.IsCombatShowOn, IsListOn, ns.IsCineShowOn (ns.FOLLOW_TURNS)
Clients: both
Base: 1a3ba787

## Before / after
- Before: a row with no tick of its own asks the row it stands in for (the Pet frame and the Totem timers ask the Player frame). With the Player frame following that row, the two asked each other for good. The rule editor greys a row that follows this one, not one that only stands in for it, so it offered the choice. v2.1.54 has it through the Pet frame; the Totem timers' row (305ea05b) added a second way in.
- After: it ends at the Player frame's own tick, so both show as the Player frame did before it followed. Ticks set for the Pet frame or the Totem timers decide, as for any follow.

## Who relies on the old behavior
(`python -I Tools/audit.py refs IsCombatShowOn FollowKey rowFollow`, read.)
- Players: nobody; the old answer never came. A player stuck at login gets in again.
- Other features: the rules, opacity and keys go by ns.FollowKey and Forced, which end by themselves. The grids, Why and the camera rows ask through these three.
- Tests that encode it: none.

## States (the matrix)
The list asked (six, one per kind of lookup), the Player frame's own tick, the Totem timers (following, None, None and ticked or unticked), the Pet frame (nothing set, following the Totem timers), what the Player frame follows. And that the stand-ins alone never go round, which the fix leans on.
Test: Tools/offline/followloopmatrix.lua forever
Test: Tools/offline/followloopmatrix.lua retail

## Meant to change
Only answers that never came ("endless").
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-loop | follow=totemtimers timers=follows | * | * |
| follow-loop | follow=totemtimers timers=none | * | * |
| follow-loop | follow=petframe pet=unset | * | * |
| follow-loop | follow=petframe pet=timers timers=follows | * | * |
| follow-loop | follow=petframe pet=timers timers=none | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a row gone through fewer than 8 times, all but such a circle, answers as before.
Performance: one compare more a lookup, no garbage.
