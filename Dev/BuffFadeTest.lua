-- /cine debug bufftest: why a buff icon's picture can stay hidden after a
-- buff peek's "Just the new one" fade (a player saw the timers and tooltips
-- come back on hover, not the pictures, till a reload). That option fades
-- each other icon's parts on their own (Frames.lua FadeParts) and puts back
-- the alpha it saved for each (ns.UnfadeBuffIcon). The log gets each icon's
-- parts whenever they change, the saved alphas, every ShowOnlyNewBuffs turn
-- and UnfadeBuffIcon call, and a STUCK line for any icon shown at a hover
-- with its picture under half. Screenshots as each hover starts and a moment
-- on.
--
-- A kit test (Dev/TestKit.lua), CineMode on (the peek is CineMode's): each
-- step a way a peek can end, its phases timed in the box (numbers as before:
-- /cine debug bufftest 3 4 redoes those).
--   1 own     the peek ends on its own
--   2 hover   a hover during the peek
--   3 fight   a fight during the peek (its peek lasts 10 s)
--   4 letgo   BuffFrame let go mid-peek (Standard Frames off, then back on)
-- Each: PASS when no icon stayed stuck at a hover, SKIP when no hover was
-- seen (or step 3's fight never started with icons faded: redo it). Buff
-- settings set for the run and put back at the end (the kit's undo).
-- Into CinematicDB.buffTestLog. Dev copy only (CinematicDev.toc).
local ADDON_NAME, ns = ...

local LOG_MAX = 4000 -- icon lines at most
local READY = 4 -- seconds to read each step before it records
local SETTINGS = { "handleFrames", "handleBuffs", "buffPeek", "buffPeekOnlyNew", "buffPeekIgnoreSelf", "buffPeekTime" }
local SET = { handleFrames = true, handleBuffs = true, buffPeek = true, buffPeekOnlyNew = true, buffPeekIgnoreSelf = false }

local cur -- the kit's run
local watch -- { ticker, index, phase, last, stuck, hoverSeen, stuckSince, foughtFaded, fought, lines, orig }

local function Readable(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end
local function Num(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end

local function Log(text)
	if cur then cur:Log(text) end
end

-- A button's name for the log: its global name, else its place in the row.
local function NameOf(button, place)
	local ok, name = pcall(button.GetName, button)
	return ok and name or ("icon" .. tostring(place))
end

-- A button's parts by role: picture, timer, count, border.
local function Parts(button)
	local name = NameOf(button)
	local function Get(key, suffix)
		return button[key] or (type(name) == "string" and _G[name .. suffix]) or nil
	end
	return Get("Icon", "Icon"), Get("Duration", "Duration"), Get("Count", "Count"),
		button.Border or button.DebuffBorder or (type(name) == "string" and _G[name .. "Border"]) or nil
end

local function AlphaOf(part)
	if not part then return nil end
	local ok, alpha = pcall(part.GetAlpha, part)
	return ok and alpha or nil
end

local function BuffEntry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == "BuffFrame" then return entry end
	end
end

-- Every icon now: its line for the log, and whether it's shown with its
-- picture under half (stuck), the button itself drawn.
local function Look(fn)
	local place = 0
	ns.ForEachBuffIcon(function(button)
		place = place + 1
		local okShown, shown = pcall(button.IsVisible, button)
		shown = okShown and shown == true
		local picture, timer, count, border = Parts(button)
		local saved = ns.newBuffFaded[button]
		local pictureAlpha = AlphaOf(picture)
		local okEff, effective = pcall(button.GetEffectiveAlpha, button)
		local okIcon, icon = pcall(ns.BuffIconOf, button)
		local line = ("%s shown %s, alpha %s, effective %s | picture %s (saved %s) timer %s (saved %s) " ..
			"count %s border %s | fade level %s, on faded list %s, file %s"):format(NameOf(button, place),
			tostring(shown), Num(AlphaOf(button)), okEff and Num(effective) or "?",
			Num(pictureAlpha), Num(saved and picture and saved[picture]), Num(AlphaOf(timer)),
			Num(saved and timer and saved[timer]), Num(AlphaOf(count)), Num(AlphaOf(border)),
			Num(ns.newBuffFadeLevel[button]), tostring(saved ~= nil), okIcon and Num(icon) or "?")
		local stuck = shown and Readable(pictureAlpha) and pictureAlpha < 0.5
			and okEff and Readable(effective) and effective > 0.5
		fn(button, place, line, stuck, pictureAlpha, saved and picture and saved[picture])
	end)
end

local function Hovering()
	local over = false
	ns.ForEachBuffIcon(function(button)
		local ok, isOver = pcall(button.IsMouseOver, button)
		if ok and isOver == true then over = true end
	end)
	local frame = _G.BuffFrame
	if not over and frame and frame.IsMouseOver then
		local ok, isOver = pcall(frame.IsMouseOver, frame)
		over = ok and isOver == true
	end
	return over
end

-- The steps: each a list of phases { till = seconds into the step, say = ..., hover = true when
-- this phase checks the icons, act = fn(r) once as it starts }. A phase with
-- untilCalm waits for the fight to end (up to its till).
local STEPS = {
	{ key = "own", name = "peek ends on its own", phases = {
		{ till = 5, say = "1/4: CAST A BUFF ON YOURSELF now (any one)" },
		{ till = 20, say = "1/4: HANDS OFF. Keep the mouse away from your buffs, let them fade" },
		{ till = 28, say = "1/4: HOVER your buff icons now (top right)", hover = true },
	} },
	{ key = "hover", name = "hover during the peek", phases = {
		{ till = 4, say = "2/4: CAST A BUFF ON YOURSELF now" },
		{ till = 9, say = "2/4: HOVER your buff icons now, while it peeks", hover = true },
		{ till = 20, say = "2/4: MOVE THE MOUSE AWAY from the buffs, let them fade" },
		{ till = 27, say = "2/4: HOVER your buff icons again", hover = true },
	} },
	-- (Its peek lasts 10 sec, to get in a fight while it's still up: a peek
	-- can't start in one.)
	{ key = "fight", name = "a fight during the peek", peekTime = 10, phases = {
		{ till = 4, say = "3/4: Stand next to a mob or dummy. CAST A BUFF ON YOURSELF now" },
		{ till = 10, say = "3/4: ATTACK the mob or dummy NOW, the buffs are still peeking" },
		{ till = 70, untilCalm = true, say = "3/4: FINISH THE FIGHT, keep the mouse off your buffs" },
		{ till = 78, say = "3/4: Out of combat: HOVER your buff icons now", hover = true },
	} },
	-- (Standard Frames off lets BuffFrame go (RemoveFrame), as does an
	-- addon's support taking the buffs over: kept off through the hover, as
	-- a player's would be, then back on to see whether that brings them back.)
	{ key = "letgo", name = "BuffFrame let go during the peek (Standard Frames off)", phases = {
		{ till = 4, say = "4/4: CAST A BUFF ON YOURSELF now" },
		{ till = 6, say = "4/4: Hands off: the test turns Standard Frames OFF", act = function(r)
			Log("act: Standard Frames off (handleFrames false)")
			r:Set("handleFrames", false)
		end },
		{ till = 14, say = "4/4: HOVER your buff icons now (Standard Frames is off)", hover = true },
		{ till = 22, say = "4/4: Hands off: Standard Frames back ON, watch the buffs", act = function(r)
			Log("act: Standard Frames back on")
			r:Set("handleFrames", true)
		end },
	} },
}

-- Each 0.2 s while the test runs: the frame and icons logged when they
-- change, and the step's hovers and stuck pictures noted.
local function Tick()
	local now = GetTime()
	local index = watch.index
	local entry = BuffEntry()
	local fadedCount = 0
	for _ in pairs(ns.newBuffFaded) do fadedCount = fadedCount + 1 end
	if index and fadedCount > 0 and InCombatLockdown() and not watch.foughtFaded[index] then
		watch.foughtFaded[index] = true
		Log(("fight started with %d icons faded"):format(fadedCount))
	end
	if index and InCombatLockdown() then watch.fought = true end
	local head = ("CineMode %s | page %s, peek %s for %s sec, just new %s, close gaps %s | BuffFrame managed %s, fade %s, " ..
		"icons faded %d | combat %s | hovering %s"):format(tostring(ns.lastCinematic and true or false),
		tostring(ns.db.handleBuffs), tostring(ns.db.buffPeek), Num(ns.db.buffPeekTime), tostring(ns.db.buffPeekOnlyNew),
		tostring(ns.db.buffPeekCollapse), tostring(entry ~= nil), entry and Num(entry.alpha) or "-", fadedCount,
		tostring(InCombatLockdown()), tostring(Hovering()))
	if head ~= watch.lastHead then
		watch.lastHead = head
		Log(head)
	end
	local phase = watch.phase
	Look(function(button, place, line, stuck, pictureAlpha, savedAlpha)
		watch.last[button] = watch.last[button] or ""
		if line ~= watch.last[button] and watch.lines < LOG_MAX then
			watch.last[button] = line
			watch.lines = watch.lines + 1
			Log("  " .. line)
		end
		-- (Stuck only when it lasts: the first tick of a hover can read a
		-- picture the addon puts back on its own next frame.)
		if stuck then
			watch.stuckSince[button] = watch.stuckSince[button] or now
		else
			watch.stuckSince[button] = nil
		end
		if index and phase and phase.hover and Hovering() then
			watch.hoverSeen[index] = true
			if stuck and now - watch.stuckSince[button] >= 0.5 and not watch.stuck[index] then
				watch.stuck[index] = ("%s picture alpha %s, saved %s, on faded list %s, fade level %s, BuffFrame managed %s"):format(
					NameOf(button, place), Num(pictureAlpha), Num(savedAlpha), tostring(ns.newBuffFaded[button] ~= nil),
					Num(ns.newBuffFadeLevel[button]), tostring(entry ~= nil))
				Log("STUCK step " .. index .. ": " .. watch.stuck[index])
			end
		end
	end)
end

local function Stop()
	if not watch then return end
	if watch.ticker then watch.ticker:Cancel() end
	ns.ShowOnlyNewBuffs, ns.UnfadeBuffIcon = watch.orig.show, watch.orig.unfade
	watch, cur = nil, nil
end

local function Start(r)
	cur = r
	watch = { last = {}, stuck = {}, hoverSeen = {}, stuckSince = {}, foughtFaded = {}, lines = 0,
		orig = { show = ns.ShowOnlyNewBuffs, unfade = ns.UnfadeBuffIcon, buffPeekTime = ns.db.buffPeekTime } }
	-- (What the test needs, put back at the end. Peek time: per step.)
	for key, value in pairs(SET) do r:Set(key, value) end
	-- (Every turn of "just the new one" and every put-back, logged.)
	local orig = watch.orig
	ns.ShowOnlyNewBuffs = function(onlyNew)
		if watch and onlyNew ~= watch.lastOnly then
			watch.lastOnly = onlyNew
			Log("ShowOnlyNewBuffs(" .. tostring(onlyNew) .. ")")
		end
		return orig.show(onlyNew)
	end
	ns.UnfadeBuffIcon = function(button)
		if watch then
			local picture = Parts(button)
			local saved = ns.newBuffFaded[button]
			Log(("UnfadeBuffIcon %s: picture now %s, put back to %s"):format(NameOf(button, "?"), Num(AlphaOf(picture)),
				Num(saved and picture and saved[picture])))
		end
		return orig.unfade(button)
	end
	local addons = {}
	for _, name in ipairs({ "ElvUI", "EllesmereUI", "BuffTimers", "Masque", "SexyMap", "BasicMinimap", "Raven", "WeakAuras" }) do
		if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) then addons[#addons + 1] = name end
	end
	local okVersion, version = pcall(C_AddOns.GetAddOnMetadata, ADDON_NAME, "Version")
	Log(("start: version %s, other addons: %s, fade out %s, peek time %s, close gaps %s"):format(
		okVersion and tostring(version) or "?", #addons > 0 and table.concat(addons, ", ") or "none",
		Num(ns.db.fadeOutTime), Num(ns.db.buffPeekTime), tostring(ns.db.buffPeekCollapse)))
	watch.ticker = C_Timer.NewTicker(0.2, function()
		if not watch then return end
		local ok, err = pcall(Tick)
		if not ok then Log("watch error: " .. tostring(err)) end
	end)
end

-- One step: CineMode on, a moment to read, then its phases in turn.
local function Phases(index)
	local step = STEPS[index]
	return function(r)
		if not watch then Start(r) end
		cur = r
		if not ns.lastCinematic then
			r:WaitFor("Turn CineMode ON (the peek is CineMode's).", { check = function() return ns.lastCinematic end,
				buttons = { { label = "Turn CineMode on", fn = function() if Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end end } } })
		end
		watch.index, watch.phase, watch.fought = index, nil, nil
		-- (The step's own peek time, else yours: set as it starts.)
		r:Set("buffPeekTime", step.peekTime or watch.orig.buffPeekTime)
		r:Prompt("Get ready: " .. step.phases[1].say, nil, READY)
		r:Sleep(READY)
		local began = GetTime()
		for i, phase in ipairs(step.phases) do
			watch.phase = phase
			Log(("step %d phase %d: %s"):format(index, i, phase.say))
			if phase.act then phase.act(r) end
			local deadline = began + phase.till
			r:Prompt(phase.say, nil, math.max(0, deadline - GetTime()), nil, phase.say:lower():find("hands off", 1, true) ~= nil)
			if phase.hover then
				r:Shot(("step %d phase %d start"):format(index, i))
				r:Shot(("step %d phase %d, a moment on"):format(index, i))
			end
			-- (Wait out the fight: the phase after starts as you leave it.)
			local calm = r:WaitFor(nil, { check = function()
				if phase.untilCalm and watch.fought and not InCombatLockdown() then return "calm" end
				return GetTime() >= deadline and "time"
			end })
			if calm == "calm" then began = GetTime() - phase.till end
		end
		watch.phase = nil
		local stuck = watch.stuck[index]
		if not watch.hoverSeen[index] then
			r:Skip(("step %d (%s): no hover seen, can't tell"):format(index, step.name))
		elseif step.peekTime and not watch.foughtFaded[index] then
			r:Skip(("step %d (%s): the fight never started while icons were faded: redo this step%s"):format(index,
				step.name, stuck and (" (STUCK anyway: " .. stuck .. ")") or ""))
		else
			r:Verdict(not stuck, ("step %d %s (%s)%s"):format(index, stuck and "STUCK" or "OK", step.name,
				stuck and (": " .. stuck) or ""))
		end
	end
end

local steps = {}
for i, step in ipairs(STEPS) do
	steps[i] = { key = step.key, title = step.name, seconds = READY + step.phases[#step.phases].till, run = Phases(i) }
end

ns.TestKit.Define({
	name = "bufftest",
	key = "buffTest",
	title = "Buff fade test",
	about = "buff pictures left hidden after a \"Just the new one\" peek: its end on its own, by a hover, a fight, a let-go",
	needs = "A buff you can cast on yourself; a mob or dummy for step 3",
	cineMode = true, -- (the peek is CineMode's: the steps ask for it on)
	settings = SETTINGS,
	files = { "Frames.lua" },
	finish = function() Stop() end,
	steps = steps,
})
