-- A nameplate you can't see takes no clicks (a player's wish, 2026-12-20: hidden
-- plates were in the way of the auction house in a city). The game lets an
-- addon clear a plate's hit area out of combat (run qbea9) but not read it, so
-- it's given back by the game's own UpdateHitTestArea. The states and why:
-- Tools/tests/plate-click.md. In a fight nothing can be changed: every plate
-- is given back as it starts and left alone till it ends.
local _, ns = ...

local Clicks = {}
ns.PlateClicks = Clicks

-- [plate] = Effects' last word on it: the whole plate's alpha and the shares of
-- its body, name and raid mark; how much of it showed then; and (off) its hit
-- area cleared by us. All forgotten as the plate is removed: the game sets the
-- hit area again for every unit a plate is given (SetUnit, ApplyFrameOptions,
-- UpdateHitTestArea in Blizzard_NamePlates).
local whole, body, name, mark, drawn = {}, {}, {}, {}, {}
local off, falling = {}, {}
local hooked = setmetatable({}, { __mode = "k" })
local fighting = false
-- A fall that stops above nothing (a faint floor) is a plate you can see: given
-- back once it has stood still this long.
local SETTLE = 0.3
local armed = false

local function Give(plate)
	if not off[plate] then return end
	local frame = plate.UnitFrame
	local options = _G.NamePlateSetupOptions
	if not (frame and frame.UpdateHitTestArea and options) then return end
	-- (Off first: the hook below runs inside this call.)
	off[plate] = nil
	if not pcall(frame.UpdateHitTestArea, frame, options) then off[plate] = true end
end

local function Clear(plate)
	if not (plate.CanChangeHitTestPoints and plate:CanChangeHitTestPoints()) then return false end
	return pcall(plate.ClearAllHitTestPoints, plate)
end

-- The game setting a cleared plate's hit area again (a setup, a setting of
-- its): cleared again.
local function Hook(frame)
	if hooked[frame] or not frame.UpdateHitTestArea then return end
	hooked[frame] = true
	hooksecurefunc(frame, "UpdateHitTestArea", function(self)
		local plate = self.GetNamePlateFrame and self:GetNamePlateFrame()
		if plate and off[plate] and not fighting and not InCombatLockdown() then Clear(plate) end
	end)
end

local function Take(plate)
	if off[plate] or fighting or InCombatLockdown() or not ns.Reachable(plate) then return end
	local frame = plate.UnitFrame
	if not frame then return end
	-- (Another nameplate addon's plates are its own. The Mouseover rows need
	-- the plate under the mouse; your own plate is no click target of ours.)
	if ns.addonPlateAlpha or ns.addonPlateHidden then return end
	if ns.plates and (ns.plates.HoverWanted() or ns.plates.HoverNameWanted()) then return end
	if plate == C_NamePlate.GetNamePlateForUnit("player") then return end
	local unit = plate.namePlateUnitToken or frame.unit
	if unit and ns.HealVisionPlateUnit and ns.HealVisionPlateUnit(unit) then return end
	Hook(frame)
	if Clear(plate) then off[plate] = true end
end

local function Settle()
	armed = false
	local now, left = GetTime(), false
	for plate, at in pairs(falling) do
		if now - at >= SETTLE then
			falling[plate] = nil
			if (drawn[plate] or 0) > 0 then Give(plate) end
		else
			left = true
		end
	end
	if left then
		armed = true
		C_Timer.After(SETTLE, Settle)
	end
end

local function Shows(plate)
	local named = name[plate] or 0
	if named > 0 and ns.PlateSightOf then named = named * ns.PlateSightOf(plate) end
	return (whole[plate] or 1) * math.max(body[plate] or 1, named, mark[plate] or 0)
end

