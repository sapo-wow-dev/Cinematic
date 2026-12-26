-- Holiday moods by the Tint page's gate (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-holiday-moods-page-gate.md):
--   python -I Tools/offline/run.py Tools/offline/holidaygatematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/holidaygatematrix.lua forever --base <ref>
-- The zone's tint reads Holiday moods through the Tint page's look (Tint.lua's
-- Look: ns.StyleOn("tintStyle"), under Enable Style). The rule: the title and
-- the calendar go by the same gate. Winter Veil on, in Stormwind City, the
-- calendar's data come. Dimensions: Holiday moods ticked or not, Enable Style
-- on/off, the Tint page's switch on/off, and how the state came:
--   how=set     the settings as they are, then RefreshHolidays (login, the tick)
--   how=switch  Holiday moods and the page first the other way round (page on
--               if the cell's is off, else off), RefreshHolidays, then the
--               cell's Enable Style and page switch and ns.RefreshTint (the
--               page switch's own onChange, Style/TintStyle.lua)
-- Each cell:
--   title= the login's time-of-day line: holiday (names Winter Veil) or plain
--   now=   ns.HolidayNow(): the holiday or none
--   reads= the calendar read in the step (GetNumDayEvents/GetDayEvent): yes/no
--   tint=  the zone part's color: lean (toward Winter Veil's) or plain

local client = arg and arg[1] or "forever"
local reads = 0
local function Event(id, title)
	return { eventID = id, title = title, calendarType = "HOLIDAY",
		startTime = { year = 2026, month = 12, monthDay = 15, hour = 6, minute = 0 },
		endTime = { year = 2027, month = 1, monthDay = 2, hour = 6, minute = 0 } }
end
local today = { Event(141, "Feast of Winter Veil") }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_Calendar = {
		OpenCalendar = function() end,
		GetMonthInfo = function() return { year = 2026, month = 12, numDays = 31 } end,
		GetNumDayEvents = function(offset, day)
			reads = reads + 1
			return (offset == 0 and day == 15) and #today or 0
		end,
		GetDayEvent = function(_, _, i) reads = reads + 1 return today[i] end,
	}
	C_DateAndTime = { GetCurrentCalendarTime = function()
		return { year = 2026, month = 12, monthDay = 15, hour = 7, minute = 0 }
	end }
	GetRealZoneText = function() return "Stormwind City" end
	C_Map = C_Map or {}
	C_Map.GetAreaInfo = function(id) return id == 1519 and "Stormwind City" or nil end
	GetSubZoneText = function() return "" end
	GetGameTime = function() return 6, 30 end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db

-- (The calendar's data come once, as in the game: Holidays.lua's heard.)
db.styleGeneral, db.tintStyle, db.holidayMoods = true, true, true
ns.RefreshHolidays()
wow.Fire("CALENDAR_UPDATE_EVENT_LIST")

local function Copy(t) return { t[1], t[2], t[3] } end
local function Same(a, b)
	return math.abs(a[1] - b[1]) < 1e-6 and math.abs(a[2] - b[2]) < 1e-6 and math.abs(a[3] - b[3]) < 1e-6
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "holiday-gate-retail" or "holiday-gate",
	fixed = { client = client },
	dims = {
		{ "moods", { "on", "off" } },
		{ "styleGeneral", { "on", "off" } },
		{ "page", { "on", "off" } },
		{ "how", { "set", "switch" } },
	},
	cell = function(c)
		-- (A clean start: off, nothing shown.)
		db.styleGeneral, db.tintStyle, db.holidayMoods = true, true, false
		ns.RefreshHolidays()
		ns.RefreshTint()
		db.holidayMoods = c.moods == "on"
		if c.how == "switch" then
			db.styleGeneral, db.tintStyle = true, c.page ~= "on"
			ns.RefreshHolidays()
			ns.RefreshTint()
			reads = 0
			db.styleGeneral, db.tintStyle = c.styleGeneral == "on", c.page == "on"
			ns.RefreshTint()
		else
			db.styleGeneral, db.tintStyle = c.styleGeneral == "on", c.page == "on"
			reads = 0
			ns.RefreshHolidays()
		end
		local got = reads
		local title = ns.LoginTimeTitle() or ""
		local now = ns.HolidayNow()
		local target = Copy(ns.TintZoneTarget())
		local was = db.holidayMoods
		db.holidayMoods = false
		local plain = Copy(ns.TintZoneTarget())
		db.holidayMoods = was
		return ("title=%s now=%s reads=%s tint=%s"):format(
			title:find("Feast of Winter Veil", 1, true) and "holiday" or "plain",
			now and now:gsub(" ", "_") or "none", got > 0 and "yes" or "no",
			Same(target, plain) and "plain" or "lean")
	end,
	-- What's right: the title and the calendar go as the tint does: on only
	-- with Holiday moods ticked under an on Tint page (and Enable Style).
	pins = {
		{ "", "title=plain now=none reads=no tint=plain" },
		-- (Enable Style on or off since 2026-12-25, OK'd by the user: Tools/audits/2026-12-25-style-only-the-games-frames.md.)
		{ "moods=on page=on", "title=holiday now=Feast_of_Winter_Veil reads=yes tint=lean" },
	},
})
