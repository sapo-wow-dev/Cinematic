-- The replay bench held to the game's garbage (Lua 5.1, or Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simgarbage.lua
-- The druid's standing-still minute (Tools/sim/scenarios/calibrate-still-forever,
-- simcalstill q76ab) played with the dev copy's saved settings, set against
-- the game's own rows for that state, kept here (the logs aren't in the repo):
-- /cine debug perf's garbage by row, collection paused (qdb57), and its icon
-- walk step (cdmwalk, q28c9). Each row the bench has matched within 2x a call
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

-- The game's rows, qdb57 (2026-12-02 11:22, Forever, the level 28 druid in
-- Wetlands, standing still, CineMode, 89 fps): name, KB a second, calls a
-- frame, KB a call, parent.
local GAME = {
	{ "Update tick", 43.95, 1.00, 0.496 },
	{ "UpdateFrames", 24.35, 0.01, 24.352, "Update tick" },
	{ "loop QuestGlow.lua:1274", 9.42, 0.07, 1.570 },
	{ "UpdateTint", 7.05, 0.12, 0.646, "Update tick" },
	{ "UpdateReadyOnly", 5.33, 0.12, 0.489, "Update tick" },
	{ "Plate marks When check", 4.74, 0.02, 2.493 },
	{ "Cooldown Missing pass", 4.47, 0.04, 1.147 },
	{ "BuildManagedListStep", 4.27, 0.02, 1.940, "Update tick" },
	{ "Drain ring watcher", 3.23, 0.04, 0.828, "loop CooldownRing.lua:706" },
	{ "loop CooldownRing.lua:706", 3.17, 1.00, 0.036 },
	{ "IsCameraOffHere", 3.10, 0.04, 1.000, "Update tick" },
	{ "Enemies in yd fade", 2.61, 0.06, 0.466 },
	{ "loop CooldownStacks.lua:216", 1.90, 1.00, 0.021 },
	{ "Cooldown stacks", 1.84, 0.06, 0.375, "loop CooldownStacks.lua:216" },
	{ "Camera director guard", 1.67, 1.00, 0.019 },
	{ "Cooldown numbers", 1.43, 0.02, 0.750 },
}
-- Held within 2x a call (the round that brought each: 2026-12-02).
local HELD = {
	["loop QuestGlow.lua:1274"] = "the minimap tracking menu recorded",
	["UpdateTint"] = "bench artifacts gone",
	["IsCameraOffHere"] = "bench artifacts gone",
	["Cooldown Missing pass"] = "the Cooldown Manager's pools, as the game's secure pool",
	["Drain ring watcher"] = "the Cooldown Manager's pools",
	["loop CooldownRing.lua:706"] = "the Cooldown Manager's pools",
	["loop CooldownStacks.lua:216"] = "the Cooldown Manager's pools",
	["Cooldown stacks"] = "the Cooldown Manager's pools",
	["Cooldown numbers"] = "the Cooldown Manager's pools",
	["Camera director guard"] = "bench artifacts gone",
}
-- Off, not checked, and why (Tools/sim notes: sim-bench-garbage.md).
local OFF = {
	["Update tick"] = "the sum of its parts' gaps below",
	["UpdateFrames"] = "the minimap's quest-area look runs far less since 411a9c5 (the game's row is from before)",
	["UpdateReadyOnly"] = "not known (one pass: game 0.19 KB, bench 0, q28c9)",
	["Plate marks When check"] = "not known",
	["BuildManagedListStep"] = "about half the game's: not known",
	["Enemies in yd fade"] = "about 3x the game's: not known",
}

-- The dev copy's saved settings (as Tools/sim/garbage.lua finds them).
local list = io.popen('dir /b /s "C:\\Program Files (x86)\\World of Warcraft\\_forever_\\WTF\\Account\\CinematicDev.lua" 2>nul')
local saved
for line in (list and list:lines() or function() end) do
	line = line:gsub("\r", "")
	if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then saved = line end
end
if list then list:close() end
if not saved then
	print("SKIP no dev copy saved settings on this PC: the bench can't play the druid's own setup")
	print("all passed")
	return
end

local log = os.tmpname()
local f = assert(io.open(log, "w"))
f:write("11:22:29   standing still, garbage by row (collection paused, 10 s at 89 fps): 79.6 KB a second in the rows\n")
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
		Check(("%s within 2x a call of the game's (%s)"):format(name, HELD[name]), verdicts[name] == "ok", verdicts[name])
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
	Check("the walk of every icon within 2x of the game's 0.75 KB a call", all >= 0.375 and all <= 1.5, ("%.3f"):format(all))
	Check("the walk of shown icons makes nothing, as the game's", shown < 0.02, ("%.3f"):format(shown))
	Check("a drain ring look within 2x of the game's 0.83 KB a call", ring >= 0.415 and ring <= 1.66, ("%.3f"):format(ring))
end

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
