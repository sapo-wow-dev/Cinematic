-- Logging out: every game setting Cinematic holds goes back to yours before
-- the game saves it, CineMode on or not. The audit kit's matrix; fix card
-- Tools/audits/2026-12-12-logout-lets-go.md:
--   python -I Tools/offline/run.py Tools/offline/logoutletgomatrix.lua [forever|retail] < /dev/null
-- Player case 2026-12-12: Always Show Nameplates off, logged out in CineMode,
-- Cinematic deleted: nameplateShowAll stayed on, with nothing to put it back.
-- The stand-in is friendretakematrix.lua's. "saved" is what the game would
-- save (read after PLAYER_LOGOUT, as if Cinematic never loads again); "login"
-- what's there after the next login, before CineMode.
-- luacheck: push ignore 111 112 113 121 122 212 211
local client = arg and arg[1] or "forever"
local E, F = "nameplateShowEnemies", "nameplateShowFriendlyPlayers"
local BODY, PETS, OFF = "nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateShowFriendlyPlayerPets", "nameplateShowOffscreen"
local SECURE = { nameplateForceShowUnitName = true, nameplateShowEnemyGuardians = true, nameplateShowEnemyMinus = true,
	nameplateShowEnemyPets = true, nameplateShowEnemyTotems = true, nameplateShowFriendlyPlayerGuardians = true,
	nameplateShowFriendlyPlayerPets = true, nameplateShowFriendlyPlayerTotems = true, nameplateShowOffscreen = true }
local cvars = {}
local now, cine, group, fight = 1000, false, false, false
local stack, secureWriter = "", false
local timers = {}
local ns, W
local carried -- (the saved settings a login finds: { CinematicDB, CinematicCharDB }, nil: a fresh install)

local function Install(w)
	W = w
	if carried then CinematicDB, CinematicCharDB = carried[1], carried[2] end
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return gameGet(name)
	end
	C_CVar.GetCVarInfo = function(name) return C_CVar.GetCVar(name), "0", true, false, false, SECURE[name] or false, false end
	C_CVar.SetCVar = function(name, value)
		value = tostring(value)
		if fight and SECURE[name] and not secureWriter then return end -- (the game refuses it in a fight)
		local was = cvars[name]
		cvars[name] = value
		if was ~= value then W.Fire("CVAR_UPDATE", name, value) end
	end
	GetCVar = C_CVar.GetCVar
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl and tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	debugstack = function() return stack end
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	IsInGroup = function() return group end
	UnitIsPVP = function() return false end
	IsInInstance = function() return false, "none" end
end

local place
local function Load()
	timers = {}
	ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	ns.PlateSuffix = function() return place end
	ns.GetPlaceType = function() return nil end
	ns.db.handlePlates = true
	-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off.)
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
	ns.lastCinematic = false
