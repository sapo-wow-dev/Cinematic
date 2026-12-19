-- The replay bench held to the game's garbage (Lua 5.1, or Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simgarbage.lua
-- The druid's standing-still minute (Tools/sim/scenarios/calibrate-still-forever,
-- simcalstill q5ee9) played with the dev copy's saved settings, set against
-- the game's own rows for that state, kept here (the logs aren't in the repo):
-- /cine debug perf's garbage by row, collection paused (q7560), its icon walk
-- step (cdmwalk, q28c9) and the four jobs split (partsplit, q844a). Each row the bench has matched within 2x a call
-- must stay so: a bench change that breaks one fails here. Rows still off are
-- listed with why (not checked). Tools/sim/garbage.lua does the comparing, so
-- it's checked end to end too. With no saved settings on this PC: SKIP.
-- (Each round of bench work adds the rows it brought within 2x: the user,
-- 2026-12-02, "make tests better each iteration".)
-- luacheck: push ignore 111 112 113
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
-- A row whose code was saved since its minute's game loaded it (calibrate.lua's
-- and garbage.lua's CHANGED, Tools/sim/codechange.lua): SKIP, neither PASS nor
-- FAIL, the minute can't weigh today's code (2026-12-03, the user: "our
-- simulator and fixes are getting out of sync"). Changed(text): each CHANGED
-- row's file and time from a report, for the SKIP line.
local function Changed(text)
	local list = {}
	for name, where in tostring(text):gmatch("\nCHANGED ([^\n]-): ([^\n]+)") do list[name] = where end
	return list
end
-- Rows that walked the Cooldown Manager's pools with EnumerateActive, a new
-- closure a walk on Forever: since 2026-12-03 Frames.lua's EachCooldownIcon
-- walks them by GetNextActive, nothing made, so the minutes' game figures
-- (recorded before) hold the old walk. Their check: well under the game's
-- (under half a call). Once a minute is recorded on the new walk, this
-- fails ("ok"): move the row back to the held ones.
-- The same for the second garbage cut's rows (/perf, 2026-12-04): their
-- minutes' figures hold the old code too (the Issue Reporter looked for each
-- list round, a vector a spot in the quest areas look, the rule facts'
-- closures and fresh axis sets, a fight's ticks in fresh tables).
local CUT2 = "the second garbage cut, 2026-12-04"
local WALK_FIXED = {
	["Cooldown Missing pass"] = "the pool walk fix (GetNextActive, 2026-12-03)",
	["Drain ring watcher"] = "the pool walk fix (GetNextActive, 2026-12-03)",
	["loop CooldownRing.lua:706"] = "the pool walk fix (GetNextActive, 2026-12-03)",
	["UpdateReadyOnly"] = "the pool walk fix (GetNextActive, 2026-12-03)",
	["BuildManagedListStep"] = CUT2,
	["minimap reveal: quest areas look"] = CUT2,
	["frames pass: combat list"] = CUT2,
	["WarmCombatShown"] = CUT2,
	["UpdatePlates"] = CUT2,
}
-- (Per minute: the fight minute's list rounds never looked for the Issue
-- Reporter long enough to be cut; the retail minutes, recorded after the pool
-- walk fix, only the list step.)
local FIGHT_NOT_FIXED = { ["BuildManagedListStep"] = true }
local RETAIL_FIXED = { ["BuildManagedListStep"] = CUT2 }
local function FixedWhy(name)
	local bare = name:gsub(" within 2x.*$", ""):gsub(" runs within 2x.*$", "")
	local retail = bare:match("^the retail minute: (.*)$") or bare:match("^the second retail minute: (.*)$")
	if retail then return RETAIL_FIXED[retail] end
	local fight = bare:match("^the fight: (.*)$")
	if fight then return not FIGHT_NOT_FIXED[fight] and WALK_FIXED[fight] or nil end
	return WALK_FIXED[bare]
end
local function WalkFixed(name, verdict)
	local x = tonumber(tostring(verdict):match("^x([%d.]+)$"))
	Check(("%s well under the game's figure from before %s (recorded again: move it back to held)"):format(name,
		FixedWhy(name) or "the fix"), x ~= nil and x < 0.5, verdict)
end
local function Weigh(name, verdict, ok, detail, where)
	if FixedWhy(name) and verdict ~= "CHANGED" then
		if name:find("within 2x a call", 1, true) then WalkFixed(name:gsub(" within 2x.*$", ""), verdict) else Check(name, ok, detail) end
		return
	end
	if verdict == "CHANGED" then
		print(("SKIP %s: its code changed since the minute's game loaded it (%s), not weighed: record the minute "
			.. "again on this code"):format(name, tostring(where or "?")))
		return
	end
	Check(name, ok, detail)
end

-- The game's rows, q7560 (2026-12-02 15:38, Forever, the level 29 druid in
-- Wetlands, standing still, CineMode, 104 fps; it replaced qdb57, measured
-- before that day's perf fixes): name, KB a second, calls a frame, KB a
-- call, parent.
local GAME = {
	{ "Update tick", 25.56, 1.00, 0.245 },
	{ "loop QuestGlow.lua:1274", 9.42, 0.06, 1.568 },
	{ "UpdateTint", 6.98, 0.11, 0.634, "Update tick" },
	{ "UpdateFrames", 6.94, 0.01, 6.930, "Update tick" },
	{ "Cooldown Missing pass", 5.66, 0.04, 1.451 },
	{ "UpdateReadyOnly", 4.79, 0.11, 0.435, "Update tick" },
	{ "BuildManagedListStep", 4.35, 0.02, 1.975, "Update tick" },
	{ "frames pass: peeks and minimap reveal", 3.86, 0.01, 3.858, "Update tick" },
	{ "minimap reveal: quest areas look", 3.74, 0.00, 37.344, "Update tick" },
	{ "loop CooldownRing.lua:706", 3.27, 1.00, 0.031 },
	{ "Drain ring watcher", 3.23, 0.04, 0.828, "loop CooldownRing.lua:706" },
	{ "IsCameraOffHere", 3.08, 0.03, 0.991, "Update tick" },
	{ "Server message watch", 2.12, 0.04, 0.544 },
	{ "loop CooldownStacks.lua:216", 1.86, 1.00, 0.018 },
	{ "Cooldown stacks", 1.80, 0.05, 0.375, "loop CooldownStacks.lua:216" },
	{ "Camera director guard", 1.65, 1.00, 0.016 },
	{ "Camera director", 1.60, 0.04, 0.409, "Camera director guard" },
	{ "Cooldown numbers", 1.50, 0.02, 0.750 },
	{ "Shoulder Cam self select", 1.49, 0.04, 0.382 },
	{ "frames pass: mouse hover", 1.40, 0.01, 1.400, "Update tick" },
}
-- Held within 2x a call (the round that brought each: 2026-12-02).
local HELD = {
	["Update tick"] = "its parts' gaps closed",
	["frames pass: peeks and minimap reveal"] = "your map and its quests recorded",
	["minimap reveal: quest areas look"] = "your map and its quests recorded, a position a Vector2D as the game's",
	["Shoulder Cam self select"] = "bench artifacts gone",
	["loop QuestGlow.lua:1274"] = "the minimap tracking menu recorded",
	["UpdateTint"] = "bench artifacts gone",
	["IsCameraOffHere"] = "bench artifacts gone",
	["Cooldown Missing pass"] = "the Cooldown Manager's pools, as the game's secure pool",
	["Drain ring watcher"] = "the Cooldown Manager's pools",
	["loop CooldownRing.lua:706"] = "the Cooldown Manager's pools",
	["loop CooldownStacks.lua:216"] = "the Cooldown Manager's pools",
	["Cooldown stacks"] = "the Cooldown Manager's pools",
	["Cooldown numbers"] = "the Cooldown Manager's pools",
	["BuildManagedListStep"] = "UIParent's other children stood in (q5ee9)",
}
-- Off, not checked, and why (Tools/sim notes: sim-bench-garbage.md).
local OFF = {
	["UpdateFrames"] = "about 0.4 of the game's; its mouse hover part about a quarter: not known",
	["frames pass: mouse hover"] = "about a quarter of the game's: not known",
	["UpdateReadyOnly"] = "its pace and every piece match the game's in q8114 (checked below); the q7560 row is several "
		.. "times what those pieces add up to: not known",
	["Server message watch"] = "one look matches (q8114: 0.03 KB, checked below); the q7560 row is far more: not known",
	["Camera director guard"] = "just under half the game's: not known",
	["Camera director"] = "its scene decision and step match the game's in q8114 (checked below); the q7560 row is "
		.. "more: not known",
}

-- The dev copy's saved settings (Tools/sim/saved.lua, as garbage.lua finds them).
local saved = dofile("Tools/sim/saved.lua")("forever")
-- (calibrate.lua writes its .txt here, not into the tracked Tools/sim/calibration: this check's degraded runs
-- rewrote four of them each prerelease, 2026-12-17.)
local CALIB_OUT = (os.getenv("TEMP") or "."):gsub("\\", "/") .. "/cine-simgarbage-calibration"
if not saved then
	print("SKIP no dev copy saved settings on this PC: the bench can't play the druid's own setup")
	print("all passed")
	return
end

local log = os.tmpname()
local f = assert(io.open(log, "w"))
f:write("15:38:14   standing still, garbage by row (collection paused, 10 s at 104 fps): 58.0 KB a second in the rows\n")
for _, row in ipairs(GAME) do
	f:write(("11:22:29     %s%s: %.2f KB a second, %.2f calls a frame, %.3f KB a call%s\n"):format(row[5] and "> " or "",
		row[1], row[2], row[3], row[4], row[5] and (" (under " .. row[5] .. ")") or ""))
end
f:write("11:22:30   cvar: end\n")
f:close()
local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/garbage.lua calibrate-still-forever --log "%s" --saved "%s" 2>&1')
	:format(log, saved))
