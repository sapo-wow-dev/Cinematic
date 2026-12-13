# Shoulder Cam with the gamepad UI: test ledger
Goal: the Shoulder Cam works with Forever's gamepad UI on, instead of pausing
Code: Dev/ShoulderPadTest.lua (/cine debug shoulderpad); Camera/ShoulderCam.lua (drive.pad, ApplyShoulderCam; the "gamepad" pause and Gamepad tab removed), Profiles/Welcome.lua (Shoulder Cam switch no longer greyed); offline Tools/offline/shoulderpad.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What holds CameraKeepCharacterCentered at 1 with the gamepad UI on? | forever | The game's own UI code: Blizzard_Gamepad/Core.lua:45 SetupCVarsForInputMode C_CVar.SetTempCVar(CENTERED, "1") (and REDUCE temp 0). Runs at load in gamepad mode (InputUtil RegisterInit calls it at once when the style is current: every /reload, login) and on INPUT_DEVICE_INTERFACE_TRANSITION into gamepad; RemoveTempCVar on the way out. A SetCVar writes under it (as soft targeting, rule forever.gamepad.softtarget-temp). The 2026-11-13 "no Lua writer" saw no write because the temp was set before the watch | game source export (Forever, [loads]) |
| Q2 | Way A: does an addon's C_CVar.SetTempCVar(CENTERED, "0") read 0, without error or BLOCKED? | forever | YES: 0 at once and 1 s later, 0 errors / 0 blocked | run 1 (q223d) |
| Q3 | Way B: does C_CVar.RemoveTempCVar(CENTERED) then SetCVar 0 read 0? | forever | YES, but it writes the stored value (the player's read 1 under the temp) | run 1 (q223d) |
| Q4 | Does anything put the 1 back while standing (10 s, writers with callers)? | forever | NO: still 0 after 10 s; only the test's own calls in the watch | run 1 (q223d) |
| Q5 | With 0 read, does the offset really show on screen in gamepad mode? | forever | YES: the player said off to a side; shots show the character ~200 px left of the middle (centered in the temp-1 shot) | run 1 (q223d) |
| Q6 | Fights, mounting, target changes, gamepad camera follow (CameraFollow* temps)? | forever | not in run 1: code shows only the transitions write CENTERED. Run 2 doesn't take them either (pauses keep the hold; nothing in a fight writes CENTERED, Blizzard_GamepadTargeting touches soft targeting only): NOT KNOWN in game | - |
| Q7 | Built (ShoulderCam.lua drive.pad): on holds it at 0, the offset written, the game's 1 set again taken back by itself (CVAR_UPDATE wake), off gives it back? | forever | YES: 0 and offset 1.51 on; the game's 1 taken back in 0.2 s; off: 1 back, offset 0 | run 2 (q8703) |
| Q8 | After a real /reload (the game's own temp at load), held off again by itself, and the offset on screen? | forever | YES: 0 at 0.2 s after the login, offset 1.85; you said off to a side; shot ~1100 px of 2576 (left of the middle) | run 2 (q8703) |
| Q9 | Switching the gamepad UI off and on with the Shoulder Cam on | forever | offline only (shoulderpad.lua: mouse = written 0 as ever; back = ours held, your 1 under it). Not in run 2: each switch reloads, two more clicks | - |
| Q10 | Can the gamepad trick (our temp value over the game's) keep the shoulder with yourself targeted? | forever | NO: no setting changes when you target yourself (every "camera"/"focus" setting compared; a temp one would read), and the game's UI code sets temps nowhere for it | selftarget run 2026-11-15 + game source, 2026-12-13 |
| Q11 | Friendly targeting's "you" button (bottom face button, type target, unit player): does unit "none" clear your target instead, in and out of fights? | forever | YES, both: out of a fight none -> none (never you), in a fight someone -> none (SecureTemplates.lua SECURE_ACTIONS.target "none" = ClearTarget) | run 3 (q5107) |
| Q12 | Does our write on it taint the game's bar (blocked Show/Hide in fights)? | forever | NO: 0 errors / 0 blocked, one fight, the bar shown and put away in it | run 3 (q5107) |
| Q13 | Our target frame of you up on the press, away on the gamepad's Back? | forever | YES (log: "down (the gamepad's Back button)"); offline Tools/offline/selfpadbutton.lua, the sides swapped and the option off in a fight too (offline only) | run 3 (q5107) |

## Plan tree (step 3)
Q11 yes + Q12 clean + Q13 yes -> done. Q11 no (the press log's "target X -> you" or its unit not "none") -> the party frames' way: type "macro", macrotext "/cleartarget". Q12 blocked lines -> no write on the game's button: an override binding to our own button while friendly targeting is held. Q13 no -> the click never reaches PostClick: hook the bar's PressActionButton.
Q2 yes + Q5 yes -> build way A (temp: nothing stored, the game's RemoveTempCVar on leaving gamepad mode puts the player's own back): ShoulderCam.lua drops the "gamepad" pause; while on in gamepad mode it sets temp 0 (and again after INPUT_DEVICE_INTERFACE_TRANSITION into gamepad, a frame after the game's own handler, and at each load after VARIABLES_LOADED); off: temp "1" back. Detection by C_InputInterfaceStyle.GetCurrentStyle() == 1 (what the game itself checks). Then the Gamepad tab text goes. Confirm run: on/off/reload/switch out and in, a fight.
Q2 no, Q3 yes -> way B (changes the stored value: must put the player's own back on turning off and keep it under the game's temp).
Q2 errors/BLOCKED (addon can't call it) and Q3 the same -> no addon way; the pause stays; rule forever.gamepad.keeps-centered gets the proof.
Q2/Q3 read 0 but Q5 no -> centering isn't the only thing; next: the other gamepad temps (CameraFollow*), probed then.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-10 | testqueue q223d: /cine debug shoulderpad (gamepad UI on) | Q2-Q5: way A works and shows, way B works; 4 PASS, 0 errors | Q6 (fights, mounting, switching, reload, gamepad camera follow): for the build's confirm run. Plan tree branch: build way A |
| 2 | 2026-12-10 | testqueue q8703: /cine debug shoulderpad (steps 3-5; 1-2 proven) | Q7, Q8: 6 PASS, 0 errors / 0 blocked | Q6 fights/mounting/camera follow and Q9 switching in game: not taken (each switch a reload); NOT KNOWN in game |
| 3 | 2026-12-13 | testqueue q5107: /cine debug shoulderpad (steps 6-7, selecting yourself) | Q11-Q13: 7 PASS, 0 errors / 0 blocked; shot: you left of the middle, our target frame of you up | the box said "trigger" for LB (the user had to ask): fixed, it names the button |

Done in 3 runs (2 for the gamepad UI, 1 for selecting yourself).
