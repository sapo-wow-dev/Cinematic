-- Pages that respect the player's own nameplate and name options (Respect
-- Blizzard setting, Plates/FollowGame.lua), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-13-follow-game-settings.md):
--   python -I Tools/offline/run.py Tools/offline/followgamematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/followgamematrix.lua forever --base <ref>
-- The default settings, the real plate pass and held settings, on a stand-in
-- game with Forever's shipped settings; plate settings refused in a fight.
-- Units: your target (a hostile mob 35 yd off), a mob 45 yd off, one 10 yd
-- off, a neutral one, an enemy player 20 yd off, a stranger, a group member,
-- a vendor. What each one's plate shows: BAR, n (just its name), - (up, but
-- nothing on it), . (no plate).
-- boxes ticked: all (a new player), none (one from before: must be as the old
-- code has it), enemy or friendly (that tab's alone, the Names page's too).
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local cvars, now, cine, fight, place, group = {}, 1000, false, false, nil, false
local timers, W = {}, nil
-- Forever's shipped settings (Tools/engine/api/forever-cvars.txt, 2026-12).
local SHIPPED = { nameplateShowAll = 1, nameplateShowEnemies = 0, nameplateShowEnemyGuardians = 0,
	nameplateShowEnemyMinions = 0, nameplateShowEnemyMinus = 0, nameplateShowEnemyPets = 0, nameplateShowEnemyTotems = 0,
	nameplateShowFriendlyNPCs = 0, nameplateShowFriendlyPlayerGuardians = 0, nameplateShowFriendlyPlayerMinions = 0,
	nameplateShowFriendlyPlayerPets = 0, nameplateShowFriendlyPlayers = 0, nameplateShowFriendlyPlayerTotems = 0,
	nameplateShowOnlyNameForFriendlyPlayerUnits = 0, UnitNameEnemyGuardianName = 1, UnitNameEnemyMinionName = 1,
	UnitNameEnemyPetName = 1, UnitNameEnemyPlayerName = 1, UnitNameEnemyTotemName = 1, UnitNameFocused = 1,
	UnitNameFriendlyGuardianName = 1, UnitNameFriendlyMinionName = 1, UnitNameFriendlyPetName = 1,
	UnitNameFriendlyPlayerName = 1, UnitNameFriendlySpecialNPCName = 1, UnitNameFriendlyTotemName = 1,
	UnitNameHostleNPC = 1, UnitNameInteractiveNPC = 1, UnitNameNonCombatCreatureName = 0, UnitNameNPC = 0, UnitNameOwn = 0,
	UnitNamePlayerGuild = 1 }
if client == "retail" then SHIPPED.nameplateShowEnemyPlayers = 1 end
local function Ship() for name, value in pairs(SHIPPED) do cvars[name:lower()] = tostring(value) end end
Ship()
-- unit: kind, friendly, player, reaction, near yards
local U = {
	nameplate1 = { "target mob", false, false, 2, 35 }, nameplate2 = { "mob far", false, false, 2, 45 },
	nameplate3 = { "mob near", false, false, 2, 10 }, nameplate4 = { "neutral", false, false, 4, 40 },
	nameplate5 = { "enemy player", false, true, 2, 40 }, nameplate6 = { "stranger", true, true, 5, 20 },
	nameplate7 = { "group member", true, true, 5, 20 }, nameplate8 = { "vendor", true, false, 5, 10 } }
