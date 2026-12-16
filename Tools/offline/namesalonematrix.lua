-- Names with the Nameplates page off (Effects.lua ns.NamesAlone), every state
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-names-without-nameplates.md):
--   python -I Tools/offline/run.py Tools/offline/namesalonematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/namesalonematrix.lua forever --base <ref>
-- Two hostile NPCs, one your target; every Nameplates row unticked, the Names
-- page's Target row Always (or no row, or All names off). The real plate pass
-- and held settings on a stand-in game; plate settings refused in a fight.
-- Each cell, after each step: the game's enemy plates setting, then what the
-- target's plate and the other's show: bar, name, bar+name, or nothing (-);
-- no plate at all with the setting off.
-- The rule: with Nameplates off, names show in CineMode away from dungeons
-- as the Names page says, and a bar only where your own game option shows it;
-- Names off, or no row showing names on plates: the game's own, untouched.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ENEMIES = "nameplateShowEnemies"
local cvars, now, cine, fight, place = {}, 1000, false, false, nil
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
		if fight and name:find("^nameplate") then return end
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
	local MOBS = { target = true, nameplate1 = true, nameplate2 = true }
	UnitExists = function(unit) return MOBS[unit] or unit == "player" end
	UnitIsPlayer = function(unit) return unit == "player" end
	UnitIsFriend = function(_, unit) return unit == "player" end
	UnitCanAttack = function(_, unit) return MOBS[unit] or false end
	UnitIsEnemy = UnitCanAttack
	UnitPlayerControlled = function(unit) return unit == "player" end
	UnitIsDeadOrGhost = function() return false end
	UnitReaction = function(unit) return MOBS[unit] and 2 or 5 end
	UnitClassification = function() return "normal" end
	UnitGUID = function(unit) return unit == "player" and "Player-1-1" or "Creature-0-0-0-0-" .. tostring(unit) end
	UnitIsUnit = function(a, b)
		if a == "target" then a = "nameplate1" end
		if b == "target" then b = "nameplate1" end
		return a == b
	end
end)
-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
ns.PlateSuffix = function() return place end
ns.GetPlaceType = function() return place and "dungeon" or nil end
local plates = {}
for i = 1, 2 do
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame")
	plate.UnitFrame.unit, plate.namePlateUnitToken = "nameplate" .. i, "nameplate" .. i
	plates["nameplate" .. i] = plate
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function() return {} end
C_NamePlate.GetNamePlateForUnit = function(unit) return plates[unit == "target" and "nameplate1" or unit] end

local function Pass()
	for _ = 1, 16 do
		now = now + 0.5
		local due = timers
		timers = {}
		for _, fn in ipairs(due) do fn() end
		ns.UpdatePlates(cine, 0.5)
		if cine ~= ns.lastCinematic then
			ns.lastCinematic = cine
			ns.plates.FriendsYours(cine)
		end
	end
