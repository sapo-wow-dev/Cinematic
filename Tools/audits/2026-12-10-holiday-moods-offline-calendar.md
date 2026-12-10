# Holiday moods: the offline stand-in has an empty calendar (fix card)
Fix: the offline settings sweep (Tools/offline/sweep.lua, both clients) FAILed "holidayMoods | Tint | Holiday moods: Lua error setting true: Atmosphere/Holidays.lua:#: attempt to compare number with table": the stand-in (Tools/offline/wow.lua) had no C_Calendar, and its catch-all stub answered GetNumDayEvents with a table. A tester's tool only; no player sees a change.
Found by: audit 2026-12-10 (Holiday moods, commits 91fe608c, e5af06c9)
Code: Tools/offline/wow.lua: Install's env (C_Calendar, C_DateAndTime)
Clients: both
Base: 872c7504

## Before / after
- Before: offline, ticking Holiday moods ran Holidays.lua's first read against the stub and errored; the sweep's holidayMoods line FAILed (a new FAIL, not in the baseline).
- After: the stand-in has the game's calendar shape with no events today (OpenCalendar, GetMonthInfo, GetNumDayEvents 0, GetDayEvent nil; GetCurrentCalendarTime a fixed date): the sweep reads the real code path, no holiday, no error. The addon is unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs C_Calendar C_DateAndTime`, every hit read.)
- Players: none (offline tools only).
- Other features: only Atmosphere/Holidays.lua reads C_Calendar / C_DateAndTime.
- Other addons: none.
- Tests that encode it: Tools/offline/holidaymoods.lua, holidaygatematrix.lua, holidayprofilematrix.lua, holidaychangedmatrix.lua put their own calendar in (onInstall runs after wow.Install): unchanged, ALL PASS. Tools/offline/sweep.lua and its baselines: the holidayMoods line was a new FAIL, never in sweep-baseline-*.txt; the baselines are unchanged.

## States (the matrix)
Holiday moods ticked or not, how it's read (ns.RefreshHolidays: the tick; the calendar's update event), on the plain stand-in. Each cell: ok and ns.HolidayNow, or the error. (The cells run in order on one load, as the sweep does: the first open is the refresh cell's.)
Test: Tools/offline/holidaystandinmatrix.lua forever
Test: Tools/offline/holidaystandinmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

(The fix is in the harness: Tools/audit.py copies wow.lua from the new side to both sides (HARNESS), so no cell can differ by it. Run by hand on wow.lua before the change: `moods=on via=refresh: error: Atmosphere/Holidays.lua:#: attempt to compare number with table`, the other 3 cells ok (forever, run 2026-12-10); after: all 4 `ok now=none`, pinned, both clients.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## The sweep
Tools/offline/sweep.lua forever, 2026-12-10: before this change (the page-gate fix, 9e7b1424, already in) 0 new FAIL lines, no holidayMoods line: the sweep's fresh install has Enable Style and the Atmosphere hub's Enable off (checked: styleGeneral false, visualEffects false, ns.StyleOn("tintStyle") false), so the gate no longer reads the calendar there. After: 0 new FAIL lines, 0 gone (2 known), baseline unchanged. This stand-in covers every gate-on path (holiday-standin's moods=on via=refresh errored on the old wow.lua).

## Risk
low: offline tools only; the addon's code is unchanged. Every offline test loads wow.lua: only Holidays.lua reads these two APIs. Cost: none in game.
Not proven offline: nothing new in game (the game's own calendar is the engine rule forever.calendar.open-before-read's).
