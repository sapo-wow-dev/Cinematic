# CineMode: a following row's Rule editor says the opacity it gets (fix card)
Fix: a row that follows another (Follow a row) with no Opacity while hidden of its own draws at the leader's own value (ns.RowHiddenAlpha), but its Rule editor said "Same (0%)" / "Same as CineMode (0%)" (the CineMode tab's) and its tooltip said nothing
Found by: checkup 2026-12-10 (3495379e)
Code: UI/GridRows.lua: ns.GridRow (SameOpacity, the editor target's opacity.master, AddOpacityLine)
Clients: both
Base: 4c8d1023

## Before / after
- Before: action bar 2 follows action bar 1, action bar 1's own 30%, the CineMode tab's 0%: action bar 2 is drawn at 30% while hidden, its editor button says "Opacity while hidden: Same (0%)", the menu "Same as CineMode (0%)", the rule button's tooltip has no opacity line. With an own value on action bar 2, the menu's Same choice also named the tab's value, not the leader's it would give.
- After: the button says "Same (30%)", the menu "Same as CineMode (30%)" (what picking it gives), the tooltip "Opacity while hidden: 30%". A row following none, or following one with no own value: unchanged (the tab's, no tooltip line). An own value: unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs RowHiddenAlpha rowHiddenAlpha opacity.master AddOpacityLine`, read every hit.)
- Players: the feature is unreleased (3495379e); nothing saved changes, only words in the editor and tooltip.
- Other features: UI/RuleEditor.lua reads opacity.master() for the button text and the menu's Same choice only; opacity.own() (the Same radio's check) is unchanged. ns.RowHiddenAlpha (Frames.lua) unchanged.
- Other addons: none.
- Tests that encode it: Dev/HiddenAlphaTest.lua "editor" step builds its own target (master 0.3): untouched. hiddenalpha.lua pins ns.RowHiddenAlpha's leader rule, which this matches.

## States (the matrix)
The CineMode tab's 0% or 20%; the row's own value (none, 50%); following action bar 1 or not; action bar 1's own value (none, 30%). A real GridRow and the real editor, both clients.
Test: Tools/offline/hiddenalphaeditormatrix.lua forever
Test: Tools/offline/hiddenalphaeditormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hidden-alpha-editor | follow=yes leaderOwn=30 | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: words only, in the Rule editor of a row that follows another whose own Opacity while hidden is set. Pinned: no follow, a leader with none, an own value: unchanged, both clients. Not proven offline: the editor and tooltip drawn in game (the stand-in reads their text). The menu choice still reads "Same as CineMode" while it gives the followed row's value: its wording is left as it is (the user's call).
Performance: per editor open/refresh (every half second while open) and per tooltip hover: ns.FollowKey (a walk of at most 10 table reads) and ns.RowHiddenAlpha; no garbage, no game API, nothing per frame.
