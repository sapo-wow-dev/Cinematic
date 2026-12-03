# Update tick: the full pace while a second-half fade moves, no hold needed (fix card)
Fix: ns.Pace read the tick's second half (plates, tint, letterbox, music, ready icons, the death screen) only through a hold, so a fade no hold covered stepped once per quiet wait: 0.1 s in CineMode, walking or fights, 1 s out of CineMode
Found by: audit 2026-12-03 (the second-half fades, F1; run q8666)
Code: Core.lua: ns.Pace, idleTick.RestFading and idleTick.NoteRest (new), idleTick.BusyWhy, the tick's second half; Atmosphere/Tint.lua: UpdateTint (tintPace.fading)
Clients: both
Base: e5d1e3b0

## Before / after
- Before: a nameplate coming up as you walk by, a Cooldown Manager When ready icon fading in a fight, the death screen fading after you revive, the tint's inn glow or weather blending, music for a camera, any of these out of CineMode: in 10 steps a second (in CineMode, walking, fights), or 1 a second out of CineMode.
- After: each steps every frame while it fades; the tick goes quiet again as it ends. Redraws that aren't fades stay at the quiet pace: the tint's drift (every 0.25 s by design: 93 of them in q8666's 45 s, 13% of frames) and clock, the bars marked to draw again, the plates' timed roll.

## Who relies on the old behavior
- Players: nothing saved; frame rate cost only while one of those fades runs.
- Other features: Camera/Director.lua (QUIET_STEP while pace.quiet: full while a second-half fade runs), the plate keeper (pace.fight), idleTick.Held / SettleDone (unchanged, RestMoving), RestWhy / RestDue (unchanged: RestFading only adds to the pace). tintPace.busy keeps its meaning (every tick of the second half for a redraw); tintPace.fading is new.
- Other addons: none.
- Tests that encode it: idletick.lua (0 fails), settleholdmatrix.lua (0 cells changed: its "time=after now=plates: quiet" never runs the second half, NoteRest, so it reads the old answer; that cell is now this matrix's), Dev/PerfTest.lua restpace (its c answer: no fade spans at the quiet pace).

## States (the matrix)
Which part moves (none, plates, plates rolling only, a tint blend, a tint redraw, the death screen, the letterbox, the bars marked dirty, music, ready icons), where (CineMode, walking, a fight, out of CineMode, out of it with outside plates), new code or ns.perfOld.restPace (the bench's old).
Test: Tools/offline/restpacematrix.lua forever
Test: Tools/offline/restpacematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rest-pace | part=plates code=new | * | full |
| rest-pace | part=tint code=new | * | full |
| rest-pace | part=deathScreen code=new | * | full |
| rest-pace | part=letterbox code=new | * | full |
| rest-pace | part=music code=new | * | full |
| rest-pace | part=ready code=new | * | full |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: the pace is full for longer (each second-half fade's time; q8666 had plates already full, the tint's real blends rare). A flag left up would hold the full pace: the two found (plates with the page off, the letterbox in a fight) are fixed first (cards 2026-12-03-plates-off-quiet.md, -letterbox-fight-flag.md); music's partial level (ns.music.level between 0 and 1 while managing) not proven to end. Cost: idleTick.RestFading once a second-half run (~7 us; 10 a second quiet: ~0.07 ms a second), the pace reads a field. Not proven offline: the real flags' order in game (perf restpace, its c answer).