local out = pipe:read("*a")
pipe:close()
os.remove(log)
local verdicts = {}
for line in out:gmatch("[^\n]+") do
	local verdict, name = line:match("^%s*[%d.]+%s+[%d.]+%s+[%d.]+%s+[%d.]+%s+[%d.]+%s+[%d.]+%s+(%S+)%s+(.-)%s*$")
	if verdict then verdicts[(name:gsub(" %(under .-%)$", ""))] = verdict end
end
Check("garbage.lua read every game row", (function()
	for _, row in ipairs(GAME) do if not verdicts[row[1]] then return false end end
	return true
end)(), out:sub(1, 400))
for _, row in ipairs(GAME) do
	local name = row[1]
	if HELD[name] then
		Weigh(("%s within 2x a call of the game's (%s)"):format(name, HELD[name]), verdicts[name], verdicts[name] == "ok",
			verdicts[name], Changed(out)[name])
	else
		print(("NOTE %s: %s, not checked: %s"):format(name, tostring(verdicts[name]), OFF[name] or "?"))
	end
end

-- The icon walk on its own (perf step 13 cdmwalk, q28c9): KB a call. The game's
-- secure pool behind its proxy made the walk of every icon 0.75 KB; without the
-- pools (shown icons only) 0.
do
	local Bench = dofile("Tools/sim/bench.lua")
	local scenario = dofile("Tools/sim/scenarios/calibrate-still-forever.lua")
	local bench = Bench.New({ client = "forever", fps = 95, saved = saved, frameMap = scenario.frameMap,
		plateMap = scenario.plateMap })
	scenario.frames = { unpack(scenario.frames, 1, 300) }
	bench:Play(scenario, {})
	local ns = bench.ns
	-- (Today's code against the minute's, as the rows above: CHANGED is skipped.)
	local changes = dofile("Tools/sim/codechange.lua").Load(scenario.header)
	local function WeighToday(name, job, ok, detail)
		local path, when
		if changes then path, when = changes.For(job) end
		Weigh(name, path and "CHANGED" or "ok", ok, detail, path and (path .. " " .. when))
	end
	local N = 50
	local function KB(fn)
		collectgarbage("collect")
		collectgarbage("stop")
		local a = collectgarbage("count")
		for _ = 1, N do fn() end
		local kb = (collectgarbage("count") - a) / N
		collectgarbage("restart")
		return kb
	end
	local noop = function() end
	local all = KB(function() ns.EachCooldownIcon(noop, true) end)
	local shown = KB(function() ns.EachCooldownIcon(noop, false) end)
	local ring = KB(function() ns.CooldownRingUpdate() end)
	-- (The pools' own EnumerateActive, as the game's: a walk of the four
	-- within 2x of its 0.75 KB. Ours walks them by GetNextActive since
	-- 2026-12-03: nothing made, the same icons.)
	local viaEnum, seenEnum, seenNext = 0, {}, {}
	for _, entry in ipairs(ns.managed) do
		local pool = entry.frame and rawget(entry.frame, "itemFramePool")
		if type(pool) == "table" and pool.EnumerateActive then
			viaEnum = viaEnum + KB(function() for _ in pool:EnumerateActive() do end end)
			for part in pool:EnumerateActive() do seenEnum[part] = true end
		end
	end
	ns.EachCooldownIcon(function(icon) seenNext[icon] = true end, true)
	local missed = 0
	for part in pairs(seenEnum) do if not seenNext[part] then missed = missed + 1 end end
	Check("the game's pool walk (EnumerateActive) of the four bars within 2x of its 0.75 KB", viaEnum >= 0.375
		and viaEnum <= 1.5, ("%.3f"):format(viaEnum))
	Check("the walk of every icon makes nothing (GetNextActive, 2026-12-03)", all < 0.02, ("%.3f"):format(all))
	Check("the walk of every icon visits every pool icon", next(seenEnum) ~= nil and missed == 0,
		("%d missed"):format(missed))
	Check("the walk of shown icons makes nothing, as the game's", shown < 0.02, ("%.3f"):format(shown))
	-- (The game's 0.83 KB a look was nearly all the pool walk's closure: under
	-- 0.2 since the walk fix, 2026-12-03.)
	Check("a drain ring look under 0.2 KB a call (the game's 0.83 before the pool walk fix)", ring < 0.2,
		("%.3f"):format(ring))

	-- UpdateReadyOnly's pace standing still: the game's did 10 full passes in
	-- 10 s, of 110 calls (perf step 15, q8114).
	do
		local pace = ns.readyPace
		local passes0, calls0 = pace.passes or 0, pace.calls or 0
		for _ = 1, 950 do bench:Step(1 / 95) end
		local passes, calls = (pace.passes or 0) - passes0, (pace.calls or 0) - calls0
		WeighToday("UpdateReadyOnly standing still: full passes and calls in 10 s within 2x of the game's (10, 110)",
			"UpdateReadyOnly", passes >= 5 and passes <= 20 and calls >= 55 and calls <= 220, ("%d passes, %d calls"):format(passes, calls))
	end
	print("NOTE the hover check over every faded frame (tickTables.Hovered): the game's 0.24 KB a call, the bench's about"
		.. " 0.1: not known, not checked")

	-- The four jobs split into pieces (perf step 14 partsplit, q844a): KB a
	-- call, measured with the bench counting (its own garbage left out of
	-- Cinematic's collectgarbage), as the jobs run in a replay.
	local realGC = rawget(_G, "BENCH_REAL_COLLECTGARBAGE")
	bench.counting = true
	realGC("collect")
	realGC("stop")
	local function Part(fn, before)
		local total = 0
		for _ = 1, N do
			if before then before() end
			local a = collectgarbage("count")
			local depth = bench:JobOpen("simgarbage part")
			fn()
			bench:JobClose(depth)
			total = total + (collectgarbage("count") - a)
		end
		return total / N
	end
	local f = function() end
	local SPLIT = {
		{ "the game's timer call (C_Timer.After)", 0.00, function() C_Timer.After(60, f) end },
		{ "the nameplate list (C_NamePlate.GetNamePlates)", 0.09, function() C_NamePlate.GetNamePlates() end },
		{ "Enemies in yd fade, one full look", 0.10, function() ns.plates.NearUpdate(nil, 0.01) end,
			function() ns.plates.nearAt = 0 end },
		{ "Plate marks When check, one call", 0.35, function()
			(ns.plateMarkCheck.WhenTickAll or ns.plateMarkCheck.WhenTick)() -- (its walk's steps too)
		end },
		{ "rule facts worked out afresh", 1.64, function() ns.RefreshRuleFacts() ns.RuleFactsNow() end },
		-- (These two were 0.75 and 0.78 in the game: the pool walk's closure,
		-- gone since 2026-12-03, GetNextActive.)
		{ "UpdateReadyOnly's CenterCooldownIcons", 0.00, function() ns.CenterCooldownIcons() end },
		{ "UpdateReadyOnly's CooldownViewersShown", 0.00, function() ns.CooldownViewersShown() end },
		{ "UpdateReadyOnly's SlideCooldownIcons", 0.00, function() ns.SlideCooldownIcons(0.1) end },
		-- (Perf step 15 partsplit2, q8114.)
		{ "Server message watch, one look", 0.03, function() ns.ServerMessageLook() end },
		{ "a chat window's last line (GetMessageInfo)", 0.00, function()
			local c1 = rawget(_G, "ChatFrame1")
			c1:GetMessageInfo(c1:GetNumMessages())
		end },
		{ "the mouse focus (ns.MouseFocus)", 0.07, function() ns.MouseFocus() end },
		{ "UpdateReadyOnly, one pass forced", 0.00, function() ns.UpdateReadyOnly(0.1) end,
			function() ns.readyPace.due = true end },
		{ "the director's scene decision (ns.DecideScene)", 0.00, function()
			ns.DecideScene(ns.lastCinematic, GetTime(), ns.OnTaxi(), ns.IsPlayerActive())
		end },
		{ "the director's own step (ns.DirectorStep)", 0.01, function() ns.DirectorStep() end },
	}
	-- (Cut by the second garbage cut, 2026-12-04: well under the game's
	-- figure from before it, till it's recorded again.)
	local SPLIT_CUT = { ["Plate marks When check, one call"] = true, ["rule facts worked out afresh"] = true }
	for _, row in ipairs(SPLIT) do
		local ok, kb = pcall(Part, row[3], row[4])
		if SPLIT_CUT[row[1]] then
			Check(("%s well under the game's %.2f KB a call from before %s (recorded again: move it back to held)")
				:format(row[1], row[2], CUT2), ok and kb < row[2] / 2, ok and ("%.3f"):format(kb) or kb)
		else
			-- (Under 0.05 KB in the game: as good as none; the bench's under 0.1.)
			local fits = ok and (row[2] < 0.05 and kb < 0.1 or (kb >= row[2] / 2 and kb <= row[2] * 2))
			-- (Too little is today's code made cheaper, where its file changed since; too much always fails.)
			local label, text = ("%s within 2x of the game's %.2f KB a call"):format(row[1], row[2]), ok and ("%.3f"):format(kb) or kb
			if row[1]:find("^Enemies in yd fade") and ok and kb < row[2] / 2 then
				WeighToday(label, "Enemies in yd fade", fits, text)
			else
				Check(label, fits, text)
			end
		end
	end
	-- BuildManagedListStep's parts over one round (KB). Held: the ones within 2x
	-- (the two walks of UIParent's children since its other children are stood
	-- in, SimCore.lua Core.TopLevel, q5ee9). Off: the minimap header (about 2.7x
	-- the game's: not known).
	local ROUND = { ["scanner 1"] = 2.227, ["scanner 3"] = 0.258, ["top level frames"] = 8.578,
		["issue reporter, bar art, detached"] = 10.125 }
	local OFF_ROUND = { ["minimap header"] = 0.594 }
	for _ = 1, 50 do if ns.BuildManagedListStep() then break end end
	local parts = {}
	for _ = 1, 50 do
		local a = collectgarbage("count")
		local done = ns.BuildManagedListStep()
		local part = tostring(ns.BuildManagedListPart and ns.BuildManagedListPart())
		parts[part] = (parts[part] or 0) + (collectgarbage("count") - a)
		if done then break end
	end
	-- (Cut by the second garbage cut: the Issue Reporter looked for only where
	-- its addon loads; the raid scanner's throwaway tables gone.)
	local ROUND_CUT = { ["scanner 1"] = true, ["issue reporter, bar art, detached"] = true }
	for part, game in pairs(ROUND) do
		-- (The recorded minute's scanners are numbered as they were then. Forever's own scanner, the group targeting
		-- prompt's (3e99c76c, 2026-12-16), went in first since: the recorded 1 is now 2 and 3 is 4. A minute
		-- recorded again on this code is numbered as the code is: take this shift out then.)
		local at = part:gsub("^scanner (%d+)$", function(n) return "scanner " .. (tonumber(n) + (ns.isRetail and 0 or 1)) end)
		local kb = parts[at] or 0
		if ROUND_CUT[part] then
			Check(("BuildManagedListStep's %s well under the game's %.2f KB a round from before %s (recorded again: "
				.. "move it back to held)"):format(part, game, CUT2), kb < game / 2, ("%.3f"):format(kb))
		elseif part == "top level frames" then
			-- (Since 3441883c it fills a kept list: less garbage than the recorded game run is fine, more than 2x
			-- fails. Recorded again: hold it within 2x as the others.)
			Check(("BuildManagedListStep's %s no more than 2x the game's %.2f KB a round"):format(part, game),
				kb <= game * 2, ("%.3f"):format(kb))
		else
			Check(("BuildManagedListStep's %s within 2x of the game's %.2f KB a round"):format(part, game),
				kb >= game / 2 and kb <= game * 2, ("%.3f"):format(kb))
		end
	end
	for part, game in pairs(OFF_ROUND) do
		print(("NOTE BuildManagedListStep's %s: %.2f KB a round, the game's %.2f, not checked"):format(part, parts[part] or 0,
			game))
	end
	bench.counting = false
	realGC("restart")
end

-- The fight minute (simcalfight qfaf4, 2026-12-02, Forever, the level 30 druid
-- in Arathi Highlands, open world): the game's own rows kept in the
-- scenario's header (gameKb, 20 s, collection paused), set against the bench's
-- by garbage.lua. Held: each row within 2x a call, and its calls a frame within
-- 2x where the game's is 0.02 or more (finer than garbage.lua's two decimals
-- can't be weighed). Off: listed with why.
do
	local FIGHT_HELD = {
		["Update tick"] = "bench artifacts gone",
		["UpdateReadyOnly"] = "the Cooldown Manager's pools",
		["Unit power keep"] = "the game's bar calls recorded",
		["Personal mana cost events"] = "the copy the game ran loaded (CinematicDev.toc)",
		["Unit frame dress"] = "the game's bar calls recorded",
		["minimap reveal: quest areas look"] = "your map and its quests recorded",
		["loop QuestGlow.lua:1274"] = "the minimap tracking menu recorded",
		["UpdateTint"] = "bench artifacts gone",
		["Cooldown Missing pass"] = "the Cooldown Manager's pools",
		["BuildManagedListStep"] = "UIParent's other children stood in",
		["IsCameraOffHere"] = "bench artifacts gone",
		["UpdatePlates"] = "the plate template recorded",
		["Drain ring watcher"] = "the Cooldown Manager's pools",
		["loop CooldownRing.lua:706"] = "the Cooldown Manager's pools",
		["Shoulder Cam driver"] = "bench artifacts gone",
		["WarmCombatShown"] = "the fight's frames recorded",
		["Camera script watcher"] = "its pace the game's in qfaf4 (a fifth of it in qfa46: why not known)",
		["loop CooldownStacks.lua:216"] = "the Cooldown Manager's pools",
	}
	-- (Held till the minute was recorded again, b66bd370 2026-12-05: the game's rows of the new one
	-- haven't got them. Back to held once a minute has.)
	local GONE = "not among the game's rows since the minute was recorded again (2026-12-03 06:23)"
	local FIGHT_OFF = {
		["frames pass: combat list"] = GONE, ["GetCombatShownFrames"] = GONE, ["Cooldown stacks"] = GONE,
		["UpdateFrames"] = "about 0.4 of the game's a call: its applying part (below)",
		["frames pass: peeks and minimap reveal"] = "about half the game's: not known",
		["frames pass: applying"] = "about a sixth of the game's: not known",
		["Plate marks When check"] = "about an eighth of the game's: not known (the same standing still)",
		["Chat filter"] = "the game's 18 KB a call; the bench's chat windows hold no history: not known if that's it",
		["UpdateTooltip"] = "about 0.4 of the game's: not known",
		["Plate parts events"] = "about a third of the game's: not known",
		["IsEntryHovered"] = "a tenth of the game's: not known (standing still too, the hover check)",
		["Enemies in yd fade"] = "just under half the game's a call, its pace near: not known",
	}
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/garbage.lua calibrate-quest-forever --saved "%s" 2>&1')
		:format(saved))
	local out = pipe:read("*a")
	pipe:close()
	local rows = {}
	for line in out:gmatch("[^\n]+") do
		local gameCf, benchCf, verdict, name = line:match(
			"^%s*[%d.]+%s+[%d.]+%s+[%d.]+%s+[%d.]+%s+([%d.]+)%s+([%d.]+)%s+(%S+)%s+(.-)%s*$")
		if verdict then
			rows[(name:gsub(" %(under .-%)$", ""))] = { verdict = verdict, game = tonumber(gameCf), bench = tonumber(benchCf) }
		end
	end
	Check("the fight: garbage.lua read the minute's own rows", out:find("the minute's own garbage by row", 1, true) ~= nil
		and next(rows) ~= nil, out:sub(1, 400))
	-- (The rows' total said from them, not "?": 2026-12-03, here-1203-0524.)
	Check("the fight: the game's rows' total said beside the bench's",
		out:find("game: [%d.]+ KB a second in the rows") ~= nil, out:match("bench: [^\n]*"))
	for name, why in pairs(FIGHT_HELD) do
		local row = rows[name]
		local where = Changed(out)[name]
		Weigh(("the fight: %s within 2x a call of the game's (%s)"):format(name, why), row and row.verdict,
			row and row.verdict == "ok", row and row.verdict, where)
		if row and row.game >= 0.02 then
			Weigh(("the fight: %s runs within 2x of the game's pace (calls a frame)"):format(name), row.verdict,
				row.bench >= row.game / 2 and row.bench <= row.game * 2, ("%.2f vs %.2f"):format(row.bench, row.game), where)
		end
	end
	for name, why in pairs(FIGHT_OFF) do
		local row = rows[name]
		print(("NOTE the fight: %s: %s, not checked: %s"):format(name, row and row.verdict or "?", why))
	end
end

-- The flash on ready (simcalfight q219d, 2026-12-02, the level 30 druid in
-- Hillsbrad, spells with real cooldowns used; Tools/sim/scenarios/
-- calibrate-flash-forever): each Cooldown Manager icon's cooldown recorded
-- with each of the game's refreshes (fb4de35). Held: CooldownFlash runs
-- within 10% of the game's pace (calibrate.lua's "ok"). Before, recorded
-- once at the start, the bench never timed a flash (0 against 9.9 a second).
do
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/calibrate.lua calibrate-flash-forever --saved "%s" --out "%s" 2>&1')
		:format(saved, CALIB_OUT))
	pipe:read("*a")
	pipe:close()
	local file = io.open(CALIB_OUT .. "/calibrate-flash-forever.txt")
	local text = file and file:read("*a") or ""
	if file then file:close() end
	local game, bench, verdict = text:match("\n%s*([%d.]+)%s+([%d.]+)%s+(%S+)[^\n]-CooldownFlash\n")
	Weigh("the flash on ready runs at the game's pace (CooldownFlash, runs a second within 10%)", verdict,
		verdict == "ok", ("%s vs the game's %s"):format(tostring(bench), tostring(game)), Changed(text).CooldownFlash)
	local keeper = text:match("\n%s*[%d.]+%s+([%d.]+)%s+plate keeper: plates checked")
	print(("NOTE the flash minute: the plate keeper checked %s faded plates a second on the bench, the game's 237.6: "
		.. "q219d was recorded before the game's faded plate pool was (checked on the pool minute below), "
		.. "not checked"):format(tostring(keeper)))
end

-- The game's faded plate pool (simcalfight qe972, 2026-12-02, the level 30
-- druid in Hillsbrad; Tools/sim/scenarios/calibrate-pool-forever): 5 released
-- plate frames Cinematic still held faded at the start, copied to the bench
-- (c74a81d). Held: the plate keeper runs at the game's pace (within 10%) and
-- checks within 1.5x of the game's plates a second (231.5). Before, the bench's
-- pool started empty and its keeper barely ran.
do
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/calibrate.lua calibrate-pool-forever --saved "%s" --out "%s" 2>&1')
		:format(saved, CALIB_OUT))
	pipe:read("*a")
	pipe:close()
	local file = io.open(CALIB_OUT .. "/calibrate-pool-forever.txt")
	local text = file and file:read("*a") or ""
	if file then file:close() end
	local game, bench, verdict = text:match("\n%s*([%d.]+)%s+([%d.]+)%s+(%S+)[^\n]-Plate keeper\n")
	local where = Changed(text)["Plate keeper"]
	Weigh("the plate keeper runs at the game's pace with the game's faded plate pool (within 10%)", verdict,
		verdict == "ok", ("%s vs the game's %s"):format(tostring(bench), tostring(game)), where)
	local gameChecked, benchChecked = text:match("\n%s*([%d.]+)%s+([%d.]+)%s+plate keeper: plates checked")
	gameChecked, benchChecked = tonumber(gameChecked), tonumber(benchChecked)
	Weigh("the plate keeper checks within 1.5x of the game's plates a second", verdict,
		gameChecked and benchChecked and benchChecked >= gameChecked / 1.5 and benchChecked <= gameChecked * 1.5,
		("%s vs the game's %s"):format(tostring(benchChecked), tostring(gameChecked)), where)
end

-- The Forever range minute (q77f9, 2026-12-03 06:05, a fight by mobs, plates
-- crossing 30 yards; Tools/sim/scenarios/calibrate-range-forever): each
-- plate's range ring answers recorded (inRange, interactN) and the spellbook
-- and bars carried (79fe588), so ns.UnitWithinYards answers as in the game.
-- Held: Enemies in yd fade runs within 25% of the game's pace (12.48/s game,
-- 10.26/s bench; was -54% on the pool minute with no range answers).
do
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/calibrate.lua calibrate-range-forever --saved "%s" --out "%s" 2>&1')
		:format(saved, CALIB_OUT))
	pipe:read("*a")
	pipe:close()
	local file = io.open(CALIB_OUT .. "/calibrate-range-forever.txt")
	local text = file and file:read("*a") or ""
	if file then file:close() end
	local game, bench, verdict = text:match("\n%s*([%d.]+)%s+([%d.]+)%s+(%S+)[^\n]-Enemies in yd fade\n")
	game, bench = tonumber(game), tonumber(bench)
	local changed = Changed(text)
	Weigh("Enemies in yd fade runs within 25% of the game's pace with the recorded range answers", verdict,
		game and bench and game > 0 and math.abs(bench - game) / game <= 0.25,
		("%s vs the game's %s"):format(tostring(bench), tostring(game)), changed["Enemies in yd fade"])
	-- (RangeHint on the game's range checks, C_Spell.EnableSpellRangeCheck on
	-- the bench since 2026-12-03: without it, it polled every frame, its
	-- :1113 loop 72.98/s bench-only and the :947 one never ran.)
	-- (Its loops added up: a loop is named by its line, which moves as
	-- RangeHint.lua is edited after the recording, 947 to 949 the same day.)
	local hintGame, hintBench, hintVerdict, hintWhere = 0, 0, nil, nil
	for g, b, v, loop in text:gmatch("\n%s*([%d.]+)%s+([%d.]+)%s+(%S+)[^\n]-(loop RangeHint%.lua:%d+)") do
		hintGame, hintBench = hintGame + tonumber(g), hintBench + tonumber(b)
		if v == "CHANGED" then hintVerdict, hintWhere = v, changed[loop] end
	end
	Weigh("RangeHint runs on the game's range checks, as in the game: its loops at the game's pace (within 25%), "
		.. "no per-frame polling", hintVerdict, hintGame > 0 and math.abs(hintBench - hintGame) / hintGame <= 0.25,
		("%.2f vs the game's %.2f"):format(hintBench, hintGame), hintWhere)
end

-- The Forever minute with the pool's frames taken (q7b26, 2026-12-03 06:23, a
-- fight by mobs; Tools/sim/scenarios/calibrate-took-forever): the 3 faded
-- frames at the start went to plates at 1.7, 48.9 and 49.0 s ("platePool"
-- took), handed over the same on the bench. Held: the plate keeper within 10%
-- of the game's pace (82.13/s game, 89.16 bench). Off, not checked:
-- RangeHint's loop (2.70/s game, 0.12 bench), not known why.
do
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/calibrate.lua calibrate-took-forever --saved "%s" --out "%s" 2>&1')
		:format(saved, CALIB_OUT))
	pipe:read("*a")
	pipe:close()
	local file = io.open(CALIB_OUT .. "/calibrate-took-forever.txt")
	local text = file and file:read("*a") or ""
	if file then file:close() end
	local game, bench, verdict = text:match("\n%s*([%d.]+)%s+([%d.]+)%s+(%S+)[^\n]-Plate keeper\n")
	Weigh("the plate keeper runs at the game's pace with the pool's frames taken when the game took them (within 10%)",
		verdict, verdict == "ok", ("%s vs the game's %s"):format(tostring(bench), tostring(game)),
		Changed(text)["Plate keeper"])
