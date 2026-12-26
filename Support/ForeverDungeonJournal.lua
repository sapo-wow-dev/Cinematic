-- Cinematic: DungeonJournal (folder ForeverDungeonJournal, WoW Forever), a
-- boss, loot and quest journal. On screen during play it has its quest tracker
-- windows (one per tracked dungeon: ForeverDungeonJournalQuestTracker, then
-- ...2, ...3, each made as it's first needed), a run tracker in dungeons and a
-- waypoint arrow: a row each. The trackers follow the Quest tracker row till
-- set (a player saw the first window hidden and the others not, 2026-12-19);
-- the arrow sets its own alpha, so it's followed. Its journal, map, menus and
-- popups are opened by the player or pop up to be read: left alone.
local _, ns = ...
local L = ns.L

local ADDON = "ForeverDungeonJournal"

for _, known in ipairs({
	{ key = "djQuests", label = "DungeonJournal objective trackers", about = L["its dungeon objective tracker windows"],
		names = { "ForeverDungeonJournalQuestTracker" }, patterns = { "^ForeverDungeonJournalQuestTracker%d+$" },
		follows = "quests" },
	{ key = "djRun", label = "DungeonJournal run tracker", about = L["its dungeon run tracker"],
		names = { "ForeverDungeonJournalRunTracker" }, follows = "quests" },
	{ key = "djArrow", label = "DungeonJournal arrow", about = L["its waypoint arrow"],
		names = { "ForeverDungeonJournalArrow" }, hookAlpha = true },
}) do
	known.addon, known.suite, known.short = ADDON, "DungeonJournal", known.label
	table.insert(ns.ADDON_FRAMES, known)
end

-- The run tracker's click buttons (target a boss or a rare) sit on UIParent
-- over its portraits: they stand in for the tracker, or the mouse on one
-- would count as off it and fade it (as Questie's title button did). Made as
-- first needed, so looked for each scan. Cost: a table read and a compare per
-- button there is, two reads when there's none; no garbage.
local RUN = ADDON .. "RunTracker"
local buttons = {}
for i = 1, 20 do
	buttons[i] = { ADDON .. "BossTarget" .. i, ADDON .. "RareTarget" .. i }
end

ns.WhenAddonLoads(ADDON, function()
	ns.AddScanner(function()
		local tracker = _G[RUN]
		if not tracker then return end
		for kind = 1, 2 do
			for i = 1, #buttons do
				local button = _G[buttons[i][kind]]
				if not button then break end
				if ns.hoverStandIn[button] ~= tracker then
					ns.hoverStandIn[button] = tracker
					ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1
				end
			end
		end
	end)
end)
