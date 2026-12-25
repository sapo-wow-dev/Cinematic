-- /cine debug platerings steps 5 to 7 (Dev/PlateRingsProbe.lua) run through offline: items you
-- don't own asked on every plate, how far out plates show, and a fight. A clean run where they
-- answer, and that it can't pass by accident: friends that answer nothing, answers secret in the
-- fight, items that don't nest; a friend is never asked in a fight; the settings put back.
--   python -I Tools/offline/run.py Tools/offline/plateringskit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local ItemAnswer -- (the probe keeps the game's call as it loads: it must be ours by then)
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
	C_Item = C_Item or {}
	C_Item.IsItemInRange = function(id, unit) if ItemAnswer then return ItemAnswer(id, unit) end end
end)
local fails, now = 0, 100
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local timers = {}
GetTime = function() return now end
debugprofilestop = function() return now * 1000 end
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
local cine, box = false, ""
Screenshot = function() end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox, ns.PadTestBoxHide = function(text) box = tostring(text) end, function() end

-- (The stand-in keeps no settings: these two are kept here.)
local cvars, gameGet = { nameplateMaxDistance = "60", nameplateMinScale = "1" }, GetCVar
GetCVar = function(name) return cvars[name] or gameGet(name) end
SetCVar = function(name, value) cvars[name] = tostring(value) return true end
C_CVar = C_CVar or {}
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar

local world
local WHO = { nameplate1 = { "Boar", 12, 4 }, nameplate2 = { "Wolf", 33, 2 }, nameplate3 = { "Guard", 7, 5 },
	nameplate4 = { "Innkeeper", 38, 5 }, nameplate5 = { "Player", 22, 5, true }, nameplate6 = { "Far Boar", 70, 4 } }
local YARDS = { 5, 10, 15, 20, 25, 30, 35, 40, 100 }
local function ItemRange(id)
	local n = math.floor((id - 1000) / 10)
	return id % 10 < 4 and YARDS[n] or nil
end
local function Enemy(unit) return WHO[unit] and WHO[unit][3] <= 4 or false end
InCombatLockdown = function() return world.fight end
UnitAffectingCombat = function() return world.fight end
UnitExists = function(unit) return unit == "player" or WHO[unit] ~= nil end
UnitCanAttack = function(_, unit) return Enemy(unit) end
UnitIsPlayer = function(unit) return WHO[unit] ~= nil and WHO[unit][4] == true end
UnitPlayerControlled = function(unit) return WHO[unit] ~= nil and WHO[unit][4] == true end
UnitReaction = function(unit) return WHO[unit] and WHO[unit][3] end
UnitIsUnit = function(a, b) return a == b end
UnitName = function(unit) return WHO[unit] and WHO[unit][1] or "Me" end
GetCameraZoom = function() return 6 end
CheckInteractDistance = function(unit, index)
	if world.fight then world.interactInFight = true end
	return WHO[unit][2] <= ((index == 1 or index == 4) and 28 or 10)
end
local plates = {}
for unit, who in pairs(WHO) do
	plates[unit] = { UnitFrame = { unit = unit }, namePlateUnitToken = unit, IsForbidden = function() return false end,
		GetScale = function() return UIParent:GetEffectiveScale() * (1 - 0.02 * math.min(1, (who[2] + 6) / 46)) end }
end
C_NamePlate.GetNamePlates = function()
	local list, reach = {}, tonumber(GetCVar("nameplateMaxDistance")) or 60
	for unit, who in pairs(WHO) do if who[2] <= reach then list[#list + 1] = plates[unit] end end
	return list
end
C_NamePlate.GetNamePlateForUnit = function(unit) return plates[unit] end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, ItemRange(id) and 0 or 4 end
C_Item.GetItemSpell = function(id) if ItemRange(id) and world.loaded[id] then return "Use", 500000 + ItemRange(id) end end
C_Item.RequestLoadItemDataByID = function(id) world.loaded[id] = true end
ItemAnswer = function(id, unit)
	if not WHO[unit] then return nil end
	if world.fight then
		if not Enemy(unit) then world.friendInFight = true end
		if world.secret then return SECRET end
	end
	if world.friendsSilent and not Enemy(unit) then return nil end
	if world.crooked and ItemRange(id) == 25 then return WHO[unit][2] > 25 end
	return WHO[unit][2] <= ItemRange(id)
end
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id)
	if type(id) == "number" and id > 500000 then return { name = "Use", minRange = 0, maxRange = id - 500000 } end
	return { name = "Bolt", minRange = 0, maxRange = 30 }
end
local function Step(seconds)
	local till = now + seconds
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		if box:find("Hit any mob", 1, true) then world.fight = true end
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				if not ok then print("timer: " .. tostring(err)) fails = fails + 1 end
			else
				timers[#timers + 1] = t
			end
		end
	end
end
local function Lines(pattern)
	local hits = {}
	for _, line in ipairs(CinematicDB.plateRingsTestLog or {}) do if line:find(pattern) then hits[#hits + 1] = line end end
	return hits
end
local function Run(label, with)
	world = { loaded = {} }
	for key, value in pairs(with or {}) do world[key] = value end
	box = ""
	ns.HandleSlash("debug platerings 5 6 7")
	Step(400)
	Check(ns.TestKit.Running() == nil, label .. ": it ends")
	world.fight = false
	return Lines("DONE: ")[1] or "no DONE"
end
local done = Run("items answer")
Check(done:find(" 0 fail", 1, true) and done:find(" 0 skip", 1, true), "items answer: clean: " .. done)
for _, pattern in ipairs({ "RESULT calm friendlyNPC: .*nest broke 0 of [1-9]", "RESULT calm hostile: ", "RESULT fight neutral: .*secret 0",
	"RESULT reach 20 .*: 2 plates", "RESULT reach 100 .*: 6 plates", "Guard: 5 to 10 yd; interact 10 true, 28 true; camera 13.0 yd",
	"RESULT items measure plates out of a fight: hostile YES, neutral YES, friendlyNPC YES, friendlyPlayer YES" }) do
	Check(#Lines(pattern) >= 1, "logged: " .. pattern)
end
Check(not world.friendInFight and not world.interactInFight, "no friend and no interact distance asked in the fight")
Check(GetCVar("nameplateMaxDistance") == "60" and GetCVar("nameplateMinScale") == "1", ("the settings put back (%s, %s)"):format(
	GetCVar("nameplateMaxDistance"), GetCVar("nameplateMinScale")))
for _, line in ipairs(Lines("Guard: ")) do print("  " .. line) end
Check(#(CinematicDB.plateItemsProbe or {}).forever == 27, "27 items kept (3 a distance)")
local function MustFail(label, with, pattern)
	local line = Run(label, with)
	Check(#Lines("FAIL.*" .. pattern) >= 1, label .. ": fails on it: " .. tostring(Lines("FAIL.*" .. pattern)[1] or line))
end
MustFail("friends answer nothing", { friendsSilent = true }, "friendly NPCs' plates")
MustFail("secret in a fight", { secret = true }, "enemy plates in a fight")
MustFail("an item that lies", { crooked = true }, "mobs' plates")
if fails > 0 then os.exit(1) end
-- luacheck: pop
