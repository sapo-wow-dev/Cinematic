# Combat Text Style: a pet's cast no longer takes your spell's line under My actions (fix card)
Fix: under My actions, a spell hit of yours with its line just after your pet's cast finished was drawn as your pet's, and the pet's own hit then left out
Found by: audit 2026-12-01 (finding 8), seen in run q7217 (a warlock, 619.374)
Code: Style/CombatTextStyle.lua: Mine (rule 1b), FilterSendsPet, SendsYours (petOnly)
Clients: both
Base: 790a313^

## Before / after
- Before: rule 1b (made for MSBT's filter, which sends your pet's lines in your colors) ran under every filter: your Corruption tick, its line in the instant your imp's Firebolt cast finished, was drawn as the imp's and used the imp's cast; the Firebolt landing 0.42 s later found no cast and was left out.
- After: 1b runs only while the Combat Log's filter sends your pet's lines (a part with your pet among its sources, as MSBT's). Under My actions the tick is yours, and the Firebolt (no line) is your pet's by its cast, as the pet rules say.

## Who relies on the old behavior
(`python -I Tools/audit.py refs Mine PetCastJustDone`, read every hit.)
- Players: nothing saved.
- Other features: PetHit (unchanged), the pet's look (PetSpellTaken).
- Other addons: MSBT Forever's filter (sends pet lines): 1b unchanged there.
- Tests that encode it: linekinds.lua section 6 (1b under MSBT's filter, no sourceFlags: still runs), combattextpairmatrix.lua, combattextreplay.lua (seven fights unchanged), combattextabilitymatrix, linecolors, totemhit (HEAD versions hold).

## States (the matrix)
A pet out, its cast finishing, your spell's hit with its line in that instant, the pet's hit with none after, the filter (My actions), the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=petCastThenYourTick | mine=0 out=1 drawn=s | mine=1 out=0 drawn=s,s |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only under filters without your pet among the sources; there the pet's lineless hits go by the pet rules (your pet's cast, your target) as before 1b. Also: the replay harness learned pets and each fight's class and buffs (ns.CombatTextOff exposed for it); the earlier fights replay unchanged as their real class (druid).
