# Cards: the game's "Discovered:" line for a place whose card was had goes too (fix card)
Fix: a place's Discovered card shown, then the game's own "Discovered: <place>" line for it later (after a /reload, past the 30 s repeat skip) was skipped as had before and left on screen: the game's default line in place of a card already had
Found by: player case 2026-12-11 (the user, Forever: "just saw the blizzard default discovered card", Dun Morogh); audit 2026-12-11 finding 3 folded in (the user: "Fix 1, 3, 5")
Code: Visions/CardMoments.lua: Discovered() (the had-before skip, the "shown" mark), Carded()
Clients: both
Base: e7ec32d3

## Before / after
- Before: crossing into Dun Morogh, its New zone card plays; a /reload; 49 s on the game's own "Discovered: Dun Morogh" line comes: skipped (its card was had), and the game's yellow line shows in the middle of the screen.
- After: that line goes too (cleared as any card's line, only with no other line showing). A place kept with no card ever shown (the Discovered card off with the Letterbox tab's bars on a new place, its Show in row saying no) keeps the game's line, as before: nothing else ever said it.

## Who relies on the old behavior
(`python -I Tools/audit.py refs Carded HideGameDiscovered cardSeen`, every hit read.)
- Players: those with the Discovered card on (on for new installs and resets). Places saved before this fix are marked `true`, not `"shown"`: their repeat lines still show, once.
- Other features: ns.ForgetDiscovered (clears the mark, unchanged); ZoneCard.lua's DiscoverHasIt (reads shownAt, unchanged); the DaylightUI line hider (ns.DiscoveredLineHiders, called through Carded: now for these lines too, as for any carded one).
- Other addons: none read cardSeen.
- Tests that encode it: Tools/offline/discoveronce.lua (check 5 reads found truthy: kept; new checks pin the line); discoversamenamematrix.lua, discoverdefault.lua, cardlineclearmatrix.lua unchanged.

## States (the matrix)
How the place was had (never / its card shown / kept with the card off / kept with its Show in row saying no) x how it was first had (zone entered / the game's line) x the New zone row, per client: 16 cells.
Test: Tools/offline/discoveragainmatrix.lua forever
Test: Tools/offline/discoveragainmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| discover-again | had=shown | card=none line=shown | card=none line=gone |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more line cleared, only for a place whose card this character saw, only as the game sends its line again. A card that only waited (Fire's true while queued, dropped later) counts as shown, as shownAt always has (audit finding 2, not picked). Not proven offline: the game sending the line again after a /reload (seen once, Dun Morogh 2026-12-11).
