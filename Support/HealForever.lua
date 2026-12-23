-- Cinematic: HealForever (WoW Forever), click-to-heal party and raid frames
-- in place of the game's, built from the same frame engine as ForeverUI's
-- party and raid frames. Its headers (secure group headers: the party, each
-- raid group, the pets) sit on a movable anchor each; its other parts
-- (focus group, extra panels, buff buttons, loose list, target debuffs) are
-- frames of their own.
--  * Its party and party pet headers fade with the Party frames row, its
--    raid group headers and extra panels with the Raid frames' Players. The
--    anchor holds all of them, so it is never faded itself.
--  * Its border shell, focus group, buff buttons, loose list and your
--    debuffs on the target are a row each: the game's own frames for those
--    stay up beside them.
--  * Its range fade and opacity go on parts inside each button (the health
--    bar, border and mana bar), never on a header: nothing here fights
--    them, they multiply.
--
-- It doesn't hide the game's party and raid frames: it sets them to alpha 0
-- and puts that back every 0.1 s. Our fade of those frames would be undone
-- at once, so their alpha is followed, not forced (while it hides them).
--
-- Heal Vision fades its member frames one by one by health (Addon
-- Conflicts: Heal Vision on group frames, Both by default), as it does
-- HealKit's.
-- Left alone: its windows, minimap button, move handles, and its two alarms
-- (the threat line and "it's on you"), which must stay seen.
local _, ns = ...
local L = ns.L

-- Its settings for this character: the saved table is the live one. Its key
-- is the character's GUID's last-seen key, never read from a name guess.
local function Settings()
	local store = rawget(_G, "HealForeverDB")
	if type(store) ~= "table" or type(store.characters) ~= "table" then return nil end
	local guid = UnitGUID and UnitGUID("player")
	local key = type(guid) == "string" and type(store.guids) == "table" and store.guids[guid]
	local db = key and store.characters[key]
	return type(db) == "table" and db or nil
end
ns.HealForeverSettings = Settings

-- "Hide the game's frames" is on unless its setting says false.
local function Hides(setting)
	local db = Settings()
	return type(db) == "table" and db[setting] ~= false
end

for _, known in ipairs({
	{ key = "healforeverBorder", label = "HealForever border", about = L["its border around the frames"],
		names = { "HealForeverChromehealer" } },
	{ key = "healforeverFocus", label = "HealForever focus", about = L["its frames for your focus and the players you picked"],
		names = { "HealForeverFocusAnchor" } },
	{ key = "healforeverBuffs", label = "HealForever buffs", about = L["its buttons for the group buffs you cast"],
		names = { "HealForeverBuffWatchAnchor" } },
	{ key = "healforeverLoose", label = "HealForever loose list", about = L["its list of players a mob is on"],
		names = { "HealForeverLooseList" } },
	{ key = "healforeverDebuffs", label = "HealForever target debuffs", about = L["its icons for your debuffs on your target"],
		names = { "HealForeverTargetDebuffs" } },
}) do
	known.addon, known.suite, known.short = "HealForever", "HealForever", known.label
	table.insert(ns.ADDON_FRAMES, known)
end

-- Its extra panels (up to 10), one anchor each, and its raid groups (1 to 8).
local RAIDSIDE = {}
for i = 1, 10 do
	RAIDSIDE[i] = "HealForeverPanelAnchor" .. i
end
local RAID = {}
for i = 1, 8 do
	RAID[i] = "HealForeverRaidGrouphealer" .. i
	RAIDSIDE[#RAIDSIDE + 1] = RAID[i]
end
-- The game's party and raid frames, which it keeps at alpha 0 itself.
local GAME = { "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer" }

ns.WhenAddonLoads("HealForever", function()
	ns.FadeWithRows({ { "party", "party", "HealForeverPartyHeaderhealer", "HealForeverPartyPetshealer" } })
	ns.FadeFoundByName("raidplayers", RAIDSIDE)

	-- It boots at login, after this runs: asked at each scan, followed once.
	local followed
	ns.AddScanner(function()
		if followed or not Settings() then return end
		followed = true
		local names = {}
		if Hides("hideBlizzardParty") then names[#names + 1] = GAME[1] names[#names + 1] = GAME[2] end
		if Hides("hideBlizzardRaid") then names[#names + 1] = GAME[3] end
		if #names > 0 then ns.FollowOwnAlpha(names) end
	end)

	ns.AddPartyStandIn("HealForever", function()
		local header = _G.HealForeverPartyHeaderhealer
		if type(header) ~= "table" or not Settings() then return false end
		return ns.Flag(header:IsShown()) and true or false, not Hides("hideBlizzardParty")
	end)
	ns.AddRaidStandIn("HealForever", function()
		local header = _G.HealForeverRaidGrouphealer1
		return type(header) == "table" and Settings() ~= nil and ns.Flag(header:IsShown()) and true or false
	end)

	-- Heal Vision fades the game's party and raid frames, which HealForever
	-- hides unless told not to. The pick says whose: Both (the default:
	-- HealForever's frames and the game's), Ours (the game's only) or Theirs
	-- (none: HealForever's shown as they are).
	ns.AddFeatureYield("healVisionFrames", function()
		local db = Settings()
		if type(db) ~= "table" or (db.hideBlizzardParty == false and db.hideBlizzardRaid == false) then return nil end
		return "HealForever"
	end, {
		key = "healVisionFrames", addon = "HealForever", label = "Heal Vision on group frames", group = "frames",
		default = "both",
		tips = {
			theirs = "Heal Vision leaves group frames alone: HealForever's own replace the game's, shown as they are.",
			ours = "Heal Vision works on the game's party and raid frames only. HealForever hides those unless its " ..
				"\"Hide Blizzard's party frames\" and raid frames options are off.",
			both = "Heal Vision fades HealForever's frames by health, and the game's too where HealForever keeps them.",
		},
		about = "Heal Vision works on HealForever's party and raid frames, and the game's",
		ours = function() return ns.db and ns.HealVisionAny and ns.HealVisionAny() or false end,
		onPick = function() if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end end,
	})

	-- Heal Vision's fade on its member frames, where the pick is Both. The
	-- headers hold the buttons one each.
	local row
	for _, each in ipairs(ns.CONFLICTS) do
		if each.addon == "HealForever" and each.key == "healVisionFrames" then row = each end
	end
	local CELLS = { "HealForeverPartyHeaderhealer", "HealForeverPartyPetshealer" }
	for i = 1, 8 do CELLS[#CELLS + 1] = "HealForeverRaidGrouphealer" .. i end
	ns.AddHealVisionCells(function()
		if row and ns.ConflictPick(row) == "both" then return CELLS end
		return nil
	end)
end)

-- What the addon kit is meant to find different with it loaded. (Read from
-- this file's text: literal strings only.)
ns.AddonKitExpect("HealForever", "addons.yields", "healVisionFrames", "its own group frames: row above")
-- (It hides the game's frames by alpha 0, never Hide: they stay shown.)
ns.AddonKitExpect("HealForever", "touch.PartyFrame", "alpha", "its party frames replace the game's, which it sets to alpha 0")
ns.AddonKitExpect("HealForever", "touch.CompactPartyFrame", "alpha", "the same: alpha 0")
