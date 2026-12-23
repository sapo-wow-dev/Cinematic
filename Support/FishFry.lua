-- Cinematic: FishFry (WoW Forever), a fishing and fish-cooking HUD: an action
-- bar of round buttons (lure, consumables, cook, campfire, gear, sessions)
-- with a cast timer, loot lines that float above it, a Guide window and a
-- minimap button.
--
-- What draws on screen and how we handle it:
--  * its action bar, FishFryActionBar: a row. Its cast timer line and ring
--    (FishFryCastTimer, FishFryCastTimerRing) are children of the bar, so
--    the bar's fade takes them with it. It shows and hides the bar itself on
--    every refresh (pole equipped, its visibility mode), so we only ever set
--    alpha and never hide it. It sets no alpha on the bar and has no alpha
--    hook, no fade of its own and no mouseover rule on it: the row simply
--    fades it, no own-alpha follow.
--  * its loot lines, FishFryLootFloaters: a row of their own. They hang from
--    UIParent, not the bar, and a player can want loot lines up while the bar
--    is faded.
--  * its Guide window and minimap button: left alone on purpose (the Guide is
--    a window, the button is a minimap button the player placed).
--  * its old HUD panel, FishFryHUD (off by default), its tooltips, 1x1 key
--    proxies and the like: helpers or windows, see
--    Tools/offline/addon-frames/FishFry.txt.
-- It raises the bag frames above its fullscreen Guide (strata and level only,
-- never alpha) and sets the autoLootDefault CVar for its auto loot while
-- fishing: neither is a clash with a feature of ours that we've seen.
-- Cost: nothing runs here but two rows; no scan, no hook, nothing per frame.
local _, ns = ...
local L = ns.L

for _, known in ipairs({
	{ key = "fishfryBar", label = "FishFry action bar", about = L["its fishing bar: lure, consumables, cook, campfire and gear"],
		names = { "FishFryActionBar" } },
	{ key = "fishfryLoot", label = "FishFry loot lines", about = L["its lines for the fish and loot you just got"],
		names = { "FishFryLootFloaters" } },
}) do
	known.addon, known.short = "FishFry", known.label
	table.insert(ns.ADDON_FRAMES, known)
end

-- Its own hover tooltip cards (unnamed, TOOLTIP strata, made on the first
-- hover): a frame each in FishFry.Widgets.tooltip and FishFry.SnapshotUI.frame.
-- Shown only while the mouse is on a button, so left alone. A scan step reads
-- two fields till both are found: no garbage, no game call.
ns.WhenAddonLoads("FishFry", function()
	ns.LeaveAlone({ "FishFryGuide", "FishFryMinimapButton", "FishFryHUD" })
	local widgets, snapshot = {}, {}
	local done = 0
	ns.AddScanner(function()
		if done >= 2 then return end
		local ff = rawget(_G, "FishFry")
		if type(ff) ~= "table" then return end
		local tip = type(ff.Widgets) == "table" and ff.Widgets.tooltip
		if tip and not widgets[1] then
			widgets[1] = true
			done = done + 1
			ns.LeaveAloneFrame(tip)
		end
		local frame = type(ff.SnapshotUI) == "table" and ff.SnapshotUI.frame
		if frame and not snapshot[1] then
			snapshot[1] = true
			done = done + 1
			ns.LeaveAloneFrame(frame)
		end
	end)
end)
