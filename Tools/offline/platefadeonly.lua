-- Target and mouseover fades refresh only their own plates (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platefadeonly.lua [forever|retail] < /dev/null
-- Effects.lua's plates pass redid every plate (RefreshAllPlates) on each tick
-- of a target or mouseover fade: 40 plates' work 30-50 times per change in a
-- city (/perf 2026-12-03). Now a tick where only those fades moved refreshes
-- the plates they are on (ns.plates.RefreshFading). Checked, in CineMode
-- with 40 plates and the default settings, through a target change, a
-- target cleared and the mouse crossing plates: after every tick a full
-- refresh changes no plate's alpha (the plates look as before, tick by
-- tick); the fades did move (not a test of nothing); the full refreshes per
-- tick against the old code's (ns.perfOld.plateFadeAll). PASS or FAIL.
local client = arg and arg[1] or "forever"
local now = 1000
local targetAt, mouseAt = nil, nil
local plates = {}
local getAll = 0
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
local function Index(unit)
	if unit == "target" then return targetAt end
	if unit == "mouseover" then return mouseAt end
	if unit == "player" then return 0 end
	return tonumber(type(unit) == "string" and unit:match("^nameplate(%d+)$") or "")
end
UnitExists = function(unit) return Index(unit) ~= nil end
UnitIsUnit = function(a, b)
	local ia, ib = Index(a), Index(b)
	return ia ~= nil and ia == ib
end
UnitGUID = function(unit)
	local i = Index(unit)
	return i and ("Creature-0-0-0-0-" .. i .. "-0") or nil
end
UnitIsFriend = function() return true end
UnitCanAttack = function() return false end
UnitIsPlayer = function(unit) local i = Index(unit) return i ~= nil and i % 2 == 0 end
UnitReaction = function() return 5 end
for i = 1, 40 do
	local plate = CreateFrame("Frame")
	plate.namePlateUnitToken = "nameplate" .. i
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.unit = plate.namePlateUnitToken
	plates[i] = plate
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function()
	getAll = getAll + 1
	local list = {}
	for i = 1, #plates do list[i] = plates[i] end
	return list
end
C_NamePlate.GetNamePlateForUnit = function(unit)
	local i = Index(unit)
	return i and plates[i] or nil
end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

Check(ns.plates and ns.plates.MarkFading and ns.plates.RefreshFading and ns.RefreshAllPlates,
	"the fading refresh found")
if not (ns.plates and ns.plates.RefreshFading) then return print("1 FAILED") end
local db = ns.db
db.handlePlates = true
db.plateAlwaysYourMouseover = true
Check(ns.DEFAULTS.plateAlwaysYourTarget == true, "Your target kept up by default (the fade this is about)")

-- Each plate's alpha as last set.
local alpha = {}
local SetPlateAlpha = ns.SetPlateAlpha
ns.SetPlateAlpha = function(plate, a, ...)
	alpha[plate] = a
	return SetPlateAlpha(plate, a, ...)
end

local STEP = 0.03
local function Tick() now = now + STEP ns.UpdatePlates(true, STEP) end
-- After a tick: every plate's alpha, then a full refresh, then whether any moved.
local function Same()
	local was = {}
	for i = 1, #plates do was[i] = alpha[plates[i]] end
	local before = getAll
	ns.RefreshAllPlates()
	getAll = before
	local worst = 0
	for i = 1, #plates do
		local a, b = was[i] or -1, alpha[plates[i]] or -1
		worst = math.max(worst, math.abs(a - b))
	end
	return worst
end

