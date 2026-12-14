-- Fades in between on the recorded fight (dev tool, offline, Lua 5.1 via
-- Tools/offline/run.py, the replay bench):
--   python -I Tools/offline/run.py Tools/offline/fadecheap.lua < /dev/null
-- The recorded fight minute (Tools/sim/scenarios/calibrate-quest-forever.lua)
-- with your saved settings: the personal resource rows and the unit frames
-- with parts fade on in the passes in between (ns.UpdateFadingFrames), not a
-- whole pass each step, and the rows' levels the power bars follow still match
-- their frames after every such step. (They held the whole pass going through
-- every fight's fades, 4 of its 6.6 a second, /perf 2026-12-02.)
-- (Its own process: a replayed bench shares state with any other in it.)
-- Since 2026-12-03 the quest tracker and a cast at an enemy's fades go on in
-- between too, and in a fight the whole pass waits fightSettledWait with only
-- fades left: the tracker moves in the steps, no whole pass "not cheap" for
-- it, and Show just that quest draws the same as the old code's at each whole
-- pass (the old code run first in a process of its own: argument "old", which
-- sets ns.perfOld and prints its passes); a cast's fade reaches its target as
-- the cast ends, and an interrupt runs a whole pass at once.
-- Says PASS or FAIL per check.
local Bench = dofile("Tools/sim/bench.lua")
local OLD = arg and arg[1] == "old"
local oldSigs, oldPasses = {}, 0
if not OLD then
	-- (The old code's run first, alone: one bench in memory at a time.)
	local lua = os.getenv("CINE_LUA")
	local pipe = lua and io.popen(lua .. " Tools/offline/fadecheap.lua old")
	for line in (pipe and pipe:lines() or function() end) do
		local at, sig = line:match("^SIG ([%d.]+) (.*)$")
		if at then oldSigs[at], oldPasses = sig, oldPasses + 1 end
	end
	if pipe then pipe:close() end
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local PATH = "Tools/sim/scenarios/calibrate-quest-forever.lua"
-- (Your saved settings, as Tools/sim/calibrate.lua finds them.)
local function SavedFile()
	local list = io.popen('dir /b /s "C:\\Program Files (x86)\\World of Warcraft\\_forever_\\WTF\\Account\\CinematicDev.lua" 2>nul')
	local found
	for line in (list and list:lines() or function() end) do
		line = line:gsub("\r", "")
		if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then found = line end
	end
	if list then list:close() end
	return found
end

local scenario = dofile(PATH)
local saved = SavedFile()
Check("saved settings found", saved ~= nil)
local frameMap = Bench.FrameMap(scenario, "forever")
local bench = Bench.New({ client = "forever", fps = 30, saved = saved, frameMap = frameMap,
	plateMap = scenario.plateMap })
local ns = bench.ns
-- (The personal resource display on, as a profile that wants it turns it on:
-- off, its rows are left out of the frames' pass and never fade, whatever
-- the saved settings have for prdOn. In the old run too.)
ns.db.prdOn = true
ns.ApplyProfileSwitches()
if OLD then ns.perfOld = { cheap = true, fightWait = true } end
local ROWS = { prd = true, prdpower = true, prdmana = true }
-- (Show just that quest's drawing at each whole pass, by the bench's time;
-- the tracker's steps in between.)
local sigs, trackerSteps = {}, 0
local function Tracker()
	for _, entry in ipairs(ns.managed) do
		if entry.frame == _G.ObjectiveTrackerFrame and entry.group == "quests" then return entry end
	end
end
local UNITS = { PetFrame = true, TotemFrame = true, TargetFrameToT = true, FocusFrameToT = true }
local cheap, wrong, seen, full = { prd = 0, units = 0, minimap = 0 }, {}, 0, 0
local fading = ns.UpdateFadingFrames
ns.UpdateFadingFrames = function(...)
	local before = {}
	for _, entry in ipairs(ns.managed) do before[entry] = entry.alpha end
	fading(...)
	local health, level, rowsMoved = 1, nil, false
	for _, entry in ipairs(ns.managed) do
		local moved = before[entry] ~= entry.alpha
		if ROWS[entry.group] then
			if moved then cheap.prd, rowsMoved = cheap.prd + 1, true end
			if entry.group == "prd" then health = math.min(health, entry.alpha) end
			if entry.group == "prdpower" then level = entry.alpha end
		elseif moved and UNITS[entry.name] then
			cheap.units = cheap.units + 1
		elseif moved and entry.frame == Minimap then
			cheap.minimap = cheap.minimap + 1
		elseif moved and entry.frame == _G.ObjectiveTrackerFrame then
			trackerSteps = trackerSteps + 1
		end
	end
	if rowsMoved and ns.DescribePersonalPower then
		seen = seen + 1
		local h, r = ns.DescribePersonalPower():match("health row ([%d.]+), resource row ([%d.]+)")
		if not h or math.abs(tonumber(h) - health) > 0.01 or (level and math.abs(tonumber(r) - level) > 0.01) then
			wrong[#wrong + 1] = ("health %s (frames %.2f), resource %s (frame %s)"):format(tostring(h), health,
				tostring(r), level and ("%.2f"):format(level) or "-")
		end
	end
end
local whole = ns.UpdateFrames
ns.UpdateFrames = function(...)
	full = full + 1
	local r = whole(...)
	local tracker = Tracker()
	if tracker and ns.QuestFocusDrawn then
		-- (The tracker's alpha apart: the steps can put its fade a step's
		-- time either side of the old code's at a pass; compared within 0.05.)
		sigs[("%.3f"):format(bench.now)] = ("%.3f %s"):format(tracker.alpha, ns.QuestFocusDrawn())
	end
	return r
end
bench:Play(scenario)
-- (Profiling: each whole pass run for a frame still fading counted with why
-- it wasn't the in-between steps, "frames pass not cheap: <why>", 2026-12-02.)
local counts = bench.count.profileCounts or {}
local fadingPasses, reasons, why = counts["frames pass ran: a frame still fading"] or 0, 0, {}
for name, n in pairs(counts) do
	local reason = name:match("^frames pass not cheap: (.*)$")
	if reason then
		reasons = reasons + n
		why[#why + 1] = { reason = reason, n = n }
	end
end
table.sort(why, function(a, b) return a.n > b.n end)
Check("each whole pass for a frame still fading counted with why it wasn't cheap",
	fadingPasses > 0 and reasons == fadingPasses, ("%d passes, %d reasons"):format(fadingPasses, reasons))
for _, row in ipairs(why) do print(("  %5d  %s"):format(row.n, row.reason)) end
-- (A modifier key held no longer runs the whole pass: nothing in it reads
-- one; held, it ran every other tick, 60 a minute in a fight, run q770a. The
-- recording has one held through its fades, 18 passes before.)
local modifier = 0
for name, n in pairs(counts) do
	if name:find("modifier", 1, true) and name:find("^frames pass") then modifier = modifier + n end
end
Check("a modifier key held runs no whole pass", modifier == 0, modifier)
-- (A frame key, Keybinds page, wakes the pass itself.)
ns.framesWake = nil
ns.RefreshFrameForce()
Check("a frame key wakes the frames pass", ns.framesWake == "frame key", ns.framesWake)
-- (The recording keeps the personal resource display up the whole minute: after
-- it, its rows sent down and up again by their keys' state, Keybinds page,
-- which leaves the pass free to fade them in between.)
-- (The minimap with them: down, where out of a fight it shrinks as it reaches
-- 0 with its icons hidden, and up again, grown back with its icons.)
local forced
local forcedTarget, forceOn = ns.FrameForcedTarget, ns.frameForceOn
ns.FrameForcedTarget = function(entry, target)
	if forced and (ROWS[entry.group] or entry.frame == Minimap or entry.frame == _G.ObjectiveTrackerFrame) then
		return forced
	end
	return forcedTarget(entry, target)
end
local iconsHidden
local setIcons = ns.SetMinimapIconsHidden
ns.SetMinimapIconsHidden = function(hidden, ...)
	iconsHidden = hidden
	return setIcons(hidden, ...)
end
local function MinimapEntry()
	for _, entry in ipairs(ns.managed) do if entry.frame == Minimap then return entry end end
end
-- (Twice: as your settings have it, then with nothing keeping it full size
-- (the node sweep's setting does), so it shrinks.)
local mapDown, shrinkDown, shrinkUp
local keepFull = ns.KeepMinimapFullSize
for round = 1, 2 do
	if round == 2 then ns.KeepMinimapFullSize = function() return false end end
	for _, goal in ipairs({ 0, 1 }) do
		forced, ns.frameForceOn, ns.framesWake = goal, true, "test"
		for _ = 1, 90 do bench:Step(1 / 30) end
		local map = MinimapEntry()
		if goal == 0 and map then
			local down = { alpha = map.alpha, icons = iconsHidden,
				shrunk = map.shrunk or (ns.KeepMinimapFullSize() and "kept full size") }
			if round == 1 then mapDown = down else shrinkDown = down end
		elseif round == 2 and map then
			shrinkUp = { alpha = map.alpha, shrunk = map.shrunk, icons = iconsHidden }
		end
	end
end
ns.KeepMinimapFullSize = keepFull
local mapUp = MinimapEntry()
-- (As it was now: the steps below go on with its own target, faded.)
mapUp = mapUp and { alpha = mapUp.alpha, shrunk = mapUp.shrunk }
ns.SetMinimapIconsHidden = setIcons
forced, ns.frameForceOn, ns.FrameForcedTarget = nil, forceOn, forcedTarget
ns.UpdateFadingFrames, ns.UpdateFrames = fading, whole
if OLD then
	for at, sig in pairs(sigs) do print(("SIG %s %s"):format(at, sig)) end
	os.exit(0)
end
-- (A whole pass "not cheap" for the quest tracker: none now.)
local trackerHeld = 0
for name, n in pairs(bench.count.profileCounts or {}) do
	if name:find("^frames pass not cheap: .*quest tracker") then trackerHeld = trackerHeld + n end
end
-- (Show just that quest at each whole pass both ran: the same.)
local matched, differ = 0, {}
for at, sig in pairs(sigs) do
	local old = oldSigs[at]
	if old then
		local alpha, drawn = sig:match("^([%d.]+) (.*)$")
		local oldAlpha, oldDrawn = old:match("^([%d.]+) (.*)$")
		if drawn == oldDrawn and math.abs(tonumber(alpha) - tonumber(oldAlpha)) <= 0.05 then
			matched = matched + 1
		else
			differ[#differ + 1] = at .. ": " .. sig .. " | old " .. old
		end
	end
end
table.sort(differ)
-- (A cast at an enemy's fade, out of a fight: paced by the cast's end in the
-- steps. An entry of the bench's, faded by hand on the steps alone.)
local castEntry
for _, entry in ipairs(ns.managed) do
	if entry.frame and not ROWS[entry.group] and entry.frame ~= Minimap and entry.group ~= "quests"
		and entry.group ~= "chat" and not entry.shrunk then
		castEntry = entry
		break
	end
end
local castOk, castWhy = castEntry ~= nil, "no entry"
if castEntry then
	local list = ns.FadingFramesList()
	for i = #list, 1, -1 do list[i] = nil end
	ns.SetEntryAlpha(castEntry, 0.2)
	local t0, dt = bench.now, 1 / 30
	castEntry.fadeTarget, castEntry.fadeDuration, castEntry.fadeCastEnd = 1, 99, t0 + 1
	list[1] = castEntry
	local early, late
	for _ = 1, 45 do
		bench.now = bench.now + dt
		ns.UpdateFadingFrames(dt)
		local t = bench.now - t0
		if castEntry.alpha >= 1 and t < 1 - 2 * dt then early = early or t end
		if castEntry.alpha < 1 and t >= 1 then late = late or t end
	end
	castOk = not early and not late and castEntry.alpha == 1
	castWhy = ("full at the cast's end: early %s, late %s, alpha %.3f"):format(tostring(early), tostring(late),
		castEntry.alpha)
	castEntry.fadeCastEnd = nil
end
-- (An interrupt: a whole pass at once, not the steps.)
ns.framesSettled, ns.framesFadeOnly, ns.framesWake = false, true, nil
local before = full
ns.UpdateFrames = function(...) full = full + 1 return whole(...) end
bench:Fire("UNIT_SPELLCAST_INTERRUPTED", "player")
local woke = ns.framesWake
for _ = 1, 2 do bench:Step(1 / 30) end
ns.UpdateFrames = whole

local errors = {}
for e, n in pairs(bench.count.errors) do errors[#errors + 1] = n .. "x " .. e end
for r in pairs(bench.count.stops) do errors[#errors + 1] = "STOP " .. r end
Check("no errors, no safety stop", #errors == 0, table.concat(errors, "; "))
Check("the personal resource rows fade on in between", cheap.prd > 0, cheap.prd .. " steps")
Check("unit frames with parts fade on in between", cheap.units > 0, cheap.units .. " steps")
Check("the rows' levels match their frames after each step in between", seen > 0 and #wrong == 0,
	seen .. " steps; " .. table.concat(wrong, "; ", 1, math.min(#wrong, 3)))
Check("the minimap fades on in between", cheap.minimap > 0, cheap.minimap .. " steps")
Check("the minimap down: at 0, shrunk out of a fight (or kept full size by its setting), its icons hidden",mapDown and mapDown.alpha == 0
	and mapDown.shrunk and mapDown.icons == true, mapDown and ("alpha %s, shrunk %s, icons hidden %s"):format(
	tostring(mapDown.alpha), tostring(mapDown.shrunk), tostring(mapDown.icons)) or "no minimap entry")
Check("the minimap up again: at 1, its size back, its icons shown", mapUp and mapUp.alpha == 1 and not mapUp.shrunk
	and iconsHidden == false, mapUp and ("alpha %s, shrunk %s, icons hidden %s"):format(tostring(mapUp.alpha),
	tostring(mapUp.shrunk), tostring(iconsHidden)) or "no minimap entry")
Check("nothing keeping it full size: down at 0 and shrunk", shrinkDown and shrinkDown.alpha == 0
	and shrinkDown.shrunk == true and shrinkDown.icons == true, shrinkDown and ("alpha %s, shrunk %s"):format(
	tostring(shrinkDown.alpha), tostring(shrinkDown.shrunk)))
Check("nothing keeping it full size: up again at 1, grown back", shrinkUp and shrinkUp.alpha == 1
	and not shrinkUp.shrunk and shrinkUp.icons == false, shrinkUp and ("alpha %s, shrunk %s"):format(
	tostring(shrinkUp.alpha), tostring(shrinkUp.shrunk)))
Check("the quest tracker fades on in between", trackerSteps > 0, trackerSteps .. " steps")
Check("no whole pass held 'not cheap' by the quest tracker", trackerHeld == 0, trackerHeld)
Check("Show just that quest: the same drawing as the old code at each whole pass both ran",
	matched >= 5 and #differ == 0, ("%d matched of %d (old run: %d passes); %s"):format(matched, oldPasses, oldPasses,
	table.concat(differ, "; ", 1, math.min(#differ, 3))))
Check("a cast at an enemy's fade in the steps: full as the cast ends", castOk, castWhy)
Check("an interrupt wakes the frames and runs a whole pass at once", woke ~= nil and full > before,
	("wake %s, whole passes %d"):format(tostring(woke), full - before))
print(("(whole passes: %d in %.0f s)"):format(full, bench:Seconds()))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
