# Profiles: an old sharing code's switched-off Events tabs (fix card)
Fix: importing a sharing code made before 6f72f48d turned back on the cards under a situation tab its maker had switched off
Found by: release review 2026-12-11 (v2.1.51)
Code: Profiles/Share.lua: ns.ReadSharedProfile
Clients: both
Base: 1f18860e

## Before / after
- Before: a code holding `tabOn:Card Vision/events:N = false` imported its cards ticked (their own value or the default on), so a maker's switched-off Combat or PvP cards played for the importer; the import also said a setting was skipped ("from a newer Cinematic").
- After: those cards import unticked, as the update does to the player's own settings (ns.CardTabsToTicks), and the gone tab key is dropped, not counted as skipped.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CardTabsToTicks ReadSharedProfile tabOn`)
- Players: none rely on a tab's cards coming back on; codes made since 6f72f48d hold no tab keys (no change for them).
- Other features: Migrations.lua's cardTabsGoneV1 step calls the same function on saved settings; import runs it on the code's settings table (no profiles inside: only its own level).
- Other addons: none.
- Tests that encode it: shareshapematrix.lua and shareolddefaultsmatrix.lua hold no tab keys (unchanged).

## States (the matrix)
The tab in the code (off, on, left out) x a card under it (ticked, unticked, left out).
Test: Tools/offline/sharecardtabsmatrix.lua forever
Test: Tools/offline/sharecardtabsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| share-card-tabs | tab=off tick=on | duel=true; 1 skipped | duel=false |
| share-card-tabs | tab=off tick=off | duel=false; 1 skipped | duel=false |
| share-card-tabs | tab=off tick=out | duel=true; 1 skipped | duel=false |
| share-card-tabs | tab=on tick=on | duel=true; 1 skipped | duel=true |
| share-card-tabs | tab=on tick=off | duel=false; 1 skipped | duel=false |
| share-card-tabs | tab=on tick=out | duel=true; 1 skipped | duel=true |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players importing a sharing code made before v2.1.51 whose maker had switched a situation tab off; the import then matches what the maker saw. Proven offline on both clients; no in-game gap (import is plain table work).
