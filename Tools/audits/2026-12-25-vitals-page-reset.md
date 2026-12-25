# Vitals Vision: Reset page leaves Health off (fix card)
Fix: Reset page turned Health back on for someone who had it off (B164).
Found by: release review v2.1.74
Code: Atmosphere/LowHealth.lua: ns.resetKeepsSwitches
Clients: both
Base: 993c4223

## Before / after
- Before: Health off, then Reset page: the red edges were back. Mana and Breath stayed as they were.
- After: all three rows' switches stay as they are.

## Who relies on the old behavior
- Players: Reset page keeps switches everywhere else (the user's call, 2026-11-21).
- Other features: Screen edges had a tick of its own till 2026-12-24; it is Health's switch now.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Each row's switch on or off (Health's two settings together and apart), with a setting of the page changed.
Test: Tools/offline/vitalspageresetmatrix.lua forever
Test: Tools/offline/vitalspageresetmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| vitals-page-reset | switch=health was=off | changed, settings reset | kept, settings reset |
| vitals-page-reset | switch=edges was=off | changed, settings reset | kept, settings reset |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more key kept by Reset page.
