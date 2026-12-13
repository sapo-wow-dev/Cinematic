# Turning the camera with no button held (third person mode): test ledger
Goal: with Shoulder Cam, a key turns the mouse into the camera (no pointer, no right button held), with dark edges if wanted
Code: none yet. Probe: Dev/CursorDriverTest.lua (`/cine debug freelook`)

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

## Plan tree
Q1/Q2 no -> can't be done in fights, offer it out of fights only. Yes -> a keybind.
Q4 a click ends it -> start it again on release, or give the buttons another job (needs Q3 in a fight). Goes on -> nothing needed.
Q5 both ways -> the build keeps its own flag: our cameras that turn the view (AFK, scenes) end it or wait, the same with GamePadEnable on and off.
Q6 yes -> no new vignette setting needed.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | q3ca7, Forever 71346 | Q1-Q7 | Retail not run (Forever first). For the build's own run: starting again the moment a right click ends it, whether a right click still attacks or talks, windows opening |
