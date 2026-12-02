# Combat Text Style: a Combat Log filter part with no flag on sends nothing (fix card)
Fix: My actions' second part (no sources, both destination flags false) was read as "any source", so the pet rule (790a313's gate) still thought your pet's lines come, and kept taking your spells' lines as your pet's
Found by: in-game run q6b07 (2026-12-02, a warlock): 3 imp Firebolts left out; in game after the fix: qbeda, 22 of 22, none left out
Code: Style/CombatTextStyle.lua: SendsYours (FilterSendsYours, FilterLists, FilterSendsPet read through it)
Clients: both
Base: d000537^

## Before / after
- Before: a filter part with sourceFlags nil read as "from anyone", pet included, whatever its destFlags. The saved My actions has one: sourceFlags nil, destFlags { MINE = false, MY_PET = false }, listing the miss events. So FilterSendsPet was true under My actions: rule 1b ran, your Corruption/Immolate ticks' lines went to the imp, and its Firebolts after them were left out (q6b07: 8.801, 11.180, 13.651).
- After: a part whose destination list has no flag on matches no one. In game that part sends nothing: it lists the misses, and no miss ever came with a line (q408d, q02f0). FilterSendsPet is false under My actions: your ticks yours, the imp's Firebolts the imp's (by its cast, as the pet rules say). My actions still sends your hits (its first part); MSBT's filter (sources you and your pet) unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SendsYours FilterSendsPet FilterLists`, read every hit.)
- Players: nothing saved.
- Other features: FilterSendsYours (the What happened to me? check: My actions still sends yours), FilterLists("DAMAGE_SHIELD") (still no), FilterSendsPet (now no under My actions).
- Other addons: MSBT Forever's filter: unchanged.
- Tests that encode it: combattextpairmatrix.lua and combattextreplay.lua now hold the saved My actions whole (both parts); linekinds section 11 (My actions with its second part: sends yours, still), combattextabilitymatrix, linecolors, totemhit (HEAD versions hold).

## States (the matrix)
The saved My actions (both parts), a pet's cast, your spell's hit with its line, the pet's hit with none, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=petCastThenYourTick | mine=0 out=1 drawn=s | mine=1 out=0 drawn=s,s |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/combattextpairmatrix.lua, Tools/offline/combattextreplay.lua | the My actions stand-in | its first part only | both parts as the saved file has them (pins unchanged) | the user, 2026-12-02: "Yes, commit it" |

## Risk
low: a filter someone made with a destination list all off sends nothing to us now either (it sends nothing in game, by the misses). Not proven: a filter with sources none and destinations on (What happened to me?'s second part: still read as on you only, unchanged).
