# Triggers: an Only if that can't be read isn't watched by the director's rest (fix card)
Fix: one of ours held by an Only if that can't be read was still handed to the camera director's rest, which looks at unreadable rules once a second: a step every second while the trigger's source named it, for a rule that can never pass
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38), a nit
Code: Camera/Triggers.lua: ns.TriggerGateWatch
Clients: both
Base: c13b155d

## Before / after
- Before: a trigger of ours with a broken Only if (a typo) and its source naming it (standing in a city, say): the director woke every second to decide again; the trigger never started (its Triggers page says "can't be read: fix it on its page").
- After: no wake for it; it still never starts, and the page still says why.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TriggerGateWatch parts.bad`, every hit read.)
- Players: those with a broken Only if on one of ours; nothing they see changes.
- Other features: Director.lua's RulePoll (hands each text to TextNeed); Gate (unchanged: holds it, logs why).
- Other addons: none.
- Tests that encode it: Tools/offline/directormousematrix.lua (stubs TriggerGateWatch: unchanged).

## States (the matrix)
One of ours with no Only if, one that reads false now, one that can't be read; both clients.
Test: Tools/offline/triggergatewatchmatrix.lua forever
Test: Tools/offline/triggergatewatchmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| trigger-gate-watch | only_if=bad | ((( and | nothing |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: fewer steps, never more; a rule fixed on its page bumps the library (its parts read again), so it's watched from then on. Cost: one field read per held trigger per rest.
