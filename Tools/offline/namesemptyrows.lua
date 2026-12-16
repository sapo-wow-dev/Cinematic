-- REPRO (2026-12-16): a neutral mob near you in CineMode, out of a fight, the Respect Blizzard boxes ticked, every Names
-- row empty (All names Always ticked as shipped): does a name show, ours on a plate or the game's own?
--   python -I Tools/offline/run.py Tools/offline/namesemptyrows.lua [forever|retail] < /dev/null
-- Prints one line per setup: the plate's bar and name levels (what we draw) and the game's name settings as they stand
-- once the pass has run (what the game would draw over a unit with no plate).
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
local KEYS = {}
for key, v in pairs(ns.DEFAULTS) do
	if type(key) == "string" and (key:find("^plate") or key:find("^name") or key:find("^handle") or key:find("^tabOn")) then KEYS[key] = v end
end
local function Added() for u in pairs(U) do if Has(u) then W.Fire("NAME_PLATE_UNIT_ADDED", u) end end end
local function Go(isFight)
	if isFight then ns.ShowPlatesNow() end
	fight = isFight
	W.Fire(isFight and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	ns.factsGen = (ns.factsGen or 0) + 1
	Pass()
end
local PREFIXES = { "nameAlways", "nameGroup", "nameCombat", "nameCombatPvP", "nameKeep", "nameInCities", "nameInInstances",
	"nameInPvP", "nameInBGs", "nameTargetEnemy", "nameTargetFriendly" }
local function Levels(u) return ns.PlateBodyLevel(u, plates[u]), ns.PlateNameLevel(u, plates[u]) end
local function Setup(plateOn, nameOn, boxes, targetAlways)
	fight, cine = false, false
	Pass()
	for name, value in pairs(SHIPPED) do SetCVar(name, tostring(value)) end
	local v = plateOn and "1" or "0"
	SetCVar("nameplateShowEnemies", v)
	if client == "retail" then SetCVar("nameplateShowEnemyPlayers", v) end
	local n = nameOn and "1" or "0"
	SetCVar("UnitNameNPC", n) SetCVar("UnitNameHostleNPC", n)
	SetCVar("nameplateShowAll", "1")
	for key, val in pairs(KEYS) do ns.db[key] = val end
	ns.db.frameRules = {}
	for _, group in ipairs(ns.NAME_GROUPS) do
		for _, key in ipairs(group.keys) do
			for _, prefix in ipairs(PREFIXES) do ns.db[prefix .. key] = false end
		end
	end
	ns.db.nameAlwaysAllNames = true
	ns.db.nameAlwaysYourTarget = targetAlways
	ns.db.savedCVars, ns.db.cvarsLeftAlone, ns.db.cvarsBefore = {}, {}, nil
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs = boxes, boxes, boxes
	ns.db.followEnemyNames, ns.db.followFriendlyNames, ns.db.followFriendlyNPCNames = boxes, boxes, boxes
	ns.BumpSettings()
	ns.follow.Changed()
	now = now + 20
	ns.plates.seen.at = nil
	cine = true Pass() Added() Pass()
	ns.cvarsSeen.at = -math.huge ns.UpdateCVars(true) Pass()
end
-- (No setup given, as the prerelease run asks: the reported one, boxes ticked, the game's plates off and its names on, Target Always
-- ticked: "1011". It printed nothing, exit 0, before: the loop below only prints the one id asked for.)
local only = arg and arg[2] or "1011" -- (one setup a process: the sets hold settings between setups, so each is read fresh) "boxes,plate,name,target" as 1/0
for _, boxes in ipairs({ true, false }) do
	for _, plateOn in ipairs({ true, false }) do
		for _, nameOn in ipairs({ true, false }) do
			for _, targetAlways in ipairs({ true, false }) do
				local id = ("%d%d%d%d"):format(boxes and 1 or 0, plateOn and 1 or 0, nameOn and 1 or 0, targetAlways and 1 or 0)
				if only == id then
					Setup(plateOn, nameOn, boxes, targetAlways)
					if arg and arg[3] == "fight" then Go(true) end
					if arg and arg[3] == "calm" then Go(true) Go(false) end
					local nb, nn = Levels("nameplate4")
					local tb, tn = Levels("nameplate1")
					local rb, rn = Levels("nameplate3") local fb, fn = Levels("nameplate2")
					print(("boxes %-5s game plate %-3s name %-3s | Target Always %-5s | neutral(not target): bar %.2f name %.2f | target mob: bar %.2f name %.2f | near mob (10yd): bar %.2f name %.2f, far mob: bar %.2f name %.2f | game UnitNameNPC=%s UnitNameHostleNPC=%s")
						:format(tostring(boxes), plateOn and "on" or "off", nameOn and "on" or "off", tostring(targetAlways), nb, nn, tb, tn, rb, rn, fb, fn,
						tostring(GetCVar("UnitNameNPC")), tostring(GetCVar("UnitNameHostleNPC"))))
					-- The rule (the user, 2026-12-16): every Names row empty, nothing but your target shows a name, in a fight or
					-- the Calm Timer too; the game's NPC names were switched off by CineMode as well.
					local ok = nn < 0.05 and rn < 0.05 and fn < 0.05
					print((ok and "PASS" or "FAIL") .. " no name for a mob that isn't your target, rows empty")
					os.exit(ok and 0 or 1) -- luacheck: ignore 122
				end
			end
		end
	end
end
-- luacheck: pop