end
local function Read()
	if cvars[ENEMIES] ~= "1" then return "0" end
	-- (The page off and names not on their own: plates are the game's, whole.)
	if not (ns.db.handlePlates or ns.plates.alone) then return "1 bar bar" end
	local out = { "1" }
	for i = 1, 2 do
		local unit = "nameplate" .. i
		local bar = ns.PlateBodyLevel(unit, plates[unit]) > 0.5
		local name = ns.PlateNameLevel(unit, plates[unit]) > 0.5
		out[#out + 1] = bar and (name and "bar+name" or "bar") or name and "name" or "-"
	end
	return table.concat(out, " ")
end
-- Every plates and names row's ticks, unticked.
local ROWS = {}
for _, list in ipairs({ ns.PLATE_KINDS, ns.PLATE_UNIT_ROWS, { "PartMarker" } }) do
	for _, row in ipairs(list) do ROWS[#ROWS + 1] = "^plate%u.*" .. row .. "$" end
end
for _, group in ipairs(ns.NAME_GROUPS) do
	for _, row in ipairs(group.keys) do ROWS[#ROWS + 1] = "^name%u.*" .. row .. "$" end
end
local TICKS = {}
for key, value in pairs(ns.db) do
	if type(key) == "string" and type(value) == "boolean" and not key:find("Part%u%l+%u") then
		for _, pattern in ipairs(ROWS) do
			if key:find(pattern) then TICKS[#TICKS + 1] = key break end
		end
	end
end

local function Reset(c)
	fight, cine, place = false, false, nil
	ns.db.handlePlates = true
	ns.db.calmTime = 0
	Pass()
	for _, key in ipairs(TICKS) do ns.db[key] = false end
	ns.db.frameRules = {}
	ns.db.nameAlwaysYourTarget = c.rows ~= "none"
	ns.db.namesAlone = c.rows ~= "marked" -- (the mark for those from before: Migrations.lua)
	ns.db.nameAlwaysAllNames = c.rows ~= "allnamesoff"
	ns.db.questVision = false
	ns.db.cvarsLeftAlone, ns.db.savedCVars = {}, {}
	SetCVar("nameplateShowAll", "1")
	SetCVar(ENEMIES, c.own == "on" and "1" or "0")
	ns.db.handlePlates, ns.db.handleNames = c.plates == "on", c.names == "on"
	if ns.BumpSettings then ns.BumpSettings() end
	place = c.place == "dungeon" and "Instances" or nil
	Pass()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "names-alone",
	fixed = { client = client },
	dims = {
		{ "plates", { "on", "off" } },
		{ "names", { "on", "off" } },
		{ "rows", { "target", "none", "allnamesoff", "marked" } },
		{ "own", { "on", "off" } },
		{ "place", { "world", "dungeon" } },
		{ "way", { "out", "fight", "endinfight", "cross", "platesflip", "namesoff", "namesofffight", "rowofffight" } },
	},
	cell = function(c)
		Reset(c)
		cine = true
		Pass()
		local seen = { "cine " .. Read() }
		if c.way:find("fight") then
			ns.ShowPlatesNow()
			fight = true
			W.Fire("PLAYER_REGEN_DISABLED")
			Pass()
			if c.way == "endinfight" then cine = false end
			if c.way == "namesofffight" then ns.db.handleNames = false end
			if c.way == "rowofffight" then ns.db.nameAlwaysYourTarget = false end
			if ns.BumpSettings then ns.BumpSettings() end
			Pass()
			seen[#seen + 1] = "mid " .. Read()
			fight = false
			W.Fire("PLAYER_REGEN_ENABLED")
		elseif c.way ~= "out" then
			if c.way == "cross" then place = not place and "Instances" or nil end
			if c.way == "platesflip" then ns.db.handlePlates = not ns.db.handlePlates end
			if c.way == "namesoff" then ns.db.handleNames = false end
			if ns.BumpSettings then ns.BumpSettings() end
			Pass()
			seen[#seen + 1] = "mid " .. Read()
		end
		cine = false
		Pass()
		seen[#seen + 1] = "end " .. Read()
		return table.concat(seen, ", ")
	end,
	expect = function(c)
		local own = c.own == "on"
		local yours = own and "1 bar bar" or "0"
		-- In CineMode, with the pages as given, here.
		local function Cine(platesOn, namesOn, dungeon, fighting)
			local target = namesOn and c.rows == "target"
			if platesOn then
				-- (As before this fix: with Nameplates on, the Names page's own
				-- switch off doesn't take the names off the plates. The user's
				-- call, in the fix card; pinned as it is.)
				target = c.rows == "target" or c.rows == "marked"
				if dungeon then return fighting and "1 - -" or "0" end -- (every plate faded out: switched off)
				return target and "1 name -" or "1 - -"
			end
			if dungeon or not target then return yours end
			return own and "1 bar+name bar" or "1 name -"
		end
		local on, names, dungeon = c.plates == "on", c.names == "on", c.place == "dungeon"
		local mid
		if c.way == "fight" then mid = Cine(on, names, dungeon, true)
		elseif c.way == "endinfight" then
			-- (Plates kept on can't be let go in a fight: with Nameplates on
			-- they show whole, as before; on their own, names' stay bare.)
			local held = on or (names and c.rows == "target" and not dungeon)
			mid = on and "1 bar bar" or held and (own and "1 bar bar" or "1 - -") or yours
		elseif c.way == "namesofffight" or c.way == "rowofffight" then
			-- (On their own, in a fight: still held, so no bar you have off shows.)
			local held = not on and names and c.rows == "target" and not dungeon
			mid = held and (own and "1 bar bar" or "1 - -") or on and dungeon and "1 - -"
				or on and c.way == "namesofffight" and Cine(on, false, dungeon, true) or on and "1 - -" or yours
		elseif c.way == "cross" then mid = Cine(on, names, not dungeon)
		elseif c.way == "platesflip" then mid = Cine(not on, names, dungeon)
		elseif c.way == "namesoff" then mid = Cine(on, false, dungeon) end
		return "cine " .. Cine(on, names, dungeon) .. (mid and ", mid " .. mid or "") .. ", end " .. yours
	end,
})

-- The update (Migrations.lua's ns.NamesAloneKeep): nothing changes for those
-- with Nameplates off and Names on; everyone else's untouched.
if ns.NamesAloneKeep then
	local fails = 0
	local function Check(ok, text)
		if not ok then fails = fails + 1 end
		print((ok and "PASS " or "FAIL ") .. "update: " .. text)
	end
	local raw = ns.RawProfileBase
	local subtle
	for _, name in ipairs({ "Subtle" }) do
		local base = raw(name)
		if base.handlePlates == false and base.handleNames == false then subtle = name end
	end
	Check(subtle ~= nil, "Subtle's base has both pages off (what the next checks rest on)")
	local function Off() return { handlePlates = false } end
	local db = { handlePlates = false, handleNames = true, profile = "a",
		profiles = { a = Off(), b = {}, c = { handleNames = false, handlePlates = false }, d = { settings = Off() },
			Subtle = { handleNames = true } },
		profileResetPoints = { a = Off(), Subtle = { handleNames = true } },
		profileBackups = { a = { { settings = Off() }, { settings = {} } }, Subtle = { { settings = { handlePlates = false,
			handleNames = false } } } },
		deletedProfiles = { { backups = { { settings = Off() } } } } }
	ns.NamesAloneKeep(db)
	Check(db.namesAlone == false and db.handleNames == true, "live settings marked, Names left on")
	Check(db.profiles.a.namesAlone == false and db.profiles.a.handleNames == nil
		and db.profiles.d.settings.namesAlone == false, "saved profiles marked, Names left as it was")
	Check(db.profiles.Subtle.namesAlone == false and db.profileResetPoints.Subtle.namesAlone == false,
		"Names turned on over a base with both off: marked too")
	Check(db.profiles.b.namesAlone == nil and db.profiles.c.namesAlone == nil, "Nameplates on, or Names off: not marked")
	Check(db.profileResetPoints.a.namesAlone == false and db.profileBackups.a[1].settings.namesAlone == false
		and db.profileBackups.a[2].settings.namesAlone == nil and db.profileBackups.Subtle[1].settings.namesAlone == nil
		and db.deletedProfiles[1].backups[1].settings.namesAlone == false, "reset points, backups and deleted profiles")
	-- A shared code: one from before is marked, one from now isn't.
	local was = { plates = ns.db.handlePlates, names = ns.db.handleNames, alone = ns.db.namesAlone }
	ns.db.handlePlates, ns.db.handleNames, ns.db.namesAlone = false, true, true
	local code = ns.ExportProfile and ns.ExportProfile(ns.ActiveProfile(), true)
	local now = code and ns.ReadSharedProfile(code)
	Check(now and now.settings.handlePlates == false and now.settings.namesAlone == nil, "a code from now: names show")
	local import = ns.NamesAloneOffForImport
	local asked
	ns.NamesAloneOffForImport = function(...) asked = true return import(...) end
	ns.ReadSharedProfile(code or "")
	Check(not asked, "a code from now isn't asked")
	ns.NamesAloneOffForImport = import
	local function Read(since, settings)
		return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
			defaultsSince = since, settings = settings })).settings.namesAlone
	end
	Check(Read(20261213, Off()) == false, "a code from before: marked")
	Check(Read(20261213, { handlePlates = false, handleNames = false }) == nil, "...one with Names off: not")
	Check(Read(20261214, Off()) == nil, "a code with today's number: not")
	ns.db.handlePlates, ns.db.handleNames, ns.db.namesAlone = was.plates, was.names, was.alone
	if fails > 0 then print(fails .. " FAIL in the update") end
end
-- luacheck: pop
