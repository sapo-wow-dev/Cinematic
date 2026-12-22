-- /cine debug leatrixflight (Dev/LeatrixPlusSupportTest.lua) rehearsed through
-- the real test kit with pretend time, a stand-in of Leatrix Plus's flight bar
-- and one pretend flight:
--   python -I Tools/offline/run.py Tools/offline/leatrixflightkit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunClient(client)
	print("== " .. client)
	rawset(_G, "LeaPlusDB", { ShowFlightTimes = "On" })
	local F = dofile("Tools/style-lab/frames.lua")
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
		F.Install(w)
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "Leatrix_Plus" end)
	end)
	local now = 100
	local timers, tickers = {}, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local fire = {}
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local line = ns.FlightLineFrame
			local update = line and line:IsShown() and line:GetScript("OnUpdate")
			if update then update(line, 0.1) end
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then
					t.next = now + t.every
					t.fn(t)
				end
			end
			for i = #fire, 1, -1 do
				if fire[i].at <= now then table.remove(fire, i).fn() end
			end
		end
	end
	Screenshot = function() end
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	local cine = true
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	local Slash = ns.HandleSlash
	ns.HandleSlash = function(text)
		local was = cine
		Slash(text)
		if was and not cine then Advance(1.6) end
	end

	local onTaxi = false
	UnitOnTaxi = function() return onTaxi end
	local bar = CreateFrame("Frame", nil, UIParent)
	bar.track, bar.dest, bar.edges, bar.spark = CreateFrame("Frame", nil, bar), {}, {}, {}
	local art = bar:CreateTexture()
	bar.GetRegions = function() return art end
	local mouse = true
	local flownAt
	bar.time = { GetText = function()
		local left = math.ceil(78 - (flownAt and now - flownAt or 0))
		return ("%d:%02d"):format(math.floor(left / 60), left % 60)
	end }
	bar.IsMouseEnabled = function() return mouse end
	bar.EnableMouse = function(_, on) mouse = on and true or false end
	bar.dest = { GetText = function() return "Sentinel Hill" end }
	ns.db.flightTimes = { ["A > B"] = 50 }
	local FLY = 78
	ns.lastCinematic = true
	ns.OpenOptions("Card General")
	-- (The stand-in never shows a settings page: the box is told it shows, so the
	-- rest of the menu step is rehearsed.)
	do local f = EnumerateFrames() while f do if tostring(rawget(f, "settingKey") or ""):find("^cardDepartureLeatrix") then f.IsVisible = function() return true end local at = f:GetParent() while at and at ~= UIParent do at.IsVisible = function() return true end at = at:GetParent() end f.Click = function(self) self:SetChecked(not ns.db[rawget(self, "settingKey")]) self:GetScript("OnClick")(self) end end f = EnumerateFrames(f) end end
	ns.HandleSlash("debug leatrixflight")
	Advance(8)
	-- (What Cinematic's tick and the takeoff hook do in game.)
	onTaxi = true
	ns.flight.route, ns.flight.start = "Stormwind > Sentinel Hill", now
	flownAt = now
	ns.OnTakeoff()
	ns.RefreshLeatrixBar() -- (PLAYER_CONTROL_LOST, CardMoments.lua)
	fire[#fire + 1] = { at = now + FLY, fn = function()
		onTaxi = false
		ns.db.flightTimes["Stormwind > Sentinel Hill"] = FLY + 0.5
	end }
	Advance(FLY + 15)
	local log = CinematicDB.leatrixFlightTestLog
	for _, line in ipairs(log or {}) do
		if line:find("verdict") or line:find("DONE") then print("  " .. line) end
	end
	local done = Has(log, "DONE: ")
	-- (The stand-in has no layout: only the page-overlap checks can't pass.)
	local other = 0
	for _, line in ipairs(log or {}) do
		if line:find("verdict FAIL", 1, true) and not line:find("has no place yet", 1, true) then other = other + 1 end
	end
	Check("finished, no FAIL but the overlap checks", done and other == 0, done)
	Check("your saved times are back", ns.db.flightTimes["A > B"] == 50)
end

RunClient("forever")
print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
