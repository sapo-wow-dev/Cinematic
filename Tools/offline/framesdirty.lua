-- The frames pass's dirty set, old code against new (dev tool, offline, Lua
-- 5.1 via Tools/offline/run.py, the replay bench):
--   python -I Tools/offline/run.py Tools/offline/framesdirty.lua < /dev/null
-- Since 2026-12-03 (/perf, the user: "Build 2 and 3") a frames pass works a
-- frame's target out only where something it goes by moved since the last
-- pass (Frames.lua, tickTables.DirtyWalk); ns.perfOld.frames walks every
-- frame each pass, as before. Each recorded minute (a fight with quests, a
-- city walk) with your saved settings, then a stretch of its own made the
-- same way in both (a seeded walk: the mouse onto random frames and off, the
-- cursor moved, a faded frame's alpha set behind our back, fights started and
-- ended), runs twice, each in a process of its own: the old code, then the
-- new. After every whole pass and every step in between, every managed
-- frame's alpha (ours and the frame's own) is printed; the two must be the
-- same at every one. And the new code left frames standing (else it saved
-- nothing): its counts printed.
-- Child run: framesdirty.lua <scenario> old|new (prints SIG and COUNT lines).
-- Says PASS or FAIL per check.
local SCENARIOS = {
	"Tools/sim/scenarios/calibrate-quest-forever.lua",
	"Tools/sim/scenarios/city-walk-forever.lua",
}
local PERTURB_STEPS = 900 -- (30 s at 30 fps)

local childScenario, childMode = arg and arg[1], arg and arg[2]

