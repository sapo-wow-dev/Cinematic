-- Holiday moods: when a calendar scan counts as a change (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-holiday-moods-same-holiday.md):
--   python -I Tools/offline/run.py Tools/offline/holidaychangedmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/holidaychangedmatrix.lua forever --base <ref>
-- Holidays.lua's Changed logs "holiday mood: ..." and refreshes the tint and
-- the title. Every scan (CALENDAR_UPDATE_EVENT_LIST, its timer, a refresh)
-- builds the holiday's table again. Dimensions: the holiday on before and
-- after (none, Winter Veil, the Darkmoon Faire), and what scanned again (the
-- calendar's event, ns.RefreshHolidays). Each cell:
--   log=   "holiday mood:" lines written by that scan
--   title= ns.RefreshTimeTitle calls by that scan (the tint's refresh goes with it)
--   now=   ns.HolidayNow() after

local client = arg and arg[1] or "forever"
local EVENTS = {
	none = {},
	veil = { { eventID = 141, title = "Feast of Winter Veil", calendarType = "HOLIDAY",
		startTime = { year = 2026, month = 12, monthDay = 15, hour = 6, minute = 0 },
		endTime = { year = 2027, month = 1, monthDay = 2, hour = 6, minute = 0 } } },
	faire = { { eventID = 264, title = "Darkmoon Faire", calendarType = "HOLIDAY",
		startTime = { year = 2026, month = 12, monthDay = 15, hour = 4, minute = 0 },
		endTime = { year = 2026, month = 12, monthDay = 20, hour = 4, minute = 0 } } },
}
local today = EVENTS.none
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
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
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local logs, titles = 0, 0
local origLog = ns.Log
ns.Log = function(kind, text, ...)
	if kind == "holiday" and type(text) == "string" and text:find("^holiday mood:") then logs = logs + 1 end
	return origLog and origLog(kind, text, ...)
end
local origTitle = ns.RefreshTimeTitle
ns.RefreshTimeTitle = function(...)
	titles = titles + 1
	if origTitle then return origTitle(...) end
end

-- (On, the calendar's data come once, as in the game: Holidays.lua's heard.)
db.styleGeneral, db.tintStyle, db.holidayMoods = true, true, true
ns.RefreshHolidays()
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "holiday-changed-retail" or "holiday-changed",
	fixed = { client = client },
	dims = {
		{ "before", { "none", "veil", "faire" } },
		{ "after", { "none", "veil", "faire" } },
		{ "via", { "event", "refresh" } },
	},
	cell = function(c)
		today = EVENTS[c.before]
		wow.Fire("CALENDAR_UPDATE_EVENT_LIST")
		logs, titles = 0, 0
		today = EVENTS[c.after]
		if c.via == "event" then wow.Fire("CALENDAR_UPDATE_EVENT_LIST") else ns.RefreshHolidays() end
		local now = ns.HolidayNow()
		return ("log=%d title=%d now=%s"):format(logs, titles, now and now:gsub(" ", "_") or "none")
	end,
	-- What's right: one line and one refresh when the holiday changed, none
	-- when it's the same one.
	pins = {
		{ "after=none", "log=1 title=1 now=none" },
		{ "after=veil", "log=1 title=1 now=Feast_of_Winter_Veil" },
		{ "after=faire", "log=1 title=1 now=Darkmoon_Faire" },
		{ "before=none after=none", "log=0 title=0 now=none" },
		{ "before=veil after=veil", "log=0 title=0 now=Feast_of_Winter_Veil" },
		{ "before=faire after=faire", "log=0 title=0 now=Darkmoon_Faire" },
	},
})
