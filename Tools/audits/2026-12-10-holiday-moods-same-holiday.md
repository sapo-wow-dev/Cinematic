# Holiday moods: the same holiday on a new scan is no change (fix card)
Fix: Holidays.lua's Changed compared the holiday before and after by table identity, and every Scan builds a new table, so while a holiday was on every CALENDAR_UPDATE_EVENT_LIST, timer and refresh wrote a "holiday mood:" log line and refreshed the tint and the time-of-day title.
Found by: audit 2026-12-10 (Holiday moods, commits 91fe608c, e5af06c9)
Code: Atmosphere/Holidays.lua: Same, Changed
Clients: both
Base: 37aed36c

## Before / after
- Before: during Winter Veil (or the Faire), each calendar event (the game sends several: opening the calendar, guild events, invites), each start/end timer and each settings refresh logged "holiday mood: Feast of Winter Veil (141)" again and set the tint dirty, the title's text again and the Tint page's line again.
- After: logged and refreshed only when the holiday changes (none to one, one to another, one to none, or its name).

## Who relies on the old behavior
(`python -I Tools/audit.py refs Changed RefreshTimeTitle TintPageHolidayChanged`, every hit read.)
- Players: nobody sees it (the same text set again, the tint the same color); their saved log fills slower.
- Other features: ns.RefreshTint (only marks the tint dirty), ns.RefreshTimeTitle (Visions/TimeOfDay.lua: sets the same text and places it), ns.TintPageHolidayChanged (Style/TintStyle.lua's line). Tint.lua's ZoneTargetColor caches by the tint table's identity: the HOLIDAYS entry's, the same across scans.
- Other addons: none.
- Tests that encode it: Tools/offline/holidaymoods.lua (reads ns.HolidayNow and log lines "not known", not the "holiday mood:" count): old checks hold. Dev/AtmosphereTest.lua reads only "holiday: calendar:" lines.

## States (the matrix)
The holiday on before and after a scan (none, Winter Veil, the Darkmoon Faire), and what scanned (the calendar's event, ns.RefreshHolidays). Each cell: "holiday mood:" lines written, ns.RefreshTimeTitle calls, ns.HolidayNow after.
Test: Tools/offline/holidaychangedmatrix.lua forever
Test: Tools/offline/holidaychangedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| holiday-changed | before=veil after=veil | log=1 title=1 now=Feast_of_Winter_Veil | log=0 title=0 now=Feast_of_Winter_Veil |
| holiday-changed | before=faire after=faire | log=1 title=1 now=Darkmoon_Faire | log=0 title=0 now=Darkmoon_Faire |
| holiday-changed-retail | before=veil after=veil | log=1 title=1 now=Feast_of_Winter_Veil | log=0 title=0 now=Feast_of_Winter_Veil |
| holiday-changed-retail | before=faire after=faire | log=1 title=1 now=Darkmoon_Faire | log=0 title=0 now=Darkmoon_Faire |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: nothing a player sees changes (the same holiday's refresh set the same text and color). Pinned: holiday-changed, 18 cells each client, 4 change, 14 unchanged (every real change still logs and refreshes once). Cost: per scan (calendar event, timer, refresh; never per frame) four field compares instead of one, no garbage; saves a log line, a title SetText + place and a tint redraw per repeat scan.
Not proven offline: how often the game sends CALENDAR_UPDATE_EVENT_LIST in a session (the saved log's "holiday mood:" count after a play session shows it).
