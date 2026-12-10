-- /cine debug holidayprobe: what the game's calendar tells an addon about
-- holidays (for Holiday moods: a tint and a time-of-day title for Hallow's
-- End, Winter Veil, Brewfest...). Hands off, no setup. Steps:
--   1 before   today's events with the calendar not opened by us: does the
--              game already have them (after a login or /reload)?
--   2 open     C_Calendar.OpenCalendar(), wait for CALENDAR_UPDATE_EVENT_LIST
--              (10 s at most), today's events again (PASS: the event came)
--   3 months   which month offset 0 is (GetMonthInfo) against today, and every
--              HOLIDAY in offsets -1..12 by eventID (title, start, end,
--              sequenceType, icon): which holidays this client runs, their
--              ids, and how far ahead the data reaches
--   4 cost     how long a whole day's scan takes (ms), and a month's
-- Into CinematicDB.holidayProbeTestLog. Dev copy only.
local _, ns = ...

local function TimeText(t)
	if type(t) ~= "table" then return tostring(t) end
	return ("%04d-%02d-%02d %02d:%02d"):format(t.year or 0, t.month or 0, t.monthDay or 0, t.hour or 0, t.minute or 0)
end

local function Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) or false
end

-- Every event of one day, one line each.
local function LogDay(r, label, offset, day)
	local okN, n = r:Probe(("%s GetNumDayEvents(%d,%d)"):format(label, offset, day), C_Calendar.GetNumDayEvents, offset, day)
	if not okN or type(n) ~= "number" then return 0, 0 end
	local holidays = 0
	for i = 1, n do
		local ok, e = pcall(C_Calendar.GetDayEvent, offset, day, i)
		if ok and type(e) == "table" then
			if e.calendarType == "HOLIDAY" then holidays = holidays + 1 end
			r:Log(("%s event %d: id=%s type=%s seq=%s eventType=%s title=%s secretTitle=%s icon=%s start=%s end=%s"):format(
				label, i, tostring(e.eventID), tostring(e.calendarType), tostring(e.sequenceType),
				tostring(e.eventType), tostring(e.title), tostring(Secret(e.title)), tostring(e.iconTexture),
				TimeText(e.startTime), TimeText(e.endTime)))
		else
			r:Log(("%s event %d: ok=%s value=%s"):format(label, i, tostring(ok), tostring(e)))
		end
	end
	return n, holidays
end

-- The offset of today's month from the calendar's month 0.
local function TodayOffset(r)
	local now = C_DateAndTime.GetCurrentCalendarTime()
	local m = C_Calendar.GetMonthInfo(0)
	if r then
		r:Log(("today %s, calendar month 0 = %s/%s (days %s, first weekday %s)"):format(TimeText(now),
			tostring(m and m.month), tostring(m and m.year), tostring(m and m.numDays), tostring(m and m.firstWeekday)))
	end
	if not (now and m and m.month and m.year) then return 0, now end
	return (now.year - m.year) * 12 + (now.month - m.month), now
end

ns.TestKit.Define({
	name = "holidayprobe",
	key = "holidayProbeTest",
	title = "Holiday probe",
	about = "what the calendar tells an addon about holidays: today, ids, months ahead, cost; nothing to do",
	context = function()
		return ("Blizzard_Calendar loaded=%s"):format(tostring(C_AddOns and C_AddOns.IsAddOnLoaded
			and C_AddOns.IsAddOnLoaded("Blizzard_Calendar")))
	end,
	steps = {
		{ key = "before", title = "today's events before we open the calendar", run = function(r)
			r:Probe("C_Calendar", function() return type(C_Calendar) end)
			local offset, now = TodayOffset(r)
			local n, holidays = LogDay(r, "before", offset, now and now.monthDay or 1)
			r:Log(("before: %d events, %d holidays (offset %d)"):format(n, holidays, offset))
		end },
		{ key = "open", title = "OpenCalendar, then today's events", run = function(r)
			local got
			local f = CreateFrame("Frame")
			f:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST")
			f:SetScript("OnEvent", function() got = got or GetTime() end)
			local t0 = GetTime()
			r:Probe("OpenCalendar()", C_Calendar.OpenCalendar)
			local how = r:WaitFor("Hands off: waiting for the calendar's data", { handsOff = true, check = function()
				return (got and "event") or (GetTime() - t0 > 10 and "timeout") or nil
			end })
			f:UnregisterAllEvents()
			r:Log(("CALENDAR_UPDATE_EVENT_LIST: %s after %.2f s"):format(tostring(how), (got or GetTime()) - t0))
			r:Verdict(how == "event", "OpenCalendar brings CALENDAR_UPDATE_EVENT_LIST")
			local offset, now = TodayOffset(r)
			local n, holidays = LogDay(r, "after", offset, now and now.monthDay or 1)
			r:Log(("after: %d events, %d holidays (offset %d)"):format(n, holidays, offset))
		end },
		{ key = "months", title = "every holiday, a month back to a year ahead", run = function(r)
			local base = TodayOffset(r)
			local seen = {}
			for o = base - 1, base + 12 do
				local m = C_Calendar.GetMonthInfo(o)
				local days = m and m.numDays or 31
				local events, found = 0, 0
				for d = 1, days do
					local n = C_Calendar.GetNumDayEvents(o, d) or 0
					events = events + n
					for i = 1, n do
						local e = C_Calendar.GetDayEvent(o, d, i)
						if e and e.calendarType == "HOLIDAY" then
							found = found + 1
							local k = tostring(e.eventID) .. "@" .. TimeText(e.startTime)
							if not seen[k] then
								seen[k] = true
								local info = C_Calendar.GetHolidayInfo(o, d, i)
								r:Log(("holiday id=%s title=%s start=%s end=%s seq=%s icon=%s info.name=%s info.texture=%s"):format(
									tostring(e.eventID), tostring(e.title), TimeText(e.startTime), TimeText(e.endTime),
									tostring(e.sequenceType), tostring(e.iconTexture), tostring(info and info.name),
									tostring(info and info.texture)))
							end
						end
					end
				end
				r:Log(("month offset %d (%s/%s): %d events, %d holiday days"):format(o, tostring(m and m.month),
					tostring(m and m.year), events, found))
			end
		end },
		{ key = "cost", title = "how long a scan takes", run = function(r)
			local base, now = TodayOffset()
			local day = now and now.monthDay or 1
			local t = debugprofilestop()
			for _ = 1, 100 do
				local n = C_Calendar.GetNumDayEvents(base, day) or 0
				for i = 1, n do C_Calendar.GetDayEvent(base, day, i) end
			end
			local dayMs = (debugprofilestop() - t) / 100
			t = debugprofilestop()
			for d = 1, 31 do
				local n = C_Calendar.GetNumDayEvents(base, d) or 0
				for i = 1, n do C_Calendar.GetDayEvent(base, d, i) end
			end
			r:Log(("cost: one day %.4f ms, one month %.3f ms"):format(dayMs, debugprofilestop() - t))
			r:Pass("cost measured")
		end },
	},
})
