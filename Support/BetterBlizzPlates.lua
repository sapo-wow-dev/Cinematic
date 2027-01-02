-- Cinematic: BetterBlizzPlates ("BBP"), which restyles the game's own
-- nameplates and adds to them. What it adds sits on the game's unit frame, so
-- a plate fading takes it along with nothing done here.
--
-- Its Quest Indicator (off to start with: a "?" on someone to hand a quest in
-- to, a "!" on a quest mob) is held beside the health bar, so with only the
-- name kept up it stayed there at full, beside no bar (a player's report,
-- 2026-12-26). It goes where our own quest mark would then, and back
-- on BBP's own spot as the bar comes in (Plates/PlateQuestMarks.lua).
--
-- Four more of its icons need help too (all off to start with, 2026-12-29):
--   Class Indicator, Party Pointer: they ignore their plate's alpha, so they
--     stayed up over a plate that's gone. They get the bar's own share here.
--   Target Indicator, Friend/Guildie: on the plate, not its bar, so with only
--     the name up they stayed where the bar or the game's hidden name is. They
--     go on the name you see, at the side picked in BBP, and back with the bar.
--
-- BBP turns the game's debuffs on a nameplate off and draws its own, so Range
-- Vision's distance and icons over the bar lay on them (a player, 2027-01-02,
-- B358): ns.PlateOwnDebuffs says where they are (Visions/RangeMarks.lua).
-- Cost: only with BBP in, as a plate's fade moves or BBP draws one of them; a
-- few field reads a plate, a call only for what changed, no garbage.
local _, ns = ...
local L = ns.L

-- Advanced Frames page (no columns: its parts follow the Nameplates page).
table.insert(ns.ADDON_NOTES, {
	addon = "BetterBlizzPlates", label = "Better Blizz Plates",
	works = L["Follows the Nameplates page"],
	about = L["Better Blizz Plates' additions fade in CineMode with their nameplates, and its quest, target and friend icons go beside the name when only the name shows."],
})

