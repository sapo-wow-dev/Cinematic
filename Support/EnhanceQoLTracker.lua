-- Cinematic: Enhance QoL's Objective Tracker (EnhanceQoLObjectiveTracker).
-- With its categories set to Enhance QoL (not Blizzard, its default) it draws
-- its own tracker (EQOLObjectiveTrackerPanel) and moves the game's quest
-- sections to a hidden container, so the Quest tracker row and "Just that
-- quest" have to reach the panel instead.
--
-- - The panel fades with the Quest tracker row, as the game's tracker does.
-- - Its sections are built as the game's are (each with its blocks by quest),
--   so "Show just that quest" and "Close the gaps" walk them with the same
--   code (ns.QuestFocusWalker); its background and scroll bars fade with the
--   other quests.
-- - Its windows, opened by the player, and its invisible quest item key
--   button: left alone.
-- With a category left on Blizzard the game's tracker keeps it, as ever.
--
-- Read in EnhanceQoL 13.31.0 (2026-12-21). Nothing of its is copied.
local _, ns = ...
ns.TimedFile("Support/EnhanceQoLTracker.lua")
local L = ns.L

local ADDON = "EnhanceQoLObjectiveTracker"
local PANEL = "EQOLObjectiveTrackerPanel"
local SCENARIO_VIEWS = { "EQOLScenarioObjectiveTracker", "EQOLChallengeObjectiveTracker" }
-- Seconds between walks while nothing fades (its quests' text and places
-- change with progress; Close the gaps' copies follow at this pace).
local WALK_EVERY = 0.25

table.insert(ns.ADDON_NOTES, {
	addon = ADDON, label = "EnhanceQoL",
	works = L["Follows the Objective tracker row"],
	about = L["EnhanceQoL's objective tracker fades with the Objective tracker row and shows just that quest."],
})

local function Container(panel)
	local scroll = panel and panel.scroll
	return scroll and scroll:GetScrollChild()
end

-- "Show just that quest" on its tracker (ns.AddQuestFocusTracker).
local walk
local lastOthers, lastPanelAlpha, lastAt, lastFound
local function Apply(othersAlpha, _, timers, active)
	local panel = _G[PANEL]
	local container = Container(panel)
	if not (container and ns.QuestFocusWalker) then return false end
	ns.questFocusOthersUp = othersAlpha < 1
	-- (Asked every tick: walked only while its fade or the panel's moves,
	-- and WALK_EVERY else.)
	local now, panelAlpha = GetTime(), panel:GetAlpha()
	if othersAlpha == lastOthers and panelAlpha == lastPanelAlpha and now - lastAt < WALK_EVERY then
		return lastFound
	end
	lastOthers, lastPanelAlpha, lastAt = othersAlpha, panelAlpha, now
	walk = walk or ns.QuestFocusWalker()
	for _, name in ipairs(SCENARIO_VIEWS) do
		local view = _G[name]
		if view then ns.questScenarioViews[view] = true end
	end
	local used
	lastFound, used = walk(container, othersAlpha, timers, active)
	if panel.backdrop then ns.FadeRelative(panel.backdrop, used) end
	if panel.scrollbar then ns.FadeRelative(panel.scrollbar, used) end
	for _, module in ipairs(container.modules or {}) do
		if module.categoryBar then ns.FadeRelative(module.categoryBar, used) end
	end
	return lastFound
end

ns.WhenAddonLoads(ADDON, function()
	ns.FadeWithRow("quests", "quests", { PANEL }, true, true)
	ns.LeaveAlone({ "EQOLTrackerHeaderPopup", "EQOLTrackerQuestDetails", "EQOLTrackerQuestAction" })
	ns.AddQuestFocusTracker(Apply, "EnhanceQoL")
	-- Its panel is made as it sorts its categories, after login: faded at
	-- once in CineMode as it shows, not at the next scan.
	local login = CreateFrame("Frame")
	login:RegisterEvent("PLAYER_ENTERING_WORLD")
	login:SetScript("OnEvent", function()
		login:UnregisterAllEvents()
		C_Timer.After(1, function()
			local panel = _G[PANEL]
			if not panel then return end
			ns.TimedHookScript("Support/EnhanceQoLTracker.lua", panel, "OnShow", function()
				if ns.SnapLateFrames then ns.SnapLateFrames() end
			end)
			if ns.SnapLateFrames then ns.SnapLateFrames() end
		end)
	end)
end)

-- The addon kit (Tools/addon-kit): what's meant to differ with it loaded.
ns.AddonKitExpect("EnhanceQoLObjectiveTracker", "touch.QuestObjectiveTracker", "*", "its tracker stands in: moved to its hidden container")
ns.AddonKitExpect("EnhanceQoLObjectiveTracker", "touch.CampaignQuestObjectiveTracker", "*", "its tracker stands in: moved to its hidden container")
