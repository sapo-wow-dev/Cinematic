# Find: a row's choice ranks below a page its words name (fix card)
Fix: /cine find "cinematic bars" opened Your Cast Bar's Cinematic theme instead of the Letterbox page (69f76e9a)
Found by: checkup 2026-12-09 (findrank)
Code: UI/Find.lua: Score; Options.lua: BuildSearchIndex (entry.choice); Style/StylePages.lua: rows.Segments (button.searchChoice)
Clients: both
Base: d43f24e2

## Before / after
- Before: a Style page's segmented row's choices (Your Cast Bar's Theme: Cinematic, The game's) were plain buttons to /cine find: "Cinematic" matched "cinematic" whole and "bars" through its page (Your Cast Bar), 29.7 against Letterbox's 28.8.
- After: a row's choice weighs 2 less, so the Letterbox page leads; the choice still comes up below it.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SearchRank searchChoice rows.Segments`, read.)
- Players: anyone searching a segment's word; the matrix's 106 searches land as before but this one.
- Other features: the search box and results window read the same ranking.
- Other addons: none.
- Tests that encode it: findrankmatrix.lua pins cinematic_bars on Letterbox already (failing since 69f76e9a); findrank.lua run below.

## States (the matrix)
Every search findrank.lua and Dev/FindResultsTest.lua pin, and every synonym.
Test: Tools/offline/findrankmatrix.lua forever
Test: Tools/offline/findrankmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| findrank-top | query=cinematic_bars | Cinematic [Player Cast Style] | Letterbox [Letterbox] (page) |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/findrankmatrix.lua | query=profiles, import pins (carried in this commit, card 2026-12-09-find-export-cinemode.md) | Profiles [Profiles] (page), Import [Profiles] | Profiles [CineMode], Import [CineMode] | the user 2026-12-10: "Yes, OK them all" |
| Tools/offline/findrankmatrix.lua | the 8 Keybinds query pins (the same card) | Keybinds [Keybinds] (page) | Keybinds [CineMode] | the user 2026-12-10: "Yes, OK them all" |

## Risk
low: where one search's best match lands; 105 searches unchanged on both clients. Not proven offline: nothing (the index is built from the real pages offline).
Cost: the index build sets one field per entry; Score one check per entry per search. No garbage.
