-- /cine debug keepsource: what moves a faded nameplate's unit frame alpha
-- where none of Effects.lua's hooks see it (the Plate keeper's "put back
-- late"). Probe only: reads, and a dev-only hooksecurefunc on each plate unit
-- frame's own SetAlpha (and SetAlphaFromBoolean) to catch the Lua caller's
-- stack, which also proves whether that hook is safe (9ce4d947 dropped one
-- for "attempt to call a nil value" in SetAlpha, before rule
-- forever.taintlog.hook-nil-errors showed taintLog 2 gives that error).
-- Feeds the plate-keeper-source session; no keeper change here. Steps:
--   1 setup  CineMode on, probes on: the keeper's own report (ns.plateWatch
--            PutBack/Near), the SetAlpha hooks on every plate unit frame, a
--            counter on the game's CompactUnitFrame_UpdateCenterStatusIcon
--            for hooked frames, the last unit event per plate token
--   2 walk   you walk among mobs 40 s (CineMode on, out of a fight)
--   3 fight  you pull one mob; recorded to the fight's end, 30 s at most
--   4 report per window: put back late / at once / secret / near, each late
--            one by its source (the Lua stack top of the last foreign SetAlpha
--            on that frame since it was last ours, or "no Lua call": the
--            engine or an animation), with unit kind, reaction, target,
--            mouseover, alpha found vs ours, time since the plate came, last
--            unit event, combat, interact distance; examples with stacks; the
--            hook's safety (game calls through hooked frames, SetAlpha errors)
-- Into CinematicDB.keepSourceTestLog. Dev copy only.
local _, ns = ...

local STEP = 0.005 -- (Effects.lua plateKeeper.STEP: closer than this is the same alpha)
local FIGHT_MAX = 30
local WALK = 40
local EXAMPLES = 4

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end
local function Num(value)
	if Secret(value) then return "secret" end
	return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
end
local function Try(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return "err" end
	if Secret(value) then return "secret" end
	return tostring(value)
end

-- The probe's state, one run at a time. (Hooks can't be undone: off = they return at once.)
local P = { on = false, hooked = setmetatable({}, { __mode = "k" }) }

local UNIT_EVENTS = { "UNIT_FLAGS", "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_TARGET",
	"UNIT_HEALTH", "UNIT_AURA", "UNIT_COMBAT", "UNIT_IN_RANGE_UPDATE", "UNIT_DISTANCE_CHECK_UPDATE", "UNIT_PHASE",
	"UNIT_FACTION", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_NAME_UPDATE", "UNIT_CLASSIFICATION_CHANGED",
	"UNIT_OTHER_PARTY_CHANGED", "UNIT_CTR_OPTIONS", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }
