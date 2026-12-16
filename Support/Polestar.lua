-- Cinematic: Polestar, a leveling guide suite for WoW Forever. Its guide
-- window stands in for the game's quest tracker, so until set it takes the
-- Quest tracker row's ticks (follows). Its waypoint arrow, quest item, hearth,
-- target, rare, bag and travel buttons, target list and floating launcher are
-- a row each on the Addons page: players keep the arrow and the buttons up to
-- find their way while the guide fades (a Guidelime / RestedXP habit). The
-- buttons never stood in for a game frame, so they don't follow the row.
--
-- Its guide window and arrow set their own alpha all the time (its opacity,
-- combat fade and idle fade settings, and a fade when the cursor leaves), and
-- the buttons set theirs on each hover and fight: all hooked (hookAlpha), so a
-- faded one is ours times its own. Its buttons are secure: alpha only, which
-- is fine in a fight. The guide window keeps its mouse on while faded: the
-- hover that brings it back is the usual one (the frame is under the mouse),
-- so it needs no ns.HOVER_BY_RECT.
--
-- Not here: its windows and menus (Welcome, What's New, Report, Go to, the
-- settings), its toasts and its binding-only step button (never shown): they
-- are listed with why in Tools/offline/addon-frames/Polestar.txt. Its small
-- trackers (flight timer, dungeon tracker, party panel, XP mark) are unnamed
-- and on its own layer: the addon kit says which ones draw on screen.
--
-- Its layer frame PolestarUIParent holds all its windows (hiding it is its
-- own hide): never faded, or one row would take every window.
--
-- Never scale or move its guide window below 0.2: it reads that as "out of
-- sight" and tells the player another addon hides it (Core/Init.lua).
local _, ns = ...
local L = ns.L

for _, known in ipairs({
	{ key = "plsGuide", label = "Polestar guide", about = L["its guide window"], names = { "PolestarGuideFrame" },
		follows = "quests" },
	{ key = "plsArrow", label = "Polestar arrow", about = L["its waypoint arrow"], names = { "PolestarNavArrow" } },
	{ key = "plsTargets", label = "Polestar target list", about = L["its target buttons"],
		names = { "PolestarTargetAnchor" }, patterns = { "^PolestarTargetRow%d+$" } },
	{ key = "plsItem", label = "Polestar quest item", about = L["its quest item button"],
		names = { "PolestarQuestItemButton" } },
	{ key = "plsHearth", label = "Polestar hearth button", about = L["its hearthstone button"],
		names = { "PolestarHearthButton" } },
	{ key = "plsTarget", label = "Polestar target button", about = L["its target button"],
		names = { "PolestarTargetButton" } },
	{ key = "plsRare", label = "Polestar rare button", about = L["its rare button"],
		names = { "PolestarRareButton" } },
	{ key = "plsBag", label = "Polestar bag button", about = L["its bag button"],
		names = { "PolestarBagButton" } },
	{ key = "plsTravel", label = "Polestar travel button", about = L["its travel button"],
		names = { "PolestarTravelButton" } },
	{ key = "plsLauncher", label = "Polestar launcher", about = L["its floating button"],
		names = { "PolestarLauncher" } },
}) do
	known.addon, known.suite, known.short, known.hookAlpha = "Polestar", "Polestar", known.label, true
	table.insert(ns.ADDON_FRAMES, known)
end

-- Two frames of its sit on the game's XP bar, both unnamed and both made under
-- the bar as that bar's own children (Polestar's CreateFrameUnder), so they
-- fade, hide and resize with it: the bar's row (the Status bars page) decides,
-- not an addon row. The guide's level mark ("Guide: 12 (40%)", QoL/XPMark.lua)
-- and the quest reward overlay ("+1 level", QoL/QuestXP.lua, with its rested
-- part inside it). Left alone for the addon test's coverage (the addon kit's
-- runs q1960: the mark NOT COVERED; q03c4, 2026-12-16: the "+1 level" overlay
-- NOT COVERED, not the mark: the first fix named only one of the two). Found
-- through the field each keeps its frame in: a few lookups per scan pass, each
-- frame told to us once.
local BAR_PARTS = { "XPMark", "QuestXP" }
ns.WhenAddonLoads("Polestar", function()
	local told = setmetatable({}, { __mode = "k" })
	ns.AddScanner(function()
		local p = _G.Polestar
		local qol = type(p) == "table" and type(p.QoL) == "table" and p.QoL
		if not qol then return end
		for _, part in ipairs(BAR_PARTS) do
			local module = qol[part]
			local frame = type(module) == "table" and module.frame
			if frame and not told[frame] and ns.Reachable(frame) then
				told[frame] = true
				ns.LeaveAloneFrame(frame)
			end
		end
	end)
end)

-- Its heads-up card (PolestarClassToast: "Action bars ... Upgrade / Later /
-- Turn these off", UI/ClassToast.lua) is a toast like its others: up for a
-- short while on a level, with buttons the player answers. Left alone, with
-- the buttons inside it (the addon kit's run q1ef2, 2026-12-16: it was up at
-- the start and NOT COVERED). (In its setup: ns.LeaveAlone is made in
-- Frames.lua, after this file loads; at load it errored, 2026-12-16 04:06.)
ns.WhenAddonLoads("Polestar", function() ns.LeaveAlone({ "PolestarClassToast" }) end)

-- Its option "Hide the quest tracker" (qol.hideQuestTracker, off by default)
-- calls Hide() on the game's ObjectiveTrackerFrame and again each time that
-- shows. We only change its alpha, so the two don't undo each other: nothing
-- to declare as a clash. Its hooks on QuestObjectiveTracker:UpdateSingle
-- (Quests/KeptFor.lua, QuestLevels.lua) are hooksecurefunc after the game's,
-- as ours on the same tracker are.

-- The addon kit's PlayerFrame alpha swing (secret in the baseline stage, 1 with
-- Polestar: 6 of 6 Polestar runs, Questie reversed once and none once). Not
-- Polestar's: it makes no SetAlpha call on these frames in either stage, and the
-- baseline's secret value is our own health/power ease (PersonalResources.lua:727,
-- the login probe q864b, 2026-12-16). Declared so the diff doesn't call it a change
-- the addon made; why the ease runs at one stage and not the other is not known.
ns.AddonKitExpect("Polestar", "frame.player", "PlayerFrame.alpha", "our own health ease's secret alpha at the baseline stage, not Polestar's")
ns.AddonKitExpect("Polestar", "touch.PlayerFrame", "alpha", "our own health ease's secret alpha at the baseline stage, not Polestar's")
ns.AddonKitExpect("Polestar", "touch.PlayerBottomManagedFrameContainer", "alpha", "our own health ease's secret alpha at the baseline stage, not Polestar's")