-- What a plate takes up in the game's stacking (Forever: nameplateStackingTypes), which goes by all that is shown on
-- it, see-through or not (rule forever.plate.stacking-measures-all). A plate we fade to nothing still pushed the ones
-- you see, ~50 px, all at once as a fight starts and the sleeping ones are shown again (PlateSleep.WakeAll); and Quest
-- Sense's light lifted plates while it was up. So: with no bar to see, nothing is measured (a hidden box): a name or a
-- quest mark alone stays over its unit, and may overlap another (the user, 2026-12-28: a name alone took its unseen
-- bar's room, so a player's minions' names stood far over them). With the light up, the plate alone. Else the game's
-- own measure, never touched.
-- An addon that sets a box of its own keeps it. Cost: a few compares as a plate fades; a call as its state changes,
-- none for one asleep out of a fight (its frame is hidden: not measured). A small frame a plate, made when first needed.
local Stack = { way = "hidden" } -- (way: "tiny", a 1 px box, and off: the old way: for the test)
ns.PlateStack = Stack
local boxes = setmetatable({}, { __mode = "k" })
local unseen, light, told = {}, {}, {} -- [plate] = true; told: "unseen", "light", nil the game's own measure

local function Box(plate)
	local box = boxes[plate]
	if not box then
		box = CreateFrame("Frame", nil, plate)
		local clear = box:CreateTexture(nil, "BACKGROUND") -- (the game measures what is drawn)
		clear:SetColorTexture(0, 0, 0, 0)
		clear:SetAllPoints()
		boxes[plate] = box
	end
	return box
end

local function Fit(plate)
	local want = not Stack.off and (unseen[plate] and "unseen" or light[plate] and "light") or nil
	local was = told[plate]
	if want == was then return end
	if want and (ns.isRetail or not plate.SetStackingBoundsFrame or ns.addonPlateAlpha or ns.addonPlateHidden
		or ns.AddonUp("BetterBlizzPlates")) then
		want = nil
		if not was then return end
	end
	if want == "unseen" and not was and not fighting and ns.PlateAsleep(plate) then return end
	if not ns.Reachable(plate) then return end
	local frame = plate
	if want then
		frame = Box(plate)
		frame:ClearAllPoints()
		if want == "light" then
			frame:SetAllPoints(plate)
		else
			frame:SetPoint("CENTER", plate, "CENTER")
			frame:SetSize(1, 1)
		end
		frame:SetShown(want == "light" or Stack.way == "tiny")
	end
	if pcall(plate.SetStackingBoundsFrame, plate, frame) then told[plate] = want end
end

function Stack.Seen(plate, seen)
	unseen[plate] = not seen or nil
	Fit(plate)
end
-- Quest Sense's light on its mark, or gone (Visions/QuestMarks.lua).
function Stack.Light(plate, on)
	if not plate then return end
	light[plate] = on or nil
	Fit(plate)
end
function Stack.Told(plate) return told[plate] end -- (tests)

-- On its way in: clicks at once. Nothing showing, or on its way out: through.
local function Decide(plate)
	local now, was = Shows(plate), drawn[plate]
	drawn[plate] = now
	Stack.Seen(plate, (whole[plate] or 1) * (body[plate] or 1) > 0)
	if now <= 0 then
		falling[plate] = nil
		Take(plate)
	elseif was == nil or now > was then
		falling[plate] = nil
		Give(plate)
	elseif now < was then
		if fighting or InCombatLockdown() then return end
		falling[plate] = GetTime()
		Take(plate)
		if not armed then
			armed = true
			C_Timer.After(SETTLE, Settle)
		end
	end
end

-- (For the test, Dev/PlateClickTest.lua.)
function Clicks.Count()
	local n = 0
	for _ in pairs(off) do n = n + 1 end
	return n
end

-- Effects' SetPlateAlphas: a plate shown less than whole.
function Clicks.Update(plate, alpha, bodyShare, nameShare, markShare)
	if not plate then return end
	whole[plate], body[plate], name[plate], mark[plate] = alpha, bodyShare, nameShare, markShare
	if ns.profiling then ns.ProfileRun("Plate clicks", Decide, plate) else Decide(plate) end
end

-- PlateParts: a name faded by distance or walls, or back.
function Clicks.Sight(plate)
	if whole[plate] then Decide(plate) end
end

-- Effects' LetGoOfPlate: shown whole, or left to the game.
function Clicks.Full(plate)
	if not plate then return end
	whole[plate], body[plate], name[plate], mark[plate] = nil, nil, nil, nil
	drawn[plate], falling[plate] = 1, nil
	Stack.Seen(plate, true)
	if off[plate] and not fighting and ns.Reachable(plate) then Give(plate) end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED") -- (just before the lockdown: still free to change)
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
watcher:SetScript("OnEvent", function(_, event, unit)
	if event == "NAME_PLATE_UNIT_REMOVED" then
		local plate = C_NamePlate.GetNamePlateForUnit(unit)
		if plate then
			whole[plate], body[plate], name[plate], mark[plate] = nil, nil, nil, nil
			drawn[plate], falling[plate], off[plate] = nil, nil, nil
			unseen[plate], light[plate] = nil, nil
			Fit(plate) -- (the next unit's: the game's own measure)
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		for plate in pairs(off) do Give(plate) end
		fighting = true
		-- (PlateSleep has just shown the sleeping ones again: out of the measure before they're drawn.)
		for plate in pairs(unseen) do Fit(plate) end
	elseif event == "PLAYER_ENTERING_WORLD" then
		fighting = InCombatLockdown() and true or false
	else
		fighting = false
		for plate in pairs(whole) do
			if Shows(plate) <= 0 then Take(plate) end
		end
	end
end)
