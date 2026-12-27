-- /cine debug platerange fighting (Dev/PlateRangeTest.lua) run through offline before a game run: two friendly players
-- by you, one fights a mob, then stops. A clean run, UNIT_FLAGS coming or not, and that it can't pass with every
-- friendly plate up, or with nobody fighting.
--   python -I Tools/offline/run.py Tools/offline/platefightingkit.lua [log] < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local now, timers, box, cine, fails, asking = 100, {}, "", false, 0, 0
local fighter = false -- (nameplate1's player fights)
local city, says, allUp = false, true, false
local WHO = { nameplate1 = "Friends", nameplate2 = "Friends", nameplate3 = "EnemyNPCs" }
local plates = {}
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	debugprofilestop = function() return now * 1000 end
	InCombatLockdown = function() return false end
	IsInInstance = function() return false, "none" end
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
	UnitAffectingCombat = function(unit) return unit == "nameplate1" and fighter or unit == "nameplate3" and fighter end
	UnitExists = function(unit) return unit == "player" or WHO[unit] ~= nil or unit == "nameplate1target" and fighter end
	UnitCanAttack = function(_, unit) return unit == "nameplate1target" or WHO[unit] == "EnemyNPCs" end
	UnitIsUnit = function(a, b) return a == b end
	UnitInParty = function() return false end
	UnitInRaid = function() return false end
	for unit in pairs(WHO) do
		local plate, body = CreateFrame("Frame"), CreateFrame("Frame")
		plate.UnitFrame, body.unit, plate.namePlateUnitToken = body, unit, unit
		plates[#plates + 1] = plate
	end
	C_NamePlate.GetNamePlates = function() return plates end
	C_NamePlate.GetNamePlateForUnit = function(unit)
		for _, plate in ipairs(plates) do if plate.namePlateUnitToken == unit then return plate end end
	end
end)
-- luacheck: pop
local db, F, ROW = ns.db, ns.PlateFighting, "FriendsFighting"
ns.PadTestBox, ns.PadTestBoxHide = function(text) box = tostring(text) end, function() end
ns.IsCineModeOn = function() return cine end
_G.Cinematic_ToggleCineMode = function() cine = not cine end
ns.PlateKind = function(unit) return WHO[unit] end
ns.GetPlaceType = function() return city and "city" or nil end
-- (The plates' own pass, which nothing here runs: the line's level by its boxes.)
ns.PlateBodyLevel = function(unit)
	if not cine then return 1 end
	if allUp then return WHO[unit] == "Friends" and 1 or 0 end
	return (db["plateCinematic" .. ROW] or db["plateCombat" .. ROW]) and F.Level(unit, WHO[unit]) or 0
end
ns.RefreshPlateAlpha = function() end
local function Check(ok, what)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. what)
end
local function Upvalue(fn, want)
	for i = 1, 60 do
		local name, value = debug.getupvalue(fn, i)
		if name == want then return value end
	end
end
local frame = Upvalue(F.State, "frame")
-- (Every frame's UNIT_FLAGS: the addon's and the test's own.)
local watchers = {}
do
	local make = _G.CreateFrame
	_G.CreateFrame = function(...) -- luacheck: ignore 122
		local f = make(...)
		watchers[#watchers + 1] = f
		return f
	end
end
local function Flags(unit)
	if not says then return end
	frame:GetScript("OnEvent")(frame, "UNIT_FLAGS", unit)
	for _, f in ipairs(watchers) do
		local fn = f.GetScript and f:GetScript("OnEvent")
		if fn and debug.getinfo(fn, "S").source:find("PlateRangeTest", 1, true) then fn(f, "UNIT_FLAGS", unit) end
	end
end
local function Run(label, how)
	how = how or {}
	box, fighter, asking, city = "", false, 0, how.city or false
	says, allUp = how.says ~= false, how.allUp or false
	db.fadeInTime, db.fadeOutTime = 0.5, 0.5
	db.plateAlwaysFriends = true
	ns.HandleSlash("debug platerange fighting")
	local till = now + 150
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		if cine and db["plateCinematic" .. ROW] and not allUp then for unit, kind in pairs(WHO) do F.Level(unit, kind) end end
		if not db["plateCinematic" .. ROW] then F.Off() end -- (as the plates' pass does)
		if box:find("Stand where other players", 1, true) or box:find("Stay near them", 1, true) then asking = asking + 0.05 end
		local was = fighter
		fighter = not how.nobody and asking > 3 and asking < 9
		if fighter ~= was then Flags("nameplate1") end
		if asking > 1 then city = false end
		if how.nobody and asking > 20 then ns.HandleSlash("debug platerange") asking = 0 end
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				-- (TimeOfDay's own timer trips on the stand-in's clock: not what's tested.)
				if not ok and not tostring(err):find("TimeOfDay.lua", 1, true) then Check(false, "timer: " .. tostring(err)) end
			else
				timers[#timers + 1] = t
			end
		end
		if frame:IsShown() then frame:GetScript("OnUpdate")(frame, 0.05) end
	end
	Check(ns.TestKit.Running() == nil or how.allUp, label .. ": it ends")
	if ns.TestKit.Running() then ns.HandleSlash("debug platerange") end
	Check(db.plateAlwaysFriends == true and db["plateCinematic" .. ROW] == false, label .. ": the player's settings back")
	local log = {}
	for key, value in pairs(_G.CinematicDB) do
		if key == "plateRangeTestLog" and type(value) == "table" then
			for _, line in ipairs(value) do if type(line) == "string" then log[#log + 1] = line end end
		end
	end
	cine = false
	return table.concat(log, "\n")
end
local function Has(log, text, what) Check(log:find(text, 1, true) ~= nil, what) end
local UP =" fighting: the fighting ones' plates up, the others' not"
local log = Run("one fights, then stops")
if arg and arg[1] == "log" then print(log) end
Has(log, "PASS" .. UP, "the fighting one up, the other not: passes")
Has(log, "PASS fighting: a friendly player seen fighting", "the fight seen, its target hostile")
Has(log, "PASS fighting: about 3 s more", "the 3 s seen")
Has(log, "UNIT_FLAGS said 1 starts and 1 ends; found only by looking: 0 and 0", "UNIT_FLAGS counted")
Has(log, "PASS fighting: out of a city it asks for them", "outside: plates asked for")
Has(log, "PASS fighting: off: it hears no events", "off: silent")
Check(log:find("FAIL", 1, true) == nil, "and no FAIL in it")
log = Run("UNIT_FLAGS never comes, from a city", { says = false, city = true })
Has(log, "found only by looking: 1 and 1", "the log tells it apart")
Has(log, "PASS fighting: in a city it asks for no plates", "in the city: none asked for")
log = Run("every friendly plate up", { allUp = true })
Check(log:find("PASS" .. UP, 1, true) == nil, "every friendly plate up: never passes")
log = Run("nobody fights", { nobody = true })
Check(log:find("PASS" .. UP, 1, true) == nil and log:find("PASS fighting: a friendly player seen", 1, true) == nil, "nobody fighting: never passes")
if fails > 0 then os.exit(1) end
