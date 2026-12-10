# Holiday moods: the title and the calendar go by the Tint page's gate (fix card)
Fix: with the Tint Style page (or Enable Style) off and Holiday moods ticked, the tint stopped leaning to the holiday but the time-of-day title still read "Feast of Winter Veil · Dawn" and the calendar was still opened and read; and turning the page back on wasn't heard until the next calendar event or /reload.
Found by: audit 2026-12-10 (Holiday moods, commits 91fe608c, e5af06c9)
Code: Atmosphere/Holidays.lua: MoodsOn, ns.HolidayMoodsOn, Scan, ns.RefreshHolidays, ns.HolidayPageCheck; Atmosphere/Tint.lua: ns.RefreshTint; Visions/TimeOfDay.lua: TitleText
Clients: both
Base: faf26119

## Before / after
- Before: Holiday moods ticked, the Tint page off (or Enable Style off): the city tint stayed plain, but the zone card's time line still named the holiday and the calendar was opened and read at login and on its events. The page turned back on: nothing read again until the next calendar event, timer or /reload.
- After: the title and the calendar go by the same gate as the tint (Holiday moods ticked and ns.StyleOn("tintStyle")): page off, the title is the plain time of day and the calendar isn't read; the page switch's change (heard through ns.RefreshTint, which its onChange calls) reads the calendar again or drops the holiday at once.

## Who relies on the old behavior
(`python -I Tools/audit.py refs RefreshHolidays holidayMoods HolidayNow TitleText`, every hit read.)
- Players: only those with Holiday moods ticked and the Tint page or Enable Style off (both on by default): their title stops naming the holiday. Everyone else unchanged.
- Other features: Style/TintStyle.lua's Holidays line reads raw db.holidayMoods and ns.HolidayNow: with the page off (the page greyed) it now says "No holiday today." where it said "On now: <holiday>" (Style/ not touched: another session's edits). Visions/ZoneCard.lua reads ns.LoginTimeTitle (the title, gated now). ns.HolidayForce (tests) still bypasses the gate in Scan, but the title needs the gate now.
- Other addons: none.
- Tests that encode it: Tools/offline/holidaymoods.lua (runs with Enable Style and the page on: unchanged, ALL PASS both clients and reload mode); Dev/AtmosphereTest.lua holidaypage (sets tintStyle false then RefreshTint: now drops the holiday; only a shot there, no verdict), holidaytoday and holidaytint (set styleGeneral and tintStyle on first).

## States (the matrix)
Holiday moods ticked or not, Enable Style on/off, the Tint page's switch on/off, how the state came (set then RefreshHolidays: login, the tick; or switched: the page the other way first, then the cell's switches and ns.RefreshTint, the page switch's onChange). Each cell: the title (holiday/plain), ns.HolidayNow, whether the calendar was read in the step, the zone tint (lean/plain).
Test: Tools/offline/holidaygatematrix.lua forever
Test: Tools/offline/holidaygatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| holiday-gate | moods=on styleGeneral=on page=on how=switch | title=holiday now=Feast_of_Winter_Veil reads=no tint=lean | title=holiday now=Feast_of_Winter_Veil reads=yes tint=lean |
| holiday-gate | moods=on styleGeneral=on page=off how=set | title=holiday now=Feast_of_Winter_Veil reads=yes tint=plain | title=plain now=none reads=no tint=plain |
| holiday-gate | moods=on styleGeneral=on page=off how=switch | title=holiday now=Feast_of_Winter_Veil reads=no tint=plain | title=plain now=none reads=no tint=plain |
| holiday-gate | moods=on styleGeneral=off how=set | title=holiday now=Feast_of_Winter_Veil reads=yes tint=plain | title=plain now=none reads=no tint=plain |
| holiday-gate | moods=on styleGeneral=off how=switch | title=holiday now=Feast_of_Winter_Veil reads=no tint=plain | title=plain now=none reads=no tint=plain |
| holiday-gate-retail | moods=on styleGeneral=on page=on how=switch | title=holiday now=Feast_of_Winter_Veil reads=no tint=lean | title=holiday now=Feast_of_Winter_Veil reads=yes tint=lean |
| holiday-gate-retail | moods=on styleGeneral=on page=off how=set | title=holiday now=Feast_of_Winter_Veil reads=yes tint=plain | title=plain now=none reads=no tint=plain |
| holiday-gate-retail | moods=on styleGeneral=on page=off how=switch | title=holiday now=Feast_of_Winter_Veil reads=no tint=plain | title=plain now=none reads=no tint=plain |
| holiday-gate-retail | moods=on styleGeneral=off how=set | title=holiday now=Feast_of_Winter_Veil reads=yes tint=plain | title=plain now=none reads=no tint=plain |
| holiday-gate-retail | moods=on styleGeneral=off how=switch | title=holiday now=Feast_of_Winter_Veil reads=no tint=plain | title=plain now=none reads=no tint=plain |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with Holiday moods ticked (off by default) and the Tint page or Enable Style off notice (the title stops naming the holiday). Pinned: holiday-gate, 16 cells each client, 7 change (the bug's), 9 unchanged. Cost: ns.RefreshTint gains one ns.StyleOn call (a few table reads, no garbage) per call (setting changes, not per frame); RefreshHolidays the same once more.
Not proven offline: Enable Style toggled alone may not call ns.RefreshTint (the title still reads the gate live; the calendar stays as it was until the next refresh); Addon Conflicts' Theirs standing Tint Style aside live (ns.StyleSwitchYielded) isn't heard either; the Tint page's Holidays line with the page off ("No holiday today.") in game.
