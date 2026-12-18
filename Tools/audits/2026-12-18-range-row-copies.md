# Range Vision: row copies, Nameplate 2/3 and Target frame 2 (fix card)
Fix: a player wanted several spell ranges at once on the nameplate or target frame; one look per place allowed one spell each. Copies of the Nameplate and Target frame rows add a row with its own look, spell, Range and When.
Found by: player case (Discord "Range vision improvements", 2026-12-18)
Code: Visions/RangeHint.lua (PLACES, RANGED, slots, RangeResetSlot), Visions/RangeLooks.lua (COPY, On, RangePlaceOn, Draw, DrawPlate, Arrive, ComputeActive), Options.lua (Range Vision page rows)
Clients: both
Base: HEAD

## Before / after
- Before: one row per place; a look is on exactly one row (its own place's).
- After: the same for everyone who adds nothing. Duplicate row on Nameplate and Target frame adds up to three more rows; a look is held by the first row that picked it.

## Who relies on the old behavior
- Players: no saved setting changes. New keys rangeCopy<slot> (false), rangeLook<slot> ("none") and the slots' When/Always/Keep/Spell keys default off, so nobody's rows or looks change. Built-in profiles: profile-settings check unchanged (check.lua: 0 problems).
- Other features: Show in table (combatShow rows range:plate2/plate3/frame2 added, greyed until the copy is added), Reset page (the copies are recorded, rangeresetmatrix cells added), Shoulder Cam follow, the lab and Menu Lab.
- Other addons: none.
- Tests that encode it: rangelooks.lua counted every made row (11); copy rows are made hidden, so it now counts shown rows (still 8). That is a changed expectation, see below.

## States (the matrix)
Every existing Range Vision matrix runs on the new code against HEAD (nothing may change): breathewait, camera, dead, hintrows, kickrest, platesecret, reset, ripple, small, spell, theme, themereach, tooclose. The copies themselves: Tools/offline/rangecopies.lua (36 checks) and rangeresetmatrix's new cells.
Test: Tools/offline/rangebreathewaitmatrix.lua forever
Test: Tools/offline/rangebreathewaitmatrix.lua retail
Test: Tools/offline/rangecameramatrix.lua forever
Test: Tools/offline/rangedeadmatrix.lua forever
Test: Tools/offline/rangehintrowsmatrix.lua forever
Test: Tools/offline/rangeplatesecretmatrix.lua forever
Test: Tools/offline/rangeplatesecretmatrix.lua retail
Test: Tools/offline/rangeresetmatrix.lua forever
Test: Tools/offline/rangeresetmatrix.lua retail
Test: Tools/offline/rangeripplematrix.lua forever
Test: Tools/offline/rangesmallmatrix.lua forever
Test: Tools/offline/rangespellmatrix.lua forever
Test: Tools/offline/rangethemematrix.lua forever
Test: Tools/offline/rangethemereachmatrix.lua forever
Test: Tools/offline/rangetooclosematrix.lua forever

## Meant to change
No existing cell changes (the reset matrix gained new cells for the copies, reported as new, all "reset").
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Risk
Low for players who add no copy: the base rows' pixels are unchanged (rangelookssnap), and every old matrix cell is unchanged on both clients. Medium for players who add copies: three more spell asks at most per check (0.1 s), drawing per look; not measured with Tools/perf. In game on Forever (druid, q6f8a, run 4): all 14 checks, the three plate looks drawn together do not overlap in the shot. Not proven: retail in game, talent range shifts, Cone of Cold / Frost Nova (not checkable), Target frame 2 in game.

## Expectations changed
- Tools/offline/rangelooks.lua: a row per place (11), Self highlight second, Target frame after Nameplate: counted every row made -> counts the rows shown (copy rows are made hidden); still 8 (OK'd by the user 2026-12-18: "Yes, OK it").
