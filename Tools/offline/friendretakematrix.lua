-- The nameplate settings CineMode needs on (it hides plates by fading them):
-- while CineMode is on they stay on, whatever changes them; out of it the
-- player's change wins, and it's theirs again as CineMode ends. The audit
-- kit's matrix; fix card Tools/audits/2026-12-12-friend-plates-retake.md:
--   python -I Tools/offline/run.py Tools/offline/friendretakematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/friendretakematrix.lua forever --base <ref>
-- The real plate pass (ns.UpdatePlates) and held settings on a stand-in game:
-- CineMode's change as Core.lua's tick does it, timers a frame later, the
-- settings the game flags secure refused in a fight to anything but its own
-- code (Forever's flags, Tools/engine/api/forever-cvars.txt; retail's not read
-- yet: the same ones here).
-- luacheck: push ignore 111 112 113 121 122 212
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

Load()
local Matrix = dofile("Tools/offline/matrix.lua")

-- Every writer against every set ---------------------------------------------
-- The call stacks as the game writes them (Tools/offline/heldcvarwho.lua has
-- the real ones, level by level).
local SETTING = "[Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Setting.lua]:286: in function <x:1>\n"
local SLASH = "[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:1235: in function <x:1>\n"
local function Key(name) return SETTING .. ('[%s]:12: in function <[string "%s"]:1>\n'):format(name, name) end
local WRITERS = { -- { the stack, the game's own code (a fight doesn't stop it) }
	options = { SETTING .. "[Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua]:652: in function <x:1>\n", true },
	console = { "", true },
	run = { '[SetCVar("x", 0)]:1: in function <[string "SetCVar("x", 0)"]:1>\n' .. SLASH, false },
	macro = { '[SetCVar("y", 0)]:1: in function <[string "SetCVar("y", 0)"]:1>\n' .. SLASH
		.. "[Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua]:400: in function <x:1>\n", false },
	addon = { "[Interface/AddOns/SomePlates/Plates.lua]:12: in function <x:1>\n", false },
	-- (An addon whose writes are put back anyway, its own support: Platynator's.)
	listed = { "[Interface/AddOns/Platynator/Core.lua]:9: in function <x:1>\n", false },
}
local function As(writer, fn)
	ns.OTHERS_CVAR_ADDONS = ns.OTHERS_CVAR_ADDONS or {}
	for folder in pairs(ns.OTHERS_CVAR_ADDONS) do ns.OTHERS_CVAR_ADDONS[folder] = nil end
	if writer[1] == WRITERS.listed[1] then ns.OTHERS_CVAR_ADDONS.Platynator = true end
	stack, secureWriter = writer[1], writer[2]
	fn()
	stack, secureWriter = "", false
	ns.OTHERS_CVAR_ADDONS.Platynator = nil
end
-- A set's setting: ours in CineMode, and what turns it off.
local SETS = { enemies = { E, "1", "0" }, players = { F, "1", "0" }, bars = { BODY, "0", "1" }, pets = { PETS, "1", "0" },
	offscreen = { OFF, "1", "0" } }
-- The rows that hold it, alone or grouped, and the place.
local function Rows(c)
	ns.db.nameAlwaysFriends = not c.group
	ns.db.plateAlwaysFriends = c.set == "bars"
	ns.db.plateAlwaysFriendlyMinions = c.set == "pets"
	ns.db.plateOffscreen = c.set == "offscreen" and "always" or "never"
	-- (Friendly plates in dungeons and raids: shown, or hidden, where CineMode
	-- switches friendly players' and their minions' off.)
	ns.db.plateInstanceFriends = c.place == "hidden" and "hide" or "show"
	ns.db.plateInstanceFriendlyMinions = ns.db.plateInstanceFriends
	place = c.place ~= "world" and "Instances" or nil
	Group(c.group)
	if not c.group then Wake() end
	Pass(2)
