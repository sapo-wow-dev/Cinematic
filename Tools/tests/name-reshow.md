# Name re-show / one-frame size jump: test ledger
Goal: no name drawn at a wrong size for a frame when it shows (the user's video 2026-12-15 11-53-47: a Hippogryph Master's name, 1.5x on its first frame, twice in 7.8 s).
Code: Plates/PlateParts.lua (UpdateLook, DrawName, ns.plateNameCounter.Apply), Dev/NameReshowTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A name hidden and shown again comes back at a wrong size on its first frame? | forever | SOMETIMES: q0e03 yes (2 of 7 shows spiked, 3 more settled wrong); q9600 no (0 of 39) | q0e03, q9600 |
| Q2 | Is our size/measure what moves? | forever | NO: size, px, pxPer identical every frame; the text's effective scale moved (1.0, 0.41, right 0.64) | q0e03 |
| Q3 | Which link of the scale chain is off? | forever | open (q0e03 had no chain; q9600 had no spike) | |
| Q4 | Does ns.plateNameNoCounter remove it? | forever | open (q9600: counter off steady too, nothing to remove) | |
| Q5 | Does a plate re-created (range edge) spike, where a name re-shown does not? | forever | open | run 4 |
| Q6 | Does TARGETING a unit draw the name's first frame big and low? (video 2026-12-15 13-27-19: 2 of 4 targets, frame 256 1.50x wide, ~40 px lower, same centre; frame 80 1.25x; all fixes of 2026-12-15 loaded) | forever | open | run 5 |
| Q7 | On such a frame, is the PLATE's own scale (or UnitFrame's) wrong too, or only our name's chain? | forever | open | run 5 (3 frames before the show are logged) |
| Q6' | (run 8, qc29b) Hostile target, Stonetusk Boar x8, our text: first frame drawn 25 px against 16 settled (1.56x) in 7 of 8 targets, frame 2 on right; es 1.000 on frame 1, 0.640 from frame 2, text scale 1.0, ignoring true, flag true, plate scale 0.640, Apply changed nothing, alpha 1.0 on frame 1 | forever | YES, reproduced | qc29b |
| Q8 | With a hostile target (bar up or fading) does the GAME's name (UnitFrame.name) or ours draw the glitch frame: size / place / alpha / bar alpha over the first 10 frames? | forever | open | run 8 (q5911: our text never showed, the recorder watched the wrong object) |

## Reevaluation before run 4
- Broke: the plan assumed a name hidden and shown again is the video's trigger. q9600: 39 such re-shows, 0 spikes, counter on or off. q0e03's spikes were on one plate (Tharynn Bouden) whose alpha read 0 on all frames.
- Unknown: what the video's blinking really is (a plate leaving and re-entering range, a sight fade, a name toggled by something else); which chain link is off when it does spike; whether the counter is involved; whether alpha 0 shows are relevant.
- Covers: run 4 adds a phase that removes and brings back every plate (nameplateMaxDistance 1 and back), 6 times, counter on, with the same chain logging and every Apply call. If it spikes: the chain says which link, and a next run flips the counter. If it does not: the video's trigger is still unknown and the user is asked for the place (zone, NPC) to run it there.

## Reevaluation before run 7
- Broke: the plan assumed the user targeting NPCs reproduces the video's 1-frame 1.5x (q2452: 13 target shows, all steady; the one flagged was a setup show, flat 1.56x at alpha 0, no spike). Also the place check read GetBottom = nil on every row, so the "40 px lower" half was never measured.
- Unknown: whether a HOSTILE mob's target path (the video's Stonetusk Boar) differs from friendly NPCs; whether "Always show your target's name" (false in q2452) matters; what makes the invisible 1.56x state at alpha 0 and whether it shows when the name turns visible; where the name sits on its first frame.
- Covers: run 7 asks for Tab (hostile only), turns Always show your target's name on, reads the place with a fallback chain (bottom, top, centre, anchor) and logs which one answered per frame. It cannot cover a plate entering range exactly as targeted unless the user does it (the prompt says so).

