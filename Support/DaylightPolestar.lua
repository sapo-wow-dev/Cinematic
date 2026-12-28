-- Cinematic: Daylight Polestar, a DaylightUI plugin (WoW Forever) that puts
-- Polestar's guide window on DaylightUI's quest tracker, over or under the quest
-- list, in a box of its own with the tracker's header (DaylightPolestarGuide).
--
-- The box is the guide's, so it fades with the Polestar guide row
-- (Support/Polestar.lua), which follows the Quest tracker row until it's set: a
-- player can keep the guide up while the quest list goes. Not on a row of its
-- own: Polestar's guide window sits inside it, and a second row would hide that
-- whatever its own said (a player, 2026-12-28: our Add refused the box for that,
-- and said so only in the chat). Taken off the tracker, the guide window is on
-- the same row by its own name.
--
-- DaylightUI's fade sets the box's alpha (its area "Quests.tracker.polestar"):
-- hooked, as that row's frames are, so ours is on top of its own. The flyout with
-- Polestar's buttons and its tab have no name and hang from UIParent; the plugin
-- gives them the box's alpha each time it draws them (5 times a second), so they
-- go and come back with it. The tab still takes the mouse while hidden, so it
-- stands in for the box there: the mouse on it brings the box back. Polestar's own
-- buttons in the flyout stay on their own rows.
--
-- Left alone: its flyout hint (DaylightPolestarFlyoutHint), a card shown once,
-- with a button the player answers.
local _, ns = ...
local L = ns.L

for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.key == "plsGuide" then table.insert(known.names, "DaylightPolestarGuide") end
end

table.insert(ns.ADDON_NOTES, {
	addon = "DaylightPolestar", label = "Daylight Polestar",
	works = L["Follows the Polestar guide row"],
	about = L["Its box on DaylightUI's tracker fades with the Polestar guide row."],
})

-- DaylightUI's fade writes the box's alpha every frame while it eases. A row's frame
-- set more than 30 times a second is let be for 5 s (ns.NoteAddonFight,
-- Conflicts.lua): the hidden box came back each time that fade moved (run q8a5c,
-- 2026-12-28). So the row is never let be, only with this plugin on.
ns.WhenAddonLoads("DaylightPolestar", function()
	ns.LeaveAlone({ "DaylightPolestarFlyoutHint" })
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.key == "plsGuide" then known.noBackoff = true end
	end
end)

-- The flyout's tab: a button on UIParent, 17 by 34, its chevron in .icon. Made as
-- the plugin starts, so looked for once its box is there, 20 scans at most: one walk
-- of UIParent's children each (a table of them), then never again.
local TAB_WIDTH, TAB_HEIGHT, LOOKS = 17, 34, 20
local function IsTab(frame)
	if not ns.Reachable(frame) or frame:GetObjectType() ~= "Button" or frame:GetName() or type(frame.icon) ~= "table" then
		return false
	end
	local width, height = frame:GetSize()
	if issecretvalue and (issecretvalue(width) or issecretvalue(height)) then return false end
	return math.abs(width - TAB_WIDTH) < 0.5 and math.abs(height - TAB_HEIGHT) < 0.5
end
ns.WhenAddonLoads("DaylightPolestar", function()
	local looks = 0
	ns.AddScanner(function()
		local box = looks < LOOKS and _G.DaylightPolestarGuide
		if not box then return end
		looks = looks + 1
		for _, frame in ipairs({ UIParent:GetChildren() }) do
			if IsTab(frame) then
				looks = LOOKS
				ns.hoverStandIn[frame] = box
				ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1
				return
			end
		end
	end)
end)
