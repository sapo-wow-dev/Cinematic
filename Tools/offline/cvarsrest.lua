-- The plate names' game settings (ns.UpdateCVars, Effects.lua) re-decided only
-- when what they go by changed (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/cvarsrest.lua [forever|retail] < /dev/null
-- Asked every tick, it re-decided every name row twice a second for the same
-- answer, 0.25-0.5 ms each, in the slowest frames walking in a city (/perf
-- 2026-12-06). Now: at once when the rule facts (ns.factsGen) or the settings
-- (ns.settingsStamp) move, as for CineMode, a fight, your target and the
-- place; else every 2 s with the "in case" checks slowed (ns.SlowChecks),
-- every 0.5 s without, as before. Ticks 10 a second; counts the re-decides
-- (the names' sets asked, ns.ApplyCVarSet). The old way (ns.perfOld.cvarsSlow)
-- for the numbers to compare. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 1000
local hasTarget = false
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitExists = function(unit) return unit == "target" and hasTarget end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text, detail)
	if not ok then failed = failed + 1 end
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local slow = true
ns.SlowChecks = function() return slow end
local decides = 0
local Apply = ns.ApplyCVarSet
local first = nil
ns.ApplyCVarSet = function(set, ...)
	-- (One re-decide = the first names set asked; the rest of that run follow it.)
	if first == nil then first = set end
	if set == first then decides = decides + 1 end
	return Apply(set, ...)
end

-- Ticks 10 a second for `seconds`; what happens at `at` seconds in.
local function Run(seconds, at, what)
	local before = decides
	local done = false
	for i = 1, seconds * 10 do
		now = now + 0.1
		if at and not done and i / 10 >= at then
			done = true
			local was = decides
			what()
			ns.UpdateCVars(true)
			if decides == was then
				print("  the change at " .. at .. " s brought no re-decide that tick")
				before = before - 1000 -- (failed: shows as a negative count)
			end
		else
			ns.UpdateCVars(true)
		end
	end
	return decides - before
end

ns.cvarsSeen.at = -math.huge
ns.UpdateCVars(true)
Check(decides == 1, "the first ask re-decides", decides)

local n = Run(10)
Check(n == 5, "slowed, nothing changed: every 2 s (5 in 10 s; the old way 20)", n)
slow = false
n = Run(10)
Check(n >= 16 and n <= 20, "not slowed, nothing changed: every 0.5 s as before (16-20 in 10 s: 0.1 s ticks add up a hair either side)", n)
slow = true
n = Run(1, 0.5, function() ns.factsGen = (ns.factsGen or 0) + 1 end)
Check(n >= 1, "a rule fact changed: re-decided that tick", n)
n = Run(1, 0.5, function() ns.settingsStamp = (ns.settingsStamp or 0) + 1 end)
Check(n >= 1, "a setting changed: re-decided that tick", n)
n = Run(1, 0.5, function() hasTarget = true end)
Check(n >= 1, "a target: re-decided that tick", n)
hasTarget = false
ns.perfOld = { cvarsSlow = true }
n = Run(10)
ns.perfOld = nil
Check(n >= 16 and n <= 20, "the old way (ns.perfOld.cvarsSlow): every 0.5 s (16-20 in 10 s)", n)

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
