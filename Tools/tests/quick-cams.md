# Quick Cams: test ledger
Goal: one-off camera moves on a key each or one wheel (dev copy only).
Code: Camera/QuickCams.lua, Camera/CameraScripts.lua (PlayCameraScript carry, EndCameraScript). Offline: Tools/offline/quickcams.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A key on a plain button sends down and up (hold to peek) | forever | YES, by an override binding | run 1 hold, rule forever.input.override-click-down-and-up |
| Q2 | Each move plays, returns, zoom back where it was; the turn looks right | forever | YES: back to the starting view, zoom within 0.1 | run 1 moves (shots) |
| Q3 | A move over another still returns the zoom | forever | YES, 7.1 -> 7.3 | run 1 over |
| Q4 | Wheel and page draw right (icons, ticks, slider, dropdown) | forever | YES | run 1 shots |
| Q5 | Keys set on the page (saved CLICK bindings) work after a /reload | forever | open | seen in use |
| Q6 | A macro "/click CinematicQuickBar..." from the controller bar plays, nothing blocked | forever | YES: plays, again returns; 0 blocked | q7058 press |
| Q7 | The game's controller bar editor puts our macro on the bar | forever | YES (user put both on; the test looked in the wrong slots) | q7058 bar, shot |
| Q8 | CreateMacro takes the icon by its file's name | forever | YES (134333, 132294) | q7058 make |
| Q9 | Right stick up reads y positive; the wheel's pick stays as it rests | forever | y up is positive (GamepadRadial.lua ProcessInput, atan2(y, x)); pick stays (q7058) | source, q7058 |
| Q10 | The hidden row is found by the mouse, clicked, and the four tabs draw right | forever | YES: found, two clicks, tabs draw. How the shown row looks: not seen (no shot has it) | qc9d6 |
| Q11 | A second press of the Wheel icon closes the wheel on a controller | forever | NO: user says it gets stuck, 15 s, no error; cause unknown | q7058 wheel (issue) |
| Q12 | Our frame gets the "Camera" stick events (the zero on let go too), and returning false holds the camera still | forever | open (game code: InputAxisBinding.lua) | |
| Q13 | The game's wheel art draws in our frame, highlight turned to the pick | forever | open | |
| Q14 | An override on PADRSTICK closes the wheel | forever | YES | q4ac2 |
| Q15 | Do the wheel's icons and names sit on the game's spots (ns.PadWheel, shared with the Menu wheel), names uncut? | forever | YES: 7 of 7 on the spots, none cut, shot right | qbf01 layout |
| Q16 | The wheel left on screen (quickHud): shows at 45% and 40% size, a click plays a cam, a running cam shows, Move shows the dot and Done, Done keeps the spot | forever | YES: 11 of 11 pass, shots reviewed; the top-right default sat on the minimap, moved to the left edge and confirmed clear of it (q6be4 11 of 11) | q959a, q6be4 |

## Plan tree
Q6 blocked or silent: a SecureActionButton macro instead. Q8 question-mark icon: give the fileID. Q9 wrong slot: flip y from the logged reading. Controller (2026-12-20, mock Tools/quick-cams-bar-icons-mock.html): action bar macros, not a pad button of ours.
Q1 no up: hold goes by an OnUpdate on IsKeyDown, or "Hold or tap" is dropped. Q2 a move wrong: fix its steps from the shots and the camera script log lines.

## Runs
| Run | Date | Command | Answered | Still open, and why |
|-----|------|---------|----------|---------------------|
| 1 (q603d) | 2026-12-19 | quickcams, Forever | Q1-Q4, 14 pass | Q5: in use. After the run: zoom speed capped at 50 (spin over zoom out asked about 60, refused), offline only so far |
| 2 (q2b43) | 2026-12-19 | quickcams moves, over | 9 pass: 50 is the zoom speed top; moves still return with the cap | Zoom creeps out after long zooms: 7.3 -> 7.4 (Zoom out), 7.4 -> 7.6 (Reveal), 7.6 -> 7.7 (over); cause not looked into |

