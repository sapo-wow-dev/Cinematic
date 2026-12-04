# Combat Text Style: the Combat Log's filter changed at logout only while our numbers are on (fix card)
Fix: at logout the saved Combat Log filter was set to My actions whenever the page was on, even with our numbers off (every row the game's, Numbers unticked, or ForeverCombatText loaded): the player's combat log tab showed other lines after a relog for numbers they never see
Found by: release review 2026-12-03 (v2.1.40); the user picked "fix it"
Code: Style/CombatTextStyle.lua: FixFilterAtLogout
Clients: forever
Base: c63d9ac8

## Before / after
- Before: Combat Text Style on, the Combat Log on What happened to me?: at logout its filter was saved as My actions, whatever drew the numbers.
- After: only while our numbers are on and not held back (On(): the page on, Numbers ticked, a row ours, ForeverCombatText not loaded). Otherwise the player's filter stays.

## Who relies on the old behavior
- Players: those with our numbers on keep the fix-up (unchanged); the rest keep their filter.
- Other features: the in-game "click My actions" line (unchanged: it runs only while our numbers listen).
- Other addons: ForeverCombatText players' filter left alone.
- Tests that encode it: Tools/offline/linekinds.lua (its page-off check wrote the page's switch without the settings bump the switch does: a bump added, the check's expectation unchanged).

## States (the matrix)
The page on/off, Numbers on/off, ForeverCombatText loaded or not, the saved filter What happened to me? / My actions.
Test: Tools/offline/combattextfiltermatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| logout-filter | page=on numbers=on blocked=yes saved=what-happened | saved=my-actions | saved=what-happened |
| logout-filter | page=on numbers=off blocked=no saved=what-happened | saved=my-actions | saved=what-happened |
| logout-filter | page=on numbers=off blocked=yes saved=what-happened | saved=my-actions | saved=what-happened |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/linekinds.lua | at logout, the page off: left alone | page switch written with no bump | a settings bump after it (same expected result) | the user 2026-12-03: "OK the change" |

## Risk
low: logout only; a player with our numbers on gets the same fix-up as before. Not covered offline: every row set to the game's (gate.OursAny), the same On() gate as Numbers off.
