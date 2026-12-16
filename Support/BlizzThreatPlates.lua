-- Cinematic: BlizzThreatPlates-Forever ("BTP"), threat and extras on the
-- game's own nameplates. (Not Threat Plates: Support/ThreatPlates.lua.)
--
-- Fade. The game's unit frame stays the plate's, faded as usual. But its
-- parts sit on the game plate beside that frame, which a fade of the frame
-- misses: the Target of Target name stayed over everyone in CineMode (a
-- player's report, 2026-12-12). So each part takes the plate's fade itself:
--   the Target of Target name, its own styles' bar (with their name, cast
--   bar and auras), the combo points, the threat numbers, the quest icons,
--   the guild name and health bar of friendly players shown as names only.
-- They go with the bar, not the name: a plate kept up for its name alone
-- shows none of them (bodyAlpha, ns.AddPlateAlpha). Its own styles' name is
-- part of their bar, so it goes too.
--
-- Finding them. They have no names and most sit in its private tables, some
-- made long after the plate came (Target of Target: at the unit's first
-- target). Each goes through one of its own methods as it's made, which is
-- where we meet it, once. From then on its SetParent tells which plate it's
-- on: nothing looks over a plate's children.
local _, ns = ...
local L = ns.L

local ADDON = "BlizzThreatPlates-Forever"

-- Advanced Frames page (no columns: its parts follow the Nameplates page).
table.insert(ns.ADDON_NOTES, {
	addon = ADDON, label = "BlizzThreatPlates",
	works = L["Follows the Nameplates page"],
	about = L["BlizzThreatPlates' threat numbers, target names and quest icons fade in CineMode with their nameplates."],
})

local LABEL = "BlizzThreatPlates part alpha"
local WEAK = { __mode = "k" }

local shares = setmetatable({}, WEAK)  -- [plate] = its bar's alpha, nil at full
local parts = setmetatable({}, WEAK)   -- [plate] = { [part] = true }
local plateOf = setmetatable({}, WEAK) -- [part] = the plate it's on
local met = setmetatable({}, WEAK)     -- [part] = true: its SetParent followed

-- The part is on this plate now (nil: on none, left at its own alpha).
local function Put(part, plate)
	local was = plateOf[part]
	if was == plate then return end
	if was and parts[was] then parts[was][part] = nil end
	plateOf[part] = plate
	if plate then
		local list = parts[plate]
		if not list then
			list = setmetatable({}, WEAK)
			parts[plate] = list
		end
		list[part] = true
	end
	ns.SetPlateFrameAlpha(part, plate and shares[plate], LABEL)
end

-- The game plate a part sits straight on, or nil. (A text inside a part gets
-- the part's fade already.)
local function PlateUnder(part)
	local parent = part:GetParent()
	if type(parent) == "table" and ns.Reachable(parent) and parent.UnitFrame ~= nil then return parent end
end

-- From its methods, up to 10 times a second a plate: one look in a table for
-- a part we've met.
local function Meet(_, part)
	if met[part] or type(part) ~= "table" or not ns.Reachable(part) then return end
	local plate = PlateUnder(part)
	if not plate then return end
	met[part] = true
	hooksecurefunc(part, "SetParent", function(self)
		Put(self, PlateUnder(self))
	end)
	Put(part, plate)
end

local function SetPlateAlpha(plate, alpha, bodyAlpha)
	local share = bodyAlpha or alpha
	if share and share >= 1 then share = nil end
	if shares[plate] == share then return end
	shares[plate] = share
	local list = parts[plate]
	if not list then return end
	for part in pairs(list) do
		ns.SetPlateFrameAlpha(part, share, LABEL)
	end
end

ns.WhenAddonLoads(ADDON, function()
	local btp = _G.ForeverNameplates
	if type(btp) ~= "table" then return end
	ns.AddPlateAlpha(SetPlateAlpha, true)
	local function Follow(method, fn)
		if type(btp[method]) == "function" then
			hooksecurefunc(btp, method, ns.Profiled("BlizzThreatPlates parts", fn))
		end
	end
	-- Target of Target, its own styles' bar, combo points, quest icons.
	Follow("ApplyNameplatePresentationScale", Meet)
	-- The guild name and health bar under friendly names.
	Follow("ApplyNameplatePresentationAlpha", Meet)
	-- The threat percentages.
	Follow("ApplyThreatDisplayPriority", Meet)
	-- The dungeon quest icon: the picture's frame, made with it.
	Follow("SetQuestObjectiveIcon", function(self, picture)
		if type(picture) == "table" and ns.Reachable(picture) then Meet(self, picture:GetParent()) end
	end)
	-- The threat number of its Legacy mode: one text for your target, in a
	-- frame on the screen that's only placed by the plate.
	Follow("SetNameplateThreatAttachment", function(_, plate, text, mode, visible)
		if mode ~= "differential" or type(text) ~= "table" or not ns.Reachable(text) then return end
		local holder = text:GetParent()
		if type(holder) ~= "table" or not ns.Reachable(holder) then return end
		if visible then
			Put(holder, plate)
		elseif plateOf[holder] == plate then
			Put(holder, nil)
		end
	end)
end)
