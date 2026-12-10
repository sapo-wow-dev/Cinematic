-- Holiday moods (the Tint page's Zones tab, holidayMoods; off to start with):
-- during a holiday the zone part of the tint leans toward its color, and the
-- time-of-day title at login reads "Feast of Winter Veil · Dawn".
--
-- The game's calendar (probe holidayprobe, run qe0bb on Forever 2026-12-10):
-- - empty until C_Calendar.OpenCalendar(); CALENDAR_UPDATE_EVENT_LIST came
--   0.35 s after it, with today's holidays;
-- - month 0 is the calendar's month, not always today's (the player may have
--   browsed it): today's offset comes from C_Calendar.GetMonthInfo(0);
-- - holidays start and end at set hours of the calendar's own clock (Winter
--   Veil 06:00, the Darkmoon Faire 04:00), which isn't the computer's: one
--   timer for the next start or end today, or the next day's start;
-- - one day's scan: 0.007 ms. Read at login, at those times, and when the
--   calendar's data changes: never on a clock of its own.
-- Matched by eventID (every language); the title is the game's own, in yours.
-- Only ids seen in a probe are here; any other holiday running is logged once
-- (category "holiday"), to be added as it's seen.
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Atmosphere/Holidays.lua")
ns.Module("atmosphere", function() -- (the rest of this file: only with Atmosphere loaded, Modules.lua)

-- id -> { tint = { r, g, b } (the color the zone's leans to), mix (how far,
-- 0-1) } or { } (the title only), or false (neither, and not logged).
local HOLIDAYS = {
	[141] = { tint = { 0.88, 0.93, 1 }, mix = 0.6 }, -- Feast of Winter Veil: frosty, a cool clear white
	[263] = {}, [264] = {}, -- Darkmoon Faire (its two homes): the title only
	[301] = {},             -- Stranglethorn Fishing Extravaganza (two hours): the title only
	[1840] = false, [1841] = false, [1842] = false, -- Call to Arms (battleground weeks)
}
ns.HOLIDAYS = HOLIDAYS -- (for the offline check and the kit test)

local current -- the holiday shown: { id, name, tint, mix } or nil
local forced -- a test's: { id, name } or nil
local timer
local logged = {}
local opened -- OpenCalendar asked for this session
local heard -- the calendar's data came this session (CALENDAR_UPDATE_EVENT_LIST)
local pageWas -- the Tint page's gate as RefreshHolidays last read it (nil: not yet, before login)

-- Holiday moods count while the Tint page's look does: the zone's tint reads
-- them through it (Tint.lua's Look: ns.StyleOn("tintStyle"), under Enable
-- Style), so the title and the calendar go by the same gate. With the page
-- off the tint stopped but the title still named the holiday and the
-- calendar was still read (fix card Tools/audits/2026-12-10-holiday-moods-page-gate.md).
local function MoodsOn(db)
	return db and db.holidayMoods and ns.StyleOn("tintStyle", db) and true or false
end
function ns.HolidayMoodsOn()
	return MoodsOn(ns.db)
end

-- A calendar time as minutes, for ordering (not a real count of days).
local function Minutes(t)
	return (((t.year or 0) * 13 + (t.month or 0)) * 32 + (t.monthDay or 0)) * 1440 + (t.hour or 0) * 60 + (t.minute or 0)
end

local function SameDay(a, b)
	return a.year == b.year and a.month == b.month and a.monthDay == b.monthDay
end

-- (Every scan builds the holiday's table again: the same holiday is no change,
-- or each calendar event, timer and refresh wrote a log line and refreshed the
-- tint and the title. Fix card Tools/audits/2026-12-10-holiday-moods-same-holiday.md.
-- tint is the HOLIDAYS entry's own table, never changed in place.)
local function Same(a, b)
	if a == b then return true end
	return a ~= nil and b ~= nil and a.id == b.id and a.name == b.name and a.tint == b.tint and a.mix == b.mix
end

local function Changed(before)
	if Same(before, current) then return end
	ns.Log("holiday", ("holiday mood: %s"):format(current and (current.name .. " (" .. current.id .. ")") or "none"))
	if ns.RefreshTint then ns.RefreshTint() end
	if ns.RefreshTimeTitle then ns.RefreshTimeTitle() end -- (Visions/TimeOfDay.lua)
	if ns.TintPageHolidayChanged then ns.TintPageHolidayChanged() end -- (its line: Style/TintStyle.lua)
end

local Scan

local function Schedule(seconds)
	if timer then timer:Cancel() end
	timer = C_Timer.NewTimer(math.max(30, seconds), function()
		timer = nil
		Scan()
	end)
end

-- The holiday on now (the first with a tint; else the first with a title),
-- and the next start or end today.
Scan = function()
	local before = current
	if forced then
		local entry = HOLIDAYS[forced.id] or {}
		current = { id = forced.id, name = forced.name, tint = entry.tint, mix = entry.mix }
		return Changed(before)
	end
	local db = ns.db
	if not MoodsOn(db) then
		current = nil
		return Changed(before)
	end
	local now = C_DateAndTime.GetCurrentCalendarTime()
	local month = C_Calendar.GetMonthInfo(0)
	if not (now and month and month.year) then return end
	local offset = (now.year - month.year) * 12 + (now.month - month.month)
	-- (The calendar window open on a month far off: today's may not be loaded.
	-- Keep what we have; its update as it closes or turns back brings it.)
	if offset < -1 or offset > 1 then return end
	local nowMin = Minutes(now)
	-- (Before the calendar's data comes, the last holiday seen, while it's
	-- still on by its end: the login's zone card plays before the data comes,
	-- q47ac. Kept account-wide in CinematicDB, not a setting.)
	if not heard then
		local seen = CinematicDB and CinematicDB.holidaySeen
		local entry = type(seen) == "table" and HOLIDAYS[seen.id]
		if entry and (seen.ends or 0) > nowMin then
			current = { id = seen.id, name = seen.name, tint = entry.tint, mix = entry.mix, ends = seen.ends }
		else
			current = nil
		end
		return Changed(before)
	end
	local dayMin = (now.hour or 0) * 60 + (now.minute or 0)
	local nextIn = 1440 - dayMin -- (the next day's start: a new day's holidays)
	local tinted, titled
	for i = 1, C_Calendar.GetNumDayEvents(offset, now.monthDay) or 0 do
		local e = C_Calendar.GetDayEvent(offset, now.monthDay, i)
		if e and e.calendarType == "HOLIDAY" and e.startTime and e.endTime then
			local entry = HOLIDAYS[e.eventID]
			for _, edge in ipairs({ e.startTime, e.endTime }) do
				local at = Minutes(edge)
				if at > nowMin and SameDay(edge, now) then
					nextIn = math.min(nextIn, (edge.hour or 0) * 60 + (edge.minute or 0) - dayMin)
				end
			end
			if Minutes(e.startTime) <= nowMin and nowMin < Minutes(e.endTime) then
				if entry == nil then
					if not logged[e.eventID] then
						logged[e.eventID] = true
						ns.Log("holiday", ("holiday not known: id=%s title=%s"):format(tostring(e.eventID), tostring(e.title)))
					end
				elseif entry then
					local found = { id = e.eventID, name = e.title, tint = entry.tint, mix = entry.mix,
						ends = Minutes(e.endTime) }
					if entry.tint then tinted = tinted or found else titled = titled or found end
				end
			end
		end
	end
	current = tinted or titled
	if CinematicDB then
		local seen = CinematicDB.holidaySeen
		if not current then
			CinematicDB.holidaySeen = nil
		elseif not (type(seen) == "table" and seen.id == current.id and seen.ends == current.ends) then
			CinematicDB.holidaySeen = { id = current.id, name = current.name, ends = current.ends }
		end
	end
	Schedule(nextIn * 60 + 30) -- (half a minute past: the calendar's clock has no seconds)
	Changed(before)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_ENTERING_WORLD" then
		events:UnregisterEvent("PLAYER_ENTERING_WORLD")
		ns.RefreshHolidays()
	else
		if not heard then ns.Log("holiday", "calendar: update event came") end
		heard = true
		Scan()
	end
end)
events:RegisterEvent("PLAYER_ENTERING_WORLD")

-- At login, and as the switch changes: on, the calendar's opened once (its
-- data comes with CALENDAR_UPDATE_EVENT_LIST); off, nothing's read.
function ns.RefreshHolidays()
	local db = ns.db
	pageWas = db and ns.StyleOn("tintStyle", db) and true or false
	if MoodsOn(db) and C_Calendar and C_Calendar.OpenCalendar then
		events:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST")
		if not opened then
			opened = true
			C_Calendar.OpenCalendar()
			-- (The data may be here already with no event to say so: after a
			-- /reload the line stayed "No holiday today." with the Faire on,
			-- q75d9. Not proven which; the log says how it came. Today's events
			-- read now count as come; else read anyway 3 s on.)
			local now = C_DateAndTime.GetCurrentCalendarTime()
			local month = C_Calendar.GetMonthInfo(0)
			local offset = now and month and month.year and (now.year - month.year) * 12 + (now.month - month.month)
			if offset and (C_Calendar.GetNumDayEvents(offset, now.monthDay) or 0) > 0 then
				heard = true
				ns.Log("holiday", "calendar: today's events there at once")
			else
				C_Timer.After(3, function()
					if not heard then
						heard = true
						ns.Log("holiday", "calendar: no update event in 3 s, read anyway")
						Scan()
					end
				end)
			end
		end
		Scan()
	else
		events:UnregisterEvent("CALENDAR_UPDATE_EVENT_LIST")
		if timer then timer:Cancel() timer = nil end
		if not forced then
			local before = current
			current = nil
			Changed(before)
		end
	end
end

-- The Tint page's gate changed: heard through ns.RefreshTint (the page
-- switch's onChange, Style/TintStyle.lua; a profile switch, Profiles.lua; a
-- page's Reset, Options.lua). On, the calendar's read again; off, the
-- holiday goes. (Per RefreshTint: one ns.StyleOn, a few table reads, no garbage.)
function ns.HolidayPageCheck()
	if pageWas == nil then return end -- (before login: PLAYER_ENTERING_WORLD's RefreshHolidays reads it)
	local db = ns.db
	if (db and ns.StyleOn("tintStyle", db) and true or false) ~= pageWas then ns.RefreshHolidays() end
end

-- The holiday on now: its name (the game's, in your language), its color
-- and how far the zone's leans to it (nil for a title only). nil: none.
function ns.HolidayNow()
	if current then return current.name, current.tint, current.mix, current.id end
end

-- A test's: show a holiday as if the calendar said so (id, name), or nil to
-- go back to the calendar.
function ns.HolidayForce(id, name)
	forced = id and { id = id, name = name or tostring(id) } or nil
	if forced then Scan() else
		local before = current
		current = nil
		Changed(before)
		ns.RefreshHolidays()
	end
end

end)
