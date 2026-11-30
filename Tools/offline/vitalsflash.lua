-- The game's "Do Not Flash Screen at Low Health" held ticked while Vitals
-- Vision is on (Atmosphere/LowHealth.lua, 2026-11-30): the in-game kit test
-- /cine debug vitalsflash run through on the stand-in, with a CVar store that
-- reads back what's written, then logout from a fresh login.
-- python -I Tools/offline/run.py Tools/offline/vitalsflash.lua
-- luacheck: ignore 111 112 113 121 122
local fails = 0
local function Check(label, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. label .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, text)
	for _, line in ipairs(log or {}) do
		if tostring(line):find(text, 1, true) then return line end
	end
end

local CVAR = "doNotFlashLowHealthWarning"
for _, client in ipairs({ "forever", "retail" }) do
	print("== " .. client)
	CinematicDB = nil
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	-- (A store the game's way: unknown names nil, ours "0" to start.)
	local cvars = { [CVAR] = "0" }
	local getWas, setWas = GetCVar, SetCVar
	GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return getWas(name)
	end
	SetCVar = function(name, value, ...)
		if name == CVAR then
			cvars[name] = tostring(value)
			if wow.Fire then wow.Fire("CVAR_UPDATE", name, tostring(value)) end
			return true
		end
		return setWas(name, value, ...)
	end
	local now = 100
	local timers, tickers = {}, {}
	GetTime = function() return now end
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
			for i = #due, 1, -1 do pcall(due[i].fn) end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then
					t.next = now + t.every
					pcall(t.fn, t)
				end
			end
		end
	end
	Screenshot = function() end
	wow.Fire("PLAYER_LOGIN")
	Advance(2)
	Check("the set is made", ns.VITALS_GAME_FLASH_OFF ~= nil)

	-- Login: Vitals on (its tab and edges, allowed out of CineMode), yours unticked.
	local db = ns.db
	db.lowHealth, db[ns.VITALS_HEALTH_TAB], db.outsideCineVitals, db.lowHealthEdges = true, true, true, true
	db.lowHealthFollowGame = true
	Advance(1.5)
	Check("Vitals on: ticked by the once-a-second check", cvars[CVAR] == "1", cvars[CVAR])
	Check("yours saved", db.savedCVars[CVAR] == "0", db.savedCVars[CVAR])
	wow.Fire("PLAYER_LOGOUT")
	Check("logout: yours back", cvars[CVAR] == "0", cvars[CVAR])
	Check("logout: nothing left saved", db.savedCVars[CVAR] == nil, db.savedCVars[CVAR])

	-- The in-game test, through.
	local before = cvars[CVAR]
	ns.HandleSlash("debug vitalsflash")
	Advance(30)
	local log = CinematicDB.vitalsFlashTestLog
	local done = Has(log, "DONE: ")
	Check("test finished DONE", done ~= nil, done or (log and log[#log]))
	Check("test: no FAIL", done and done:find(" 0 fail", 1, true) ~= nil, Has(log, "FAIL"))
	Check("test: no SKIP", done and done:find(" 0 skip", 1, true) ~= nil, Has(log, "SKIP"))
	Advance(2)
	Check("after the test: held again (Vitals on), yours " .. before .. " saved",
		cvars[CVAR] == "1" and db.savedCVars[CVAR] == before, cvars[CVAR] .. " / " .. tostring(db.savedCVars[CVAR]))
	if fails > 0 and log then
		for _, line in ipairs(log) do print("  log: " .. tostring(line)) end
	end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
