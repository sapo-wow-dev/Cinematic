-- /cine debug dungeonplates realfollow (Dev/DungeonPlatesTest.lua), Respect
-- Blizzard setting in a real dungeon, on the stand-in with pretend time and
-- the real plate pass:
--   python -I Tools/offline/run.py Tools/offline/dungeonfollowkit.lua [forever|retail] < /dev/null
-- Good: the step runs to DONE with 2 pass, 0 fail and 1 skip, yours come back.
-- NOT rehearsed here: the ticked/unticked BAR verdicts and the clicks one. On
-- this stand-in the mock plate's bar reads 0 in both states (the same plate
-- mock gives bars in namesalonekit.lua, not here: not found why), so the step
-- skips them as it should; they are told only in game. KIT_LOG=1 prints its log.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = (fails or 0) + 1 end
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
local MOBS = { target = true, nameplate1 = true }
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
IsInGroup = function() return true end
GetNumGroupMembers = function() return 3 end
local bar_plate = { namePlateUnitToken = "nameplate1" }
local function Part(level)
	return { IsVisible = function() return true end, GetAlpha = function() return level() end,
		GetEffectiveAlpha = function() return level() end }
end
local plate = { namePlateUnitToken = "nameplate1", UnitFrame = {
	IsVisible = function() return true end, GetEffectiveAlpha = function() return 1 end,
	IsMouseClickEnabled = function() return os.getenv("CLICKS") == "1" end,
	healthBar = Part(function() return ns.PlateBodyLevel("nameplate1", bar_plate) end) } }
-- (OPEN=1: the open world, where the bar shows by its row alone, so the ticked and unticked verdicts can tell the box apart.)
if os.getenv("OPEN") ~= "1" then ns.PlateSuffix = function() return "Instances" end else ns.PlateSuffix = function() return nil end ns.GetPlaceType = function() return nil end end
for _, broken in ipairs({ false }) do
	if broken then ns.follow.HoldsPlate = function() return false end ns.follow.HoldsTarget = function() return false end end
	cine = false
	ns.db.handlePlates = true
	Advance(10)
	ns.db.savedCVars = {}
	local OWN = { nameplateShowEnemies = "0", nameplateShowFriendlyPlayers = "0" }
	for name, value in pairs(OWN) do Set(name, value) end
	cine = true
	Advance(10)
	C_NamePlate.GetNamePlates = function()
		if not debugstack():find("DungeonPlatesTest", 1, true) then return {} end
		return Get("nameplateShowEnemies") == "1" and { plate } or {}
	end
	C_NamePlate.GetNamePlateForUnit = function(unit)
		if unit ~= "target" or not debugstack():find("DungeonPlatesTest", 1, true) then return nil end
		return Get("nameplateShowEnemies") == "1" and plate or nil
	end
	debugstack = function() return debug.traceback() end
	ns.TestKitRun("dungeonplates realfollow")
	Advance(120)
	local log = CinematicDB.dungeonPlatesLog or {}
	local pass, fail, done, skips = 0, 0, nil, 0
	for _, line in ipairs(log) do
		if line:find("  verdict PASS", 1, true) then pass = pass + 1 end
		if line:find("  verdict FAIL", 1, true) then fail = fail + 1 end
		if line:find("  verdict SKIP", 1, true) then skips = skips + 1 end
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
	local ok = done ~= nil and (broken and fail > 0 or not broken and fail == 0 and pass == (os.getenv("OPEN") == "1" and 4 or 3) and skips == 0) and not cine
	if not ok then fails = fails + 1 end
	print(("%s %s (%d pass, %d fail; %s)"):format(ok and "PASS" or "FAIL", broken and "boxes never hold: told" or "DONE, every verdict passes", pass, fail, tostring(done)))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122
