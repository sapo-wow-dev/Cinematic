# Plan: names on a target show cleanly, instantly, at the right size

Goal (the user, 2026-12-16): when you target an NPC, its name and title line appear on the
frame you target, at their final size and place, and don't change afterward.
Decision (the user): the target's name skips the fade.

## What we know (from runs q3ee8, q4f11, q7b74, qf415, qf9e7; ledger Tools/tests/name-reshow.md)
- The game draws a text's first frame after Show() at the wrong scale (1.56x: 31.25 px against
  20), whatever we set that frame. Setting the scale again after Show (Touch) did not help
  (qf9e7, Q12). The next frame is right.
- The holds (ns.plateNameSettle, the title-line hold) hide that frame by keeping the name at
  alpha 0 for 1 to 2 frames. That is the delay the user sees.
- On most titled targets in the test our name is not drawn at all: ApplyPlate gives OwnName
  alpha nil and the game's own name draws (21 px against ours at 20). Cause not known.
- The fade-in seen in the trail (sight 0.04 to 0.6) is the plate-added sight fade, not the target's.

## Not known
- Why the plate sometimes asks for the game's name instead of ours on a target.
- Whether the game's name and ours differ in size and place (a swap would be a resize).
- Whether a text shown at alpha 0 gets its first frame drawn right, or the game skips it.
- Whether the same holds on retail (a different path).

## Build (one build, one test run, one commit)
1. Never hide our name text or its title line: park them (shown, alpha 0). Appearing is an
   alpha change, so there is no first frame after Show. "Drawn" becomes an explicit flag;
   ns.PlateNameText and the title line look at it, not IsShown. Create the text parked when
   the plate first has none.
2. Measure on reveal (alpha 0 to visible) in place of the forget-on-hide step. The 0.3 s size
   hold stays.
3. Delete the holds once the run proves it (settle, its OnUpdate, the title-line hold).
4. One name on a target: find why the plate asks for the game's name, then either ours always
   draws on a target or the game's is matched to ours in size and place.
5. Target skips the fade: no sight fade for your target's name (a plate added as you target
   it, or still fading).

## Test (one run)
The namereshow title step extended to hostile and untitled targets, each recorded 10 frames
from the target event. Fails if: our name or its line is not visible by frame 2; any visible
frame is off its final size by 20% or its place by 6 px; or the game's name and ours both show.
Park alpha 0 and a tiny alpha (0.004) both run, in case the game skips drawing at alpha 0.
Offline: extend the name-measure matrix with the reveal step, including a plate whose scale
changes while the text is parked; platepool's "ours drawn" check must count a parked text as
not drawn. Check the video again with the frame measurer if a new clip is recorded.

## Before commit
Retail path checked offline; no saved setting changes; audit card, What's new check, perf
measure. Performance: no per-frame cost added; one alpha write replaces each Show and Hide;
one size measure per reveal; a parked text costs one text object per plate.

## Fallback
If a parked text still draws a wrong first frame: keep the holds, shorten them to the one
frame they need, and say so.
