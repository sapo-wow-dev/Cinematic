# Gamepad ring under the player (Forever, gamepad UI on)

The user's shot, 2026-12-10: a yellow ring flat on the ground under the
character, a notch on its edge, only in gamepad mode. Asked: what is it, and
could Range Vision use it?

## Known (checked)
- No Blizzard Lua/XML in the Forever export draws it (no frame or texture).
- Blizzard_Gamepad/Core.lua:64-68 registers GamepadCompassCustomFilter
  Friendly/Enemy/Boss/Party/Critter as cacheable; no Lua reads them, so the
  engine does.
- Not one of the gamepad UI's temp CVars (Core.lua:15-45).
- Addons can't draw on the 3D ground; Range Vision's rings under you are
  screen frames.

## Open questions
1. Is the ring the "compass"? Which CVar(s) show / hide it?
2. What do the filters change (the notch, the ring, nothing visible)?
3. Does the notch follow your facing, your target, or the nearest enemy?
4. Is it the Self Highlight circle instead (findYourselfModeCircle)?
5. Any compass/ring CVar for color, size or showing it without gamepad UI?

## Plan tree
- Ring gone when one CVar flips → that CVar is the switch; next: can Range
  Vision drive it (on only while a foe is out of range), cost = a CVar write
  per state change.
- Filters change only the notch → it points at units; check which with the
  turn shot + soft enemy line.
- Nothing changes → the ring isn't CVar-driven from Lua: tell the user it
  can't be used, park.

## Runs
- q8324 softtarget compass (2026-12-10, Elwynn, paladin, gamepad UI on):
  PASS, 0 errors. Settled: exactly 5 compass CVars, help lines "Adds X
  icons to the compass's custom filter", all 0 by default; flipping each
  and all 0: nothing changed. No ring under you in ANY of 10 shots (the
  start included), so the run couldn't tell which setting draws it.
  ObjectSelectionCircle read 0 (default 1) as CineMode was just turned off
  (Cinematic's CineMode holds it at 0: Effects.lua TARGET_CIRCLE_CVARS).
  Wasted parts (test-bug): no hands-off box over the shots, the player
  moved through them; the turn ask ended in 0.8 s from that movement;
  Self Highlight flipped one CVar at a time (needs Circle AND Anywhere).
  Fixes: step rebuilt as `ring` (the player shows the ring first, then
  hands off); the kit's shot line now says "you were MOVING".
- run 2, softtarget ring (queued 2026-12-10): state read (target you/who,
  soft targets, circle CVars + holder), you show the ring, then shots: as
  is, target circle the other way, Self Highlight circle+anywhere on, every
  compass filter 1.

- q71b7 softtarget ring (2026-12-10): PASS, 0 errors. You couldn't make
  the ring show by hand ("Can't make it show"). Shots: as is none; target
  circle 1 none (no target; you moved, flagged MOVING 7 yd/s); Self
  Highlight Circle + Anywhere on together: THE RING, a yellow see-through
  disc under you (134140); compass filters all 1: none. Settled: the ring
  is Self Highlight's circle. Rule forever.self-highlight.circle-is-gamepad-ring.

- q377c softtargetkbm ring (2026-12-10, gamepad UI off, hands off): PASS,
  0 errors. 134651 as is: none; 134654 Circle + Anywhere on: the ring.
  Settled: it works without the gamepad UI too.

- q0bbe softtarget arrow (gamepad UI on) and qb466 softtargetkbm arrow
  (off), 2026-12-10: PASS both, 0 errors. You turned side-on and clicked
  "I see the arrow" both times; shots 135446 / 135520 show a small point
  on the rim on the side you face. Settled: the arrow is part of Self
  Highlight's circle, in both modes. (q0bbe's own log copy wasn't saved
  apart: read from softTargetTestLog; the next test ran before a reload.)

- q57a6 softtargetkbm arrowtarget (run 6, gamepad UI off): PASS, 0 errors,
  answer "Where I face", target Forest Spider. Shot 135902: the spider was
  ahead of you (its plate up right, its marker straight ahead), the camera
  behind you, the arrow hidden by your legs. Target and facing pointed one
  way, so it didn't settle facing vs target (test-bug: the ask was hard
  to do with a camera that sits behind you).

- qb7dd softtargetkbm arrowtarget (run 7): FAIL on its own check, no
  target at the click (nothing made sure of one first; the step now waits
  for a target before the main ask). Shot 140107: side-on facing left, no
  target, the arrow plainly on the left rim. Settled: with no target the
  arrow points where you face (q0bbe, qb466, qb7dd).
- Stopped here (2026-12-10): target vs facing can't change the answer to
  "can we control where it points?". An addon can't turn you or pick your
  target (both need your input), so either way Cinematic can't aim it.
- q6782 (feature session run 1) softtargetkbm highlightfight: PASS 2/2,
  findYourselfAnywhere written 1 and 0 in a fight under lockdown, read back.
- q9af0 (feature session run 2) rangehint selfhighlight, the built Self
  highlight tick: PASS 5/5, 0 errors/BLOCKED, CineMode on. Out of range
  (stand-in answer, a Stonetusk Boar targeted): Anywhere 1 + Circle 1, shot
  142258 shows the ring at your feet; in range: all back to yours (0), shot
  142302 no ring; out again, then the tick off: yours back, nothing left in
  savedCVars. Not covered in game: CineMode's "Self highlight off" holding
  at the same time (it held nothing on this character: "raid one held by:
  none"); that path is proven offline only (rangelooks.lua).
- q2846 (feature session run 3) rangehint selfhighlightcine: PASS 3/3, 0
  errors/BLOCKED. The HUD Self highlight row off everywhere, CineMode on:
  in range "Self highlight off" holds (Anywhere/InRaid/InBG 0); out of range
  ours takes over (Anywhere 1, Circle 1, raid and BG back to yours 1, held by
  none), shot 143442 the ring; in range again CineMode's off holds again,
  your parts back (shot 143446, no ring). Settled: the step-aside works in
  game too.

## Reevaluation before run 7
Broke: run 6's ask (face away from the target, side-on to the camera) is
hard with the camera behind you; it took the shot with the target ahead.
Unknown: does the arrow point where you face or at your target.
Covers: arrowtarget reworded as 3 numbered moves (target, face away, turn
only the camera till you see yourself side-on AND the target's plate); the
shot then shows the arrow and the plate on opposite sides, or not. (A
plate's screen place can't be read: memory plate-screen-position.)

## Reevaluation before run 4
Broke: run 1 had no hands-off box over its shots (you moved) and set Self
Highlight one CVar at a time; fixed in run 2 (ask first, then hands off;
both CVars together) and the kit now flags shots taken while moving.
Runs 2 and 3 settled what they asked (the ring = Self Highlight circle,
gamepad UI on and off).
Unknown: the arrow (notch) the user saw on the rim. Our ring shots had the
character facing away, so that part of the rim was behind its legs. No Lua
option draws it (Blizzard CombatOverrides.lua: Circle / Outline / Icon
only) and the ground art isn't in the interface art export.
Covers: one step `arrow` on both tests (gamepad UI on and off, queued
together, one Run all): circle on, you turn side-on and say if you see the
arrow (your answer plus a shot), put back.

## Not known
- Why it showed in the user's first shot: the stored values now read 0 and
  0, held by nothing in Cinematic. Not checked: what they were then.
- Color/size settings for it.
