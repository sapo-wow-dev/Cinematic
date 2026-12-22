# Combat text: your tick in the game's options stays (fix card)
Fix: with Combat Text Style drawing a kind of number (Your damage: Cinematic's), a tick of yours in the game's Combat options (Damage under Text on Target) was written back off at once, for good. Now it is your choice of who draws: the row turns to The game's, and the value stands.
Found by: player case (the user, 2026-12-21, screenshot of the game's Damage box unticked: "we fixed this CVAR resetting, but it's not")
Code: Core.lua: SettingsTick, KeptPicks, CheckHeldCVar; Style/CombatTextStyle.lua: GAME_SETS (onPlayerChange)
Clients: both
Base: 17aca1a1

## Before / after
- Before: the page's kept sets ("Game's damage/heal/pet numbers off" and "on") wrote any outside change back (2026-11-20, so a reset of the game's options couldn't undo Your damage = ours). Your own tick counted as one. The earlier fixes (reset restore 2026-11-23, two holders 2026-12-10) kept your saved value and put it back once the sets let go, which never happens while the page stays on.
- After: a change made from the game's Settings window (its code in the stack) that is not its Defaults button (SettingsPanel:CheckIsSettingDefaults() false) is yours: the value stands, the held copy and its saved value are dropped as for any "yours wins" change, and the kind's row turns to The game's (you ticked) or None (you unticked). A reset (Defaults), another addon, a /run and the console are written back as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs GAME_SETS KeptPicks onPlayerChange`, every hit read.)
- Players: only a tick or untick in the game's own Combat options changes anything; no saved key is added, changed or removed unmigrated. Rows set to Cinematic's keep holding the game's numbers off until the player ticks.
- Other features: plate pick sets (onPlayerChange without keep) take the old path, unchanged. Reset restore, two holders and Keep yours are unchanged (matrices below). Text on You's set is not kept: unchanged.
- Other addons: their writes go the "another addon" path, written back as before.
- Tests that encode it: cvarresetmatrix, cvarholdersmatrix, combattextkeep, combattextrestmatrix, resetcvarstest, heldcvarwho, gamesettingsedit, resumematrix, inertcombattextmatrix, plateholdsfightmatrix, duelplateholdmatrix: all pass on both clients, no expectation changed.

## States (the matrix)
Writer (the Settings window's tick, its Defaults, another addon, the console) x row (Cinematic's, The game's) x CineMode's combat text off holding it or not.
Test: Tools/offline/combatticktickmatrix.lua forever
Test: Tools/offline/combatticktickmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-your-tick | writer=tick row=ours | damage=0 row=ours | damage=1 row=game |
| combat-text-your-tick | writer=tick row=game | damage=1 row=game | damage=0 row=none |

## Expectations changed
None.

## Not covered
In game: the real tick in the dropdown on Forever (the stack seen there has the Blizzard_SettingsDefinitions_Frame file on top); Retail's own options window; heal and pet rows (the same code, not clicked).
