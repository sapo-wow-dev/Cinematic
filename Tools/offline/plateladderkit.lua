-- /cine debug platerange ladder (Dev/PlateRangeTest.lua) run through offline before a game run: walking up to a
-- friendly NPC with Show within on 15. A clean run, and that it can't pass with the plates not fading.
--   python -I Tools/offline/run.py Tools/offline/plateladderkit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local now, walking, timers, box, cine, fails = 100, 0, {}, "", false, 0
local ITEMS = { [22259] = 5, [21267] = 10, [20065] = 15, [21519] = 20, [20908] = 30,
	[8149] = 5, [9606] = 10, [4559] = 15, [1191] = 20, [13289] = 25, [835] = 30, [18904] = 35, [4945] = 40 }
local WHO = { nameplate1 = { "Innkeeper", 38, 5 }, nameplate2 = { "Guard", 60, 5 }, nameplate3 = { "Wolf", 33, 2 } }
local function Yards(unit) return math.max(1, WHO[unit][2] - walking) end
local plates = {}
local cvars = { nameplateMaxDistance = "60", nameplatePlayerMaxDistance = "60" }
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	debugprofilestop = function() return now * 1000 end
	InCombatLockdown = function() return false end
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
	local get, set = GetCVar, SetCVar
	GetCVar = function(name) return cvars[name] or get(name) end
	SetCVar = function(name, value) if cvars[name] then cvars[name] = tostring(value) return true end return set(name, value) end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	Screenshot = function() end
	UnitExists = function(unit) return unit == "player" or WHO[unit] ~= nil end
	UnitCanAttack = function(_, unit) return WHO[unit] ~= nil and WHO[unit][3] <= 4 end
	UnitIsFriend = function(_, unit) return WHO[unit] ~= nil and WHO[unit][3] >= 5 end
	UnitReaction = function(a, b) local who = WHO[a] or WHO[b] return who and who[3] end
	UnitIsPlayer = function(unit) return unit == "player" end
	UnitPlayerControlled = UnitIsPlayer
	UnitIsUnit = function(a, b) return a == b end
	UnitName = function(unit) return WHO[unit] and WHO[unit][1] or "Me" end
	UnitGUID = function(unit) return WHO[unit] and "Creature-0-0-0-0-1-" .. unit or "Player-1-1" end
	CheckInteractDistance = function() return nil end
	C_Item = C_Item or {}
	C_Item.RequestLoadItemDataByID = function() end
	C_Item.GetItemSpell = function(id) if ITEMS[id] then return "Use", 900000 + id end end
	C_Item.IsItemInRange = function(id, unit) if ITEMS[id] and WHO[unit] then return Yards(unit) <= ITEMS[id] end end
	C_Spell = C_Spell or {}
	C_Spell.GetSpellInfo = function(id)
		if type(id) == "number" and id > 900000 then return { minRange = 0, maxRange = ITEMS[id - 900000] } end
	end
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
local db, W = ns.db, ns.PlateWithin
ns.PadTestBox, ns.PadTestBoxHide = function(text) box = tostring(text) end, function() end
ns.IsCineModeOn = function() return cine end
_G.Cinematic_ToggleCineMode = function() cine = not cine end
local function Check(ok, what)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. what)
end
local frame
for i = 1, 40 do
	local name, value = debug.getupvalue(W.State, i)
	if name == "frame" then frame = value end
end
local function Run(label, broken)
	walking, box = 0, ""
	db.fadeInTime, db.fadeOutTime = 0.5, 0.5
	local before = db.plateWithinNPCs
	ns.HandleSlash("debug platerange ladder")
	local till = now + 200
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		if not broken then W.SetOn(cine) end -- (the plates' own pass, which nothing here runs)
		if box:find("walk up and stand", 1, true) then walking = math.min(36, walking + 0.35) end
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
	Check(ns.TestKit.Running() == nil, label .. ": it ends")
	Check(db.plateWithinNPCs == before and cvars.nameplateMaxDistance == "60" and cvars.nameplatePlayerMaxDistance == "60",
		label .. ": the player's settings back")
	local log = {}
	for key, value in pairs(_G.CinematicDB) do
		if type(key) == "string" and key:lower():find("platerange") and type(value) == "table" then
			for _, line in ipairs(value) do if type(line) == "string" then log[#log + 1] = line end end
		end
	end
	return table.concat(log, "\n")
end
local log = Run("walking up")
if arg and arg[1] == "log" then print(log) end
Check(log:find("PASS ladder: near ones shown, far ones hidden", 1, true) ~= nil, "near shown, far hidden: passes")
Check(log:find("PASS ladder: a friendly NPC crossed 15 yards", 1, true) ~= nil, "the crossing seen")
Check(log:find("set to 40, was 60, now 40", 1, true) ~= nil, "render distance set and read back")
W.SetOn(false)
cine = false
log = Run("plates that never fade", true)
Check(log:find("FAIL ladder: near ones shown, far ones hidden", 1, true) ~= nil, "plates that never fade: fails on it")
-- (Your game options have friendly NPCs off: its Show within dims with the rows under it; the pets keep Friendly's up.)
local RowOff, off = ns.follow.RowOff, {}
ns.follow.RowOff = function(head, row) if head == "plate" then return off[row] or false end return RowOff(head, row) end
local function Dim(key)
	local box = ns.plateWithinRows[key]
	local alpha
	box.SetAlpha = function(_, value) alpha = value end
	box.bar:Refresh()
	return alpha
end
Check(Dim("plateWithinNPCs") == 1 and Dim("plateWithinFriendly") == 1, "game options on: both rows bright")
off = { FriendlyNPCs = true, Friends = true }
Check(Dim("plateWithinNPCs") == 0.55 and Dim("plateWithinFriendly") == 1, "friendly NPCs off: dimmed; minions still on: Friendly bright")
off.FriendlyMinions = true
Check(Dim("plateWithinFriendly") == 0.55, "minions off too: Friendly dimmed")
if fails > 0 then os.exit(1) end