Zoom creep, root (2026-12-19): the game rounds each zoom ask short; with smooth zoom off, StepZoom counted the asks and never asked for what was left. Fixed after the path's end (Camera/CameraScripts.lua); Tools/offline/zoomland.lua failed by 0.14 before and passes. Run 3 checks each move returns within 0.05.

Run 3 (q646d, 2026-12-19, Forever): 9 pass. Each move back within 0.01 (7.75 -> 7.78 over three long zooms). Screenshots match. Still open: Q5 only.

q7058 (2026-12-20, quickcamspad): 6 pass, 2 skipped. Q6-Q9 answered. Wheel stuck (Q11); the camera also turns while the stick aims. The game's GamepadRadial aims the same way but picks when the stick is let go, R3 cancels.
qc9d6 (2026-12-20, quickcams page row): 9 pass. Q10.
qf578 (2026-12-20, quickcamspad): 5 pass, 2 fail. Q12 YES (camera held). "Up plays the top move" failed by the test: its hand-fed pick was chosen by a resting reading, playing Look back; the real push then toggled it off. Cancel: the wheel closed but a move was playing; which path isn't logged.

q490a (2026-12-20, quickcams): 2 pass, 2 fail, 1 skip. Q5 YES: F9 was already saved for the wheel, and after the reloads a tap opened it (Look back picked and played). The two key steps are removed: F9 was taken, so one FAIL is theirs. "Its key again closes it" failed, cause unknown (the next run logs what hides the wheel). The shot was black: the backing went behind a full-screen frame.

qd440 (2026-12-20, quickcams wheel): 3 pass, 0 errors. The mouse wheel draws right (shot) and its key again closes it. q490a's one failure didn't come back; its cause isn't known.

## Reevaluation before run 4
- Broke: the test assumed no stick reading arrives without a push; and nothing logged how the cancel closed.
- Unknown: whether let go plays the pushed move (Q11); whether our PADRSTICK override gets the click, and if not whether reading the pad does (Q14); how the wheel art looks (Q13).
- Covers: the wheel step: a shot with the pad's events off (Q13), a real push (Q11), a click logged by override and result (Q14). The mouse look isn't in it.

q4ac2 (2026-12-20, quickcamspad): 8 pass. Q11 YES (let go played Spin). Q13 YES (shot: art and highlight right). Q14 YES (the override got the click). The pad-button read added as a backup was removed. qf578's cancel "fail" was likely the test: a move on its way back still counts as playing.

## One-page menu (2026-12-20)
Mock Tools/quick-cams-one-page-mock.html. No tabs; each move has a saved spot (quickSlot_<id>, 0 removed); the panel's icon drags a macro to a bar; the on-screen row is gone (in git history, 7ada0d86). Offline: quickcams.lua passes; Menu Lab clean, both clients.
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q16 | Do the new page's parts draw right (rounded art, spots, panel, slider), nothing covering the buttons? | forever | YES but: empty spots filled solid, wheel circle jagged, a scrollbar on the second open (fixed or logged, run 2) | q8449 shots |
| Q17 | Does the panel's icon, dragged, land on an action bar as our macro? | forever | YES, slot 69 | q8449 drag |
| Q18 | Does a removed cam leave its place empty on the wheel? | forever | YES (shot); the FAIL was the test's count | q8449 spots |

qc2df (2026-12-20, quickcams spots page): 14 pass, 0 errors. Q16 and Q18 closed (shots: rings, smooth circle, scroll range 0 on every state, also opened again; why q8449's scrollbar showed isn't known). Not run in game: drag on the wheel, Move, right-click remove; the page with a controller.

