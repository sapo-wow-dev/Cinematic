-- /cine debug dungeonplates: do the Nameplates page's "Friendly plates in
-- dungeons and raids" choices (plateInstance<kind>), all set to Hidden, keep
-- friendly plates off in a dungeon? A player's report (2026-12-08): grouped in
-- dungeons, every friendly plate showed, with all three on Hidden. Code read:
-- Hidden holds the game's settings off only in CineMode (UpdateLockedPlates);
-- out of it FriendPlayersHere holds friendly players' plates ON by the Friends
-- row's hidden Dungeons default (plateInInstancesFriends), and a Grouped tick
-- (plateGroup<kind>) overrides Hidden in CineMode while grouped.
-- A kit test (Dev/TestKit.lua), hands off, run anywhere in the open world out
-- of a fight. The dungeon is simulated (the place readers answer "dungeon",
-- as Dev/OffscreenHoldTest.lua's city) and the group too (ns.fakeGroup, as
-- /cine debug group); the game's IsInGroup stays real. Your friendly plate
-- settings are set OFF for the run (yours back at the end), so whatever turns
-- them on is Cinematic's. Each step logs the game's friendly plate settings
-- and Cinematic's holds on them:
--   1 cine solo        CineMode on in the dungeon, not grouped: all off
--   2 cine grouped     grouped: all off (Grouped ticks off, as by default)
--   3 grouped tick     Friendly players' and Pets' Grouped ticked: Hidden's
--                      hold let go, your own settings decide (q0a7a; then unticked)
--   4 out grouped      CineMode off, grouped: Hidden should still hold (the
--                      suspected bug: friendly players' plates held on)
--   5 out solo         CineMode off, not grouped: the same
--   6 cinemacine       the Cinema profile's plate, name and CineMode settings
--                      (all three Hidden there), CineMode on, grouped: all off
--   7 cinemaout        the same, CineMode off (a window, dead...): all off
--   8 realpetcine      INSIDE A REAL DUNGEON, your own pet, CineMode on: pets
--                      held off, no plate on your pet (skipped outside one)
--   9 realpetout       the same, CineMode off: your own pet setting (off) decides
--  10 realnames        INSIDE A REAL DUNGEON, your pet, CineMode on, Names rows at
--                      their defaults, solo then grouped (fake): no Cinematic hold
--                      turns friendly pet/minion names over heads on (shots)
--  11 back            the open world, CineMode off: your settings (off) back
-- (Steps 1-2 proven by q0a7a, 3 and 6 by qb8d4, 8 by q5bed, 4, 5 and 7 by q5760
-- after the fix (FriendPlayersHere holds nothing there out of CineMode): left
-- out of a plain run.)
-- Into CinematicDB.dungeonPlatesLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local SETTLE = 2
-- The game's friendly plate settings (clients without one read nil).
local CVARS = { "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs",
	"nameplateShowFriendlyMinions", "nameplateShowFriendlyPets", "nameplateShowFriendlyGuardians",
	"nameplateShowFriendlyTotems", "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets" }
local PLAYERS = "nameplateShowFriendlyPlayers"
local PETS = { "nameplateShowFriendlyPets", "nameplateShowFriendlyMinions", "nameplateShowFriendlyPlayerPets",
	"nameplateShowFriendlyPlayerMinions" }

-- CineMode's own settings a profile brings (Cinema's steps): fights, places, groups.
local CINE_KEYS = { fadeUI = true, stayInCombat = true, exitByRow = true, cineExitAlways = true, revealOnCast = true,
	offInDungeons = true, offInRaids = true, offInParty = true, offInRaidGroup = true, frameRules = true }
local function Cine() return ns.lastCinematic and true or false end
-- (By the switch, not ns.lastCinematic: that follows a tick later, so an off
-- then an on in one go read "on" still and never pressed. q16e5 waited for good.)
local function SetCine(want)
	local on = ns.IsCineModeOn and ns.IsCineModeOn() or Cine()
	if on ~= want and _G.Cinematic_ToggleCineMode then pcall(_G.Cinematic_ToggleCineMode) end
end
-- Why CineMode is off now (the Why window's words), for the waits.
local function OffWhy()
	return Cine() and "on" or ("off: " .. tostring(ns.cineOffWhy))
end
local function Value(cvar)
	local ok, v = pcall(GetCVar, cvar)
	return ok and v ~= nil and tostring(v) or nil
end
-- Your own value, read and written: while CineMode or a row holds a setting
-- it's the one saved to come back. (q7589 read the held ones as yours, in a
-- dungeon with CineMode just switched off, and "put back" those.)
local function Own(cvar)
	local saved = ns.db.savedCVars[cvar]
	if saved ~= nil then return tostring(saved) end
	return Value(cvar)
end
local function SetOwn(cvar, value)
	if ns.db.savedCVars[cvar] ~= nil then ns.db.savedCVars[cvar] = value else pcall(SetCVar, cvar, value) end
end
-- What q7589 (2026-12-12 11:09) left as yours, put right once: each only if
-- it's still what that run wrote. Not in a fight: the next login then.
ns.DungeonPlatesRepair = function()
	if CinematicDB.dungeonPlatesRepaired or InCombatLockdown() then return end
	CinematicDB.dungeonPlatesRepaired = true
	for cvar, v in pairs({ nameplateShowFriendlyNPCs = { "0", "1" }, nameplateShowFriendlyPlayerPets = { "0", "1" },
		nameplateShowFriendlyPlayerMinions = { "0", "1" }, nameplateShowEnemies = { "1", "0" } }) do
		local was = Own(cvar)
		if was == v[1] then SetOwn(cvar, v[2]) end
		ns.Log("cvar", ("%s: yours %s -> %s (what the test q7589 changed, put right)"):format(cvar, tostring(was),
			tostring(Own(cvar))))
	end
end
local repairer = CreateFrame("Frame")
repairer:RegisterEvent("PLAYER_LOGIN")
repairer:SetScript("OnEvent", function()
	-- (After the login's own putting back and CineMode's first pass. This account's alone: it has that run's log.)
	if CinematicDB and not CinematicDB.dungeonPlatesRepaired and CinematicDB.testQueue_q7589Log then
		C_Timer.After(5, ns.DungeonPlatesRepair)
	end
end)
local function On(cvar) return Value(cvar) == "1" end
local function PetsOn()
	for _, cvar in ipairs(PETS) do
		if On(cvar) then return true end
	end
	return false
end
local function Wake()
	if ns.plates and ns.plates.seen then ns.plates.seen.at = nil end
	if ns.BumpSettings then ns.BumpSettings() end
end