## Reevaluation before run 10
- Broke: the plan assumed the fix (ns.plateNameSettle) leaves nothing off. q0332: the 7 first-frame glitches are gone (held at alpha 0), but show 1 of the run (the first target, plate fading in, alpha 0.03 to 0.24) drew 15.6 px against 10 held for all 8 frames, scale chain right. Seen in q878c (alpha 0), q0e03, qc29b, q0332: always the first show of a run.
- Unknown: whether that state ends and when; at what alpha it is seen; what makes px 10 against drawn 15.6 (1/0.64) on that show only; whether it is the first-ever show of that text (its px set before the plate's scale settled) or any plate coming in; the place (GetBottom nil) of any of it.
- Covers: run 10 records OUR text for 90 frames (about 1.1 s) from every target: alpha, drawn, px, pxPer, size, ratio, scales, bar alpha; [long] fails when seen frames (alpha over 5%) are 20% off the held px, logging first/last off frame and the alpha range. It cannot cover the place (nil reads) nor a target made while the plate is far; the prompt asks for 8 targets, the first of the run is the one expected to show it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q0e03 | 2026-12-15 | namereshow | Q1 (yes), Q2 (no) | chain not logged |
| q8c5c | 2026-12-15 | namereshow | nothing | wasted: one plate up, no name showing (test-bug: no wait for names) |
| q9600 | 2026-12-15 | namereshow | Q1 (no, here), Q4 partly | did not reproduce; only plates that stayed were cycled |
| q3b87 | 2026-12-15 | namereshow | Q5 (no spike in 57 shows incl. 6 plate removals) | the video's trigger is TARGETING, not hide/show or range |
| run 5 | 2026-12-15 | namereshow 2 (step target) | Q6, Q7 | new step: 6 x (clear, target) + 6 x switch between two NPCs, per-frame size AND bottom edge, plate scale 3 frames before the show |

## Video 2026-12-15 13-27-19 (measured, 60 fps)
Name appears at frames 81, 169, 256, 329. Frames 80 and 256 are the glitch: width 265 / 321 px against 212 settled (1.25x / 1.50x), top edge 45 / 37 px lower, horizontal centre unchanged; fully opaque; the next frame normal. 169 and 329: no glitch. Loaded: the measure-order fix, the re-show reset and the hold (PlateParts.lua edited 13:18, game reloaded 13:26).
| q878c | 2026-12-15 | namereshow 2 | nothing | WASTED (test-bug): TargetUnit/ClearTarget from the step's timer are FORBIDDEN (19 blocked), nothing targeted; the game takes targeting only from the player. Fix: the user targets 8 times (step asks, then Esc) |
| q2452 | 2026-12-15 | namereshow 2 | Q6 no for friendly NPCs (13 shows steady) | hostile untested, place read nil |\n| q5911 | 2026-12-15 | namereshow 2 | nothing | WASTED (test-bug): hostile target with its bar up never shows OUR text (ApplyPlate nameOnly), the recorder watched only ours |
| run 8 | 2026-12-15 | namereshow 2 | Q8 | new [tname] recorder: both names + bar + plate scale for 10 frames from every target event |
| qc29b | 2026-12-15 | namereshow 2 | Q6 yes (7 of 8), Q7: plate scale 0.640 on every frame (the plate is not it) | [tname] alpha read used GetEffectiveAlpha (not a FontString method) so it judged nothing: fixed to GetAlpha; place (GetBottom/Top/Center) nil on every row: unmeasured |
| run 9 | 2026-12-15 | namereshow 2 | the fix: ns.plateNameSettle (PlateParts.lua) holds a name at alpha 0 on its first frame after a hide until its effective scale reads scale x UI (max 3 frames) | expect 0 of 8 seen spikes (q c29b had 7 of 8); frame 1 may read 25 px at alpha 0 (not counted) |
| q0332 | 2026-12-15 | namereshow 2 | the settle hold works: 7 of 7 first-frame 25 px frames held, 0 seen | show 1 of the run drew 1.56x its held px for 8 frames at alpha 0.03-0.24 (unexplained) |
| qcef1 | 2026-12-15 | namereshow 2 | first target of the run: our text drawn 15.625 against px 10 held for ALL 90 frames (alpha 0.03 to 1.0), chain right (size 0.744, pxPer 13.44, ratio 0.64, es 0.64); the other 7 targets drawn = px (16, once 20) | font height vs what our numbers ask not logged; why only the first target |
| run 11 | 2026-12-15 | namereshow 2 | GetFont's size against text.size x pxBase, dirty, counterIgnore, and the ApplyPlate/OwnName trail of the target's plate (first 60 lines) per event | |
