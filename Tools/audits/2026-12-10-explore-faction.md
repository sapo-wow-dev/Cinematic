# Cards: the saved explore index is kept by faction (fix card)
Fix: the account's saved Explore achievement index (CinematicDB.exploreIndex) was keyed by game build and language only, so a character of the other faction loaded the one walked by the first faction, whose Explore achievements the game lists differently
Found by: checkup 2026-12-10 (Tools/checkups.md)
Code: Visions/CardMoments.lua: explore.SavedKey, explore.Save, explore.Load
Clients: both
Base: 245b7d30^

## Before / after
- Before: an Alliance character walks the achievement list once a patch and saves it; a Horde character on the same account then loads it, and Discovered's "new place" answers (ns.PlaceExplored, the zone of a place) come from the Alliance list.
- After: the key carries the faction ("1|build|locale|Horde"): the Horde character walks its own once and saves it. One save for the account, the last faction's: a player switching factions walks again at each switch's first login (1 ms a frame, out of the way). The faction not known yet (very early, or kept secret): nothing loaded or saved, the walk kept for that session only. Every save from before the fix misses once (its key has no faction): one walk per account, then as before. FORMAT stays 1.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SavedKey exploreIndex`, every hit read.)
- Players: every account, one walk after the update; accounts with both factions, a walk at each faction switch.
- Other features: Discovered's card and ZoneCard.lua (ns.PlaceExplored, ns.PlaceIsNew) read the index; unchanged answers for the same faction. Profiles.lua's RESET_KEEPS keeps exploreIndex: unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/exploreindexsaved.lua (the stand-in game's faction is Alliance throughout: all pass, unchanged). No ledger, no engine rule, no Dev test.

## States (the matrix)
Who saved the index (Alliance, Horde, the faction not known, a save from before the fix), who logs in next (Alliance, Horde, not known); both clients. 12 cells a client.
Test: Tools/offline/explorefactionmatrix.lua forever
Test: Tools/offline/explorefactionmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| explore-faction | savedBy=Alliance loadAs=Horde | loaded, save same | walked, save new |
| explore-faction | savedBy=Horde loadAs=Alliance | loaded, save same | walked, save new |
| explore-faction | savedBy=old loadAs=Alliance | loaded, save same | walked, save new |
| explore-faction | savedBy=old loadAs=Horde | loaded, save same | walked, save new |
| explore-faction | loadAs=nil savedBy=Alliance | loaded, save same | walked, save same |
| explore-faction | loadAs=nil savedBy=Horde | loaded, save same | walked, save same |
| explore-faction | loadAs=nil savedBy=old | loaded, save same | walked, save same |
| explore-faction | savedBy=nil loadAs=Alliance | loaded, save same | walked, save new |
| explore-faction | savedBy=nil loadAs=Horde | loaded, save same | walked, save new |
| explore-faction | savedBy=nil loadAs=nil | loaded, save same | walked, save none |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one walk per account after the update (1 ms a frame from 10 s after login, as at every patch); accounts playing both factions walk at each switch. Not proven offline: that the game's Explore lists differ by faction (the checkup's reading), and when UnitFactionGroup("player") first answers in a login (the walk starts 10 s after it). Not done: no save of a short walk (no known threshold).
