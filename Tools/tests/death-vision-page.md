# Death Vision page: test ledger
Goal: the page as its mock (picture, Darkness, Camera, Banner, More); the dark and the banner no longer need the death camera (the user, 2026-12-25).
Code: Atmosphere/DeathVision.lua, Camera/CameraRows.lua, Migrations.lua (deathPageV1), Profiles/Share.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | After the update, does each kind of player see the same, but for the dark and banner without the camera? | both | yes, 192 states: only page on + camera off changed (20) | Tools/offline/deathpagematrix.lua, audit.py diff |
| Q2 | The page as the mock: rounded picture, edges cut to its corners, sliders, eyes (the Menu Lab draws no slider bars or eyes) | both | yes, all 9 page shots on each client match | qf7a9 page |
| Q3 | Does each client have the Gilneas painting? | both | yes, file 427941, drawn on both | qf7a9 page |
| Q4 | The picture plays a whole death and its loop goes off after | both | yes | qf7a9 page |
| Q5 | The Camera row's eye turns the real camera and Stop ends it | both | yes: rises and zooms for 8 sec, then turns; Stop ends it | qab78 camera |
| Q6 | A pretend death with Camera off, CineMode on: dark and banner show, the camera still | both | all yes; but the dark came in 2-3 times too slowly (creep 0.27, 0.50 where 1 is due): fixed, 1.00 on both | qf7a9, qab78 nocam |
| Q7 | With Camera on, a death looks as before | both | the camera and dark show; yes, the dark fully in on time since the fix (1.00) | qf7a9, qab78 death |

## Plan tree
Q2 no -> a mask or size fix, from the shots. Q3 no -> that client gets another of the game's paintings. Q6 no -> the log's DeathCinematicWanted and creep say which part held it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qf7a9 | 2026-12-25 | deathtest page camera nocam death, both | Q2 Q3 Q4 | the dark's speed: a bug since df77aa38 (the tint's step counted one frame a run while only the dark moved), now in deathpage.lua; the turn: a test bug |
| qab78 | 2026-12-25 | deathtest camera nocam death, both | Q5 Q6 Q7 | nothing |
