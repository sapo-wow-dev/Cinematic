# Holiday moods: a profile switch, import or reset turns them on or off at once (fix card)
Fix: Profiles.lua's SettingsChanged (a profile switch, an import, a reset) refreshed the tint but not Holiday moods: a profile turning holidayMoods on showed no holiday (title or tint) until /reload, and one turning it off kept the holiday's title until the next calendar scan.
Found by: audit 2026-12-10 (Holiday moods, commits 91fe608c, e5af06c9)
Code: Profiles/Profiles.lua: SettingsChanged
Clients: both
Base: 4c8d1023

## Before / after
- Before: switching to (or importing, or resetting to) a profile with Holiday moods ticked, the Tint page on as before: no holiday named and no city tint until /reload. Switching to one with it off: ns.HolidayNow kept the holiday (the title already gated it off, the Tint page's line still named it) until the next calendar event or timer.
- After: the loaded profile's Holiday moods take at once: the calendar read (opened once if it wasn't), the holiday named and tinted; off, dropped.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SettingsChanged RefreshHolidays`, every hit read.)
- Players: those switching between profiles that differ in Holiday moods (off by default). Nobody relies on the holiday waiting for /reload.
- Other features: SettingsChanged also runs for one switch (ns.SettingsChanged(true): ShowMe.lua, Welcome.lua) and FollowHud.lua: RefreshHolidays runs there too (off: one unregister; on: one day's scan, 0.007 ms). It runs before RefreshTint, so Holidays.lua's page check (fix card 2026-12-10-holiday-moods-page-gate.md) sees nothing new: one scan, not two.
- Other addons: none.
- Tests that encode it: Tools/offline/onesettingsnap.lua, holidaymoods.lua, holidaygatematrix.lua: old versions hold on the new code. Tools/offline/qolrefreshmatrix.lua fails 17 (forever) / 7 (retail) cells at HEAD already, the same on the new code (0 changed): not this fix's (reported apart).

## States (the matrix)
Holiday moods and the Tint page's switch in the profile left (heard before), and in the profile loaded; then ns.SettingsChanged. Each cell: ns.HolidayNow after, the title (holiday/plain).
Test: Tools/offline/holidayprofilematrix.lua forever
Test: Tools/offline/holidayprofilematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| holiday-profile | moodsBefore=on pageBefore=on moodsAfter=off pageAfter=on | now=Feast_of_Winter_Veil title=plain | now=none title=plain |
| holiday-profile | moodsBefore=off pageBefore=on moodsAfter=on pageAfter=on | now=none title=plain | now=Feast_of_Winter_Veil title=holiday |
| holiday-profile-retail | moodsBefore=on pageBefore=on moodsAfter=off pageAfter=on | now=Feast_of_Winter_Veil title=plain | now=none title=plain |
| holiday-profile-retail | moodsBefore=off pageBefore=on moodsAfter=on pageAfter=on | now=none title=plain | now=Feast_of_Winter_Veil title=holiday |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players switching between profiles that differ in Holiday moods (off by default). Pinned: holiday-profile, 16 cells each client, 2 change, 14 unchanged (the page's own changes were already heard, through RefreshTint). Cost: per SettingsChanged (a profile switch, import, reset, one welcome/Show me switch; never per frame) one RefreshHolidays: off, an unregister; on, one day's calendar scan (0.007 ms, a few small tables). Until the Changed identity fix (next card) each on-scan also logs a line and refreshes the tint and title.
Not proven offline: a real ns.SetProfile / import Load (the matrix sets ns.db and calls ns.SettingsChanged, their shared end); the first profile turning it on opening the calendar in game (OpenCalendar's update event).