local function R(u) return u == "target" and "nameplate1" or u == "party1" and "nameplate7" or u end
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
	W = w
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(n)
		local key = n:lower()
		if cvars[key] ~= nil then return cvars[key] end
		-- (One this client hasn't got: nil, as the game says. Retail's enemy players one aside.)
		if key:find("^nameplateshow") or key:find("^unitname") then return nil end
		return gameGet(n)
	end
	C_CVar.SetCVar = function(n, v)
		if fight and n:find("^nameplate") then return end
		local was = cvars[n:lower()] cvars[n:lower()] = tostring(v)
		if was ~= tostring(v) then W.Fire("CVAR_UPDATE", n, tostring(v)) end
	end
	GetCVar = C_CVar.GetCVar
	SetCVar = function(n, v) return C_CVar.SetCVar(n, v) end
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	IsInGroup = function() return group end
	IsInInstance = function() return false, "none" end
	UnitExists = function(u) u = R(u) return u == "player" or U[u] ~= nil end
	UnitIsPlayer = function(u) u = R(u) return u == "player" or U[u] and U[u][3] or false end
	UnitIsFriend = function(_, u)
		u = R(u) return u == "player" or U[u] and U[u][2] or false end
	UnitCanAttack = function(_, u) u = R(u) return U[u] and not U[u][2] or false end
	UnitIsEnemy = function(_, u) u = R(u) return U[u] and U[u][4] == 2 or false end
	UnitPlayerControlled = function(u) u = R(u) return u == "player" or U[u] and U[u][3] or false end
	UnitIsDeadOrGhost = function() return false end
	UnitReaction = function(u) u = R(u) return U[u] and U[u][4] or 5 end
	UnitClassification = function() return "normal" end
	UnitGUID = function(u) u = R(u) return (u == "player" or U[u] and U[u][3]) and "Player-1-" .. u or "Creature-0-0-0-0-" .. tostring(u) end
	UnitInParty = function(u) return group and R(u) == "nameplate7" end
	UnitPlayerOrPetInParty = UnitInParty
	UnitPlayerOrPetInRaid = function() return false end
	UnitInRaid = function() return nil end
	UnitIsUnit = function(a, b) return R(a) == R(b) end
	UnitIsPVP = function() return false end
end)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
ns.PlateSuffix = function() return place end
ns.GetPlaceType = function() return place and "dungeon" or nil end
ns.InGroup = function() return group end
ns.UnitWithinYards = function(u, y) return U[R(u)] and U[R(u)][5] <= y or false end
ns.IsPvPFlagged = function() return false end
ns.IsRecentAlly = function() return false end
ns.RecentAllyHere = function() return false end
local match = { nameplate8 = true }
ns.PlateServiceMatch = function(_, u) return match[u] or false, false end
local plates = {}
for u in pairs(U) do
	local p = CreateFrame("Frame") p.UnitFrame = CreateFrame("Frame")
	p.UnitFrame.unit, p.namePlateUnitToken = u, u plates[u] = p
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function() return {} end
C_NamePlate.GetNamePlateForUnit = function(u) return plates[R(u)] end
local function Pass()
	for _ = 1, 16 do
		now = now + 0.5
		local due = timers timers = {}
		for _, fn in ipairs(due) do fn() end
		ns.UpdatePlates(cine, 0.5)
		local f = ns.plates.nearFrame
		local up = f and f.GetScript and f:GetScript("OnUpdate")
		if up and cine then local ok, e = pcall(up, f, 0.5) if not ok then error(e) end end
		if cine ~= ns.lastCinematic then ns.lastCinematic = cine ns.plates.FriendsYours(cine) end
	end
end
local function On(n) return GetCVar(n) == "1" end
local function Has(u)
	local t = U[u]
	if not (On("nameplateShowAll") or fight) then return false end
	if not t[2] then return On("nameplateShowEnemies") end
	if t[3] then return On("nameplateShowFriendlyPlayers") end
	return On("nameplateShowFriendlyNPCs")
end

