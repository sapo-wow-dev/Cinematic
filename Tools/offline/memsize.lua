-- /cine debug memsize (Dev/MemorySizeTest.lua) through the kit on the
-- stand-in (Forever): every step runs with no FAIL, the sizer's numbers are
-- saved, the calibration store isn't loaded at login and step 3 loads and
-- measures it, and a store already loaded asks for the Reload (then step 4
-- measures). (Memory here is the stand-in's Lua memory: the run is checked,
-- the sizer's sum against a known table, not the game's numbers.)
--
--   python -I Tools/offline/run.py Tools/offline/memsize.lua
-- Exit 1 on any problem.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local loads = 0
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	C_AddOns.LoadAddOn = function(name)
		if name ~= "CinematicCalibration" then return false, "MISSING" end
		loads = loads + 1
		rawset(_G, "CinematicCalibrationDB", { simCalibration = { quest = { header = {} }, city = { header = {} } } })
		return true
	end
	C_AddOns.IsAddOnLoaded = function(name) return name == "CinematicCalibration" and loads > 0 end
end)
-- (The game's list of frames: one of Cinematic's held only in a local, one
-- of the game's: only Cinematic's is counted.)
local heldFrame = CreateFrame("Frame", "CinematicMemSizeHeld")
heldFrame.cache = { string.rep("x", 200000) } -- (over the 100 KB a row needs to be listed)
local gameFrame = CreateFrame("Frame", "SomeGameFrame")
-- (The stand-in's GetName gives _name, which its CreateFrame leaves unset.)
-- (And a game frame's [0], its userdata, which the sizer knows a frame by.)
rawset(heldFrame, "_name", "CinematicMemSizeHeld")
rawset(gameFrame, "_name", "SomeGameFrame")
rawset(heldFrame, 0, newproxy())
rawset(gameFrame, 0, newproxy())
local frameList = { heldFrame, gameFrame }
EnumerateFrames = function(after)
	if not after then return frameList[1] end
	for i, f in ipairs(frameList) do if f == after then return frameList[i + 1] end end
end
local memory = 0
UpdateAddOnMemoryUsage = function() memory = collectgarbage("count") end
GetAddOnMemoryUsage = function() return memory end
local now = 100
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
	end
end

Check("the store isn't loaded at login", loads == 0, loads)
ns.HandleSlash("debug memsize")
Advance(60)
local log = CinematicDB.memSizeTestLog or {}
Check("finished DONE, no FAIL", Has(log, "DONE: ") ~= nil and Has(log, "^[^|]*FAIL") == nil,
	Has(log, "FAIL") or Has(log, "DONE: "))
Check("garbage line", Has(log, "garbage waiting") ~= nil, Has(log, "memory: "))
Check("the sample's scale logged", Has(log, "sample: .* scale ") ~= nil, Has(log, "sample: "))
Check("CinematicDB taken apart", Has(log, "^.-CinematicDB %(saved settings%): ") ~= nil, Has(log, "CinematicDB %("))
Check("Cinematic's named frame held in a local found and sized, the game's left out",
	Has(log, "named frames not reached from ns %(1%)") ~= nil and Has(log, "CinematicMemSizeHeld") ~= nil
	and Has(log, "SomeGameFrame") == nil, Has(log, "named frames not reached"))
Check("the rest worked out",Has(log, "the rest .* MB: code") ~= nil, Has(log, "the rest"))
Check("the store loaded by the test and measured", loads == 1 and Has(log, "the store, loaded now") ~= nil
	and Has(log, "minutes there: 2 %(city, quest%)") ~= nil, Has(log, "minutes there"))
-- (The test files them by the PC's clock, to the minute: a run over the turn of a minute has two parts, 2026-12-26.)
local data = {}
for _, part in pairs(CinematicDB.memSizeTestData or {}) do
	for key, value in pairs(part) do data[key] = value end
end
Check("its numbers saved", data.collected and data.db and data.ns and data.store ~= nil)

-- (The sizer's per-object sizes against Lua 5.1's own: the sample's scale near 1.)
local scaleLine = Has(log, "sample: ")
local scale = scaleLine and tonumber(scaleLine:match("scale ([%d%.]+)"))
Check("the sample's scale is near 1 on Lua 5.1 (the sizes are right)", scale and scale > 0.8 and scale < 1.25,
	scaleLine)

-- A store already loaded (the first login after the move): step 3 asks for
-- the Reload, step 4 measures after it.
CinematicDB.memSizeTestLog = nil
ns.HandleSlash("debug memsize 3")
Advance(5)
log = CinematicDB.memSizeTestLog or {}
Check("loaded already: the Reload asked for", Has(log, "loaded already") ~= nil
	and CinematicDB.memSizeTestStoreReload == true, Has(log, "loaded already"))
-- (The reload: the store gone, the run picks up at step 4.)
ns.HandleSlash("debug memsize")
loads = 0
rawset(_G, "CinematicCalibrationDB", nil)
CinematicDB.memSizeTestLog = nil
ns.HandleSlash("debug memsize 4")
Advance(10)
log = CinematicDB.memSizeTestLog or {}
Check("after the reload: measured in step 4", Has(log, "the store, loaded now") ~= nil
	and CinematicDB.memSizeTestStoreReload == nil, Has(log, "the store, loaded now") or Has(log, "FAIL"))

print(fails == 0 and "memsize offline: all passed" or ("memsize offline: " .. fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
