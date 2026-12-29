# The frames pass out of fights: a small look before it for health, power and cooldown events (fix card)
Fix: each health, power or cooldown event out of fights ran the whole frames pass, and most of them moved nothing.
Found by: the frame pass plan 2026-12-29 (Tools/frame-pass-plan.md; three recordings and three replays)
Code: Core.lua: framesPass.EventLook, OnUpdate (calmSeen, looked), ns.Pace; Frames.lua: ns.CalmLook, tickTables.FightLook, LookEntries, KeepFaded, wake.look, UpdateFrames ("end: calm")
Clients: both
Base: d74c3a2a

## Before / after
- Before: nothing a player sees; 46 of 73 such passes in three replays changed nothing.
- After: in CineMode, out of a fight, every frame settled, the event asks the look; the pass runs in the same tick if an answer moved. The first event after 5 s without one runs the pass as before. ns.perfOld.calmLook: as before.
- Also: with a fall or lost health since the fight, the fight's own Calm end had no wake (only a pass by chance saw it); it has one now.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: Keep up's After combat and Out of combat columns, Fade to, the pet frame, Stay up while recharging, ns.KEEP_UP, swing bars, the pet's mood: each asked by the look. Coming back to life, a cast at an enemy, the power bars' stand-in under a secret share: the pass, as before. A fade starting after a look counts its first step from that look, as from the pass it saved.
- A harder wake in the same tick: kept apart (ns.framesLook), so neither hides the other.
- Other addons: a faded frame set back up is put back by the look that replaces a pass; an addon's own alpha is followed there too.
- Fights: untouched (these events wait for the fight's look there).
- Tests that encode it: fightpassmatrix, passwake, tickrestmatrix, idletick, framesdirty (kept).

## States (the matrix)
what moved (nothing, health or power past one or both columns, the pet, a cooldown that ends, secret health, a keep-up), at rest, in the Calm Timer or as it ends; the event alone, with others in the tick, after a harder wake, there and back, or while a frame fades. Each cell old against new, every frame for 6 s.
Test: Tools/offline/calmlookmatrix.lua forever
Test: Tools/offline/calmlookmatrix.lua retail
Also: framesdirty.lua "timed <scenario>" (recorded minutes frame by frame; the whole pass after each look that said nothing moves nothing). Broken on purpose ("never", "hides", "timed-lookno"): each fails.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: something the pass reads that such an event moves and the look doesn't ask would show up to 5 s late out of fights. Which frame a later tick lands on can shift by up to 0.1 s, earlier or later. In game (q6243, forever): nothing missed in 19 checks, standing still.
