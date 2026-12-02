# Combat Text Style: a wand's hit counts only after its shot, with its line (fix card)
Fix: any off-class hit within 2.5 s either side of your wand's Shoot, in any school, was drawn as your wand's
Found by: replay of in-game run q7217 (a warlock, 2026-12-01, 620.806)
Code: Style/CombatTextStyle.lua: ResolveOff (the wand branch), off.WAND_FLIGHT
Clients: both
Base: 05f6d6c^

## Before / after
- Before: TakeTime(off.wand, hit.at, 2.5): a hit in a school your class can't deal landing 2.5 s before or after a Shoot of yours took the shot and was drawn as your wand's. q7217: a Nature hit (a warlock deals none, no line) 0.125 s before a Shoot was drawn as yours.
- After: a wand's hit lands 0 to 1.2 s after its shot (0.17-0.22 s in q7217), and with the log's lines coming it needs a line within 0.15 s of it that no hit of yours took; a shot not used stays for the next hit. No log (retail): after its shot, as before but no longer before it.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ResolveOff WAND_SHOOT`, read every hit.)
- Players: nothing saved.
- Other features: off-class rules (weapon procs, damage shields) unchanged.
- Other addons: none.
- Tests that encode it: combattextreplay.lua (q7217 added: its three wand hits yours, the Nature hits left out), combattextpairmatrix.lua (wandShot unchanged), linekinds, combattextabilitymatrix, linecolors, totemhit (HEAD versions hold).

## States (the matrix)
Your class (a warlock), a Shoot, an off-class hit before or after it, with its line or not, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=strangerBeforeWand | mine=1 out=0 drawn=s | mine=0 out=1 drawn=none |
| combat-text-pair | seq=wandNoLine | mine=1 out=0 drawn=s | mine=0 out=1 drawn=none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a wand shot flying over 1.2 s (far range) has its hit left out; a wand hit whose line a hit of yours took and no spare one within 0.15 s is left out. Not proven in game: long range, a priest's or mage's wand (other schools).
