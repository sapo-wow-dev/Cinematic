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

## Title line (video 2026-12-16 03-55-10)
| Q9 | Does the second line (PlateGuild) draw big on its first frame when a titled NPC is targeted? | forever | YES, q3ee8: 6 of 6 titled targets (Pherry Leftee, Darkspear Islands Battlemaster): line alpha 1.0 at 31.25 px against 20 settled on its first shown frame (ours held at alpha 0), twice a second frame at 12.8 (scale 0.64). ign true, scale 1.0 on the big frame | q3ee8 |
Fix: PlateGuild.lua Refresh holds the line at alpha 0 while its name is in ns.plateNameSettle.set; the settle's release refreshes the line (PlateParts.lua). Confirm: namereshow title again, expect 0 seen spikes.

## Reevaluation before run 4 (titleprobe, 2026-12-16)
- Broke: the plan that each fix (measure order, hold, line hold) hides a wrong first frame. q4f11 passes with the holds but the user sees the name appear 2-3 frames late.
- Read from q3ee8 rows (holds not yet on for the line; ours held): a text's first shown frame draws 31.25 px (es 1.0, text scale 1.0); in 2 of 6 events the next frame draws 12.8 px with text scale 0.64 (es 0.41 = 0.64 x 0.64); then 20 px, scale 1.0. Reading of PlateParts.lua ns.plateNameCounter.Apply: it sets scale ui / (the text's effective scale read at scale 1). If that read is 1.0 on the first frame (not the UI's 0.64), it bakes scale 0.64, which double-applies one frame, and a later call corrects it. Not proven: no run logged the counter's reads per frame.
- Unknown: what Apply reads and sets on each of those frames; whether the 31.25 first frame is the game's own (es 1.0 before the UI scale is applied) or ours.
- Covers: step titleprobe (holds off on purpose, verdict expected FAIL): every title row carries the counter's latest call (wanted, changed, text scale, es, ignoring after). Answers Q11. It cannot say what the game reads inside Apply between the two reads (SetScale(1) then GetEffectiveScale): the after-chain gives scale and es only.

| Q11 | q7b74 (titleprobe, holds off): what does the scale counter do on a text's first frames? | forever | In the one event that showed ours with its first frame seen (event 6): f5 first shown frame drew 31.25 px (es read 1.0) with text scale 1.0, ignoring true, NO counter call that frame (the call logged was from before the show, changed false, es 0.64); f6 Apply ran, changed true, scale stayed 1.0, drew 20 px. So no wrong measure was baked (the 12.8 px / scale 0.64 row of q3ee8 did not repeat); the first frame is wrong with the right scale set, and a later call that re-sets the scale makes it draw right. Events 2-5 of the run: neither our name nor its line showed in 10 frames (the game's name drew 21 px): same as q924a (6 of 6), not seen in q3ee8 and q4f11 (6 of 6 showed). Cause of that not known. | q7b74 |
Probe hook bug found: the Apply hook's `wanted` reads nil (Ask passes the counter as self to Wanted(text)); fix before the next probe.

