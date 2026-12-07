-- /cine debug pace: the lighter update loops (PR 5, merged 2026-11-21): the
-- update tick waits longer while nothing happens, the frames' pass slows
-- once a fight's fade in is done, and the mouse-over check asks only about
-- the frame the mouse is on.
--
-- A kit test (Dev/TestKit.lua), CineMode turned on and off by the steps,
-- each waiting as long as it takes:
--   1 still    normal UI, hands off the mouse and keys, 6 s: ticks a second
--   2 cine     the test turns CineMode on: how soon the UI starts fading
--   3 cstill   CineMode, hands off, 6 s: ticks a second
--   4 hover    mouse onto your faded player frame: how soon it comes up
--   5 off      the test turns CineMode off: how soon the UI starts coming back
--   6 fight    the test turns CineMode on; attack any enemy: how soon your
--              frames start coming up, then 5 s in the fight: the frames'
--              pass a second and whether the nameplate pass rests
--   restevent  CineMode, hands off ~24 s: the tick's second half runs a second,
--              event-based vs the old clock; a setting bump and ns.RestAt wake it
--   7 after    the fight over: 8 s, the UI back as after any fight
-- Logged: each step's ticks, frames passes and nameplate passes a second,
-- the addon's ms a frame (the profiler), the pace's answer (quiet, wait)
-- sampled, and your player frame's opacity as it changes. A PASS/FAIL per
-- check. CineMode and mouse-over (Show on mouse-over, the kit's undo) put
-- back as they were. Into CinematicDB.paceLog. Dev copy only
-- (CinematicDev.toc).
local _, ns = ...

local STILL = 6 -- seconds hands off, measured
local SETTLE = 4 -- seconds first, for a change's fades to end (fades 1.5 s, music and zone tint 3 s, +0.5)
local FIGHT_SAMPLE = 5 -- seconds measured in the fight, once its fade in is done
local FIGHT_SETTLE = 3 -- seconds into the fight before measuring
local AFTER = 8 -- seconds after the fight
local QUICK = 0.25 -- seconds: the most a change may take to start fading
local MOVED = 0.05 -- opacity: a change this big counts as the fade starting

local run -- { r, count, orig, span, step, stepAt, alphaAt, ticker, events, ... }: while the test runs

local function Say(text)
	if run and run.r then run.r:Log(text) end
end

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end
-- Your player frame's opacity (nil if it can't be read).
local function Alpha()
	local frame = _G.PlayerFrame
	if not frame or not frame.GetAlpha then return nil end
	local ok, alpha = pcall(frame.GetAlpha, frame)
	if not ok or Secret(alpha) or type(alpha) ~= "number" then return nil end
	return alpha
end
local function OverPlayer()
	local frame = _G.PlayerFrame
	if not frame or not frame.IsMouseOver then return false end
	local ok, over = pcall(frame.IsMouseOver, frame)
	return ok and not Secret(over) and over and true or false
end

local function CineOn()
	return ns.IsCineModeOn and ns.IsCineModeOn() and true or false
end
local function SetCine(on)
	if CineOn() ~= on and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		Say("  CineMode turned " .. (on and "ON" or "OFF") .. " by the test")
	end
end

-- Counters: the update tick (its letterbox step runs every tick), the
-- frames' pass and the nameplate pass, wrapped for the run.
local WRAPPED = { tick = "UpdateLetterbox", frames = "UpdateFrames", plates = "UpdatePlates" }
local function Wrap()
	run.count, run.orig = { tick = 0, frames = 0, plates = 0 }, {}
	for key, name in pairs(WRAPPED) do
		local orig = ns[name]
		if type(orig) == "function" then
			run.orig[name] = orig
			ns[name] = function(...)
				if run then run.count[key] = run.count[key] + 1 end
				return orig(...)
			end
		end
	end
end
local function Unwrap()
	for name, orig in pairs(run.orig or {}) do ns[name] = orig end
end

-- A measured stretch: counts from now, the profiler on, pace sampled.
local function Begin()
	for key in pairs(run.count) do run.count[key] = 0 end
	run.span = { at = GetTime(), samples = 0, quiet = 0, waitSum = 0, platesQuiet = 0, why = {} }
	if ns.StartProfile then run.profiling = ns.StartProfile(600, true) end