local GLOBAL_EVENTS = { "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_SOFT_ENEMY_CHANGED",
	"PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"CVAR_UPDATE", "DISPLAY_SIZE_CHANGED" }

local function Bump(map, key, n)
	map[key] = (map[key] or 0) + (n or 1)
end

local function Window()
	return P.windows[P.window]
end

-- The first lines of the caller's stack, ours and [C] left out: a key (its
-- top line) and the stack.
local function Caller()
	local stack = debugstack(2, 12, 0) or ""
	local lines = {}
	for line in stack:gmatch("[^\n]+") do
		if not line:find("KeepSourceTest", 1, true) and not line:find("^%[C%]") then
			lines[#lines + 1] = line:gsub("^Interface[/\\]AddOns[/\\]", ""):sub(1, 160)
		end
		if #lines >= 5 then break end
	end
	local top = lines[1] or "no Lua frame (C)"
	return top:gsub(":%s*in.*$", ""), table.concat(lines, " <- ")
end

local function UnitOf(frame)
	local unit = frame.unit
	if Secret(unit) or type(unit) ~= "string" then return nil end
	return unit
end

-- A foreign write: SetAlpha on a held unit frame with an alpha that isn't ours.
local function OnSetAlpha(frame, alpha, how)
	if not P.on then return end
	local ours = frame.cinematicAlpha
	if not ours then return end
	local w = Window()
	if Secret(alpha) then
		Bump(w.writes, how .. " secret value")
	elseif type(alpha) == "number" and math.abs(alpha - ours) < STEP then
		return -- (ours, or the same)
	end
	local key, stack = Caller()
	P.foreign[frame] = { key = how .. ": " .. key, stack = stack, at = GetTime(), alpha = Num(alpha) }
	Bump(w.writes, how .. ": " .. key)
	w.stacks[how .. ": " .. key] = w.stacks[how .. ": " .. key] or stack
end

local function HookFrame(frame)
	if P.hooked[frame] or type(frame) ~= "table" or not frame.SetAlpha then return end
	if ns.Reachable and not ns.Reachable(frame) then return end
	P.hooked[frame] = true
	P.hookedCount = P.hookedCount + 1
	hooksecurefunc(frame, "SetAlpha", function(self, alpha) OnSetAlpha(self, alpha, "SetAlpha") end)
	if frame.SetAlphaFromBoolean then
		hooksecurefunc(frame, "SetAlphaFromBoolean", function(self) OnSetAlpha(self, nil, "SetAlphaFromBoolean") end)
	end
end

local function HookAll()
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
		if plate.UnitFrame then HookFrame(plate.UnitFrame) end
	end
end

-- Everything about one plate at a put back.
local function Describe(frame, alpha, wanted)
	local unit = UnitOf(frame)
	local added = P.addedAt[frame]
	local last = unit and P.lastEvent[unit]
	local plate = frame.GetParent and frame:GetParent()
	local d = {
		unit = tostring(unit),
		kind = unit and tostring(ns.PlateKind and ns.PlateKind(unit)) or "no unit",
		reaction = unit and Try(UnitReaction, unit, "player") or "-",
		target = unit and Try(UnitIsUnit, unit, "target") or "-",
		mouseover = unit and Try(UnitIsUnit, unit, "mouseover") or "-",
		softEnemy = unit and Try(UnitIsUnit, unit, "softenemy") or "-",
		unitCombat = unit and Try(UnitAffectingCombat, unit) or "-",
		interact4 = unit and Try(CheckInteractDistance, unit, 4) or "-",
		found = Num(alpha), ours = Num(wanted),
		plateAlpha = plate and plate.GetAlpha and Num(plate:GetAlpha()) or "?",
		since = added and ("%.2f"):format(GetTime() - added) or "?",
		lastEvent = last and ("%s %.2f s ago"):format(last.event, GetTime() - last.at) or "none",
		lastGlobal = P.lastGlobal and ("%s %.2f s ago"):format(P.lastGlobal.event, GetTime() - P.lastGlobal.at) or "none",
		combat = tostring(InCombatLockdown()),
		shown = Try(frame.IsShown, frame),
	}
	-- (An alpha animation playing on the unit frame itself moves it without a SetAlpha.)
	local anims = 0
	if frame.GetAnimationGroups then
		for _, group in ipairs({ frame:GetAnimationGroups() }) do
			if group:IsPlaying() then anims = anims + 1 end
		end
	end
	d.animsPlaying = anims
	return d
end

local function Line(d)
	return ("unit=%s kind=%s reaction=%s target=%s mouseover=%s softenemy=%s unitCombat=%s interact4=%s found=%s ours=%s "
		.. "plateAlpha=%s sincePlateAdded=%s lastEvent=%s lastGlobalEvent=%s inCombat=%s shown=%s anims=%d"):format(d.unit, d.kind, d.reaction,
		d.target, d.mouseover, d.softEnemy, d.unitCombat, d.interact4, d.found, d.ours, d.plateAlpha, d.since, d.lastEvent,
		d.lastGlobal, d.combat, d.shown, d.animsPlaying)
end

local function NewWindow()
	return { late = 0, atOnce = 0, secret = 0, near = 0, writes = {}, stacks = {}, sources = {}, examples = {},
		bySourceKind = {}, gameCalls = 0, began = GetTime(), heldMin = nil, heldMax = 0, heldSum = 0, heldN = 0 }
end

local function Start()
	P.on = true
	P.hookedCount = P.hookedCount or 0
	P.foreign = setmetatable({}, { __mode = "k" })
	P.addedAt = setmetatable({}, { __mode = "k" })
	P.lastEvent = {}
	P.windows = { setup = NewWindow(), walk = NewWindow(), fight = NewWindow() }
	P.window = "setup"
	P.prevWatch = ns.plateWatch
	ns.plateWatch = {
		PutBack = function(frame, alpha, wanted, byHook)
			if not P.on then return end
			local w = Window()
			local foreign = P.foreign[frame]
			P.foreign[frame] = nil
			if Secret(alpha) then
				w.secret = w.secret + 1
				return
			end
			if byHook then
				w.atOnce = w.atOnce + 1
				Bump(w.sources, "at once <- " .. (foreign and foreign.key or "no Lua call seen"))
				return
			end
			w.late = w.late + 1
			local source = foreign and foreign.key or "no Lua call seen (engine, or an animation)"
			Bump(w.sources, source)
			local d = Describe(frame, alpha, wanted)
			Bump(w.bySourceKind, source .. " | " .. d.kind .. " | combat " .. d.combat)
			local list = w.examples[source]
			if not list then list = {} w.examples[source] = list end
			if #list < EXAMPLES then
				list[#list + 1] = Line(d) .. (foreign and (" | write %.2f s before, alpha %s"):format(
					GetTime() - foreign.at, foreign.alpha) or "")
			end
		end,
		Near = function() if P.on then Window().near = Window().near + 1 end end,
	}
	if not P.events then
		P.events = CreateFrame("Frame")
		P.events:SetScript("OnEvent", function(_, event, unit)
			if not P.on then return end
			if event == "NAME_PLATE_UNIT_ADDED" and type(unit) == "string" and not Secret(unit) then
				local plate = C_NamePlate.GetNamePlateForUnit(unit)
				if plate and plate.UnitFrame then
					HookFrame(plate.UnitFrame)
					P.addedAt[plate.UnitFrame] = GetTime()
				end
			end
			if type(unit) == "string" and not Secret(unit) and unit:find("^nameplate") then
				local last = P.lastEvent[unit]
				if not last then last = {} P.lastEvent[unit] = last end
				last.event, last.at = event, GetTime()
			elseif event:find("^PLAYER_") or event == "UPDATE_MOUSEOVER_UNIT" then
				P.lastGlobal = { event = event, at = GetTime() } -- (a change for every plate)
			end
		end)
		hooksecurefunc("CompactUnitFrame_UpdateCenterStatusIcon", function(frame)
			if P.on and P.hooked[frame] then Window().gameCalls = Window().gameCalls + 1 end
		end)
	end
	for _, event in ipairs(UNIT_EVENTS) do pcall(P.events.RegisterEvent, P.events, event) end
	for _, event in ipairs(GLOBAL_EVENTS) do pcall(P.events.RegisterEvent, P.events, event) end
	HookAll()
