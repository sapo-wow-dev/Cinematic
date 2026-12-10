# Cards: Discovered's card keeps other lines on the game's frame (fix card)
Fix: when Discovered's card had the game's "Discovered: Goldshire" line, the game's line frame was cleared whole, so another line still showing on it (a quest's "5/8", "Inventory is full.") went too. The same fix as Error messages' and Quest progress's (card 2026-12-10-card-line-clear.md), for the third card in that hook
Found by: follow-up of 2026-12-10-card-line-clear.md (the user asked)
Code: Visions/CardMoments.lua: the UIErrorsFrame AddMessage hook, Discovered's branch (Take)
Clients: both
Base: 245b7d30

## Before / after
- Before: "Inventory is full." shows; a second later "Discovered: Goldshire" comes and Discovered's card has it: the frame is cleared, the inventory line gone after one second.
- After: a line no card took, written within the frame's time a line stays (2.5 s on the game's frame, 5 s if it can't be read), keeps the frame: the other line stays and the game's "Discovered:" line shows beside the card for that moment. Nothing else written then: cleared as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs Carded HideGameDiscovered UIErrorsFrame`, every hit read.)
- Players: those with Discovered's card on (on for new installs and resets, discoverOnNewV1). Its line beside the card for up to 2.5 s only when another line was written just before.
- Other features: ZoneCard.lua's ns.HideGameDiscovered and other addons' line hiders (ns.DiscoveredLineHiders, Support/DaylightUI.lua) untouched: they act on their own frames, not this Clear.
- Other addons: none hook the frame's Clear.
- Tests that encode it: Tools/offline/discoverdefault.lua ("the line: the game's line gone", a line alone: kept), discoversamenamematrix.lua; Dev/ZoneCardTest.lua (a line alone). No ledger, no engine rule.

## States (the matrix)
The card-line-clear matrix with Discovered as a third card taking a line: the line before it (none, a yellow info line, a quest count), how long before (1 s, 10 s), Quest progress's row on/off; both clients. 12 new cells a client; the 24 error and quest cells unchanged.
Test: Tools/offline/cardlineclearmatrix.lua forever
Test: Tools/offline/cardlineclearmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-line-clear | taker=discover other=info age=1s | none | info+discover |
| card-line-clear | taker=discover other=count age=1s questRow=off | none | count+discover |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the game's "Discovered:" line beside its card for up to 2.5 s when another line was written just before (rare). Not proven offline: the game's frame's visible and fade times, as for card-line-clear.
