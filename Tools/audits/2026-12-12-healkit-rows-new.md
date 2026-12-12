# HealKit: its frames get rows (card for a new feature)
Fix: none: 418885cb brought HealKit support, so its frames fade and show by rows v2.1.55 doesn't have
Found by: checkup 2026-12-12 (the matrix against v2.1.55)
Code: Support/HealKit.lua
Clients: both
Base: 418885cb^

## Before / after
- Before: no row for HealKit's target, target's target or focus frame; one added by hand was a row of its own.
- After: a row each on the Addons page. New since v2.1.55, so every cell of the matrix differs from it.

## Who relies on the old behavior
- Players: those who added HealKitAnchor by hand: 2026-12-12-healkit-anchor-carried.md.

## States (the matrix)
The same as that card's, which pins every cell.
Test: Tools/offline/healkitanchormatrix.lua forever
Test: Tools/offline/healkitanchormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| healkit-anchor | installed=yes | * | * |
| healkit-anchor | installed=no | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with HealKit installed. Any outcome is let through here: the test's pins say what's right.
