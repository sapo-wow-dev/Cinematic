-- Cinematic: Blackthornes Farmer (WoW Forever), a farming helper. Its lights
-- over herbs, ore and loot need the game's nameplate for whatever the interact
-- key picks, so over a body or an object it makes that plate's bar and level
-- see-through, and later puts back the alpha they had.
--
-- We fade the same parts and put back theirs too (Plates/PlateParts.lua's
-- Fade). Each reads the alpha before hiding: read while the other had the part
-- at 0, 0 is what goes back. The game never sets these parts' alpha itself and
-- hands a plate's frame on to the next mob, so a living mob was left with its
-- name and no bar till a /reload (a player's report, 2026-12-28; every order of
-- the two: Tools/offline/farmerplates.lua).
--
-- So, twice a second: a living enemy's part at 0 that we aren't hiding goes
-- back to full, and one we took for see-through (its own alpha read as 0) is
-- known as full again. Farmer never hides a living enemy's, and bodies and
-- objects are left to it.
-- Its windows and its counts beside nameplates have no rows here.
local _, ns = ...
local L = ns.L

local ADDON = "Blackthornes_Farmer"
local EVERY = 0.5

-- Advanced Frames page (no columns: only its nameplates are looked after).
table.insert(ns.ADDON_NOTES, {
	addon = ADDON, label = "Blackthornes Farmer",
	works = L["Follows the Nameplates page"],
	about = L["Blackthornes Farmer hides health bars over bodies and objects. Cinematic brings them back on living enemies."],
})

-- The parts both hide. (Not the threat glows: the game fades those itself, and
-- 0 is where they rest.)
local PARTS = { "HealthBarsContainer", "CastBarsContainer", "PlayerLevelDiffFrame", "LevelFrame", "RaidTargetFrame",
	"ClassificationFrame", "WidgetContainer" }

local farmer = { fixed = 0, off = false } -- (off: Dev's before / after)
ns.farmerPlates = farmer

local function LivingEnemy(unit)
	return unit and ns.Flag(UnitCanAttack("player", unit)) and not ns.Flag(UnitIsDead(unit)) or false
end

-- One plate's parts put right. (Its unit asked about only with a part at 0.)
local function Mend(plate)
	local unitFrame = plate.UnitFrame
	if type(unitFrame) ~= "table" or not ns.Reachable(plate) or not ns.Reachable(unitFrame) then return end
	local kept = ns.platePartsKept
	local held, own = kept.held, kept.own
	local living, again
	for i = 1, #PARTS do
		local part = unitFrame[PARTS[i]]
		if type(part) == "table" and part.GetAlpha and ns.Reachable(part) then
			local ours = held[part] ~= nil
			local stuck
			if ours then
				stuck = own[part] == 0
			else
				local alpha = part:GetAlpha()
				stuck = not (issecretvalue and issecretvalue(alpha)) and alpha == 0
			end
			if stuck then
				if living == nil then living = LivingEnemy(unitFrame.unit) end
				if not living then return end
				if ours then
					own[part], again = 1, true
				else
					part:SetAlpha(1)
				end
				farmer.fixed = farmer.fixed + 1
			end
		end
	end
	if again then ns.ApplyPlateNow(plate) end -- (ours at its own level of full)
end

function farmer.Look()
	if farmer.off then return end
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do Mend(plate) end
end

ns.WhenAddonLoads(ADDON, function()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	ns.FeatureLoop(CreateFrame("Frame"), farmer.Look, function() return true end, EVERY)
end)