## Reevaluation before run 5 (title + titleprobe, 2026-12-16)
- Broke: the plan that Apply bakes a wrong measure on a text's first frames: q7b74 showed scale 1.0 throughout, the first frame drawn 31.25 px with the right scale set and no counter call, the next frame's call (changed true) drawing 20 px. The holds only hide the wrong frame, at the price of 2-3 frames of delay.
- Unknown: does setting the scale again right after Show (ns.plateNameCounter.Touch: flag toggled, same scale, no measure) make the first frame draw right, with the holds off? Does it also work for the title line (PlateGuild)? Why did our name never show in 4 of 6 events of q7b74 and 6 of 6 of q924a (the game's name drew instead; not in q3ee8, q4f11)? Is that the delay the user sees?
- Covers: step titleprobe (holds off, touch on, 8 targets): spikes mean Touch is not enough. Step title (holds on, touch on) is the regression. Events where our name never shows log the plate's own trail and the bar state. It cannot say why if the trail is empty.

## Reevaluation before run 6 (title, 2026-12-16)
- Broke: run qf415 (title and titleprobe both skipped): our name and its line NEVER showed in 10 frames on 8 of 8 titled targets, the game's own name drawing instead; the trail said "own name at 1.00" with no word of why it was not drawn. Touch could not be judged. Seen before: q924a (3 addons) the same; q3ee8 (1 addon: CinematicDev) our name showed every time; qf415 had 4 addons (ForeverAuras, OpenMap, TrinketMenu too). The cause of the difference is NOT known.
- Unknown: why OwnName ends without drawing (alpha, unit, or the game name unreachable); whether the addon set decides it; whether Touch fixes frame 1 once our name shows.
- Covers: the trail now says which of OwnName's three conditions failed (own name not drawn: alpha, unit, game name usable). The step is the same as run 5. If our name shows this time, Touch is judged; if not, the reason is in the log and the next run is for that.

| Q12 | qf9e7 titleprobe (holds off, Touch on, 8 targets): does a scale set again right after Show fix the first frame? | forever | NO: event 3, our name and its line 31.25 px on their first shown frame (scale 1.0, ignoring true), 20 px from the next, where the counter's call changed. Touch removed. 7 of 8 events never showed our name at all: OwnName got alpha nil (the plate did not ask for ours; "own name not drawn: alpha nil, unit true, game name usable true"), the game's name drew; the step title skipped. | qf9e7 |

## Build 2026-12-16: parked name and title line (plan: names on a target show cleanly, instantly, at the right size)
- Built: our name text and the title line are never hidden: parked (shown, alpha 0), `text.drawn` / `line.drawn` is the explicit flag (ns.PlateNameText, ns.PlateLine2Text, ns.PlateNameOurs read it, not IsShown). A text is made parked as soon as a plate may ask for ours (OwnName's reject branch), the line before it has a title (PlateGuild Refresh). Measure forgotten on REVEAL (drawn false to true), not on hide. Target: no sight fade for your target (plate added as target: sight nil; target change: its fading sight cleared and re-applied).
- Holds kept, shortened to the case that cannot be parked: ns.plateNameSettle now only holds a text MADE this call (first-ever draw); the title line only a line made this very call (0.05 s refresh). Deleted once the run proves frame 1 right with parked texts (step park). ns.plateNameParkOff = the old Show/Hide way (tests); ns.plateNameParkAlpha = the parked alpha (tests: 0 or 0.004); ns.plateTargetFadeOld = the old target fade.
- Step 4 (one name on a target) NOT built: why the plate asks for the game's name stays unknown. The trail now says why per apply ("game name drawn: nameOnly, kept, body, ours, nameAlpha"); the park judge FAILS an event where ours is not visible by frame 2 or the game's and ours both show.
- Test: `namereshow park` (alpha 0) and `namereshow parktiny` (alpha 0.004), any target (hostile, untitled, titled), 10 frames from the target event; ParkJudge. Offline: namereshowjudge (7 park cases), namemeasurematrix (when=direct|parked, the plate's scale changing while parked, both clients), platepool (a parked text counts as not drawn).
- Not known: whether a parked text at alpha 0 draws its first reveal frame right (the run says); retail not run in game (offline: unchanged, pinned 1.56 as before).

## Result 2026-12-16 (runs q65b3, q6e19, q5539, q17cc)
- q65b3 / q6e19: park and parktiny FAILED, our name at alpha 0 for all 10 frames on Kurran Steele (titled Service NPC). The Target row's instant rise (Effects.lua) did not change it.
- q5539 (ms-stamped trail): PlateAlphas said name 1 / text 1 at 0 ms; the plate's text share stayed 0 until 148-1663 ms later. Cause: the plates pass sets a plate again only when a row level or a fade moves; your target's row was already 1. Fix: ns.plates.RefreshTargetNow on PLAYER_TARGET_CHANGED (Effects.lua).
- q17cc: park 0 of 8 failed, parktiny 0 of 8 failed. Our name and its line visible by frame 2, no size or place jump, never beside the game's name. Parked text at alpha 0 and at 0.004 both draw the first reveal frame right.
- Not covered: 15 of 16 events were Kurran Steele (the other: Ad). Hostile and untitled targets, and retail, not run in game.
