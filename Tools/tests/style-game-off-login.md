# Style pages at the game's look Off: the login cases (test ledger)
Goal: a character with its own profile logs in with its pages at the game's look Off; Nameplates stays On while it draws your target's arrow; Shoulder Cam's floor stops on an action bar addon's bars
Code: Profiles/Profiles.lua (InitProfiles), Migrations.lua (ns.StyleGameOffOnce), Style/StylePages.lua (handlePlateStyle), Camera/ShoulderCam.lua (drive.tilt.BarsTop); test Dev/StyleGameOffTest.lua steps charsetup, charlogin, arrow, bars

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | At a real login, InitProfiles loads the character's profile and the PLAYER_LOGIN settle turns its pages at the game's look Off (9559bf63)? | forever | YES: logged in on the test profile, ufStyle Off, the log's settle line | run 1 (q32fb) charlogin |
| Q2 | Nameplates stays On after that settle while your target's arrow shows, and the arrow draws on the target's real plate (8f52606f)? | forever | YES: Nameplates On after the login; the arrow made, shown, alpha 1.00 over Defias Bandit's plate (run 1's No arrow shows logged nothing of the target or plate; why it showed none then is not known) | run 1 (q32fb), run 2 (qfef5) |
| Q3 | EllesmereUI's action bars' real frames: shown, edges readable, BarsTop = their top (30772cd8)? | forever | YES: EABBar_MainBar top 46.7, floor 47.0 (the game's MainActionBar, alpha 0 under it, counted too) | run 1 (q32fb) bars |

## Plan tree
Q1 no (page still On) -> the settle ran before the profile's checks could: log order; move it to after the frames' first pass. Q1 yes -> closed.
Q2 arrow missing with Nameplates On -> the marks' first pass after login (RefreshTargetArrows) misses; Q2 Nameplates Off -> the settle counted the arrow wrong at login (ShownMarkRows not ready).
Q3 floor 0 or below a bar -> the bars' names (Support/EllesmereUI.lua rows) or their edges secret/unreadable at that time.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-10 | q32fb stylegameoff charsetup charlogin arrow bars | Q1, Q3, Q2's Nameplates On | Q2's arrow: no read of the target, its plate, the mark frame or the arrow's level when you clicked No arrow shows (the test's gap); now logged before and after the wait |
| 2 | 2026-12-10 | qfef5 stylegameoff charsetup charlogin arrow | Q2: the arrow on the real plate after the login | none open. The shot's behind box hid the plate: dropped. charsetup, charlogin, arrow, bars marked proven |
