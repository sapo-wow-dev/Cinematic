# Cooldown rows: the game's follow EllesmereUI's while unset (fix card)
Fix: with EllesmereUI's cooldown manager, its cooldown bars never came up in fights in CineMode
Found by: player case 2026-12-31 (B346)
Code: Support/EllesmereUI.lua: FollowItsRow; Frames.lua: IsCineShowOn, IsCombatShowOn, IsListOn, FallbackTurns; Profiles/ProfileModules.lua: EveryRow
Clients: both
Base: 43b566e8

## Before / after
- Before: EllesmereUI's icons are children of the game's cooldown viewers. Its row said In combat, the game's rows started without it, so the bars stayed hidden in fights.
- After: the game's four rows go by EllesmereUI's row (ticks, rule, Always, hover) while nothing is saved for them. A row with anything saved keeps it.

## Who relies on the old behavior
- Players: with EllesmereUI's cooldown manager and untouched cooldown rows, the cooldowns now show in fights and with an enemy targeted, as its row says. OK'd by the user 2026-12-31 ("Make them follow").
- Other features: EveryRow skips rows that follow to start with; these are still written, so profiles save the same values. The Cooldown Manager page's Show in reads "Same as EllesmereUI cooldowns".
- Other addons: none; nothing is set unless EllesmereUICooldownManager loads with its support on.
- Tests that encode it: none.

## States (the matrix)
EllesmereUI loaded or not, its row (default, off, Always, a rule, following ours), Essential's and Utility's own (unset, on, off, a rule), client.
Test: Tools/offline/euicdrowsmatrix.lua forever
Test: Tools/offline/euicdrowsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eui-cd-rows-loaded | row=default essential=unset | * | * |
| eui-cd-rows-loaded | row=off essential=unset | * | * |
| eui-cd-rows-loaded | row=always essential=unset | * | * |
| eui-cd-rows-loaded | row=rule essential=unset | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only EllesmereUI cooldown manager users with untouched cooldown rows.
