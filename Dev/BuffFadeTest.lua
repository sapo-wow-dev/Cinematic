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
--   5 timer   a new buff's timer with Close the gaps: the copy's against the game's
-- Each: PASS when no icon stayed stuck at a hover, SKIP when no hover was
-- seen (or step 3's fight never started with icons faded: redo it). Buff
-- settings set for the run and put back at the end (the kit's undo).
-- Into CinematicDB.buffTestLog. Dev copy only (CinematicDev.toc).
local ADDON_NAME, ns = ...

local LOG_MAX = 4000 -- icon lines at most
local READY = 4 -- seconds to read each step before it records
local SETTINGS = { "handleFrames", "handleBuffs", "buffPeek", "buffPeekOnlyNew", "buffPeekIgnoreSelf", "buffPeekTime",
	"buffPeekCollapse" }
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
-- The game's buff timer text and icon picture are secret in a fight, and
-- comparing a secret errors (2026-12-09: the buff watcher's text == "" x572):
-- these ask issecretvalue before any compare.
local function Secret(value) return issecretvalue and issecretvalue(value) or false end
local function Read(text)
	if Secret(text) then return "secret" end
	return (text == nil or text == "") and "-" or tostring(text)
end
local function Same(a, b) return not Secret(a) and not Secret(b) and a == b end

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
	if watch.timerCleanup then watch.timerCleanup() end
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

-- 5 timer: a new buff's timer under "Close the gaps" (2026-12-09: Arcane
-- Intellect's timer took a few seconds to show). The new buff's icon there
-- is a copy (Frames.lua ns.MirrorBuffs), whose timer text and shown state
-- are copied from the game's icon only when the frames pass runs. Each frame
-- from the buff on: the game's timer and the copy's, a line whenever either
-- changes, timed from the UNIT_AURA that brought it; every MirrorBuffs call
-- timed too. FAIL when the copy's timer shows the game's text more than
-- 0.5 s after the game's own does (or never, in 6 s).
-- And (2026-12-14, Rejuvenation with another buff's "82 m"): each frame, each
-- copy's time against the end time of the buff its picture is. FAIL when one
-- says another time for more than 0.1 s. "game's text stale" lines: the game's
-- own text was another buff's as the buff came, so the run met that moment.
local TIMER_WATCH = 10 -- seconds watched after the buff
local TIMER_LATE = 0.5 -- seconds: a copy later than this behind the game's fails
local function TimerStep(r)
	if not watch then Start(r) end
	cur = r
	if not ns.lastCinematic then
		r:WaitFor("Turn CineMode ON (the peek is CineMode's).", { check = function() return ns.lastCinematic end,
			buttons = { { label = "Turn CineMode on", fn = function() if Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end end } } })
	end
	watch.index, watch.phase = 5, nil
	r:Set("buffPeekTime", watch.orig.buffPeekTime)
	r:Set("buffPeekCollapse", true)
	local t = { mirrorCalls = 0 }
	local origMirror = ns.MirrorBuffs
	local function Since() return t.auraAt and ("%.3f"):format(GetTime() - t.auraAt) or "before" end
	ns.MirrorBuffs = function(slots, shownNew)
		local result = origMirror(slots, shownNew)
		if t.auraAt and GetTime() - t.auraAt <= TIMER_WATCH then
			t.mirrorCalls = t.mirrorCalls + 1
			local copy = ns.buffMirrors[1]
			local okCopy, state = pcall(function()
				return ("copy shown %s text %s"):format(tostring(copy and copy:IsShown() and copy.Duration:IsShown()),
					tostring(copy and copy.Duration:GetText()))
			end)
			Log(("timer: +%s MirrorBuffs(%s, %d new): %s"):format(Since(), slots and "slots" or "nil",
				shownNew and #shownNew or 0, okCopy and state or "?"))
		end
		return result
	end
	local events = CreateFrame("Frame")
	-- (Put back here or at Stop, whichever comes first.)
	local function Cleanup()
		events:SetScript("OnUpdate", nil)
		events:UnregisterAllEvents()
		ns.MirrorBuffs = origMirror
		if watch then watch.timerCleanup = nil end
	end
	watch.timerCleanup = Cleanup
	events:RegisterUnitEvent("UNIT_AURA", "player")
	-- (Every aura change while watched, by name and caster: run q2c84 had the
	-- copies go from 1 new to 3 and 4 at +2.3 s with nothing cast, and the
	-- first copy then on a buff whose game timer was hidden, "83 m".)
	events:SetScript("OnEvent", function(_, _, _, info)
		if type(info) ~= "table" then return end
		if t.auraAt and GetTime() - t.auraAt > TIMER_WATCH then return end
		local ok, line, first, icon = pcall(function()
			local names, firstName, firstIcon = {}, nil, nil
			for _, aura in pairs(info.addedAuras or {}) do
				names[#names + 1] = ("+%s (icon %s, from %s, %s s)"):format(tostring(aura.name), tostring(aura.icon),
					tostring(aura.sourceUnit), tostring(aura.duration))
				if not aura.isHarmful and not firstName then firstName, firstIcon = aura.name, aura.icon end
			end
			local updated = 0
			for _ in pairs(info.updatedAuraInstanceIDs or {}) do updated = updated + 1 end
			local removed = 0
			for _ in pairs(info.removedAuraInstanceIDs or {}) do removed = removed + 1 end
			return ("%s updated %d removed %d full %s"):format(table.concat(names, " "), updated, removed,
				tostring(info.isFullUpdate)), firstName, firstIcon
		end)
		if not ok then Log("timer: UNIT_AURA unreadable: " .. tostring(line)) return end
		if not t.auraAt and first then
			t.auraAt, t.icon = GetTime(), icon
			Log(("timer: UNIT_AURA added %s at %.3f"):format(tostring(first), t.auraAt))
		end
		if t.auraAt then Log(("timer: +%.3f UNIT_AURA %s"):format(GetTime() - t.auraAt, line)) end
	end)
	-- (Each frame: every copy, its icon's picture file, the game's timer and
	-- the copy's, a line as any of it changes.)
	local parts = {}
	-- (The readable buff with this picture: its end time, 0 for none.)
	local function EndsOf(file)
		for index = 1, 40 do
			local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
			if not ok or type(aura) ~= "table" then return nil end
			if Readable(aura.icon) and aura.icon == file then
				return Readable(aura.expirationTime) and aura.expirationTime or nil
			end
		end
	end
	-- (Does this text say that end time? A second either way, for the rounding.)
	local function Says(text, ends, now)
		for off = -1, 1 do
			local fmt, value = SecondsToTimeAbbrev(math.max(0, ends - now + off))
			if text == fmt:format(value) then return true end
		end
		return false
	end
	local function CheckTimes(now)
		for i, copy in ipairs(ns.buffMirrors) do
			local file = copy:IsShown() and copy.Icon:GetTexture() or nil
			local ends = Readable(file) and EndsOf(file) or nil
			local text = copy.Duration:GetText()
			if ends and ends > 0 and copy.Duration:IsShown() and type(text) == "string"
				and not (issecretvalue and issecretvalue(text)) then
				t.looked = (t.looked or 0) + 1
				if Says(text, ends, now) then
					t.wrongSince[i] = nil
				else
					t.wrongSince[i] = t.wrongSince[i] or now
					local long = now - t.wrongSince[i]
					if long > (t.wrongFor or 0) then
						t.wrongFor, t.wrongLine = long, ("copy %d (picture %s) says %s, its buff has %.0f s"):format(i,
							tostring(file), text, ends - now)
					end
				end
				local game = copy.source and select(2, Parts(copy.source))
				local gameText = game and game:GetText()
				if type(gameText) == "string" and not (issecretvalue and issecretvalue(gameText))
					and not Says(gameText, ends, now) and not t.staleLogged then
					t.staleLogged = true
					Log(("timer: game's text stale: %s on picture %s, which has %.0f s; the copy says %s"):format(gameText,
						tostring(file), ends - now, text))
				end
			end
		end
	end
	t.wrongSince = {}
	events:SetScript("OnUpdate", function()
		if not t.auraAt then return end
		local now = GetTime()
		if now - t.auraAt > TIMER_WATCH then return end
		local okTimes, timesProblem = pcall(CheckTimes, now)
		if not okTimes and not t.timesError then
			t.timesError = true
			Log("timer: the time check failed: " .. ((issecretvalue and issecretvalue(timesProblem)) and "secret error"
				or tostring(timesProblem)))
		end
		wipe(parts)
		for i, copy in ipairs(ns.buffMirrors) do
			if copy:IsShown() then
				local source = copy.source
				local game = source and select(2, Parts(source))
				local okIcon, file = pcall(ns.BuffIconOf, source)
				local okGame, gameShown, gameText = pcall(function() return game:IsVisible(), game:GetText() end)
				local okCopy, copyShown, copyText = pcall(function()
					return copy:IsVisible() and copy.Duration:IsShown(), copy.Duration:GetText()
				end)
				parts[#parts + 1] = ("%d file %s: game %s %s, copy %s %s"):format(i, okIcon and Num(file) or "?",
					okGame and tostring(gameShown) or "?", okGame and Read(gameText) or "?",
					okCopy and tostring(copyShown) or "?", okCopy and Read(copyText) or "?")
				-- (The new buff's own: the first time each shows its text.)
				if okIcon and Same(file, t.icon) then
					if okGame and gameShown and Read(gameText) ~= "-" and not t.gameAt then t.gameAt = now end
					if okCopy and copyShown and Read(copyText) ~= "-" and not t.copyAt then t.copyAt = now end
				end
			end
		end
		local line = ("%s | pass wake %s"):format(#parts > 0 and table.concat(parts, "; ") or "no copies",
			tostring(ns.framesWake))
		if line ~= t.last then
			t.last = line
			Log(("timer: +%.3f %s"):format(now - t.auraAt, line))
		end
	end)
	r:WaitFor("CAST A BUFF YOU DON'T HAVE on yourself (a new one, not a refresh). Keep the mouse off your buffs.",
		{ check = function() return t.auraAt ~= nil end, seconds = 60 })
	r:Prompt("HANDS OFF: watching the new buff's timer", nil, TIMER_WATCH, nil, true)
	-- (The kit paces shots: q2c84's "0.3 s" one came 2 s in. Each one's own
	-- time is logged just before it.)
	Log(("timer: +%.3f first shot asked"):format(GetTime() - t.auraAt))
	r:Shot("timer: first shot after the buff", { behind = _G.BuffFrame })
	r:Sleep(1)
	Log(("timer: +%.3f second shot asked"):format(GetTime() - t.auraAt))
	r:Shot("timer: second shot after the buff", { behind = _G.BuffFrame })
	r:Sleep(math.max(0, TIMER_WATCH - (GetTime() - t.auraAt)))
	Cleanup()
	local function At(at) return at and ("+%.3f s"):format(at - t.auraAt) or "never" end
	Log(("timer: game's timer shown %s, copy's %s, MirrorBuffs calls %d"):format(At(t.gameAt), At(t.copyAt),
		t.mirrorCalls))
	if not t.auraAt then
		r:Skip("timer: no new buff seen")
	elseif t.mirrorCalls == 0 then
		r:Skip("timer: no copy made (no peek with Close the gaps): see the log's head lines")
	elseif not t.gameAt then
		r:Skip("timer: the game's own timer never showed (a buff with no timer?)")
	else
		local late = not t.copyAt or t.copyAt - t.gameAt > TIMER_LATE
		r:Verdict(not late, ("timer: the copy's timer shows within %.1f s of the game's (game %s, copy %s)"):format(
			TIMER_LATE, At(t.gameAt), At(t.copyAt)))
	end
	if not t.looked then
		r:Skip("timer: no copy's time could be read to compare")
	else
		r:Verdict((t.wrongFor or 0) <= 0.1, ("timer: every copy says its own buff's time (%d looks, wrong %.2f s at most%s)"):format(
			t.looked, t.wrongFor or 0, t.wrongLine and (": " .. t.wrongLine) or ""))
	end
end
steps[#steps + 1] = { key = "timer", title = "a new buff's timer with Close the gaps", seconds = TIMER_WATCH + 10,
	run = TimerStep }

ns.TestKit.Define({
	name = "bufftest",
	key = "buffTest",
	title = "Buff fade test",
	about = "buff pictures left hidden after a \"Just the new one\" peek: its end on its own, by a hover, a fight, a let-go",
	needs = "A buff you can cast on yourself; a mob or dummy for step 3",
	cineMode = true, -- (the peek is CineMode's: the steps ask for it on)
	gamepad = false, -- (the buffs' row and its hover as with the mouse)
	settings = SETTINGS,
	files = { "Frames.lua" },
	finish = function() Stop() end,
	steps = steps,
})

-- Always on in the dev copy, no test needed: a buff someone else casts on
-- you (2026-12-09: Arcane Intellect's timer, and only the timer, showed a few
-- seconds late; runs q2c84 and qcb0e, buffs you cast yourself, had both
-- timers on at once). The game hides an icon's timer while the buff has no
-- end time (BuffFrame.lua AuraButtonMixin:UpdateExpirationTime) and shows
-- it when an update brings one; whether another's buff comes that way is not
-- known. Logged ("buffwatch" lines, CinematicDB.log): the buff as it comes
-- and each update, with its end time, then for 10 s each change of the
-- game's timer and Cinematic's copy (Close the gaps). Cost: one look at a
-- UNIT_AURA's added list; the per-frame look only for 10 s after such a buff.
do
	local WATCH = 10 -- seconds
	local tracked = {} -- auraInstanceID -> { at, name, icon, last }
	local count = 0
	local watcher = CreateFrame("Frame")
	local function Say(value)
		if issecretvalue and issecretvalue(value) then return "secret" end
		return tostring(value)
	end
	local function AuraLine(aura)
		return ("%s (icon %s) from %s, duration %s, ends %s (now %.3f)"):format(Say(aura.name), Say(aura.icon),
			Say(aura.sourceUnit), Say(aura.duration), Say(aura.expirationTime), GetTime())
	end
	local function Watch()
		local now = GetTime()
		for id, buff in pairs(tracked) do
			if now - buff.at > WATCH then
				tracked[id], count = nil, count - 1
				ns.Log("buffwatch", ("%s: done watching"):format(buff.name))
			else
				local line = "no icon"
				ns.ForEachBuffIcon(function(button)
					local ok, file = pcall(ns.BuffIconOf, button)
					if not (ok and Same(file, buff.icon)) then return end
					local game = select(2, Parts(button))
					local okGame, shown, text = pcall(function() return game:IsVisible(), game:GetText() end)
					local copyLine = "no copy"
					for _, copy in ipairs(ns.buffMirrors or {}) do
						if copy.source == button and copy:IsShown() then
							local okCopy, cShown, cText = pcall(function()
								return copy:IsVisible() and copy.Duration:IsShown(), copy.Duration:GetText()
							end)
							copyLine = okCopy and ("copy %s %s"):format(tostring(cShown), Read(cText)) or "copy ?"
						end
					end
					line = ("game %s %s, %s, icon alpha %s"):format(okGame and tostring(shown) or "?",
						okGame and Read(text) or "?", copyLine, Say(button:GetEffectiveAlpha()))
				end)
				if line ~= buff.last then
					buff.last = line
					ns.Log("buffwatch", ("%s +%.3f: %s"):format(buff.name, now - buff.at, line))
				end
			end
		end
		if count <= 0 then
			count = 0
			watcher:SetScript("OnUpdate", nil)
		end
	end
	watcher:RegisterUnitEvent("UNIT_AURA", "player")
	watcher:SetScript("OnEvent", function(_, _, _, info)
		if type(info) ~= "table" then return end
		local ok, problem = pcall(function()
			local added = info.addedAuras
			if added and not (issecretvalue and issecretvalue(added)) then
				for _, aura in pairs(added) do
					local source = aura.sourceUnit
					if not aura.isHarmful and not (issecretvalue and (issecretvalue(source) or issecretvalue(aura.isHarmful)))
						and not (source and UnitIsUnit(source, "player")) then
						local id = aura.auraInstanceID or 0
						if not tracked[id] then count = count + 1 end
						tracked[id] ={ at = GetTime(), name = tostring(aura.name), icon = aura.icon }
						ns.Log("buffwatch", "gained " .. AuraLine(aura))
						watcher:SetScript("OnUpdate", Watch)
					end
				end
			end
			-- (In a fight the list itself can be secret, as addedAuras above:
			-- "bad argument #1 to 'pairs' (table expected, got secret)", 2026-12-14.)
			local updated = info.updatedAuraInstanceIDs
			if count > 0 and not (issecretvalue and issecretvalue(updated)) and updated then
				for _, id in pairs(updated) do
					if not (issecretvalue and issecretvalue(id)) and tracked[id] then
						local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", id)
						ns.Log("buffwatch", "updated " .. (type(aura) == "table" and AuraLine(aura) or "(no data)"))
					end
				end
			end
		end)
		if not ok then ns.Log("buffwatch", "unreadable: " .. tostring(problem)) end
	end)
end
