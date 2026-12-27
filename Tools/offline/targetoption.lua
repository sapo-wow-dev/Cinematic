-- Your target without its nameplate by one of the game's own options, the option named (B227, 2026-12-27):
--   python -I Tools/offline/many.py --clients targetoption
-- Every kind of target x its plate option x Always show nameplates x Only show names x its Respect box x the Target
-- line's answer x an instance, against this file's own table of who should be told what: ns.follow.TargetOption, the
-- page's Target line, /cine why. Then a new target with the page up, yourself, the dead, no plate at all.
-- "digest": what shows in game (each plate's bar and name, the game's settings) in each mix, for old code against new.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local cvars, now, cine, fight, place, group = {}, 1000, false, false, nil, false
local timers, W = {}, nil
local target, dead, noPlate = "nameplate1", false, false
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
local function R(u) return u == "target" and target or u == "party1" and "nameplate7" or u end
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
	IsInInstance = function() return place ~= nil, place and "party" or "none" end
	UnitExists = function(u) u = R(u) return u == "player" or U[u] ~= nil end
	UnitIsPlayer = function(u) u = R(u) return u == "player" or U[u] and U[u][3] or false end
	UnitIsFriend = function(_, u)
		u = R(u) return u == "player" or U[u] and U[u][2] or false end
	UnitCanAttack = function(_, u) u = R(u) return U[u] and not U[u][2] or false end
	UnitIsEnemy = function(_, u) u = R(u) return U[u] and U[u][4] == 2 or false end
	UnitPlayerControlled = function(u) u = R(u) return u == "player" or U[u] and U[u][3] or false end
	UnitIsDeadOrGhost = function() return dead end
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
C_NamePlate.GetNamePlates = function() local out = {} for _, p in pairs(noPlate and {} or plates) do out[#out + 1] = p end return out end
C_NamePlate.GetNamePlateForUnit = function(u) return not noPlate and plates[R(u)] or nil end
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


local KEYS = {}
for key, v in pairs(ns.DEFAULTS) do
	if type(key) == "string" and (key:find("^plate") or key:find("^name") or key:find("^handle") or key:find("^tabOn")) then KEYS[key] = v end
end
local digest = arg and arg[2] == "digest"
for _, entry in ipairs(digest and {} or ns.lazySettingsPages) do if entry.name == "Nameplates" then entry.Make("targetoption") end end
local P = ns.showPages and ns.showPages.Nameplates
local fails, cells = 0, 0
local function Check(name, ok, detail)
	cells = cells + 1
	if ok then return end
	fails = fails + 1
	if fails <= 15 then print("FAIL " .. client .. " " .. name .. ": " .. tostring(detail)) end
end
-- By hand: the target, its option, its Respect box.
local WHO = {
	{ "nameplate1", "nameplateShowEnemies", "followEnemyPlates", "Enemy nameplates" },
	{ "nameplate4", "nameplateShowEnemies", "followEnemyPlates", "Enemy nameplates" },
	{ "nameplate5", "nameplateShowEnemies", "followEnemyPlates", "Enemy nameplates" },
	{ "nameplate6", "nameplateShowFriendlyPlayers", "followFriendlyPlates", "Friendly player nameplates", player = true },
	{ "nameplate8", "nameplateShowFriendlyNPCs", "followFriendlyNPCs", "Friendly NPC nameplates" } }
local NAME_ONLY, ONLY = "nameplateShowOnlyNameForFriendlyPlayerUnits", "Only names on friendly player nameplates"
local function Setup(c)
	fight, cine, place, dead, noPlate = false, false, c.place, false, false
	target = c.who[1]
	Pass()
	Ship()
	SetCVar(c.who[2], c.on and "1" or "0")
	SetCVar("nameplateShowAll", c.always and "1" or "0")
	SetCVar(NAME_ONLY, c.nameOnly and "1" or "0")
	for key, v in pairs(KEYS) do ns.db[key] = v end
	ns.db.frameRules, ns.db.savedCVars, ns.db.cvarsLeftAlone, ns.db.cvarsBefore = {}, {}, {}, nil
	ns.db.handlePlates, ns.db.handleNames = true, true
	for _, box in ipairs({ "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs" }) do ns.db[box] = true end
	ns.db[c.who[3]] = c.box
	if not c.row then for key in pairs(KEYS) do if key:find("^plate.*YourTarget$") then ns.db[key] = false end end end
	ns.db.plateAlwaysYourTarget = c.row
	ns.BumpSettings()
	ns.follow.Changed()
	now = now + 20
	ns.plates.seen.at = nil
	cine = true
	Pass()
	W.Fire("PLAYER_TARGET_CHANGED")
	for u in pairs(U) do W.Fire("NAME_PLATE_UNIT_ADDED", u) end
	Pass()
end
local function Want(c, isFight)
	local friendly = c.who[1] == "nameplate6" or c.who[1] == "nameplate8"
	if not c.box or not c.row or c.place and friendly then return nil end
	if not c.on then return c.who[4], false end
	if not isFight and not c.always then return "Always show nameplates", false end
	if c.who.player and c.nameOnly then return ONLY, true end
end
local function Why()
	local mine
	for _, item in ipairs(ns.PlateItemsWhy()) do
		if item.key == "target-no-plate" or item.key == UnitGUID(target) then mine = item end
	end
	local _, all = ns.PlatesWhy()
	local function Find(reasons)
		for _, reason in ipairs(reasons or {}) do
			local name, state = reason.text:match("^The game's option (.+) is (%a+), so your target")
			if name then return name, state == "on", reason end
		end
		return nil
	end
	return mine, Find, all
end
local n = 0
for _, who in ipairs(WHO) do
	for bits = 0, 63 do
		local function Bit(i) return math.floor(bits / 2 ^ i) % 2 == 1 end
		local c = { who = who, on = Bit(0), always = Bit(1), nameOnly = Bit(2), box = Bit(3), row = Bit(4), place = Bit(5) and "Instances" or nil }
		Setup(c)
		n = n + 1
		local tag = ("%s on=%s always=%s nameOnly=%s box=%s row=%s place=%s"):format(who[1], tostring(c.on), tostring(c.always),
			tostring(c.nameOnly), tostring(c.box), tostring(c.row), tostring(c.place))
		if digest then
			local out = {}
			for i = 1, 8 do
				local u = "nameplate" .. i
				out[#out + 1] = ("%.2f/%.2f"):format(ns.PlateBodyLevel(u, plates[u]), ns.PlateNameLevel(u, plates[u]))
			end
			for name in pairs(SHIPPED) do out[#out + 1] = name .. "=" .. tostring(GetCVar(name)) end
			table.sort(out)
			print("D " .. tag .. " " .. table.concat(out, " "))
		else
			-- /cine why (its Always show nameplates too), then the page (that one has its own line at the top).
			local name, only = Want(c, false)
			local mine, Find, all = Why()
			local said, saidOnly = Find(mine and mine.reasons)
			Check(tag .. ", why", said == name and (not name or saidOnly == only), tostring(said) .. " for " .. tostring(name))
			Check(tag .. ", why's nameplates row", Find(all) == name, tostring((Find(all))))
			if name and mine then
				Check(tag .. ", why: first or right after 'only its name'", select(3, Find({ mine.reasons[1] })) ~= nil, mine.reasons[1].text)
				Check(tag .. ", why never also says it's kept up", (function()
					for _, r in ipairs(mine.reasons) do if r.text:find("keeps your target's plate up", 1, true) then return false end end
					return true
				end)(), "both")
				if only then Check(tag .. ", why: only its name", mine.status ~= "shown", mine.status) end
			end
			name, only = Want(c, true)
			P.Layout() P.Paint()
			local cell, reason = P.lineOf.target.cells.plates, P.page.targetReason
			Check(tag .. ", the line under Target", (reason:IsShown() and reason.words:GetText() or nil) == name,
				tostring(reason:IsShown() and reason.words:GetText()) .. " for " .. tostring(name))
			if name then Check(tag .. ", the Target cell", cell.full == (only and "Name only" or "Off in game"), cell.full)
			elseif c.row and not ns.follow.RowOff("plate", "YourTarget") then Check(tag .. ", the Target cell as ever", cell.full == "Always", cell.full) end
		end
	end
end
if digest then print(n .. " mixes") return end

-- The page up: a new target, no target, an option changed.
local reason = P.page.targetReason
local function Said() return reason:IsShown() and reason.words:GetText() or nil end
Setup({ who = WHO[5], on = false, always = true, nameOnly = false, box = true, row = true })
for _, up in ipairs({ P.content }) do up:Show() end
P.Layout()
Check("an NPC, its option off", Said() == "Friendly NPC nameplates", Said())
local was = target
ns.follow.SetGame("nameplateShowEnemies", true) -- (else every side is off, and the line says so with no target too)
ns.follow.Changed()
target = "none"
W.Fire("PLAYER_TARGET_CHANGED")
P.Layout()
Check("no target: nothing said", Said() == nil and P.lineOf.target.cells.plates.full == "Always", Said())
target = was
P.Layout()
ns.follow.SetGame("nameplateShowFriendlyNPCs", true)
ns.follow.Changed()
P.Layout()
Check("turned on in the game: gone", Said() == nil, Said())
ns.follow.SetGame("nameplateShowFriendlyNPCs", false)
ns.follow.Changed()
ns.db.handlePlates = false
P.Layout()
Check("the Nameplate column off: nothing said", Said() == nil, Said())
ns.db.handlePlates = true
dead = true
Check("the dead: never", ns.follow.TargetOption(true) == nil)
dead = false
target = "player"
Check("yourself: never", ns.follow.TargetOption(true) == nil)
noPlate = true
local mine = Why()
Check("yourself, no plate: not the crowd's doing", mine == nil, mine and mine.reasons[1].text)
target = "nameplate8"
Pass()
local item, Find = Why()
Check("no plate at all, its option off: the option, not the crowd", item and Find(item.reasons) == "Friendly NPC nameplates", item and item.reasons[1].text)
ns.follow.SetGame("nameplateShowFriendlyNPCs", true)
ns.follow.Changed()
Pass()
item, Find = Why()
Check("no plate, nothing off: the crowd, as before", item == nil or Find(item.reasons) == nil and item.reasons[1].text:find("about 40", 1, true) ~= nil,
	item and item.reasons[1].text)
print(("targetoption %s: %d cells, %d FAIL"):format(client, cells, fails))
if fails > 0 then os.exit(1) end
print("all passed")
-- luacheck: pop
