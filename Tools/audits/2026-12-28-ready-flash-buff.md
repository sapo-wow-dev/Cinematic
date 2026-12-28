# Ready flash: as the cooldown ends, not its buff (fix card)
Fix: with the spell's own buff or totem up, Flash on ready went by the buff's end: early, late, at the cast or never.
Found by: audit 2026-12-28 (Frames.lua)
Code: Frames.lua: ready.Read
Clients: both (the game's code read on Forever)
Base: 21a3f6f1

## Before / after
- Before (20 s cooldown): an 8 s buff flashed "ready" at 8 s, a 60 s one at 60 s, one with no end at the cast or never.
- After: at 20 s, or as the cooldown is reset.

## Who relies on the old behavior
- Players: Flash is on by default on the Utility bar (Smart set); no setting changes.
- Other features: the 0.1 s look takes the icon when the spell's own cooldown isn't told, as it did for hidden times.
- Tests: Tools/offline/cooldownnever.lua's flash checks kept.

## States (the matrix)
no buff, a longer one, a shorter one, one with no end; come with the cast or later; the cooldown reset or not; the spell's own cooldown told or hidden.
Test: Tools/offline/readyflashbuffmatrix.lua forever
Test: Tools/offline/readyflashbuffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| readyflash-buff | buff=long reset=no told=plain | * | 20 s |
| readyflash-buff | buff=short reset=no told=plain | * | 20 s |
| readyflash-buff | buff=endless reset=no told=plain | * | 20 s |
| readyflash-buff | buff=endless reset=yes told=plain | * | 5 s |
| readyflash-buff | buff=long told=hidden | * | look |
| readyflash-buff | buff=short told=hidden | * | look |
| readyflash-buff | buff=endless told=hidden | * | look |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one GetSpellCooldown table a refresh, only with such a buff up and the spell on cooldown. Not proven in game; Retail's Cooldown Manager code isn't on disk.
