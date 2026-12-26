-- Cinematic: other addons' quest marks on the game's nameplates, put where
-- ours would go (PlateParts' RefreshQuestIcon) where only the name shows. Left
-- where the addon puts them, they stay beside a bar that's gone. (Not
-- Questie's: a frame on the plate itself, in PlateParts.)
--
-- An addon is one entry here (ns.plateQuestMarks.Start, once it's loaded):
--   setting   its switch (Addon Support)
--   find      fn(unitFrame): its mark on that unit frame, or nil
--   place     fn(unitFrame), if it can be called: the addon puts its mark on its
--             own spot (asked once, as it's found, so we know where that is)
--   floats    true: the mark moves onto a frame of ours on the plate, so it
--             stays up with the plate faded out, on our spot all along. Else
--             it's moved only while we show the name alone, fading with it;
--             with the bar there it's on the addon's own spot, by its settings.
-- The addon anchors its mark again as it updates: its SetPoint is hooked, and
-- the mark put back on ours. With our own mark up, theirs is see-through.
--
-- Cost: nothing with none of these addons in (.up false: the callers' check).
-- With one: a look at each plate without its mark twice a second, no garbage.
local _, ns = ...

local WEAK = { __mode = "k" }
local Marks = { up = false }
ns.plateQuestMarks = Marks

local active = {} -- the loaded addons' entries
local holders = setmetatable({}, WEAK) -- [plate] = our frame for a mark that floats

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end

-- (Can't be read: counts as shown.)
local function Shown(mark)
	local shown = mark:IsShown()
	return not Known(shown) or shown and true or false
end

function Marks.Start(entry)
	entry.held = setmetatable({}, WEAK)  -- [plate] = its mark there
	entry.marks = setmetatable({}, WEAK) -- [unit frame] = its mark (made once, kept by the addon)
	active[#active + 1] = entry
	Marks.up = true
end

local function Repin(mark)
	local on = mark.cineOn
	if not on then return end
	mark.cinePinning = true
	mark:ClearAllPoints()
	mark:SetPoint("CENTER", on, "CENTER")
	mark.cinePinning = nil
end

-- (The addon's own spot, kept to give it back. One table a mark, reused.)
local function OnSetPoint(self, ...)
	if self.cinePinning then return end
	local theirs = self.cineTheirs or {}
	self.cineTheirs = theirs
	theirs.n = select("#", ...)
	theirs[1], theirs[2], theirs[3], theirs[4], theirs[5] = ...
	Repin(self)
end
-- Shown on a plate we hold it on: placed at once, not at the next look.
local function OnShown(self)
	local plate = self.cinePlate
	if plate and Shown(self) then ns.RefreshPlateQuestMark(plate) end
end

-- Off our spot, on the addon's own.
local function Unpin(entry, mark)
	local home = mark.cineHome
	if mark.cineOn then
		mark.cineOn = nil
		mark.cinePinning = true
		mark:ClearAllPoints()
		local theirs = mark.cineTheirs
		if theirs then
			mark:SetPoint(unpack(theirs, 1, theirs.n))
		elseif home then
			-- (Not anchored since we took it: about where it goes to start with.)
			local bar = home.HealthBarsContainer or home
			if entry.floats then
				mark:SetPoint("LEFT", bar, "RIGHT", 2, 0)
			else
				mark:SetPoint("CENTER", bar, "LEFT", -8, 0)
			end
		end
		mark.cinePinning = nil
	end
end

-- Back as the addon had it, on the unit frame it was made for (the game hands
-- a plate's unit frame on to another plate, so never by the plate's own now).
local function Release(entry, plate)
	local mark = entry.held[plate]
	if not mark then return end
	entry.held[plate] = nil
	mark.cinePlate = nil
	local home = mark.cineHome
	if entry.floats and home and mark:GetParent() ~= home then
		mark:SetParent(home)
	end
	if mark.cineAlpha then
		mark.cineAlpha = nil
		mark:SetAlpha(1)
	end
	Unpin(entry, mark)
end

-- Looks for the addons' marks on a plate; true when there's a new one.
function Marks.Find(plate)
	if not plate or not ns.Reachable(plate) then return false end
	local unitFrame = plate.UnitFrame
	if not unitFrame or not ns.Reachable(unitFrame) then return false end
	local new = false
	for _, entry in ipairs(active) do
		if not entry.held[plate] and ns.Setting(entry.setting) ~= false then
			local mark = entry.marks[unitFrame] or entry.find(unitFrame)
			if mark then
				entry.marks[unitFrame] = mark
				if not mark.cineHooked then
					mark.cineHooked = true
					mark.cineHome = unitFrame
					ns.TimedHook("Plates/PlateQuestMarks.lua", mark, "SetPoint", OnSetPoint)
					ns.TimedHook("Plates/PlateQuestMarks.lua", mark, "Show", OnShown)
					ns.TimedHook("Plates/PlateQuestMarks.lua", mark, "SetShown", OnShown)
					if entry.place then pcall(entry.place, unitFrame) end
				end
				-- (Still held for the plate this unit frame was on: let go of there first.)
				if mark.cinePlate and mark.cinePlate ~= plate then Release(entry, mark.cinePlate) end
				mark.cinePlate = plate
				entry.held[plate] = mark
				new = true
			end
		end
	end
	return new
end

-- Whether a plate has a mark we hold.
function Marks.Held(plate)
	for _, entry in ipairs(active) do
		if entry.held[plate] then return true end
	end
	return false
end

-- Whether a held mark shows on the plate now, and whether one that does
-- floats. One whose switch went off, or that another unit frame took along,
-- is let go of.
function Marks.Showing(plate)
	local showing, floats = false, false
	for _, entry in ipairs(active) do
		local mark = entry.held[plate]
		if mark then
			if ns.Setting(entry.setting) == false or entry.marks[plate.UnitFrame or false] ~= mark then
				Release(entry, plate)
			elseif Shown(mark) then
				showing = true
				floats = floats or entry.floats or false
			end
		end
	end
	return showing, floats
end

-- The plate's marks onto our spot (icon). under: ours shows there. share: how
-- much of the plate, or of its name alone, shows. Two addons' marks on one
-- plate: the first one shows. onName: only the name shows.
function Marks.Pin(plate, icon, under, share, onName)
	for _, entry in ipairs(active) do
		local mark = entry.held[plate]
		if mark and Shown(mark) then
			if entry.floats then
				local holder = holders[plate]
				if not holder then
					holder = CreateFrame("Frame", nil, plate)
					holder:SetSize(1, 1)
					holder:SetPoint("CENTER")
					holder:SetFrameStrata("HIGH")
					holders[plate] = holder
				end
				if mark:GetParent() ~= holder then mark:SetParent(holder) end
			end
			local alpha = under and 0 or entry.floats and 1 or share
			if mark.cineAlpha ~= alpha then
				mark.cineAlpha = alpha
				mark:SetAlpha(alpha)
			end
			if not (entry.floats or onName) then
				Unpin(entry, mark)
			elseif mark.cineOn ~= icon then
				mark.cineOn = icon
				Repin(mark)
			end
			under = true
		end
	end
end

-- The plate's fade changed (Effects' SetPlateAlpha): a floating mark slides
-- with it, from over the unit (faded out) to left of the bar (shown). One that
-- fades with the plate stays where it is.
function Marks.PlateFaded(plate, alpha)
	for _, entry in ipairs(active) do
		local mark = entry.floats and entry.held[plate]
		if mark and mark.cinePlateAlpha ~= alpha then
			mark.cinePlateAlpha = alpha
			ns.RefreshPlateQuestMark(plate)
			return
		end
	end
end

-- The plate's gone: its marks go back to the unit frame they're for, which
-- the game may already have given another plate.
function Marks.Gone(plate)
	for _, entry in ipairs(active) do Release(entry, plate) end
end

-- An addon's mark on a plate, by its switch (for the debug lines and tests).
function Marks.Of(setting, plate)
	for _, entry in ipairs(active) do
		if entry.setting == setting then return entry.held[plate] end
	end
end

-- EnhanceQoL's quest "!" (its Nameplates' Show quest icons): a texture on the
-- unit frame, right of the bar, in a table of its own: found by its picture
-- and its .progress text. (The regions as arguments, no table made; looked
-- through only when the unit frame has more or fewer than the last time.)
do
	local counts = setmetatable({}, WEAK) -- [unit frame] = regions at the last look
	local function Pick(...)
		for i = 1, select("#", ...) do
			local region = select(i, ...)
			if region.GetAtlas and rawget(region, "progress") then
				local ok, atlas = pcall(region.GetAtlas, region)
				if ok and Known(atlas) and atlas == "QuestNormal" then return region end
			end
		end
	end
	local entry = { setting = "eqolMoveIcons", floats = true, find = function(unitFrame)
		local count = unitFrame:GetNumRegions()
		if Known(count) and type(count) == "number" then
			if counts[unitFrame] == count then return nil end
			counts[unitFrame] = count
		end
		return Pick(unitFrame:GetRegions())
	end }
	-- (Once, as you're in: PlateParts' loop.)
	function Marks.AskEnhanceQoL()
		Marks.asked = true
		if ns.AddOnLoaded("EnhanceQoL") then Marks.Start(entry) end
	end
end
