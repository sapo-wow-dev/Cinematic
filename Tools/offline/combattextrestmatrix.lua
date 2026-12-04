-- Combat Text Style (Style/CombatTextStyle.lua) at rest (the rest sleep,
-- 2026-12-03), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/combattextrestmatrix.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.combatTextEvents: the
-- page's refresh every 2 s while a game setting is held; the numbers'
-- holder loop let go at the next once-a-second look) and "new" (a refresh
-- on the game's numbers settings changing (CVAR_UPDATE), the settings
-- changing, the combat log's lines turned off or on
-- (C_CombatLog.SetFilteredEventsEnabled), your group; the holder loop let
-- go as its last number goes). Your damage drawn by us (the game's damage
-- numbers held off). After each wake path (the game's damage numbers turned
-- on by something else, the combat log tab turning the log's lines off, a
-- hit of yours drawn, the damage row put back to the game's), what shows
-- (the game's numbers settings, the log's lines, your hits drawn) must read
-- the same in both (FAIL: the new asleep where the old acted). Then 20 s
-- standing still: the new runs nothing. PASS or FAIL.
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/combattextrestmatrix.lua", client)
	clock.RestCheck("rest runs", oldRuns, newRuns, 0, 10)
	-- (The holder's frames after a hit: the new stops as its number goes,
	-- the old at the next look, up to a second on.)
	local old, new = oldRuns["holder frames after a hit"], newRuns["holder frames after a hit"]
	clock.Check(("the holder loop after a hit: new %s frames, old %s (fewer)"):format(tostring(new), tostring(old)),
		old and new and new < old)
	clock.Done()
	return
end

local cvars = { floatingCombatTextCombatDamage = "1", floatingCombatTextCombatDamage_v2 = "1",
	floatingCombatTextCombatHealing = "1", floatingCombatTextCombatHealing_v2 = "1", enableFloatingCombatText = "1" }
local logOn = true
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	clock.Install()
	issecretvalue = function() return false end
	GetCVar = function(name) return cvars[name] or "1" end
	SetCVar = function(name, value)
		cvars[name] = tostring(value)
		stub.Fire("CVAR_UPDATE", name, tostring(value))
	end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = GetCVar
	C_CVar.SetCVar = SetCVar
	C_CombatLog = { AreFilteredEventsEnabled = function() return logOn end,
		SetFilteredEventsEnabled = function(on) logOn = on and true or false end }
	UnitClass = function() return "SOMEONE", "SOMEONE" end
	bit = bit or {
		band = function(a, b)
			local r, p = 0, 1
			for _ = 1, 31 do
				if a % 2 == 1 and b % 2 == 1 then r = r + p end
				a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
			end
			return r
		end,
		bnot = function(a) return 4294967295 - a end,
	}
	UnitGUID = function(unit) if unit == "target" or unit == "nameplate1" then return "Creature-1" end end
	UnitCanAttack = function(_, unit) return unit == "target" or unit == "nameplate1" end
	UnitIsUnit = function(a, b)
		if a == b then return true end
		return (a == "nameplate1" and b == "target") or (a == "target" and b == "nameplate1")
	end
	UnitExists = function(unit) return unit == "target" or unit == "nameplate1" end
	IsInGroup, IsInRaid = function() return false end, function() return false end
	UnitIsTapDenied = function() return false end
	InCombatLockdown = function() return false end
	local plate = stub.CreateFrame("Frame", nil, UIParent)
	C_NamePlate = C_NamePlate or {}
	C_NamePlate.GetNamePlateForUnit = function(unit) if unit == "nameplate1" then return plate end end
	C_NamePlate.GetNamePlates = function() return { plate } end
	stub.Methods.RegisterUnitEvent = function(self, event, ...)
		self._events[event] = true
		self._units = self._units or {}
		self._units[event] = { ... }
	end
	CinematicDB = { styleGeneral = true, combatTextStyle = true, combatTextNumbers = true,
		combatTextDamageBy = "ours", combatTextHealBy = "game", combatTextPetBy = "game" }
end)
-- luacheck: pop
if which == "old" then ns.perfOld = { combatTextEvents = true } end
clock.Watch(wow, { "Style/CombatTextStyle.lua" })

local function Send(event, unit, ...)
	for _, frame in ipairs(wow.frames) do
		local handler = frame._events[event] and frame._scripts.OnEvent
		local units = frame._units and frame._units[event]
		local wants = not units
		for _, each in ipairs(units or {}) do if each == unit then wants = true end end
		if handler and wants then pcall(handler, frame, event, unit, ...) end
	end
end
local function Line() wow.Fire("COMBAT_LOG_MESSAGE", "|Ky1|k", 0.7, 0.7, 0.7, 0) end
local function Spell() Send("UNIT_COMBAT", "nameplate1", "WOUND", "", 120, 64) end

wow.Fire("PLAYER_ENTERING_WORLD", true, false)
Line()
clock.Advance(5)
local function Shows(name)
	clock.Obs(name, ("game damage numbers %s/%s, log lines %s, hits drawn as yours %d"):format(
		cvars.floatingCombatTextCombatDamage, cvars.floatingCombatTextCombatDamage_v2, tostring(logOn),
		ns.combatTextWhose.mine))
end
Shows("start: your damage ours")

-- The game's damage numbers turned on by something else (an options reset, an addon).
SetCVar("floatingCombatTextCombatDamage", "1")
clock.Advance(2.5)
Shows("the game's damage numbers turned on elsewhere")
-- The combat log tab hidden: the game turns the log's lines off.
C_CombatLog.SetFilteredEventsEnabled(false)
clock.Advance(2.5)
Shows("the log's lines turned off by the game")

-- A hit of yours (its line in the same instant): drawn, then gone.
-- (The holder: the page's frame on WorldFrame; its frames counted while shown with its loop.)
local holders = {}
for _, frame in ipairs(wow.frames) do
	if frame._parent == WorldFrame then holders[#holders + 1] = frame end
end
Spell()
Line()
local holderFrames = 0
for _ = 1, 180 do
	clock.Frame()
	for _, frame in ipairs(holders) do
		if frame._shown and frame._scripts.OnUpdate then holderFrames = holderFrames + 1 end
	end
end
print(("RUNS holder frames after a hit %d"):format(holderFrames))
Shows("a hit of yours, 6 s on")

-- Standing still.
clock.Reset()
clock.Advance(20)
clock.Runs("rest runs", "Style/CombatTextStyle.lua")
Shows("after standing still")

-- The damage row put back to the game's (the page, SETTINGS_CHANGED).
ns.db.combatTextDamageBy = "game"
ns.BumpSettings()
clock.Advance(2.5)
Shows("the damage row the game's again")
clock.Check("no errors in the page's loops", not tostring(clock.lastError or ""):find("CombatText", 1, true),
	clock.lastError)
clock.Done()
