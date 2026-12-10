# Event facts: a change said with no game event reaches the facts watch (fix card)
Fix: ns.EventFactChanged (an answer said changed with no game event: a debug command, the kit's event words test) had the facts ask again but never marked the facts watch's look due, so a frame or effect going by that word didn't change till the word's next game event.
Found by: audit (found fixing the facts watch's look, 3ce81575; 2026-12-10)
Code: Frames.lua: ns.EventFactChanged, tickTables.FactsSettle (new, shared with ns.eventFacts.watch's OnEvent)
Clients: both
Base: 245b7d30

## Before / after
- Before: standing still, out of a fight, ns.EventFactChanged("resting") (or nil, every entry) with the game's answer changed: the rule words were worked out again by whoever asked next, but the watch, every evented word skipped from its gates, never looked; the pass wasn't woken for it.
- After: the same as after a game event (3ce81575): the watch looks at its next run, at each run while the answer settles (0.5 s, a word a rule names), worked out afresh, and once after.

## Who relies on the old behavior
(`python -I Tools/audit.py refs EventFactChanged`, every hit read.)
- Players: none; its only callers are Dev/EventFactsTest.lua (/cine debug eventfacts: after /cine debug group and its rest steps) and the offline matrix.
- Other features: the event handler's settle marking moved into tickTables.FactsSettle, the same code (factslookmatrix's 48 event cells unchanged).
- Other addons: none.
- Tests that encode it: Tools/offline/eventfactstest.lua (runs Dev/EventFactsTest.lua offline: clean).

## States (the matrix)
As Tools/audits/2026-12-10-facts-look.md, with a fourth kind: kind=changed (ns.EventFactChanged("resting"), no game event).
Test: Tools/offline/factslookmatrix.lua forever
Test: Tools/offline/factslookmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| facts-look | kind=changed answer=with | missed | seen |
| facts-look | kind=changed answer=soon | missed | seen |
| facts-look | kind=changed answer=settling | missed | seen |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only debug commands and the kit's test call it; each call adds the watch's 2-3 looks of a game event (a full rule words working out each, nothing made). Not proven offline: nothing beyond the matrix; no player path calls it.
