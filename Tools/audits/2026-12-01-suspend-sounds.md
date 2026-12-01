# Cards: no card and no cue sound while Cinematic is stopped for the session (fix card)
Fix: after a safety stop (/cine panic, an error that kept repeating, a dev test pausing it) cards still fired, and
their cue sounds set the game's Ambience volume for each cue; a cue playing as the stop came kept it held.
Found by: player case (the simprobe dev test, Forever 2026-12-01 06:15:30-06:16:10: paused, then a fight in
Westfall: Sound_AmbienceVolume written by Cinematic x7 while paused); reported by the simulation recorder session
Code: Visions/Cards.lua: ns.Cards.Fire; Visions/CombatSoundRules.lua: ns.PlayCombatSound, ns.PlayAmbienceFile, a
safety-stop clear (ns.OnSafetyStop)
Clients: both
Base: f748fd9

## Before / after
- Before: stopped, a fight starting or ending (and every other card's moment) still showed its card and played its
  cue, setting Sound_AmbienceVolume to the cue's level and easing it back after; a boss kill's or wipe's cue and
  Vitals Vision's low health sound did the same. A cue playing as the stop came held your volume till it ended.
- After: stopped, no card fires (a Test from its page still shows, silent) and no cue or Vitals sound plays: your
  Ambience volume is never touched. The stop cuts a cue playing and puts your volume back at once. /cine resume:
  as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PlayCombatSound PlayAmbienceFile combatHeldAmbience`, read every hit.)
- Players: nothing saved changes; combatHeldAmbience is emptied as the stop gives the volume back (as at logout).
- Other features: Atmosphere/VitalsSound.lua plays through PlayAmbienceFile (silent while stopped, as Low Health's
  flash already is: LowHealth.lua checks ns.IsSuspended). The Cards page's play buttons call PlayCombatSound:
  silent while stopped. Cards' own put-away on a stop (2026-11-25-safety-stop-overlays) is unchanged.
- Other addons: none.
- Tests that encode it: Dev/SimProbeTest.lua's fight step fails on settings written by something else while
  paused: this fix is what lets it pass. Tools/offline/friendrows.lua only sets combatHeldAmbience in a fresh
  profile. No offline check, ledger or engine rule expected a card or cue while stopped.

## States (the matrix)
The path (a fight's card with its cue, a cue on its own, Vitals Vision's sound file), Cinematic running / stopped /
stopped then resumed / stopped while the cue plays, the game's ambient sound on or off, on both clients.
Test: Tools/offline/suspendsoundsmatrix.lua forever
Test: Tools/offline/suspendsoundsmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| suspend-sounds | state=stopped | * | * |
| suspend-sounds | state=mid ambience=on | * | * |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only after a safety stop or /cine panic. Pinned: running and resumed cells unchanged (card, cue, held volume),
ambient sound off unchanged. Not proven offline: a real fight's card timing, the game's StopSound fade: the in-game
step /cine debug overlayguard sounds.
