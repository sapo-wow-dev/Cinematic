# Keyboard Map: its window's look is put on as it opens (fix card)
Fix: the look left for a window till it opens (ns.ApplyMenuSkin) never ran for the Keyboard Map (B288).
Found by: release v2.1.79's audit, 2026-12-28
Code: QoL/KeyboardMap.lua: CreateBoard
Clients: both
Base: f51b2fc9

## Before / after
- Before: the map set its own OnShow over the one its window came with, so pieces still waiting for the picked menu look kept the old one.
- After: both run. It listens and stops listening as before.

## Who relies on the old behavior
- Players: none known. The look is the one every other window of ours gets as it opens.
- Other features: Backups, the Rule Editor and the Why window use the same window and hook, not replace.
- Other addons: none.
- Tests that encode it: none; keyboardlook.lua passes as before.

## States (the matrix)
The first time it opens or again; to stay, or while its key's held.
Test: Tools/offline/keyboardskinmatrix.lua forever
Test: Tools/offline/keyboardskinmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| keyboard-map-skin | how=stay | look left, listens, shut quiet | look put on, listens, shut quiet |
| keyboard-map-skin | how=held | look left, listens, shut quiet | look put on, listens, shut quiet |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more call as the map opens; not run in game.
