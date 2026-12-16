-- /cine debug platecascade rehearsed (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/platecascade.lua < /dev/null
-- Dev/PlateCascadeTest.lua through the kit with pretend time, on a pretend game
-- with two models of its plate settings: "none" (a Minions setting changes
-- alone) and "cascade" (the game sets the pets, guardians and totems to the
-- Minions value as it is written). In both the test must finish, say
-- left / REWROTE rightly for each pair and direction, and put the player's
-- values back exactly; it must not write when in a fight. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local PAIRS = {
	{ "nameplateShowEnemyMinions", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems" },
	{ "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" },
}

local function RunCase(model)
	print("== model: " .. model)
	local now, timers, cvars, writes = 100, {}, {}, {}
	-- The player's own values: odd on purpose (parent 0, kids 1 1 0; parent 1, kids 0 1 0).
	local yours = {
		nameplateShowEnemyMinions = "0", nameplateShowEnemyPets = "1", nameplateShowEnemyGuardians = "1", nameplateShowEnemyTotems = "0",
		nameplateShowFriendlyPlayerMinions = "1", nameplateShowFriendlyPlayerPets = "0", nameplateShowFriendlyPlayerGuardians = "1",
		nameplateShowFriendlyPlayerTotems = "0",
	}
	for k, v in pairs(yours) do cvars[k] = v end
	local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
		GetTime = function() return now end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + (delay or 0), fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local ticker = {}
			function ticker:Cancel() self.off = true end
			local function Tick() if not ticker.off then fn(ticker) C_Timer.After(every, Tick) end end
			C_Timer.After(every, Tick)
			return ticker
		end
		InCombatLockdown = function() return false end
		local realGet, realSet = GetCVar, SetCVar
		GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return realGet(name) end
		SetCVar = function(name, value)
			if cvars[name] == nil then return realSet(name, value) end
			value = tostring(value)
			writes[#writes + 1] = name .. "=" .. value
			cvars[name] = value
			if model == "cascade" then
				for _, p in ipairs(PAIRS) do
					if p[1] == name then for i = 2, 4 do cvars[p[i]] = value end end
				end
			end
		end
	end)
	ns.IsCineModeOn = function() return false end
	ns.lastCinematic = false
	Cinematic_ToggleCineMode = function() end
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function() end
	ns.HandleSlash("debug platecascade full")
	local log
	for _ = 1, 120 / 0.05 do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, t in ipairs(due) do pcall(t.fn) end
		log = CinematicDB.plateCascadeTestLog
		if log and tostring(log[#log]):find("DONE", 1, true) then break end
	end
	local text = table.concat(log or {}, "\n")
	local bad = {}
	for line in text:gmatch("[^\n]*verdict FAIL[^\n]*") do bad[#bad + 1] = line end
	Check("finished, no FAIL", text:find("DONE: ", 1, true) and #bad == 0, bad[1] or "")
	local word = model == "cascade" and "REWROTE" or "left"
	for _, key in ipairs({ "enemy", "friendly" }) do
		Check(key .. " went on: " .. word, text:find(key .. ": the game " .. word .. " its kids when the parent went on", 1, true) ~= nil)
		Check(key .. " went off: " .. word, text:find(key .. ": the game " .. word .. " its kids when the parent went off", 1, true) ~= nil)
	end
	local same = true
	for k, v in pairs(yours) do if cvars[k] ~= v then same = false print("   not back: " .. k .. " " .. cvars[k] .. " was " .. v) end end
	Check("the player's eight settings are back exactly", same)
	if not (text:find("DONE: ", 1, true)) or #bad > 0 then for _, line in ipairs(log or {}) do print("   | " .. line) end end
end
RunCase("none")
RunCase("cascade")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
