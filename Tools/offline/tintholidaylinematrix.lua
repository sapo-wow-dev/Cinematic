-- The Tint page's Holidays line (Style/TintStyle.lua: its RefreshHolidays) by Holiday
-- moods, the Tint page's gate and the calendar (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-tint-holiday-line.md):
--   python -I Tools/offline/run.py Tools/offline/tintholidaylinematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tintholidaylinematrix.lua forever --base <ref>
-- Holiday moods count only while the Tint page's look does (ns.HolidayMoodsOn: Enable
-- Style and the page's switch, Atmosphere/Holidays.lua). Each cell: the line under
-- the Holiday moods tick, with Winter Veil on in the calendar or no holiday.
-- What's right: "On now: <it>" or "No holiday today." only while moods count; else
-- "Off." (checkup 2026-12-09: with the page off it said "No holiday today.").
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local today = {}
local function Event(id, title)
	return { eventID = id, title = title, calendarType = "HOLIDAY",
		startTime = { year = 2026, month = 12, monthDay = 15, hour = 6, minute = 0 },
		endTime = { year = 2027, month = 1, monthDay = 2, hour = 6, minute = 0 } }
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Calendar = {
		OpenCalendar = function() end,
		GetMonthInfo = function() return { year = 2026, month = 12, numDays = 31 } end,
		GetNumDayEvents = function(offset, day) return (offset == 0 and day == 15) and #today or 0 end,
		GetDayEvent = function(_, _, i) return today[i] end,
	}
	C_DateAndTime = { GetCurrentCalendarTime = function()
		return { year = 2026, month = 12, monthDay = 15, hour = 7, minute = 0 }
	end }
	GetRealZoneText = function() return "Stormwind City" end
	GetSubZoneText = function() return "" end
	GetGameTime = function() return 6, 30 end
end)
local db = ns.db
db.styleGeneral, db.tintStyle, db.holidayMoods = true, true, true
ns.RefreshHolidays()
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")
-- (The Holidays line is on the Zones tab's page since 2026-12-18: Tint Zones.)
local canvas = ns.settingsCanvases["Tint Zones"]
ns.MakeLazyPages("test", { { canvas = canvas } })
canvas:Show()
ns.TintPageHolidayChanged() -- (the page's refresh: the line's first text)
local function IsLine(text)
	return type(text) == "string" and (text == "Off." or text:find("^On now") or text:find("^No holiday")) and true
end
local line
local function Walk(f, depth)
	if line or depth > 12 then return end
	for _, region in ipairs({ f:GetRegions() }) do
		if region.GetText and IsLine(region:GetText()) then line = region return end
	end
	for _, kid in ipairs({ f:GetChildren() }) do Walk(kid, depth + 1) end
end
Walk(canvas, 0)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tint-holiday-line",
	fixed = { client = client },
	dims = {
		{ "moods", { "on", "off" } },
		{ "styleGeneral", { "on", "off" } },
		{ "page", { "on", "off" } },
		{ "holiday", { "veil", "none" } },
	},
	cell = function(c)
		if not line then return "no line found" end
		today = c.holiday == "veil" and { Event(141, "Feast of Winter Veil") } or {}
		db.holidayMoods = c.moods == "on"
		db.styleGeneral, db.tintStyle = c.styleGeneral == "on", c.page == "on"
		ns.RefreshHolidays()
		wow.Fire("CALENDAR_UPDATE_EVENT_LIST")
		if ns.TintPageHolidayChanged then ns.TintPageHolidayChanged() end
		return line:GetText()
	end,
	pins = {
		{ "", "Off." },
		{ "moods=on styleGeneral=on page=on holiday=veil", "On now: Feast of Winter Veil" },
		{ "moods=on styleGeneral=on page=on holiday=none", "No holiday today." },
	},
})
-- luacheck: pop
