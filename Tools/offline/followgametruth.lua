-- The user's rule for the Respect Blizzard setting boxes, as a truth table
-- apart from the code (Tools/follow-game-logic-plan.md, fix card
-- Tools/audits/2026-12-15-follow-game-names.md):
--   python -I Tools/offline/run.py Tools/offline/followgametruth.lua [forever|retail] < /dev/null
-- Per kind of unit, the boxes ticked: the game's plate option on -> we show the
-- plate; plate off and name on -> the name alone, no bar; both off -> nothing.
-- Its OWN table of which game options each kind goes by (KIND below), not
-- follow.PLATES. Cells: every kind x plate x name x tab box x Names box
-- (follow.Shows), then the real plate pass for the units a stand-in has, x
-- Always Show x boxes x in a fight or not, CineMode on, and the user's three lines named.
-- Told when Shows is broken (the second run must fail). Written 2026-12-15.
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
-- THE ORACLE, by hand from the user's rule: kind -> the game's plate options (all on; any: one of) and name options (one on).
local KIND = {
	Enemies = { plate = { "nameplateShowEnemies" }, retailPlate = { "nameplateShowEnemyPlayers" }, name = { "UnitNameEnemyPlayerName" } },
	EnemyNPCs = { plate = { "nameplateShowEnemies" }, name = { "UnitNameHostleNPC", "UnitNameNPC" } },
	NeutralNPCs = { plate = { "nameplateShowEnemies" }, name = { "UnitNameNPC" } },
	EnemyMinions = { plate = { "nameplateShowEnemies" }, any = { "nameplateShowEnemyMinions", "nameplateShowEnemyPets",
		"nameplateShowEnemyGuardians", "nameplateShowEnemyTotems" }, name = { "UnitNameEnemyMinionName" } },
	EnemyMinor = { plate = { "nameplateShowEnemies", "nameplateShowEnemyMinus" }, name = { "UnitNameHostleNPC", "UnitNameNPC" } },
	NeutralMinor = { plate = { "nameplateShowEnemies", "nameplateShowEnemyMinus" }, name = { "UnitNameNPC" } },
	Friends = { plate = { "nameplateShowFriendlyPlayers" }, name = { "UnitNameFriendlyPlayerName" } },
	FriendlyMinions = { plate = { "nameplateShowFriendlyPlayers" }, any = { "nameplateShowFriendlyPlayerMinions",
		"nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" },
		name = { "UnitNameFriendlyMinionName" } },
	FriendlyNPCs = { plate = { "nameplateShowFriendlyNPCs" }, name = { "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName", "UnitNameNPC" } },
}
local ENEMY_KIND = { Enemies = true, EnemyNPCs = true, NeutralNPCs = true, EnemyMinions = true, EnemyMinor = true, NeutralMinor = true }
local function SetAll(list, value) for _, n in ipairs(list or {}) do SetCVar(n, value) end end
local function Truth(plateOn, nameOn, tabBox, namesBox)
	if not tabBox then return "plate" end -- (rows alone)
	if plateOn then return "plate" end
	if nameOn or not namesBox then return "name" end
	return "none"
end
local function Reset()
	for name, value in pairs(SHIPPED) do SetCVar(name, tostring(value)) end
	SetCVar("nameplateShowAll", "1")
end
local fails, cells, broken = 0, 0, false
local function Cell(name, ok, detail)
	cells = cells + 1
	if not ok then
		fails = fails + 1
		if fails <= 12 and not broken then print("FAIL " .. name .. (detail and (": " .. detail) or "")) end
	end
