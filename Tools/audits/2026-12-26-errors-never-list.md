# Error Messages off: clicking Hide outside CineMode no longer breaks the error text (fix card)
Fix: with the Error Messages switch off, clicking one of its Hide outside CineMode answers stopped the page with a Lua error, and the error text's hiding after it
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: UI/ShowPages.lua: ErrorFields, its "never" gate
Clients: both
Base: b54ddb10c8d706b50ee55066b6f5704496449a5e

## Before / after
- Before: the errors you never show were emptied to a list, where the setting is one text: every read of it was an error.
- After: emptied to an empty text; the switch comes on with only the clicked answer, as meant.

## Who relies on the old behavior
- Players: none, the setting is a text everywhere (UI/ErrorText.lua's HiddenSet, SetHidden).
- Other features: none.
- Tests that encode it: errortext, showpagesmatrix: unchanged.

## States (the matrix)
(The two cells switch=off click=outside were errors in the old code: the tool notes those, they need no row.) The switch on or off, an error hidden from before or none, which answer is clicked.
Test: Tools/offline/errorsnevermatrix.lua forever
Test: Tools/offline/errorsnevermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|


## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one click, on one line, with its switch off.