## Fly-by fix and Stop (2026-12-20)
Cause: a fly-by on foot never woke the sleeping orbit, so nothing stepped it (user's log: no turn speed taken in 7.6 s; the old step passed on "switched on"). Also: from behind you, no 1.5 s line-up of nothing. Stop: key, macro, and the wheel's middle (lit only while a cam runs).
- Q19: does a fly-by started from a sleeping camera turn, and does Stop end it?
- Q20: the wheel's middle idle and during a cam; Stop sends Zoom out back; page fits.
q42c3 (2026-12-20, quickcams flyby stop): 6 pass, 0 errors. Q19 YES (orbit was asleep, camera turning at 4 s, shots differ). Q20 YES (middle grey idle, red "Stop Zoom out" during; zoom back 8.04 -> 8.05; page fits). Not run in game: a real click on the middle Stop, the controller stick click, the Stop key or bar icon.

## Portrait, Turnaround and the Stop button (2026-12-20)
Mock Tools/quick-cams-wheel-mock.html, A. Eighth cam Portrait (turn 180, zoom in, stays); Fly-by is named Turnaround; the wheel's Stop is a red round button below the middle, only while a cam runs.
- Q21: does Portrait show your face and come back? Does the new button draw right, and do 8 icons and names sit uncut?
q7e99 (2026-12-20, quickcams portrait stop layout): 7 pass, 0 errors. New button and 8 tiles draw right (shots). Portrait turns to your front and returns, but from above: the hat hid the face. Fix: tilt 15 as it turns.
q0eae (2026-12-20, quickcams portrait): 1 pass, 0 errors. With the tilt the face shows (shot; cat form, so no hat tried), zoom 7.95 back to 7.95. The face sits low: the action bars cover its mouth with CineMode off.
q9012 (2026-12-20, quickcams moves over layout): 10 pass, 5 fail, 0 errors. Every cam ends by itself (spin 4.3 s, back 6.7, side 8.1, out 11.6, portrait 10.8, reveal 13 to 19, hero 27.4); one at a time, scroll ends one, new icons draw. ZOOM BROKEN: Zoom out's way back slid from 4.7 to 0.0 with nothing asked (zoom guard 21:24:38), Hero (asked 6 yd) sat at 39, Reveal dipped to 0.0; after values off by up to 4.5 yd. Cause not proven; suspect the script zoomer changing cameraZoomSpeed while an ask is still running. Portrait's "never closer than 5" fail is the test's (it started at 4.36). The character was running throughout.

## Reevaluation before run 7
- Broke: the runs took the script zoom as proven (q646d: every move returned within 0.05 yd) and judged only the end value; run 6 judged the lowest and highest zoom too and the zoom was far off.
- Unknown: does a zoom asked once at one speed land where asked, where the steered one does not (30 yd and 2 yd)? Sent back mid-zoom, does it return? Stopped mid-zoom, does it stay within the asked distance? Do all cams then come back to their start?
- Covers: all of them in this run. "zoom" runs steered and asked-once side by side, then the two mid-zoom cases; "moves" runs every cam. Not covered: retail, and the other cameras, which keep the steered zoom.

q0d6a (2026-12-20, quickcams moves zoom, standing still): 15 pass, 0 fail, 0 errors, 12 shots looked at. Every cam back to its start zoom; one-ask zooms held 38.00 and 6.00 as asked; sent back and stopped mid-zoom fine. The STEERED zooms landed too (37.99, 6.00), so this run did not reproduce q9012's overshoot and the cause is still unproven. Difference left: in q9012 the character was running at 7 yd/s. Untested: one-ask zooms while running. Hero shot takes 20 s.

qd722 (2026-12-20, quickcams moves run; a ghost, the running part at 8.8 yd/s): 26 pass, 2 fail, 0 errors, 11 shots looked at. One-ask zooms landed and returned while running (38 held, back within 0.02; highest read 39.00 on that far trip). Every cam 6.5 to 9.2 s except Hero 10.8 and 10.9 (the 2 fails). After the run: Hero's circle 5 -> 4 s (quickHeroLap), not measured in game.

q1683 (2026-12-20, quickcams moves stop): 25 pass, 0 fail, 0 errors, 11 shots looked at. Turnaround 11.1 s, Hero 13.0, the rest 4.7 to 9.6; every zoom back. Wheel's Stop: a big red circle, no text; an empty middle when nothing runs.

## Reevaluation before run 10
- Broke: nothing in the code paths; q1683 passed 25/0. Later rounds come from how the cams feel (speed, delay, look), which the runs never judged.
- Unknown: only whether Turnaround now turns at once, and the new icon's look.
- Covers: Q22 in this run. Not covered: how fast Spin and Hero shot feel (yours to judge), retail.

## User feedback after q1683 (2026-12-20)
Stop is the mock's icon (red with a white rounded square; grey when nothing runs). Turnaround waited 1.6 s before turning (the fly-by's still spell, with nothing to ease out): skipped for it from rest. Spin half as fast (6 s); Hero's circle 12 s (was 7).
- Q22: is the camera turning 1 s after Turnaround's press? Does the icon draw right in both looks? Do Spin, Turnaround and Hero still end by themselves with the zoom back?

