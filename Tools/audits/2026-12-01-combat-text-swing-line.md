# Combat Text Style: a swing takes its own line, the newest (fix card)
Fix: a swing took the oldest combat log line kept from the last second; a leftover line went to your swing and your swing's own line was left for a stranger's swing, drawn as yours
Found by: audit 2026-12-01 (finding 5, whose-hit matching)
Code: Style/CombatTextStyle.lua: TakeLine, Physical (timed as it landed)
Clients: both
Base: 4ce51c3^

## Before / after
- Before: a line no hit took (a kill's, a hit of yours on a mob with no nameplate) stayed up to 1 s; your next swing took it, and your swing's own line waited, taken by the next physical hit on the mob, anyone's. Solo, a stranger's swing could show as yours. Trace 2026-12-01 42850.920: the swing took a line 0.92 s old, not its own 0.035 s one.
- After: a swing takes the newest line kept (its own: swings' lines came 0-0.07 s before their hits in the 2026-12-01 fights, at most about 0.5 s). The leftover expires after 1 s as before. A physical hit takes a line of its own instant first, and is timed as it landed (Physical claimed it a frame later, with that frame's time): run q0add 15.738, an extra swing came with its own line and no PLAYER_SWING, took an older swing's line, and its own went to a Thorns hit; fixed before commit (cells thornsInPhysicalInstant, thornsAfterLineInInstant on the thorns card). Also checked by Tools/offline/combattextreplay.lua. Spells and ticks unchanged (the newest within 0.15 s). With a filter that colors swings apart (MSBT's), a swing's own kind of line is still taken oldest first (unchanged).

## Who relies on the old behavior
(`python -I Tools/audit.py refs TakeLine OnLine CombatTextLines MELEE_HOLD`, read every hit.)
- Players: nothing saved; only which hit is drawn as yours changes.
- Other features: TakeLine's callers: Claim (plate hits), OnOwnHit (heals on you: not melee, unchanged).
- Other addons: none.
- Tests that encode it: Tools/offline/linekinds.lua lines 92-100 (swing-kind lines, a swing taking any line when one is kept: still pass, its HEAD version on the new code), combattextabilitymatrix.lua (swing cells unchanged), linecolors.lua, totemhit.lua: all pass, both clients.

## States (the matrix)
The states this code reads: lines kept and their ages, whether the hit is a swing (melee) or not, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=staleThenSwingThenStranger | mine=2 out=0 drawn=w,w | mine=1 out=1 drawn=w |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low-medium: two lines of yours kept at once (a swing's line 0.45 s early, a spell's line between): the swing takes the spell's line instead of its own; the spell's hit already took its own in its instant, so both still show (pinned: seq=swingLeadSpellBetween mine=2). A line of a kind that's no hit (a kill's) arriving between a swing's line and its hit: the swing takes it and its own is left 1 s, as before for any leftover. Not proven offline: how swing lines time on other classes and latencies (the 2026-11-11 recording had them 0.3-0.75 s early); ctspells step 5 records it.
