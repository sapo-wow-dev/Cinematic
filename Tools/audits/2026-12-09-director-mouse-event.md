# Director: the mouseover event let go with the trigger that needed it (fix card)
Fix: a camera trigger held back by an Only if naming a mouse word registered UPDATE_MOUSEOVER_UNIT for the director; only a settings change unregistered it, so every mouseover change woke the director for the rest of the session
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38)
Code: Camera/Director.lua: RulePoll, RowNeed
Clients: both
Base: d50435c5

## Before / after
- Before: a trigger whose Only if names a mouse word (hover...) is held back once, then its moment passes: from then on each unit the mouse goes over wakes the camera director for a decision, till /reload or a setting changes (a decision ~0.1-0.2 ms each, more in crowds).
- After: the event is registered while a row's rule or a held trigger's Only if names a mouse word, and let go at the next rest after neither does. A held trigger's first rest also keeps it now (the rows' first look unregistered it in the same pass).

## Who relies on the old behavior
(`python -I Tools/audit.py refs UPDATE_MOUSEOVER_UNIT RowNeed RulePoll`, every hit read.)
- Players: those with a camera row or trigger Only if naming a mouse word. Rows: unchanged (registered while they name one).
- Other features: wakeNow's mouseover wake (unchanged); DirectorFactsEvent reads RowNeed().events only.
- Other addons: none.
- Tests that encode it: Tools/offline/camerarestmatrix.lua, directorfightmatrix.lua (no mouse words: unchanged).

## States (the matrix)
A camera row's rule naming a mouse word or not x a trigger held by an Only if naming one: never, now, held then let go; the director resting on a clock with real timers; both clients.
Test: Tools/offline/directormousematrix.lua forever
Test: Tools/offline/directormousematrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| director-mouse-event | row=no held=released | registered | not registered |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: less waking, never more. The registration now changes only at a rest that runs RulePoll (not in the first moments after a wake, quickUntil, nor with the perfOld tick switches): a row given a mouse word is heard from the next rest, a second or less. Cost: one compare per rest, the event written only on a change. Not proven offline: a real trigger's Only if with the game's mouseover.