qab24 (2026-12-20, quickcams moves flyby stop): 27 pass, 1 fail, 0 errors. Turning 1 s after the press (75 deg/s setting). The fail was the test's: at 4 s it is now round and holding. Found beside it: Hero shot took 10.3 s, so its circle was 5 s, not 12: the key quickHeroCircle had been used before and the dev profile still held 5. Renamed quickHeroOrbit (never saved); the test now wants 12 s at least.

qddcd (2026-12-20, quickcams moves flyby stop): 26 pass, 3 fail, 0 errors, 14 shots looked at. Hero 17.9 s (the circle is whole); new icons and both Stop looks draw right. Fails: fly-by mid-turn is the test's (the shot took 2 s first; check moved before it, not rerun). Spin 11.1 s (6.7 in qab24, same 6 s setting): its turn ran 9.5 s, about the length + 3 s give-up of StepMove, cause not proven. Reveal 10.7 s: the way back dipped to 9.4 from 12.07 before settling, cause not proven.

Offline after qddcd (camera simulator, no game run): Spin's cause PROVEN: the speed goes in steps (5% and 1 unit at least), so at 6.2 s the turn can be 1 to 14 deg short, then creeps at about 1 deg/s until the T + 3 give-up (6.8 to 11.1 s by frame rate, as the game's 6.7 and 11.1). Tried there, not kept: past T, speed at least 3 x what's left ends every rate in 6.8 to 8.3 s. Reveal: the simulator runs it clean (7.8 to 8.3 s, never under 12.07), so it can't show the dip. Game log: the way back was asked from about 18.8 yd, not the 20 it was sent to; no line records the asks or the camera per frame.

