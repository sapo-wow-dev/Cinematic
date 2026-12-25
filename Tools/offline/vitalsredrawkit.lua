-- /cine debug vitalsredraw (Dev/VitalsRedrawTest.lua) run through offline: every step to DONE, no fail, settings back.
--   python -I Tools/offline/run.py Tools/offline/vitalsredrawkit.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails, now = 0, 100
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { Cancel = function(self) self.cancelled = true end }
	local function Tick()
		if t.cancelled then return end
		fn(t)
		C_Timer.After(every, Tick)
	end
	C_Timer.After(every, Tick)
	return t
end
Screenshot = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.PadTestBox, ns.PadTestBoxHide, ns.noRealLayout = function() end, function() end, true
InCombatLockdown = function() return false end
-- A frame's update loop made in LowHealth.lua (the edges', the page's picture).
local known = {}
local function Ours(f, depth, seen)
	if type(f) ~= "function" or depth > 6 or seen[f] then return false end
	if depth == 0 and known[f] ~= nil then return known[f] end
	seen[f] = true
	local found = debug.getinfo(f, "S").source:find("LowHealth.lua", 1, true) ~= nil
	for i = 1, 60 do
		if found then break end
		local name, value = debug.getupvalue(f, i)
		if not name then break end
		found = Ours(value, depth + 1, seen)
	end
	if depth == 0 then known[f] = found end
	return found
end
local function Step(seconds)
	local till = now + seconds
	while now < till do
		now = now + 0.1
		if ns.SyncFeatureLoops then ns.SyncFeatureLoops() end
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				if not ok then print("timer: " .. tostring(err)) end
			else
				timers[#timers + 1] = t
			end
		end
		for _, frame in ipairs(wow.frames) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update and frame._shown ~= false and Ours(update, 0, {}) then pcall(update, frame, 0.1) end
		end
	end
end
if ns.MakeLazyPages then ns.MakeLazyPages("vitalsredrawkit") end
-- (The game tells the page it's hidden as its window closes; the stand-in doesn't.)
local close = ns.TestKit.CloseSettings
ns.TestKit.CloseSettings = function(...)
	local canvas = ns.settingsCanvases["Vitals Vision"]
	local hide = canvas and canvas.content:GetScript("OnHide")
	if hide then hide(canvas.content) end
	return close(...)
end
local before = {}
for _, key in ipairs({ "lowHealth", "lowHealthTheme", "lowHealthSound", "lowHealthTestTime", "lowHealthStyle" }) do before[key] = ns.db[key] end
ns.HandleSlash("debug vitalsredraw")
Step(240)
local log, done = CinematicDB.vitalsRedrawTestLog or {}, nil
for _, line in ipairs(log) do
	if line:find("DONE: ") then done = line end
	if line:find("verdict FAIL") or line:find("rror") then print(line) end
end
Check(done ~= nil, "the test runs to its end: " .. tostring(done or log[#log]))
Check(done and done:find(" 0 fail", 1, true) ~= nil, "no fail")
for key, value in pairs(before) do Check(ns.db[key] == value, "put back " .. key) end
if fails > 0 then os.exit(1) end
-- luacheck: pop
