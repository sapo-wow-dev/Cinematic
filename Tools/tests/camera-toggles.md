# Camera toggles: test ledger
Goal: an on/off switch under each camera's icon on Camera > General, so a camera can be turned off without opening it
Code: Camera/CameraManager.lua (TileSwitch, FlipCamera), Dev/FavStarsTest.lua (step cameratoggles)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Off then on brings back the same scenes, every camera; other cameras untouched; held with the Camera or Scenes page off | both | yes | Tools/offline/cameratoggles.lua |
| Q2 | New layout findings on the page, every language | forever, retail | none: the same as the last commit's where compared (ruRU, deDE); enUS only the two-line "Auto-run camera" name | Menu Lab 2026-12-12 |
| Q3 | As drawn in game: each switch under its whole name (two lines too), in its tile, covering nothing | forever | yes: 17 clear over each, 7 under the two-line name, 4 below | run 1 (qf031) |
| Q4 | A real click flips the Fish camera and Shoulder Cam and back, no error or blocked line | forever | yes | run 1 (qf031) |
| Q5 | No scroll bar with three rows of cameras | forever | yes: 538 of 553, range 0 (run 1 had one: the grid counted an 18 gap under its last row) | run 2 (qffd5) |

## Plan tree
Q3 no -> the tile taller or the switch smaller (every gap is logged). Q4 no -> the error's stack.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | favstars cameratoggles (qf031) | Q3, Q4: 5 pass, 0 errors | Q5: the shots showed a scroll bar; the step had no check for it, has one now |
| 2 | 2026-12-12 | favstars cameratoggles (qffd5) | Q5: 2 pass, 0 errors | nothing open on Forever; retail offline only |
