# OneMoreQuest: rows hidden while faded come back to full (fix card)
Fix: "Show just that quest" faded OneMoreQuest's other rows but put back only the shown ones; a row its pool hid meanwhile (a quest done or turned in) stayed faded, and as OneMoreQuest never sets a row's alpha, the quest it later held showed dim or invisible in its tracker
Found by: checkup 2026-12-09 (Tools/checkups.md, v2.1.45..9ec7bfbb; 02f68438)
Code: Support/OneMoreQuest.lua: Apply (the rows' loop)
Clients: both (OneMoreQuest's tracker: Forever where it's used; the code is the same on retail)
Base: 5f31cf62

## Before / after
- Before: Show just that quest on, a quest done meanwhile (OneMoreQuest hides its spare row), the focus ends: a quest later drawn in that row is faded.
- After: once the row is hidden it's put back to its own alpha on the next pass, so a reused row shows at full; with the focus still on, the next pass fades or keeps it by its quest as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FadeRelative cinematicOwnAlpha OneMoreQuestTracker`, every hit read.)
- Players: only those with OneMoreQuest loaded who use Show just that quest.
- Other features: ns.FadeRelative (Frames.lua) at 1 restores and forgets a row we faded; a row never faded has no cinematicOwnAlpha and is skipped (one field read per hidden row).
- Other addons: OneMoreQuest never calls SetAlpha on its rows (Tracker/TrackerFrame.lua), so our put-back is the only one.
- Tests that encode it: none before this (questwalkprobe.lua uses FadeRelative's counts, unchanged).

## States (the matrix)
The row's quest (the one shown alone or another), hidden while the focus is on or not, the focus ended or still on, then the row shown again; both clients.
Test: Tools/offline/omqfocusmatrix.lua forever
Test: Tools/offline/omqfocusmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| omq-focus | quest=other hidden=yes ended=yes | alpha=0.3 | alpha=1.0 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one field read per hidden row per pass while a quest is shown alone, and a restore once. Not proven offline: OneMoreQuest's real pool hiding a row mid-focus (Tools/tests/onemorequest.md Q1).