-- The child: one scenario, one code, its signatures printed.
if childMode == "old" or childMode == "new" then
	local Bench = dofile("Tools/sim/bench.lua")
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
	local scenario = dofile(childScenario)
	local bench = Bench.New({ client = "forever", fps = 30, saved = SavedFile(),
		frameMap = Bench.FrameMap(scenario, "forever"), plateMap = scenario.plateMap })
	local ns = bench.ns
	if childMode == "old" then ns.perfOld = { frames = true } end
	-- (Every managed frame's alpha, ours and its own, in the list's order.)
	local n = 0
	local parts = {}
	local function Sig(kind)
		n = n + 1
		for i = #parts, 1, -1 do parts[i] = nil end
		for _, entry in ipairs(ns.managed) do
			local own = entry.frame and entry.frame.GetAlpha and entry.frame:GetAlpha()
			parts[#parts + 1] = ("%s=%s/%s"):format(tostring(entry.name or entry.group),
				type(entry.alpha) == "number" and ("%.4f"):format(entry.alpha) or tostring(entry.alpha),
				type(own) == "number" and ("%.4f"):format(own) or tostring(own))
		end
		print(("SIG %d %s %s"):format(n, kind, table.concat(parts, " ")))
	end
	local whole, fading = ns.UpdateFrames, ns.UpdateFadingFrames
	ns.UpdateFrames = function(...)
		local r = whole(...)
		Sig("pass")
		return r
	end
	ns.UpdateFadingFrames = function(...)
		local r = fading(...)
		Sig("step")
		return r
	end
	-- (The mouse put on a frame of the walk's choosing, or let be.)
	local focusFrame
	local foci, focusOne = _G.GetMouseFoci, _G.GetMouseFocus
	_G.GetMouseFoci = function(...)
		if focusFrame ~= nil then return { focusFrame or nil } end
		return foci(...)
	end
	_G.GetMouseFocus = function(...)
		if focusFrame ~= nil then return focusFrame or nil end
		return focusOne(...)
	end
	bench:Play(scenario)
	-- (The walk: its own seeded numbers, the same in both runs.)
	local seed = 12345
	local function Rand(m)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed % m + 1
	end
	local dt = 1 / 30
	local P = bench.state.player
	for step = 1, PERTURB_STEPS do
		local list = ns.managed
		local roll = Rand(100)
		if roll <= 6 and #list > 0 then
			-- (Onto a frame, or the world.)
			local entry = list[Rand(#list)]
			focusFrame = Rand(3) == 1 and false or entry.frame
			bench.state.cursor = { Rand(2000), Rand(1000) }
		elseif roll <= 8 then
			focusFrame = nil -- (as the recording had it)
		elseif roll <= 12 and #list > 0 then
			-- (A faded frame's alpha set behind our back, as the game does.)
			local entry = list[Rand(#list)]
			if entry.frame and entry.frame.SetAlpha and entry.alpha == 0 then entry.frame:SetAlpha(1) end
		elseif roll == 13 and step % 3 == 0 then
			P.combat = not P.combat
			bench:Fire(P.combat and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
		elseif roll == 14 then
			bench:Fire("PLAYER_TARGET_CHANGED")
		end
		bench:Step(dt)
	end
	if P.combat then
		P.combat = false
		bench:Fire("PLAYER_REGEN_ENABLED")
		for _ = 1, 90 do bench:Step(dt) end
	end
	-- (A preview's frames up, then let go, the mouse nowhere: they stayed up, standing at the preview's own level, till
	-- something woke a whole pass. The Interface demos, q8af6 2026-12-26.)
	focusFrame = false
	for _ = 1, 90 do bench:Step(dt) end
	ns.previewRows, ns.previewUntil = {}, GetTime() + 3
	for _, entry in ipairs(ns.managed) do if entry.row then ns.previewRows[entry.row] = true end end
	ns.framesWake = "interface demo"
	for _ = 1, 60 do bench:Step(dt) end
	local shown, still = 0, 0
	for _, entry in ipairs(ns.managed) do if (entry.alpha or 0) > 0.99 then shown = shown + 1 end end
	ns.previewRows, ns.framesWake = nil, "interface demo"
	for _ = 1, 50 do bench:Step(dt) end
	for _, entry in ipairs(ns.managed) do if (entry.alpha or 0) > 0.99 then still = still + 1 end end
	print(("PREVIEW shown=%d still=%d"):format(shown, still))
	local errors = 0
	for _, count in pairs(bench.count.errors) do errors = errors + count end
	local d = ns.framesDirty or {}
	print(("COUNT full=%d partial=%d walked=%d left=%d errors=%d sigs=%d"):format(d.full or 0, d.partial or 0,
		d.walked or 0, d.left or 0, errors, n))
	for e, count in pairs(bench.count.errors) do print("ERROR " .. count .. "x " .. tostring(e)) end
	os.exit(0)
end

-- The driver: each scenario old then new, one process at a time.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local lua = os.getenv("CINE_LUA")
Check("run through Tools/offline/run.py (CINE_LUA set)", lua ~= nil)
local function Child(path, mode)
	local sigs, count, errors = {}, nil, {}
	local pipe = lua and io.popen(lua .. " Tools/offline/framesdirty.lua " .. path .. " " .. mode)
	for line in (pipe and pipe:lines() or function() end) do
		local i, sig = line:match("^SIG (%d+) (.*)$")
		if i then
			sigs[tonumber(i)] = sig
		elseif line:find("^PREVIEW ") then
			print("  " .. mode .. ": " .. line)
		elseif line:find("^COUNT ") then
			count = line
		elseif line:find("^ERROR ") then
			errors[#errors + 1] = line
		end
	end
	if pipe then pipe:close() end
	return sigs, count, errors
end
for _, path in ipairs(SCENARIOS) do
	local name = path:match("([^/]+)%.lua$")
	local old, oldCount, oldErrors = Child(path, "old")
	local new, newCount, newErrors = Child(path, "new")
	print(("  %s old: %s"):format(name, tostring(oldCount)))
	print(("  %s new: %s"):format(name, tostring(newCount)))
	Check(name .. ": both ran to the end", oldCount ~= nil and newCount ~= nil)
	Check(name .. ": no errors either way", #oldErrors == 0 and #newErrors == 0,
		table.concat(oldErrors, "; ") .. " | " .. table.concat(newErrors, "; "))
	local same, differ, first = 0, 0, nil
	local total = math.max(#old, #new)
	for i = 1, total do
		if old[i] == new[i] then
			same = same + 1
		else
			differ = differ + 1
			if not first then
				-- (The first frames that differ, for the report.)
				local o, w = {}, {}
				for part in (old[i] or ""):gmatch("%S+") do o[#o + 1] = part end
				for part in (new[i] or ""):gmatch("%S+") do w[#w + 1] = part end
				local diffs = {}
				for j = 1, math.max(#o, #w) do
					if o[j] ~= w[j] then diffs[#diffs + 1] = tostring(o[j]) .. " -> " .. tostring(w[j]) end
					if #diffs >= 4 then break end
				end
				first = ("#%d: %s"):format(i, table.concat(diffs, ", "))
			end
		end
	end
	Check(name .. ": the same alphas after every pass and step, old and new", total > 100 and differ == 0,
		("%d of %d the same; first differing %s"):format(same, total, tostring(first)))
	local partial, left = (newCount or ""):match("partial=(%d+)"), (newCount or ""):match("left=(%d+)")
	Check(name .. ": the new code left frames standing on passes not whole", tonumber(partial or 0) > 0
		and tonumber(left or 0) > 0, newCount)
	local oldPartial = (oldCount or ""):match("partial=(%d+)")
	Check(name .. ": the old code walked every frame every pass", tonumber(oldPartial or -1) == 0, oldCount)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