-- (One letter group a unit: the target, far, near, neutral, enemy player, stranger, group member, vendor.)
local function Read()
	local out = {}
	for i = 1, 8 do
		local u = "nameplate" .. i
		local s = "."
		if Has(u) then
			if not ns.plates.FRIEND_PLAYER_CVARS.active and not cine and not fight then s = "BAR"
			else
				local bar, name = ns.PlateBodyLevel(u, plates[u]) > 0.5, ns.PlateNameLevel(u, plates[u]) > 0.5
				s = bar and "BAR" or name and "n" or "-"
			end
		end
		out[#out + 1] = s
	end
	return table.concat(out, " ")
end

local KEYS = {}
for key, v in pairs(ns.DEFAULTS) do
	if type(key) == "string" and (key:find("^plate") or key:find("^name") or key:find("^handle") or key:find("^tabOn")) then
		KEYS[key] = v
	end
end
local OWN = {
	off = {},
	namesoff = { UnitNameHostleNPC = 0, UnitNameEnemyPlayerName = 0, UnitNameInteractiveNPC = 0, UnitNameFriendlyPlayerName = 0 },
	enemies = { nameplateShowEnemies = 1 },
	fights = { nameplateShowEnemies = 1, nameplateShowAll = 0 },
	friends = { nameplateShowFriendlyPlayers = 1 },
	all = { nameplateShowEnemies = 1, nameplateShowFriendlyPlayers = 1, nameplateShowFriendlyNPCs = 1 },
}
local function Go(isFight)
	if isFight then ns.ShowPlatesNow() end
	fight = isFight
	W.Fire(isFight and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	ns.factsGen = (ns.factsGen or 0) + 1
	Pass()
end
local function Added() for u in pairs(U) do if Has(u) then W.Fire("NAME_PLATE_UNIT_ADDED", u) end end end
local function Reset(c)
	fight, cine, group, place = false, false, false, nil
	Pass()
	for key, v in pairs(KEYS) do ns.db[key] = v end
	ns.db.frameRules = {}
	ns.db.calmTime, ns.db.questVision, ns.db.duelPlates, ns.db.plateNearYards = 0, false, false, 30
	-- (With a distance the nearby line has the Always, not the two kinds: as ns.KindsIntoNearby leaves it, 2026-12-29.)
	ns.db.plateAlwaysNearbyEnemies = true
	for _, key in ipairs({ "plateAlwaysEnemies", "plateAlwaysEnemyNPCs", "plateNearWasPlayers", "plateNearWasMobs" }) do ns.db[key] = false end
	ns.db.savedCVars, ns.db.cvarsLeftAlone, ns.db.cvarsBefore, ns.db.cvarsOursChars = {}, {}, nil, nil
	if ns.chardb then ns.chardb.cvarsOurs = nil end
	ns.db.cvarsOurs = nil
	for name, value in pairs(SHIPPED) do SetCVar(name, tostring(OWN[c.own][name] or value)) end
	for name, value in pairs(OWN[c.own]) do SetCVar(name, tostring(value)) end
	ns.db.followEnemyPlates = c.boxes == "all" or c.boxes == "enemy"
	ns.db.followFriendlyPlates = c.boxes == "all" or c.boxes == "friendly"
	ns.db.followFriendlyNPCs = c.boxes == "all" or c.boxes == "friendly" -- (the Friendly NPCs tab's box goes with it: same cells)
	-- (The Names page's three boxes together: the same cells as its one box's, the base's key, gave.)
	for _, box in ipairs({ "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }) do ns.db[box] = c.boxes ~= "none" end
	if ns.BumpSettings then ns.BumpSettings() end
	group = c.group == "yes"
	place = c.place == "dungeon" and "Instances" or nil
	now = now + 20
	W.Fire("GROUP_ROSTER_UPDATE")
	ns.factsGen = (ns.factsGen or 0) + 1
	ns.plates.seen.at = nil
	Pass()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "follow-game-settings",
	fixed = { client = client },
	dims = {
		{ "boxes", { "all", "none", "enemy", "friendly" } },
		{ "own", { "off", "namesoff", "enemies", "fights", "friends", "all" } },
		{ "place", { "world", "dungeon" } },
		{ "group", { "no", "yes" } },
	},
	cell = function(c)
		Reset(c)
		local seen = { "out [" .. Read() .. "]" }
		cine = true Pass() Added() Pass()
		seen[#seen + 1] = "cine [" .. Read() .. "]"
		Go(true)
		seen[#seen + 1] = "fight [" .. Read() .. "]"
		cine = false Pass()
		seen[#seen + 1] = "left [" .. Read() .. "]" -- (CineMode left in the fight)
		Go(false)
		Pass()
		local own = {}
		for name, value in pairs(OWN[c.own]) do if GetCVar(name) ~= tostring(value) then own[#own + 1] = name end end
		if OWN[c.own].nameplateShowEnemies == nil and GetCVar("nameplateShowEnemies") ~= "0" then
			own[#own + 1] = "nameplateShowEnemies"
		end
		seen[#seen + 1] = #own == 0 and "yours back" or "NOT back: " .. table.concat(own, ",")
		return table.concat(seen, ", ")
	end,
	-- The rule, said again apart from the code: a ticked box's rows show only
	-- what your own options show; names stand in for bars you have off, in fights.
	expect = function(c)
		local E, F, N = c.boxes == "all" or c.boxes == "enemy", c.boxes == "all" or c.boxes == "friendly", c.boxes ~= "none"
		local enemies = c.own == "enemies" or c.own == "fights" or c.own == "all"
		local always, names = c.own ~= "fights", c.own ~= "namesoff"
		local friends, vendors = c.own == "friends" or c.own == "all", c.own == "all"
		local grouped, dungeon = c.group == "yes", c.place == "dungeon"
		local ALL, NONE = "BAR BAR BAR BAR BAR", ". . . . ."
		local out = (enemies and always and ALL or NONE) .. " "
			.. ((friends or not F and grouped and always and not dungeon) and "BAR BAR " or ". . ") .. (vendors and "BAR" or ".")
		local cine, fight, left
		-- (Your target, a hostile mob, in CineMode with its kind held back: its name alone when the game's name option for
		-- it is on, the rule 2026-12-15 (follow.Shows, "your target goes by its kind"); the others are far or near ones
		-- CineMode hides. Was "-" for it here until 2026-12-16: this pin hadn't followed the rule.)
		local mine = names and not dungeon and "n" or "-"
		-- (The enemy player's name too, Always to start with since 2026-12-27: the user.)
		local TARGETUP = mine .. " - - - " .. mine
		if not E or enemies then
			cine = always and (dungeon and "BAR - BAR - -" or "BAR - BAR - BAR")
				or (dungeon and NONE or E and TARGETUP or "BAR - BAR - BAR")
			fight, left = "BAR BAR BAR BAR " .. ((names or not N) and not dungeon and "n" or "-"), ALL
		else
			-- (A held back kind's name alone, in a fight, the Calm Timer's end and after it: only where its Names row keeps names up
			-- (2026-12-16, the user), and these rows have nothing ticked there: just your target's and the enemy player's, as in CineMode.)
			cine = dungeon and NONE or TARGETUP
			fight = cine
			left = dungeon and NONE or "- - - - " .. mine
		end
		local here, after, hereFight = " . . .", " . . .", " . . ."
		if not dungeon then
			local bar, name = grouped and (friends or not F), names or not N
			local up = friends or grouped and (name or not F)
			here = (up and " - " .. (bar and "BAR" or grouped and "n" or "-") or " . .") .. (name and " n" or " -")
			-- (2026-12-16: Friendly players' and vendors' name alone in a fight, only where their Names rows keep names up: not these.)
			hereFight = (up and " - " .. (bar and "BAR" or grouped and "n" or "-") or " . .") .. (name and " n" or " -")
			-- (2026-12-15, the user's rule: a kind held back whose game name option is on shows its name alone, follow.Shows.
			-- Friendly players': UnitNameFriendlyPlayerName, vendors': UnitNameFriendlySpecialNPCName, on in every setup here.)
			after = (up and ((friends or not F) and " BAR BAR" or " - -") or " . .")
				.. ((vendors or not F) and " BAR" or " -")
		end
		return ("out [%s], cine [%s%s], fight [%s%s], left [%s%s], yours back"):format(out, cine, here, fight, hereFight, left, after)
	end,
})
-- luacheck: pop
