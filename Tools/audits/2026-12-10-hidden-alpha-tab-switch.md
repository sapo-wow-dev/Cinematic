# CineMode: Opacity while hidden follows the CineMode tab's Settings switch (fix card)
Fix: the frames' faint level read db.hiddenAlpha raw: with the CineMode tab's Settings switch off (its slider greyed), frames CineMode hides still showed at the slider's level
Found by: release review (the checkup of 2026-12-10, after 14fbe278, whose subject said it went off with that switch)
Code: Frames.lua: ns.TabHiddenAlpha (new), ns.RowHiddenAlpha, ns.UpdateHiddenFloor; UI/GridRows.lua: SameOpacity, AddOpacityLine
Clients: both
Base: de56b7b8

## Before / after
- Before: Opacity while hidden at 30%, the CineMode tab's Settings switch turned off: in CineMode the hidden frames still showed at 30%; the Rule editor's "Same" said 30%.
- After: the switch off, they're hidden completely (0%), as the greyed slider says; "Same" says 0%. A row's own value (its Rule editor) still applies with the switch off: the user's pick, 2026-12-10 ("Row's own stays"), since it isn't on that tab.

## Who relies on the old behavior
(`python -I Tools/audit.py refs RowHiddenAlpha UpdateHiddenFloor`, every hit read.)
- Players: hiddenAlpha defaults to 0 (unreleased, 3495379e): only someone who set the slider and then turned the tab's switch off sees a change.
- Other features: ns.DrawnAlpha and UpdateEntryClicks go through entry.hiddenFloor (set here); the Rule editor's menu and tooltip (GridRows.lua) take the tab's value through ns.TabHiddenAlpha too. Options.lua's slider (7045) only writes the key.
- Other addons: none.
- Tests that encode it: hiddenalpha.lua, hiddenalphachatmatrix.lua, hiddenalphaeditormatrix.lua, hiddenalphalinkmatrix.lua: all set the tab on (default) and keep their outcomes (old versions run on the new code).

## States (the matrix)
The tab's Settings switch on/off, the slider 0%/30%, the row's own value none/50%; client. CineMode on, the frame faded all the way.
Test: Tools/offline/hiddenalphatabmatrix.lua forever
Test: Tools/offline/hiddenalphatabmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hidden-alpha-tab-switch | tab=off slider=30 own=none | drawn=30% row=30% | drawn=0% row=0% |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with Opacity while hidden above 0% (unreleased) and the CineMode tab's Settings switch off. Cost: UpdateHiddenFloor runs per frame walked per pass; at the default 0% ns.TabHiddenAlpha is one field read and a compare (as before), above 0% it adds ns.PageSetting's walk up the switch tree (a few table reads), no garbage.
Not proven offline: that turning the tab's switch in game redraws the frames at once (the matrix bumps the settings itself; the switch's own onChange is the kit's).
