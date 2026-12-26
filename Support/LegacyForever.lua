-- Cinematic: Legacy Forever, a Forever-only addon that lists the Legacy
-- challenges a player ticked in a "Legacy" section under the quest tracker.
--
-- Where its section lives: not in the game's ObjectiveTrackerFrame. Its
-- library (ForeverCore, also in ShortestPathForever) moves every section it
-- makes into one column of its own, ForeverTrackerCompanion, a child of
-- UIParent that it places by screen position under (or beside) whatever quest
-- tracker is up (the game's, Questie's, EllesmereUI's or FlareUI's). The
-- Quest tracker row's frames never reach it, so by itself it stayed up, under
-- an invisible tracker, when the row faded.
--
-- So the column is a row of its own on the Addons page. Until set it takes
-- the Quest tracker row's ticks (follows), as the other quest windows do.
-- The column never sets its own alpha, so ours is the only one: no hook.
--
-- It reads the game's tracker (shown or not, and its scale: below 0.05 it
-- counts the tracker as parked away) to know where to sit. Our fade only
-- changes alpha, never shown or scale, so the column stays put with the
-- tracker faded. Nothing of its code is copied: only its frame's name.
local _, ns = ...
local L = ns.L

table.insert(ns.ADDON_FRAMES, {
	key = "legacyTracker", addon = "LegacyForever", suite = "LegacyForever",
	label = "Legacy Forever tracker", short = "Legacy Forever tracker",
	about = L["its Legacy section under the objective tracker"],
	names = { "ForeverTrackerCompanion" }, follows = "quests",
})

-- Its other parts are the world map's: the zone's completion button, its
-- count badge, the area shading and outlines, all children of WorldMapFrame.
-- The map is a window the player opens, shown or not by the game, not HUD, so
-- it's left alone (the addon kit's run qf79c, 2026-12-23, called four of them
-- NOT COVERED with the map open though its tracker row hid and came back).
ns.WhenAddonLoads("LegacyForever", function()
	ns.LeaveAlone({ "WorldMapFrame" })
end)
