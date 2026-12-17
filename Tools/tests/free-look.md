# Turning the camera with no button held (third person mode): test ledger
Goal: with Shoulder Cam, a key turns the mouse into the camera (no pointer, no right button held), with dark edges if wanted
Code: Camera/MouseLook.lua (the Shoulder Cam's Mouse Look tab, 2026-12-16), Camera.lua's MouselookIsYou, Frames.lua's cam_mouselook. Test: Dev/CursorDriverTest.lua (`/cine debug freelook`); offline Tools/offline/mouselook.lua (the driver), Tools/offline/freelookkit.lua (the test's replay)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | MouselookStart stays on with no button held, out of a fight? | forever | YES | q3ca7, rule forever.mouselook.start-stays-on |
| Q2 | Starts, stays and stops in a fight? | forever | YES, nothing blocked | q3ca7, same rule |
| Q3 | SetMouselookOverrideBinding from us, out of and in a fight? | forever | out of a fight yes; in one NO, blocked (pcall says ok: the run's PASS on it was wrong) | q3ca7, rule forever.mouselook.override-binding-fight |
| Q4 | Does a right or a left click end it? | forever | right ends it as it comes up (starts again fine after); left leaves it on | q3ca7 |
| Q5 | Do our cameras take it for you holding the camera? | both | GamePadEnable off: yes (Camera.lua MouselookIsYou; offline camerarestmatrix 4b). On (Forever's default, 1 in forever-cvars.txt): NO, read false in game, so a camera could play and turn you | q3ca7 step 1 |
| Q6 | The Vignette row's rule `mouselook` shows dark edges only while turning? | forever | YES, in CineMode, within 0.5 s each way; by holding right click too | q3ca7 step 2, both shots |
| Q7 | Where is the pointer after it stops? | forever | where it was | q3ca7 |
| Q8 | The Mouse Look tab: key, Show in row, two boxes shown, nothing over them? | forever | YES (shot reviewed) | q4550 mlmenu |
| Q9 | The key on and off; cam_mouselook follows; our cameras take it as you with GamePadEnable on? | forever | on, off, the word and the cameras YES (GamePadEnable 1); on at once and still on a second later in q6152. q4550's 0.96 s start and drop within a second: cause NOT KNOWN (not logged then; q6152 logged it and it didn't happen; q4550 ran it right after the menu step closed the settings window, q6152 didn't) | q4550, q6152 mlkey |
| Q10 | The Vignette row's rule cam_mouselook: edges with it, gone without? | forever | YES, 0.21 s on, 0.11 s off (shot reviewed) | q4550 mlwords |
| Q11 | A window and the chat box let go, Mouse Look back after each? | forever | YES (0.10-0.16 s each), but the TEST's ToggleCharacter tainted the character window: TextStatusBar.lua:110 x2 (known freelook-test-character-window-taint); q6152 with our settings window: YES, no errors | q4550, q6152 mlwindow |
| Q12 | The AFK camera never turns the view with Mouse Look on? | forever | YES, our turning never on in 4 s | q4550 mlafk |
| Q13 | Back after a right click (our restart); does that click attack the mob it faces; the key off and on in a fight? | forever | back after 0.60 s YES; facing the mob it targeted nothing, no fight; the key in a fight YES (on, stays, off, nothing blocked) | q4550 mlright, q6152 mlfight |
| Q14 | The user (2026-12-16): "come back after right click does not work". What each frame does from a right click as they play (press, hold, let-go): does the game end it, do we start it again, what holds it (a button read down, a let-go, our state)? And the tab with no Show in row (removed, user same day) shown clean? | forever | tab clean, no row: YES (shot reviewed). Three right clicks (a click, a 0.16 s hold, another): the game ends the turning as each comes up, we start it again 0.014-0.018 s later (one frame), nothing held it. The user's case NOT reproduced; what they saw is not known yet | q3ee1 mlmenu, mlrightframes |
| Q15 | Mouse Look smoothing (asked 2026-12-17): is the mouse's movement readable (GetCursorDelta) while Mouse Look turns? | forever | qc5dd: 0 deltas in 316 frames, but nothing proved the mouse moved. qcd6b: 27 frames with a delta in 632 (the mouse moved, 6.5 s to the click). q3b35: 0 px in 190 frames while the facing turned 467 deg: NOT readable while turning. qcd6b's 27 frames: cause NOT KNOWN (not logged by time; the cursor position changed on the same 27 frames) | qc5dd, qcd6b, q3b35 mlmove/mlsmooth |
| Q16 | Does a low cameraYawMoveSpeed (10, from 100) cut the game's own Mouse Look turn? | forever | LIKELY: your facing turned 0.77 deg/frame at 10 against 4.4 at 100 (467 deg in 107 frames against 64 in 83), but the mouse's speed wasn't measured (no pixels, Q15), so the ratio is NOT proven | q3b35 |
| Q17 | A MoveViewRightStart(mult) drive with the CVar low turns the facing at CVar x mult? | forever | ABOUT HALF: 1x read 5.8 deg/s (10 wanted), 18x read 92.9 (180 wanted); 18x is 16x the 1x, so the multiplier scales; the 0.52-0.58 factor is not explained (the facing's lag, or the game's own constant: NOT KNOWN) | q3b35 |
| Q18 | Does a MoveView drive turn the facing at once after Mouse Look starts, with no mouse turning yet? | forever | NO: qbf2a read 0.0 deg/s for an 18x drive at the start (q3b35's, read after you had turned the mouse, 5.8 and 92.9). Why it read nothing then: NOT KNOWN. qbf2a stopped there; the loop never ran | qbf2a mlsensor |
| Q19 | The facing as the sensor, a smoothed MoveView drive on top (probe 3, c = 0.55 assumed)? | forever | NO as built: the loop swung to its 300 deg/s clamp both ways (whole rate 400-1100 deg/s while the CVar was 10), distance 15% of the sensor's input, a flick 428% as far as the game's own, 188 MoveView calls in 10 s. The drive turned the facing about 1.0 x CVar x multiplier in the loop (whole ~600 = own ~60 + drive ~545), while read with the mouse still it turned it 0.0 (qbf2a, q3915 twice) or about 0.5 (q3b35): the drive's effect on the facing depends on a state NOT KNOWN (the mouse moving or still, or the order of the calls). Only the tail (0 deg/s) and the 900 deg/s guard passed. Retail not run | q3915 |

## Plan tree
Q1/Q2 no -> can't be done in fights, offer it out of fights only. Yes -> a keybind.
Q4 a click ends it -> start it again on release, or give the buttons another job (needs Q3 in a fight). Goes on -> nothing needed.
Q5 both ways -> the build keeps its own flag: our cameras that turn the view (AFK, scenes) end it or wait, the same with GamePadEnable on and off.
Q6 yes -> no new vignette setting needed.

## Reevaluation before run 4
- Broke: the plan "read the mouse with GetCursorDelta and smooth it" (qcd6b's 27 frames of movement were not the mouse turning the camera: q3b35 read 0 px with 467 deg turned). The runs so far were each a probe of one link, and each link's answer changed the next question.
- Unknown: (1) is the facing a good enough sensor (frame to frame noise, lag)? (2) does the game's own turn at a low CVar equal low/normal of the mouse's (g)? (3) the drive's 0.5 factor c: stable between runs? (4) does a closed loop (our drive turns the facing we read) stay stable, with no runaway? (5) does the result feel like the game's own turn? (6) pitch can't be read: left unsmoothed. (7) retail and fights not run.
- Covers: mlsensor answers 1-4 in one run (c measured first, a plain window against ours, jerk, distance, the tail, a runaway guard); 5 is the user's word after the run (no number can say it); 6 is by design, 7 is not covered (Forever first, out of a fight only).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | q3ca7, Forever 71346 | Q1-Q7 | Retail not run (Forever first). For the build's own run: starting again the moment a right click ends it, whether a right click still attacks or talks, windows opening |
| 2 | 2026-12-16 | q4550, Forever | Q8, Q10, Q12, most of Q9, Q11, Q13 | mlkey dropped within a second, no reason logged (now logged: last change, restarts, buttons, windows); the key in a fight needs a fight the click didn't start (mlfight); the test's own taint error |
| 3 | 2026-12-16 | q6152, Forever: mlkey, mlwindow, mlfight | Q9, Q11, Q13 | Retail not run in game (offline mouselook.lua on both). q4550's one drop not explained |
| 5 | 2026-12-17 | qc5dd, qcd6b, q3b35, Forever: mlmove x2, mlsmooth | Q15-Q17 | The mouse's movement isn't readable while turning (Q15), so smoothing needs another sensor: the facing (Q16/Q17 unproven). Retail not run |
| 4 | 2026-12-16 | q3ee1, Forever: mlmenu, mlrightframes | Q14 in part | q4550's mlright read "back 0.60 s" by a 0.05 s poll started after the wait ended, a hold never tried; the user's own right click isn't back. Now every frame logged |