Fix (2026-12-21): found while making the Spin check pass: CleanCameraScript dropped oneZoom, so NO running cam ever had it. Every Quick Cam zoom so far was steered, including q0d6a's and qd722's "asked once" trips and the Reveal that dipped (likely q9012's fault, not proven). The old offline check only read the table handed in. Kept in the clean copy now; turns past their time close at 3 x what's left; each one-ask zoom leaves a "one-ask zoom" log line. Simulator: round at 6.8 to 7.0 s at 30/90/144 fps, both clients, 0 of 56 failed. One-ask zoom NOT yet run in game.

qaa1a (2026-12-21, quickcams moves zoom): 27 pass, 1 fail, 0 errors, 13 shots looked at. First run with oneZoom really on (the running script read back). Zooms land within 0.02 and return; Reveal no dip. BUT every one-ask zoom made the zoom guard log "the camera jumped A -> B yards in one frame" for the WHOLE distance (13.2 -> 39, 6, 20; 8 -> 38; 4 -> 6): it cuts, no glide, whatever cameraZoomSpeed. The checks judged ends only and passed it. Fail: close-by Reveal 10.0 s of 10.

2026-12-21, the user's "switch it off": the one-ask zoom code is taken out (zooms steered, as every run before qaa1a). Scripts now carry `quick` (kept by the clean copy): turns close fast past their time, and each zoom logs "quick zoom after ..." (from, to, now, closest, furthest). Offline checks pass, camera simulator 0 of 56 on both clients. Not rerun in game: the turn code ran in qaa1a.

2026-12-21, "it should always be moving, at minimum a slow drift": holds are a 3 deg/s turn the way the last one went (no waits left); a quick turn never slows below that, so the drift takes over moving; Zoom out drifts from the start; a drifted cam turns back the way it came (the short way went on round past 180); Turnaround is a camera script now, the fly-by's Quick Cams timing taken out of Camera.lua. The turn back still pauses the 0.6 s step gap. Offline checks pass, simulator 0 of 58 on both clients. Not run in game.

2026-12-21, "build all three": while a cam runs the wheel greys the others and won't pick them; the page's wheel is the real one at 0.75 (art, spots, arc, Stop in the middle, one panel for both keys); each cam can have an emote, fired beside its script at the view (ns.CamEmote: at no one, and no Sit/Dance camera from it), a held one stood up from or cancelled as the cam ends. Offline test passes both clients, simulator 0 of 58, Menu Lab page 0 findings (game art not drawn there). Written, not queued: quickcams steps `emote` and `greyed`.

## Reevaluation before run 13
- Broke: runs 1 to 12 were not one plan. The user's requests changed the feature run by run (timings, Stop look, "completely still"), and two runs tried a one-ask zoom that was then removed. Three were wasted on checks that judged the wrong thing (test-bug) and two on timings the user wanted changed.
- Unknown: does a cam's emote fire on Forever, and only once the camera is at its view? Do you stand up after a Sit cam? Does a Sit emote leave Cinematic's sit camera off? Are seven cams greyed on the wheel while one runs? Do the page's wheel art, names and emote list draw right and fit without scrolling? Do all cams still end by themselves with the zoom back, now that holds drift? Does the rebuilt Turnaround turn, drift and stop cleanly? Does Zoom out turning while zooming look right?
- Covers: emote (emote, its timing, stand up, sit camera); greyed (the wheel); page and stop (the page's art, names, list, fit); moves and flyby (drifts, ends, zoom, Turnaround). Looks are judged from the shots; how the drift feels is only the user's to say. All in this one run.

q2c07 (2026-12-21, quickcams moves flyby stop page emote greyed): 46 pass, 0 fail, 0 errors, 25 shots looked at. A cam's DoEmote works on Forever from a key press and from a timer ("You wave."); the user answered Yes to standing up after the Sit cam; no sit camera over it. 7 of 8 greyed (shots show it). The page's wheel art, names and emote list draw and fit. Found in shots: the empty spot's "+" was barely visible (font now GameFontNormalHuge, not seen in game). Not shown by this run: whether a cam ever stands still (the drift check reads only that the turn speed differs, 180.9 vs 180: weak; the simulator is the proof) and the wave itself (cat form, gravestone in the way).

User after q2c07: "stop isnt stoping", "we should have the active cam have a glow around it", "some are not smooth... spin has a wierd pause towards the end". Log (10:58 to 10:59): each Stop press on Turnaround sent it back for 3.5 s (they pressed again, then grabbed the camera). Spin: turn over, 0.6 s gap, then a 1 s creep of a few degrees. Also found: the held wheel key let go on Stop did nothing while the other cams were greyed. Changed: Stop stops where it is (user's ask); a glow on the running cam; the putback leaves a turn under 8 deg off and waits only for what moves; quick gap 0.35 (was 0.6). Sim 0 of 64 both clients.

Page wheel follows the mouse (2026-12-21, user: "make the menu clickable and follow the mouse cursor for highlight"): the whole slice clicks, right-clicks and drags; a highlight goes where the mouse points, the picked place dims meanwhile. Offline quickcams passes both clients. q4f29 (step pagehover): the highlight showed under the real mouse and a click on "Reveal" picked it (PASS). The dim check FAILED as written: it read the mouse 0.3 s later, wherever it was. The same run's shot shows the highlight on Turnaround and Hero shot picked, dimmed. Check now watches during the wait; not rerun.

Hero shot's end (2026-12-21, user: "still a bit wierd at the end. did you rull these all through the simulations?"). They had not all been: the sim played hand copies of Spin, Hero and Look back, and exempted zoom cams from the end check. `sim.lua forever real` now plays all eight as built. It showed Hero slowing to a near stop 12 deg short, surging, stopping, then zooming and tilting back standing still; at 144 fps turns also ran about 1 s long. Fixed: Hero pulls back inside the circle's last 2.5 s; a quick turn's shortfall is made up along the way (CameraScripts, quick only).

## Reevaluation before run 16
Broke: Hero shot's ending, which the sim's hand copy passed.
Unknown: whether the game's own turn calls show Hero and Spin with no stop, and how the ending looks to the user.
Covers: step smooth (Hero held to 0.1 s still, as Spin).

Play from the page (2026-12-21, user: "the cams should be clickable in the menu so i can demo"): a click plays the cam and opens its settings; the page greys, glows and lights Stop as the wheel does. Step pagehover.

q7704 (2026-12-21, pagehover): 6 pass, 0 errors. A real click on "Reveal" played it; the shot shows it glowing, the other seven greyed and the middle a red Stop, which stopped it. The dim check passes now.

Your adjustment ends a cam (2026-12-21, user: "i adjusted something just to have the auto cam move"): a quick cam counts a mouse press after 0.15 s (was 0.4 s, which ignored a short drag), its way back ends on a scroll too, and a cam you cancel no longer saves its zoom (QuestCam held it till you walked off, and the next cam returned to it). Camera sim: five "quick out, ..." scenarios on both clients; the drag one fails without either change. Step adjust (qdde6). Your scroll mid-cam glides slowly (taken at the cam's crawl, as every script): the step times it.

qdde6 (adjust): 2 "pass", but the walk check read 0.00 and 0.00. The drag landed 1 s into Zoom out's way back (39 to 10); the zoom ran on and ZoomGuard saw 1.5 -> 0.0 half a second after the cam ended. The camera was in first person. The check now needs more than 5 yards. Scroll mid-cam: no slow glide in game (38.24 to 34.94, still after 0.1 s), so the sim's glide is wrong there.

## Reevaluation before run 19
Broke: a cam cut off while it zooms back runs on to first person (dev copy only). Camera sim passes a drag at 0.2, 0.5, 1.0 and 1.5 s into the way back: its stand-in has no such overshoot.
Unknown: whether the speed put back, the glide's own asks, or something else carries the zoom on; which of two stops holds it.
Covers: step cut (no user action): as now, speed kept, speed kept and rest asked back, each cut at 0.3 and 1 s, every ask, speed and zoom logged.

qef7b (cut): 6 pass. Zoom out cut from code 0.3 and 1 s into its way back stayed where it was all three ways; at 1 s it read 22 to 26. In qdde6 it read 11.76 at the same moment, further in than the cam had asked: something else was zooming too. Step dragback records every ask and its caller during a real drag.

q06e3 (dragback): a real drag ended Zoom out, camera stayed at 39; only the cam's own asks logged. The drag landed in the hold, before the way back began, so that case is still only covered from code (qef7b). User answered Yes to "did you turn the mouse wheel" (no wheel ask in this run's recorded 3 s; which run they meant is not known). qdde6's jump to first person: not reproduced, a wheel turn is the likeliest cause, not proven. No zoom code changed for it.

qd145: 5 pass, 0 errors. Longest still: Spin 0.00, Hero 0.00, Look back, Turnaround, Portrait 0.37 s (the sim says 0.6 for those). Hero's ending by eye: the user's to say.

qb799 (2026-12-21, quickcams stop greyed smooth): 12 pass, 0 fail, 0 errors, 4 shots looked at. Stop ends Zoom out at once and leaves it at 39; the held key let go on Stop stops Spin; only the running cam glows (gold ring, shots). Longest stop of the turn, from the game's own calls: Spin 0.00, Hero 0.00, Look back 0.36, Turnaround 0.37, Portrait 0.37 s (each after it a 0.2 s creep start). Whether that beat still reads as a pause is the user's to say.

## Reevaluation before run 4 (the on-screen wheel, session Feature: Quick Cams wheel on screen)
- Broke: nothing in the plan; runs q959a and q6be4 passed 11 of 11. The user saw the page and asked for it changed: Opacity and Size hidden while the wheel is off, Move on its own row, no Make macro buttons.
- Unknown: how the wheel's panel draws with the rows hidden and shown (overlap, spacing, no leftover macro buttons). Nothing else: the wheel itself is unchanged and proven twice.
- Covers: the same onscreen step, plus two page shots (hidden, shown) and the IsVisible verdicts for the rows. It can't cover the look of a different client's page (retail): the Menu Lab ran both with 0 new findings.
