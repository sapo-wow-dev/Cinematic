-- /cine debug dungeonplates realenemies (Dev/DungeonPlatesTest.lua) on the
-- stand-in with pretend time, the real plate pass and held settings:
--   python -I Tools/offline/run.py Tools/offline/dungeonenemykit.lua [forever|retail] < /dev/null
-- Good: every verdict passes. With the hold taken out (before 2026-12-12's
-- fix): the hold's and the plate's verdicts must fail. KIT_LOG=1 prints its log.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(detail) .. ")")
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now, timers, tickers, cvars, cine = 100, {}, {}, {}, false
GetTime = function() return now end
local function Get(name) return cvars[name] or "0" end
local function Set(name, value)
	local was = Get(name)
	cvars[name] = tostring(value)
	if was ~= cvars[name] then wow.Fire("CVAR_UPDATE", name, cvars[name]) end
	return true
end
GetCVar, SetCVar = Get, Set
C_CVar.GetCVar, C_CVar.SetCVar = Get, Set
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then
				table.remove(tickers, i)
			elseif t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
		ns.UpdatePlates(cine, 0.1)
		if cine ~= ns.lastCinematic then
			ns.lastCinematic = cine
			ns.plates.FriendsYours(cine)
		end
	end
end
InCombatLockdown = function() return false end
Screenshot = function() end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.noRealLayout = true
IsInInstance = function() return true, "party" end
ns.PlateSuffix = function() return "Instances" end
ns.GetPlaceType = function() return "dungeon" end
UnitExists = function(unit) return unit == "target" or unit == "player" end
UnitCanAttack = function(_, unit) return unit == "target" end
UnitIsDeadOrGhost = function() return false end
local plate = { UnitFrame = { IsVisible = function() return true end, GetEffectiveAlpha = function() return 1 end } }
-- (Its rows by their ticks alone, not by the game's own options, which are off in this setup: Respect Blizzard setting,
-- on for everyone since 2026-12-15, holds an enemy plate back when the game's enemy plates are off, Plates/FollowGame.lua.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs = false, false, false
ns.db.followEnemyNames, ns.db.followFriendlyNames, ns.db.followFriendlyNPCNames = false, false, false
for _, broken in ipairs({ false, true }) do
	if broken then ns.EnemyPlatesForcedHere = function() return false end end
	cine = false
	ns.db.handlePlates = true
	Advance(10)
	ns.db.savedCVars = {}
	-- (Started in CineMode in a dungeon, as the user plays: yours are held then,
	-- and must come back exactly. q7589 left four changed.)
	local OWN = { nameplateShowEnemies = "0", nameplateShowFriendlyNPCs = "1", nameplateShowFriendlyPlayerPets = "1",
		nameplateShowFriendlyPlayerMinions = "1", nameplateShowFriendlyPlayers = "0" }
	for name, value in pairs(OWN) do Set(name, value) end
	cine = true
	Advance(10)
	-- (The game's: an enemy's plate only with its setting on. Put in for the
	-- test's own asks alone, the pass has no such plate to work on.)
	C_NamePlate.GetNamePlateForUnit = function(unit)
		if unit ~= "target" or not debugstack():find("DungeonPlatesTest", 1, true) then return nil end
		return Get("nameplateShowEnemies") == "1" and plate or nil
	end
	debugstack = function() return debug.traceback() end
	ns.TestKitRun("dungeonplates realenemies")
	Advance(90)
	local log = CinematicDB.dungeonPlatesLog or {}
	local pass, fail, done = 0, 0, nil
	for _, line in ipairs(log) do
		if line:find("  verdict PASS", 1, true) then pass = pass + 1 end
		if line:find("  verdict FAIL", 1, true) then fail = fail + 1 end
		done = line:match("DONE: .*") or done
		if os.getenv("KIT_LOG") then print("  log: " .. line) end
	end
	cine = false
	Advance(10)
	local changed = {}
	for name, value in pairs(OWN) do
		if Get(name) ~= value then changed[#changed + 1] = name .. " " .. value .. " -> " .. Get(name) end
	end
	Check("your own settings back exactly", #changed == 0, table.concat(changed, ", "))
	Check(broken and "without the hold: told" or "DONE, every verdict passes",
		done ~= nil and (broken and fail == 2 and pass == 2 or not broken and pass == 4 and fail == 0)
		and Get("nameplateShowEnemies") == "0" and not cine, ("%d pass, %d fail, yours %s; %s"):format(pass, fail,
			Get("nameplateShowEnemies"), tostring(done)))
end
-- What q7589 left, put right: held by CineMode or not, once, yours since left alone.
for _, held in ipairs({ false, true }) do
	CinematicDB.dungeonPlatesRepaired = nil
	Set("nameplateShowEnemies", "1")
	for _, name in ipairs({ "nameplateShowFriendlyNPCs", "nameplateShowFriendlyPlayerPets" }) do Set(name, "0") end
	Set("nameplateShowFriendlyPlayerMinions", "1")
	cine = held
	Advance(10)
	ns.DungeonPlatesRepair()
	cine = false
	Advance(10)
	local function Now() return Get("nameplateShowEnemies") .. Get("nameplateShowFriendlyNPCs")
		.. Get("nameplateShowFriendlyPlayerPets") .. Get("nameplateShowFriendlyPlayerMinions") end
	local first = Now()
	Set("nameplateShowEnemies", "1")
	ns.DungeonPlatesRepair()
	Check("the repair" .. (held and ", held" or ""), first == "0111" and Now() == "1111", first .. " then " .. Now())
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122