end
local function RunTable()
	for kind, spec in pairs(KIND) do
		for _, plateOn in ipairs({ true, false }) do
			for _, nameOn in ipairs({ true, false }) do
				for _, tabBox in ipairs({ true, false }) do
					for _, namesBox in ipairs({ true, false }) do
						Reset()
						local v = plateOn and "1" or "0"
						SetAll(spec.plate, v)
						SetAll(spec.any, "0")
						if spec.any then SetCVar(spec.any[1], v) end -- (one of the minion options is enough)
						if client == "retail" then SetAll(spec.retailPlate, v) end
						SetAll(spec.name, nameOn and "1" or "0")
						ns.db.followEnemyPlates = ENEMY_KIND[kind] and tabBox or false
						ns.db.followFriendlyPlates = not ENEMY_KIND[kind] and kind ~= "FriendlyNPCs" and tabBox or false
						ns.db.followFriendlyNPCs = kind == "FriendlyNPCs" and tabBox or false
						-- (Its own Names tab's box; the other two the other way, so a kind going by one of those fails.)
						local mine = ENEMY_KIND[kind] and "followEnemyNames" or kind == "FriendlyNPCs" and "followFriendlyNPCNames"
							or "followFriendlyNames"
						for _, box in ipairs({ "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }) do
							if box == mine then ns.db[box] = namesBox else ns.db[box] = not namesBox end
						end
						ns.follow.Changed()
						local want, got = Truth(plateOn, nameOn, tabBox, namesBox), ns.follow.Shows(kind)
						Cell(("%s: %s plate %s, name %s, tab box %s, Names box %s"):format(client, kind, plateOn and "on" or "off",
							nameOn and "on" or "off", tostring(tabBox), tostring(namesBox)), got == want,
							("shows %s, the rule says %s"):format(tostring(got), want))
					end
				end
			end
		end
	end
end
-- The game's NPC Names dropdown: what each choice lets show (the settings as the game writes them, All NPCs turning
-- the other three off), per row, x its tab's box. mixed: none of the five.
local DROPDOWN = {
	quest = { "1000", FriendlyNPCs = true },
	hostile = { "1100", HostileNPCs = true, FriendlyNPCs = true },
	interactive = { "1110", HostileNPCs = true, FriendlyNPCs = true, ServiceNPCs = true },
	all = { "0001", HostileNPCs = true, NeutralNPCs = true, FriendlyNPCs = true, ServiceNPCs = true },
	none = { "0000" },
	mixed = { "0110", HostileNPCs = true, FriendlyNPCs = true, ServiceNPCs = true },
}
local function RunDropdown()
	for choice, shows in pairs(DROPDOWN) do
		Reset()
		for i, cvar in ipairs({ "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameNPC" }) do
			SetCVar(cvar, shows[1]:sub(i, i))
		end
		for _, enemy in ipairs({ true, false }) do
			for _, npc in ipairs({ true, false }) do
				ns.db.followEnemyNames, ns.db.followFriendlyNPCNames, ns.db.followFriendlyNames = enemy, npc, true
				ns.follow.Changed()
				for row, box in pairs({ HostileNPCs = enemy, NeutralNPCs = enemy, FriendlyNPCs = npc, ServiceNPCs = npc }) do
					local want = box and not shows[row] or false
					Cell(("%s: NPC Names %s, enemy box %s, NPC box %s, %s"):format(client, choice, tostring(enemy), tostring(npc), row),
						ns.follow.HoldsName(row) == want, "held back should be " .. tostring(want))
				end
			end
		end
	end
end
-- The real plate pass.
local UNIT_KIND = { nameplate1 = "EnemyNPCs", nameplate2 = "EnemyNPCs", nameplate4 = "NeutralNPCs", nameplate5 = "Enemies" }
local function Levels(u) return ns.PlateBodyLevel(u, plates[u]), ns.PlateNameLevel(u, plates[u]) end
local function Setup(plateOn, nameOn, always, boxes)
	fight, cine = false, false
	Pass()
	Reset()
	local v = plateOn and "1" or "0"
	for _, kind in ipairs({ "EnemyNPCs", "NeutralNPCs", "Enemies" }) do
		SetAll(KIND[kind].plate, v)
		SetAll(KIND[kind].name, nameOn and "1" or "0")
	end
	if client == "retail" then SetCVar("nameplateShowEnemyPlayers", v) end
	SetCVar("nameplateShowAll", always and "1" or "0")
	for key, val in pairs(KEYS) do ns.db[key] = val end
	ns.db.nameAlwaysEnemies = false -- (Always to start with since 2026-12-27: this looks at a Names row with nothing ticked)
	ns.db.frameRules = {}
	ns.db.savedCVars, ns.db.cvarsLeftAlone, ns.db.cvarsBefore = {}, {}, nil
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs = boxes, boxes, boxes
	ns.db.followEnemyNames, ns.db.followFriendlyNames, ns.db.followFriendlyNPCNames = boxes, boxes, boxes
	ns.BumpSettings()
	ns.follow.Changed()
	now = now + 20
	ns.plates.seen.at = nil
	cine = true Pass() Added() Pass()
end
local function PassCells()
	for _, plateOn in ipairs({ true, false }) do
		for _, nameOn in ipairs({ true, false }) do
			for _, always in ipairs({ true, false }) do
				for _, boxes in ipairs({ true, false }) do
					for _, inFight in ipairs({ true, false }) do
						Setup(plateOn, nameOn, always, boxes)
						if inFight then Go(true) end
						local tag = ("%s: plate %s, name %s, Always Show %s, boxes %s, %s"):format(client, plateOn and "on" or "off",
							nameOn and "on" or "off", tostring(always), tostring(boxes), inFight and "in a fight" or "out of one")
						for u, kind in pairs(UNIT_KIND) do
							local bar, name = Levels(u)
							local shows = Truth(plateOn, nameOn, boxes, boxes)
							-- (Held back: no bar. "none": no name either. "name": the name alone in a fight; out of one a
							-- name comes as its row's own ticks say, so it is not read there.)
							if shows ~= "plate" then Cell(tag .. " " .. u .. " " .. kind .. " (" .. shows .. "): no bar", bar < 0.05, "bar " .. bar) end
							if shows == "none" then Cell(tag .. " " .. u .. " " .. kind .. ": nothing, no name", name < 0.05, "name " .. name) end
							-- (2026-12-16, the user: the name alone only where the kind's Names row keeps names up; here every
							-- Names row is empty, so none, and the Calm Timer's end and after it none either.)
							if shows == "name" and inFight and u == "nameplate1" then
								-- (Your target goes by its own rule: its name alone, whatever its kind's row says.)
								Cell(tag .. " " .. u .. " " .. kind .. ": your target's name alone", name > 0.5, "name " .. name)
							elseif shows == "name" and inFight then
								Cell(tag .. " " .. u .. " " .. kind .. ": no name (its Names row is empty)", name < 0.05, "name " .. name)
							end
							if shows == "plate" and inFight and always and u == "nameplate1" then
								Cell(tag .. " " .. u .. ": the plate", bar > 0.5, "bar " .. bar)
							end
						end
						Go(false)
					end
				end
			end
		end
	end
end
-- The user's three lines, named, on the target mob, boxes ticked.
local function Lines()
	for _, inFight in ipairs({ true, false }) do
		local when = inFight and "in a fight" or "out of one"
		Setup(true, false, true, true)
		if inFight then Go(true) end
		local bar = Levels("nameplate1")
		if inFight then Cell("nameplate on -> nameplate (" .. when .. ")", bar > 0.5, "bar " .. bar) end
		Go(false)
		Setup(false, true, true, true)
		ns.db.nameAlwaysYourTarget, ns.db.plateAlwaysYourTarget = true, true
		ns.BumpSettings()
		Pass()
		if inFight then Go(true) end
		local bar2, name2 = Levels("nameplate1")
		Cell("nameplate off, name on -> name, no bar (" .. when .. ")", bar2 < 0.05, "bar " .. bar2)
		if inFight then Cell("nameplate off, name on -> name (" .. when .. ")", name2 > 0.5, "name " .. name2) end
		-- (Your target, its Names row ticked: its name shows out of a fight too, whatever the game's "Target's name" says.)
		Cell("nameplate off, name on -> name, your target (" .. when .. ")", name2 > 0.5, "name " .. name2)
		Go(false)
		Setup(false, false, true, true)
		if inFight then Go(true) end
		local bar3, name3 = Levels("nameplate1")
		Cell("both off -> nothing (" .. when .. ")", bar3 < 0.05 and name3 < 0.05, ("bar %s name %s"):format(bar3, name3))
		Go(false)
	end
end

-- The same, the kinds' Names rows ticked for fights: the name alone, as the user's 2026-12-15 rule had it.
local function RowsTicked()
	for _, inFight in ipairs({ true, false }) do
		Setup(false, true, true, true)
		for _, key in ipairs({ "HostileNPCs", "NeutralNPCs", "Enemies" }) do ns.db["nameCombat" .. key] = true end
		ns.BumpSettings()
		if inFight then Go(true) end
		for u, kind in pairs(UNIT_KIND) do
			local bar, name = Levels(u)
			if inFight then Cell(("%s: Names rows ticked in fights, %s %s: the name alone"):format(client, u, kind), name > 0.5 and bar < 0.05, ("bar %s name %s"):format(bar, name)) end
		end
		Go(false)
	end
end

local bad = 0
for _, isBroken in ipairs({ false, true }) do
	broken = isBroken
	fails, cells = 0, 0
	local real, realHeld = ns.follow.Shows, ns.follow.TargetNameHeld
	if broken then
		-- (Shows broken: every kind a plate, and a target's name never held; the pass as before the fix.)
		ns.follow.Shows = function() return "plate" end
		ns.follow.TargetNameHeld = function() return true end
	end
	RunTable()
	RunDropdown()
	PassCells()
	Lines()
	RowsTicked()
	ns.follow.Shows, ns.follow.TargetNameHeld = real, realHeld
	local ok = broken and fails > 0 or not broken and fails == 0
	if not ok then bad = bad + 1 end
	print(("%s %s (%d cells, %d fail)"):format(ok and "PASS" or "FAIL", broken and "Shows broken: told" or "every cell", cells, fails))
end
print(bad == 0 and "ALL PASS" or bad .. " FAIL")
-- luacheck: pop
os.exit(bad == 0 and 0 or 1) -- luacheck: ignore 122
