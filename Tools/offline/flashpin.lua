-- The action buttons' red flash pinned to their edges (Frames.lua), offline:
--   python -I Tools/offline/run.py Tools/offline/flashpin.lua [forever|retail] < /dev/null
-- /perf 2026-12-05: every fight's end laid ~120 flashes out again in the
-- fight's end frame, each with a new function and two names built. Now: a
-- flash pinned already is left be; a fight's end pins a second on, not in
-- its frame; one moved meanwhile is pinned again; old (ns.perfOld.flashPin):
-- every flash at once, as before. PASS or FAIL.
local client = arg and arg[1] or "forever"
local timers = {}
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
-- (A second on: the pinning's own timers run, the rest of the addon's dropped.)
local function Timers()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do
		if fn == ns.PinButtonFlashes then fn() end
	end
end

-- (12 main bar buttons, each with its flash, its anchors kept.)
local sets = 0
local buttons, flashes = {}, {}
for i = 1, 12 do
	local button = wow.CreateFrame("Frame", "ActionButton" .. i, UIParent)
	local flash = wow.CreateFrame("Frame", nil, button)
	local points = {}
	rawset(flash, "GetNumPoints", function() return #points end)
	rawset(flash, "GetPoint", function(_, n)
		local p = points[n or 1]
		if p then return p[1], p[2], p[3], p[4], p[5] end
	end)
	rawset(flash, "ClearAllPoints", function() for k in pairs(points) do points[k] = nil end end)
	rawset(flash, "SetAllPoints", function(_, to)
		sets = sets + 1
		points[1] = { "TOPLEFT", to, "TOPLEFT", 0, 0 }
		points[2] = { "BOTTOMRIGHT", to, "BOTTOMRIGHT", 0, 0 }
	end)
	rawset(flash, "SetPoint", function(_, p, to, r, x, y)
		points[#points + 1] = { p, to, r, x or 0, y or 0 }
	end)
	rawset(button, "Flash", flash)
	buttons[i], flashes[i] = button, flash
end
local function Pinned()
	local n = 0
	for i, flash in ipairs(flashes) do
		local p1, to1 = flash:GetPoint(1)
		local p2, to2 = flash:GetPoint(2)
		if p1 == "TOPLEFT" and to1 == buttons[i] and p2 == "BOTTOMRIGHT" and to2 == buttons[i] then n = n + 1 end
	end
	return n
end

Check(ns.PinButtonFlashes ~= nil, "the pinning found (ns.PinButtonFlashes)")
ns.PinButtonFlashes()
Check(Pinned() == 12 and sets == 12, ("first time: all 12 pinned (%d set)"):format(sets))
sets = 0
ns.PinButtonFlashes()
Check(sets == 0 and Pinned() == 12, ("again: none laid out again, all still pinned (%d set)"):format(sets))
-- (The game moves two back to its own spot during the fight.)
for _, i in ipairs({ 3, 9 }) do
	flashes[i]:ClearAllPoints()
	flashes[i]:SetPoint("TOPLEFT", buttons[i], "TOPLEFT", 0, 0)
end
Timers()
sets = 0
wow.Fire("PLAYER_REGEN_ENABLED")
local inFrame = sets
Timers()
Check(inFrame == 0, ("a fight's end: none laid out in its frame (%d)"):format(inFrame))
Check(sets == 2 and Pinned() == 12, ("a second on: only the 2 moved pinned again (%d set), all 12 pinned")
	:format(sets))
-- Old: every one at once, in the fight's end frame.
ns.perfOld = { flashPin = true }
sets = 0
wow.Fire("PLAYER_REGEN_ENABLED")
Check(sets == 12, ("old: all 12 laid out in the fight's end frame (%d)"):format(sets))
Timers()
ns.perfOld = nil
-- (Entering the world: at once, as before.)
flashes[5]:ClearAllPoints()
sets = 0
wow.Fire("PLAYER_ENTERING_WORLD")
Check(sets >= 1 and Pinned() == 12, ("entering the world: pinned at once (%d set)"):format(sets))
Timers()
-- Garbage: a pass over pinned flashes makes nothing.
collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 50 do ns.PinButtonFlashes() end
local kb = (collectgarbage("count") - before) / 50
collectgarbage("restart")
Check(kb < 0.1, ("a pass over pinned flashes: %.3f KB"):format(kb))
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
