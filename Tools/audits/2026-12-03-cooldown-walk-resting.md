# Cooldown Manager: its looks keep working while the frames rest (fix card)
Fix: with every row Always (the frames resting, 25707856), every Cooldown Manager look that walks its icons stopped: When ready, Flash, cooldown numbers, the ring, ticks, missing buffs
Found by: release review 2026-12-03 (v2.1.40)
Code: Frames.lua: EachCooldownIcon (CooldownEntries)
Clients: both
Base: 23bc49e0

## Before / after
- Before: a player with every row of the HUD on Always and a Cooldown Manager look picked (Only when ready, Flash on ready, the ring, ticks, missing buffs, cooldown numbers): the frames rested, were let go, and the icon walk found no bar: none of those looks showed or updated.
- After: while resting, the walk takes the four Cooldown Manager bars by name, in the scan's order, while their section is handled (the HUD's Show in frames switch and its section): the looks work as when awake. Section off: nothing, as before.

## Who relies on the old behavior
- Players: only those with every row Always (rest since 25707856, not yet released): the old behavior was never shipped.
- Other features: every caller of ns.EachCooldownIcon (Frames.lua ready, flash, numbers, centering; UI/CooldownBoth, CooldownMissing, CooldownRing, CooldownTicks): each keeps its own page and setting gates.
- Other addons: none (the game's own Cooldown Manager bars).
- Tests that encode it: inertframesmatrix (frames-seen / frames-cost unchanged).

## States (the matrix)
The rows (fading / every row Always: the frames rest), the HUD's Show in frames switch (the section handled or not).
Test: Tools/offline/inertframesmatrix.lua forever
Test: Tools/offline/inertframesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cooldown-walk | rows=always section=on | none | Essential,Utility,BuffIcon,BuffBar |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with every row Always and a Cooldown Manager look; the walk's order and bars are the scan's. Not proven offline: a bar another addon replaces while resting (the walk takes the global by name, as the scan does).
Performance: per walk while resting, one GroupHandled and four _G reads; the entries table reused, no garbage.
