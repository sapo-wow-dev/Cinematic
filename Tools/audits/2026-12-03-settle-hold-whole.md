# Update tick: CineMode, fight and effect holds let go like a hard wake's (fix card)
Fix: CineMode or a fight changing, or an effect wanted on or off, held the full pace the whole longest fade time + 0.5 s, fading or not; a hard wake inside such a hold broke the "whole" anyway; an effect's hold had no grace of its own
Found by: audit 2026-12-03 (the settle hold; the user asked to trace these holds and let them go the same way if every fade flags within the grace)
Code: Core.lua: idleTick.SettleDone, idleTick.NoteEffects (idleTick.Note's busyHard: a log label now)
Clients: both
Base: 5f9765bf

## Before / after
- Before: CineMode coming on or off, or a fight starting or ending, kept the update tick at full pace for the longest fade time + 0.5 s even once everything had finished fading. A target change or cast inside that hold made it a hard wake's, let go early. An effect wanted on or off (the letterbox, tint, weather's screen effects) had no grace: its hold went at once if nothing moved yet.
- After: every hold alike: full pace for SETTLE_GRACE (0.2 s), then while anything it covers moves (a frame fading, plates, tint, letterbox, music, ready icons, a flight), back if one starts before its end (idleTick.Held, settle-hold-end.md). An effect's hold gets its own 0.2 s grace.

## Who relies on the old behavior
- Players: nothing saved; the tick's pace only.
- Other features: the fades CineMode and fights start: the frames pass (ns.framesSettled, set before idleTick.Note in the same tick), and the second half the next frame (RestWhy: CineMode or the fight changed), whose tint (pace.tint ~= cinematic), letterbox, music (pace.cinematic / pace.fight) and plates (SameAsBefore) run at once on that change. Calm Timer: its end comes as a CineMode change; its plate fades (combatCap) flag plates.quiet. Camera/Director.lua: QUIET_STEP sooner after such a change. Tint.lua's effect preview: held by tintPace.Hot (atmoPreview.kind) while it shows.
- Other addons: none.
- Tests that encode it: Tools/offline/idletick.lua "CineMode came on, nothing moving yet: still the whole hold" (changed, below); Tools/offline/settleholdmatrix.lua's CineMode and effect pins (changed, below); Dev/PerfTest.lua settlecheck logs "SettleDone would let go" for these holds (qa630: CineMode off, everything still at +1.55 s).

## States (the matrix)
As settle-hold-end.md: the change, the moment, moving at the grace, moving now, new or old code.
Test: Tools/offline/settleholdmatrix.lua forever
Test: Tools/offline/settleholdmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| settle-hold | change=cine time=mid now=none code=new | full | quiet |
| settle-hold | change=effect time=early now=none code=new | quiet | full |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/idletick.lua | CineMode came on, nothing moving yet | full (the whole hold) | quiet once nothing moves (full while its frames fade) | the user 2026-12-03: "Fix 1 and 2" (asked: "fix 2 changes the CineMode check above") |
| Tools/offline/settleholdmatrix.lua | pin code=new change=cine time=mid: full | full | removed (quiet with nothing moving) | same |
| Tools/offline/settleholdmatrix.lua | pin code=new change=effect time=early now=none: quiet | quiet | removed (full: its grace) | same |
| Tools/offline/idletick.lua | OPEN (not counted): CineMode came on, a cast after: still the whole hold | full | quiet (every hold alike) | same |

## Risk
low: a fade CineMode or a fight starts that raises no flag the hold reads, or raises it later than 0.2 s and later than a frame of every other flag going still, would step 10 times a second after the hold lets go (as a hard wake's). Traced in code: none found; in game (qa630) CineMode going off flagged frames and plates at +0.03 s. Not proven: CineMode coming on in game (qa630's window ended before its idle wait), a fight's start and end in game.
