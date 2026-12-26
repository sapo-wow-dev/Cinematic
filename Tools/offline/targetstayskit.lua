-- /cine debug targetstays (Dev/TargetStaysTest.lua) through the real kit, offline:
--   python -I Tools/offline/run.py Tools/offline/targetstayskit.lua < /dev/null
-- A stand-in plate and target frame that go by the two rows as the game's
-- should: every step passes and the player's settings come back. Then the
-- plate fading by itself after 5 s (what the players report): it must FAIL.
-- PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
end
Screenshot = function() end
local cine, fight, cvars = false, false, { nameplateShowAll = "0", nameplateShowEnemies = "1" }
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.lastCinematic = false
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
UnitExists, UnitCanAttack = function(unit) return unit == "target" end, function() return true end
InCombatLockdown = function() return fight end
local realGet, realSet = GetCVar, SetCVar
GetCVar = function(name) if cvars[name] then return cvars[name] end return realGet(name) end
SetCVar = function(name, value) if cvars[name] then cvars[name] = tostring(value) return end return realSet(name, value) end
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar

-- The plate: EllesmereUI's frame on it at our fade, and the target frame.
local drops, onSince = false, nil
local function Share()
	if not ns.db.plateAlwaysYourTarget then onSince = nil return 0 end
	onSince = onSince or now
	return drops and now - onSince > 5 and 0 or 1
end
local piece = { GetName = function() end, IsVisible = function() return true end, GetEffectiveAlpha = Share }
setmetatable(piece, { __index = function(_, key) if key == "cinematicPlateAlpha" then return Share() end end })
local plate = { UnitFrame = {}, GetChildren = function() return piece end }
C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "target" and plate or nil end
ns.Reachable = function() return true end
ns.PlateBodyLevel = Share
ns.DescribePlateNameKept = function() return "stand-in" end
EllesmereUIUnitFrames_Target = { IsVisible = function() return true end,
	GetEffectiveAlpha = function() return ns.db.cineShow and ns.db.cineShow.target and 1 or 0 end }

local test = ns.TestKit.Has("targetstays")
Check("the test is there", test ~= nil)
test.addons = nil -- (nothing to load here)
ns.AddonUp = function() return true end
ns.TestKit.DefineAddonReady("EllesmereUI", { ready = function() return true end })
local fightStep = test.steps[3].run
test.steps[3].run = function(r) fight = true fightStep(r) end
local rows, ticks = ns.db.cineShow, ns.db.plateAlwaysYourTarget
local function Run()
	fight, onSince = false, nil
	ns.HandleSlash("debug targetstays full")
	Advance(150)
	local log, verdicts = CinematicDB.targetStaysTestLog, { PASS = 0, FAIL = 0, SKIP = 0 }
	local done
	for _, line in ipairs(log or {}) do
		if line:find("DONE: ", 1, true) then done = line end
		local kind = line:match("verdict (%u+)")
		if kind and verdicts[kind] then
			verdicts[kind] = verdicts[kind] + 1
			if kind ~= "PASS" then print("   " .. line) end
		end
	end
	return done, verdicts
end
local done, v = Run()
Check("everything as it should be: DONE, no fail, no skip", done and v.FAIL == 0 and v.SKIP == 0 and v.PASS >= 9,
	("%s | %d pass %d fail %d skip"):format(tostring(done), v.PASS, v.FAIL, v.SKIP))
fight = false
Advance(3)
Check("the lists and ticks put back", ns.db.plateAlwaysYourTarget == ticks
	and (ns.db.cineShow and ns.db.cineShow.target) == (rows and rows.target))
Check("the game's option put back", cvars.nameplateShowAll == "0", cvars.nameplateShowAll)
Check("CineMode as before", cine == false)
drops = true
done, v = Run()
Check("a plate fading by itself: caught", done and v.FAIL >= 3, ("%d fail"):format(v.FAIL))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
