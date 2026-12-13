-- /cine debug hrtest powerbars (Dev/ThresholdTest.lua) on the stand-in of powerbardipmatrix.lua: it runs to its end
-- asking for one fight, every verdict a pass and your settings back; with our own fade drawn on the bars alone (the
-- dip, as before 51ac8120) it fails.
--   python -I Tools/offline/run.py Tools/offline/powerbarskit.lua < /dev/null       (SHOW=1: the log)
-- luacheck: push ignore 111 112 113 121 122 212
-- The matrix's login and frames, without its run.
local path = "Tools/offline/powerbardipmatrix.lua"
local file = assert(io.open(path, "r"))
local text = file:read("*a"):gsub("\r\n", "\n")
file:close()
local cut = assert(text:find("local function Run%(seconds%)"), "powerbardipmatrix.lua's Run moved")
local world = assert(loadstring(text:sub(1, cut - 1) .. [[
return { ns = ns, wow = wow, Frame = Frame, bar = bar, display = display, entry = entry, Fight = function(on)
	fighting = on
	wow.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end, Now = function() return now end, Open = Open }
]], "=" .. path))()
local ns, bar, entry = world.ns, world.bar, world.entry
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail ~= nil) and (" (" .. tostring(detail) .. ")") or ""))
end
local timers = {}
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = world.Now() + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, at = world.Now() + every, fn = fn }
	t.Cancel = function() t.cancelled = true end
	timers[#timers + 1] = t
	return t
end
Screenshot = function() end
GetCVar = (function(was) return function(name, ...) if name == "nameplateShowSelf" then return "1" end return was(name, ...) end end)(GetCVar)
ns.PadTestBoxHide = function() end
ns.noRealLayout = true
world.display.IsVisible = function() return true end
bar.GetDebugName = function() return "PersonalResourceDisplayFrame.PowerBar" end
ns.SetKeepUp(function(k, v) ns.db[k] = v end, "prPowerPrd", 1, 0.5, 0.5)

-- broken: our own fade on the bars alone while it's part way, as it was.
local function Session(broken)
	local asks, calls = {}, {}
	ns.PadTestBox = function(words)
		words = tostring(words)
		if words:find("Attack a training dummy", 1, true) and not calls.on then
			calls.on = true
			asks[#asks + 1] = "fight"
			C_Timer.After(1, function() world.Fight(true) end)
		elseif words:find("Finish the fight", 1, true) and not calls.off then
			calls.off = true
			asks[#asks + 1] = "end it"
			C_Timer.After(1, function() world.Fight(false) end)
		end
	end
	local watched = {}
	local create = CreateFrame
	CreateFrame = function(...)
		local frame = create(...)
		watched[#watched + 1] = frame
		return frame
	end
	ns.HandleSlash("debug hrtest powerbars")
	local low, log = 1, nil
	for i = 1, 60 * 120 do
		ns.lastCinematic = true
		world.Frame(i % 4 == 1)
		if broken and entry.alpha > 0 and entry.alpha < 1 then bar:SetAlpha(entry.alpha) end
		if calls.on then low = math.min(low, world.Open(bar:GetAlpha())) end
		for _, frame in ipairs(watched) do
			local fn = frame._scripts and frame._scripts.OnUpdate
			if fn and frame ~= world.driver then pcall(fn, frame, 1 / 60) end
		end
		for k = #timers, 1, -1 do
			local t = timers[k]
			if t.cancelled then table.remove(timers, k)
			elseif t.at <= world.Now() then
				if t.every then t.at = world.Now() + t.every else table.remove(timers, k) end
				t.fn(t)
			end
		end
		log = CinematicDB.hrtestTestLog
		if log and log[#log] and table.concat(log, "\n"):find("DONE", 1, true) then break end
	end
	CreateFrame = create
	if os.getenv("SHOW") then for _, line in ipairs(log or {}) do print("    | " .. line) end end
	local bad = {}
	for _, line in ipairs(log or {}) do
		if line:find("verdict FAIL", 1, true) or line:find("SKIP ", 1, true) or line:find("Lua error", 1, true) then bad[#bad + 1] = line end
	end
	return asks, bad, table.concat(log or {}, "\n"), low
end
local asks, bad, log, low = Session(false)
Check("one fight asked, started and ended", table.concat(asks, ", ") == "fight, end it", table.concat(asks, ", "))
Check("to its end, all passes", log:find("DONE", 1, true) ~= nil and #bad == 0, table.concat(bad, " || "))
Check("the bar up on the stand-in all along", low > 0.98, low)
Check("your settings back", ns.db.prPowerPrd == 1 and ns.db.prPowerPrdAlways == 0.5 and ns.db.fadeOutTime == 1.5 and ns.db.calmTime == 1,
	tostring(ns.db.prPowerPrdAlways) .. " " .. tostring(ns.db.fadeOutTime))
Check("the share's own answer back", ns.ThresholdSecret("prdWhenNotFull", { name = "nothing" }) ~= nil)
_, bad = Session(true)
Check("our own fade alone on the bars: the step says so", #bad >= 2 and table.concat(bad):find("the fight ended", 1, true) ~= nil
	and table.concat(bad):find("the fight starting", 1, true) ~= nil, table.concat(bad, " || "))
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
