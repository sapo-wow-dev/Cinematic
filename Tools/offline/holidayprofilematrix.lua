-- Holiday moods across a profile switch, import or reset (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-holiday-moods-profile-switch.md):
--   python -I Tools/offline/run.py Tools/offline/holidayprofilematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/holidayprofilematrix.lua forever --base <ref>
-- A profile's settings land in ns.db and Profiles.lua's SettingsChanged runs
-- (ns.SettingsChanged: SetProfile, an import, a reset all end there). Winter
-- Veil on, the calendar's data come. Dimensions: Holiday moods and the Tint
-- page's switch before (the profile left) and after (the one loaded).
-- Each cell:
--   now=   ns.HolidayNow() after: the holiday or none
--   title= the login's time-of-day line: holiday (names Winter Veil) or plain

local client = arg and arg[1] or "forever"
local today = { { eventID = 141, title = "Feast of Winter Veil", calendarType = "HOLIDAY",
	startTime = { year = 2026, month = 12, monthDay = 15, hour = 6, minute = 0 },
	endTime = { year = 2027, month = 1, monthDay = 2, hour = 6, minute = 0 } } }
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
ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)

-- (The calendar's data come once, as in the game: Holidays.lua's heard.)
db.styleGeneral, db.tintStyle, db.holidayMoods = true, true, true
ns.RefreshHolidays()
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "holiday-profile-retail" or "holiday-profile",
	fixed = { client = client },
	dims = {
		{ "moodsBefore", { "on", "off" } },
		{ "pageBefore", { "on", "off" } },
		{ "moodsAfter", { "on", "off" } },
		{ "pageAfter", { "on", "off" } },
	},
	cell = function(c)
		-- (The profile left: its settings, as they were heard.)
		db.styleGeneral, db.tintStyle, db.holidayMoods = true, c.pageBefore == "on", c.moodsBefore == "on"
		ns.RefreshHolidays()
		ns.RefreshTint()
		-- (The profile loaded: its settings in, then the refresh.)
		db.tintStyle, db.holidayMoods = c.pageAfter == "on", c.moodsAfter == "on"
		ns.SettingsChanged()
		local now = ns.HolidayNow()
		local title = ns.LoginTimeTitle() or ""
		return ("now=%s title=%s"):format(now and now:gsub(" ", "_") or "none",
			title:find("Feast of Winter Veil", 1, true) and "holiday" or "plain")
	end,
	-- What's right: the loaded profile's Holiday moods, by its Tint page.
	pins = {
		{ "", "now=none title=plain" },
		{ "moodsAfter=on pageAfter=on", "now=Feast_of_Winter_Veil title=holiday" },
	},
})
