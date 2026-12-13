-- Fall damage opens the Calm Timer (your health comes up), the first fall
-- after a /reload or a login too (the user, 2026-12-13: hurt by a fall just
-- after a /reload, nothing showed):
--   python -I Tools/offline/run.py Tools/offline/fallafterreload.lua < /dev/null
-- The first UNIT_HEALTH after a load was passed over as "max health changed"
-- (nothing to compare it with yet). Health a strict secret, as on Forever.
-- And what that guard is for stays: a login's own health update (max 648 to
-- 828) while the game still has you falling opens nothing (run q4a39).
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local SECRET = { __lt = error, __le = error, __sub = error, __add = error, __concat = error }
local secret = setmetatable({}, SECRET)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local function Case(text, want, login, steps)
	local now, most, falling = 100, 3103, false
	local timers = {}
	local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
		GetTime = function() return now end
		InCombatLockdown = function() return false end
		UnitAffectingCombat = function() return false end
		UnitIsDeadOrGhost = function() return false end
		IsFalling = function() return falling end
		issecretvalue = function(value) return value == secret end
		UnitHealth = function() return secret end
		UnitHealthMax = function() return most end
		UnitPower = function() return 0 end
		UnitPowerMax = function() return 100 end
		UnitPowerType = function() return 3, "ENERGY" end
	end)
	-- (Only the fall code's own, Frames.lua's: the rest want a whole game.)
	C_Timer.After = function(delay, fn)
		if debug.getinfo(fn, "S").source:find("Frames.lua", 1, true) then timers[#timers + 1] = { at = now + delay, fn = fn } end
	end
	ns.db.calmTime = 60
	local api = {}
	function api.Wait(seconds)
		now = now + seconds
		for i = #timers, 1, -1 do
			if timers[i].at <= now then table.remove(timers, i).fn() end
		end
	end
	function api.Max(value) most = value end
	function api.Falling(on) falling = on end
	function api.Health() wow.Fire("UNIT_HEALTH", "player") end
	if login then most = 648 end
	wow.Fire("PLAYER_ENTERING_WORLD", login, not login)
	steps(api)
	local ok, cause = pcall(ns.AfterFightCause)
	Check(ok and cause == want, ("%s: %s (wanted %s)"):format(text, tostring(cause), tostring(want)))
end

local function Fall(t)
	t.Falling(true)
	t.Wait(1)
	t.Health()
	t.Falling(false)
end
Case("/reload at full health, then hurt by a fall", "fall", false, function(t) t.Wait(30) Fall(t) end)
Case("/reload, a tick standing still, then a fall", "fall", false, function(t) t.Wait(5) t.Health() t.Wait(30) Fall(t) end)
Case("/reload, a tick standing still, no fall", nil, false, function(t) t.Wait(5) t.Health() end)
Case("login: its own health update while falling", nil, true, function(t)
	t.Falling(true) t.Wait(1.5) t.Max(828) t.Health() t.Falling(false)
end)
Case("login, that update, then a fall", "fall", true, function(t)
	t.Wait(1.5) t.Max(828) t.Health() t.Wait(30) Fall(t)
end)
Case("login with no health update of its own, then a fall", "fall", true, function(t) t.Wait(30) Fall(t) end)
Case("your max health changes as you fall", nil, false, function(t) t.Wait(30) t.Health() t.Max(3300) Fall(t) end)
-- luacheck: pop
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
