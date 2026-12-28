-- Fighting, the line under Friendly players on the Nameplates & Names page (row FriendsFighting, 2026-12-27,
-- Tools/fighting-friends-plan.md): a friendly player's plate or name stays up while THEY fight, and HOLD seconds after,
-- then fades. Effects.lua's UnitRowAlpha and PlateAlphas multiply the row's own level by ns.PlateFighting.Level.
-- An answer the game keeps to itself (secret, nil, an error) counts as not fighting: the row only ever adds.
-- Cost: with the line on Never nothing asks, no events, no timer. On: UnitAffectingCombat once a friendly player's plate a
-- pass and twice a second, and as the game says that player changed; a frame's work only while a plate fades, 30 times a
-- second at most.
local _, ns = ...

local HOLD, STEP, LOOK = 3, 1 / 30, 0.5
local looker -- (the ticker of LookAll, while the line is on)
-- [unit] = how far it shows, where that's going, when its hold ends, when it was last asked
local levels, goals, ends, asked = {}, {}, {}, {}
local on, ticking = false, false
local F = {}
ns.PlateFighting = F

local frame = ns.TimedFrame("Plates/PlateFighting.lua")
frame:Hide()

local function Fights(unit)
	local ok, yes = pcall(UnitAffectingCombat, unit)
	if not ok or (issecretvalue and issecretvalue(yes)) then return false end
	return yes == true
end

local function Go(unit, goal)
	goals[unit] = goal
	if not frame:GetScript("OnUpdate") then levels[unit] = goal end -- (its fades stopped by errors: at once then)
	if levels[unit] ~= goal then frame:Show() end
end

-- The holds that are over; again as the next one ends.
local function Tick()
	ticking = false
	local now, nearest = GetTime(), nil
	for unit, at in pairs(ends) do
		if now >= at then
			ends[unit] = nil
			Go(unit, 0)
		elseif not nearest or at < nearest then
			nearest = at
		end
	end
	if nearest then
		ticking = true
		C_Timer.After(nearest - now, Tick)
	end
end

local function Look(unit)
	asked[unit] = GetTime()
	if Fights(unit) then
		ends[unit] = nil
		if goals[unit] ~= 1 then Go(unit, 1) end
	elseif goals[unit] == 1 and not ends[unit] then
		ends[unit] = GetTime() + HOLD
		if not ticking then
			ticking = true
			C_Timer.After(HOLD, Tick)
		end
	end
end

-- The line's own look: Forever's UNIT_FLAGS came first for none of 4 fights' starts and ends (q2f8a, 2026-12-27), and the
-- plates' own pass is 2 s apart at rest. The ones a pass asked about since are left.
local function LookAll()
	local since = GetTime() - LOOK / 2
	for unit in pairs(levels) do
		if asked[unit] < since then Look(unit) end
	end
end

-- How far a plate shows for its player's fight, 0 to 1. One first seen starts where it belongs, no fade.
function F.Level(unit, kind)
	if kind ~= "Friends" or not unit then return 0 end
	if not on then
		on = true
		looker = C_Timer.NewTicker(LOOK, LookAll)
		frame:RegisterEvent("UNIT_FLAGS")
		frame:RegisterEvent("UNIT_FACTION")
		frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	end
	if not levels[unit] then
		local level = Fights(unit) and 1 or 0
		levels[unit], goals[unit], asked[unit] = level, level, GetTime()
	elseif asked[unit] ~= GetTime() then
		Look(unit) -- (in case the game didn't say)
	end
	return levels[unit]
end

local function Forget(unit) levels[unit], goals[unit], ends[unit], asked[unit] = nil, nil, nil, nil end

-- From the plates' pass, with neither side of the line up.
function F.Off()
	if not on then return end
	on = false
	if looker then looker:Cancel() end
	looker = nil
	frame:UnregisterAllEvents()
	frame:Hide()
	wipe(levels)
	wipe(goals)
	wipe(ends)
	wipe(asked)
end

frame:SetScript("OnEvent", function(_, event, unit)
	if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Fighting plate events") end
	if not unit or not levels[unit] then return end
	if event == "UNIT_FLAGS" then return Look(unit) end
	Forget(unit) -- (gone, or another side's now: worked out anew when next asked)
end)

local since = 0
ns.SetOnUpdate(frame, ns.Profiled("Fighting plates fade", function(_, elapsed)
	since = since + elapsed
	if since < STEP then return end
	elapsed, since = since, 0
	local fading = false
	for unit, level in pairs(levels) do
		local goal = goals[unit]
		if level ~= goal then
			level = ns.Approach(level, goal, elapsed, goal > level and ns.FadeInTime() or ns.FadeOutTime())
			levels[unit] = level
			local plate = C_NamePlate.GetNamePlateForUnit(unit)
			if plate then ns.RefreshPlateAlpha(plate) end
			if level ~= goal then fading = true end
		end
	end
	if not fading then frame:Hide() end
end), function() -- (stopped by errors, or with Cinematic: no plate left halfway)
	for unit in pairs(levels) do levels[unit] = goals[unit] end
	frame:Hide()
end)

-- (For the tests: what a plate is at and going to.)
function F.State(unit) return levels[unit], goals[unit], on, frame:IsShown(), ticking end