end

-- The retail minute (simhere, 2026-12-03 05:24, Silvermoon, the level 90
-- shaman mounted, 22 plates up, the camera turning from 30 s; Tools/sim/
-- scenarios/calibrate-here-1203-0524-retail): the game's own rows in its
-- header, played with retail's saved settings (garbage.lua picks the
-- recording's client's since this round: Forever's jumpWatchOn = false had
-- the JumpWatch loop never run). Held: each row within 2x a call. Off:
-- listed with why. SKIP without retail's dev copy settings on this PC.
do
	local retailSaved = dofile("Tools/sim/saved.lua")("retail")
	if not retailSaved then
		print("SKIP the retail minute: no retail dev copy saved settings on this PC")
	else
		-- (The round that brought each: 2026-12-03, "here-1203-0524".)
		local HERE_HELD = {
			["loop JumpWatch.lua:238"] = "retail's saved settings played (was NO RUN)",
			["UpdatePlates"] = "no raid marker on every unit, strsplit without garbage (was x8.6)",
			["Core events"] = "no raid marker on every unit, strsplit without garbage (was x8.8)",
			["Plate parts events"] = "retail's saved settings played (was x3.8)",
			["Cooldown Missing pass"] = "retail's saved settings played (was x4.0)",
			["Plate wake"] = "retail's saved settings played (was x2.3)",
			["UpdateReadyOnly"] = "as recorded", ["UpdateTint"] = "as recorded",
			["BuildManagedListStep"] = "as recorded", ["Combat text plates"] = "as recorded",
			["IsCameraOffHere"] = "as recorded", ["loop CooldownStacks.lua:216"] = "as recorded",
			["Cooldown stacks"] = "as recorded", ["Camera director guard"] = "as recorded",
			["Camera director"] = "as recorded", ["Cooldown numbers"] = "as recorded",
			["ns.DecideScene"] = "as recorded", ["UpdateCVars"] = "as recorded",
			["frames pass: mouse hover"] = "as recorded",
		}
		local HERE_OFF = {
			["Update tick"] = "about half the game's: its parts below (death and minimap, UpdateTooltip)",
			["UpdateFrames"] = "most of the game's is its death and minimap part (below)",
			["frames pass: death and minimap"] = "this recording has no widget sets: the prey hunt check's walk "
				.. "of them (UI/Tracking.lua ns.IsHuntingPrey) is all of it, 19.4 KB a forced call in the game "
				.. "(q4ba5); held on the here-1203-0629 minute below",
			["UpdateTooltip"] = "GameTooltip never shown on the bench: the recorder noted its show without "
				.. "writing it (fixed in SimCore.lua's ShownCheck); held on the here-1203-0629 minute below",
			["Plates refresh step"] = "a third of the game's (was 33x): this recording has no NPC titles, and "
				.. "titled NPCs' service kinds are part of it (0.021 KB a call here, 0.031 on here-1203-0629, which "
				.. "has them)",
			["Plate marks When check"] = "about a third of the game's: not known",
			["Raid frame dress"] = "about a third of the game's: not known",
			["ActiveEvent"] = "its pace twice the game's, a quarter a call: not known",
			["Camera script watcher"] = "about a third of the game's: not known",
			["frames pass: after"] = "a twentieth of the game's: not known",
			["loop TooltipParts.lua:843"] = "the tooltip's fade: GameTooltip never shown (UpdateTooltip, above)",
		}
		local pipe = io.popen('python -I Tools/offline/run.py Tools/sim/garbage.lua calibrate-here-1203-0524-retail 2>&1')
		local out = pipe:read("*a")
		pipe:close()
		local rows = {}
		for line in out:gmatch("[^\n]+") do
			local gameKb, benchKb, verdict, name = line:match(
				"^%s*[%d.]+%s+[%d.]+%s+([%d.]+)%s+([%d.]+)%s+[%d.]+%s+[%d.]+%s+(%S+)%s+(.-)%s*$")
			if verdict then
				rows[(name:gsub(" %(under .-%)$", ""))] = { verdict = verdict, game = tonumber(gameKb),
					bench = tonumber(benchKb) }
			end
		end
		Check("the retail minute: played with retail's saved settings",
			out:find("saved settings: [^\n]*\\_retail_\\") ~= nil, out:match("== garbage by job[^\n]*"))
		for name, why in pairs(HERE_HELD) do
			local row = rows[name]
			Weigh(("the retail minute: %s within 2x a call of the game's (%s)"):format(name, why), row and row.verdict,
				row and row.verdict == "ok", row and row.verdict, Changed(out)[name])
		end
		-- (Off, but never again over the game's: the stub's raid marker on
		-- every plate made it 33x.)
		local roll = rows["Plates refresh step"]
		Weigh("the retail minute: Plates refresh step no more than 2x the game's a call (was 33x: a raid marker on "
			.. "every unit)", roll and roll.verdict, roll and roll.bench <= roll.game * 2,
			roll and ("%.3f vs %.3f"):format(roll.bench, roll.game), Changed(out)["Plates refresh step"])
		for name, why in pairs(HERE_OFF) do
			local row = rows[name]
			print(("NOTE the retail minute: %s: %s, not checked: %s"):format(name, row and row.verdict or "?", why))
		end
	end
