# Cards: Discovered's card no longer wipes other lines a frame later (fix card)
Fix: as Discovered's card played, ns.HideGameDiscovered cleared the game's whole line frame a frame later, with no check for another line still showing: "Inventory is full.", a quest's "5/8" or a red line written just before went with it. It undid card 2026-12-10-discover-line-clear.md in game; that card's matrix never ran the stand-in's timers, so it never saw this Clear
Found by: audit 2026-12-11 finding 1 (the user: "Fix 1, 3, 5")
Code: Visions/ZoneCard.lua: ns.HideGameDiscovered
Clients: both
Base: d43364fb

## Before / after
- Before: "Inventory is full." shows; a second later "Discovered: Goldshire" comes and its card plays: the frame's line hook leaves both lines (another line is showing), then a frame later HideGameDiscovered clears the frame anyway: the inventory line gone after one second, and the Discovered line too.
- After: only the line hook decides (Carded, Take): with another line showing, both stay for that moment, as 2026-12-10-discover-line-clear.md meant; with none, the Discovered line goes as before. The game's zone text still hides as the card plays (unchanged).

## Who relies on the old behavior
(`python -I Tools/audit.py refs HideGameDiscovered UIErrorsFrame`, every hit read.)
- Players: those with the Discovered card on. A Discovered line written with no hook run (none known: the game's lines all go through AddMessage) would now stay.
- Other features: CardMoments.lua's Discovered() and InfoLine (callers; the hook's Take covers the line in each path: the game's line first, the card first by zone entered within 30 s, ZoneCard's DiscoverPlace). ZoneCard's zone text hiding unchanged.
- Other addons: DaylightUI's line (ns.DiscoveredLineHiders, its own frame) unchanged.
- Tests that encode it: Tools/offline/discoverdefault.lua "the line: the game's line gone" passed only by this Clear (its stand-in ran no hooks). Its expectation stays; it now runs hooks as the game does, and passes on the old and the new code that way. cardlineclearmatrix.lua now runs the next frame's timers: its 2026-12-10 discover pins fail on the old code, as in game.
- Kit: `audit.py oldtests` passed "forever" as the first argument to tests that take a .toc there (discoverdefault.lua, discoveronce.lua, discoveredline.lua): they crashed at load, printed no FAIL, and read as "every old check holds". Fixed in the same commit (Tools/audit.py: no client argument for those, and a run that errored or showed no result FAILs).

## States (the matrix)
The card-line-clear matrix, with the next frame's timers now run: the card taking a line (error, quest count, Discovered) x the line before it (none, a yellow info line, a quest count) x how long before (1 s, 10 s) x the Quest progress row, per client: 36 cells.
Test: Tools/offline/cardlineclearmatrix.lua forever
Test: Tools/offline/cardlineclearmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-line-clear | taker=discover other=info age=1s | none | info+discover |
| card-line-clear | taker=discover other=count age=1s questRow=off | none | count+discover |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the line frame is cleared once less; the hook covers every Discovered line we know of. Not proven offline: the game's frame's visible and fade times (as for card-line-clear), and that no Discovered line reaches the frame without AddMessage.
