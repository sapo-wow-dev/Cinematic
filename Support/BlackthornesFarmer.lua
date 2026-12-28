-- Cinematic: Blackthornes Farmer (WoW Forever), a farming helper. Its lights
-- over herbs, ore and loot need the game's nameplate for whatever the interact
-- key picks, so over a body or an object it makes that plate's bar and level
-- see-through, and later puts back the alpha they had.
--
-- We fade the same parts and put back theirs too (Plates/PlateParts.lua's
-- Fade). Each reads the alpha before hiding: read while the other had the part
-- at 0, 0 is what goes back. The game never sets these parts' alpha itself and
-- hands a plate's frame on to the next mob, so a living mob was left with its
-- name and no bar till a /reload (a player's report, 2026-12-28; every order of
-- the two: Tools/offline/farmerplates.lua).
--
-- So, twice a second: a living enemy's part at 0 that we aren't hiding goes
-- back to full, and one we took for see-through (its own alpha read as 0) is
-- known as full again. Farmer never hides a living enemy's, and bodies and
-- objects are left to it.
--
-- Its windows that stay up while you play have a row each. Kills & Loot and
-- Goals fade themselves in and the loot feed goes back to full with each new
-- line, so those are followed as they do. Folded, a window is a round button
-- of its own on the screen: it goes with its window's row. Its kill and quest
-- counts stand by the names but aren't on the plates, so they're faded with
-- them here. Windows you open, short notices and the lights over nodes and
-- loot are left alone.
--
-- Its lights and Quest Vision's object glow want the same game settings at
-- other values: an Addon Conflicts row picks whose.
local _, ns = ...
local L = ns.L

local ADDON = "Blackthornes_Farmer"
local EVERY = 0.5

local LABEL = "Blackthornes Farmer"

-- Advanced Frames page: its nameplates' line, then a row a window.
table.insert(ns.ADDON_NOTES, {
	addon = ADDON, label = "Farmer nameplates",
	works = L["Follows the Nameplates page"],
	about = L["Blackthornes Farmer hides health bars over bodies and objects. Cinematic brings them back on living enemies, and fades its counts with the names."],
})

