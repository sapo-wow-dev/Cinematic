# EllesmereUI: a quest tracker row hidden while faded comes back full (fix card)
Fix: with EllesmereUI's custom quest tracker (WoW Forever), a row its pool hid while "Show just that quest" had it faded kept that fade when reused after the focus ended: a quest showed dim
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38), the OneMoreQuest fix's twin (ee30725e); checked in EllesmereUIQuestTracker_Custom.lua (AcquireLine never sets a line's alpha; lines past those used are hidden)
Code: Support/EllesmereUI.lua: Apply (the rows' loop)
Clients: both (its custom tracker is Forever's; the code is shared)
Base: 423fc904

## Before / after
- Before: Show just that quest on, a faded quest is done or untracked meanwhile (its row hidden), the focus ends, the row is reused for a quest: that quest shows at 30% till a /reload.
- After: a hidden row we faded is put back to its own alpha at once; reused, it shows full (or faded again by the focus, if still on).

## Who relies on the old behavior
(`python -I Tools/audit.py refs cinematicOwnAlpha EUI_CustomQuestTracker`, every hit read.)
- Players: EllesmereUI's custom tracker with Show just that quest. Nothing relies on a hidden row staying faded.
- Other features: FadeRelative (unchanged); Close the gaps' moved rows (unchanged: Put only).
- Other addons: EllesmereUI (never writes a line's alpha). Questie checked too and left: each redraw's RefreshHighlight sets lines 1..its last used back to 1 (TrackerLinePool.lua:356-361), so a reused line comes back full.
- Tests that encode it: none for EllesmereUI's focus before this matrix.

## States (the matrix)
The row's quest (the one shown alone, another) x hidden while faded or not x the focus ended or going on; both clients.
Test: Tools/offline/euifocusmatrix.lua forever
Test: Tools/offline/euifocusmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eui-focus | quest=other hidden=yes ended=yes | alpha=0.3 | alpha=1.0 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: EllesmereUI's custom tracker with the focus only. Cost: one field read per hidden pooled row per focus pass, one SetAlpha per row once. While the focus is still on, a row hidden meanwhile is put back to full and reused faded again on the next pass (a frame), as OneMoreQuest's. Not proven in game: EllesmereUI's real pool (its hide and reuse).
