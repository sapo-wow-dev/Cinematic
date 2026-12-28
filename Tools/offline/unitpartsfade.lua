-- Unit frame parts fading after the mouse: the steps in between against the
-- old whole passes (dev tool, offline, Lua 5.1 via Tools/offline/run.py, the
-- replay bench):
--   python -I Tools/offline/run.py Tools/offline/unitpartsfade.lua < /dev/null
-- A hidden part of the player frame (its portrait) comes up with the mouse and
-- goes after it. Each step of that was a whole frames pass (~2.6 ms), /perf
-- 2026-12-28; now ns.UpdateFadingFrames carries it (Frames.lua,
-- tickTables.StepUnitParts). ns.perfOld.partsFade: as before. The same moves
-- through the real tick in both, a process each, in CineMode and out of it, in
-- a fight and not: the mouse on the frame and off; back on mid-fade; the frame
-- gone from under a still mouse; a Hover group with the portrait unticked.
-- After every frame: how far the part is up, its region's alpha and the
-- player frame's own. The new at a level the old was at within LAG frames (the
-- old pass ran every other tick, so a step can land a tick or two apart), the
-- same once settled, and far fewer whole passes.
-- A third run, broken on purpose (its steps leave the parts as they are), must
-- not pass for the old way.
-- Child run: unitpartsfade.lua old|new|broken (prints AT and PASSES lines).
-- Says PASS or FAIL per check.
local mode = arg and arg[1]
local FPS = 30
local LAG = 3 -- (frames, 0.1 s: see above)

