# Combat Text Style, Text on You: on but the game's costs nothing (fix card)
Fix: with the page on and every look the game's, the pages still heard ~56 events, ran their 1 s loop and wrote the game's numbers setting over the player's own
Found by: audit 2026-12-03 (Tools/inert-plan.md, the user's rule)
Code: Style/CombatTextStyle.lua: gate.Live/Holds/Wire/Refresh, plate driver; Style/SelfTextStyle.lua: Live, Watch, Refresh
Clients: both
Base: HEAD (7d4356bf)

## Before / after
- Before: page on, every Who "game": 56-57 events heard, the loop on, the game's damage numbers forced to "1" (a player's own "0" overwritten). Text on You "game": ADDON_LOADED and loading screens heard, loop on. Plates coming and going cost 2 UnitGUID reads each with no number up.
- After: nothing heard, no loop, nothing written; the player's own setting stands (decision a: all "game" lets go). A row of ours works as before. Plates with no number up: 0 reads.

## Who relies on the old behavior
- Players: anyone with every row "game" who had the game's numbers off: the game's numbers stayed on before; now their own setting shows. Mixed rows (one "game", one ours): unchanged, "game" still holds numbers on.
- Other features: General tab off now counts as all "game" (loop off).
- Other addons: none found.
- Tests that encode it: combattext ability/pair/replay/spells/castsoff set ns.db by hand after login with no ns.BumpSettings(); combattexttabmatrix, selftexttabsmatrix.

## States (the matrix)
state off / game / changed / back, client.
Test: Tools/offline/inertcombattextmatrix.lua forever
Test: Tools/offline/inertcombattextmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| inert-combat-text | state=off | * | * |
| inert-combat-text | state=game | * | * |
| inert-combat-text | state=back | * | * |
| inert-combat-text | state=changed | * | * |
| inert-self-text | state=off | * | * |
| inert-self-text | state=game | * | * |
| inert-self-text | state=back | * | * |
| combat-text-plate-churn | state=off | * | reads=0 |
| combat-text-plate-churn | state=game | * | reads=0 |
| combat-text-plate-churn | state=changed | * | reads=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/combattexttabmatrix.lua | page=on tab=off | loop=on | loop=off (decision a) | the user, 2026-12-03 |
| Tools/offline/selftexttabsmatrix.lua | page=on tabOff=general | loop=on | loop=off | the user, 2026-12-03 |

(Not expectation changes: combattextabilitymatrix, combattextpairmatrix, combattextreplay,
combattextspells and combattextcastsoffmatrix set ns.db by hand; each now calls
ns.BumpSettings() after, as the menu's change would, and passes with its pins as they were.
The pair matrix's retail spellInstant cell showed a real fault on the way: resting, the log's
event went, so whether this client sends lines wasn't learned and a first hit after coming on
was judged by the meter alone. The log now stays till its first line.)

## Risk
medium: a setting changed without ns.BumpSettings() (a migration, a /run) leaves the gate stale until the next bump or settings open; the five old combat-text checks show exactly that. Combat paths are in-game only.
