-- Holiday moods (Atmosphere/Holidays.lua, the Tint page's Zones tab) on a
-- stand-in calendar shaped as the game's (probe holidayprobe, qe0bb Forever
-- 2026-12-10: empty until OpenCalendar, CALENDAR_UPDATE_EVENT_LIST then;
-- Winter Veil id 141 from 06:00, the Faire 264, Call to Arms 1840):
--   python -I Tools/offline/run.py Tools/offline/holidaymoods.lua [forever|retail] < /dev/null
-- PASS or FAIL per check.

local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now = { year = 2026, month = 12, monthDay = 15, hour = 5, minute = 0 }
local monthShown = { year = 2026, month = 12 }
local loaded = false -- the calendar's data (after OpenCalendar's update)
local opens = 0
local timers = {}
local zone = "Stormwind City" -- (the holiday color is for capital cities only)
local afters = {}
local mode = os.getenv("HOLIDAY_MODE") -- "reload": the calendar's data there before it's opened
local function Event(id, title, startH, endDay, endH)
	return { eventID = id, title = title, calendarType = "HOLIDAY",
		startTime = { year = 2026, month = 12, monthDay = 15, hour = startH, minute = 0 },
		endTime = { year = endDay > 31 and 2027 or 2026, month = endDay > 31 and 1 or 12,
			monthDay = endDay > 31 and endDay - 31 or endDay, hour = endH, minute = 0 } }
