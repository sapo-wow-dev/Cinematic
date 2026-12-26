-- Cinematic: BetterBlizzPlates ("BBP"), which restyles the game's own
-- nameplates and adds to them. What it adds sits on the game's unit frame, so
-- a plate fading takes it along with nothing done here.
--
-- Its Quest Indicator (off to start with: a "?" on someone to hand a quest in
-- to, a "!" on a quest mob) is held beside the health bar, so with only the
-- name kept up it stayed there at full, beside no bar (a player's report,
-- 2026-12-26). It goes where our own quest mark would then, and back
-- on BBP's own spot as the bar comes in (Plates/PlateQuestMarks.lua).
local _, ns = ...
local L = ns.L

-- Advanced Frames page (no columns: its parts follow the Nameplates page).
table.insert(ns.ADDON_NOTES, {
	addon = "BetterBlizzPlates", label = "Better Blizz Plates",
	works = L["Follows the Nameplates page"],
	about = L["Better Blizz Plates' additions fade in CineMode with their nameplates, and its quest icons go beside the name when only the name shows."],
})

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
end)