for _, known in ipairs({
	{ key = "bfKills", label = "Farmer Kills & Loot", about = L["its Kills & Loot window"],
		names = { "BlackthornesFarmerTracker" }, hookAlpha = true },
	{ key = "bfGoals", label = "Farmer Goals", about = L["its Goals window"],
		names = { "BlackthornesFarmerGoals" }, hookAlpha = true, follows = "quests" },
	{ key = "bfGrind", label = "Farmer Grind to 60", about = L["its small Grind to 60 window"],
		names = { "BlackthornesFarmerLevelUpMini" }, follows = "quests" },
	{ key = "bfRoute", label = "Farmer gather route", about = L["its small Gather Route window"],
		names = { "BlackthornesFarmerRouteWindow" }, follows = "quests" },
	{ key = "bfArrow", label = "Farmer goal arrow", about = L["its goal arrow and travel steps"],
		names = { "BlackthornesFarmerArrow", "BlackthornesFarmerTravelCard" } },
	{ key = "bfXP", label = "Farmer XP bar", about = L["its XP bar"],
		names = { "BlackthornesFarmerXPBar" }, follows = "xp" },
	{ key = "bfLoot", label = "Farmer loot feed", about = L["its loot feed"],
		names = { "BlackthornesFarmerLootFeed" }, hookAlpha = true },
	-- (Round your character, mid-screen: the mouse there doesn't bring it up.)
	{ key = "bfHUD", label = "Farm HUD", about = L["its Farm HUD ring around your character"],
		names = { "BlackthornesFarmerHUD" }, noRectHover = true },
}) do
	known.addon, known.suite, known.short = ADDON, LABEL, known.label
	known.from = known.names[1] -- (added by hand before it had a row: its settings come along, ns.RowsFromHolders)
	table.insert(ns.ADDON_FRAMES, known)
end

-- Its own table, which it puts out for others (nil in a version without).
local function Farmer(part)
	local theirs = rawget(_G, "BlackthornesFarmer")
	local found = type(theirs) == "table" and theirs[part]
	return type(found) == "table" and found or nil
end

-- The parts both hide. (Not the threat glows: the game fades those itself, and
-- 0 is where they rest.)
local PARTS = { "HealthBarsContainer", "CastBarsContainer", "PlayerLevelDiffFrame", "LevelFrame", "RaidTargetFrame",
	"ClassificationFrame", "WidgetContainer" }

local farmer = { fixed = 0, off = false } -- (off: Dev's before / after)
ns.farmerPlates = farmer

local function LivingEnemy(unit)
	return unit and ns.Flag(UnitCanAttack("player", unit)) and not ns.Flag(UnitIsDead(unit)) or false
end

-- One plate's parts put right. (Its unit asked about only with a part at 0.)
local function Mend(plate)
	local unitFrame = plate.UnitFrame
	if type(unitFrame) ~= "table" or not ns.Reachable(plate) or not ns.Reachable(unitFrame) then return end
	local kept = ns.platePartsKept
	local held, own = kept.held, kept.own
	local living, again
	for i = 1, #PARTS do
		local part = unitFrame[PARTS[i]]
		if type(part) == "table" and part.GetAlpha and ns.Reachable(part) then
			local ours = held[part] ~= nil
			local stuck
			if ours then
				stuck = own[part] == 0
			else
				local alpha = part:GetAlpha()
				stuck = not (issecretvalue and issecretvalue(alpha)) and alpha == 0
			end
			if stuck then
				if living == nil then living = LivingEnemy(unitFrame.unit) end
				if not living then return end
				if ours then
					own[part], again = 1, true
				else
					part:SetAlpha(1)
				end
				farmer.fixed = farmer.fixed + 1
			end
		end
	end
	if again then ns.ApplyPlateNow(plate) end -- (ours at its own level of full)
end

-- Its counts by a plate's name -------------------------------------------------
-- As far as the name or the bar shows, whichever is more: with enemies' names
-- alone kept up, they stay by the name; with only a mark kept, they go. (A
-- name out of sight fades by itself: caught up with twice a second.)
-- Cost: a few compares a fade step, a look in its table as the share changes.
local bodyOf, nameOf, shares = {}, {}, {}
for _, list in ipairs({ bodyOf, nameOf, shares }) do setmetatable(list, { __mode = "k" }) end

local function FadeCount(entry, share)
	local frame = type(entry) == "table" and entry.frame
	if type(frame) == "table" and frame.SetAlpha then ns.SetPlateFrameAlpha(frame, share, "Blackthornes Farmer counts") end
end
local function FadeCounts(plate)
	local kills, quests = Farmer("KillPlates"), Farmer("QuestMobs")
	if kills and kills.LabelOf then FadeCount(kills:LabelOf(plate), shares[plate]) end
	if quests and quests.LabelFor then FadeCount(quests:LabelFor(plate), shares[plate]) end
end
local function Share(plate)
	local body = bodyOf[plate]
	local share = body and math.max(body, (nameOf[plate] or 0) * (ns.PlateSightOf and ns.PlateSightOf(plate) or 1))
	if share and share >= 1 then share = nil end
	if shares[plate] == share then return end
	shares[plate] = share
	FadeCounts(plate)
end
-- (alpha nil: the plate let go of. body and name: how much of alpha each has.)
function farmer.PlateFaded(plate, alpha, body, name)
	bodyOf[plate] = alpha and alpha * (body or 1) or nil
	nameOf[plate] = alpha and alpha * (name or 0) or nil
	Share(plate)
end

function farmer.Look()
	if farmer.off then return end
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		Mend(plate)
		if (nameOf[plate] or 0) > 0 then Share(plate) end
	end
end

-- Its folded windows' buttons --------------------------------------------------
-- Unnamed, one a window, made as it's first folded (again if their look is
-- changed): looked for with each scan, and at once as one is folded. Cost: four
-- table reads a scan.
local FOLDS = { [ADDON .. ":KillsAndLoot"] = "bfKills", [ADDON .. ":Goals"] = "bfGoals",
	[ADDON .. ":LevelUpMini"] = "bfGrind", [ADDON .. ":Route"] = "bfRoute" }
local function FindFolded()
	local fold = Farmer("FoldWindow")
	local rounds = fold and fold.rounds
	if type(rounds) ~= "table" then return end
	for key, row in pairs(FOLDS) do
		local button = type(rounds[key]) == "table" and rounds[key].button
		if type(button) == "table" and not ns.IsFaded(button) and ns.IsAddonFramesOn(row) then
			ns.AddFoundFrame(button, "addon:" .. row, true, true)
		end
	end
end

-- The 3D face in its small Grind to 60 window ----------------------------------
-- A model doesn't take its window's alpha: the face stayed up alone in CineMode
-- (run qe48b's shots). PortraitModels.lua writes it on. Its faces are made as
-- they're first drawn, all through MobFaces.Model; the ones in windows you open
-- are left alone. Cost: a table read each time it draws a face it has already.
local facesSeen = setmetatable({}, { __mode = "k" })
local function FollowFace(_, face)
	local model = type(face) == "table" and type(face.s) == "table" and face.s.model
	if type(model) ~= "table" or facesSeen[model] then return end
	facesSeen[model] = true
	local mini = rawget(_G, "BlackthornesFarmerLevelUpMini")
	local up = face
	for _ = 1, 8 do
		if not up then return end
		if up == mini then return ns.FollowModelAlpha(mini, model) end
		up = up:GetParent()
	end
end

-- Its lights or Quest Vision's -------------------------------------------------
local function LightsOn()
	local lights = Farmer("NodeSparkle")
	return lights and lights.Active and lights:Active() and LABEL or nil
end
-- One of its settings found lower than it set it (ours held it, or put back
-- what it was) Farmer takes for your own choice and never sets again. So as you
-- pick its lights it sets them as at login, which doesn't ask; and with some
-- given up already, as by ticking its own box, which forgets that. (After a
-- fight: they can't be set in one.)
local function LightsAgain(row)
	if ns.ConflictPick(row) ~= "theirs" then return end
	if InCombatLockdown() then return C_Timer.After(2, function() LightsAgain(row) end) end
	local lights = Farmer("NodeSparkle")
	if not (lights and lights.SettingsLoaded and LightsOn()) then return end
	lights:SettingsLoaded()
	local db = rawget(_G, "BlackthornesFarmerDB")
	local left = type(db) == "table" and db.nodeSparkleCVarsLeft
	if type(left) ~= "table" or next(left) == nil then return end
	if lights:IsEnabled() then lights:SetEnabled(true) elseif lights:LootOn() then lights:SetLoot(true) end
end

ns.WhenAddonLoads(ADDON, function()
	ns.AddScanner(FindFolded)
	local fold = Farmer("FoldWindow")
	if fold and fold.Fold then hooksecurefunc(fold, "Fold", FindFolded) end

	local faces = Farmer("MobFaces")
	if faces and faces.Model then hooksecurefunc(faces, "Model", FollowFace) end

	local row
	row = { key = "questObjectGlow", addon = LABEL, label = "Object glow and icons", group = "quest", noBoth = true,
		about = "Herbs, ore and quest objects lighting up near you: Quest Vision's object glow and Hide object " ..
			"icons, or Blackthornes Farmer's lights. Both set the game's soft targeting, so only one can",
		ours = function()
			return ns.QuestVisionSetting("questObjectGlow") or ns.QuestVisionSetting("hideObjectIcons")
		end,
		onPick = function(pick)
			if ns.WakeQuestGlow then ns.WakeQuestGlow() end
			if pick == "theirs" then C_Timer.After(1, function() LightsAgain(row) end) end
		end }
	ns.AddFeatureYield("questObjectGlow", LightsOn, row)
	ns.AddFeatureYield("hideObjectIcons", LightsOn, row)

	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	ns.plateFaded = farmer.PlateFaded
	-- (A count come up on a plate already faded.)
	for _, part in ipairs({ "KillPlates", "QuestMobs" }) do
		local counts = Farmer(part)
		if counts and counts.Show then
			hooksecurefunc(counts, "Show", function(_, plate)
				if plate and shares[plate] then FadeCounts(plate) end
			end)
		end
	end
	ns.FeatureLoop(CreateFrame("Frame"), farmer.Look, function() return true end, EVERY)
end)
