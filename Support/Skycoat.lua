-- Cinematic: Skycoat (WoW Forever), weather on the game's own frames: snow and
-- ice, rain, sand on the unit frames, action bars, minimap, chat and quest tracker.
--
-- What draws on screen and how we handle it:
--  * its weather: unnamed panels inside the frame each one decorates (or beside
--    it, copying its alpha), so they fade with that frame's own row.
--  * it only decorates a frame whose alpha it can read. The player frame's turned
--    unreadable for good once the game's secret health or power had set it (rules
--    forever.alpha.secret-sticks, forever.alpha.effective-nil): snow on the target
--    frame, none on yours. So with its player part on, the player frame never
--    takes a secret alpha (ns.NO_SECRET_ALPHA): it goes by health's and power's
--    change events instead, as it does for ElvUI's player frame (a share the game
--    won't say, below 50%: up while it still changes).
--  * its setup window (SkycoatOnboarding) and its minimap button: a window, and a
--    button the minimap's own rows take.
-- Cost: one check as it loads; nothing per frame.
local _, ns = ...
local L = ns.L

table.insert(ns.ADDON_NOTES, {
	addon = "Skycoat", label = "Skycoat",
	works = L["Follows your frames"],
	about = L["Its weather fades and comes back with the frame it's on."],
})

ns.WhenAddonLoads("Skycoat", function()
	ns.LeaveAlone({ "SkycoatOnboarding" })
	-- (Its player part off: the smooth fade stays. Turned on later, it needs a /reload: the
	-- player frame's alpha may be unreadable by then. No saved table yet: a fresh install, on.)
	local db = rawget(_G, "SkycoatDB")
	if type(db) == "table" and (db.enabled == false or db.player == false) then return end
	ns.NO_SECRET_ALPHA.PlayerFrame = true
end)
