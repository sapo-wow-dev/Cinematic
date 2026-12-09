# Smart Style: a row made new starts with no name (fix card)
Fix: a row added, retyped or copied onto one of the ids Smart starts with (Fade 40, Fade non elite...) showed that default name; a row added again after being taken off showed the name it had then
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38), a nit; the user's call: "Start blank"
Code: Options.lua: the Smart Style grid's AddRow, RetypeRow, CopyRow
Clients: both
Base: d41d5be6

## Before / after
- Before: take Fade 40 off, then Add row (or give a row the kind Units, Any unit, Past 40 yd): the new row reads "Fade 40". Take a row you named off and add it again: your old name comes back.
- After: both start with no name of their own (the row shows its kind, as any new row). A name the row carries stays: a retyped row keeps its name, a copy says "(copy)", a default row retyped elsewhere keeps its default name.

## Who relies on the old behavior
(`python -I Tools/audit.py refs markNames SMART_ROW_NAMES MarkRowOwnName`, every hit read.)
- Players: those who take a default row off and add it back, or retype onto its id; rare.
- Other features: Core's MarkRowOwnName ("" = cleared: no name), the row's name box (writes "" for a default id cleared), Migrations' SmartRowsOldForOld and OldDefaultsForImport (pin names for players from before: unchanged).
- Other addons: none.
- Tests that encode it: none (smartdefaults.lua checks the rows a fresh install starts with, unchanged).

## States (the matrix)
Add (after taking the row off), retype, copy; landing on a default row's id or another; from a row unnamed or named; both clients.
Test: Tools/offline/markrownamematrix.lua forever
Test: Tools/offline/markrownamematrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| mark-row-name | action=add lands=smart from=unnamed | allPast40: Fade 40 | allPast40: blank |
| mark-row-name | action=add lands=smart from=named | allPast40: Mine | allPast40: blank |
| mark-row-name | action=add lands=other from=named | mouseover: Mine | mouseover: blank |
| mark-row-name | action=retype lands=smart from=unnamed | allPast40: Fade 40 | allPast40: blank |
| mark-row-name | action=copy lands=smart from=unnamed | npc: Fade non elite | npc: blank |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a row's name when made on Smart Style's grid. Cost: one table write per click. Not proven offline: the grid's drawn name box (Menu Lab draws it).