-- [its icon] = { alpha = BBP's own for it, set = the one we gave it, on = the
-- text it's held on, n and 1-5 = where BBP last anchored it }
local icons = setmetatable({}, { __mode = "k" })
local busy = false -- (our own SetAlpha or SetPoint, not BBP's)
local FILE = "Support/BetterBlizzPlates.lua"

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end

local function GiveAlpha(icon, info, share)
	info.share = share
	local alpha = info.alpha * share
	if info.set == alpha then return end
	info.set = alpha
	busy = true
	icon:SetAlpha(alpha)
	busy = false
end
local function OnSetAlpha(icon, alpha)
	local info = icons[icon]
	if busy or not info or not Known(alpha) or type(alpha) ~= "number" then return end
	info.alpha, info.set = alpha, alpha
	GiveAlpha(icon, info, info.share or 1)
end

-- On the text you see, at the side BBP has it, a little off its words (beside
-- them, BBP's own gap by a name is in its numbers already: onName). Over or
-- under them too: our text's box is tight, and the arrow, held by its middle,
-- stood in the letters (run q96f8's shot).
local function Anchor(icon, info)
	local text = info.on
	busy = true
	icon:ClearAllPoints()
	if text then
		local side, x, y = info[3], info[4] or 0, info[5] or 0
		local gap = info.onName and 0 or 4
		if side:find("LEFT", 1, true) then x = x - gap elseif side:find("RIGHT", 1, true) then x = x + gap end
		if side:find("TOP", 1, true) then y = y + 6 elseif side:find("BOTTOM", 1, true) then y = y - 6 end
		icon:SetPoint(info[1], text, side, x, y)
	else
		icon:SetPoint(unpack(info, 1, info.n))
	end
	busy = false
end
local function OnSetPoint(icon, ...)
	local info = icons[icon]
	if busy or not info then return end
	info.n = select("#", ...)
	info[1], info[2], info[3], info[4], info[5] = ...
	if info.on then Anchor(icon, info) end
end

local function Fade(icon, share)
	if not icon then return end
	local info = icons[icon]
	if not info then
		local alpha = icon:GetAlpha()
		info = { alpha = Known(alpha) and alpha or 1 }
		icons[icon] = info
		ns.TimedHook(FILE, icon, "SetAlpha", OnSetAlpha)
	end
	GiveAlpha(icon, info, share)
end

-- again: has BBP anchor it anew, so we know where it goes (a plate's parts
-- can't be asked on WoW Forever).
local function Move(unitFrame, icon, text, share, onName, again)
	if not icon then return end
	local info = icons[icon]
	if not info then
		info = { alpha = 1 }
		icons[icon] = info
		ns.TimedHook(FILE, icon, "SetPoint", OnSetPoint)
		again(unitFrame)
	end
	GiveAlpha(icon, info, share)
	if type(info[3]) ~= "string" then text = nil end -- (not anchored yet)
	if info.on ~= text or (text and info.onName ~= onName) then
		info.on, info.onName = text, onName
		if info.n then Anchor(icon, info) end
	end
end

local function TargetAgain(unitFrame)
	unitFrame.targetIndicator.bbpOnName = nil -- (else BBP leaves it where it is)
	_G.BBP.PlaceTargetIndicator(unitFrame)
end
local function FriendAgain(unitFrame) _G.BBP.PositionFriendIndicator(unitFrame) end

local function Refresh(plate)
	if not plate or not ns.Reachable(plate) then return end
	local unitFrame = plate.UnitFrame
	if not unitFrame or not ns.Reachable(unitFrame) then return end
	local class, pointer = rawget(unitFrame, "classIndicator"), rawget(unitFrame, "partyPointer")
	local target, friend = rawget(unitFrame, "targetIndicator"), rawget(unitFrame, "friendIndicator")
	if not (class or pointer or target or friend) then return end
	local body, share, text = ns.PlateExtraShares(plate)
	local bar = body * (unitFrame.cinematicAlpha or 1)
	Fade(class, bar)
	Fade(pointer, bar)
	if ns.Setting("bbpMoveIcons") == false then share, text = 1, nil end
	if target then
		local onName = target.bbpOnName and true or false
		Move(unitFrame, target, text, share, onName, TargetAgain)
		Move(unitFrame, rawget(unitFrame, "targetIndicatorMirror"), text, share, onName, TargetAgain)
	end
	Move(unitFrame, friend, text, share, false, FriendAgain)
end

-- (BBP drew one: made just now, or for the plate's new unit.)
local function OnDrawn(unitFrame)
	if busy or type(unitFrame) ~= "table" or not ns.Reachable(unitFrame) then return end
	local plate = unitFrame:GetParent()
	if plate and plate.UnitFrame == unitFrame then Refresh(plate) end
end

-- For the tests: where BBP's icon is held (a text or nil), and its share.
function ns.PlateExtraOf(icon)
	local info = icons[icon]
	if info then return info.on, info.set, info.alpha end
end

-- The top row of BBP's own over a plate's bar (its debuffs, or the buffs it
-- stands on them), how high over the bar that row starts with no debuff up,
-- how tall a line of debuffs is, in BBP's units, and how many such lines stand
-- there with one of each up; nil: none, the game's own are there.
local function OwnDebuffs(plate)
	local db, uf = rawget(_G, "BetterBlizzPlatesDB"), plate.UnitFrame
	if not (type(db) == "table" and db.enableNameplateAuraCustomisation and uf and ns.Reachable(uf)) then return nil end
	local set = rawget(uf, "bbpAuraSet")
	local row = set and set.debuffs
	if not (row and row.bbpWanted) then return nil end
	local tall = 0
	for _, group in pairs(row.bbpApplied or {}) do tall = math.max(tall, tonumber(group.cellH) or 0) end
	if tall == 0 then tall = 20 end
	local foot, buffs = tonumber(row.bbpY) or 0, set.buffrow
	if buffs and buffs.bbpWanted and buffs.bbpRelTo == row then return buffs, foot + (tonumber(buffs.bbpY) or 0), tall, 2 end
	return row, foot, tall, 1
end
local function OnBound(_, unitFrame)
	if ns.RangePlateTheirs then ns.RangePlateTheirs(unitFrame) end
end

ns.WhenAddonLoads("BetterBlizzPlates", function()
	ns.plateQuestMarks.Start({
		setting = "bbpMoveIcons",
		-- (Made the first time its option draws the plate.)
		find = function(unitFrame)
			local mark = rawget(unitFrame, "questIndicator")
			return type(mark) == "table" and mark.SetPoint and mark or nil
		end,
		place = function(unitFrame)
			local bbp = rawget(_G, "BBP")
			if type(bbp) == "table" and bbp.PositionQuestIndicator then bbp.PositionQuestIndicator(unitFrame) end
		end,
	})
	local bbp = rawget(_G, "BBP")
	if type(bbp) == "table" and type(bbp.BindNameplateAuras) == "function" then
		ns.PlateOwnDebuffs = OwnDebuffs
		ns.TimedHook(FILE, bbp, "BindNameplateAuras", OnBound)
	end
	if type(bbp) ~= "table" or type(bbp.PlaceTargetIndicator) ~= "function"
		or type(bbp.PositionFriendIndicator) ~= "function" then return end
	ns.RefreshPlateExtras = Refresh
	for _, name in ipairs({ "ClassIndicator", "PartyPointer", "PlaceTargetIndicator", "PositionFriendIndicator" }) do
		if type(bbp[name]) == "function" then ns.TimedHook(FILE, bbp, name, OnDrawn) end
	end
end)