end

local function Stop()
	P.on = false
	if P.events then P.events:UnregisterAllEvents() end
	ns.plateWatch = P.prevWatch
end

local function Sorted(map)
	local list = {}
	for key, n in pairs(map) do list[#list + 1] = { key = key, n = n } end
	table.sort(list, function(a, b) return a.n > b.n end)
	return list
end

local function Report(r, name)
	local w = P.windows[name]
	local seconds = math.max(0.1, (w.ended or GetTime()) - w.began)
	r:Log(("ANSWER %s (%.1f s): put back late %d (%.2f/s), at once %d, secret %d, near (left) %d; "
		.. "game UpdateCenterStatusIcon on hooked frames %d"):format(name, seconds, w.late, w.late / seconds, w.atOnce,
		w.secret, w.near, w.gameCalls))
	r:Log(("  %s plates held faded: min %s, max %d, mean %.1f over %d looks"):format(name, tostring(w.heldMin), w.heldMax,
		w.heldN > 0 and w.heldSum / w.heldN or 0, w.heldN))
	for _, e in ipairs(Sorted(w.sources)) do r:Log(("  %s source: %d  %s"):format(name, e.n, e.key)) end
	for _, e in ipairs(Sorted(w.bySourceKind)) do r:Log(("  %s late by source|kind: %d  %s"):format(name, e.n, e.key)) end
	for _, e in ipairs(Sorted(w.writes)) do
		r:Log(("  %s foreign write: %d  %s  [stack %s]"):format(name, e.n, e.key, tostring(w.stacks[e.key])))
	end
	for source, list in pairs(w.examples) do
		for _, line in ipairs(list) do r:Log(("  %s example (%s): %s"):format(name, source, line)) end
	end
end

local function CineOn(r)
	r.cineAllowed = true
	if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
end

local Held
-- (A window's held count, sampled by its wait: q81b5 held 8 at the start and 0 after, so "0 late" said little.)
local function SampleHeld()
	local w = P.windows and Window()
	if not w then return end
	local n = Held()
	w.heldMin = math.min(w.heldMin or n, n)
	w.heldMax, w.heldSum, w.heldN = math.max(w.heldMax, n), w.heldSum + n, w.heldN + 1
end

function Held()
	if ns.platesKeeper and ns.platesKeeper.Describe then
		local n, text = ns.platesKeeper.Describe()
		return n, text
	end
	return -1, "no keeper"
end

ns.TestKit.Define({
	name = "keepsource",
	key = "keepSourceTest",
	title = "Plate keeper: what moves faded plates",
	about = "who sets a faded plate's alpha where our hooks don't see it: stacks, kinds, events; walk then one short fight",
	needs = "Open world with mobs near and their plates faded in CineMode; walk 40 s, then pull one mob",
	gamepad = false,
	-- (At the end or a stop: the probes off, the keeper's report back to /cine debug platewatch's, if it was on.)
	putBack = function()
		if P.on then Stop() end
		return "probes off"
	end,
	cvars = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriends", "nameplateMinAlpha",
		"nameplateOccludedAlphaMult", "nameplateSelectedAlpha", "taintLog" },
	context = function() return ("plates up %s, held %s"):format(Try(function() return #C_NamePlate.GetNamePlates() end),
		tostring((Held()))) end,
	steps = {
		{ key = "setup", title = "CineMode on, probes on", run = function(r)
			CineOn(r)
			Start()
			r:Sleep(2)
			local n, text = Held()
			r:Log(("ANSWER setup: CineMode %s, plates held faded %d [%s], unit frames hooked %d, taintLog %s"):format(
				tostring(ns.IsCineModeOn and ns.IsCineModeOn()), n, text, P.hookedCount, Try(GetCVar, "taintLog")))
			r:Verdict(P.hookedCount > 0, "SetAlpha hooked on the plates' unit frames: " .. P.hookedCount)
		end },
		{ key = "walk", title = "walk among mobs", run = function(r)
			CineOn(r)
			P.windows.walk.began, P.window = GetTime(), "walk"
			local endAt = GetTime() + WALK
			r:WaitFor(("Walk among mobs for %d s, out of a fight (CineMode stays on). Turn the camera now and then."):format(WALK),
				{ seconds = WALK, check = function() SampleHeld() return GetTime() >= endAt and "done" end })
			P.windows.walk.ended = GetTime()
			local n, text = Held()
			r:Log(("walk end: plates held faded %d [%s], unit frames hooked %d"):format(n, text, P.hookedCount))
		end },
		{ key = "fight", title = "one short fight", run = function(r)
			CineOn(r)
			if not InCombatLockdown() then
				r:WaitFor("Pull one mob (any). The test records the fight, 30 s at most.", { events = { "PLAYER_REGEN_DISABLED" } })
			end
			P.windows.fight.began, P.window = GetTime(), "fight"
			local endAt = GetTime() + FIGHT_MAX
			r:WaitFor("Fight on; it ends by itself at the fight's end or in 30 s", { seconds = FIGHT_MAX, handsOff = false,
				check = function() SampleHeld() return (GetTime() >= endAt and "30 s") or (not InCombatLockdown() and "fight over") end })
			P.windows.fight.ended = GetTime()
			P.window = "setup"
		end },
		{ key = "report", title = "report", run = function(r)
			Stop()
			for _, name in ipairs({ "setup", "walk", "fight" }) do Report(r, name) end
			-- The hook's safety: the game's own calls on hooked frames went through, no SetAlpha error.
			local setAlphaErrors = 0
			for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
				local text = tostring(entry.message) .. " " .. tostring(entry.stack)
				if text:find("SetAlpha", 1, true) then setAlphaErrors = setAlphaErrors + (entry.count or 1) end
			end
			local calls = P.windows.walk.gameCalls + P.windows.fight.gameCalls + P.windows.setup.gameCalls
			r:Log(("ANSWER hook safety: %d unit frames hooked, %d game UpdateCenterStatusIcon calls through them, "
				.. "%d errors naming SetAlpha this session, taintLog %s"):format(P.hookedCount, calls, setAlphaErrors,
				Try(GetCVar, "taintLog")))
			r:Verdict(setAlphaErrors == 0, "no SetAlpha errors with the plate unit frames' SetAlpha hooked")
			if calls == 0 then r:Skip("no game call reached a hooked frame: the hook's safety not shown") end
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
	},
})
