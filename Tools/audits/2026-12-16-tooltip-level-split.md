# Tooltips: Level (friendly players) and Level (friendly NPCs) (fix card)
Fix: the old Level (friends) row covered friendly players and NPCs; a friendly player's level now has its own row (LevelPlayer), the old row keeps NPCs.
Found by: the user's request, commit 90fc6671
Code: UI/TooltipParts.lua, Core.lua, Migrations.lua (tooltipLevelPlayerV1 copies each saved Level tick into the new row, profiles too)
Clients: both
Base: 90fc6671^

## Before / after
- Before: a friendly player's level line was cut or kept by the Level row.
- After: by the new LevelPlayer row; the update copies the old tick, so nothing changes for existing players until they untick one.

## Who relies on the old behavior
- Tests: tooltipcutmatrix.lua and tooltiprefillmatrix.lua pin a friendly player's level to the new row (OK'd by the user 2026-12-16 in the commit message); tooltiplevelplayer.lua checks the update.

## States (the matrix)
The tooltip shapes (guild player, horde player, NPC kinds ...), each part kept or cut. Client both.
Test: Tools/offline/tooltipcutmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tooltip-cut | shape=guildplayer out=Level | 3 | - |

## Risk
low: the update copies the old tick into the new row everywhere (profiles included); a new install has both on. Cost: none per frame.
