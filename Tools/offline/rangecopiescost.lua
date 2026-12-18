-- What the row copies cost (the user, 2026-12-18: "run perf first"). Lua CPU and garbage per frame
-- on the stand-in, in the states that matter, 60 frames a second for 20 s with the answers flipping
-- (an enemy walking in and out of range each 2 s). Not the game's own cost (its range calls, the
-- draw): ours only. Printed, and checked against budgets so a later change that adds garbage fails.
--   python -I Tools/offline/run.py Tools/offline/rangecopiescost.lua [forever|retail]
-- luacheck: push ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RL, Check, Run, Answer = env.ns, env.RL, env.Check, env.Run, env.Answer
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
env.EventMode()
ns.IsCineModeOn = function() return false end
ns.db.handleRangeHint = true
local function Clean()
	for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do ns.db[choice.key] = "none" end
	ns.db.rangeLookSelfHighlight = false
	for _, slot in ipairs(ns.RANGE_SLOTS) do ns.RangeResetSlot(slot) end
	for _, place in ipairs({ "Plate", "Frame" }) do ns.db["rangePlaceWhen" .. place] = "out" end
end
local SPELLS = { 2136, 116, 133 }
env.Target(true)
local RunReal = Run
local noLooks = os.getenv("NOLOOKS") ~= nil -- (the looks' frame held off: Range Hint's own cost alone)
Run = function(seconds, dt)
	if noLooks then RL.driver:Hide() end
	return RunReal(seconds, dt)
