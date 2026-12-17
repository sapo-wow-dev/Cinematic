-- A faded root's fade steps (FadeDetached.lua ns.SyncDetached), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/detachedstep.lua [forever|retail] < /dev/null
-- A root holding 700 parts that ignore its alpha, faded in 20 steps. A player's
-- recording (2026-12-17, v2.1.59, Forever): ~3000 parts under faded frames,
-- 88 frames of ~41 ms, each step asking every part ~10 game calls. Checks:
-- the same part alphas every step as the old way (ns.perfOld.detachedEvery),
-- far fewer game calls a step, a part's own alpha set meanwhile honored, a
-- part that stops ignoring released at the next full look, up: all handed back.
-- PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local N, calls = 700, 0
local alpha, now = 1, 1000
rawset(_G, "GetTime", function() return now end)
local root = wow.CreateFrame("Frame", nil, UIParent)
rawset(root, "GetEffectiveAlpha", function() calls = calls + 1 return alpha end)
rawset(root, "IsIgnoringParentAlpha", function() return false end)
rawset(root, "SetAlpha", function() end)
local parts, own, ignoring = {}, {}, {}
for i = 1, N do
	local p = wow.CreateFrame("Frame", nil, root)
	parts[i], own[p], ignoring[p] = p, 1, true
	rawset(p, "IsIgnoringParentAlpha", function() calls = calls + 1 return ignoring[p] end)
	rawset(p, "IsForbidden", function() calls = calls + 1 return false end)
	local GP = p.GetParent
	rawset(p, "GetParent", function(self) calls = calls + 1 return GP(self) end)
	rawset(p, "GetAlpha", function() calls = calls + 1 return own[p] end)
	rawset(p, "SetAlpha", function(_, a) calls = calls + 1 own[p] = a end)
end
local function Run(old)
	ns.perfOld = ns.perfOld or {}
	ns.perfOld.detachedEvery = old or nil
	for _, p in ipairs(parts) do own[p], ignoring[p] = 1, true end
	alpha, now = 1, now + 10
	ns.SyncDetached(root)
	alpha = 0.5
	ns.SyncDetached(root) -- (down: walked, taken)
	now = now + 0.01
	local seen, steps, stepCalls = {}, 0, 0
	for step = 1, 20 do
		alpha, now = 0.5 - step * 0.02, now + 0.011
		calls = 0
		ns.SyncDetached(root)
		if step > 1 and step < 20 then stepCalls, steps = stepCalls + calls, steps + 1 end
		seen[#seen + 1] = string.format("%.4f", own[parts[1]]) .. "/" .. string.format("%.4f", own[parts[N]])
	end
	return table.concat(seen, " "), stepCalls / steps / N
end
local oldSeen, oldCalls = Run(true)
local newSeen, newCalls = Run(false)
print(("calls a part a step: old %.2f, new %.2f"):format(oldCalls, newCalls))
Check(oldSeen == newSeen, "the same alphas every step, old and new")
Check(newCalls <= 1.01, ("game calls a part a step %.1f -> %.1f (the set alone)"):format(oldCalls, newCalls))
-- (Its own alpha set meanwhile: kept, followed in the next step.)
ns.perfOld.detachedEvery = nil
Run(false)
own[parts[3]] = 0.5
ns.OnIgnoreParentAlpha(parts[3], true)
alpha, now = 0.3, now + 0.011
ns.SyncDetached(root)
Check(math.abs(own[parts[3]] - 0.5 * 0.3) < 1e-6 or math.abs(own[parts[3]] - 0.3) < 1e-6, "a part's own alpha still counted: " .. own[parts[3]])
-- A part that stops ignoring: handed back within a RECHECK (0.5 s).
ignoring[parts[5]] = false
alpha, now = 0.25, now + 0.6
ns.SyncDetached(root)
Check(own[parts[5]] == 1, "a part that stopped ignoring is given back at the next full look: " .. own[parts[5]])
-- A step that changes nothing sets nothing (the root's alpha the same again).
do
	ns.perfOld.detachedEvery = nil
	alpha, now = 0.4, now + 0.011
	ns.SyncDetached(root)
	calls = 0
	now = now + 0.011
	ns.SyncDetached(root)
	Check(calls <= 2, ("an unchanged step: %d game calls in all for %d parts"):format(calls, N))
end
-- A fight starts or ends (the restriction state changes: ns.ReachEpoch): the next
-- step looks in full once, then the steps are cheap again.
do
	local epoch = ns.ReachEpoch
	Check(epoch ~= nil, "ns.ReachEpoch exists (Checks.lua)")
	ns.ReachEpoch = (epoch or 0) + 1
	alpha, now = 0.35, now + 0.011
	calls = 0
	ns.SyncDetached(root)
	local full = calls
	alpha, now = 0.34, now + 0.011
	calls = 0
	ns.SyncDetached(root)
	Check(full > calls * 3, ("after a restriction change one full look (%d calls), then cheap (%d)"):format(full, calls))
end
-- A hand-back it refused (a part unreachable as it stopped ignoring): the next
-- step looks in full, hands it back once reachable, and doesn't fade it again.
do
	local forbidden = true
	rawset(parts[7], "IsForbidden", function() return forbidden end)
	ignoring[parts[7]] = false
	ns.OnIgnoreParentAlpha(parts[7], false) -- (refused: forbidden)
	forbidden = false
	alpha, now = 0.3, now + 0.011
	ns.SyncDetached(root)
	Check(own[parts[7]] == 1, "a refused hand-back is made at the next step: " .. tostring(own[parts[7]]))
end
-- Up: all handed back.
alpha, now = 1, now + 0.011
ns.SyncDetached(root)
local back = true
for _, p in ipairs(parts) do if own[p] ~= 1 then back = false end end
Check(back, "root up: every part back at its own alpha")
print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