end
local function Cine(on) cine = on Pass(2) end
-- One change, in CineMode or out of it, in a fight or not, then CineMode the
-- other way and back: hit (a frame after), then (after the fight), next, last.
local function Change(c, Do, Show)
	c.group = c.with == "group"
	Rows(c)
	if c.cine == "on" then Cine(true) end
	if c.keep == "yes" then
		ns.KeepYourCVar(E)
		ns.KeepYourCVar(F)
		if c.set then ns.KeepYourCVar(SETS[c.set][1]) end
		Pass(2)
	end
	if c.fight == "in" then
		-- (As Core.lua: only a fight CineMode stays on through.)
		Fight(true)
		Pass(1)
	end
	local seen = { "was " .. Show() }
	Do()
	Frame(0.03)
	seen[#seen + 1] = "hit " .. Show()
	if c.fight == "in" then Fight(false) end
	Pass(2)
	seen[#seen + 1] = "then " .. Show()
	Cine(c.cine ~= "on")
	seen[#seen + 1] = "next " .. Show()
	Cine(c.cine == "on")
	seen[#seen + 1] = "last " .. Show()
	return table.concat(seen, ", ")
end

Matrix.Run({
	name = "plates-writers",
	fixed = { client = client },
	dims = {
		{ "writer", { "options", "console", "run", "macro", "addon", "listed" } },
		{ "set", { "enemies", "players", "bars", "pets", "offscreen" } },
		{ "cine", { "on", "off" } },
		{ "with", { "alone", "group" } },
		{ "place", { "world", "dungeon" } },
		{ "fight", { "no", "in" } },
		{ "keep", { "no", "yes" } },
	},
	-- (+ as CineMode needs it, - changed. The player's own is + to start with.)
	cell = function(c)
		local set = SETS[c.set]
		Reset("1", "1")
		return Change(c, function()
			As(WRITERS[c.writer], function() SetCVar(set[1], set[3]) end)
		end, function() return cvars[set[1]] == set[2] and "+" or "-" end)
	end,
	expect = function(c)
		local set = SETS[c.set]
		local flagged = SECURE[set[1]]
		-- (Held on for CineMode here? Friendly players' out of CineMode too: a
		-- Group members row in a group, the Friends row kept up for "bars".)
		local dungeon = c.place == "dungeon"
		local inCine = not dungeon or c.set == "players" or c.set == "offscreen"
			or c.set == "enemies" -- (since 2026-12-12: Tools/audits/2026-12-12-dungeon-enemy-plates.md)
		local outside = c.set == "players" and c.with == "group" and not dungeon
		local blocked = c.fight == "in" and flagged and not WRITERS[c.writer][2]
		local function Say(was, hit, after, next, last)
			return ("was %s, hit %s, then %s, next %s, last %s"):format(was, hit, after, next, last)
		end
		if blocked then return Say("+", "+", "+", "+", "+") end
		if c.keep == "yes" then return Say("+", "-", "-", "-", "-") end
		local theirs = c.writer == "listed" and "+" or "-"
		if c.cine == "on" then
			if not inCine then return Say("+", "-", "-", "-", "-") end
			return Say("+", c.fight == "in" and flagged and "-" or "+", "+", theirs, "+")
		end
		if outside and c.writer == "listed" then
			-- (Out of CineMode as before: put back, after a fight by the name.)
			return Say("+", c.fight == "in" and "-" or "+", "+", "+", "+")
		end
		return Say("+", "-", "-", inCine and "+" or "-", "-")
	end,
})

-- The game's three nameplate keys, as its Bindings files run them: each reads
-- the settings first. Both plate settings read, enemies then friendly players.
local KEYS = {
	ALLNAMEPLATES = function()
		local to = (cvars[E] == "1" and cvars[F] == "1") and "0" or "1"
		if cvars[E] ~= to then SetCVar(E, to) end
		if cvars[F] ~= to then SetCVar(F, to) end
	end,
	NAMEPLATES = function() SetCVar(E, cvars[E] == "1" and "0" or "1") end,
	FRIENDNAMEPLATES = function() SetCVar(F, cvars[F] == "1" and "0" or "1") end,
}
Matrix.Run({
	name = "plates-keys",
	fixed = { client = client },
	dims = {
		{ "key", { "ALLNAMEPLATES", "NAMEPLATES", "FRIENDNAMEPLATES" } },
		{ "presses", { 1, 2 } },
		{ "own", { "on", "off" } },
		{ "cine", { "on", "off" } },
		{ "with", { "alone", "group" } },
		{ "place", { "world", "dungeon", "hidden" } },
		{ "fight", { "no", "in" } },
	},
	cell = function(c)
		local own = c.own == "on" and "1" or "0"
		Reset(own, own)
		return Change(c, function()
			for i = 1, c.presses do
				if i > 1 then Frame(0.03) end
				As({ Key(c.key), true }, KEYS[c.key])
			end
		end, Read)
	end,
	expect = function(c)
		local own = c.own == "on" and "1" or "0"
		local world = c.place == "world"
		local rowOut = world and c.with == "group" and "1" or own -- (the Group members row, out of CineMode)
		-- What CineMode has each at (nil: not held), and whether ours stays.
		-- (Enemies in a dungeon too since 2026-12-12: 2026-12-12-dungeon-enemy-plates.md.)
		local cineE, cineF = "1", c.place == "hidden" and "0" or "1"
		local e, f = own, rowOut
		if c.cine == "on" then e, f = cineE or own, cineF end
		local was = e .. f
		-- (Yours out of CineMode after it, as the row or the key leaves it.)
		local yoursE, yoursF = own, rowOut
		-- (In CineMode a press turns yours over, ours staying on: since
		-- 2026-12-13, Tools/audits/2026-12-13-nameplate-keys.md. seenF: what the
		-- key goes by, 0 while a dungeon holds friendly plates off.)
		local seenF = cineF == "0" and "0" or own
		for _ = 1, c.presses do
			local fromE, fromF = e, f
			if c.cine == "on" then fromE, fromF = yoursE, seenF end
			local toE, toF = fromE, fromF
			if c.key == "ALLNAMEPLATES" then
				local to = (fromE == "1" and fromF == "1") and "0" or "1"
				toE, toF = to, to
			elseif c.key == "NAMEPLATES" then toE = fromE == "1" and "0" or "1"
			else toF = fromF == "1" and "0" or "1" end
			if c.cine == "off" then
				e, f, yoursE, yoursF = toE, toF, toE, toF
			else
				yoursE = toE
				if c.key ~= "NAMEPLATES" then
					seenF, yoursF = toF, toF
					if cineF == "0" then f = toF end
				end
			end
		end
		local inCine, out = cineE .. cineF, yoursE .. yoursF
		return ("was %s, hit %s, then %s, next %s, last %s"):format(was, e .. f, e .. f,
			c.cine == "on" and out or inCine, c.cine == "on" and inCine or out)
	end,
})

-- The same keys in CineMode, press by press: which way the game's message goes
-- (the last one left up: the game's, or ours in its place), yours, and yours out
-- of CineMode. own: enemies, friendly players. friends: held on by a row, not
-- held at all, or held off (a dungeon). Fix card 2026-12-13-nameplate-keys.md.
local said
UIErrorsFrame = { AddMessage = function(_, text) said = text end, Clear = function() said = nil end }
for _, side in ipairs({ "ENEMY", "FRIENDLY", "ALL" }) do
	for _, way in ipairs({ "ON", "OFF", "ON_AUTO" }) do
		_G["NAMEPLATES_MESSAGE_" .. side .. "_" .. way] = side .. " " .. way
	end
end
local SIDE = { ALLNAMEPLATES = "ALL", NAMEPLATES = "ENEMY", FRIENDNAMEPLATES = "FRIENDLY" }
Matrix.Run({
	name = "plates-keys-said",
	fixed = { client = client },
	dims = {
		{ "key", { "ALLNAMEPLATES", "NAMEPLATES", "FRIENDNAMEPLATES" } },
		{ "presses", { 1, 2, 3, 4 } },
		{ "own", { "00", "01", "10", "11" } },
		{ "friends", { "held", "unheld", "off" } },
		{ "always", { "on", "off" } },
		{ "fight", { "no", "in" } },
	},
	cell = function(c)
		Reset(c.own:sub(2), c.own:sub(1, 1))
		SetCVar("nameplateShowAll", c.always == "on" and "1" or "0")
		Rows({ place = c.friends == "off" and "hidden" or "world" })
		if c.friends == "unheld" then ns.db.nameAlwaysFriends = false Wake() end
		Cine(true)
		if c.fight == "in" then Fight(true) Pass(1) end
		local lines, held = {}, "held on"
		for i = 1, c.presses do
			As({ Key(c.key), true }, function()
				local on
				if c.key == "ALLNAMEPLATES" then on = not (cvars[E] == "1" and cvars[F] == "1")
				else on = cvars[c.key == "NAMEPLATES" and E or F] ~= "1" end
				KEYS[c.key]()
				UIErrorsFrame:AddMessage(SIDE[c.key] .. (not on and " OFF" or cvars.nameplateShowAll == "1" and " ON" or " ON_AUTO"))
			end)
			Frame(0.03)
			Frame(0.03)
			lines[i] = said
			if cvars[E] ~= "1" or c.friends == "held" and cvars[F] ~= "1" then held = "let go" end
		end
		if c.fight == "in" then Fight(false) end
		Pass(2)
		Cine(false)
		local out = Read()
		SetCVar("nameplateShowAll", "1")
		return ("%s, out %s, said %s"):format(held, out, table.concat(lines, ", "))
	end,
	expect = function(c)
		local e, f = c.own:sub(1, 1) == "1", c.own:sub(2) == "1"
		local seen = f and c.friends ~= "off" -- (held off: the key finds it off)
		local lines = {}
		for i = 1, c.presses do
			local on
			if c.key == "NAMEPLATES" then e = not e on = e
			elseif c.key == "FRIENDNAMEPLATES" then seen = not seen f, on = seen, seen
			else
				on = not (e and seen)
				e, seen, f = on, on, on
			end
			lines[i] = SIDE[c.key] .. (not on and " OFF" or c.always == "on" and " ON" or " ON_AUTO")
		end
		return ("held on, out %s%s, said %s"):format(e and "1" or "0", f and "1" or "0", table.concat(lines, ", "))
	end,
})

-- The same keys with Respect Blizzard setting ticked (Plates/FollowGame.lua;
-- fix card Tools/audits/2026-12-13-follow-game-settings.md): in CineMode a key
-- turns the player's own over for each ticked side, All nameplates both at
-- once, and says which way it went; a key covering no ticked side is Core.lua's own, the same turning over. own: enemies,
-- friendly players. The message: the game's, or ours in its place.
Matrix.Run({
	name = "plates-keys-respect",
	fixed = { client = client },
	dims = {
		{ "key", { "ALLNAMEPLATES", "NAMEPLATES", "FRIENDNAMEPLATES" } },
		{ "presses", { 1, 2, 3 } },
		{ "own", { "00", "01", "10", "11" } },
		{ "boxes", { "both", "enemy", "friendly", "none" } },
		{ "always", { "on", "off" } },
		{ "place", { "world", "dungeon" } },
		{ "fight", { "no", "in" } },
	},
	cell = function(c)
		Reset(c.own:sub(2), c.own:sub(1, 1))
		SetCVar("nameplateShowAll", c.always == "on" and "1" or "0")
		ns.db.followEnemyPlates = c.boxes == "both" or c.boxes == "enemy"
		ns.db.followFriendlyPlates = c.boxes == "both" or c.boxes == "friendly"
		c.group = false
		Rows(c)
		Cine(true)
		if c.fight == "in" then Fight(true) Pass(1) end
		local lines = {}
		for i = 1, c.presses do
			if i > 1 then Frame(0.03) end
			As({ Key(c.key), true }, function()
				KEYS[c.key]()
				local side, value = SIDE[c.key], cvars[c.key == "FRIENDNAMEPLATES" and F or E]
				UIErrorsFrame:AddMessage(side .. (value == "0" and " OFF" or c.always == "on" and " ON" or " ON_AUTO"))
			end)
			Frame(0.03)
			lines[i] = said
		end
		if c.fight == "in" then Fight(false) end
		Pass(2)
		local function Yours(cvar) return ns.db.savedCVars[cvar] or cvars[cvar] end
		local inCine = Yours(E) .. Yours(F)
		Cine(false)
		local out = Read()
		SetCVar("nameplateShowAll", "1")
		ns.db.followEnemyPlates, ns.db.followFriendlyPlates = false, false
		return ("yours %s, out %s, said %s"):format(inCine, c.boxes == "both" and out or "", table.concat(lines, ", "))
	end,
	expect = function(c)
		local e, f = c.own:sub(1, 1) == "1", c.own:sub(2) == "1"
		local E1, F1 = c.boxes == "both" or c.boxes == "enemy", c.boxes == "both" or c.boxes == "friendly"
		E1, F1 = E1 and c.key ~= "FRIENDNAMEPLATES", F1 and c.key ~= "NAMEPLATES"
		local lines = {}
		-- (No ticked side the key covers: Core.lua's own handling, the same turning over, both sides an All nameplates press covers.)
		local seen = f
		for i = 1, c.presses do
			local on
			if E1 or F1 then
				on = not ((e or not E1) and (f or not F1))
				if E1 then e = on end
				if F1 then f = on end
			elseif c.key == "NAMEPLATES" then e = not e on = e
			elseif c.key == "FRIENDNAMEPLATES" then seen = not seen f, on = seen, seen
			else on = not (e and seen) e, seen, f = on, on, on end
			lines[i] = SIDE[c.key] .. (not on and " OFF" or c.always == "on" and " ON" or " ON_AUTO")
		end
		local yours = (e and "1" or "0") .. (f and "1" or "0")
		return ("yours %s, out %s, said %s"):format(yours, c.boxes == "both" and yours or "", table.concat(lines, ", "))
	end,
})

-- What comes between ---------------------------------------------------------
-- Both plate settings off at once by hand (no stack: the console), and what
-- comes after. An outcome is enemy + friendly players' plates (1 on, 0 off) at:
--   cine    CineMode on (and after the change, when made there)
--   mid     after what `way` does in CineMode (else the same as cine)
--   out     CineMode off
--   again   CineMode on again
--   end     CineMode off again
--   gone    every row let go (out of the group): yours
local function Cell(c)
	Reset(c.own == "on" and "1" or "0")
	-- (group: the Group members row, its default ticks, in a group: held out of
	-- CineMode too. names: the Friends row's Names alone, held in CineMode only.)
	if c.holds == "names" then ns.db.nameAlwaysFriends = true end
	Group(c.holds == "group")
	Pass()
	if c.change == "out" then Write("0") end
	cine = true
	Pass()
	if c.change == "cine" then Write("0") end
	local seen = { "cine " .. Read() }
	if c.way == "twice" then
		Write("1")
	elseif c.way == "keep" then
		ns.KeepYourCVar(F)
		Pass()
	elseif c.way == "dungeon" or c.way == "dungeonshow" then
		ns.db.plateInstanceFriends = c.way == "dungeon" and "hide" or "show"
		place = "Instances"
		Pass()
		place = nil
		Pass()
	elseif c.way == "fightexit" then
		-- (Core's fight start, before the lockdown: LetGoForFight.)
		ns.plates.LetGoForFight()
		cine = false
		Fight(true)
		Pass()
		Fight(false)
		cine = true
		Pass()
	elseif c.way == "fightstay" then
		Fight(true)
		Pass()
		Fight(false)
		Pass()
	end
	seen[#seen + 1] = "mid " .. Read()
	if c.way == "fightoff" then
		Fight(true)
		cine = false
		Pass()
		Fight(false)
	end
	cine = false
	Pass()
	seen[#seen + 1] = "out " .. Read()
	if c.way == "ours" and ns.db.cvarsLeftAlone then
		ns.UseOurCVar(F)
		Pass()
	end
	if c.way == "fighton" then
		Fight(true)
		cine = true
		Pass()
		Fight(false)
	end
	cine = true
	Pass()
	seen[#seen + 1] = "again " .. Read()
	if c.way == "regroup" then
		Group(false)
		Pass()
		Group(c.holds == "group")
		Pass()
	end
	cine = false
	Pass()
	seen[#seen + 1] = "end " .. Read()
	ns.db.nameAlwaysFriends = false
	Group(false)
	Pass()
	seen[#seen + 1] = "gone " .. Read()
	return table.concat(seen, ", ")
end
Matrix.Run({
	name = "friend-retake",
	fixed = { client = client },
	dims = {
		{ "holds", { "group", "names" } },
		{ "own", { "off", "on" } },
		{ "change", { "none", "cine", "out" } },
		{ "way", { "plain", "twice", "keep", "ours", "regroup", "dungeon", "dungeonshow", "fightexit", "fightstay",
			"fightoff", "fighton" } },
	},
	cell = Cell,
	pins = {
		{ "own=off", "cine 11, mid 11, out 00, again 11, end 00, gone 00" },
		{ "own=on", "cine 11, mid 11, out 01, again 11, end 01, gone 01" },
		{ "holds=group own=off change=none", "cine 11, mid 11, out 01, again 11, end 01, gone 00" },
		{ "own=off way=keep", "cine 11, mid 10, out 00, again 10, end 00, gone 00" },
		{ "own=on change=none way=keep", "cine 11, mid 11, out 01, again 11, end 01, gone 01" },
		-- (Yours off, in CineMode or out of it: on all through CineMode, off
		-- each time it ends, the row's hold still on.)
		{ "change=cine", "cine 11, mid 11, out 00, again 11, end 00, gone 00" },
		{ "change=out", "cine 11, mid 11, out 00, again 11, end 00, gone 00" },
		{ "change=cine way=keep", "cine 11, mid 10, out 00, again 10, end 00, gone 00" },
		{ "change=out way=keep", "cine 11, mid 10, out 00, again 10, end 00, gone 00" },
		-- (Use ours pressed out of CineMode: the row's hold again, yours once it lets go.)
		{ "holds=group change=cine way=ours", "cine 11, mid 11, out 00, again 11, end 01, gone 00" },
		{ "holds=group change=out way=ours", "cine 11, mid 11, out 00, again 11, end 01, gone 00" },
	},
})

-- A logout or a /reload, in CineMode (a fight or not) or just out of it: what
-- the game keeps (left) and what we saved, then logged in again in the group
-- with CineMode on, off, and the group left. The enemy row ticked (its login
-- write, db.cvarsOurs): enemy plates unticked stay off, the 2026-11-29 case.
-- (After a login the Group members row holds friendly players' on out of
-- CineMode too, as at every login before.)
local function Leave(c, Do)
	Reset("0")
	ns.db.cvarsOursChars = nil
	if ns.chardb then ns.chardb.cvarsOurs = nil end
	ns.db.plateAlwaysEnemies = true
	ns.db.profileChosen = true -- (the login writes ours again only then)
	ns.EnablePlateRow("Enemies", { [E:lower()] = true })
	Group(true)
	Pass()
	cine = true
	Pass()
	if c.leave == "fight" or c.leave == "fightstill" then Fight(true) end
	Do()
	Pass(1)
	if c.leave == "out" then
		cine = false
		Pass()
	end
	W.Fire("PLAYER_LOGOUT")
	carried = { CinematicDB, CinematicCharDB }
	cine = false
	if c.leave ~= "fightstill" then fight = false end
	return Read()
end
Matrix.Run({
	name = "friend-retake-login",
	fixed = { client = client },
	dims = {
		{ "change", { "none", "key", "options", "addon", "retaken" } },
		-- (fight: a /reload in a fight, over by the login; fightstill: not yet.)
		{ "leave", { "cine", "fight", "fightstill", "out" } },
	},
	cell = function(c)
		local left = Leave(c, function()
			if c.change == "key" then As({ Key("ALLNAMEPLATES"), true }, KEYS.ALLNAMEPLATES)
			elseif c.change ~= "none" then
				As(WRITERS[c.change == "addon" and "addon" or "options"], function()
					SetCVar(E, "0")
					SetCVar(F, "0")
				end)
			end
			if c.change == "retaken" then
				Pass(1)
				cine = false
				Pass()
				cine = true
				Pass()
			end
		end)
		Load()
		carried = nil
		if c.leave == "fightstill" then
			Pass(1)
			Fight(false)
		end
		group = true
		Wake()
		Pass()
		local login = Read()
		cine = true
		Pass()
		local on = Read()
		cine = false
		Pass()
		local off = Read()
		Group(false)
		Pass()
		return ("left %s, login %s, cine %s, out %s, gone %s"):format(left, login, on, off, Read())
	end,
	expect = function(c)
		-- (Yours off for both, the Enemies row's own write on, the Group members
		-- row holding friendly players' on out of CineMode too.)
		local theirs = c.change == "options" or c.change == "retaken"
		-- (An addon's off is yours too, in a fight as out of one.)
		if c.change == "addon" then theirs = true end
		local e = theirs and "0" or "1"
		-- (The logout gives yours back, CineMode on or not, in a fight too:
		-- Tools/audits/2026-12-12-logout-lets-go.md.)
		-- (The key turned yours, both off, on: 2026-12-13-nameplate-keys.md.)
		local yours = c.change == "key" and "1" or "0"
		return ("left %s%s, login %s1, cine 11, out %s1, gone %s%s"):format(yours, yours, e, e, e, yours)
	end,
})
-- luacheck: pop
