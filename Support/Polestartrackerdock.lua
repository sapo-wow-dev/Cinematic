-- Cinematic: Polestar Tracker Dock, a separate addon that adds a "Quests |
-- Polestar" tab strip to EllesmereUI's custom quest tracker (on WoW Forever)
-- and shows Polestar's guide in place of the tracker on the Polestar tab.
--
-- How it works (its Integration.lua): with the Polestar tab picked it writes 0
-- to the tracker's alpha, shows its own frame (PolestartrackerdockContent)
-- under the tab strip (PolestartrackerdockTabs), keeps the alpha anything asks
-- of the tracker, writes 0 straight back, and paints its content and strip
-- with the alpha asked. So they fade with the tracker's row by the tracker's
-- alpha, with no row of their own: ours is on the tracker, by the Quest
-- tracker row (Support/EllesmereUI.lua).
--
-- The bug this file fixes (a player 2026-12-17, run qc530): our fade took the
-- dock's 0 on the tracker as the tracker's own alpha, so ours times 0 stayed 0
-- once the row had hidden it, and the dock's content stayed hidden with it. A
-- 0 on the tracker while the dock's content is up is the dock's, not the
-- tracker's: ns.IgnoreOwnAlpha leaves it out of the base we fade from.
--
-- Left alone, with why: its toast (PolestarTrackerDockWhileHereToast) is a
-- card that shows for a while, and its 1 pixel anchor
-- (PolestartrackerdockNativeAnchor) draws nothing. The Daylight and Flare
-- hosts' frames (PolestartrackerdockDaylight*, PolestartrackerdockFlare*) and
-- PolestartrackerdockPane are the same dock on those suites' trackers: not
-- tested here (Flare.lua:132 hooks its tracker's alpha the same way).
local _, ns = ...

-- Whether the dock holds the tracker at 0 under its own window now: its
-- content is shown and the alpha asked is 0. Runs per own-alpha read of the
-- tracker: two field reads, no garbage.
local function DockHoldsIt(alpha)
	if alpha ~= 0 then return false end
	local content = _G.PolestartrackerdockContent
	return content ~= nil and ns.Flag(content:IsShown()) == true
end
ns.DockHoldsTracker = DockHoldsIt

ns.WhenAddonLoads("Polestartrackerdock", function()
	ns.LeaveAlone({ "PolestarTrackerDockWhileHereToast", "PolestartrackerdockNativeAnchor" })
	local told
	ns.AddScanner(function()
		local tracker = _G.EUI_CustomQuestTracker
		if tracker and tracker ~= told then
			told = tracker
			ns.IgnoreOwnAlpha(tracker, DockHoldsIt)
		end
	end)
end)