-- The simulated dungeon: the place readers the plate code goes by.
local real
local function Dungeon(on)
	if on and not real then
		real = { GetPlaceType = ns.GetPlaceType, PlateSuffix = ns.PlateSuffix, GetOptionPlace = ns.GetOptionPlace }
		ns.GetPlaceType = function() return "dungeon" end
		ns.PlateSuffix = function() return "Instances" end
		ns.GetOptionPlace = function() return "dungeon" end
	elseif not on and real then
		ns.GetPlaceType, ns.PlateSuffix, ns.GetOptionPlace = real.GetPlaceType, real.PlateSuffix, real.GetOptionPlace
		real = nil
	end
	Wake()
end
local function Group(on)
	ns.fakeGroup = on and "party" or nil
	Wake()
end

local function State()
	local values = {}
	for _, cvar in ipairs(CVARS) do
		local v = Value(cvar)
		if v then values[#values + 1] = cvar:gsub("^nameplateShow", "") .. "=" .. v end
	end
	local holds = {}
	for kind, set in pairs(ns.LOCKED_PLATE_SETS or {}) do
		holds[#holds + 1] = "off:" .. kind .. "=" .. (set.active and "held" or "not")
	end
	for _, name in ipairs({ "FRIEND_PLAYER_CVARS", "FRIEND_MINION_CVARS", "FRIEND_BODY_CVARS" }) do
		local set = ns.plates and ns.plates[name]
		holds[#holds + 1] = name .. "=" .. (set and (set.active and "held" or "not") or "none")
	end
	local wants = ns.plates and ns.plates.friendWants or {}
	return ("%s | %s | CineMode %s, place %s, group %s (real %s), playersPlate %s, groupPlate %s, here %s"):format(
		table.concat(values, " "), table.concat(holds, " "), tostring(Cine()),
		tostring(ns.PlateSuffix and ns.PlateSuffix() or "open world"), tostring(ns.fakeGroup),
		tostring(IsInGroup()), tostring(wants.playersPlate), tostring(wants.groupPlate),
		tostring(ns.plates and ns.plates.FriendPlayersHere and ns.plates.FriendPlayersHere(Cine())))
end

-- Hidden holds: no friendly player, pet or NPC plate setting on.
local function AllOff(r, what)
	r:Verdict(not On(PLAYERS) and not PetsOn() and not On("nameplateShowFriendlyNPCs"),
		("%s: friendly players %s, pets %s, NPCs %s; %s"):format(what, tostring(Value(PLAYERS)),
			PetsOn() and "on" or "off", tostring(Value("nameplateShowFriendlyNPCs")), State()))
end

-- Inside a real dungeon or raid (the game's own answer, not the place readers).
local function RealInstance()
	local inside, kind = IsInInstance()
	return ns.Flag(inside) and (kind == "party" or kind == "raid" or kind == "scenario") or false
end
-- Waits for you inside one (qbdfe ran in Stormwind and skipped both steps:
-- a wasted run). Skip step is on the box if you can't get to one.
local function InRealInstance(r, words)
	if not RealInstance() then
		r:WaitFor(words or "GO INSIDE a dungeon (any), out of a fight, your pet summoned. Or click Skip step.",
			{ check = function() return RealInstance() and not InCombatLockdown() end })
	end
end
-- Your pet's plate: the usual list and the locked one (forbidden plates).
local function PetPlateFor(locked)
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "pet", locked or nil)
	return ok and plate or nil
end
-- (Up at all, the locked list too. Not IsVisible: a locked plate can't be
-- read, so it said false while q5bed's shot showed the pet's plate, bar and level.)
local function PetPlateShown()
	return (PetPlateFor(false) or PetPlateFor(true)) ~= nil
end
-- The game's friendly name settings, and who holds each (realnames).
local PET_NAME_CVARS = { "UnitNameFriendlyPetName", "UnitNameFriendlyMinionName", "UnitNameFriendlyGuardianName",
	"UnitNameFriendlyTotemName" }
local NAME_CVARS = { "UnitNameFriendlyPlayerName", "UnitNameFriendlyPetName", "UnitNameFriendlyMinionName",
	"UnitNameFriendlyGuardianName", "UnitNameFriendlyTotemName", "UnitNameNPC" }
-- The Names rows put back to their defaults (by their keys' last word).
local NAME_ROWS = { Friends = true, FriendlyMinions = true, GroupMembers = true, GroupMinions = true, AllNames = true }
local function Holder(cvar)
	local h = ns.CVarHolder and ns.CVarHolder(cvar)
	if h == nil then return "nobody" end
	return type(h) == "table" and tostring(h.label or h.name or "?") or tostring(h)
end
local function NameState()
	local parts = {}
	for _, cvar in ipairs(NAME_CVARS) do
		parts[#parts + 1] = ("%s=%s(%s)"):format(cvar:gsub("^UnitName", ""), tostring(Value(cvar)), Holder(cvar))
	end
	return table.concat(parts, " ") .. (" | CineMode %s, group %s, place %s"):format(tostring(Cine()),
		tostring(ns.fakeGroup), tostring(ns.PlateSuffix and ns.PlateSuffix() or "open world"))
end
local function PetPlate(r, when)
	r:Fields("pet plate (" .. when .. ")", {
		exists = function() return ns.Flag(UnitExists("pet")) end,
		plate = function() return PetPlateFor(false) ~= nil end,
		lockedPlate = function() return PetPlateFor(true) ~= nil end,
		visible = PetPlateShown,
		instance = function() return select(2, IsInInstance()) end,
		place = function() return ns.PlateSuffix and ns.PlateSuffix() or "open world" end,
		plates = function() return #(C_NamePlate.GetNamePlates() or {}) end,
		allPlates = function() return #(C_NamePlate.GetNamePlates(true) or {}) end,
	})
end

-- The Cinema profile's plate, name and CineMode settings for the run (only
-- those not already so: twice is once).
local function CinemaSettings(r)
	local t = ns.ProfileSettings and ns.ProfileSettings("Cinema")
	local count = 0
	for key, value in pairs(type(t) == "table" and t or {}) do
		if type(key) == "string" and (key:find("^plate") or key:find("^name") or CINE_KEYS[key])
			and ns.db[key] ~= value and type(value) ~= "table" then
			r:Set(key, value)
			count = count + 1
		elseif key == "frameRules" and not r.cinemaRules then
			r.cinemaRules = true
			r:Set(key, value)
			count = count + 1
		end
	end
	r:Log(("Cinema's settings: %d changed for the run"):format(count))
end

local function PutBack(extra)
	Dungeon(false)
	Group(false)
	-- (The realenemies step's: held by CineMode now, what it saved as yours.)
	if extra.cvar_nameplateShowEnemies then SetOwn("nameplateShowEnemies", extra.cvar_nameplateShowEnemies) end
	if InCombatLockdown() then return "in a fight: friendly plate settings left as they are" end
	if Cine() then SetCine(false) end
	local back = 0
	for _, cvar in ipairs(CVARS) do
		local was = extra["cvar_" .. cvar]
		if was ~= nil and was ~= "<nil>" then
			SetOwn(cvar, was)
			back = back + 1
		end
	end
	return ("your %d friendly plate settings back"):format(back)
end

-- One step: its start, then settled SETTLE s out of a fight (paused in one),
-- then its checks.
local function Step(def)
	return function(r)
		if def.start then def.start(r) end
		local function Ready() return not InCombatLockdown() and (not def.ready or def.ready()) end
		local waited = 0
		while true do
			if not Ready() then
				-- (About 12 s for CineMode to follow its switch; still not: why, logged, a FAIL.)
				if waited >= 4 and not InCombatLockdown() then
					r:Fail(def.key .. ": CineMode never got where the step needs it (" .. OffWhy() .. "); " .. State())
					return
				end
				if not InCombatLockdown() then
					if def.cine ~= nil then SetCine(def.cine) end
					r:Prompt("Setting up: hands off. CineMode " .. OffWhy(), nil, nil, nil, true)
					r:Sleep(1)
					waited = waited + 1
				else
					r:WaitFor("Paused till the fight ends.", { check = Ready, handsOff = true })
				end
			end
			Wake()
			r:Sleep(SETTLE)
			if Ready() then break end
		end
		-- (The box's words now, before any shot: qd1bf's shots showed "CineMode
		-- off: snoozed" from setup while the log said CineMode true.)
		r:Prompt("Checking: hands off. CineMode " .. OffWhy(), nil, nil, nil, true)
		r:Log(def.key .. ": " .. State())
		def.checks(r)
	end
end

ns.TestKit.Define({
	name = "dungeonplates",
	key = "dungeonPlates",
	title = "Dungeon friendly plates",
	about = "Friendly plates in dungeons and raids, all Hidden: off in CineMode and out of it, grouped or not (simulated dungeon)",
	needs = "Open world, out of a fight",
	cineMode = true, -- (it turns CineMode on and off itself)
	settings = { "plateInstanceFriends", "plateInstanceFriendlyMinions", "plateInstanceFriendlyNPCs",
		"plateGroupFriends", "plateGroupFriendlyMinions", "plateGroupFriendlyNPCs",
		"handlePlates", "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "plateAlwaysYourTarget" },
	cvars = CVARS,
	files = { "Effects.lua", "Core.lua" },
	context = function()
		return ("handlePlates %s, plateInInstancesFriends %s, plateInInstancesFriendlyNPCs %s, plateAlwaysGroupMembers %s, "
			.. "plateInInstancesGroupMembers %s, Dungeons tab off %s"):format(tostring(ns.db.handlePlates),
			tostring(ns.db.plateInInstancesFriends), tostring(ns.db.plateInInstancesFriendlyNPCs),
			tostring(ns.db.plateAlwaysGroupMembers), tostring(ns.db.plateInInstancesGroupMembers),
			tostring(ns.InstancePlatesTabOff and ns.InstancePlatesTabOff()))
	end,
	setup = function(r)
		r:Log("start: " .. State())
		SetCine(false)
		Dungeon(false)
		Group(false)
		-- (Yours kept, then OFF for the run, set out of CineMode so they're yours.)
		for _, cvar in ipairs(CVARS) do
			local v = Own(cvar)
			r:Keep("cvar_" .. cvar, v or "<nil>")
			if v then SetOwn(cvar, "0") end
		end
		for _, kind in ipairs({ "Friends", "FriendlyMinions", "FriendlyNPCs" }) do
			r:Set("plateInstance" .. kind, "hide")
			r:Set("plateGroup" .. kind, false)
		end
		r:Log("your friendly plate settings set off for the run; all three Hidden, Grouped unticked")
	end,
	putBack = PutBack,
	finish = function() Dungeon(false); Group(false) end,
	steps = {
		{ key = "cinesolo", title = "CineMode on, dungeon, solo", handsOff = true,
			proven = "q0a7a: all off, the three kinds held off", run = Step({
			key = "cinesolo",
			cine = true,
			start = function() Dungeon(true); Group(false); SetCine(true) end,
			ready = Cine,
			checks = function(r) AllOff(r, "CineMode, solo: Hidden holds") end }) },
		{ key = "cinegroup", title = "CineMode on, dungeon, grouped", handsOff = true,
			proven = "q0a7a: all off, grouped (fake party)", run = Step({
			key = "cinegroup",
			cine = true,
			start = function() Dungeon(true); Group(true); SetCine(true) end,
			ready = Cine,
			checks = function(r) AllOff(r, "CineMode, grouped: Hidden holds") end }) },
		{ key = "grouptick", title = "Grouped ticked", handsOff = true,
			proven = "qb8d4: Hidden's hold let go, your own (off) settings kept them off", run = Step({
			key = "grouptick",
			cine = true,
			start = function(r)
				Dungeon(true); Group(true); SetCine(true)
				r:Set("plateGroupFriends", true)
				r:Set("plateGroupFriendlyMinions", true)
			end,
			ready = Cine,
			checks = function(r)
				-- (By design a Grouped tick shows them grouped: logged as what it does.)
				r:Log(("Grouped ticked, grouped, CineMode: friendly players %s, pets %s (a tick that overrides Hidden)")
					:format(tostring(Value(PLAYERS)), PetsOn() and "on" or "off"))
				-- (q0a7a: a Grouped tick doesn't turn them on, it lets Hidden's hold
				-- go, so your own settings (off for the run) decide: still 0.)
				local sets = ns.LOCKED_PLATE_SETS or {}
				r:Verdict(not (sets.Friends and sets.Friends.active) and not (sets.FriendlyMinions and sets.FriendlyMinions.active)
					and not On(PLAYERS) and not PetsOn(),
					"Grouped tick lets Hidden go while grouped, your own (off) settings decide: " .. State())
				r:Set("plateGroupFriends", false)
				r:Set("plateGroupFriendlyMinions", false)
			end }) },
		{ key = "outgroup", title = "CineMode off, dungeon, grouped", handsOff = true,
			proven = "q5760: held nothing, your own (off) settings kept them off (bug in q0a7a)", run = Step({
			key = "outgroup",
			cine = false,
			start = function() Dungeon(true); Group(true); SetCine(false) end,
			ready = function() return not Cine() end,
			checks = function(r) AllOff(r, "out of CineMode, grouped: Hidden holds") end }) },
		{ key = "outsolo", title = "CineMode off, dungeon, solo", handsOff = true,
			proven = "q5760: held nothing, your own (off) settings kept them off", run = Step({
			key = "outsolo",
			cine = false,
			start = function() Dungeon(true); Group(false); SetCine(false) end,
			ready = function() return not Cine() end,
			checks = function(r) AllOff(r, "out of CineMode, solo: Hidden holds") end }) },
		-- The Cinema profile's settings (Shoulder Cam's are the same for these):
		-- the only built-ins whose three dungeon kinds start Hidden, as in the
		-- player's screenshot. Its nameplate and name settings and CineMode's
		-- own (in fights, places, groups), set for the run; the rest of the
		-- profile (layouts, frames) not: a profile switch is too big for this.
		{ key = "cinemacine", title = "Cinema's settings, CineMode on, grouped", handsOff = true,
			proven = "qb8d4: all off, the three kinds held off (18 Cinema settings)", run = Step({
			key = "cinemacine",
			cine = true,
			start = function(r) CinemaSettings(r); Dungeon(true); Group(true); SetCine(true) end,
			ready = Cine,
			checks = function(r)
				r:Log("Cinema: stayInCombat " .. tostring(ns.db.stayInCombat) .. ", fadeUI " .. tostring(ns.db.fadeUI))
				AllOff(r, "Cinema's settings, CineMode, grouped: Hidden holds")
			end }) },
		{ key = "cinemaout", title = "Cinema's settings, CineMode off, grouped", handsOff = true,
			proven = "q5760: held nothing, all off (18 Cinema settings)", run = Step({
			key = "cinemaout",
			cine = false,
			-- (Its own setup too: step 6 is left out once proven.)
			start = function(r) CinemaSettings(r); Dungeon(true); Group(true); SetCine(false) end,
			ready = function() return not Cine() end,
			checks = function(r) AllOff(r, "Cinema's settings, out of CineMode (a window, dead...), grouped: Hidden holds") end }) },
		-- A REAL dungeon, nothing faked (the game locks friendly plates away
		-- from addons there, which the simulated steps can't show): your own
		-- pet as the friendly unit, Pets and minions Hidden. Skipped outside one.
		{ key = "realpetcine", title = "Real dungeon, your pet, CineMode on",
			proven = "q5bed (Hall of Thanes): pets held off, no plate on the pet, shot checked", run = function(r)
			InRealInstance(r)
			Dungeon(false); Group(false)
			if not ns.Flag(UnitExists("pet")) then
				r:WaitFor("SUMMON your pet and stand facing it, a few yards away.",
					{ check = function() return ns.Flag(UnitExists("pet")) end })
			end
			Step({ key = "realpetcine", cine = true, start = function() SetCine(true) end, ready = Cine,
				checks = function(rr)
					PetPlate(rr, "CineMode on")
					rr:Shot("real dungeon, CineMode on: your pet should have no plate")
					local sets = ns.LOCKED_PLATE_SETS or {}
					rr:Verdict(sets.FriendlyMinions and sets.FriendlyMinions.active and not PetsOn() and not PetPlateShown(),
						"real dungeon, CineMode on: pets held off, no plate on your pet; " .. State())
				end })(r)
		end },
		{ key = "realpetout", title = "Real dungeon, your pet, CineMode off",
			proven = "qd1bf (Hall of Thanes): nothing held on pets, no plate; shot: the game's own name over the pet", run = function(r)
			InRealInstance(r)
			Dungeon(false); Group(false)
			Step({ key = "realpetout", cine = false, start = function() SetCine(false) end,
				ready = function() return not Cine() end,
				checks = function(rr)
					PetPlate(rr, "CineMode off")
					rr:Shot("real dungeon, CineMode off: your own settings (off for the run)")
					-- (Inside a dungeon your own settings can't be set off for the
					-- run: Hidden holds them under it as setup runs, and yours come
					-- back as CineMode goes (q5bed: your pets 1). So: Cinematic holds
					-- nothing on pets, and the plate follows your own setting.)
					local sets = ns.LOCKED_PLATE_SETS or {}
					local minions = ns.plates and ns.plates.FRIEND_MINION_CVARS
					rr:Verdict(not (sets.FriendlyMinions and sets.FriendlyMinions.active)
						and not (minions and minions.active) and PetPlateShown() == PetsOn(),
						("real dungeon, CineMode off: Cinematic holds nothing on pets, your own pet setting (%s) decides, "
							.. "pet plate up %s; "):format(PetsOn() and "on" or "off", tostring(PetPlateShown())) .. State())
				end })(r)
		end },
		-- Names over heads, not plates: in dungeons the Names page decides the
		-- game's names (Effects.lua's NAME_GROUPS: a row kept up keeps the
		-- game's friendly names up while grouped). The player's /cine log showed
		-- Cinematic holding UnitNameFriendlyPetName and the other minion names
		-- at 1 at login. With the Names rows for friendly players, minions and
		-- your group at their defaults (his: none changed), in a REAL dungeon,
		-- your pet out, CineMode on: solo, then grouped (fake party). Pass: no
		-- Cinematic hold writes a friendly pet/minion name on. Skipped outside one.
		{ key = "realnames", title = "Real dungeon, your pet's name, CineMode on",
			proven = "qd1bf (Hall of Thanes): pet names held 0, solo and grouped; shots: no name, no plate", run = function(r)
			InRealInstance(r)
			Dungeon(false); Group(false)
			if not ns.Flag(UnitExists("pet")) then
				r:WaitFor("SUMMON your pet and stand facing it, a few yards away.",
					{ check = function() return ns.Flag(UnitExists("pet")) end })
			end
			local reset = 0
			for key, value in pairs(ns.DEFAULTS) do
				local row
				if type(key) == "string" and key:find("^name") then
					for each in pairs(NAME_ROWS) do
						if key:sub(-#each) == each then row = each end
					end
				end
				if row and type(value) ~= "table" and ns.db[key] ~= value then
					r:Set(key, value)
					reset = reset + 1
				end
			end
			r:Log(("Names rows for friendly players, minions, group and All names at their defaults: %d changed"):format(reset))
			for _, grouped in ipairs({ false, true }) do
				local label = grouped and "grouped" or "solo"
				Step({ key = "realnames " .. label, cine = true,
					start = function() Group(grouped); SetCine(true) end, ready = Cine,
					checks = function(rr)
						rr:Log("names (" .. label .. "): " .. NameState())
						PetPlate(rr, "names, " .. label)
						rr:Shot("real dungeon, CineMode on, " .. label .. ": a name over your pet?")
						local on = {}
						for _, cvar in ipairs(PET_NAME_CVARS) do
							if Value(cvar) == "1" and ns.CVarHolder(cvar) then on[#on + 1] = cvar .. " by " .. Holder(cvar) end
						end
						rr:Verdict(#on == 0, ("%s: no Cinematic hold turns friendly pet/minion names on%s; %s"):format(label,
							#on > 0 and (": " .. table.concat(on, ", ")) or "", NameState()))
					end })(r)
			end
			Group(false)
		end },
		-- Enemy plates in a real dungeon, yours OFF in the game (Forever's
		-- default): CineMode holds them on there since 2026-12-12 (The Hall of
		-- Thanes showed none). Your target's plate up, friendly settings not
		-- moved, yours back out of CineMode. Offline: dungeonenemymatrix.lua.
		{ key = "realenemies", title = "Real dungeon, an enemy's plate, CineMode on",
			needs = "Inside a dungeon, an enemy in sight, out of a fight",
			run = function(r)
				local E = "nameplateShowEnemies"
				InRealInstance(r)
				r:Keep("cvar_" .. E, Own(E) or "0")
				SetCine(false)
				r:Sleep(2)
				SetOwn(E, "0")
				local function Friendly()
					local out = {}
					for _, cvar in ipairs(CVARS) do out[#out + 1] = tostring(Value(cvar)) end
					return table.concat(out, " ")
				end
				SetCine(true)
				r:WaitFor("Hands off: CineMode coming on", { check = Cine, handsOff = true })
				r:Sleep(SETTLE)
				-- (Shown as the page has them: friendly ones stay off, all Hidden.)
				AllOff(r, "friendly plates, CineMode on in a real dungeon")
				local set = ns.plates.ENEMY_CVARS
				r:Verdict(set and set.active and Value(E) == "1", ("yours off: CineMode holds enemy plates on (%s = %s, held %s)")
					:format(E, tostring(Value(E)), tostring(set and set.active)))
				local function Plate()
					local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
					local frame = ok and plate and plate.UnitFrame
					return plate ~= nil and ok, frame and frame:IsVisible() and frame:GetEffectiveAlpha() or 0
				end
				local function Look(when)
					local has, alpha = Plate()
					r:Log(("%s: target's plate %s, alpha %s, plates %d, %s=%s, friendly %s"):format(when, tostring(has),
						tostring(alpha), #(C_NamePlate.GetNamePlates() or {}), E, tostring(Value(E)), Friendly()))
					return has, alpha
				end
				local function Foe()
					return ns.Flag(UnitExists("target")) and ns.Flag(UnitCanAttack("player", "target"))
						and not ns.Flag(UnitIsDeadOrGhost("target")) and not InCombatLockdown()
				end
				-- (One targeted already: no ask, the wait would want a change.)
				if not Foe() then
					r:WaitFor("Target an enemy you can see, not too far, WITHOUT pulling it. Then hands off.", { check = Foe })
				end
				r:Prompt("Hands off: keep your target", nil, 12, nil, true)
				r:Sleep(3)
				local has, alpha = Look("CineMode on")
				r:Verdict(has and alpha > 0.5, ("your target's plate is up in CineMode (plate %s, alpha %s)"):format(
					tostring(has), tostring(alpha)))
				r:Shot("dungeon, CineMode on, an enemy targeted: its plate up")
				if InCombatLockdown() then
					r:Skip("a fight started: CineMode off not looked at")
					return
				end
				SetCine(false)
				r:Sleep(3)
				has = Look("CineMode off")
				r:Verdict(Value(E) == "0" and not has, ("CineMode off: yours back, off (%s = %s, plate %s)"):format(E,
					tostring(Value(E)), tostring(has)))
			end },
		-- Respect Blizzard setting (Plates/FollowGame.lua) in a REAL dungeon, made
		-- for a retail follower dungeon (its group is NPCs; friendly plates there
		-- are locked, retail-dungeon-plates-locked). Yours OFF, CineMode on, an
		-- enemy targeted, not pulled: with the boxes ticked its bar is held back
		-- (and takes no clicks), unticked it shows (CineMode's own hold, step
		-- realenemies). Logs who is in the group, the open and locked plates, and
		-- whether this client lets plate settings change in a fight. The game's
		-- nameplate keys are NOT pressed: their code on retail isn't known here
		-- (no export on disk), the test's lines for them are Forever's.
		{ key = "realfollow", title = "Real dungeon, Respect Blizzard setting, an enemy's plate",
			needs = "Inside a (follower) dungeon, an enemy in sight, out of a fight",
			run = function(r)
			local E = "nameplateShowEnemies"
			local function Known(v) return not (issecretvalue and issecretvalue(v)) end
			local function Text(v) return v and ("%.2f"):format(v) or "?" end
			InRealInstance(r)
			r:Keep("cvar_" .. E, Own(E) or "0")
			SetCine(false)
			r:Sleep(2)
			SetOwn(E, "0")
			r:Set("handlePlates", true)
			r:Set("plateAlwaysYourTarget", true) -- (your target's bar kept up by its row, so a held back one is told from one never shown)
			r:Set("followEnemyPlates", true)
			r:Set("followFriendlyPlates", true)
			SetCine(true)
			r:WaitFor("Hands off: CineMode coming on", { check = Cine, handsOff = true })
			r:Sleep(SETTLE)
			-- Who is in the group (a follower dungeon's are NPCs).
			local roster = {}
			for i = 1, 4 do
				local unit = "party" .. i
				if ns.Flag(UnitExists(unit)) then
					local okGuid, guid = pcall(UnitGUID, unit)
					roster[#roster + 1] = ("%s %s (%s)"):format(unit, ns.Flag(UnitIsPlayer(unit)) and "player" or "NPC",
						okGuid and Known(guid) and tostring(guid):match("^(%a+)") or "guid unread")
				end
			end
			r:Log(("group: in group %s, %s member(s) [%s], instance %s"):format(tostring(IsInGroup()), tostring(GetNumGroupMembers()),
				table.concat(roster, ", "), tostring(select(2, IsInInstance()))))
			local function BarAlpha(plate)
				local frame = plate and plate.UnitFrame
				local bar = frame and (frame.healthBar or frame.HealthBar
					or (frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar))
				if not (bar and bar.GetEffectiveAlpha) then return nil end
				local ok, alpha = pcall(bar.GetEffectiveAlpha, bar)
				if not (ok and Known(alpha) and type(alpha) == "number") then return nil end
				local okShown, shown = pcall(bar.IsVisible, bar)
				if okShown and Known(shown) and not shown then return 0 end
				return alpha
			end
			local function TargetPlate()
				local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
				return ok and plate or nil
			end
			local function Census(when)
				local open = C_NamePlate.GetNamePlates() or {}
				local all = C_NamePlate.GetNamePlates(true) or {}
				local bars = {}
				for _, plate in ipairs(open) do
					local token = ns.TestSteps.UnitOf(plate) or "?"
					bars[#bars + 1] = ("%s %s bar %s"):format(tostring(token), tostring(ns.PlateKind and ns.PlateKind(token)),
						Text(BarAlpha(plate)))
				end
				local okHold, held = pcall(ns.follow.HoldsPlate, "EnemyNPCs", false)
				r:Log(("%s: %d open plate(s) [%s], %d with the locked ones; EnemyNPCs held %s; %s=%s yours %s"):format(when,
					#open, table.concat(bars, "; "), #all, tostring(okHold and held), E, tostring(Value(E)), tostring(Own(E))))
			end
			local function Foe()
				return ns.Flag(UnitExists("target")) and ns.Flag(UnitCanAttack("player", "target"))
					and not ns.Flag(UnitIsDeadOrGhost("target")) and not InCombatLockdown()
			end
			if not Foe() then
				r:WaitFor("Target an enemy you can see, not too far, WITHOUT pulling it. Then hands off.", { check = Foe })
			end
			r:Prompt("Hands off: keep your target", nil, 12, nil, true)
			r:Sleep(3)
			Census("boxes ticked, yours off")
			local plate = TargetPlate()
			local tickedBar = BarAlpha(plate)
			local tickedPlate = plate
			r:Log(("  ticked: target's plate %s, bar %s"):format(tostring(plate ~= nil), Text(tickedBar)))
			-- (Whether the frame the game draws takes clicks: nil unread.)
			local frame = plate and plate.UnitFrame
			local takes
			if frame and frame.IsMouseClickEnabled then
				local ok, on = pcall(frame.IsMouseClickEnabled, frame)
				if ok and Known(on) then takes = on and true or false end
			end
			r:Log("  the plate takes clicks: " .. tostring(takes))
			r:Shot("real dungeon, boxes ticked, yours off: no bar")
			r:Set("followEnemyPlates", false)
			r:Set("followFriendlyPlates", false)
			Wake()
			r:Sleep(3)
			Census("boxes unticked, yours off")
			plate = TargetPlate()
			local bar = BarAlpha(plate)
			local alpha = 0
			if plate and plate.UnitFrame and plate.UnitFrame.GetEffectiveAlpha then
				local okA, a = pcall(plate.UnitFrame.GetEffectiveAlpha, plate.UnitFrame)
				if okA and Known(a) and type(a) == "number" then alpha = a end
			end
			r:Verdict(plate ~= nil and alpha > 0.5, ("unticked, yours off: CineMode holds the target's plate up (plate %s, alpha %s, bar %s)")
				:format(tostring(plate ~= nil), Text(alpha), Text(bar)))
			-- (Told apart only where the unticked bar shows: else the dungeon's own rows hide it either way.)
			if bar ~= nil and bar > 0.5 then
				-- (No plate at all while they're ticked: held back too.)
				r:Verdict(tickedPlate == nil or tickedBar ~= nil and tickedBar < 0.05, ("ticked, yours off: the target's bar is held back (ticked %s, unticked %s)")
					:format(tostring(tickedPlate ~= nil), Text(tickedBar), Text(bar)))
				if takes ~= nil then r:Verdict(takes == false, "ticked: the held back plate takes no clicks") end
			else
				r:Skip(("unticked the bar shows %s too: the held back bar and its clicks can't be told apart here"):format(Text(bar)))
			end
			r:Shot("real dungeon, boxes unticked, yours off: the bar")
			r:Set("followEnemyPlates", true)
			r:Set("followFriendlyPlates", true)
			r:Log(("plate settings in a fight on this client: %s (enemies %s, friendly players %s)"):format(
				(ns.CVarFightStops(E) or ns.CVarFightStops("nameplateShowFriendlyPlayers")) and "locked" or "open",
				tostring(ns.CVarFightStops(E)), tostring(ns.CVarFightStops("nameplateShowFriendlyPlayers"))))
			r:Log(("the game's key messages exist: %s; Settings.GetValue %s"):format(
				tostring(_G.NAMEPLATES_MESSAGE_ENEMY_ON ~= nil), tostring(Settings and Settings.GetValue ~= nil)))
			if InCombatLockdown() then return r:Skip("a fight started: CineMode off not looked at") end
			SetCine(false)
			r:Sleep(3)
			r:Verdict(Value(E) == "0", ("CineMode off: yours back, off (%s = %s)"):format(E, tostring(Value(E))))
		end },
		-- Your target's name on its plate in a REAL dungeon, out of a fight (fix card
		-- Tools/audits/2026-12-26-dungeon-target-name.md): the kinds' names off, so only UnitNameFocused, held by
		-- CineMode there, can name it. Then the Target's Names row off (the control: no name) and on again, and
		-- CineMode off: yours back. One action: target an enemy.
		{ key = "realname", title = "Real dungeon, your target's name on its plate",
			needs = "Inside a (follower) dungeon, an enemy in sight, out of a fight",
			proven = "q490e (retail, Windrunner Spire): the name up with the row, gone without it, yours back; shots checked",
			run = function(r)
			local Steps, FOCUSED = ns.TestSteps, "UnitNameFocused"
			InRealInstance(r, "GO INSIDE a dungeon (a follower dungeon will do), out of a fight. Or click Skip step.")
			if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			local yours = Own(FOCUSED)
			for key, value in pairs({ handlePlates = true, handleNames = true, plateAlwaysYourTarget = true,
				nameAlwaysAllNames = true, nameAlwaysYourTarget = true, plateAlwaysEnemyNPCs = false, plateAlwaysNeutralNPCs = false,
				plateInInstancesEnemyNPCs = false, plateInInstancesNeutralNPCs = false, plateTargetEnemyEnemyNPCs = false,
				plateTargetEnemyNeutralNPCs = false, plateGroupEnemyNPCs = false, plateGroupNeutralNPCs = false,
				nameAlwaysHostileNPCs = false, nameInInstancesHostileNPCs = false, nameTargetEnemyHostileNPCs = false,
				nameGroupHostileNPCs = false, nameInInstancesYourTarget = false, nameTargetEnemyYourTarget = false,
				nameGroupYourTarget = false, ["tabOn:Nameplates:Target"] = true, ["tabOn:Nameplates:NamesTarget"] = true,
				["tabOn:Nameplates:Names"] = true }) do
				if ns.db[key] ~= value then r:Set(key, value) end
			end
			Wake()
			-- (The setup's switch off followed first, a tick later: on in the same go, the wait hung in rehearsal.)
			r:Sleep(2)
			if not Steps.Cine(r, true, { settle = SETTLE }) then return end
			local function Foe()
				return ns.Flag(UnitExists("target")) and ns.Flag(UnitCanAttack("player", "target"))
					and not ns.Flag(UnitIsDeadOrGhost("target")) and not InCombatLockdown()
			end
			-- (A target taken now, never one from before: its name could be left over from CineMode off.)
			r:WaitFor("Target an enemy you can see, WITHOUT pulling it (another one if you have one). Then hands off.",
				{ events = { "PLAYER_TARGET_CHANGED" }, filter = Foe })
			r:Prompt("Hands off: keep your target", nil, 20, nil, true)
			-- The name as drawn (the game's text or Name Style's in its place) and the plate; nil: no plate, or unreadable.
			local function Drawn(region)
				if not (region and region.IsVisible) then return nil end
				local ok, up = pcall(region.IsVisible, region)
				if not ok then return nil end
				if not ns.Flag(up) then return 0 end
				local okA, alpha = pcall(region.GetEffectiveAlpha or region.GetAlpha, region)
				return okA and Steps.Num(alpha) or nil
			end
			local function Look(when)
				local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
				plate = ok and plate or nil
				local frame = plate and plate.UnitFrame
				local body, name, ours = Drawn(frame), Drawn(frame and frame.name), Drawn(plate and ns.PlateNameText and ns.PlateNameText(plate))
				if ours and ours > (name or 0) then name = ours end
				local others, named = 0, 0
				for _, other in ipairs(C_NamePlate.GetNamePlates() or {}) do
					if other ~= plate and other.UnitFrame then
						others = others + 1
						local okS, shown = pcall(function() return ns.Flag(other.UnitFrame.name:IsShown()) end)
						if okS and shown then named = named + 1 end
					end
				end
				r:Log(("%s: plate %s, body %s, name %s (ours %s); %s=%s, hostile %s, all NPCs %s, always on plates %s; %d other plates, %d with a name; fight %s")
					:format(when, tostring(plate ~= nil), Steps.Show(body), Steps.Show(name), Steps.Show(ours), FOCUSED,
					tostring(Value(FOCUSED)), tostring(Value("UnitNameHostleNPC")), tostring(Value("UnitNameNPC")),
					tostring(Value("nameplateForceShowUnitName")), others, named, tostring(InCombatLockdown() and true or false)))
				return body, name
			end
			r:Sleep(3)
			local body, name = Look("row on")
			if not Foe() then return r:Skip("the target was lost or a fight started") end
			-- (The setup that had the bug: nothing else may name it, or a pass proves nothing.)
			if Value("UnitNameHostleNPC") == "1" or Value("UnitNameNPC") == "1" or Value("nameplateForceShowUnitName") == "1" then
				return r:Fail("setup not met: another game setting names enemies here, see the line above")
			end
			r:Verdict(Value(FOCUSED) == "1", ("CineMode holds %s at 1 here (yours %s)"):format(FOCUSED, tostring(yours)))
			r:Verdict(body ~= nil and body > 0.5 and name ~= nil and name > 0.5,
				("your target's plate shows its name out of a fight (plate %s, name %s)"):format(Steps.Show(body), Steps.Show(name)))
			r:Shot("dungeon, out of a fight: the target's plate with its name")
			-- The control. (The game may only look again at the next change of target: logged, no verdict.)
			r:Set("nameAlwaysYourTarget", false)
			Wake()
			r:Sleep(4)
			local _, bare = Look("row off")
			r:Verdict(Value(FOCUSED) == "0" or InCombatLockdown(), "the Target's Names row off: the setting is let go")
			r:Log("control: the name " .. (bare == nil and "unreadable" or bare < 0.05 and "went with the row" or "stayed up with the row off"))
			r:Set("nameAlwaysYourTarget", true)
			Wake()
			r:Sleep(4)
			_, name = Look("row on again")
			r:Log("the row on again: the name " .. ((name or 0) > 0.5 and "is up with no new target" or "waits for a new target"))
			r:Shot("dungeon, the row on again: the name")
			SetCine(false)
			r:Sleep(3)
			Look("CineMode off")
			if InCombatLockdown() then return r:Skip("a fight started: yours not looked at") end
			r:Verdict(Value(FOCUSED) == yours, ("CineMode off: yours back (%s = %s, was %s)"):format(FOCUSED,
				tostring(Value(FOCUSED)), tostring(yours)))
		end },
		-- Into a REAL dungeon, nothing faked. The player's 2026-12-10 /cine debug
		-- plates, grouped in WoW Forever's City of Dalaran dungeon: "place=Cities",
		-- "in instance=true", Hidden "not held", every plate kept on (its name was
		-- on the capitals list, read before the instance). The steps above fake
		-- the place readers, so they never read the place itself. q8012 (Ironforge
		-- into The Hall of Thanes, before the fix): "city" at PLAYER_ENTERING_WORLD,
		-- the zone's name still Ironforge. Logs each place event, then the place
		-- every second for 15 s. Pass: dungeon from the start, Hidden held.
		{ key = "realentry", title = "Into a real dungeon, CineMode on",
			proven = "q506e (Ironforge into The Hall of Thanes, after the fix): +1 s place dungeon with the zone still "
				.. "Ironforge (q8012 before: city), all three held off for 15 s, shot: no minion plate", run = function(r)
			-- (From wherever you are, no trip to a capital first: qa53b was skipped
			-- in Elwynn Forest. With instances read first, the start doesn't matter;
			-- the capital's lagging name is the offline matrix's lag cells.)
			Dungeon(false); Group(false)
			if RealInstance() then
				r:WaitFor("LEAVE this dungeon first (out of the door is enough). Or click Skip step.",
					{ check = function() return not RealInstance() and not InCombatLockdown() end })
			end
			SetCine(true)
			r:Log("before: zone " .. tostring(GetRealZoneText()) .. ", place " .. tostring(ns.GetPlaceType())
				.. ", plates " .. tostring(ns.PlateSuffix()))
			-- (Each place event: what the game and Cinematic say at that moment.)
			local watch = CreateFrame("Frame")
			for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
				"ZONE_CHANGED_INDOORS" }) do
				watch:RegisterEvent(event)
			end
			-- (The place at the loading screen's end: q8012 read "city" there, the
			-- zone still "Ironforge" in The Hall of Thanes, before the fix.)
			local atEnter
			watch:SetScript("OnEvent", function(_, event)
				local place = real and "faked" or ns.GetPlaceType()
				-- (A frame later: read inside the event, q506e got the place kept
				-- from Ironforge, before Cinematic's own handler marked it stale.)
				if event == "PLAYER_ENTERING_WORLD" and RealInstance() then
					C_Timer.After(0, function()
						atEnter = ("%s (zone %s)"):format(tostring(ns.GetPlaceType()), tostring(GetRealZoneText()))
					end)
				end
				r:Log(("%s: zone %s, in instance %s %s, place %s"):format(event, tostring(GetRealZoneText()),
					tostring(IsInInstance()), tostring(select(2, IsInInstance())), tostring(place)))
			end)
			r:WaitFor("GO INTO a dungeon: City of Dalaran if you can (the player's), any other if not. "
				.. "Walk in or queue with the group finder.", { check = RealInstance })
			-- (City of Dalaran was on the capitals list till 2026-12-10: a city here = wrong.)
			r:Log(("inside: zone %s, a capital by name %s"):format(tostring(GetRealZoneText()), tostring(ns.IsInCity())))
			-- (Hands off from here: q8012's box still said YOUR TURN while it measured,
			-- and CineMode stayed off the whole step, so Hidden went unchecked.)
			r:Prompt("In the dungeon: hands off, measuring for 15 s. Close any window.", nil, nil, nil, true)
			local wrong, notHeld
			for second = 1, 15 do
				if not Cine() and not InCombatLockdown() then SetCine(true) end
				r:Sleep(1)
				local sets = ns.LOCKED_PLATE_SETS or {}
				wrong = ns.PlateSuffix() ~= "Instances"
				notHeld = not (sets.Friends and sets.Friends.active and sets.FriendlyMinions and sets.FriendlyMinions.active
					and sets.FriendlyNPCs and sets.FriendlyNPCs.active)
				r:Log(("+%ds: zone %s, place %s, plates %s, CineMode %s (%s), held off: Friends %s, minions %s, NPCs %s")
					:format(second, tostring(GetRealZoneText()), tostring(ns.GetPlaceType()), tostring(ns.PlateSuffix()),
					tostring(Cine()), OffWhy(), tostring(sets.Friends and sets.Friends.active),
					tostring(sets.FriendlyMinions and sets.FriendlyMinions.active),
					tostring(sets.FriendlyNPCs and sets.FriendlyNPCs.active)))
			end
			watch:UnregisterAllEvents()
			r:Shot("real dungeon, CineMode on, 15 s in: no friendly plates")
			r:Verdict(atEnter ~= nil and atEnter:find("^dungeon") ~= nil, "a frame after the loading screen the place reads dungeon: "
				.. tostring(atEnter))
			r:Verdict(not wrong, "15 s into a real dungeon, the place reads Instances: " .. State())
			r:Verdict(not ns.IsInCity(), "inside the dungeon, its name isn't on the capitals list: "
				.. tostring(GetRealZoneText()))
			r:Verdict(Cine() and not notHeld and not On(PLAYERS) and not PetsOn() and not On("nameplateShowFriendlyNPCs"),
				"CineMode on, all three Hidden held off, no friendly plate setting on: " .. State())
		end },
		-- Out of a real dungeon into the world (into Ironforge from The Hall of
		-- Thanes: a capital). The capital check goes by the map since 2026-12-10
		-- (ns.IsInCity): does the map number lag a loading screen as the zone's
		-- name does, what are the map's number and kind inside and out, and does
		-- the check call a capital one. Logs map, kind, its zone, the zone's
		-- name, capital and place at each event and every second for 15 s.
		{ key = "realexit", title = "Out of a real dungeon, the capital check by map",
			proven = "qe764 (frFR, The Hall of Thanes into Ironforge): inside no map at all; at PLAYER_ENTERING_WORLD map "
				.. "1415 (Eastern Kingdoms, a continent), the dungeon's name; +1 s map 1455 Ironforge, a zone, capital "
				.. "by map and name in the same second", run = function(r)
			Dungeon(false); Group(false)
			local function MapLine()
				local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
				mapID = ok and type(mapID) == "number" and mapID or nil
				local info = mapID and C_Map.GetMapInfo(mapID)
				local zoneName, zoneID
				if mapID then zoneName, zoneID = ns.CityMapZone(mapID) end
				return ("map %s kind %s (%s), its zone %s (%s), zone name %s, in instance %s %s, capital %s, place %s"):format(
					tostring(mapID), tostring(info and info.mapType), tostring(info and info.name), tostring(zoneName),
					tostring(zoneID), tostring(GetRealZoneText()), tostring(IsInInstance()), tostring(select(2, IsInInstance())),
					tostring(ns.IsInCity()), tostring(ns.GetPlaceType()))
			end
			if not RealInstance() then
				r:WaitFor("GO INTO a dungeon (The Hall of Thanes in Ironforge is best: you come out in a capital). Or Skip step.",
					{ check = RealInstance })
			end
			r:Sleep(2)
			r:Log("inside: " .. MapLine())
			r:Verdict(not ns.IsInCity(), "inside a dungeon, never a capital: " .. MapLine())
			local watch = CreateFrame("Frame")
			for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }) do
				watch:RegisterEvent(event)
			end
			-- (A frame after each event: inside it the place can still be the kept one, q506e.)
			watch:SetScript("OnEvent", function(_, event)
				C_Timer.After(0, function() r:Log(event .. " (+1 frame): " .. MapLine()) end)
			end)
			r:WaitFor("Now LEAVE the dungeon (out of the door), and stand still outside.",
				{ check = function() return not RealInstance() end })
			r:Prompt("Outside: hands off, measuring for 15 s.", nil, nil, nil, true)
			local cityByName, cityByMap
			for second = 1, 15 do
				r:Sleep(1)
				local byName = ns.cityNames and ns.cityNames[GetRealZoneText() or ""] or false
				local byMap = ns.IsInCity()
				cityByName = cityByName or (byName and second) or nil
				cityByMap = cityByMap or (byMap and second) or nil
				r:Log(("+%ds: %s"):format(second, MapLine()))
			end
			watch:UnregisterAllEvents()
			r:Log(("first second a capital: by the zone's name %s, by the map %s"):format(tostring(cityByName),
				tostring(cityByMap)))
			r:Shot("out of the dungeon, 15 s in")
			-- (Out in a capital by its name: the map must say so too, no later.)
			if cityByName then
				r:Verdict(cityByMap ~= nil and cityByMap <= cityByName,
					("out in a capital, the map check says so no later than the name: map %s s, name %s s; %s"):format(
						tostring(cityByMap), tostring(cityByName), MapLine()))
				r:Verdict(ns.GetPlaceType() == "city", "out in a capital, the place reads city at the end: " .. MapLine())
			else
				r:Verdict(not cityByMap, "out in the world, not a capital by name or map: " .. MapLine())
			end
		end },
		{ key = "back", title = "Open world, CineMode off", handsOff = true, run = Step({
			key = "back",
			cine = false,
			start = function() Dungeon(false); Group(false); SetCine(false) end,
			ready = function() return not Cine() end,
			checks = function(r) AllOff(r, "back in the open world, out of CineMode: your settings (off)") end }) },
	},
})
