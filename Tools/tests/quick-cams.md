# Quick Cams: test ledger
Goal: one-off camera moves on a key each or one wheel (dev copy only).
Code: Dev/QuickCams.lua, Camera/CameraScripts.lua (PlayCameraScript carry, EndCameraScript). Offline: Tools/offline/quickcams.lua.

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
