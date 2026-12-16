-- The plates' fade step and the tick's plates-only runs (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-04-plate-fade-step.md):
--   python -I Tools/offline/run.py Tools/offline/platefadestepmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platefadestepmatrix.lua forever --base <ref>
-- In CineMode, out of a fight, 8 plates: something changes (your target, the
-- mouse onto a plate, your target cleared, a unit's flags (UNIT_FLAGS: every
-- plate again), nothing), then 12 ticks of 0.03 s.
-- plate-fade-step, each cell: the whole passes and fade steps of those ticks
-- ("whole N" or "whole N step M"; a whole pass: ns.plates.FarStepChanged runs
-- once in each), and whether a full refresh after each tick changed any
-- plate's alpha ("same" or "moved": the plates look as the whole pass gives).
-- rest-plates-only, each cell: what the tick's second half runs at a tick
-- between its 0.1 s runs while the plates move (idleTick.RestDue): "plates
-- only", "every part", or "no run". plates: their fade step alone
-- (ns.plates.fadeOnly), or moving otherwise. other: another part of the
-- second half moving too (the tint blending), or something changed (dirty).
local client = arg and arg[1] or "forever"
local now = 1000
local targetAt, mouseAt = nil, nil
local plates = {}
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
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
for i = 1, 8 do
	local plate = CreateFrame("Frame")
	plate.namePlateUnitToken = "nameplate" .. i
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.unit = plate.namePlateUnitToken
	plates[i] = plate
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function()
	local list = {}
	for i = 1, #plates do list[i] = plates[i] end
	return list
end
C_NamePlate.GetNamePlateForUnit = function(unit)
	local i = Index(unit)
	return i and plates[i] or nil
end
-- luacheck: pop

local Matrix = dofile("Tools/offline/matrix.lua")
local db = ns.db
db.handlePlates = true
db.plateAlwaysYourMouseover = true
local alpha = {}
local SetPlateAlpha = ns.SetPlateAlpha
ns.SetPlateAlpha = function(plate, a, ...)
	alpha[plate] = a
	return SetPlateAlpha(plate, a, ...)
end
local whole = 0
local farStep = ns.plates.FarStepChanged
ns.plates.FarStepChanged = function(...)
	whole = whole + 1
	return farStep(...)
end
local STEP = 0.03
local function Tick() now = now + STEP ns.UpdatePlates(true, STEP) end
local function Settle()
	targetAt, mouseAt = 5, nil
	wow.Fire("PLAYER_TARGET_CHANGED")
	for _ = 1, 120 do Tick() end
	ns.RefreshAllPlates()
end

Matrix.Run({
	name = "plate-fade-step",
	fixed = { client = client },
	dims = { { "change", { "target", "mouse", "cleared", "flags", "none" } } },
	cell = function(c)
		Settle()
		if c.change == "target" then
			targetAt = 7
			wow.Fire("PLAYER_TARGET_CHANGED")
		elseif c.change == "mouse" then
			mouseAt = 3
			wow.Fire("UPDATE_MOUSEOVER_UNIT")
		elseif c.change == "cleared" then
			targetAt = nil
			wow.Fire("PLAYER_TARGET_CHANGED")
		elseif c.change == "flags" then
			wow.Fire("UNIT_FLAGS", "nameplate2")
		else
			-- (Nothing changing: past the filtered plates' timed refresh first
			-- (every 2 s, its own whole pass since 2026-12-07's event-based
			-- skip, Tools/offline/platerefreshslow.lua), which came due in
			-- this window by the clock alone.)
			for _ = 1, 70 do Tick() end
		end
		whole = 0
		local steps0 = ns.plates.fadeSteps or 0
		local moved = false
		for _ = 1, 12 do
			Tick()
			local was = {}
			for i = 1, #plates do was[i] = alpha[plates[i]] end
			ns.RefreshAllPlates()
			for i = 1, #plates do
				if math.abs((was[i] or -1) - (alpha[plates[i]] or -1)) > 1e-9 then moved = true end
			end
		end
		local steps = (ns.plates.fadeSteps or 0) - steps0
		mouseAt = nil
		return ("whole %d%s %s"):format(whole, steps > 0 and (" step " .. steps) or "", moved and "moved" or "same")
	end,
	pins = {
		-- (A whole pass for the change, its fade's steps after: target, mouse, cleared.)
		{ "change=target", "whole 1 step 11 same" },
		{ "change=mouse", "whole 1 step 11 same" },
		{ "change=cleared", "whole 1 step 11 same" },
		-- (A unit's flags mark every plate: the whole pass, then nothing moving.)
		{ "change=flags", "whole 1 same" },
		-- (Nothing: settled, no pass at all.)
		{ "change=none", "whole 0 same" },
	},
})

local idle = ns.idleTick
Matrix.Run({
	name = "rest-plates-only",
	fixed = { client = client },
	dims = { { "plates", { "fadeStep", "moving" } }, { "other", { "none", "tint", "dirty" } } },
	cell = function(c)
		local t = now + 10
		now = t
		idle.rest.ranAt, idle.rest.dirty, idle.rest.hard = t - 0.03, c.other == "dirty", false
		idle.restFight = false
		ns.lastCinematic = true
		ns.plates.seen.at = t
		ns.plates.quiet, ns.plates.rollOnly = false, false
		ns.plates.fadeOnly = c.plates == "fadeStep"
		if ns.tintPace then ns.tintPace.busy = c.other == "tint" end
		local run, _, _, platesOnly = idle.RestDue(t, false, true, STEP)
		if ns.tintPace then ns.tintPace.busy = false end
		ns.plates.quiet, ns.plates.fadeOnly = true, false
		idle.rest.dirty = false
		if not run then return "no run" end
		return platesOnly and "plates only" or "every part"
	end,
	pins = {
		{ "", "every part" },
		{ "plates=fadeStep other=none", "plates only" },
	},
})
