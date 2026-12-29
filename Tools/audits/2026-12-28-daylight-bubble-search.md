# DaylightUI: the bubble search walks only as something moved (fix card)
Fix: With a chat bubble up, every scan round (about 5 s) walked every child of UIParent, in a new table, for DaylightUI's bubble copies.
Found by: a code read, 2026-12-28 (what Cinematic costs beside a UI suite)
Code: Support/DaylightUI.lua: BubbleCopies
Clients: both
Base: f51b2fc9

## Before / after
- Before: a walk each round with a bubble up, into a new table (about 570 slots, 8 KB).
- After: a walk only as the count of UIParent's children, or the frames we hold (ns.managedVersion), moved, and every twelfth round. Still a new table for a walk that is made: ns.FillChildren's kept list is quadratic (570 children offline: 0.37 ms, a new table 0.007). The whole scan (login, a setting) always walks. ns.perfOld.bubbleCopies: as before.
- A copy DaylightUI made but failed to fill (an error of its own) was marked as looked at for good, and never found. Now it is looked at again.
- Then the dev copy only (ns.isDev): a release adds no search at all, as only our addon tests read the mark. The matrix runs the dev copy; Tools/offline/dlbubblesrelease.lua checks both.

## Who relies on the old behavior
(`python -I Tools/audit.py refs BubbleCopies ScanAreas LeaveAloneFrame IsLeftAloneFrame`, every hit read.)
- Players: nothing they see. The mark it sets (ns.LeaveAloneFrame) is read by the addon tests only (Dev/AddonTest.lua, Dev/SupportLab.lua).
- Other features: nobody else calls BubbleCopies or uses its answer.
- Other addons: DaylightUI_Chat/Bubbles.lua makes a copy (a new frame on UIParent, so the count moves) and sets .said and .balloon in the same call, so no scan falls between; it keeps a copy per game bubble and uses it again for the next line.
- Tests that encode it: Tools/offline/dlsupport.lua (section 3), unchanged.

## States (the matrix)
What became of a copy (found long ago, used again for a new line, new, made with no bubble up, made as another child left, half made and filled later), a bubble up or not, a stepped round or the whole scan, 1 or 12 rounds.
Test: Tools/offline/dlbubblesmatrix.lua forever
Test: Tools/offline/dlbubblesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| dl-bubbles | copy=none bubble=up scan=step | left=yes walked=yes | left=yes walked=no |
| dl-bubbles | copy=reused bubble=up scan=step | left=yes walked=yes | left=yes walked=no |
| dl-bubbles | copy=swapped bubble=up scan=step rounds=1 | left=yes walked=yes | left=no walked=no |
| dl-bubbles | copy=swapped bubble=up scan=step rounds=12 | left=yes walked=yes | left=yes walked=no |
| dl-bubbles | copy=half bubble=up scan=step rounds=1 | left=no walked=yes | left=no walked=no |
| dl-bubbles | copy=half bubble=up scan=step rounds=12 | left=no walked=yes | left=yes walked=no |
| dl-bubbles | copy=half bubble=up scan=whole | left=no walked=yes | left=yes walked=yes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: nobody sees it. A copy made in the same 5 s as another child leaves UIParent is marked up to twelve bubble rounds later. In game (run qe57e, Forever): 0.080 to 0.011 ms, 11.8 to 1.1 KB a round.
