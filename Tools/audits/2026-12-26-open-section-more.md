# Unit Frames page: turning a part of it on leaves the frames under More as they were (fix card)
Fix: with Unit Frames' own rows off and another part of the page on, the first answer clicked hid the frames under More
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: UI/ShowRow.lua: S.OpenSection
Clients: both
Base: 61ade01633500d73249f1dde6a9520199ac206fb

## Before / after
- Before: the page's other frames were put on Always so nothing else moves, but not those under More (the totem timers): they started fading.
- After: those too.

## Who relies on the old behavior
- Players: none.
- Tests that encode it: showrowmatrix: unchanged.

## States (the matrix)
Each section of each page with several, off or on.
Test: Tools/offline/opensectionmatrix.lua forever
Test: Tools/offline/opensectionmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| open-section-forever | section=HUD:units/showInUnits off=yes | * | on, the rest as they were |
| open-section-retail | section=HUD:units/showInUnits off=yes | * | on, the rest as they were |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one click with that section off.
