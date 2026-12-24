-- Cinematic: Forever 3D Portraits (ForeverFaces), a WoW Forever addon that puts a
-- 3D model of the unit in place of the flat portrait on the game's unit frames.
--
-- Where its parts live: its models are unnamed PlayerModel frames, made inside the
-- game's own unit frames (in the portrait's parent, PlayerFrame.PlayerFrameContainer
-- and its like), so there is no frame of its own to give a row and the page's scan
-- finds nothing to list. They fade with the game's rows, which is the Game Frames
-- page, once the model takes its frame's alpha: a model doesn't take its parents'
-- alpha (a player, 2026-12-24: the portraits stayed up round faded unit frames; runs
-- q14bc, q5c00 and q980f: our SetAlpha steps on PlayerFrame never reached the model,
-- and the addon writes no alpha to it).
--
-- That is PortraitModels.lua's, for every addon's 3D portraits: it finds models in the
-- game's unit frames with each scan and writes their frame's alpha onto them
-- (ns.FollowModelAlpha). Nothing to do here but say so and leave its settings window.
-- Nothing of its code is copied: only its frame's name.
local _, ns = ...
local L = ns.L

table.insert(ns.ADDON_NOTES, {
	addon = "ForeverFaces", label = "Forever 3D Portraits",
	works = L["Follows your unit frames"],
	about = L["Its 3D portraits fade and come back with the unit frame they're on."],
})

-- Its settings window, opened by /ff: a window the player opens, not HUD.
ns.WhenAddonLoads("ForeverFaces", function()
	ns.LeaveAlone({ "ForeverFacesWindow" })
end)
