-- Show within, on the Nameplates page's Friendly and Friendly NPCs tabs (plateWithinFriendly, plateWithinNPCs;
-- Tools/plate-distance-ladder-plan.md, 2026-12-25): in CineMode their plates and names fade out past the yards picked,
-- and in again as you come near. Your pet, your group, quest mobs and your target keep to their own rows (Effects.lua
-- multiplies only the rest by ns.PlateWithin.Level). Enemies have Enemies in instead.
-- A friend's distance can't be asked in a fight (Frames.lua's ITEM_RINGS): each plate keeps its last answer till the
-- fight ends, and one that comes up in a fight stays hidden till then. A unit nothing can measure shows.
-- Also the two render distance settings, at the foot.
-- Cost: on Any nothing runs, one table read a plate a pass. On: one question a friendly plate five times a second out of
-- fights (~0.005 ms), nothing in one; a frame's work only while a plate fades, 30 times a second at most.
local _, ns = ...

local EVERY, STEP = 0.2, 1 / 30
-- Each kind's setting. (A neutral NPC: only what Service NPCs adds for it, Effects.lua.)
local KEYS = { Friends = "plateWithinFriendly", FriendlyMinions = "plateWithinFriendly",
	FriendlyNPCs = "plateWithinNPCs", NeutralNPCs = "plateWithinNPCs" }
local levels, goals, kinds = {}, {}, {} -- [unit] = how far it shows, where that's going, its kind
local on, held, ticking = false, false, false -- (held: CineMode has the plates; on: that, and a distance picked)
local W = {}
ns.PlateWithin = W

local function Yards(kind)
	local yards = ns.db[KEYS[kind]]
	if type(yards) ~= "number" or yards <= 0 then return 0 end
	-- (A neutral NPC goes by the Friendly NPCs tab, where the pick is.)
	return ns.PlateTabOff(kind == "NeutralNPCs" and "FriendlyNPCs" or kind) and 0 or yards
end
W.Yards = Yards -- (the Nameplates page's picture asks it too)
local function AnyLimit() return Yards("Friends") > 0 or Yards("FriendlyNPCs") > 0 end

local frame = ns.TimedFrame("Plates/PlateWithin.lua")
frame:Hide()

local Look
local function Tick()
	ticking = false
	Look()
end
-- Where each plate is going; asks again in EVERY while anything can change.
function Look()
	local fight = InCombatLockdown()
	local fading, measured = false, false
	for unit, kind in pairs(kinds) do
		local yards = on and Yards(kind) or 0
		if yards == 0 then
			goals[unit] = 1
		else
			measured = true
			if not fight then goals[unit] = ns.UnitWithinYards(unit, yards) == false and 0 or 1 end
		end
		if levels[unit] ~= goals[unit] then
			fading = true
		elseif yards == 0 then
			levels[unit], goals[unit], kinds[unit] = nil, nil, nil -- (whole again: let go)
		end
	end
	if fading then frame:Show() end
	if measured and not fight and not ticking then
		ticking = true
		C_Timer.After(EVERY, Tick)
	end
end

local since = 0
frame:SetScript("OnUpdate", ns.Profiled("Show within fade", function(_, elapsed)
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
	if not fading then
		frame:Hide()
		if not on then Look() end -- (lets go of them)
	end
end))

-- How far a plate's kind lets it show, 0 to 1. A plate first seen starts where it belongs, no fade.
function W.Level(unit, kind)
	if not KEYS[kind] then return 1 end
	local level = levels[unit]
	if level then return level end
	if not on or not unit then return 1 end
	local yards = Yards(kind)
	if yards == 0 then return 1 end
	level = (InCombatLockdown() or ns.UnitWithinYards(unit, yards) == false) and 0 or 1
	levels[unit], goals[unit], kinds[unit] = level, level, kind
	if not ticking and not InCombatLockdown() then
		ticking = true
		C_Timer.After(EVERY, Tick)
	end
	return level
end

-- The plates up now, whole to start with: they fade to where they belong rather than drop out.
local function Seed()
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local kind = unit and not levels[unit] and ns.PlateKind(unit)
		if kind and KEYS[kind] and Yards(kind) > 0 then
			levels[unit], goals[unit], kinds[unit] = 1, 1, kind
		end
	end
end
-- From the plates' pass: whether CineMode has the plates (not in dungeons and raids, where friendly ones are the game's).
function W.SetOn(now)
	if now == held and (not held or on == AnyLimit()) then return end -- (or a tab, a profile since)
	held = now
	W.Changed()
end
-- A pick, a tab's switch or the profile changed.
function W.Changed()
	if not ns.db then return end
	on = held and AnyLimit()
	if on then
		frame:RegisterEvent("PLAYER_REGEN_ENABLED")
		frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
		frame:RegisterEvent("UNIT_FACTION")
		Seed()
	elseif not next(kinds) then
		frame:UnregisterAllEvents()
		return
	end
	Look()
end
frame:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_REGEN_ENABLED" then return Look() end
	if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Show within plate events") end
	-- (Gone, or another side's now: worked out anew when next asked.)
	if unit and kinds[unit] then levels[unit], goals[unit], kinds[unit] = nil, nil, nil end
end)
-- (For the tests: what a plate is at and going to.)
function W.State(unit) return levels[unit], goals[unit], on, frame:IsShown(), ticking end

-- Render distance, on the Nameplates page's Settings tab: the game's own two settings, which its options don't show. Kept
-- by the game for each character, locked in a fight. NPCs' is also Graphics Boost's Nameplate distance: while that is on
-- it holds the setting, so the slider here moves it.
-- Yours is noted per character as a slider first moves (CinematicCharDB.renderNotes: [setting] = { before, ours };
-- "boost" for Graphics Boost's slider moved from here) and put back by the page's reset or Cinematic's own. Changed
-- elsewhere since (the console, Graphics Boost's page): that's yours now, and left alone.
-- Cost: only as a slider moves or on a reset; one small table a setting, kept.
W.RENDER = { NPCs = "nameplateMaxDistance", Players = "nameplatePlayerMaxDistance" }
-- (Forever takes 100 and shows none past ~45: rule forever.plate.range-stops-at-45. Retail: not measured.)
W.RENDER_MIN, W.RENDER_MAX, W.RENDER_STEP = 10, ns.isRetail and 100 or 45, 5
local function BoostHolds(cvar)
	return cvar == W.RENDER.NPCs and ns.ApplyGraphicsPlus ~= nil and ns.ModuleWanted("atmosphere")
		and ns.Setting("graphicsPlus") and ns.Setting("graphicsPlusPlateDistanceOn") and true or false
end
function W.GetRender(cvar) return tonumber(GetCVar(cvar)) end
-- As far as they really show: a setting past the most stays as it is, and shows as the most.
function W.Reach(cvar)
	local yards = W.GetRender(cvar)
	return yards and math.min(yards, W.RENDER_MAX)
end
local function WriteRender(cvar, yards)
	SetCVar(cvar, tostring(yards))
	ns.cvarsWrittenBy = ns.cvarsWrittenBy or {}
	ns.cvarsWrittenBy[cvar:lower()] = "Nameplate range"
end
-- was: before this move (false: Graphics Boost's slider never moved); now: what was kept of it.
local function Note(id, was, now)
	local char = ns.chardb
	if type(char) ~= "table" then return end
	char.renderNotes = char.renderNotes or {}
	local note = char.renderNotes[id]
	if not note or note.ours ~= was then
		note = { before = was }
		char.renderNotes[id] = note
	end
	note.ours = now
	if note.before == now then char.renderNotes[id] = nil end
end
function W.RenderDefault(cvar)
	local Default = C_CVar and C_CVar.GetCVarDefault or GetCVarDefault
	return Default and tonumber(Default(cvar))
end
-- True once set; false in a fight, or when the game keeps its own.
function W.SetRender(cvar, yards)
	if InCombatLockdown() or GetCVar(cvar) == nil then return false end
	if BoostHolds(cvar) then
		Note("boost", ns.db.graphicsPlusPlateDistance or false, yards)
		ns.db.graphicsPlusPlateDistance = yards
		ns.ApplyGraphicsPlus()
	else
		local was = W.GetRender(cvar)
		WriteRender(cvar, yards)
		Note(cvar, was, W.GetRender(cvar)) -- (as the game kept it: it may cap one)
	end
	return W.GetRender(cvar) == yards
end
-- Yours back, for the resets. In a fight the game won't take it: once it's over.
local waiting
function W.PutBackRender()
	local char = ns.chardb
	local notes = type(char) == "table" and char.renderNotes
	if not notes then return end
	if InCombatLockdown() then
		if not waiting then
			waiting = ns.TimedFrame("Plates/PlateWithin.lua")
			waiting:SetScript("OnEvent", function(self)
				self:UnregisterAllEvents()
				W.PutBackRender()
			end)
		end
		waiting:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	char.renderNotes = nil
	local boost = notes.boost
	if boost and ns.db.graphicsPlusPlateDistance == boost.ours then
		ns.db.graphicsPlusPlateDistance = boost.before or nil
	end
	for _, cvar in pairs(W.RENDER) do
		local note = notes[cvar]
		if note then
			-- (Held by Graphics Boost: ours is what it would put back, so yours goes there.)
			local held = char.graphicsPlusSaved
			if held and held[cvar] ~= nil then
				if tonumber(held[cvar]) == note.ours then held[cvar] = tostring(note.before) end
			elseif note.before and W.GetRender(cvar) == note.ours then
				WriteRender(cvar, note.before)
			end
		end
	end
	if boost and ns.ApplyGraphicsPlus then ns.ApplyGraphicsPlus() end
end
