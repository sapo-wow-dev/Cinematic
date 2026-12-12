# Reset page: your own triggers kept whole, a unit frame part's rule reset (fix card)
Fix: Reset page on Scenes cleared the When of triggers you made and copies you added (the rows stayed, with nowhere to play); on the unit frames' page it left a part's rule
Found by: checkup 2026-12-12
Code: Options.lua: ResetPage (Yours), RESET_KEEPS_MINE, ns.UnitPartRow; Camera/CameraRows.lua: ns.CameraRowMine
Clients: both
Base: 47e4d8d9

## Before / after
- Before: your triggers' and copies' own settings stayed (cameraRows), but their ticks and rules in the lists every Show in row shares went. The ticks since a8457140 (not released), the rules before it too. A part's rule (the Target's Threat percent on a rule, say) outlived Reset page, so the part went on by it.
- After: yours keep their ticks, rule and Follow; a part's rule goes back with its ticks.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CameraRowTrigger UnitPartRow frameRules`, read.)
- Players: someone whose own trigger had a rule and who reset Scenes to lose it: now it stays, as the rest of that row always did.
- Other features: the profile modules read the same record (ns.PageSettings): the parts' rules now count as the unit frames' page's.
- Tests that encode it: none.

## States (the matrix)
Whose row (a trigger of yours, a copy, a built-in one, a part, no page's), each list (ticks, the place columns, the rule, Follow), reset once or twice.
Test: Tools/offline/resetyoursmatrix.lua forever
Test: Tools/offline/resetyoursmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| reset-yours | row=own | reset | kept |
| reset-yours | row=copy | reset | kept |
| reset-yours | row=part list=frameRules | kept | reset |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Reset page, on two pages. A part can't follow a row, so its rowFollow isn't the page's.
Performance: nothing per frame; a string match a row as a page is reset.
