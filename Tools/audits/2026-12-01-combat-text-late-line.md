# Combat Text Style: a late line still finds its hit (fix card)
Fix: a combat log line that came late (after a long frame) dropped the hits of yours still waiting for it, then waited itself: your numbers were lost
Found by: audit 2026-12-01 (finding 4, whose-hit matching)
Code: Style/CombatTextStyle.lua: OnLine, LATE
Clients: both
Base: cb73fb2^

## Before / after
- Before: after a stutter (a long frame), your spells' lines came in a burst after the hits. Each line first dropped every hit waiting more than 0.15 s (as someone else's), then found none to pair with: those hits of yours never showed. Trace 2026-12-01 42825.5-42826.788 (Forever druid, solo): 2 of yours left out in the same instant 3 lines came.
- After: a line takes a hit of yours landed in its instant first (as before), else the oldest one still waiting, up to 1.5 s old; the next line of the burst takes the next. Hits nobody's line came for are still dropped by the frame loop after 0.15 s, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TakeLine OnLine CombatTextLines MELEE_HOLD`, read every hit.)
- Players: nothing saved; only what's drawn changes.
- Other features: none call OnLine but the page's own COMBAT_LOG_MESSAGE listener.
- Other addons: none (no Support/ file).
- Tests that encode it: Tools/offline/linekinds.lua (drives OnLine with hits already waiting within HOLD: unchanged, its HEAD version passes on the new code), combattextabilitymatrix.lua, linecolors.lua, totemhit.lua (all pass, both clients).

## States (the matrix)
The states this code reads: which hits wait and how old (yours with a line, a stranger's with none), when the line comes (same instant, late after a long frame, late with frames running), whether a swing or spell, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=spellLateHitch | mine=0 out=1 drawn=none | mine=1 out=0 drawn=s |
| combat-text-pair | seq=burstAfterHitch | mine=0 out=3 drawn=none | mine=3 out=0 drawn=s,s,s |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only when a line comes with no hit of its instant waiting and older hits still waiting (a frame loop that hadn't run: a long frame). Then a stranger's hit waiting up to 1.5 s could take your late line, solo, if it landed before yours (pinned the other way round: seq=strangerThenYoursHitch, yours landing in the line's instant wins). Not proven offline: how often the frame loop doesn't run between a hit and its line in game (the 2026-12-01 trace says it happens); ctspells step 5's recording shows it.