end
-- (The roster event's wake, as a settings bump: the settled pass goes by it.)
local function Wake()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
end
local function Group(on)
	group = on
	Wake()
end
-- (A frame: what was left for the next one, then Core.lua's tick: the plate
-- pass, then CineMode's own change noted.)
local function Frame(step)
	now = now + step
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
	ns.UpdatePlates(cine, step)
	if cine ~= ns.lastCinematic then
		ns.lastCinematic = cine
		if ns.plates.FriendsYours then ns.plates.FriendsYours(cine) end
	end
end
local function Pass(seconds)
	for _ = 1, (seconds or 12) * 2 do Frame(0.5) end
end
local function Write(value)
	SetCVar(E, value)
	SetCVar(F, value)
	Pass(3)
end
local function Read() return (cvars[E] or "-") .. (cvars[F] or "-") end
local function Fight(on)
	fight = on
	W.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local function Reset(own, ownEnemies)
	fight, cine, place = false, false, nil
	stack, secureWriter = "", false
	for _, key in ipairs({ "nameAlwaysFriends", "plateAlwaysFriends", "plateAlwaysFriendlyMinions" }) do ns.db[key] = false end
	ns.db.plateOffscreen = "never"
	ns.db.cvarsLeftAlone = {}
	ns.db.plateInstanceFriends = "hide"
	Group(false)
	Pass(2)
	ns.db.savedCVars = {}
	ns.db.cvarsBefore = nil
	SetCVar(E, ownEnemies or "0")
	SetCVar(F, own)
	SetCVar(BODY, "0")
	SetCVar(PETS, "1")
	SetCVar(OFF, "1")
	Pass(2)
end


local Matrix = dofile("Tools/offline/matrix.lua")
local ALL, NAMES = "nameplateShowAll", "nameplateForceShowUnitName"

-- CineMode's nameplate settings ------------------------------------------------
-- (ALL isn't flagged by the game; NAMES is: a fight that locks it keeps it, and
-- the saved value waits for the next login.)
Matrix.Run({
	name = "logout-plates",
	fixed = { client = client },
	dims = {
		{ "yours", { "off", "on" } },
		{ "place", { "world", "dungeon" } },
		{ "leave", { "cine", "out", "fight" } },
		-- (row: an Enemies row ticked, which writes enemy plates on for good.)
		{ "row", { "no", "yes" } },
	},
	cell = function(c)
		carried = {} -- (a fresh install: nothing saved)
		local own = c.yours == "on" and "1" or "0"
		cvars = { [ALL] = own, [NAMES] = own, [E] = own, [F] = own, [BODY] = "1", [PETS] = own, [OFF] = "0" }
		fight, cine, group, place = false, false, false, nil
		Load()
		ns.db.profileChosen = true
		if c.row == "yes" then ns.EnablePlateRow("Enemies", { [E:lower()] = true }) end
		place = c.place == "dungeon" and "Instances" or nil
		cine = true
		Pass()
		if c.leave == "fight" then Fight(true) end
		Pass(1)
		if c.leave == "out" then cine = false Pass() end
		W.Fire("PLAYER_LOGOUT")
		local function Say() return cvars[ALL] .. cvars[E] .. cvars[NAMES] end
		local saved = Say()
		carried = { CinematicDB, CinematicCharDB }
		fight, cine, place = false, false, nil
		Load()
		return ("saved %s, login %s"):format(saved, Say())
	end,
	expect = function(c)
		local own = c.yours == "on" and "1" or "0"
		local names = own
		if c.leave == "fight" and c.place == "world" then names = "1" end -- (locked in the fight: yours at the login)
		local enemy = (c.row == "yes" or own == "1") and "1" or "0"
		return ("saved %s%s%s, login %s%s%s"):format(own, own, names, own, enemy, own)
	end,
})

-- Every set of settings there is ------------------------------------------------
-- Each held on its own, then a logout: what's still not yours. (A new set is
-- in it by itself.) A refused write keeps yours saved for the next login.
do
	carried = {} -- (a fresh install: nothing saved)
	cvars = {}
	fight, cine, group, place = false, false, false, nil
	Load()
	-- (The stand-in's game takes every setting the sets write, yours "yours-ish": a number none of them writes.)
	local YOURS = "7"
	local function Held(how)
		local bad, sets = {}, 0
		for _, set in ipairs(ns.cvarSets) do
			if next(set.values) then
				for _, each in ipairs(ns.cvarSets) do if each.active then ns.ApplyCVarSet(each, false) end end
				ns.db.savedCVars = {}
				for cvar in pairs(set.values) do cvars[cvar] = YOURS end
				sets = sets + 1
				ns.ApplyCVarSet(set, true)
				if how == "refused" then
					-- (The game refuses plate and name settings, and says no fight's on: as after a /reload in one.)
					local real = C_CVar.SetCVar
					C_CVar.SetCVar = function(name, value)
						if not (name:find("^nameplate") or name:find("^UnitName")) then return real(name, value) end
					end
					W.Fire("PLAYER_LOGOUT")
					C_CVar.SetCVar = real
					for cvar in pairs(set.values) do
						if cvars[cvar] ~= YOURS and tostring(ns.db.savedCVars[cvar]) ~= YOURS then bad[#bad + 1] = cvar end
					end
				else
					W.Fire("PLAYER_LOGOUT")
					for cvar in pairs(set.values) do
						if cvars[cvar] ~= YOURS then bad[#bad + 1] = ("%s (%s)"):format(cvar, tostring(set.label)) end
					end
				end
			end
		end
		table.sort(bad)
		return bad, sets
	end
	Matrix.Run({
		name = "logout-sets",
		fixed = { client = client },
		dims = { { "write", { "taken", "refused" } } },
		cell = function(c)
			local bad, sets = Held(c.write)
			if #bad > 0 then print(("  %s, %d sets, %d left: %s"):format(c.write, sets, #bad, table.concat(bad, "; "))) end
			return #bad == 0 and (sets > 20 and "none left" or "too few sets") or "some left"
		end,
		pins = { { "", "none left" } },
	})
	-- Those saved with no set (ns.SaveCVar: the chat bubbles', the bad weather's view distance).
	Matrix.Run({
		name = "logout-saved",
		fixed = { client = client },
		dims = { { "cine", { "on", "off" } } },
		cell = function(c)
			for _, set in ipairs(ns.cvarSets) do if set.active then ns.ApplyCVarSet(set, false) end end
			ns.lastCinematic = c.cine == "on"
			ns.db.savedCVars = {}
			cvars.chatBubbles = "1"
			ns.SaveCVar("chatBubbles")
			SetCVar("chatBubbles", "0")
			W.Fire("PLAYER_LOGOUT")
			return "saved " .. cvars.chatBubbles
		end,
		pins = { { "", "saved 1" } },
	})
end
-- luacheck: pop