end

-- The second Silvermoon minute (simhere q4ba5, 2026-12-03 06:29, the same
-- place and character, 24 plates up, turning from 30 s;
-- scenarios/calibrate-here-1203-0629-retail): the first with each unit's
-- raid marker, NPCs' tooltip line 2 and the game's widget sets recorded
-- (SimCore.lua READS, LookWidgets). Held: each row within 2x a call, the
-- three the first minute couldn't answer among them.
if dofile("Tools/sim/saved.lua")("retail") then
	local HERE2_HELD = {
		["frames pass: death and minimap"] = "the widget sets played: the prey hunt check walks 58 widgets once "
			.. "a second (q4ba5's parts step: 19.4 KB a forced call, the rest of the part 0); was 0 on the bench",
		["UpdateFrames"] = "its death and minimap part played",
		["Update tick"] = "its death and minimap part and UpdateTooltip played",
		["UpdateTooltip"] = "GameTooltip's shows recorded (ShownCheck)",
		["loop JumpWatch.lua:238"] = "as on the first minute", ["UpdateReadyOnly"] = "as recorded",
		["UpdateTint"] = "as recorded", ["UpdatePlates"] = "with NPC titles, LEVEL the game's",
		["BuildManagedListStep"] = "as recorded", ["IsCameraOffHere"] = "as recorded",
		["Combat text plates"] = "as recorded", ["Cooldown numbers"] = "as recorded",
		["Cooldown Missing pass"] = "as recorded", ["Plate wake"] = "as recorded",
		["Plate parts events"] = "as recorded",
	}
	local pipe = io.popen('python -I Tools/offline/run.py Tools/sim/garbage.lua calibrate-here-1203-0629-retail '
		.. '--row "Plates refresh step" 2>&1')
	local out = pipe:read("*a")
	pipe:close()
	local rows = {}
	for line in out:gmatch("[^\n]+") do
		local gameKb, benchKb, verdict, name = line:match(
			"^%s*[%d.]+%s+[%d.]+%s+([%d.]+)%s+([%d.]+)%s+[%d.]+%s+[%d.]+%s+(%S+)%s+(.-)%s*$")
		if verdict then
			rows[(name:gsub(" %(under .-%)$", ""))] = { verdict = verdict, game = tonumber(gameKb),
				bench = tonumber(benchKb) }
		end
	end
	for name, why in pairs(HERE2_HELD) do
		local row = rows[name]
		Weigh(("the second retail minute: %s within 2x a call of the game's (%s)"):format(name, why),
			row and row.verdict, row and row.verdict == "ok", row and row.verdict, Changed(out)[name])
	end
	-- (Plates refresh step: under the minute's 30th garbage row, 0.56 KB a
	-- second, the only rows its header kept then; at the profiler's 5.84
	-- calls a second, under 0.096 KB a call (the first minute's game: 0.057).
	-- The bench's no more than twice that ceiling, as every row here: the same
	-- code read 0.090 to 0.108 run to run (2026-12-12, 6 runs). Before LEVEL was
	-- the game's, every untitled NPC read "<Level 90>": 0.271.)
	local roll = tonumber(out:match("%-%- row Plates refresh step: ([%d.]+) KB a call"))
	Weigh("the second retail minute: Plates refresh step within 2x of the game's ceiling, 0.096 KB a call (was 0.271: "
		.. "no LEVEL, every NPC titled \"<Level 90>\")", roll and "ok", roll ~= nil and roll <= 0.192,
		roll and ("%.4f KB a call"):format(roll), Changed(out)["Plates refresh step"])
else
	print("SKIP the second retail minute: no retail dev copy saved settings on this PC")
end

-- The saved settings per client, one lookup (Tools/sim/saved.lua): every
-- bench tool asks it, none looks in one client's folder (frametime.lua and
-- simturn.lua looked in _forever_ for a retail minute till 2026-12-03).
do
	local SavedFile = dofile("Tools/sim/saved.lua")
	for _, client in ipairs({ "forever", "retail" }) do
		local path = SavedFile(client)
		Check(("saved.lua: %s's settings from its own folder"):format(client), path == nil
			or path:find("\\_" .. client .. "_\\", 1, true) ~= nil, path)
	end
	local stray = {}
	for _, file in ipairs({ "Tools/sim/garbage.lua", "Tools/sim/frametime.lua", "Tools/sim/calibrate.lua",
		"Tools/offline/simturn.lua", "Tools/offline/simgarbage.lua", "Tools/sim/coverage.lua" }) do
		local f = io.open(file, "rb")
		local text = f and f:read("*a") or ""
		if f then f:close() end
		if text:find("CinematicDev.lua\" 2>nul", 1, true) or not text:find("Tools/sim/saved.lua", 1, true) then
			stray[#stray + 1] = file
		end
	end
	Check("every bench tool finds the saved settings through Tools/sim/saved.lua", #stray == 0,
		table.concat(stray, ", "))
end

-- The stand-in's strsplit: the game's pieces (each character of sep splits,
-- the limit's last piece holds the rest) and no garbage past them.
do
	local Split = dofile("Tools/offline/wow.lua").Split
	local function Pieces(...)
		local n, t = select("#", ...), { ... }
		return n .. ":" .. table.concat(t, "|", 1, n)
	end
	Check("strsplit: a GUID's pieces", Pieces(Split("-", "Creature-0-1-2-3-12345-00")) == "7:Creature|0|1|2|3|12345|00")
	Check("strsplit: an empty last piece", Pieces(Split("-", "a-")) == "2:a|")
	Check("strsplit: any of sep's characters", Pieces(Split(" ,", "a b,c")) == "3:a|b|c")
	Check("strsplit: the limit's last piece holds the rest", Pieces(Split("-", "a-b-c", 2)) == "2:a|b-c")
	local guid = "Creature-0-1-2-3-12345-00"
	Split("-", guid)
	collectgarbage("collect")
	collectgarbage("stop")
	local a = collectgarbage("count")
	for _ = 1, 100 do Split("-", guid) end
	local kb = (collectgarbage("count") - a) / 100
	collectgarbage("restart")
	Check("strsplit: a GUID split again makes no garbage (its pieces already strings)", kb < 0.01, ("%.4f KB"):format(kb))
end

-- What tells which rows' code changed since their minute (Tools/sim/
-- codechange.lua): a job's file from its "<file>.lua:<line>" or its profiler
-- name; files saved after the minute's game loaded them, by time on disk.
do
	local CodeChange = dofile("Tools/sim/codechange.lua")
	local lines = { "F\tVisions/RangeHint.lua\t2026-12-03 06:29:31", "N\tPlate keeper\tEffects.lua",
		"N\tCore events\tCore.lua", "F\tCore.lua\t2026-12-03 06:40:00",
		"N\tUpdateTint\tAtmosphere/Tint.lua", "N\tUpdateTint\tCore.lua", "N\tUpdatePlates\tEffects.lua" }
	local i = 0
	local c = CodeChange.FromLines("2026-12-03 06:20:00", "loaded", function() i = i + 1 return lines[i] end)
	Check("codechange: a loop's file from its name, a profiler name's file, an unchanged one nil",
		c.For("loop RangeHint.lua:949") == "Visions/RangeHint.lua" and c.For("frame: SetOnUpdate Visions/RangeHint.lua:949")
		== "Visions/RangeHint.lua" and c.For("Core events (under Update tick)") == "Core.lua" and c.For("Plate keeper") == nil
		and c.For("loop QuestGlow.lua:1274") == nil, tostring(c.For("Plate keeper")))
	Check("codechange: a function on ns by its bare name and the deep profile's, any file that sets it",
		c.For("UpdateTint") == "Core.lua" and c.For("ns.UpdateTint (under Update tick)") == "Core.lua"
		and c.For("UpdatePlates") == nil, tostring(c.For("UpdateTint")))
	Check("codechange: the header line names each changed file and its time",
		c.Summary():find("2 of Cinematic's files changed since the game loaded it (2026-12-03 06:20:00)", 1, true) ~= nil
		and c.Summary():find("Visions/RangeHint.lua 06:29", 1, true) ~= nil, c.Summary())
	local old = CodeChange.Load({ date = "2000-01-01 00:00:00" })
	local future = CodeChange.Load({ uiLoaded = "2999-01-01 00:00:00", date = "2000-01-01 00:00:00" })
	Check("codechange: on disk, every file changed since 2000 (Plate keeper's Effects.lua found by name); none after "
		.. "2999; the UI's load time used over the recording's date; no date, nothing said",
		old and old.For("Plate keeper") == "Effects.lua" and old.basis == "recorded"
		and old.Summary():find("since the minute was recorded (2000-01-01 00:00:00; ", 1, true) ~= nil
		and future and #future.files == 0 and future.basis == "loaded" and CodeChange.Load({}) == nil,
		old and #old.files)
	-- (The tick's steps and the frames pass's parts: no ns.Profiled of theirs to go by. 2026-12-12.)
	Check("codechange: on disk, a tick step and a timed part found (UpdateTint, frames pass: mouse hover)",
		old and old.For("UpdateTint") == "Atmosphere/Tint.lua" and old.For("frames pass: mouse hover") == "Frames.lua"
		and old.For("UpdateFrames") == "Frames.lua", old and tostring(old.For("UpdateTint")))
	local before = fails
	Weigh("codechange: a CHANGED row is skipped", "CHANGED", false, nil, "Visions/RangeHint.lua 06:29")
	Check("codechange: a CHANGED row is skipped, not failed", fails == before)
end

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
