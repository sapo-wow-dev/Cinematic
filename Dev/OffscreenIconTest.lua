-- /cine debug officon: whether the game's own offscreen icon on a plate
-- (UnitFrame.behindCameraIcon, atlas common-icon-offscreen; its IsShown is
-- readable, found by /cine debug offscreen on Forever, 2026-11-20) tells a
-- plate pinned to the screen's edge from one in view. That run saw it go on
-- for 1 plate of 3 behind you, but couldn't prove the plate kept its unit.
-- A kit test (Dev/TestKit.lua): out of a fight, CineMode off (the kit's),
-- Show Offscreen on for the run (yours put back at the end, or at the next
-- login after a /reload). Steps:
--   1 in front   3+ plates in front of you, stand still
--   2 behind     turn around once (it waits, no time limit)
--   3 back       turn back to face them again
--   4 judge      per unit seen in all three steps, its icon in each
--                (off/on/off is the match), and the verdict
-- Every 0.25 s, each plate's icon, unit and (where readable) name and GUID:
-- every change is logged as it happens, a plate taking a new unit too.
-- Steps 1-3: settled 1.5 s, then 2 s of readings, then a screenshot. Into
-- CinematicDB.offIconLog. Dev copy only.
local _, ns = ...

local SETTLE = 1.5 -- seconds still before a step's readings count
local SAMPLE = 2 -- seconds of readings per step
local TURNED = 2.4 -- radians away from your first facing for step 2 (about 140 degrees)
local BACK = 0.8 -- radians from your first facing for step 3 (about 45 degrees)

local watch -- this run's: { r, ticker, plates, phase, sampling, steps, facing }

local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Plain(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return nil, "error" end
	if Secret(value) then return nil, "secret" end
	return value
end

local function Plates()
	return C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
end
local function Facing()
	local facing = Plain(GetPlayerFacing)
	return facing
end
local function FacingText()
	local facing = Facing()
	return tostring(facing and ("%.2f"):format(facing))
end
local function Angle(a, b)
	local diff = math.abs(a - b) % (2 * math.pi)
	return diff > math.pi and 2 * math.pi - diff or diff
end

-- One plate now: its unit, who (name or GUID when readable, else the token),
-- and its icon: "on", "off", or why it can't be read.
local function ReadPlate(plate)
	local frame = plate.UnitFrame
	local unit = plate.namePlateUnitToken or (frame and frame.unit)
	local guid = unit and Plain(UnitGUID, unit)
	local name = unit and Plain(UnitName, unit)
	local icon = frame and frame.behindCameraIcon
	local state
	if not icon then
		state = "no icon"
	else
		local shown, why = Plain(icon.IsShown, icon)
		state = why or (shown and "on" or "off")
	end
	local alpha = frame and Plain(frame.GetAlpha, frame)
	return {
		unit = tostring(unit),
		who = guid or ("?" .. tostring(unit)),
		label = ("%s (%s)"):format(name or "?", tostring(unit)),
		icon = state,
		alpha = alpha and ("%.2f"):format(alpha) or "?",
	}
end

-- Watches every plate each tick: logs changes, and while a step samples,
-- counts each unit's icon states for that step.
local function Watch()
	local w = watch
	local seen = {}
	for _, plate in ipairs(Plates()) do
		local now = ReadPlate(plate)
		seen[plate] = true
		local was = w.plates[plate]
		if not was then
			w.r:Log(("plate up: %s icon %s alpha %s [%s]"):format(now.label, now.icon, now.alpha, w.phase))
		elseif was.who ~= now.who then
			w.r:Log(("plate took a new unit: %s -> %s, icon %s [%s]"):format(was.label, now.label, now.icon, w.phase))
		elseif was.icon ~= now.icon then
			w.r:Log(("icon %s -> %s: %s alpha %s, facing %s [%s]"):format(was.icon, now.icon, now.label, now.alpha,
				FacingText(), w.phase))
		end
		w.plates[plate] = now
		if w.sampling then
			local units = w.steps[w.phase]
			local entry = units[now.who] or { label = now.label, counts = {} }
			entry.counts[now.icon] = (entry.counts[now.icon] or 0) + 1
			units[now.who] = entry
		end
	end
	for plate, was in pairs(w.plates) do
		if not seen[plate] then
			w.r:Log(("plate gone: %s (icon was %s) [%s]"):format(was.label, was.icon, w.phase))
			w.plates[plate] = nil
		end
	end
end

-- A step's main state for a unit: the one it had most of the time.
local function Main(entry)
	if not entry then return "none" end
	local best, most = "none", -1
	for state, n in pairs(entry.counts) do
		if n > most then best, most = state, n end
	end
	return best
end

local function Stop()
	if watch and watch.ticker then watch.ticker:Cancel() end
	watch = nil
end

-- A step: wait until ready() says so (and out of a fight), settle, sample,
-- a screenshot.
local function Phase(r, phase, n, prompt, ready)
	if not watch then return r:Skip("the watch didn't start (step 1 left out?)") end
	watch.phase, watch.phaseAt = phase, GetTime()
	r:WaitFor(prompt, { check = function() return not InCombatLockdown() and ready() end })
	if phase == "front" then watch.facing = Facing() end
	r:Log(("--- step %d (%s): ready, facing %s, %d plates ---"):format(n, phase, FacingText(), #Plates()))
	r:Prompt(("%d/3: hands off, reading plates."):format(n), "Stay still.", SETTLE + SAMPLE, nil, true)
	r:Sleep(SETTLE)
	watch.sampling = true
	r:Sleep(SAMPLE)
	watch.sampling = false
	r:Shot(phase)
end

local function Turned(limit, away)
	return function()
		local now = Facing()
		if not (now and watch.facing) then return GetTime() - watch.phaseAt >= 8 end
		local angle = Angle(now, watch.facing)
		if away then return angle >= limit end
		return angle <= limit
	end
end

ns.TestKit.Define({
	name = "officon",
	key = "offIcon",
	title = "Offscreen icon",
	about = "does the plate's own offscreen icon follow the turn (in front, behind, back)",
	needs = "Out of a fight, 3 or more mobs or players with plates close by",
	cvars = { "nameplateShowOffscreen" },
	files = { "Effects.lua", "Plates/PlateParts.lua" },
	finish = Stop,
	putBack = function(extra)
		local was = extra and extra.offscreen
		if was == nil or was == "<nil>" then return "Show Offscreen left as it was" end
		if InCombatLockdown() then return "Show Offscreen NOT put back: in a fight" end
		pcall(SetCVar, "nameplateShowOffscreen", was)
		return "Show Offscreen put back: " .. tostring(was)
	end,
	steps = {
		{ key = "front", title = "plates in front of you", run = function(r)
			local zoom = Plain(GetCameraZoom)
			r:Log(("start: %s (game %s), Cinematic %s, CineMode %s, camera zoom %s"):format(ns.isRetail and "retail" or "classic",
				tostring((select(4, GetBuildInfo()))), ns.Version and ns.Version() or "?", tostring(ns.lastCinematic),
				type(zoom) == "number" and ("%.1f"):format(zoom) or "?"))
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() end })
			end
			r:Keep("offscreen", GetCVar("nameplateShowOffscreen"))
			local was = GetCVar("nameplateShowOffscreen")
			pcall(SetCVar, "nameplateShowOffscreen", "1")
			r:Log(("Show Offscreen was %s, now %s"):format(tostring(was), tostring(GetCVar("nameplateShowOffscreen"))))
			Stop()
			watch = { r = r, plates = {}, phase = "front", phaseAt = GetTime(),
				steps = { front = {}, behind = {}, again = {} } }
			watch.ticker = C_Timer.NewTicker(0.25, function()
				if not watch then return end
				local ok, err = pcall(Watch)
				if not ok then r:Log("watch error: " .. tostring(err)) end
			end)
			Phase(r, "front", 1, "Stand where 3 or more mobs or players with plates are IN FRONT of you, close by. Stay still.",
				function() return #Plates() >= 3 end)
		end },
		{ key = "behind", title = "turned around", run = function(r)
			Phase(r, "behind", 2, "TURN AROUND once so those plates are BEHIND you. Then stay still.", Turned(TURNED, true))
		end },
		{ key = "again", title = "turned back", run = function(r)
			Phase(r, "again", 3, "TURN BACK to face them again. Then stay still.", Turned(BACK, false))
		end },
		{ key = "judge", title = "per unit, in front / behind / back again", run = function(r)
			if not watch then return r:Skip("no readings (step 1 left out?)") end
			local steps = watch.steps
			Stop()
			local match, stayedOff, wrongFront, other, units = 0, 0, 0, 0, 0
			for who, entry in pairs(steps.front) do
				local front, behind, again = Main(entry), Main(steps.behind[who]), Main(steps.again[who])
				units = units + 1
				local kind
				if front == "off" and behind == "on" and again == "off" then
					match, kind = match + 1, "MATCH"
				elseif front == "on" or again == "on" then
					wrongFront, kind = wrongFront + 1, "on while in view"
				elseif front == "off" and behind == "off" and again == "off" then
					stayedOff, kind = stayedOff + 1, "never on"
				else
					other, kind = other + 1, "other"
				end
				r:Log(("  %s: %s / %s / %s  %s"):format(entry.label, front, behind, again, kind))
			end
			r:Log(("%d units: %d match, %d never on, %d on in view, %d other"):format(units, match, stayedOff, wrongFront, other))
			if units == 0 then return r:Skip("NO DATA: no plates read in front of you") end
			if match > 0 and wrongFront == 0 then
				r:Pass(("the icon came on behind you and went off in front for %d of %d units"):format(match, units))
			elseif wrongFront > 0 then
				r:Fail(("the icon was on for %d units in view"):format(wrongFront))
			else
				r:Fail(("the icon never followed the turn (%d never on, %d other)"):format(stayedOff, other))
			end
		end },
	},
})
