# Cooldown rows' keys with EllesmereUI (fix card)
Fix: with EllesmereUI's cooldown manager, Essential Cooldowns' show/hide key left Utility, Buffs and Bars up
Found by: v2.1.84's code audit 2026-12-31 (B347), from 8b5d4ff1
Code: Frames.lua: Forced
Clients: both
Base: 0b7294a0

## Before / after
- Before: the key on Essential Cooldowns hid that row only: the other three follow EllesmereUI's row, not Essential's, since v2.1.84.
- After: they go along again, as before v2.1.84 and as without EllesmereUI. EllesmereUI's own row's key still takes all four.

## Who relies on the old behavior
- Players: nobody by intent; it came with v2.1.84. A row set to follow another by hand still goes by that row's key.
- Other features: FrameForced, FrameGroupForced and the frame key's press read Forced; RootOf (the pin key) already goes to EllesmereUI's row, which takes all four.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
EllesmereUI's cooldown manager loaded or not, the row whose key was pressed, EllesmereUI's row's key, Utility's own (unset, ticks, following another), client.
Test: Tools/offline/euicdkeysmatrix.lua forever
Test: Tools/offline/euicdkeysmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eui-cd-keys-loaded | key=essential own=unset | * | hide hide hide |
| eui-cd-keys-loaded | key=essential own=ticks | * | hide hide hide |
| eui-cd-keys-loaded | key=essential own=player | * | hide - hide |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only EllesmereUI cooldown manager users with a key on Essential Cooldowns. Not seen in game.