if mode then
	-- (Kept till the end, so the two children work side by side, neither held by a full pipe.)
	local lines = {}
	local function Say(text) lines[#lines + 1] = text end
	local Bench = dofile("Tools/sim/bench.lua")
	local scenario = dofile("Tools/sim/scenarios/city-walk-forever.lua")
	local bench = Bench.New({ client = "forever", fps = FPS, frameMap = Bench.FrameMap(scenario, "forever"),
		plateMap = scenario.plateMap })
	local ns = bench.ns
	if mode == "old" then ns.perfOld = { partsFade = true } end
	local db = ns.db
	db.returnDelay = 0
	db.mouseover, db.mouseoverHold, db.handleFrames, db.enabled = true, 2, true, true
	ns.ProfileChosen = function() return true end
	-- (The player frame's portrait, as the game's frame has it.)
	local container = rawget(_G.PlayerFrame, "PlayerFrameContainer") or CreateFrame("Frame", nil, _G.PlayerFrame)
	rawset(_G.PlayerFrame, "PlayerFrameContainer", container)
	local portrait = container:CreateTexture()
	rawset(container, "PlayerPortrait", portrait)
	rawset(_G, "PlayerPortrait", portrait)
	ns.BumpSettings()
	ns.BuildManagedList()
	local FRAMES
	for i = 1, 20 do
		local name, value = debug.getupvalue(ns.HoldUnitParts, i)
		if not name then break end
		if name == "FRAMES" then FRAMES = value end
	end
	local focus = false
	_G.GetMouseFoci = function() return { focus or nil } end
	_G.GetMouseFocus = function() return focus or nil end
	local passes, steps = 0, 0
	local whole, fading = ns.UpdateFrames, ns.UpdateFadingFrames
	ns.UpdateFrames = function(...) passes = passes + 1 return whole(...) end
	local setHovered = ns.SetUnitPartsHovered
	ns.UpdateFadingFrames = function(...)
		steps = steps + 1
		if mode == "broken" then ns.SetUnitPartsHovered = function() return true end end
		fading(...)
		ns.SetUnitPartsHovered = setHovered
	end
	local entry
	local region
	local cell
	local function Run(seconds, what)
		for i = 1, math.floor(seconds * FPS + 0.5) do
			bench:Step(1 / FPS)
			local alpha = region and region:GetAlpha() or -1
			Say(("AT %s|%s|%d %.4f %.4f %.4f"):format(cell, what, i, FRAMES.show.PlayerFrame or 0, alpha, entry.alpha))
		end
	end
	local function Mouse(on, still)
		focus = on and _G.PlayerFrame or false
		if not still then bench.state.cursor = on and { 300, 300 } or { 900, 500 } end
	end
	for _ = 1, 5 * FPS do bench:Step(1 / FPS) end
	for _, each in ipairs(ns.managed) do if each.frame == _G.PlayerFrame then entry = each end end
	if not (entry and FRAMES) then print("ERROR no player frame entry or FRAMES") os.exit(0) end
	local P = bench.state.player
	for _, where in ipairs({ "cine", "cinefight", "off", "offfight" }) do
		for _, parts in ipairs({ "all", "unticked" }) do
			cell = where .. "/" .. parts
			db.fadeUI = where:find("^cine") ~= nil
			local fight = where:find("fight") ~= nil
			if fight ~= (P.combat and true or false) then
				P.combat = fight
				bench:Fire(fight and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
			end
			db.hoverGroups = { { name = "A", members = { "player" }, triggers = {},
				parts = parts == "unticked" and { player = { Portrait = false } } or nil } }
			db.unitPartPlayerPortrait = false
			Mouse(false)
			if ns.BumpSettings then ns.BumpSettings() end
			ns.ApplyUnitFrameParts()
			region = nil
			for hidden in pairs(ns.unitPartsHidden) do
				if FRAMES.owner[hidden] == "PlayerFrame" then region = region or hidden end
			end
			for _ = 1, 8 * FPS do bench:Step(1 / FPS) end
			Say(("STATE %s cine=%s alpha=%.2f"):format(cell, tostring(ns.lastCinematic), entry.alpha))
			passes, steps = 0, 0
			Mouse(true) Run(3, "on")
			Mouse(false) Run(6, "off")
			Mouse(true) Run(3, "on again")
			Mouse(false) Run(2.5, "leaving")
			Mouse(true) Run(2, "back mid-fade")
			Mouse(false, true) Run(7, "gone from a still mouse")
			Say(("PASSES %s %d %d %s"):format(cell, passes, steps, region and "region" or "none"))
		end
	end
	for e, n in pairs(bench.count.errors) do Say("ERROR " .. n .. "x " .. tostring(e)) end
	for r in pairs(bench.count.stops) do Say("ERROR stop " .. tostring(r)) end
	print(table.concat(lines, "\n"))
	os.exit(0)
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local lua = os.getenv("CINE_LUA")
Check("run through Tools/offline/run.py (CINE_LUA set)", lua ~= nil)
local function Open(which)
	return lua and io.popen(lua .. " Tools/offline/unitpartsfade.lua " .. which)
end
local function Read(which, pipe)
	local out = { at = {}, order = {}, passes = {}, cells = {}, errors = {} }
	for line in (pipe and pipe:lines() or function() end) do
		local cell, what, i, a, b, c = line:match("^AT ([^|]+)|([^|]+)|(%d+) (%S+) (%S+) (%S+)")
		if cell then
			local key = cell .. "|" .. what
			if not out.at[key] then
				out.at[key] = {}
				out.order[#out.order + 1] = key
			end
			out.at[key][tonumber(i)] = { tonumber(a), tonumber(b), tonumber(c) }
		elseif line:find("^PASSES ") then
			local name, passes, steps, region = line:match("^PASSES (%S+) (%d+) (%d+) (%S+)")
			out.cells[#out.cells + 1] = name
			out.passes[name] = { tonumber(passes), tonumber(steps), region }
		elseif line:find("^STATE ") then
			print("  " .. which .. ": " .. line)
		elseif line:find("^ERROR ") then
			out.errors[#out.errors + 1] = line
		end
	end
	if pipe then pipe:close() end
	return out
end
local oldPipe, newPipe, brokenPipe = Open("old"), Open("new"), Open("broken") -- (all started before one is read)
local old, new, broken = Read("old", oldPipe), Read("new", newPipe), Read("broken", brokenPipe)
Check("no errors either way", #old.errors == 0 and #new.errors == 0,
	table.concat(old.errors, "; ") .. " | " .. table.concat(new.errors, "; "))
Check("both ran every cell", #old.cells == 8 and #new.cells == 8, #old.cells .. ", " .. #new.cells)
local NAMES = { "how far up", "the part's alpha", "the frame's alpha" }
-- (A cell's moves as one line of frames: a step at the end of one move can
-- land in the next.) The worst level outside the old way's, where, how many
-- moves ended elsewhere, how many frames.
local function Compare(cell, is)
	local worst, where, ends = 0, "", 0
	local was, now, at = {}, {}, {}
	for _, key in ipairs(old.order) do
		if key:sub(1, #cell + 1) == cell .. "|" then
			local mine = is.at[key] or {}
			for i, levels in ipairs(old.at[key]) do
				local n = #was + 1
				was[n], now[n], at[n] = levels, mine[i] or false, key:sub(#cell + 2) .. (" %.2f s"):format(i / FPS)
			end
			local last, mineLast = was[#was], now[#was] or {}
			for k = 1, 3 do if last[k] ~= mineLast[k] then ends = ends + 1 end end
		end
	end
	for i = 1, #was do
		for k = 1, 3 do
			-- (How far outside what the old way was at, LAG frames either side.)
			local low, high = math.huge, -math.huge
			for j = math.max(1, i - LAG), math.min(#was, i + LAG) do
				low, high = math.min(low, was[j][k]), math.max(high, was[j][k])
			end
			local by = now[i] and math.max(0, low - now[i][k], now[i][k] - high) or 9
			if by > worst then
				worst, where = by, ("%s, %s: %.3f -> %.3f"):format(at[i], NAMES[k], was[i][k], now[i] and now[i][k] or -1)
			end
		end
	end
	return worst, where, ends, #was
end
for _, cell in ipairs(old.cells) do
	local worst, where, ends, frames = Compare(cell, new)
	local low, high = 1, 0
	for key, levels in pairs(old.at) do
		if key:sub(1, #cell + 1) == cell .. "|" then
			for _, l in pairs(levels) do low, high = math.min(low, l[1]), math.max(high, l[1]) end
		end
	end
	Check(cell .. ": the part went all the way up and down", low == 0 and high == 1, ("%.2f to %.2f"):format(low, high))
	Check(cell .. ": every level as the old way's", frames > 600 and worst < 0.001,
		("%d frames, worst %.3f %s"):format(frames, worst, where))
	Check(cell .. ": every move ends as the old way's", ends == 0, ends)
	local badWorst, _, badEnds = Compare(cell, broken)
	Check(cell .. ": the broken run is caught", badWorst > 0.001 or badEnds > 0, ("worst %.3f"):format(badWorst))
end
for _, cell in ipairs(old.cells) do
	local was, is = old.passes[cell], new.passes[cell] or { 0, 0 }
	print(("  %s: whole passes %d -> %d, steps %d -> %d, %s"):format(cell, was[1], is[1], was[2], is[2], was[3]))
	Check(cell .. ": fewer whole passes", is[1] < was[1] * 0.6, ("%d -> %d"):format(was[1], is[1]))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
