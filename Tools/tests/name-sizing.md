# Name sizing (Forever): test ledger
Goal: the dev page Name Sizing (Dev/NameSizingPage.lua) shows how a name over a head is sized, stage by stage, and its numbers are the plate's.
Code: Plates/PlateParts.lua (Look with what/trace, ns.PlateNameSolve, UpdateLook, ns.PlateNameEach), Dev/NameSizingPage.lua, Dev/NameSizingPageTest.lua (/cine debug sizingpage)
Plan and mock: Tools/name-sizing-dev-page-plan.md, Tools/name-sizing-dev-page-mock.html. Offline: Tools/offline/namesizing.lua (+ namesizing-golden.txt, recorded before the hook).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the page's solved size, raise and pixels equal what the name was set to, on every plate, at every zoom, Size by and UI scale? | forever | YES at zoom 8 to 15 (and "now"), both Size by, UI 0.64: every plate equal. Zoom 0-4: no name drawn (list empty, first person; shot shows no units): nothing to compare. UI 0.8 and 1.0: the NAME stayed at its 0.64 size (13 px, size 0.619) and measured 16.3 / 20.3 px while the page solved 10 px: the name was not sized again after the UI scale changed (2 s waited; code: UI_SCALE_CHANGED only restarts the scale watch, PlateParts 1467-1475) | q471e |
| Q2 | Does the pixel height the name really draws at (font height x effective scale x screen height / 768) equal the solved pixels (within 1 px)? | forever | YES, exactly (20.0 vs 20, 16.0 vs 16, 12.0 vs 12) wherever the name was current | q471e |
| Q3 | Where does the Zoom curve reach the 0.5 floor on this client (maths says about zoom 18 at UI 0.64)? | forever | NEVER in reach: the camera stops at 15 here (requests 16 to 40 all read 15) and the Zoom curve gives 0.571 (12 px) there; zoom 8 gives 0.762 (16 px); Fixed gives 0.952 (20 px) | q471e |
| Q4 | What is the game's name font height (pxBase) and the highest camera zoom here? | forever | highest zoom 15 (UI 0.64, 3440x1440, this setting); 21 px per 1.0 of size (pxPer, row all x1) | q471e |
| Q5 | Do other UI scales (0.8, 1.0) leave the on-screen px as the correction says? | forever | NO, not until the name is sized again: see Q1. Whether a zoom nudge fixes it: not probed | q471e |
| Q6 | How does the final px compare with the game's own head names? | forever | NOT PROBED: the user rule forbids the game's head names in CineMode; compare the page shots with the 2026-11-23 ledger by eye | |
| Q7 | Does the Far step flip (0.96 to 0.768) pop at the 28 yd line? | forever | NOT PROBED: needs a unit walking (one real action rule) | |

## Runs
run 1 q471e (2026-12-17): 19 pass, 8 fail. 6 of the fails are zoom 0, 2, 4 (no name drawn: nothing to compare, a test-side verdict that should be a note); 2 are the UI scale finding above. Page bugs found and fixed after it: 20 px printed as "2 px" (offline check added), stale text when no plate is picked, plot range 40 -> 20.
