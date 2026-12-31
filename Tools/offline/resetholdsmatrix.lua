-- Reset Cinematic gives the game's settings back and none is taken again before its reload, every
-- state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-31-reset-no-new-holds.md):
--   python -I Tools/offline/run.py Tools/offline/resetholdsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/resetholdsmatrix.lua --base <ref>
-- Reset Settings or Reset Everything; which setting: Graphics+'s (grass; the nameplate distance, one
-- the game refuses in a fight), a held set's (one refused in a fight, one not), a Nameplates page
-- row's (enemy plates) and a Names row's (friendly players' names), the Cooldown Manager and the
-- personal resource display a profile turns on; ours before the reset or not
-- yet; between the reset and its reload ("Type /reload to finish") nothing, a fight ending, or
-- the feature's own next look (its page's change, CineMode coming on); read at once, after a calm
-- reload's logout, or after one in a fight. The rule: after a reset the setting is yours, always.
-- (plateresetmatrix.lua has the Style pages' nameplate settings, cvarresetmatrix.lua two sets on one.)

local client = arg and arg[1] or "forever"
local cvars = {}
local fight = false
local clock = dofile("Tools/offline/checkkit.lua").Clock()
clock.keepErrors = true -- (the time of day tint's timer trips on the stand-in: not this test's)
local GRASS, DISTANCE = "groundEffectDensity", "nameplateMaxDistance"
local SECURE_SET, PLAIN_SET = "nameplateShowAll", "chatBubbles"
local PLATES, NAMES = "nameplateShowEnemies", "UnitNameFriendlyPlayerName"
local CDM, PRD = "cooldownViewerEnabled", "nameplateShowSelf"
local YOURS = { [GRASS] = "16", [DISTANCE] = "20", [SECURE_SET] = "0", [PLAIN_SET] = "1", [PLATES] = "0", [NAMES] = "0",
	[CDM] = "0", [PRD] = "0" }

-- (Refused in a fight: the game's secure ones, Tools/engine/api/forever-cvars.txt.)
local function Refused(name)
	return fight and type(name) == "string" and (name:find("^nameplate") or name:find("^UnitName")) ~= nil
end
local function Install(...)
	clock.Install(...)
	-- luacheck: push ignore 111 112 113 121 122
	for name, value in pairs(YOURS) do cvars[name] = value end
	local gameGet = GetCVar
	GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	SetCVar = function(name, value) if not Refused(name) then cvars[name] = tostring(value) end end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	CopyTable = function(t)
		local copy = {}
		for k, v in pairs(t) do copy[k] = type(v) == "table" and CopyTable(v) or v end
		return copy
	end
	InCombatLockdown = function() return fight end
	-- luacheck: pop
end
local ns, W = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.Reload = function() end
ns.ResetLayouts = function() return true end
local db, chardb = ns.db, ns.chardb
local live = db.liveProfile
db.offUntilPicked = nil

local graphicsKey = {}
for _, setting in ipairs(ns.GRAPHICS_PLUS) do graphicsKey[setting.cvar] = setting.key end
local secureSet = ns.CVarSet("Secure (stand-in)", "the test's own", { secure = true, playerWins = true, values = { [SECURE_SET] = "1" } })
local plainSet = ns.CVarSet("Plain (stand-in)", "the test's own", { values = { [PLAIN_SET] = "0" } })
local friends
for _, group in ipairs(ns.NAME_GROUPS) do
	for _, cvar in ipairs(group.cvars) do if cvar == NAMES and not friends then friends = group end end
end
local function Graphics() ns.ApplyGraphicsPlus() end
-- (ours: what we write; Take: the feature's own look, as its page, CineMode or its event calls it.)
local SETTINGS = {
	grass = { cvar = GRASS, ours = "64", Take = Graphics },
	distance = { cvar = DISTANCE, ours = "60", Take = Graphics },
	secureset = { cvar = SECURE_SET, ours = "1", Take = function() ns.ApplyCVarSet(secureSet, true) end },
	plainset = { cvar = PLAIN_SET, ours = "0", Take = function() ns.ApplyCVarSet(plainSet, true) end },
	platerow = { cvar = PLATES, ours = "1", Take = function() ns.EnsurePlateRows() end },
	namerow = { cvar = NAMES, ours = "1", Take = function() ns.SyncNameRow(friends) end },
	cooldowns = { cvar = CDM, ours = "1", Take = ns.ApplyProfileSwitches },
	resource = { cvar = PRD, ours = "1", Take = ns.ApplyProfileSwitches },
}

-- (Running, out of a fight, no reset under way, nothing of ours on, all yours.)
local function Fresh()
	fight = false
	ns.db, ns.chardb, CinematicDB, CinematicCharDB = db, chardb, db, chardb -- luacheck: ignore 111
	ns.resetUnderWay = nil
	db.graphicsPlus = false
	ns.ApplyCVarSet(secureSet, false)
	ns.ApplyCVarSet(plainSet, false)
	for _, keep in ipairs({ db, chardb }) do
		keep.graphicsPlusSaved, keep.graphicsPlusWritten = {}, {}
		keep.cvarsBefore, keep.cvarsOurs, keep.cvarsOursChars = nil, nil, nil
	end
	db.savedCVars, db.cvarsLeftAlone, db.savedCVarBits = {}, {}, nil
	chardb.cdmTurnedOn, chardb.cdmLeftAlone, chardb.prdTurnedOn, chardb.prdLeftAlone = nil, nil, nil, nil
	db.liveProfile, db.profiles = live, {}
	for name, value in pairs(YOURS) do cvars[name] = value end
end
local Print = ns.Print

local Matrix = dofile("Tools/offline/matrix.lua")
local result = Matrix.Run({
	name = "reset-no-new-holds",
	fixed = { client = client },
	dims = {
		{ "reset", { "settings", "everything" } },
		{ "setting", { "grass", "distance", "secureset", "plainset", "platerow", "namerow", "cooldowns", "resource" } },
		{ "before", { "yours", "ours" } },
		{ "between", { "nothing", "fightends", "look" } },
		{ "read", { "sameframe", "calmlogout", "fightlogout" } },
	},
	cell = function(c)
		local s = SETTINGS[c.setting]
		ns.Print = function() end
		Fresh()
		-- (Its feature on, as its page has it; "yours": on, but its look not come yet.)
		db.enabled, db.handlePlates, db.handleNames = true, true, true
		db.plateAlwaysEnemies, db.nameAlwaysFriends = true, true
		db.graphicsPlus = true
		db.visualEffects = true
		db.cooldownManagerOn, db.prdOn, db.prdOnFights = s.cvar == CDM, s.cvar == PRD, false
		for _, box in ipairs({ "followEnemyPlates", "followFriendlyPlates", "followEnemyNames", "followFriendlyNames",
			"followFriendlyNPCNames" }) do db[box] = false end -- (Respect Blizzard unticked: the rows write theirs)
		for _, cvar in ipairs({ GRASS, DISTANCE }) do
			local on = s.cvar == cvar
			db[graphicsKey[cvar] .. "On"], db[graphicsKey[cvar]] = on, on and tonumber(s.ours) or nil
		end
		ns.BumpSettings()
		if c.before == "ours" then
			s.Take()
			if cvars[s.cvar] ~= s.ours then return "not taken: " .. tostring(cvars[s.cvar]) end
		end
		local ok, err = pcall(ns.ResetAddon, c.reset == "settings")
		if not ok then return "error: " .. tostring(err) end
		if c.between == "fightends" then
			W.Fire("PLAYER_REGEN_ENABLED")
		elseif c.between == "look" then
			s.Take()
		end
		if c.read ~= "sameframe" then
			clock.RunWaiting(5)
			fight = c.read == "fightlogout"
			W.Fire("PLAYER_LOGOUT")
			clock.RunWaiting(5)
		end
		fight = false
		ns.Print = Print
		local now = cvars[s.cvar]
		return now == YOURS[s.cvar] and "yours" or now == s.ours and "ours" or "other " .. tostring(now)
	end,
	pins = {
		{ "", "yours" },
	},
})
Fresh()
print(("resetholdsmatrix %s: %d fails"):format(client, result.fails or 0))
