-- Cinematic: HealKit (WoW Forever), click-to-heal party, raid and pet frames
-- in place of the game's, which it hides. Each kind sits in a 1x1 holder of
-- its own, so one fade on the holder takes everyone in it:
--  * its party and party pet frames fade with the Party frames row, its raid
--    and raid pet frames with the Raid frames' Players and Pets;
--  * its extras (target, focus, the raid's tanks...), its Quick Buff button
--    and its cooldown icons are a row each: the game's own frames for those
--    stay up beside them.
--
-- Its range fade and opacity go on a part inside each frame, never on the
-- holders, so nothing here fights them. A ready check, resurrection or summon
-- mark ignores its frame's fade and stays up (its own choice, left so: the
-- game's ready check stays up too until its row says otherwise).
-- Its windows, minimap button and blue low mana glow aren't touched.
local _, ns = ...
local L = ns.L

-- (from: the holder they sit in, for one who'd added it by hand. ns.RowsFromHolders.)
for _, known in ipairs({
	{ key = "healkitTarget", label = "HealKit target", about = L["its frame for your target"],
		names = { "HealKitTarget" }, from = "HealKitAnchor" },
	{ key = "healkitTot", label = "HealKit target's target", about = L["its frame for your target's target"],
		names = { "HealKitTot" }, from = "HealKitAnchor" },
	{ key = "healkitFocus", label = "HealKit focus", about = L["its frame for your focus"],
		names = { "HealKitFocus" } },
	{ key = "healkitFocusTot", label = "HealKit focus's target", about = L["its frame for your focus's target"],
		names = { "HealKitFocusTot" } },
	{ key = "healkitTanks", label = "HealKit tanks", about = L["its frames for your raid's tanks"],
		names = { "HealKitSpot" } },
	{ key = "healkitBuff", label = "HealKit Quick Buff", about = L["its button for the next missing buff"],
		names = { "HealKitBuffButton" } },
	-- (Unnamed, and it sets their alpha every frame: found by two fields it
	-- gives each one as it's placed, and followed at once.)
	{ key = "healkitCooldowns", label = "HealKit cooldowns", about = L["its icons for your cooldowns"],
		hookAlpha = true,
		match = function(frame)
			return type(rawget(frame, "hkRow")) == "number" and rawget(frame, "hkCell") ~= nil
		end },
}) do
	known.addon, known.suite, known.short = "HealKit", "HealKit", known.label
	table.insert(ns.ADDON_FRAMES, known)
end

ns.WhenAddonLoads("HealKit", function()
	ns.FadeWithRows({ { "party", "party", "HealKitParty", "HealKitPets" } })
	ns.FadeFoundByName("raidplayers", { "HealKitRaid" })
	ns.FadeFoundByName("raidpets", { "HealKitRaidPets" })

	-- Heal Vision fades the game's party and raid frames, which HealKit hides
	-- unless told to keep them, or to show none of its own. (Its settings as
	-- they are now, not as they were at login. Heal Vision's nameplates go on.)
	ns.AddFeatureYield("healVisionFrames", function()
		local db = _G.HealKitDB
		if type(db) ~= "table" or db.keepBlizzard or db.showFrames == "never" then return nil end
		return "HealKit"
	end, {
		key = "healVisionFrames", addon = "HealKit", label = "Heal Vision on group frames", group = "frames",
		noBoth = true,
		-- (Not the usual "theirs is hidden": nothing of ours hides its frames, and it keeps the game's hidden.)
		tips = {
			ours = "Heal Vision works on the game's party and raid frames again. HealKit hides those unless its " ..
				"\"Also show Blizzard's group frames\" is ticked.",
		},
		about = "Heal Vision works on the game's party and raid frames, which HealKit's own replace",
		ours = function() return ns.db and ns.HealVisionAny and ns.HealVisionAny() or false end,
		onPick = function() if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end end,
	})
end)

-- What the addon kit is meant to find different with it loaded. (Read from
-- this file's text: literal strings only.)
ns.AddonKitExpect("HealKit", "addons.yields", "healVisionFrames", "its own group frames: row above")
ns.AddonKitExpect("HealKit", "touch.PartyFrame", "visible", "its party frames replace the game's, which it hides")
