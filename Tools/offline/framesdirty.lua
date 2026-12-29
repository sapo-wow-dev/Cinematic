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
-- "timed <scenario name>" (2026-12-29, fewer whole passes, Tools/frame-pass-plan.md): the same minutes with
-- ns.perfOld.secretFade and .calmLook against without. Fewer passes run, so compared by time: after every
-- frame each managed frame's target, alpha, own alpha, secret curve and hidden floor. Targets the same frame, or
-- LATE frames apart at most; a fade within LAG frames; the same once settled. "shadow": after each look that says
-- nothing changed the whole pass is run there and then, and must move no target. "lookno": a look that always
-- says so, which must fail. Its walk also fires health, power and cooldown events, some with a change.
-- Says PASS or FAIL per check.
local SCENARIOS = {
	"Tools/sim/scenarios/calibrate-quest-forever.lua",
	"Tools/sim/scenarios/city-walk-forever.lua",
}
local PERTURB_STEPS = 900 -- (30 s at 30 fps)

local childScenario, childMode = arg and arg[1], arg and arg[2]
local TIMED = { ["timed-old"] = true, ["timed-new"] = true, ["timed-shadow"] = true, ["timed-lookno"] = true }
-- (Frames at 30 a second. LATE: the tick's own idle wait, 0.1 s: a pass saved shifts which frame the next tick
-- runs on, earlier as often as later. A fade may be that far on, its steps falling between the other's.)
local LAG, LATE = 4, 3

-- The child: one scenario, one code, its signatures printed.
if childMode == "old" or childMode == "new" or TIMED[childMode] then
	local timed = TIMED[childMode] or false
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
	if childMode == "timed-old" then ns.perfOld = { secretFade = true, calmLook = true } end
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
	local passes, steps, looks, skipped, wrong = 0, 0, 0, 0, 0
	ns.UpdateFrames = function(...)
		passes = passes + 1
		local r = whole(...)
		if not timed then Sig("pass") end
		return r
	end
	ns.UpdateFadingFrames = function(...)
		steps = steps + 1
		local r = fading(...)
		if not timed then Sig("step") end
		return r
	end
	if timed then
		local look = ns.CalmLook
		local said, saidPasses -- (a look that said nothing this frame, and the passes run by then)
		if look then
			ns.CalmLook = function(...)
				looks = looks + 1
				local why = look(...)
				why = childMode ~= "timed-lookno" and why
				if why == false then said, saidPasses = true, passes end
				return why
			end
		end
		-- (Skipped: no pass came after it. The one just before a pass is that pass's own.)
		local function Shadow(tick)
			if not said then return end
			said = nil
			if passes ~= saidPasses then return end
			skipped = skipped + 1
			if childMode ~= "timed-shadow" then return end
			local was = {}
			for _, entry in ipairs(ns.managed) do was[entry] = entry.dirtyTarget end
			whole(true, 0)
			for _, entry in ipairs(ns.managed) do
				if was[entry] ~= nil and was[entry] ~= entry.dirtyTarget then
					wrong = wrong + 1
					if wrong <= 5 then
						print(("WRONG at %d %s: %s -> %s"):format(tick, tostring(entry.name or entry.group),
							tostring(was[entry]), tostring(entry.dirtyTarget)))
					end
				end
			end
		end
		-- (After every frame: what changed since the last, a line a change.)
		local tick, seen = 0, {}
		local step = bench.Step
		bench.Step = function(self, ...)
			step(self, ...)
			tick = tick + 1
			Shadow(tick)
			for _, entry in ipairs(ns.managed) do
				local own = entry.frame and entry.frame.GetAlpha and entry.frame:GetAlpha()
				local state = ("%s %s %s %s %s"):format(tostring(entry.dirtyTarget),
					type(entry.alpha) == "number" and ("%.3f"):format(entry.alpha) or tostring(entry.alpha),
					type(own) == "number" and ("%.3f"):format(own) or tostring(own), tostring(entry.curveDrawn or false),
					entry.hiddenFloor and ("%.2f"):format(entry.hiddenFloor) or "-")
				if seen[entry] ~= state then
					seen[entry] = state
					print(("AT %d|%s|%s"):format(tick, tostring(entry.name or entry.group) .. "#" .. tostring(entry.row), state))
				end
			end
		end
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
		elseif timed and roll >= 15 and roll <= 30 then
			-- (Health, power and cooldown events, a third with something changed.)
			local kind, change = roll % 3, Rand(3) == 1
			if kind == 0 then
				if change then P.power, P.powermax = Rand(2) * 50, 100 end
				bench:Fire("UNIT_POWER_UPDATE", "player", "MANA")
			elseif kind == 1 then
				if change then P.hp, P.hpmax = Rand(2) * 50, 100 end
				bench:Fire("UNIT_HEALTH", "player")
			else
				bench:Fire("SPELL_UPDATE_COOLDOWN")
			end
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
	if timed then
		print(("PASSES whole=%d steps=%d looks=%d skipped=%d wrong=%d errors=%d"):format(passes, steps, looks, skipped, wrong, errors))
	end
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

-- Timed: the four children side by side, compared frame by frame.
if childScenario == "timed" then
	local name = childMode or "calibrate-quest-forever"
	local path = "Tools/sim/scenarios/" .. name .. ".lua"
	local pipes, runs = {}, {}
	-- (At most three at once, the user's rule: the broken one after the rest.)
	local function Start(mode) pipes[mode] = io.popen(lua .. " Tools/offline/framesdirty.lua " .. path .. " " .. mode) end
	local function Finish(mode)
		local run = { at = {}, order = {}, last = 0, notes = {} }
		for line in pipes[mode]:lines() do
			local tick, who, state = line:match("^AT (%d+)|(.-)|(.*)$")
			if tick then
				local list = run.at[who]
				if not list then
					list = {}
					run.at[who] = list
					run.order[#run.order + 1] = who
				end
				tick = tonumber(tick)
				local target, alpha, own, curve, floor = state:match("^(%S+) (%S+) (%S+) (%S+) (%S+)$")
				list[#list + 1] = { tick = tick, target = target, alpha = tonumber(alpha), own = tonumber(own) or own,
					rest = curve .. " " .. floor }
				run.last = math.max(run.last, tick)
			elseif line:find("^PASSES ") then
				run.passes = line
				for key, value in line:gmatch("(%w+)=(%d+)") do run[key] = tonumber(value) end
			elseif line:find("^WRONG ") or line:find("^ERROR ") then
				run.notes[#run.notes + 1] = line
			end
		end
		pipes[mode]:close()
		runs[mode] = run
	end
	for _, mode in ipairs({ "timed-old", "timed-new", "timed-shadow" }) do Start(mode) end
	for _, mode in ipairs({ "timed-old", "timed-new", "timed-shadow" }) do Finish(mode) end
	Start("timed-lookno")
	Finish("timed-lookno")
	-- (A list's state at a tick: walked forward, i kept by the caller.)
	local function Compare(a, b)
		local late, apart, unsettled, first = 0, 0, 0, nil
		for _, who in ipairs(a.order) do
			local x, y = a.at[who], b.at[who] or {}
			-- (Every tick's state, both ways.)
			local function Spread(list)
				local out, i = {}, 0
				for tick = 1, math.max(a.last, b.last) do
					while list[i + 1] and list[i + 1].tick <= tick do i = i + 1 end
					out[tick] = list[i]
				end
				return out
			end
			local p, q = Spread(x), Spread(y)
			local function Note(kind, tick)
				if not first then
					local m, n = p[tick] or {}, q[tick] or {}
					first = ("%s at %d %s: %s %s %s / %s %s %s"):format(kind, tick, who, tostring(m.target), tostring(m.alpha),
						tostring(m.own), tostring(n.target), tostring(n.alpha), tostring(n.own))
				end
			end
			local differ, wrongFor = 0, 0
			for tick = 1, #p do
				local m, n = p[tick], q[tick]
				if m and n then
					if m.target ~= n.target then
						differ = differ + 1
						if differ == LATE + 1 then late = late + 1 Note("target", tick) end
					else
						differ = 0
					end
					-- (The alpha within what the other went through in LAG frames either way.)
					local low, high = math.huge, -math.huge
					for d = -LAG, LAG do
						local o = q[tick + d]
						if o then low, high = math.min(low, o.alpha or 0), math.max(high, o.alpha or 0) end
					end
					if (m.alpha or 0) < low - 0.05 or (m.alpha or 0) > high + 0.05 then apart = apart + 1 Note("alpha", tick) end
					-- (Neither moving for LAG frames, and not the same.)
					local still = tick - m.tick > LAG and tick - n.tick > LAG
					if still and (m.alpha ~= n.alpha or m.own ~= n.own or m.rest ~= n.rest) then
						wrongFor = wrongFor + 1
					else
						wrongFor = 0
					end
					if wrongFor == 1 then unsettled = unsettled + 1 Note("settled", tick) end
				end
			end
		end
		return late, apart, unsettled, first
	end
	local old, new = runs["timed-old"], runs["timed-new"]
	for _, mode in ipairs({ "timed-old", "timed-new", "timed-shadow", "timed-lookno" }) do
		print("  " .. mode .. ": " .. tostring(runs[mode].passes))
	end
	Check(name .. ": all ran, no errors", old.passes and new.passes and runs["timed-shadow"].passes and runs["timed-lookno"].passes
		and old.errors + new.errors + runs["timed-shadow"].errors == 0, table.concat(old.notes, "; ") .. table.concat(new.notes, "; "))
	local late, apart, unsettled, first = Compare(old, new)
	Check(name .. ": every frame's target the same, " .. LATE .. " frame late at most", late == 0, late .. " late; " .. tostring(first))
	Check(name .. ": fades within " .. LAG .. " frames", apart == 0, apart .. " apart; " .. tostring(first))
	Check(name .. ": the same once settled", unsettled == 0, unsettled .. "; " .. tostring(first))
	Check(name .. ": the whole pass after each look that said nothing moved no target", runs["timed-shadow"].wrong == 0,
		table.concat(runs["timed-shadow"].notes, "; "))
	if new.looks > 0 then
		Check(name .. ": fewer whole passes", new.whole < old.whole, old.whole .. " -> " .. new.whole)
		-- (Where the look saved enough passes to tell; calmlookmatrix.lua's "never" fails too.)
		if new.skipped >= 30 then
			local bl, _, bu = Compare(old, runs["timed-lookno"])
			Check(name .. ": a look that always says nothing fails this", bl + bu > 0, bl .. " late, " .. bu .. " unsettled")
		end
	else
		print("NOTE " .. name .. ": no look ran (the code from before it)")
	end
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	os.exit(fails == 0 and 0 or 1)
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
