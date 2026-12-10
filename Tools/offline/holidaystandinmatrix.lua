-- Holiday moods on the plain offline stand-in (wow.lua), as the settings sweep
-- (Tools/offline/sweep.lua) reads it: the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-holiday-moods-offline-calendar.md.
--   python -I Tools/offline/run.py Tools/offline/holidaystandinmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/holidaystandinmatrix.lua forever --base <ref>
-- No calendar of the test's own: the stand-in's. The sweep's "holidayMoods |
-- Tint | Holiday moods: Lua error setting true: Holidays.lua: attempt to
-- compare number with table" came from its catch-all stub answering
-- C_Calendar.GetNumDayEvents. Dimensions: Holiday moods ticked or not, how
-- it's read (ns.RefreshHolidays: the tick; the calendar's update event).
-- Each cell: ok and ns.HolidayNow (none: the stand-in's calendar has no
-- events), or the error.

local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "holiday-standin-retail" or "holiday-standin",
	fixed = { client = client },
	dims = {
		{ "moods", { "on", "off" } },
		{ "via", { "refresh", "event" } },
	},
	cell = function(c)
		db.styleGeneral, db.tintStyle, db.holidayMoods = true, true, c.moods == "on"
		local ok, err = pcall(function()
			ns.RefreshHolidays()
			if c.via == "event" then wow.Fire("CALENDAR_UPDATE_EVENT_LIST") end
		end)
		if not ok then return "error: " .. tostring(err):gsub(":%d+:", ":#:") end
		local now = ns.HolidayNow()
		return "ok now=" .. (now and tostring(now) or "none")
	end,
	-- What's right: no error, no holiday (the stand-in's calendar is empty).
	pins = {
		{ "", "ok now=none" },
	},
})
