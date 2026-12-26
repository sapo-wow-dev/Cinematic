-- /cine debug dungeonplates realname (Dev/DungeonPlatesTest.lua) on the stand-in with pretend time, the real name
-- and plate passes and held settings:
--   python -I Tools/offline/run.py Tools/offline/dungeontargetnamekit.lua [forever|retail] < /dev/null
-- Good: every verdict passes; with the hold taken out (before 2026-12-26's fix) its verdicts fail. The plate is a
-- mock, its name shown by the game's own rule (CompactUnitFrame's ShouldShowName). KIT_LOG=1 prints the log.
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
		ns.UpdateCVars(cine)
		ns.UpdatePlates(cine, 0.1)
		if ns.gameNames then ns.gameNames() end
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
local up = false
ns.gameNames = function()
	up = Get("nameplateForceShowUnitName") == "1" or Get("UnitNameHostleNPC") == "1" or Get("UnitNameNPC") == "1"
		or Get("UnitNameFocused") == "1"
end
local name = { IsVisible = function() return up end, IsShown = function() return up end,
	GetEffectiveAlpha = function() return 1 end }
local plate = { UnitFrame = { name = name, IsVisible = function() return true end,
	GetEffectiveAlpha = function() return 1 end } }
debugstack = function() return debug.traceback() end
-- (For the test's own asks alone: the pass has no such plate to work on.)
C_NamePlate.GetNamePlateForUnit = function(unit)
	return unit == "target" and debug.traceback():find("DungeonPlatesTest", 1, true) and plate or nil
end
local Suffix = ns.PlateSuffix
for _, broken in ipairs({ false, true }) do
	cine = false
	Advance(10)
	ns.db.savedCVars = {}
	Set("UnitNameFocused", "0")
	Set("UnitNameNPC", "1")
	-- (Without the fix: the setting left out of ours, as before it.)
	ns.db.cvarsLeftAlone = broken and { UnitNameFocused = true } or {}
	cine = true
	Advance(10)
	ns.TestKitRun("dungeonplates realname")
	Advance(20)
	wow.Fire("PLAYER_TARGET_CHANGED")
	Advance(100)
	local pass, fail, done = 0, 0, nil
	for _, line in ipairs(CinematicDB.dungeonPlatesLog or {}) do
		if line:find("  verdict PASS", 1, true) then pass = pass + 1 end
		if line:find("  verdict FAIL", 1, true) then fail = fail + 1 end
		done = line:match("DONE: .*") or done
		if os.getenv("KIT_LOG") then print("  log: " .. line) end
	end
	cine = false
	Advance(10)
	Check(broken and "without the hold: told" or "DONE, every verdict passes",
		done ~= nil and (broken and fail == 2 or not broken and pass == 4 and fail == 0), ("%d pass, %d fail; %s"):format(
			pass, fail, tostring(done)))
	Check("yours back", Get("UnitNameFocused") == "0" and Get("UnitNameNPC") == "1" and ns.PlateSuffix == Suffix,
		Get("UnitNameFocused") .. Get("UnitNameNPC"))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122
