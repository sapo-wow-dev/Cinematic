# Shoulder Cam: the Turning tab keeps a player's first tab off, and the open tab stays put (fix card)
Fix: turning (to NPCs, to your enemy) moved onto a new Turning tab with its own switch, on to start (20c59257); a player whose first tab was off had turning off with it and got it back on after the update; the saved open tab (a number) pointed one tab early past the inserted Turning tab
Found by: checkup 2026-12-10 (20c59257)
Code: Migrations.lua: ns.ShoulderTurningFromFirstTab, its step (shoulderTurningTabV1)
Clients: both
Base: 86c21d91

## Before / after
- Before: first tab's switch off (tabOn:Shoulder Cam/page:1 = false) -> after the update the Turning tab's switch starts on: the camera turns toward NPCs and your enemy again. The page left open on Follow HUD (saved 2) reopens on Turning; Cameras opens as Follow HUD, and so on.
- After: once, for a player from before it whose Turning switch was never saved: the first tab off -> Turning off too; a saved open tab of 2 or more -> one more (the same tab). Their settings and saved profile copies. A new install, or a Turning switch already saved (the dev copy made the page already): left alone.

## Who relies on the old behavior
(`python -I Tools/audit.py refs tabOn:Shoulder Cam sectionsOpen ShoulderTurning`, read every hit.)
- Players: nobody relies on turning coming back on; Turning off only where the first tab was off.
- Other features: Options.lua TabContainer seeds the switch from LazyPageDefaults (true) when nil: after this step it's false for those players, so the seed leaves it. Camera/ShoulderCam.lua reads the gate through the page switch: unchanged.
- Other addons: none.
- Tests that encode it: Dev/ShoulderCamTest.lua shoulderpage (the page as built, a fresh profile): unchanged. Tools/offline/shoulderpage.lua: the page, not migrations.

## States (the matrix)
A new install or not; the first tab's switch on, off or never saved; the Turning switch never saved or already off; the page's open tab never saved, 1, 2 or 4. Loaded and logged in; the settings and a saved profile copy read back.
Test: Tools/offline/shoulderturningmatrix.lua forever
Test: Tools/offline/shoulderturningmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-turning | install=old first=off turning=unset tab=unset | * | turning=off tab=unset; copy turning=off tab=unset |
| shoulder-turning | install=old first=off turning=unset tab=1 | * | turning=off tab=1; copy turning=off tab=1 |
| shoulder-turning | install=old first=off turning=unset tab=2 | * | turning=off tab=3; copy turning=off tab=3 |
| shoulder-turning | install=old first=off turning=unset tab=4 | * | turning=off tab=5; copy turning=off tab=5 |
| shoulder-turning | install=old first=on turning=unset tab=2 | * | turning=on tab=3; copy turning=on tab=3 |
| shoulder-turning | install=old first=on turning=unset tab=4 | * | turning=on tab=5; copy turning=on tab=5 |
| shoulder-turning | install=old first=unset turning=unset tab=2 | * | turning=on tab=3; copy turning=on tab=3 |
| shoulder-turning | install=old first=unset turning=unset tab=4 | * | turning=on tab=5; copy turning=on tab=5 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: once per player, only those with the first tab off or the page left on a tab past the first. Pinned: new installs and an already saved Turning switch unchanged, both clients. Not proven offline: the real page reopening on the same tab in game (the open tab number is read as before).
Performance: once at login, a few keys per profile; nothing after.
