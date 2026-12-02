# Combat Text Style: an ability landing in a swing's instant keeps its line (fix card)
Fix: an ability of yours (Rake) landing in the same instant as your PLAYER_SWING, with that frame's one log line, was left out: the line was made the swing's
Found by: in-game run q5436 (2026-12-01, 26.606)
Code: Style/CombatTextStyle.lua: TakeLine
Clients: both
Base: f9620e3^

## Before / after
- Before: PLAYER_SWING, your Rake cast, one line and Rake's hit in one instant. The line, in a PLAYER_SWING's frame, went to the swing lines; Rake (an ability, not a swing) couldn't take it and was left out. The swing had missed (misses come with no line).
- After: an ability whose cast is in its frame, landing in that instant, takes the swing-marked line of its own instant; the swing keeps it as its credit (PLAYER_SWING proves the swing yours), so its miss or hit landing later still shows.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TakeLine`, read every hit.)
- Players: nothing saved.
- Other features: TakeLine's callers: Claim (plate hits), OnOwnHit (heals on you: not melee, unchanged).
- Other addons: none.
- Tests that encode it: combattextpairmatrix.lua (other cells unchanged), combattextreplay.lua (six fights, q5436 added: 24 of 24 that can be proven yours), linekinds, combattextabilitymatrix, linecolors, totemhit (HEAD versions hold).

## States (the matrix)
An ability's hit in a PLAYER_SWING's instant with one line, the swing's result later, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=abilityInSwingFrame | mine=1 out=1 drawn=w | mine=2 out=0 drawn=s,w |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the swing's credit stays up to 1.5 s; if your swing's result never shows on the plate, a stranger's swing on your target in that time could take it (as for any lineless PLAYER_SWING). The ability is yours by its cast in its frame. Not fixed, by the rule (only ever your own): a RESIST with no cast of yours in its frame and no line (q5436 28.031, likely your Rake's bleed) can't be proven yours and stays left out; combattextreplay.lua names it.