end
local today = {}

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_Calendar = {
		OpenCalendar = function() opens = opens + 1 end,
		GetMonthInfo = function() return { year = monthShown.year, month = monthShown.month, numDays = 31 } end,
		GetNumDayEvents = function(offset, day)
			if not loaded then return 0 end
			local m = monthShown.month + offset
			if m ~= now.month or day ~= now.monthDay then return 0 end
			return #today
		end,
		GetDayEvent = function(_, _, i) return today[i] end,
	}
	C_DateAndTime = { GetCurrentCalendarTime = function()
		return { year = now.year, month = now.month, monthDay = now.monthDay, hour = now.hour, minute = now.minute }
	end }
	C_Timer.NewTimer = function(seconds, fn)
		local t = { seconds = seconds, fn = fn }
		t.Cancel = function() t.cancelled = true end
		timers[#timers + 1] = t
		return t
	end
	GetRealZoneText = function() return zone end
	C_Map = C_Map or {}
	C_Map.GetAreaInfo = function(id) return id == 1519 and "Stormwind City" or nil end -- (the city list's)
	GetSubZoneText = function() return "" end
	GetGameTime = function() return 6, 30 end
	C_Timer.After = function(seconds, fn) afters[#afters + 1] = { seconds = seconds, fn = fn } end
	wow = wow -- (unused)
	-- luacheck: pop
end
-- (arg 2: another .toc, a file left out while another session has it half done.)
local ns, wow = dofile("Tools/offline/load.lua")(client, arg and arg[2] or "CinematicDev.toc", Install)
local db = ns.db
local logs = {}
local origLog = ns.Log
ns.Log = function(kind, text)
	if kind == "holiday" then logs[#logs + 1] = text end
	return origLog and origLog(kind, text)
end
local function LastTimer()
	for i = #timers, 1, -1 do
		if not timers[i].cancelled then return timers[i] end
	end
end
local function RunTimer()
	local t = LastTimer()
	if t then t.cancelled = true t.fn() end
	return t
end
local function Same(a, b)
	return math.abs(a[1] - b[1]) < 1e-6 and math.abs(a[2] - b[2]) < 1e-6 and math.abs(a[3] - b[3]) < 1e-6
end

-- (A /reload: the data's there already and no update event comes. q75d9.)
if mode == "reload" then
	db.styleGeneral, db.tintStyle = true, true
	now.hour = 7
	loaded = true
	today = { Event(141, "Feast of Winter Veil", 6, 33, 6) }
	db.holidayMoods = true
	local before = #afters
	ns.RefreshHolidays()
	Check("reload: today's events there at once, no event needed", ns.HolidayNow() == "Feast of Winter Veil", ns.HolidayNow())
	Check("reload: no 3 s read waiting", #afters == before, #afters - before)
	print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
	return
end

-- 1: off to start with: the calendar's not opened at login, nothing shown.
-- (The Tint page on, under Style's Enable: its settings count only then.)
Check("off to start with", db.holidayMoods == false)
db.styleGeneral, db.tintStyle = true, true
wow.Fire("PLAYER_ENTERING_WORLD", true, false)
Check("off: the calendar's not opened", opens == 0, opens)
Check("off: no holiday", ns.HolidayNow() == nil)
local plain = { unpack(ns.TintZoneTarget()) }

-- 2: on, before the calendar's data comes: opened once, nothing yet.
today = { Event(141, "Feast of Winter Veil", 6, 33, 6), Event(1840, "Call to Arms: Darkspear Islands", 8, 22, 8),
	Event(5555, "Some New Festival", 4, 20, 4) }
db.holidayMoods = true
ns.RefreshHolidays()
Check("on: the calendar's opened once", opens == 1, opens)
Check("on, no data yet: no holiday", ns.HolidayNow() == nil)
ns.RefreshHolidays()
Check("on again: not opened twice", opens == 1, opens)
local wait3 = afters[#afters]
Check("no data at once: a read 3 s on", wait3 and wait3.seconds == 3, wait3 and wait3.seconds)
-- (Before the data: the last holiday seen, while it's still on. The login's
-- zone card plays before the data comes, q47ac.)
local function At(y, m, d, h) return ((y * 13 + m) * 32 + d) * 1440 + h * 60 end
CinematicDB = CinematicDB or {} -- luacheck: ignore 111
CinematicDB.holidaySeen = { id = 141, name = "Feast of Winter Veil", ends = At(2027, 1, 2, 6) }
ns.RefreshHolidays()
Check("no data yet: the last holiday seen, still on", ns.HolidayNow() == "Feast of Winter Veil", ns.HolidayNow())
CinematicDB.holidaySeen = { id = 141, name = "Feast of Winter Veil", ends = At(2026, 12, 15, 4) }
ns.RefreshHolidays()
Check("no data yet: one that's ended, none", ns.HolidayNow() == nil, ns.HolidayNow())
CinematicDB.holidaySeen = { id = 141, name = "Feast of Winter Veil", ends = At(2027, 1, 2, 6) }
ns.RefreshHolidays()

-- 3: the data comes at 05:00, Winter Veil starts at 06:00: not yet, and the
-- timer's for its start (an hour and half a minute).
loaded = true
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")
Check("05:00: Winter Veil not started (the calendar's answer over the one seen)", ns.HolidayNow() == nil)
Check("...and the one seen dropped", CinematicDB.holidaySeen == nil)
local t = LastTimer()
Check("05:00: the timer's for 06:00", t and t.seconds == 3630, t and t.seconds)
local newLine
for _, line in ipairs(logs) do if line:find("not known: id=5555", 1, true) then newLine = line end end
Check("a new festival on now is logged once", newLine ~= nil, newLine)
local before = #logs
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")
local again = 0
for i = before + 1, #logs do if logs[i]:find("not known", 1, true) then again = again + 1 end end
Check("...not again", again == 0, again)
local callToArms = false
for _, line in ipairs(logs) do if line:find("1840", 1, true) then callToArms = true end end
Check("Call to Arms not logged", not callToArms)

-- 4: the timer at 06:00: Winter Veil on; the zone's color leans to it.
now.hour = 6
RunTimer()
local name, tint, mix = ns.HolidayNow()
Check("06:00: Winter Veil on", name == "Feast of Winter Veil", name)
local seen = CinematicDB.holidaySeen
Check("...kept as the one seen, with its end", seen and seen.id == 141 and seen.ends == At(2027, 1, 2, 6),
	seen and seen.ends)
Check("the zone card's time line names it", ns.LoginTimeTitle and ns.LoginTimeTitle():find("^Feast of Winter Veil · ") ~= nil,
	ns.LoginTimeTitle and ns.LoginTimeTitle())
local mixed = ns.TintZoneTarget()
local want = {}
for i = 1, 3 do want[i] = plain[i] + (tint[i] - plain[i]) * mix end
Check("the zone's color leans to Winter Veil's", Same(mixed, want),
	("%.3f %.3f %.3f"):format(mixed[1], mixed[2], mixed[3]))
-- Out of a city: the zone's own color, no holiday (the user 2026-12-10).
zone = "Elwynn Forest"
local outside = { unpack(ns.TintZoneTarget()) }
Check("out of a city (Elwynn Forest): no holiday color", not Same(outside, want), ("%.3f %.3f %.3f"):format(unpack(outside)))
zone = "Stormwind City"
Check("back in Stormwind City: the holiday color again", Same(ns.TintZoneTarget(), want))
local t2 = LastTimer()
Check("06:00: the next timer's for 08:00 (Call to Arms starts)", t2 and t2.seconds == 2 * 3600 + 30, t2 and t2.seconds)

-- 5: no garbage: the same table every pass.
local first = ns.TintZoneTarget()
collectgarbage("stop")
local kb = collectgarbage("count")
for _ = 1, 10000 do ns.TintZoneTarget() end
local made = collectgarbage("count") - kb
collectgarbage("restart")
Check("10000 passes, the same table, no garbage", ns.TintZoneTarget() == first and made < 1, ("%.2f KB"):format(made))

-- 6: a place with its own color keeps it.
db.zoneTints[zone] = { 0.5, 0.6, 0.7 }
local own = ns.TintZoneTarget()
Check("your own color for the zone wins", Same(own, { 0.5, 0.6, 0.7 }))
db.zoneTints[zone] = nil

-- 7: the Tint page off: its plain look, no holiday color.
local wasOn = ns.StyleOn("tintStyle", db)
db.tintStyle = false
local offLook = ns.TintZoneTarget()
Check("Tint page off: no holiday color", wasOn and Same(offLook, plain), wasOn)
db.tintStyle = true

-- 8: the title: the holiday's name before the time of day.
if ns.ShowTimeOfDayTitle and ZoneTextFrame then
	ns.ShowTimeOfDayTitle(true)
	local text
	for _, frame in ipairs(wow.frames) do
		if frame.text and type(frame.text.GetText) == "function" then
			local words = frame.text:GetText()
			if type(words) == "string" and words:find("Feast of Winter Veil · ", 1, true) then text = words end
		end
	end
	Check("the title names the holiday", text ~= nil, text)
else
	Check("the title names the holiday (no zone frame here)", true, "skipped: no ZoneTextFrame offline")
end

-- 9: the calendar browsed to a far month: kept, not lost.
monthShown.month = 3 monthShown.year = 2027
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")
Check("a far month browsed: Winter Veil kept", ns.HolidayNow() == "Feast of Winter Veil")
monthShown.month = 12 monthShown.year = 2026

-- 10: the Faire alone: the title only, the zone's color as it was.
today = { Event(264, "Darkmoon Faire", 4, 20, 4) }
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")
local fName, fTint = ns.HolidayNow()
Check("the Faire: its title", fName == "Darkmoon Faire", fName)
Check("the Faire: no color", fTint == nil and Same(ns.TintZoneTarget(), plain))

-- 11: off again: nothing, the timer stopped.
db.holidayMoods = false
ns.RefreshHolidays()
Check("off again: no holiday", ns.HolidayNow() == nil)
Check("off again: no timer left", LastTimer() == nil)

-- 12: a test's forced holiday, and back.
ns.HolidayForce(141, "Feast of Winter Veil")
Check("forced: Winter Veil", ns.HolidayNow() == "Feast of Winter Veil")
ns.HolidayForce(nil)
Check("forced off: back to the calendar (off: none)", ns.HolidayNow() == nil)

for _, w in ipairs(wow.warnings) do
	if w:find("Holidays", 1, true) or w:find("CALENDAR", 1, true) then Check("no errors", false, w) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
