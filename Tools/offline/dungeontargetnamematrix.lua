-- Your target's name on its nameplate in dungeons and raids (Effects.lua's TargetInInstances set). The audit kit's
-- matrix; fix card Tools/audits/2026-12-26-dungeon-target-name.md:
--   python -I Tools/offline/run.py Tools/offline/dungeontargetnamematrix.lua [forever|retail] < /dev/null
-- The real name and plate passes on a stand-in game; plate and name settings refused in a fight to our code. Each
-- answer: the settings held, and whether the game names a hostile target's plate by them (its own rule,
-- CompactUnitFrame's ShouldShowName: always show names, or the kind's names, or UnitNameFocused for your target).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local cvars, now, cine, fight, place, talk = {}, 1000, false, false, nil, false
local timers, W = {}, nil
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
	W = w
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return gameGet(name)
	end
	C_CVar.SetCVar = function(name, value)
		if fight and (name:find("^nameplate") or name:find("^UnitName")) then return end
		local was = cvars[name]
		cvars[name] = tostring(value)
		if was ~= cvars[name] then W.Fire("CVAR_UPDATE", name, cvars[name]) end
	end
	GetCVar = C_CVar.GetCVar
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	IsInGroup = function() return false end
	IsInInstance = function() return false, "none" end
end)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
ns.PlateSuffix = function() return place end
ns.GetPlaceType = function() return place and "dungeon" or nil end
ns.ChatCamImmersive = function() return talk end

local function Pass()
	for _ = 1, 16 do
		now = now + 0.5
		local due = timers
		timers = {}
		for _, fn in ipairs(due) do fn() end
		ns.UpdateCVars(cine)
		ns.UpdatePlates(ns.PlatesCinematic(cine), 0.5)
		if cine ~= ns.lastCinematic then
			ns.lastCinematic = cine
			ns.plates.FriendsYours(cine)
		end
	end
end
local function Fight(on)
	if on then
		ns.UpdateCVarsForFight()
		ns.ShowPlatesNow()
	end
	fight = on
	W.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local NAMES = { "UnitNameHostleNPC", "UnitNameNPC", "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName" }
local function Read()
	local named = cvars.nameplateForceShowUnitName == "1" or cvars.UnitNameHostleNPC == "1" or cvars.UnitNameNPC == "1"
		or cvars.UnitNameFocused == "1"
	return cvars.UnitNameFocused .. (named and " named" or " bare")
end
local function Bump() if ns.BumpSettings then ns.BumpSettings() end end
local BOXES = { "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "followEnemyNames",
	"followFriendlyNames", "followFriendlyNPCNames" }
local TICKS = {}
for key, value in pairs(ns.db) do
	if type(key) == "string" and type(value) == "boolean" and (key:find("^name%u%l+%a*NPCs$") or key:find("^name%u%l+%a*YourTarget$")) then
		TICKS[key] = true
	end
end
TICKS.nameAlwaysYourTarget, TICKS.nameCombatYourTarget = true, true

local function Reset(c)
	fight, cine, place, talk = false, false, nil, false
	local db = ns.db
	db.outsideCinePlates, db.handlePlates, db.handleNames, db["tabOn:Nameplates:NamesTarget"] = false, true, true, true
	db.calmTime = 0
	Bump()
	Pass()
	for key in pairs(TICKS) do db[key] = false end
	for _, key in ipairs(BOXES) do db[key] = c.respect == "yes" end
	db.plateAlwaysYourTarget, db.plateCombatEnemyNPCs = true, true
	db.plateAlwaysEnemyNPCs = false
	db.nameAlwaysYourTarget = c.row == "always"
	db.nameCombatYourTarget = c.row == "fights"
	db["tabOn:Nameplates:NamesTarget"] = c.switch ~= "taboff"
	db.handleNames = c.switch ~= "namesoff"
	db.handlePlates = c.switch ~= "platesoff"
	db.cvarsLeftAlone, db.savedCVars = {}, {}
	Bump()
	Pass()
	for _, name in ipairs(NAMES) do SetCVar(name, "0") end
	SetCVar("UnitNameNPC", "1") -- (your own: All NPC Names, as the report's)
	SetCVar("UnitNameFocused", c.own)
	SetCVar("nameplateForceShowUnitName", "0")
	for _, name in ipairs({ "nameplateShowAll", "nameplateShowEnemies" }) do SetCVar(name, "1") end
	Pass()
end

local Matrix = dofile("Tools/offline/matrix.lua")
-- way: fight: a pull and its end; cross: into the other place; talk: Chat Cam's Ultra immersive; outside: CineMode
-- off, Allow outside CineMode's Nameplates on; own: your own change of the setting while in CineMode.
Matrix.Run({
	name = "dungeon-target-name",
	fixed = { client = client },
	dims = {
		{ "respect", { "yes", "no" } }, -- (the Respect Blizzard setting boxes)
		{ "own", { "0", "1" } },
		{ "row", { "always", "fights", "never" } },
		{ "switch", { "on", "taboff", "namesoff", "platesoff" } },
		{ "place", { "world", "dungeon" } },
		{ "way", { "stay", "fight", "cross", "talk", "outside" } },
	},
	cell = function(c)
		Reset(c)
		place = c.place == "dungeon" and "Instances" or nil
		Pass()
		local seen = { "out " .. Read() }
		if c.way == "outside" then ns.db.outsideCinePlates = true; Bump() else cine = true end
		Pass()
		seen[#seen + 1] = "cine " .. Read()
		if c.way == "fight" then Fight(true)
		elseif c.way == "cross" then place = not place and "Instances" or nil
		elseif c.way == "talk" then talk = true end
		if c.way == "fight" or c.way == "cross" or c.way == "talk" then
			Pass()
			seen[#seen + 1] = "mid " .. Read()
		end
		if fight then
			Fight(false)
			Pass()
			seen[#seen + 1] = "after " .. Read()
		end
		cine, talk, ns.db.outsideCinePlates = false, false, false
		Bump()
		Pass()
		seen[#seen + 1] = "end " .. Read()
		return table.concat(seen, ", ")
	end,
	expect = function(c)
		local function At(dungeon, fighting, talking)
			if talking then return "0", nil end
			if c.switch == "namesoff" or c.switch == "taboff" then return c.own, nil end
			local kept = c.row == "always" or (c.row == "fights" and fighting)
			if not kept then return "0", nil end
			return dungeon and "1" or c.own, true
		end
		local function Say(dungeon, fighting, talking)
			local value = At(dungeon, fighting, talking)
			-- What names the target by the game's rule: all plates' names on (the open world, plates or
			-- names ours), your own All NPC names left alone (Names off), the kind's plates up in a fight, or this.
			local kinds = not talking and (c.switch == "namesoff" or (fighting and c.switch ~= "platesoff"))
			return value .. ((not dungeon or kinds or value == "1") and " named" or " bare")
		end
		local dungeon = c.place == "dungeon"
		local out = { "out " .. c.own .. " named", "cine " .. Say(dungeon) }
		if c.way == "fight" then
			out[#out + 1] = "mid " .. Say(dungeon, true)
			out[#out + 1] = "after " .. Say(dungeon)
		elseif c.way == "cross" then out[#out + 1] = "mid " .. Say(not dungeon)
		elseif c.way == "talk" then out[#out + 1] = "mid " .. Say(dungeon, false, true) end
		out[#out + 1] = "end " .. c.own .. " named"
		return table.concat(out, ", ")
	end,
})
-- luacheck: pop
