# Blackthornes Farmer's nameplates: test ledger
Goal: a living mob's health bar and level come back after both addons hid them (a player's report, Forever, 2026-12-28: names with no bar, /reload fixes it).
Code: Support/BlackthornesFarmer.lua, Plates/PlateParts.lua (platePartsKept.own); Dev/BlackthornesFarmerSupportTest.lua (the ready recipe and `/cine debug farmersupport`); offline: Tools/offline/farmerplates.lua (every order of the two, and the test rehearsed), Tools/offline/farmerrows.lua (its windows' rows, folded buttons, counts, lights, the cleanup; those steps rehearsed). Forever only.
Notes on the addon: Tools/addon-kit/addons/Blackthornes_Farmer.md

## Questions
| # | Question | Client | Answer |
|---|----------|--------|--------|
| Q1 | Does the clash happen in game: the bar at 0 with neither addon hiding it? | forever | offline yes (both addons' real code, 2026-12-28); in game yes: a body's bar stayed at 0 with us not holding it, 1.5 s after the interact key's pick was turned off (qd876). Farmer's own release isn't readable, so that it had let go is from its code |
| Q2 | Fix off: does a living mob's bar stay gone? Fix on: does it come back? | forever | yes: off 9 of 9 still gone after 2.5 s, on 0 of 9 gone, 19 parts put back (qd876, shots looked at). The test set those bars to 0 itself |
| Q3 | Does a body's bar stay hidden by Farmer with the fix on? | forever | yes, 0 of 15 looks (qd876) |
| Q4 | Does CineMode hide each of its nine windows, keep them hidden as Farmer draws them again, and Always bring each back? | forever | yes, all nine at 0, none came up as Farmer drew them again, all back (qe48b, shots looked at). But the 3D face in Grind to 60 stayed up: Q9 |
| Q5 | Do the folded round buttons go with their window's row? | forever | yes, both (qe48b) |
| Q6 | Do the kill counts fade with their plate, and stay by names kept up? | forever | every count matched its plate in all four looks, one hidden with its plate (qe48b); the CineMode look had a target picked, so no plate was hidden in it; q5346 the same by the user's Nearby enemies row on Always. With that row off: 4 of 4 gone with their plates, shot looked at (qc4a7). Up by a name kept up alone: 2 of 2, shot looked at (q273c) |
| Q7 | Does the Addon Conflicts pick hand the interact settings over and back, with Farmer giving none up? | forever | Farmer's side yes; ours not tried: the step ran out of CineMode, where the user's Quest Vision is off (qe48b). In CineMode yes: icon 1, 0 with ours, 1 with theirs, none given up (q5346) |
| Q8 | Are Farmer's settings and your interact settings back as they were after the test? | forever | Farmer's yes (qe48b); your interact settings yes: put back at the last login, SoftTargetInteract at the game's default in config-cache.wtf (qe48b's next save) |
| Q9 | Does the 3D face in the small Grind to 60 window fade with it? | forever | no in qe48b (shots 131402, 131443: the face alone on screen; the test read only the windows' alpha). Followed now (ns.FollowModelAlpha): gone in CineMode, back with Always and with CineMode off, shots looked at (q5346; the shared FadeDetached.lua fix was in too, so which of the two hid it isn't told apart) |

## Plan tree
- Q4 no: the Look lines name the window and its alpha; "stays hidden" names the one that came up and how far (its own fade or a new line).
- Q6 no: the lines give the count's alpha beside what its plate shows.
- Q7 no: the lines give the icon setting, range, arc and what Farmer gave up after each pick.
- Q1 no: the clash step's lines say who held the bar and what alpha each step left.
- Q2 no with the fix on: held by us (the line says) or the unit not read as a living enemy.
- Q3 no: the body reads as alive or as not the interact key's pick.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qd876 | 2026-12-28 | farmersupport | Q1 Q2 Q3, 9 pass 0 fail, 0 errors | the clash arising by itself in a dungeon (the player's case) wasn't played |
| qcc4d, 1st try | 2026-12-28 | farmersupport | nothing: the setup waited for good | test bug: it needed the arrow's travel steps up, which Farmer hides at each redraw for a near place, and handed the setup to the user. Now held up by the test, and a window that doesn't come up is a FAIL, never a wait |
| qe48b | 2026-12-28 | farmersupport | Q4 Q5, 24 pass 2 fail, 0 errors | Q6, Q7: test bugs (a target picked; CineMode off). Q9 found in the shots |
| q5346 | 2026-12-28 | farmersupport | Q7 Q8 Q9, 15 pass 2 fail, 0 errors | Q6: test bug, the user's Nearby enemies row kept the plates up; the face's first look came before it was loaded |
| qc4a7 | 2026-12-28 | farmersupport | Q6 first half, 5 pass 1 fail, 0 errors | second half: test bug, it had turned the All names row off, which every names row needs: no name was up |
| q273c | 2026-12-28 | farmersupport | Q6, 6 pass 0 fail, 0 errors | nothing open |

## Reevaluation before run 4
- Broke: the setup took for granted that every window can be up at once (qcc4d: the arrow's travel steps can't, for a near place). The steps took the player's state for granted: no target picked (counts), and Quest Vision playing outside CineMode (lights; theirs is off there). The rows step read the windows' alpha only, and a 3D model doesn't take it, so the face left on screen passed and was found by eye in the shots.
- Unknown: Q9 does the 3D face fade with its window and come back? Q6 are the counts gone with plates that are hidden? Q7 does picking Cinematic's hand the icon setting to Quest Vision, and does picking Farmer's give it back with nothing given up? Is any other 3D model left in the nine windows?
- Covers: all of it. Step face: Q9 and every PlayerModel in the nine windows, by the model's own alpha, two shots. Step counts: Q6, waits for no target, and logs why a plate is up if one still is. Step lights: Q7, in CineMode. The lights failure is reproduced offline with the user's own setting (Tools/offline/farmerrows.lua FAILs there without the change), and the face too. Rows and folded windows are proven and left out.
