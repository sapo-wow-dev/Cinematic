-- The rows /cine debug nameprobe turns on (ns.nameProbeRows) bring up every friendly name in a city, whatever the
-- player's own rows say: the real plate pass, a friendly NPC, a service NPC and a player, with the rows the author
-- had in run q0188 (friendly NPCs and players off in cities), before and after.
--   python -I Tools/offline/run.py Tools/offline/nameproberows.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local now, cine = 1000, false
local cvars, timers = {}, {}
local WHO = { nameplate1 = {}, nameplate2 = { title = "<Baker>" }, nameplate3 = { player = true } }
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	C_CVar.SetCVar = function(name, value) cvars[name] = tostring(value) return true end
	GetCVar, SetCVar = C_CVar.GetCVar, C_CVar.SetCVar
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = InCombatLockdown
	IsInGroup = InCombatLockdown
	IsInInstance = function() return false, "none" end
	UnitExists = function(unit) return WHO[unit] ~= nil or unit == "player" end
	UnitIsPlayer = function(unit) return unit == "player" or WHO[unit] ~= nil and WHO[unit].player == true end
	UnitPlayerControlled = UnitIsPlayer
	UnitIsFriend = function() return true end
	UnitCanAttack = function() return false end
	UnitIsEnemy = UnitCanAttack
	UnitIsDeadOrGhost = UnitCanAttack
	UnitReaction = function() return 5 end
	UnitClassification = function() return "normal" end
	UnitGUID = function(unit) return (UnitIsPlayer(unit) and "Player-1-" or "Creature-0-0-0-0-") .. tostring(unit) end
	UnitIsUnit = function(a, b) return a == b end
end)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
ns.PlateSuffix = function() return "Cities" end
ns.GetPlaceType = function() return "city" end
C_NamePlate.GetNamePlates = function() return {} end
local plates = {}
for unit in pairs(WHO) do
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame")
	plate.UnitFrame.unit, plate.namePlateUnitToken = unit, unit
	plates[unit] = plate
end
ns.PlateServiceMatch = function(_, unit) return WHO[unit].title ~= nil end
ns.PlateServiceUnit = ns.PlateServiceMatch
local function Pass()
	if ns.BumpSettings then ns.BumpSettings() end
	for _ = 1, 20 do
		now = now + 0.5
		local due = timers
		timers = {}
		for _, fn in ipairs(due) do pcall(fn) end
		ns.UpdatePlates(cine, 0.5)
		ns.lastCinematic = cine
	end
	local out = {}
	for i = 1, 3 do
		local unit = "nameplate" .. i
		out[i] = ns.PlateNameLevel(unit, plates[unit]) > 0.5 and "name" or "-"
	end
	return table.concat(out, " ")
end
local failed = 0
local function Check(what, got, want)
	if got ~= want then failed = failed + 1 end
	print(("%s %s: %s%s"):format(got == want and "PASS" or "FAIL", what, got, got == want and "" or " (wanted " .. want .. ")"))
end
for _, key in ipairs({ "nameAlwaysFriendlyNPCs", "nameInCitiesFriendlyNPCs", "nameAlwaysFriends", "nameInCitiesFriends",
	"nameAlwaysGuild", "nameServiceIcons" }) do ns.db[key] = false end
ns.db.nameAlwaysServiceNPCs, ns.db.nameAlwaysAllNames = true, true
ns.db.followFriendlyNames, ns.db.followFriendlyNPCNames = false, false
ns.db.frameRules = {}
ns.db.handlePlates, ns.db.handleNames = true, true
ns.db.nameServiceShow, ns.db.nameTheme = "name", "game"
cine = true
Check("the author's rows, as q0188 ran: NPC, service NPC, player", Pass(), "- name -")
for key, value in pairs(ns.nameProbeRows) do ns.db[key] = value end
Check("the test's rows", Pass(), "name name name")
-- (Titles alone: the rows above keep the names' words up, as in run 3; the titles step's own let them go.)
local function Words()
	local level, words = ns.PlateNameLevel("nameplate2", plates.nameplate2)
	return ("up %.1f words %.1f"):format(level, words)
end
ns.db.nameServiceShow = "title"
Pass()
Check("run 3's rows, Titles only: the baker's words", Words(), "up 1.0 words 1.0")
for key, value in pairs(ns.nameProbeTitleRows) do ns.db[key] = value end
Check("the titles step's rows: the baker alone", Pass(), "- name name")
Check("the titles step's rows: the baker's words", Words(), "up 1.0 words 0.0")
Check("guilds up", tostring(ns.plateGuildLevel), "1")
if failed > 0 then os.exit(1) end
-- luacheck: pop