-- One scenario: settled, then a target change, a target cleared, the mouse
-- crossing two plates. Returns the worst difference a full refresh found,
-- the full refreshes (GetNamePlates) during the fades, the ticks, and how far
-- the new target's plate moved.
-- (fadeOnlyOld: the whole pass every tick of a fade, as before the fade
-- step, ns.perfOld.plateFadeOnly. trace: each tick's alphas of the plates
-- the fades are on, for the old and new fade step to be set side by side.)
local function Scenario(old, fadeOnlyOld, trace, settled)
	ns.perfOld = ns.perfOld or {}
	ns.perfOld.plateFadeAll = old or nil
	ns.perfOld.plateFadeOnly = fadeOnlyOld or nil
	-- (As the game: the events wake the pass.)
	local function Target(i) targetAt = i wow.Fire("PLAYER_TARGET_CHANGED") end
	local function Mouse(i) mouseAt = i wow.Fire("UPDATE_MOUSEOVER_UNIT") end
	Target(5)
	Mouse(nil)
	for _ = 1, 100 do Tick() end
	if settled then settled() end -- (an event once the plates are up)
	ns.RefreshAllPlates() -- (every plate set once, as their adds would)
	local worst, ticks = 0, 0
	getAll = 0
	local function Run(n)
		for _ = 1, n do
			Tick()
			ticks = ticks + 1
			if trace then
				for _, i in ipairs({ 5, 9, 12, 20 }) do trace[#trace + 1] = alpha[plates[i]] or -1 end
				-- (Alphas only: the new step's quiet may come a few ticks sooner
				-- than the whole pass's, b091cb5f, the plates the same.)
			end
			worst = math.max(worst, Same())
		end
	end
	local startNine = alpha[plates[9]] or 0
	Target(9)
	Run(3)
	local midNine = alpha[plates[9]] or 0
	Run(60)
	Target(nil)
	Run(60)
	Mouse(12)
	Run(20)
	Mouse(20)
	Run(60)
	Mouse(nil)
	Run(60)
	return worst, getAll, ticks, midNine - startNine
end

local worstOld, allOld, ticksOld = Scenario(true)
local worstNew, allNew, ticksNew, moved = Scenario(false)
Check(moved > 0, ("the new target's plate fades in (moved %.3f in 3 ticks)"):format(moved))
Check(worstOld < 1e-6, ("old code: a full refresh after each tick changes nothing (worst %.4f)"):format(worstOld))
Check(worstNew < 1e-6, ("new code: a full refresh after each tick changes nothing (worst %.4f)"):format(worstNew))
Check(allOld >= 40, ("old code: every plate redone through the fades (%d full refreshes in %d ticks)")
	:format(allOld, ticksOld))
Check(allNew * 4 <= allOld, ("new code: far fewer full refreshes (%d in %d ticks, old %d)")
	:format(allNew, ticksNew, allOld))
Check(next(ns.plates.fading) == nil, "the fading set is left empty after each pass")
ns.perfOld.plateFadeAll = nil

-- The fade step (2026-12-04): while only those fades move, the passes after
-- the first are just their steps (ns.plates.FadeStep), not the whole pass.
-- Each tick's alphas and quiet as the whole pass every tick gave them.
-- (A whole pass: ns.plates.FarStepChanged runs once in each.)
local wholePasses = 0
local farStep = ns.plates.FarStepChanged
ns.plates.FarStepChanged = function(...)
	wholePasses = wholePasses + 1
	return farStep(...)
end
local traceOld, traceNew = {}, {}
wholePasses = 0
local worstFadeOld = Scenario(false, true, traceOld)
local wholeOld = wholePasses
wholePasses = 0
local stepsBefore = ns.plates.fadeSteps or 0
local worstFadeNew = Scenario(false, false, traceNew)
local wholeNew, steps = wholePasses, (ns.plates.fadeSteps or 0) - stepsBefore
local diff, at = 0, nil
for i = 1, math.max(#traceOld, #traceNew) do
	local d = math.abs((traceOld[i] or -9) - (traceNew[i] or -9))
	if d > diff then diff, at = d, i end
end
Check(worstFadeOld < 1e-6 and worstFadeNew < 1e-6, ("fade step: a full refresh after each tick changes nothing "
	.. "(worst old %.4f, new %.4f)"):format(worstFadeOld, worstFadeNew))
Check(#traceOld > 0 and diff < 1e-9, ("fade step: each tick's alphas as the whole pass every tick "
	.. "(%d values, worst %.6f%s)"):format(#traceOld, diff, at and (" at " .. at) or ""))
Check(steps > 0, ("fade step: ran (%d steps)"):format(steps))
Check(wholeNew * 2 <= wholeOld, ("fade step: far fewer whole passes (%d, old %d)"):format(wholeNew, wholeOld))
-- A unit's flags changed once (UNIT_FLAGS: any unit, often in fights), the
-- plates not filtered (/perf 2026-12-05): its whole pass takes it in, and
-- the quiet and fade-step passes come back after. It stayed set for good,
-- every pass whole. ns.perfOld.platesDirtyLatch: as before. The same
-- alphas tick by tick both ways.
-- (In a fight with every kind shown in fights: the plates up and not
-- filtered, as most of the 12-05 recording was.)
-- luacheck: push ignore 121 122
local function Latched(old)
	local lockdown = InCombatLockdown
	InCombatLockdown = function() return true end
	local kept = {}
	for _, kind in ipairs(ns.PLATE_KINDS) do
		kept[kind] = ns.db["plateCombat" .. kind]
		ns.db["plateCombat" .. kind] = true
	end
	ns.perfOld.platesDirtyLatch = old or nil
	local trace = {}
	local worst = Scenario(false, false, trace, function()
		wow.Fire("UNIT_FLAGS", "nameplate3")
		wholePasses = 0
	end)
	InCombatLockdown = lockdown
	for kind, value in pairs(kept) do ns.db["plateCombat" .. kind] = value end
	return wholePasses, trace, worst
end
-- luacheck: pop
local wholeLatchOld, traceLatchOld, worstLatchOld = Latched(true)
local wholeLatchNew, traceLatchNew, worstLatchNew = Latched(false)
ns.perfOld.platesDirtyLatch = nil
local latchDiff = 0
for i = 1, math.max(#traceLatchOld, #traceLatchNew) do
	latchDiff = math.max(latchDiff, math.abs((traceLatchOld[i] or -9) - (traceLatchNew[i] or -9)))
end
Check(worstLatchOld < 1e-6 and worstLatchNew < 1e-6 and #traceLatchOld > 0 and latchDiff < 1e-9,
	("a unit's flags changed: the same alphas and quiet tick by tick old and new (worst %.6f)"):format(latchDiff))
Check(wholeLatchNew * 2 <= wholeLatchOld, ("a unit's flags changed: whole passes %d, old %d (kept set: every pass)")
	:format(wholeLatchNew, wholeLatchOld))
ns.plates.FarStepChanged = farStep
ns.perfOld.plateFadeOnly = nil

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
