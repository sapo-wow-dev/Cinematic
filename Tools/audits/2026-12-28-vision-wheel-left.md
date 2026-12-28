# The Vision Wheel's old switch: no longer turns Wheels on, nor counts as a newer version's (fix card)
Fix: someone whose only wheel was the Vision Wheel had Wheels read On with none on (B285), and a code from v2.1.78 or older with it on said 1 setting from a newer Cinematic is skipped (B289).
Found by: release v2.1.79's audit, 2026-12-28
Code: Migrations.lua: ns.QolPageForImport
Clients: both
Base: f51b2fc9

## Before / after
- Before: updating with only the Vision Wheel on turned Wheels on, with nothing on under it. An older code with it said a setting was skipped.
- After: Wheels stays off then, and the old switch is taken out quietly. Another wheel on turns Wheels on as before.

## Who relies on the old behavior
- Players: none. The wheel is gone since v2.1.79 (the user: "get rid of vision wheel"); its key does nothing. Someone already updated isn't changed again.
- Other features: Core.lua's PAGE_SWITCH and KEYS don't name it; nothing reads it.
- Other addons: none.
- Tests that encode it: Tools/offline/qolpagematrix.lua (below).

## States (the matrix)
Its switch on, off or never saved; another wheel's the same; the live settings, a code from before, a code from today.
Test: Tools/offline/visionwheelmatrix.lua forever
Test: Tools/offline/visionwheelmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| vision-wheel-left | place=live vision=on other=off | Wheels on; 0 skipped | Wheels off; 0 skipped |
| vision-wheel-left | place=live vision=on other=unsaved | Wheels on; 0 skipped | Wheels off; 0 skipped |
| vision-wheel-left | place=oldcode vision=on other=on | Wheels on; 1 skipped | Wheels on; 0 skipped |
| vision-wheel-left | place=oldcode vision=on other=off | Wheels on; 1 skipped | Wheels off; 0 skipped |
| vision-wheel-left | place=oldcode vision=on other=unsaved | Wheels on; 1 skipped | Wheels off; 0 skipped |
| vision-wheel-left | place=oldcode vision=off other=on | Wheels on; 1 skipped | Wheels on; 0 skipped |
| vision-wheel-left | place=oldcode vision=off other=off | Wheels off; 1 skipped | Wheels off; 0 skipped |
| vision-wheel-left | place=oldcode vision=off other=unsaved | Wheels off; 1 skipped | Wheels off; 0 skipped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/qolpagematrix.lua | the Vision Wheel's switch | turns Wheels on and is kept | turns nothing on and goes | the user 2026-12-28 |

## Risk
low: only saves and codes from before v2.1.79 with that wheel's switch in them.
