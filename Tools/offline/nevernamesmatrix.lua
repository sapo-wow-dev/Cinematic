-- Whether CineMode turns the game's own names over heads off, per Names row (Effects' ns.UpdateCVars; fix card
-- Tools/audits/2026-12-27-never-enemy-names.md, B224): Enemy players on Never left UnitNameEnemyPlayerName on while their
-- nameplates were up, and an enemy who isn't PvP flagged, who never gets one, kept the game's blue name.
--   python -I Tools/offline/run.py Tools/offline/nevernamesmatrix.lua [forever|retail] < /dev/null
-- "off": the game's setting held off; "left": left as the player has it.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now, fight, place = 100, false, nil
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
end)
local db = ns.db
for _, key in ipairs({ "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "followEnemyNames",
	"followFriendlyNames", "followFriendlyNPCNames" }) do db[key] = false end
db.nameAlwaysAllNames, db.handleNames = true, true
-- (An Always here is the player's own, not one moved from the old nearby line, which keeps no names up: 94ae6702.)
db.plateNearWasMobs, db.plateNearWasPlayers = false, false
ns.FightLingering = function() return false end
ns.IsPvPFlagged = function() return false end
ns.InPvPFight = function() return false end
ns.PlateTabOff = function() return false end
ns.NameTabOff = function() return false end
ns.PlateSuffix = function() return place end
local held
local apply = ns.ApplyCVarSet
ns.ApplyCVarSet = function(set, want) if set.key then held[set.key] = want and "off" or "left" end end
-- (AllNPCs: the game's All NPCs, all three NPC rows set alike.)
local KINDS = { "Enemies", "EnemyMinions", "Friends", "FriendlyMinions", "HostileNPCs", "AllNPCs" }
-- (Each kind's Blizzard's names in CineMode switch: the setting that hides them. Two kinds may share one.)
local HIDES = { Enemies = "hideHeadNamesEnemies", EnemyMinions = "hideHeadNamesEnemyMinions", Friends = "hidePlayerHeadNames",
	FriendlyMinions = "hideHeadNamesFriendlyMinions", HostileNPCs = "hideHeadNamesNPCs", AllNPCs = "hideHeadNamesNPCs" }
local PLATES = { HostileNPCs = { "EnemyNPCs", "EnemyMinor" }, AllNPCs = { "EnemyNPCs", "NeutralNPCs", "FriendlyNPCs" } }
local NAMES = { AllNPCs = { "HostileNPCs", "NeutralNPCs", "FriendlyNPCs" } }
local function Row(prefix, kind, how)
	for key in pairs(ns.DEFAULTS) do
		if key:find("^" .. prefix .. "%a+" .. kind .. "$") then db[key] = false end
	end
	db[prefix .. "Always" .. kind] = how == "always"
	db[prefix .. "Combat" .. kind] = how == "fights"
end
dofile("Tools/offline/matrix.lua").Run({
	name = "never-names",
	fixed = { client = client },
	dims = {
		{ "kind", KINDS },
		{ "names", { "never", "always", "fights" } },
		{ "plates", { "never", "always" } },
		{ "page", { "on", "off" } }, -- (the Nameplates page's own switch)
		{ "cine", { "on", "off" } },
		{ "place", { "world", "BGs", "Instances" } },
		{ "fight", { "no", "yes" } },
		{ "hide", { "no", "yes", "others" } }, -- (its Blizzard's names in CineMode switch off, or every other kind's)
	},
	cell = function(c)
		now = now + 10
		held = {}
		fight, place = c.fight == "yes", c.place ~= "world" and c.place or nil
		db.handlePlates = c.page == "on"
		for _, key in pairs(HIDES) do db[key] = c.hide == "others" end
		db[HIDES[c.kind]] = c.hide == "yes"
		for _, kind in ipairs(NAMES[c.kind] or { c.kind }) do Row("name", kind, c.names) end
		for _, kind in ipairs(PLATES[c.kind] or { c.kind }) do Row("plate", kind, c.plates) end
		if ns.BumpSettings then ns.BumpSettings() end
		ns.UpdateCVars(c.cine == "on", fight)
		return held[c.kind] or "?"
	end,
	expect = function(c)
		if c.cine == "off" then return "left" end
		-- (They go wherever CineMode has the plates; in dungeons and raids, where it can't, they stay.)
		if c.hide == "yes" and c.place ~= "Instances" then return "off" end
		if c.names == "always" or (c.names == "fights" and c.fight == "yes") then return "left" end
		-- (Hidden: off, but where their plates are up and the names past plate range stay with them: every kind but
		-- enemy players, and theirs too in dungeons and raids, where nothing holds the names on the plates.)
		if c.page == "on" and c.plates == "always" and (c.kind ~= "Enemies" or c.place == "Instances") then return "left" end
		return "off"
	end,
})
ns.ApplyCVarSet = apply
-- luacheck: pop