end
local function Measure(name, setup)
	Clean()
	setup()
	ns.RangeHintRefresh() ns.RangeLooksRefresh()
	for _, id in ipairs(SPELLS) do Answer(id, true) end
	Run(2)
	collectgarbage() collectgarbage()
	local t0, frames = os.clock(), 0
	local flip = false
	for second = 1, 20 do
		if second % 2 == 1 then
			flip = not flip
			for _, id in ipairs(SPELLS) do Answer(id, flip) end
		end
		Run(1, 1 / 60)
		frames = frames + 60
	end
	local cpu = os.clock() - t0
	-- (Garbage made: the heap's growth before a collection, the collector off for the run.)
	collectgarbage("stop")
	-- (CPU is os.clock over 1200 frames: coarse, read as "about the same", not as a difference.)
	-- (Garbage is counted only on lines of the addon's own files: the stand-in's event dispatch and
	-- frame bookkeeping (Tools/offline/*) make plenty of their own, and the game's is not ours.)
	local ours, last, lastc, lines = 0, nil, collectgarbage("count"), {}
	debug.sethook(function(_, line)
		local c = collectgarbage("count")
		if last and c > lastc and last:find("Tools[/\\]offline", 1) == nil then
			ours = ours + (c - lastc)
			lines[last] = (lines[last] or 0) + (c - lastc)
		end
		last = debug.getinfo(2, "S").short_src .. ":" .. line
		lastc = collectgarbage("count")
	end, "l")
	for second = 1, 10 do
		for _, id in ipairs(SPELLS) do Answer(id, second % 2 == 0) end
		Run(1, 1 / 60)
		-- (The stand-in's own garbage with twelve rows, 300 MB a second, hit run.py's 3 GB limit with
		-- the collector stopped for the ten: collected between seconds, the hook off for it.)
		debug.sethook()
		collectgarbage("restart") collectgarbage() collectgarbage("stop")
		last, lastc = nil, collectgarbage("count")
		debug.sethook(function(_, line)
			local c = collectgarbage("count")
			if last and c > lastc and last:find("Tools[/\\]offline", 1) == nil then
				ours = ours + (c - lastc)
				lines[last] = (lines[last] or 0) + (c - lastc)
			end
			last = debug.getinfo(2, "S").short_src .. ":" .. line
			lastc = collectgarbage("count")
		end, "l")
	end
	debug.sethook()
	if os.getenv("HOOK") == name then
		local list = {}
		for k, v in pairs(lines) do list[#list + 1] = { k, v } end
		table.sort(list, function(a, b) return a[2] > b[2] end)
		for i = 1, 8 do if list[i] then print(("  %7.1f KB %s"):format(list[i][2], list[i][1])) end end
	end
	collectgarbage("restart")
	local garbage = ours / 600 * 1024
	print(("COST %-34s %6.1f us a frame, %6.0f bytes of garbage a frame"):format(name, cpu / frames * 1e6, garbage))
	return cpu / frames * 1e6, garbage
end
Measure("no rows in use", function() end)
local _, gBase = Measure("one plate row (brackets)", function() ns.db.rangeLookPlate = "brackets" ns.db[ns.RangeHintSpellKey("Plate")] = 2136 end)
local _, gOff = Measure("copies not added, looks saved", function()
	ns.db.rangeLookPlate = "brackets" ns.db[ns.RangeHintSpellKey("Plate")] = 2136
	ns.db.rangeLookPlate2, ns.db.rangeLookPlate3 = "arrows", "beacon"
end)
-- (For scale: the same number of rows without copies, two base rows on two spells; and Under you's trail too.)
Measure("two base rows (Plate, Frame), 2 spells", function()
	ns.db.rangeLookPlate, ns.db.rangeLookFrame = "brackets", "fade"
	ns.db[ns.RangeHintSpellKey("Plate")], ns.db[ns.RangeHintSpellKey("Frame")] = 2136, 133
end)
Measure("three base rows (Plate, Frame, Edge)", function()
	ns.db.rangeLookPlate, ns.db.rangeLookFrame, ns.db.rangeLookEdge = "brackets", "fade", "vignette"
	ns.db[ns.RangeHintSpellKey("Plate")], ns.db[ns.RangeHintSpellKey("Frame")], ns.db[ns.RangeHintSpellKey("Edge")] = 2136, 133, 116
end)
local _, gThree = Measure("three plate rows, three spells", function()
	ns.db.rangeCopyPlate2, ns.db.rangeCopyPlate3 = true, true
	ns.db.rangeLookPlate, ns.db.rangeLookPlate2, ns.db.rangeLookPlate3 = "brackets", "arrows", "beacon"
	ns.db[ns.RangeHintSpellKey("Plate")], ns.db[ns.RangeHintSpellKey("Plate2")], ns.db[ns.RangeHintSpellKey("Plate3")] = 2136, 116, 133
end)
local _, gAll = Measure("plate x3 and frame x2", function()
	ns.db.rangeCopyPlate2, ns.db.rangeCopyPlate3, ns.db.rangeCopyFrame2 = true, true, true
	ns.db.rangeLookPlate, ns.db.rangeLookPlate2, ns.db.rangeLookPlate3 = "brackets", "arrows", "beacon"
	ns.db.rangeLookFrame, ns.db.rangeLookFrame2 = "fade", "portraitring"
	ns.db[ns.RangeHintSpellKey("Plate")], ns.db[ns.RangeHintSpellKey("Plate2")], ns.db[ns.RangeHintSpellKey("Plate3")] = 2136, 116, 133
	ns.db[ns.RangeHintSpellKey("Frame")], ns.db[ns.RangeHintSpellKey("Frame2")] = 133, 2136
end)
-- The most rows (rows, 2026-12-18): twelve, each its own look, the three spells shared out.
local _, gTwelve = Measure("twelve rows, every type", function()
	local db = ns.db
	for _, slot in ipairs({ "Plate2", "Plate3", "Frame2", "Edge2", "Camera2", "You2", "You3", "You4" }) do db["rangeCopy" .. slot] = true end
	for key, value in pairs({ rangeLookPlate = "brackets", rangeLookPlate2 = "arrows", rangeLookPlate3 = "beacon",
		rangeLookFrame = "fade", rangeLookFrame2 = "portraitring", rangeLookEdge = "vignette", rangeLookEdge2 = "letterbox",
		rangeLookCamera = "breathe", rangeLookCamera2 = "lean", rangeLookYou = "trail:dots", rangeLookYou2 = "reticle",
		rangeLookYou3 = "ripple" }) do db[key] = value end
	local n = 0
	for _, slot in ipairs(ns.RangeRowList()) do
		n = n + 1
		db[ns.RangeHintSpellKey(slot)] = SPELLS[n % 3 + 1]
	end
end)
-- The copies add no garbage while off, and not much with all of them on.
Check(gOff <= gBase + 8, ("copies saved but not added: no more garbage than one row (%.0f vs %.0f bytes a frame)"):format(gOff, gBase))
Check(gThree <= gBase + 16 and gAll <= gBase + 24, ("three and five rows: the addon's own garbage stays small (%.0f, %.0f vs %.0f bytes a frame)"):format(gThree, gAll, gBase))
Check(gTwelve <= gBase + 80, ("twelve rows: the addon's own garbage stays small (%.0f vs %.0f bytes a frame)"):format(gTwelve, gBase))
env.Done("rangecopiescost")
-- luacheck: pop
