# Facts watch: look while an event's answer settles (fix card)
Fix: after an event, the facts watch looked once at the evented rule words; an answer the game set a moment later (within the 0.5 s settle), or facts held from before the event, went unseen till that word's next event, so rows going by it (Show in rules, effects rows) stayed as they were.
Found by: release review (checkup 2026-12-09, b091cb5f)
Code: Frames.lua: tickTables.FactsLookDue, ns.FramesWatch, ns.eventFacts.watch's OnEvent, tickTables.FactsUnhold (new)
Clients: both
Base: 3ce81575^

## Before / after
- Before: standing still, out of a fight, with a rule naming an evented word (resting, dnd, dungeon...): its event came, the watch looked once at its next run (within 0.25 s). If the game's answer came after that look, or the facts were held from just before the event (0.1 s, 0.5 s with the slow checks), the change was never compared, and the pass wasn't woken: the frame or effect stayed as before till the next event of that word, a move or something else waking the pass (the safety timer, 5 s in CineMode, only for the pass, not the effects' rows).
- After: the watch looks at each of its runs while the event's answer settles (ns.eventFacts.settle for a word a rule names; ns.placeWatch's for the place's words), worked out afresh each time (not the held facts), and once more after it. A change within the settle is seen at the watch's next run.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FactsLookDue factsEvented FramesWatch eventFacts.settle`, every hit read.)
- Players: none on purpose; the one look was the 2026-12-07 rest's cost cut (b091cb5f), not a behavior anyone set.
- Other features: Core.lua's tick calls ns.FramesWatch every framesPass.WATCH (0.25 s) out of fights; the watch's wake and ns.RestDirty go by what it compares: unchanged, only more looks for 0.5-0.75 s after an event. The rule compiler's first look (Frames.lua 4636) and the camera checks are unchanged. ns.RuleFacts' hold for the polledBefore words ("wait for the facts' hold") is kept for every other caller; only the watch's look in a settle works out afresh.
- Other addons: none.
- Tests that encode it: Tools/offline/passwake.lua, idletick.lua, eventfactstest.lua, cursorhidedrivermatrix.lua, effectask.lua (run as they are: clean); Dev/EventFactsTest.lua and Dev/PerfTest.lua read ns.eventFacts / FramesWatch rows only.

## States (the matrix)
The word's kind (an event fact asked on its event, one that waits for the facts' hold, a place word), when the game's answer comes (with the event, before the watch's first look, after it within the settle, never), the facts' hold (short 0.1 s, long 0.5 s), and other code working the facts out every frame (the nameplates) or only the watch. Out of a fight, standing still, the event one frame after a watch run.
Test: Tools/offline/factslookmatrix.lua forever
Test: Tools/offline/factslookmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| facts-look | answer=settling | missed | seen |
| facts-look | answer=soon hold=long others=frame | missed | seen |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the watch runs only out of fights, every 0.25 s; after an event of a word a rule names (or a zone change) it looks 2-3 times instead of once, each a full facts working out (a dozen reads, nothing made), then goes back to resting. In a raid out of a fight, GROUP_ROSTER_UPDATE many times a second keeps it looking every 0.25 s while a rule names a group word (role, group, leader, raidgroup): at most 4 workings out a second, the pace before b091cb5f. Not proven offline: a real game's answer timing (that answers do come inside the settle is the event facts' own design, 2026-11-25 / 2026-12-06 cards); an answer later than 0.5 s stays unseen, as before.
