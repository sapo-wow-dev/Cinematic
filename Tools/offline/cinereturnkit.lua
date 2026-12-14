-- /cine debug cinereturn (Dev/DuelTargetTest.lua) on the stand-in with
-- pretend time and frames, the real plate pass and held settings:
--   python -I Tools/offline/run.py Tools/offline/cinereturnkit.lua [forever|retail] < /dev/null
-- Good game: every verdict passes. A pretend game that takes a 200 ms frame
-- as friendly players' bars come on: the comparison must FAIL. KIT_LOG=1
-- prints its log.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(detail) .. ")")
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now, timers, tickers, cvars, cine, hitch, pending = 100, {}, {}, {}, false, false, 0
GetTime = function() return now end
local function Get(name) return cvars[name] or "0" end
local function Set(name, value)
	local was = Get(name)
	cvars[name] = tostring(value)
	if was ~= cvars[name] then
		if hitch and name == "nameplateShowOnlyNameForFriendlyPlayerUnits" and cvars[name] == "0" and cine then pending = 0.2 end
		wow.Fire("CVAR_UPDATE", name, cvars[name])
	end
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
		local step = 0.02 + pending
		pending = 0
		now = now + step
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then table.remove(tickers, i)
			elseif t.next <= now then t.next = now + t.every t.fn(t) end
		end
		ns.UpdatePlates(cine, step)
		if cine ~= ns.lastCinematic then
			ns.lastCinematic = cine
			ns.plates.FriendsYours(cine)
		end
		if ns.cineReturnMeter then ns.cineReturnMeter(nil, step) end
	end
end
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
UnitOnTaxi = function() return false end
UnitIsPVPFreeForAll = function() return false end
Screenshot = function() end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.noRealLayout = true
ns.PlateSuffix = function() return "" end
ns.GetPlaceType = function() return "world" end
local count = ns.TestKit.PlateCount
ns.TestKit.PlateCount = function() if Get("nameplateShowFriendlyPlayers") == "1" then return 5, 2 end return count() end
for _, slow in ipairs({ false, true }) do
	hitch = slow
	ns.db.handlePlates, ns.db.duelPlates, ns.db.emoteVision = true, true, true
	-- (As the user's: plates on in the game's own settings, every row ticked.)
	Set("nameplateShowOnlyNameForFriendlyPlayerUnits", "1")
	Set("nameplateShowFriendlyPlayers", "1")
	cine = true
	Advance(5)
	ns.TestKitRun("cinereturn")
	Advance(150)
	local pass, fail, skip, done = 0, 0, 0, nil
	for _, line in ipairs(CinematicDB.cineReturnLog or {}) do
		if line:find("  verdict PASS", 1, true) then pass = pass + 1 end
		if line:find("  verdict FAIL", 1, true) then fail = fail + 1 end
		if line:find("  verdict SKIP", 1, true) then skip = skip + 1 end
		done = line:match("DONE: .*") or done
		if os.getenv("KIT_LOG") then print("  log: " .. line) end
	end
	Check(slow and "bars cost a frame: told" or "nothing slow: both pairs compared", done ~= nil
		and (slow and fail >= 1 or not slow and fail == 0 and pass >= 6 and skip == 0), ("%d pass %d fail %d skip; %s"):format(pass, fail, skip, tostring(done)))
	Check("settings and CineMode back", ns.db.duelPlates == true and ns.db.emoteVision == true and cine, "")
	cine = false
	Advance(5)
	Check("game settings back", Get("nameplateShowOnlyNameForFriendlyPlayerUnits") == "1"
		and Get("nameplateShowFriendlyPlayers") == "1", Get("nameplateShowOnlyNameForFriendlyPlayerUnits")
			.. Get("nameplateShowFriendlyPlayers"))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122