end
local function Sample()
	local span = run.span
	if not span then return end
	span.samples = span.samples + 1
	local p = ns.Pace and ns.Pace()
	if p and p.quiet then
		span.quiet = span.quiet + 1
		span.waitSum = span.waitSum + p.wait
	elseif p then
		-- (Why not quiet, as ns.Pace asks; "busy" = none of these: a change's
		-- fades still under way, Core.lua's idleTick.busyUntil.)
		local why = {}
		local function Add(on, name) if on then why[#why + 1] = name end end
		Add(p.fight, "fight")
		Add(not ns.framesSettled, "frames not settled")
		Add(ns.framesFadeOnly, "frames fading")
		Add(CineOn() and ns.framesWake, "woken by " .. tostring(ns.framesWake))
		Add(ns.previewRows or ns.layoutFadeUntil or ns.fadeDemo or ns.effectsDemo or ns.plateDemo, "preview or demo")
		Add(ns.playerMoving or ns.stopWhileGliding, "moving")
		Add(ns.OnTaxi and ns.OnTaxi(), "flight")
		Add(IsModifierKeyDown(), "modifier key")
		Add(ns.IsChatActive and ns.IsChatActive(), "chat typing")
		Add(ns.Flag(GameTooltip:IsShown()), "tooltip")
		Add(ns.ChatCamImmersive and ns.ChatCamImmersive(), "chat camera")
		local x, y = ns.CursorPosition()
		Add(span.x and (x ~= span.x or y ~= span.y), "mouse moved")
		span.x, span.y = x, y
		local key = #why > 0 and table.concat(why, " + ") or "busy (a change's fades)"
		span.why[key] = (span.why[key] or 0) + 1
	end
	if ns.plates and ns.plates.quiet then span.platesQuiet = span.platesQuiet + 1 end
end
-- (Its "done" line in chat would bring chat up through CineMode for 15 s,
-- and the next step would measure that, not standing still.)
local function StopProfile()
	if not (run.profiling and ns.StopProfile) then return end
	local print, peek = ns.Print, ns.PeekChat
	ns.Print, ns.PeekChat = function() end, nil
	pcall(ns.StopProfile)
	ns.Print, ns.PeekChat = print, peek
	run.profiling = false
end
-- Ends it: per second, the addon's ms a frame, how often quiet.
local function End(label)
	local span = run.span
	run.span = nil
	local seconds = math.max(GetTime() - span.at, 0.001)
	local ms
	if run.profiling and ns.StopProfile then
		StopProfile()
		ms = ns.lastProfile and ns.lastProfile.total
	end
	local whys = {}
	for why, n in pairs(span.why) do whys[#whys + 1] = { why, n } end
	table.sort(whys, function(a, b) return a[2] > b[2] end)
	for i, item in ipairs(whys) do
		whys[i] = ("%s %d%%"):format(item[1], math.floor(item[2] * 100 / math.max(span.samples, 1)))
	end
	Say("  not quiet because: " .. (#whys > 0 and table.concat(whys, ", ") or "(always quiet)"))
	local m = {
		ticks = run.count.tick / seconds, frames = run.count.frames / seconds, plates = run.count.plates / seconds,
		quiet = span.samples > 0 and span.quiet / span.samples or 0,
		wait = span.quiet > 0 and span.waitSum / span.quiet or 0,
		platesQuiet = span.samples > 0 and span.platesQuiet / span.samples or 0, ms = ms,
	}
	Say(("  %s: %.1f s, ticks %.1f/s, frames pass %.1f/s, nameplate pass %.1f/s, quiet %d%% (wait %.2f s),"
		.. " plates resting %d%%, addon %s ms a frame, fps %.0f"):format(label, seconds, m.ticks, m.frames, m.plates,
		m.quiet * 100, m.wait, m.platesQuiet * 100, ms and ("%.3f"):format(ms) or "?", GetFramerate()))
	return m
end

local function Go(step)
	run.step, run.stepAt = step, GetTime()
	run.alphaAt = Alpha()
	Say(("step %s: CineMode %s, fight %s, player frame opacity %s"):format(step, tostring(CineOn()),
		tostring(InCombatLockdown()), tostring(run.alphaAt)))
end

-- Seconds since the step began for the player frame's opacity to move
-- MOVED from where it was (up: true, down: false); nil while it hasn't.
local function Moved(up)
	local now, from = Alpha(), run.alphaAt
	if not now or not from then return nil end
	if (up and now >= from + MOVED) or (not up and now <= from - MOVED) then
		return GetTime() - run.stepAt
	end
end

-- Each 0.05 s while the test runs: the pace sampled, the opacity logged
-- as it changes, the fight's first rise noted.
local function Tick()
	Sample()
	local alpha = Alpha()
	if alpha ~= run.alphaLogged then
		run.alphaLogged = alpha
		Say(("  player frame opacity %s"):format(tostring(alpha)))
	end
	if run.step == "fight" and run.fightAt and not run.fightUp then
		local from = run.fightAlpha
		if alpha and from and alpha >= from + MOVED then
			run.fightUp = GetTime() - run.fightAt
			Say(("  your frame started coming up %.2f s into the fight"):format(run.fightUp))
		end
	end
end

local function Start(r)
	run = { r = r }
	Wrap()
	run.events = CreateFrame("Frame")
	run.events:RegisterEvent("PLAYER_REGEN_DISABLED")
	run.events:RegisterEvent("PLAYER_REGEN_ENABLED")
	run.events:SetScript("OnEvent", function(_, event)
		Say(event == "PLAYER_REGEN_DISABLED" and "  fight started (PLAYER_REGEN_DISABLED)"
			or "  fight ended (PLAYER_REGEN_ENABLED)")
	end)
	run.ticker = C_Timer.NewTicker(0.05, function()
		if not run then return end
		local ok, err = pcall(Tick)
		if not ok then Say("tick error: " .. tostring(err)) end
	end)
end

local function Stop()
	if not run then return end
	if run.restUndo then run.restUndo() end -- (the restevent step's wrap, if it stopped midway)
	if run.ticker then run.ticker:Cancel() end
	run.events:UnregisterAllEvents()
	run.events:SetScript("OnEvent", nil)
	StopProfile()
	Unwrap()
	run = nil
end

-- Hands off for SETTLE + STILL s, the last STILL measured.
local function Still(r, label)
	r:Prompt(("Hands off: stand still and don't touch the mouse or keys for %d seconds."):format(SETTLE + STILL), nil,
		SETTLE + STILL, nil, true)
	r:Sleep(SETTLE)
	Begin()
	r:Sleep(STILL)
	return End(label)
end

-- A step: the run started if it's the first, the box, then its own work.
local function Step(fn)
	return function(r)
		if not ns.Pace then return r:Skip("this copy has no idle pace (ns.Pace): update first") end
		if not run then Start(r) end
		run.r = r
		return fn(r)
	end
end

ns.TestKit.Define({
	name = "pace",
	key = "pace",
	title = "Pace test",
	about = "the lighter update loops: idle tick, CineMode fades, hover, fights",
	needs = "An enemy to fight (a training dummy), out of a fight to start",
	cineMode = true, -- (the steps turn it on and off themselves)
	gamepad = false,
	settings = { "mouseover" },
	files = { "Core.lua", "Frames.lua", "Effects.lua", "Profiler.lua" },
	setup = function(r)
		r:Keep("cineWas", CineOn())
		r:Set("mouseover", true) -- (step 4: the mouse brings frames up)
		ns.debugNoCopyWindow = true
		r:Log(("fps %.0f"):format(GetFramerate()))
	end,
	finish = function() Stop() end,
	putBack = function(extra)
		local was = extra.cineWas
		if was == nil or was == "<nil>" then return "nothing of its own" end
		if CineOn() ~= was and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
		return "CineMode " .. (was and "on" or "off") .. " as it was"
	end,
	steps = {
		{ key = "still", title = "normal UI, hands off", run = Step(function(r)
			if InCombatLockdown() then return r:Skip("in a fight: not a still normal UI") end
			SetCine(false)
			Go("still")
			local m = Still(r, "normal UI, hands off")
			-- (Out of CineMode with nothing kept up outside it: a second apart, was 33 a second.)
			r:Verdict(m.ticks > 0 and m.ticks <= 12, ("normal UI, hands off: the update tick ran %.1f times a second"
				.. " (was about 33), quiet %d%% of the time"):format(m.ticks, m.quiet * 100))
		end) },
		{ key = "cine", title = "CineMode on: how soon the UI fades", run = Step(function(r)
			Go("cine")
			SetCine(true)
			local took = r:WaitFor("CineMode on: the test turned it on. Hands off for a moment.", { handsOff = true, seconds = 5,
				check = function() return Moved(false) or (GetTime() - run.stepAt > 5 and "none") end })
			took = type(took) == "number" and took or nil
			r:Verdict(took ~= nil and took <= QUICK, took and ("CineMode on: your frame started fading %.2f s after"
				):format(took) or "CineMode on: your frame didn't fade within 5 s (its row may keep it up)")
		end) },
		{ key = "cstill", title = "CineMode, hands off", run = Step(function(r)
			SetCine(true)
			Go("cstill")
			local m = Still(r, "CineMode, hands off")
			r:Verdict(m.ticks > 0 and m.ticks <= 15, ("CineMode, hands off: the update tick ran %.1f times a second"
				.. " (about 10 when nothing moves), quiet %d%%"):format(m.ticks, m.quiet * 100))
		end) },
		{ key = "hover", title = "the mouse on your faded player frame", run = Step(function(r)
			SetCine(true)
			Go("hover")
			r:WaitFor("Move the mouse onto your own portrait and name (top left), where your player frame was, and hold it there.",
				{ check = OverPlayer })
			local overAt, from = GetTime(), Alpha()
			Say("  the mouse is on your player frame")
			local took = r:WaitFor(nil, { check = function()
				local now = Alpha()
				if now and from and now >= from + MOVED then return GetTime() - overAt end
				return GetTime() - overAt > 3 and "none"
			end })
			took = type(took) == "number" and took or nil
			r:Verdict(took and took <= QUICK or (from ~= nil and from >= 0.95),
				took and ("mouse on your faded player frame: it started coming up %.2f s after"):format(took)
				or ("mouse on your player frame: its opacity stayed %s (already up: it wasn't faded)"):format(tostring(from)))
		end) },
		{ key = "off", title = "CineMode off: how soon the UI comes back", run = Step(function(r)
			SetCine(true)
			Go("off")
			SetCine(false)
			local took = r:WaitFor("CineMode off: the test turned it off. You can move the mouse away.", { handsOff = true,
				seconds = 5, check = function() return Moved(true) or (GetTime() - run.stepAt > 5 and "none") end })
			took = type(took) == "number" and took or nil
			r:Verdict(took ~= nil and took <= QUICK, took and ("CineMode off: your frame started coming back %.2f s"
				.. " after"):format(took) or "CineMode off: your frame didn't come back within 5 s")
		end) },
		{ key = "fight", title = "a fight", run = Step(function(r)
			Go("fight")
			SetCine(true)
			if not InCombatLockdown() then
				r:WaitFor("Attack any enemy (a training dummy is fine) and keep fighting till the box says it's done.",
					{ events = { "PLAYER_REGEN_DISABLED" } })
			end
			run.fightAt, run.fightAlpha, run.fightUp = GetTime(), run.alphaAt, nil
			for _, entry in ipairs(ns.managed or {}) do
				if entry.frame == _G.PlayerFrame then
					local row = entry.row or (ns.HoverRowFor and ns.HoverRowFor(entry))
					Say(("  your player frame: group %s, row %s, shown in fights %s"):format(tostring(entry.group),
						tostring(row), tostring(row and ns.IsCombatShowOn and ns.IsCombatShowOn(row))))
				end
			end
			local function InFight() return GetTime() - run.fightAt end
			r:WaitFor(("Measuring: keep fighting about %d seconds."):format(FIGHT_SETTLE + FIGHT_SAMPLE),
				{ seconds = FIGHT_SETTLE + FIGHT_SAMPLE, check = function()
					return InFight() >= FIGHT_SETTLE or not InCombatLockdown()
				end })
			local measured
			if InCombatLockdown() then
				Begin()
				r:WaitFor(nil, { check = function() return InFight() >= FIGHT_SETTLE + FIGHT_SAMPLE or not InCombatLockdown() end })
				if InFight() >= FIGHT_SETTLE + FIGHT_SAMPLE then
					measured = End("in the fight, its fade in done")
				else
					End("in the fight (cut short)")
				end
			end
			if run.fightUp then
				r:Verdict(run.fightUp <= QUICK, ("fight started: your frame started coming up %.2f s after"):format(run.fightUp))
			else
				r:Skip("fight started: your frame didn't come up (it may not be ticked to show in fights)")
			end
			if not measured then
				r:Skip("the fight ended before it could be measured: start a longer one next time")
			else
				r:Verdict(measured.frames > 0 and measured.frames <= 4, ("in the fight: the frames' pass ran %.1f times a"
					.. " second (about 2 once settled, was 8)"):format(measured.frames))
				r:Verdict(measured.platesQuiet >= 0.5 or measured.plates <= 4, ("in the fight: the nameplate pass resting"
					.. " %d%% of the time, %.1f passes a second"):format(measured.platesQuiet * 100, measured.plates))
			end
			if InCombatLockdown() then
				r:WaitFor("Done measuring. Finish the fight (kill it or walk away).", { events = { "PLAYER_REGEN_ENABLED" } })
			end
		end) },
		-- The tick's second half on changes (event audit, 2026-12-07): hands
		-- off in CineMode, its runs a second with the new code and with the
		-- old clock (ns.perfOld.restEvent) in the same spot, then a setting
		-- bumped and a part's own time (ns.RestAt) each bring a run, and a
		-- timed run isn't taken as a change. No action of yours.
		{ key = "restevent", title = "the tick's second half on changes", seconds = 2 * (SETTLE + STILL) + 4,
			run = Step(function(r)
			local idle = ns.idleTick
			if not (idle and idle.RestDue and ns.RestAt and ns.RestDirty) then
				return r:Skip("this copy has no event-based second half (ns.RestAt): update first")
			end
			if InCombatLockdown() then return r:Skip("in a fight: not standing still") end
			SetCine(true)
			Go("restevent")
			r:Prompt(("Hands off: stand still and don't touch the mouse or keys for about %d seconds.")
				:format(2 * (SETTLE + STILL) + 4), nil, 2 * (SETTLE + STILL) + 4, nil, true)
			local runs, changed, orig, wasOld = 0, 0, idle.RestDue, ns.perfOld
			local whys = {}
			idle.RestDue = function(now, ...)
				local due, a, b, c, d = orig(now, ...)
				if due then
					runs = runs + 1
					if idle.rest.changed then changed = changed + 1 end
					local why = idle.rest.dueWhy or "?"
					whys[why] = (whys[why] or 0) + 1
				end
				return due, a, b, c, d
			end
			-- (Put back by Stop, the test's finish, whatever happens: no pcall
			-- here, the kit's waits yield and Lua 5.1 can't yield across one.)
			run.restUndo = function()
				idle.RestDue = orig
				if ns.perfOld then ns.perfOld.restEvent = nil end
				if wasOld == nil then ns.perfOld = nil end
			end
			do
				local function Measure(label, old)
					ns.perfOld = ns.perfOld or {}
					ns.perfOld.restEvent = old or nil
					r:Sleep(SETTLE)
					runs, changed = 0, 0
					local at = GetTime()
					r:Sleep(STILL)
					local rate = runs / math.max(GetTime() - at, 0.001)
					r:Log(("  %s: the second half ran %.1f times a second, %d of them as a change"):format(label, rate, changed))
					return rate
				end
				local new = Measure("event-based (new)")
				local old = Measure("old clock (ns.perfOld.restEvent)", true)
				ns.perfOld.restEvent = nil
				r:Verdict(new <= old, ("standing still in CineMode: second half %.1f runs a second, the old clock %.1f")
					:format(new, old))
				-- A setting bumped: a run within 0.3 s, taken as a change.
				r:Sleep(1)
				runs, changed = 0, 0
				ns.BumpSettings()
				local bumpAt = GetTime()
				r:WaitFor(nil, { seconds = 1, handsOff = true, check = function()
					return changed > 0 or GetTime() - bumpAt > 1 end })
				r:Verdict(changed > 0 and GetTime() - bumpAt <= 0.3,
					("a setting bumped: the second half ran as a change %.2f s after"):format(GetTime() - bumpAt))
				-- A part's own time: one run at it, not taken as a change.
				r:Sleep(1)
				runs, changed = 0, 0
				local due = GetTime() + 0.5
				ns.RestAt(due, "kit: a part's time")
				r:WaitFor(nil, { seconds = 2, handsOff = true, check = function()
					return runs > 0 or GetTime() - due > 1.2 end })
				local late = GetTime() - due
				r:Verdict(runs > 0 and late >= -0.02 and late <= 0.25 and changed == 0,
					("ns.RestAt in 0.5 s: ran %.2f s after its time (asleep, the tick looks every 0.1 s in CineMode),"
					.. " %d as a change (0)"):format(late, changed))
				local list = {}
				for why, n in pairs(whys) do list[#list + 1] = ("%s %d"):format(tostring(why), n) end
				r:Log("  runs by the soonest time asked then: " .. (#list > 0 and table.concat(list, ", ") or "none"))
			end
			run.restUndo()
			run.restUndo = nil
		end) },
		{ key = "after", title = "after the fight", seconds = AFTER, run = Step(function(r)
			Go("after")
			r:Prompt(("Fight over: stand still for %d seconds (hands off)."):format(AFTER), nil, AFTER, nil, true)
			r:Sleep(AFTER)
			r:Log(("%d s after the fight: your frame's opacity %s, CineMode %s"):format(AFTER, tostring(Alpha()),
				tostring(CineOn())))
		end) },
	},
})
