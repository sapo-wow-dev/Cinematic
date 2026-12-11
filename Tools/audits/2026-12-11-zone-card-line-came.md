# Cards: a Zone card waiting on a "Discovered:" line plays as a had-before line comes (fix card)
Fix: a Zone or Subzone card waits for the game's "Discovered:" line (5 s for a place new here, 0.5 s for a known one). A line for a place had before was skipped and the card didn't hear it: it played only at its wait's end
Found by: audit 2026-12-11 finding 5 (the user: "Fix 1, 3, 5"); the user's log 2026-12-11 (Dun Morogh: the line at 0.4 s, its Zone card 5 s on)
Code: Visions/ZoneCard.lua: Hold, ns.ZoneCardLineCame (new); Visions/CardMoments.lua: Discovered() (the had-before skip calls it, for the game's line only)
Clients: both
Base: d4b48bc4

## Before / after
- Before: back in Dun Morogh after a /reload, the game shows its name, then its "Discovered: Dun Morogh" line at 0.4 s (its card had before: skipped). The Zone card plays at 5 s, the screen empty of a name till then.
- After: it plays as that line comes (0.4 s). No line, or a line for a place never had: as before (its wait's end; Discovered's card).

## Who relies on the old behavior
(`python -I Tools/audit.py refs Hold ZoneCardLineCame DiscoverHasIt`, every hit read.)
- Players: those with the Zone (or Subzone) and Discovered cards on. Only a place whose name shows and whose line comes again.
- Other features: Hold's timer (ends quietly once holding is cleared: "you've moved on, or its line came"); Discovered's card (its line for a new place unchanged); ZoneCard's Card / Uncover (called the same way, sooner).
- Other addons: none.
- Tests that encode it: zonecardmatrix.lua (Discovered off: no wait), zonecardgame.lua, discoveronce.lua, discoveragainmatrix.lua: unchanged.

## States (the matrix)
The name shown (a zone's, a subzone's) x new here or known x the place had (its card shown / kept with none / never) x the game's line (comes 0.3 s on / none), per client: 24 cells.
Test: Tools/offline/zonecardholdmatrix.lua forever
Test: Tools/offline/zonecardholdmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| zonecard-hold | here=new had=shown line=comes | zonecard=5.1 discover=none line=gone | zonecard=0.3 discover=none line=gone |
| zonecard-hold | here=new had=kept line=comes | zonecard=5.1 discover=none line=shown | zonecard=0.3 discover=none line=shown |
| zonecard-hold | here=known had=shown line=comes | zonecard=0.6 discover=none line=gone | zonecard=0.3 discover=none line=gone |
| zonecard-hold | here=known had=kept line=comes | zonecard=0.6 discover=none line=shown | zonecard=0.3 discover=none line=shown |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one card played sooner, in one state. Not proven offline: the game's real order (name, then its line) on a return after a /reload: seen once, Dun Morogh 2026-12-11.
