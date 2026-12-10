# Tint: the Holidays line says Off. while holiday moods can't show (fix card)
Fix: the line under Holiday moods read the tick alone; with the Tint page or Enable Style off it said "No holiday today." though no holiday could show
Found by: audit 2026-12-09 (checkup, after 9e7b1424)
Code: Style/TintStyle.lua: the page's RefreshHolidays (its Holidays line)
Clients: both
Base: a9c8bf30

## Before / after
- Before: Holiday moods ticked, the Tint page (or Enable Style) off: "No holiday today.", even during Winter Veil.
- After: "Off." then, as with the tick off. "On now: <holiday>" / "No holiday today." only while moods count (ns.HolidayMoodsOn).

## Who relies on the old behavior
(`python -I Tools/audit.py refs HolidayMoodsOn holidayMoods "No holiday today"`.)
- Players: none saved; the line's words only.
- Other features: ns.HolidayMoodsOn (Atmosphere/Holidays.lua), unchanged.
- Other addons: none.
- Tests that encode it: Dev/AtmosphereTest.lua holidays step (the page on: Off. unticked, then On now / No holiday today.): kept, its page is on.

## States (the matrix)
Holiday moods ticked or not x Enable Style x the Tint page's switch x Winter Veil in the calendar or none.
Test: Tools/offline/tintholidaylinematrix.lua forever
Test: Tools/offline/tintholidaylinematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tint-holiday-line | moods=on page=off | No holiday today. | Off. |
| tint-holiday-line | moods=on styleGeneral=off | No holiday today. | Off. |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one line of words on the Tint page. Not in this fix: Enable Style toggled alone, or Addon Conflicts handing Tint to another addon, still isn't heard by the calendar read till the next RefreshTint (the finding's other half; the line itself is right whenever the page redraws).
