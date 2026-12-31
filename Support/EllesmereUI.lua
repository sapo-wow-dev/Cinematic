-- Cinematic: EllesmereUI, a whole-UI suite: one addon per part, each set up
-- only once it has loaded. It swaps the game's unit frames, action bars and
-- the like for its own, which fade with the frames they stand in for and
-- follow the same rows on the Standard Frames page. Its parts with no game
-- frame to follow get rows of their own on the Advanced Frames page.
--
-- It sets its frames' alpha all the time (target changes, combat, mouseover):
-- its own frames are hooked, and game frames it sets are checked every frame.
-- Its Skyriding HUD follows the Encounter bar row, its Mythic+ tools get rows
-- of their own, and its tooltip and minimap looks, its AFK
-- screen, its action buttons' texts and its group frames (Heal Vision) each
-- have an Addon Conflicts row against Cinematic's. What the addon kit finds
-- different with it loaded is declared near the end (ns.AddonKitExpect).
local _, ns = ...
local _, hooksecurefunc, C_Timer = ns.TimedFile("Support/EllesmereUI.lua")
local L = ns.L

-- A frame by its Unlock Mode entry, which hands it out: most of its parts'
-- frames have no name.
local function UnlockFrame(key)
	local eui = _G.EllesmereUI
	local elems = type(eui) == "table" and eui._unlockRegisteredElements
	local elem = type(elems) == "table" and elems[key]
	if type(elem) ~= "table" or type(elem.getFrame) ~= "function" then
		return nil
	end
	local ok, frame = pcall(elem.getFrame)
	return ok and type(frame) == "table" and frame or nil
end

-- A row's match (it's asked about each unnamed frame): whether the frame is
-- one of these entries'. Looked up once per scan.
local function MatchUnlockFrames(keys)
	local frames, lookedAt = {}, nil
	return function(frame)
		local now = GetTime()
		if lookedAt ~= now then
			lookedAt = now
			wipe(frames)
			for _, key in ipairs(keys) do
				local found = UnlockFrame(key)
				if found then
					frames[found] = true
				end
			end
		end
		return frames[frame] or false
	end
end

-- Advanced Frames rows: one frame (or one kind of numbered frame) each.
-- (from: the row that held it with others till 2026-11-12, whose settings it
-- starts with: ns.SplitAddonRows. bar: a bar row for the built-in profiles'
-- modules.)
local rows = {}
for _, bar in ipairs({ 6, 7, 8, 9, 10 }) do
	rows[#rows + 1] = {
		key = "euiBar" .. bar, from = "euiBars", addon = "EllesmereUIActionBars", bar = true,
		label = "EllesmereUI Action Bar " .. bar, short = "EllesmereUI bar " .. bar,
		about = L["its action bar %d"]:format(bar),
		names = { "EABBar_Bar" .. bar },
	}
end
-- (Its QoL displays, a row each: name, label.)
local QOL = {
	{ "EUI_SecondaryStats", "Secondary Stats", "its secondary stats display" },
	{ "EUI_FPSCounter", "FPS Counter", "its FPS counter" },
	{ "EllesmereUIBattleResIcon", "Battle Res", "its battle res display" },
	{ "EllesmereUIBloodlustIcon", "Bloodlust", "its Bloodlust display" },
	{ "EUI_MovementAlertFrame", "Movement Alert", "its movement alert" },
	{ "EUI_TimeSpiralFrame", "Time Spiral", "its Time Spiral display" },
	{ "EUI_GatewayShardFrame", "Gateway Shard", "its Gateway Shard display" },
	{ "EUI_CharacterCrosshair", "Crosshair", "its crosshair" },
}
for _, entry in ipairs(QOL) do
	rows[#rows + 1] = {
		key = "eui" .. entry[2]:gsub("%s", ""), from = "euiQoL", addon = "EllesmereUIQoL",
		label = "EllesmereUI " .. entry[2], short = "EllesmereUI " .. entry[2]:lower(),
		about = L[entry[3]],
		names = { entry[1] },
		noRectHover = entry[1] == "EUI_CharacterCrosshair" or nil,
	}
end
-- (Its buff reminders' anchors, a row each: name, label.)
for _, entry in ipairs({
	{ "EABR_Anchor", "Buff Reminders" }, { "EABR_CombatAnchor", "Combat Reminders" },
	{ "EABR_TalentAnchor", "Talent Reminders" }, { "EABR_BeaconAnchor", "Beacon Reminders" },
	{ "EABR_CursorAnchor", "Cursor Reminders" },
}) do
	rows[#rows + 1] = {
		key = "eui" .. entry[2]:gsub("%s", ""), from = "euiReminders", addon = "EllesmereUIAuraBuffReminders",
		label = "EllesmereUI " .. entry[2], short = "EllesmereUI " .. entry[2]:lower(),
		about = L["its missing-buff reminders"],
		-- (The raid buff you can cast sits at the buff reminders' spot as a
		-- clickable icon of its own, not a child of that anchor.)
		names = entry[1] == "EABR_Anchor" and { entry[1], "EABR_ProviderCast" } or { entry[1] },
		noRectHover = entry[1] == "EABR_CursorAnchor" or nil,
	}
end
for _, known in ipairs(rows) do
	known.suite, known.hookAlpha = "EllesmereUI", true
	table.insert(ns.ADDON_FRAMES, known)
end

for _, known in ipairs({
	{
		-- (Retail only, new in its v10.2.3. The icon you can cast has a secure
		-- button of its own over it, not a child of the strip: on the same row,
		-- so it takes no clicks while the strip is faded, and hovering it brings
		-- the strip up.)
		key = "euiRaidBuffOverview", addon = "EllesmereUIAuraBuffReminders",
		label = "EllesmereUI Raid Buff Overview", short = "EllesmereUI raid buffs",
		about = L["its overview of your group's raid buffs"],
		names = { "EllesmereUIRaidBuffOverview", "EllesmereUIRaidBuffOverviewCast" },
	},
	{
		key = "euiCooldowns", addon = "EllesmereUICooldownManager", bar = true,
		label = "EllesmereUI Cooldown Manager", short = "EllesmereUI cooldowns",
		about = L["its cooldown bars"],
		-- (And its tracked buff bars, made on UIParent: ECME_TBBWrap1...)
		patterns = { "^ECME_CDMBar_", "^ECME_TBBWrap%d+$" },
	},
	{
		key = "euiTotemBar", from = "euiResource", addon = "EllesmereUIResourceBars",
		label = "EllesmereUI Totem Bar", short = "EllesmereUI totem bar",
		about = L["its totem bar"],
		names = { "ERB_TotemBarFrame" },
	},
	{
		key = "euiCallTotemBar", from = "euiResource", addon = "EllesmereUIResourceBars",
		label = "EllesmereUI Call Totem Bar", short = "EllesmereUI call totem bar",
		about = L["its call totem bar"],
		names = { "ERB_CallTotemBarFrame" },
	},
	{
		key = "euiMeters", addon = "EllesmereUIDamageMeters",
		label = "EllesmereUI Damage Meters", short = "EllesmereUI meters",
		about = L["its meter windows"],
		-- (And its spell history strip and window and its combat timer, each
		-- on UIParent beside the meters.)
		names = { "EllesmereUIDMIconHistoryFrame", "EllesmereUIDMBarHistory", "EllesmereUIDMStandaloneTimer" },
		patterns = { "^EllesmereUIDMFrame%d+$" },
	},
	{
		key = "euiDataBars", addon = "EllesmereUIDataBars", bar = true,
		label = "EllesmereUI Data Bars", short = "EllesmereUI data bars",
		about = L["its data bars"],
		patterns = { "^EllesmereUIDataBarsBar%d+$" },
	},
	{
		-- (Unnamed and not taking the mouse, so /cine add can't find it.)
		key = "euiDistance", addon = "EllesmereUIQoL",
		label = "EllesmereUI Target Distance", short = "EllesmereUI distance",
		about = L["its target distance (range) text"],
		match = MatchUnlockFrames({ "EUI_TargetDistance" }),
	},
	{
		key = "euiCombatText", addon = "EllesmereUIQoL",
		label = "EllesmereUI Self Combat Text", short = "EllesmereUI combat text",
		about = L["its combat text over your character"],
		match = MatchUnlockFrames({ "EUI_SelfCombatText" }),
	},
	-- Forever Essentials' parts, a row each. (bar: rows the built-in profiles'
	-- modules count as bars, as the row they come from was.)
	{
		key = "euiThreatMeter", from = "euiEssentials", addon = "EllesmereUIForeverEssentials", bar = true,
		label = "EllesmereUI Threat Meter", short = "EllesmereUI threat meter",
		about = L["its threat meter"],
		names = { "EllesmereUIThreatMeterFrame" },
	},
	{
		key = "euiJunkList", from = "euiEssentials", addon = "EllesmereUIForeverEssentials", bar = true,
		label = "EllesmereUI Junk List", short = "EllesmereUI junk list",
		about = L["its junk list"],
		names = { "EllesmereUIJunkList" },
	},
	{
		-- (Unnamed: found by its Unlock Mode entry.)
		key = "euiFlightTimer", from = "euiEssentials", addon = "EllesmereUIForeverEssentials", bar = true,
		label = "EllesmereUI Flight Timer", short = "EllesmereUI flight timer",
		about = L["its flight timer"],
		match = MatchUnlockFrames({ "EUI_FlightTimer" }),
	},
	{
		key = "euiLootFeed", from = "euiEssentials", addon = "EllesmereUIForeverEssentials", bar = true,
		label = "EllesmereUI Loot Feed", short = "EllesmereUI loot feed",
		about = L["its loot feed"],
		match = MatchUnlockFrames({ "EUI_LootFeed" }),
	},
	-- Its displays drawn on UIParent with no game frame to follow, a row
	-- each (found 2026-11-19 by addon-check's every-frame check).
	{
		key = "euiCursor", addon = "EllesmereUIQoL",
		label = "EllesmereUI Cursor Circle", short = "EllesmereUI cursor",
		about = L["its circle around the mouse cursor"],
		names = { "EllesmereUICursorFrame" }, noRectHover = true,
	},
	{
		key = "euiCursorTrail", addon = "EllesmereUIQoL",
		label = "EllesmereUI Cursor Trail", short = "EllesmereUI cursor trail",
		about = L["its trail behind the mouse cursor"],
		names = { "ECL_TrailContainer" }, noRectHover = true,
	},
	{
		key = "euiCursorCast", addon = "EllesmereUIQoL",
		label = "EllesmereUI Cursor Cast Ring", short = "EllesmereUI cursor cast",
		about = L["its cast ring around the mouse cursor"],
		names = { "ECL_CastRoot" }, noRectHover = true,
	},
	{
		key = "euiCursorGCD", addon = "EllesmereUIQoL",
		label = "EllesmereUI Cursor GCD Ring", short = "EllesmereUI cursor GCD",
		about = L["its global cooldown ring around the mouse cursor"],
		names = { "ECL_GCDRoot" }, noRectHover = true,
	},
	{
		key = "euiGCDBar", addon = "EllesmereUIResourceBars",
		label = "EllesmereUI GCD Bar", short = "EllesmereUI GCD bar",
		about = L["its global cooldown bar"],
		names = { "ERB_GCDBarFrame" },
	},
	{
		key = "euiActiveForm", addon = "EllesmereUIForeverEssentials",
		label = "EllesmereUI Active Form", short = "EllesmereUI form",
		about = L["its icon for your active form, stance or aspect"],
		names = { "EllesmereUIActiveForm" },
	},
	{
		key = "euiAfkScreen", addon = "EllesmereUI",
		label = "EllesmereUI AFK Screen", short = "EllesmereUI AFK screen",
		about = L["its screen while you're away"],
		names = { "EllesmereUIAfkScreen" },
	},
	-- (Its raid tools windows are secure, shown by its own state driver: only
	-- their alpha is set, never shown or hidden.)
	{
		key = "euiRaidToolsGroup", addon = "EllesmereUIQoL",
		label = "EllesmereUI Raid Tools: Group", short = "EllesmereUI raid group tools",
		about = L["its raid tools' group window"],
		names = { "EllesmereUIRaidToolsGroup" },
	},
	{
		key = "euiRaidToolsMarkers", addon = "EllesmereUIQoL",
		label = "EllesmereUI Raid Tools: Markers", short = "EllesmereUI raid markers",
		about = L["its raid tools' markers window"],
		names = { "EllesmereUIRaidToolsMarkers" },
	},
	{
		key = "euiRaidToolsIcon", addon = "EllesmereUIQoL",
		label = "EllesmereUI Raid Tools Icon", short = "EllesmereUI raid tools icon",
		about = L["its raid tools' folded-up icon"],
		names = { "EllesmereUIRaidToolsIcon" },
	},
	-- Its Mythic+ tools, a row each: the key timer (on UIParent, over the
	-- quest tracker, in place of the game's timer there but with its own
	-- counts), and its bars found by their Unlock Mode entries (no names).
	{
		key = "euiMythicTimer", addon = "EllesmereUIMythicTimer",
		label = "EllesmereUI Mythic+ Timer", short = "EllesmereUI M+ timer",
		about = L["its Mythic+ key timer"],
		names = { "EllesmereUIMythicTimerStandalone" },
	},
	{
		key = "euiKickBars", addon = "EllesmereUIMythicTimer",
		label = "EllesmereUI Kick Tracker", short = "EllesmereUI kick tracker",
		about = L["its bars for your group's interrupts"],
		match = MatchUnlockFrames({ "EMT_KickBars" }),
	},
	{
		key = "euiTargetedSpells", addon = "EllesmereUIMythicTimer",
		label = "EllesmereUI Targeted Spell Bars", short = "EllesmereUI targeted spells",
		about = L["its cast bars for enemies casting nearby"],
		match = MatchUnlockFrames({ "EMT_TargetedSpellBars" }),
	},
	{
		key = "euiTargetCastBar", addon = "EllesmereUIMythicTimer",
		label = "EllesmereUI Target Cast Bar", short = "EllesmereUI target cast",
		about = L["its own cast bar for your target"],
		match = MatchUnlockFrames({ "EMT_TargetCastBar" }),
	},
	{
		key = "euiFocusCastBar", addon = "EllesmereUIMythicTimer",
		label = "EllesmereUI Focus Cast Bar", short = "EllesmereUI focus cast",
		about = L["its own cast bar for your focus"],
		match = MatchUnlockFrames({ "EMT_FocusCastBar" }),
	},
}) do
	known.suite, known.hookAlpha = "EllesmereUI", true
	table.insert(ns.ADDON_FRAMES, known)
end

-- Its unit frames have no row here: they follow the game's on the Interface
-- page's Unit Frames icon. A note says so, so they're not looked for on this page.
table.insert(ns.ADDON_NOTES, {
	addon = "EllesmereUIUnitFrames", label = "Unit Frames",
	works = L["Follow the game's rows"],
	about = L["Its unit frames fade with the matching rows on the Interface page's Unit Frames icon."],
})

-- The core: its visibility pass sets its frames' alpha (and some of the
-- game's) a frame after target changes and the like. Fade them again
-- straight after, from its own list of visibility updates (kept last in it:
-- its parts may add theirs later), and check every frame for the rest.
-- The game's frames it sets the alpha of (its visibility pass), and its cooldown manager's viewers
-- (the cooldowns group): the only ones the every-frame check has to look at. Its own frames are
-- hooked, so their writes are followed at once; every other frame we follow (chat, other addons'
-- frames) isn't its doing. ownsync run q354a, 2026-12-23: 85 own-alpha frames, 42 hooked.
local EVERY_FRAME = { MicroMenuContainer = true, BagsBar = true, Minimap = true, ObjectiveTrackerFrame = true }
function ns.EllesmereEveryFrame(entry)
	return EVERY_FRAME[entry.name] or entry.group == "cooldowns" or false
end

ns.WhenAddonLoads("EllesmereUI", function()
	ns.syncEveryFrame = true
	ns.syncFilter = ns.EllesmereEveryFrame
	ns.FollowOwnAlpha({ "MicroMenuContainer", "BagsBar", "Minimap", "ObjectiveTrackerFrame" })
	-- (Its cooldown manager sets the game's cooldown viewers' alpha, which
	-- can't be hooked, from a second list run after the first: joined once,
	-- at the first scan, after its parts have joined. It can't be left.)
	local eui = _G.EllesmereUI
	if type(eui) ~= "table" then
		return
	end
	local followingVisEdges = false
	ns.AddScanner(function()
		if type(eui.RegisterVisibilityUpdater) == "function"
			and type(eui.UnregisterVisibilityUpdater) == "function" then
			eui.UnregisterVisibilityUpdater(ns.SyncOwnAlphas)
			eui.RegisterVisibilityUpdater(ns.SyncOwnAlphas)
		end
		if not followingVisEdges and type(eui.RegisterVisEdge) == "function" then
			followingVisEdges = true
			eui.RegisterVisEdge(ns.SyncOwnAlphas)
		end
	end)
end)

-- A 3D portrait is a PlayerModel, and a model doesn't take its frame's alpha:
-- the face stayed up round a faded frame (a player, 2026-12-19; run q480f).
-- EllesmereUI writes its own visibility alpha onto the model, never ours, and
-- writes it back to 1 on a target change, so both SetAlphas are followed:
--   player (the frame sits in a wrapper EllesmereUI fades): theirs x the frame's
--   the others (it fades the frame itself): the lower of the two
-- A secret alpha (low health) goes on as it is: no math on it.
-- Cost: two or three reads and one SetAlpha per write to one of these frames or
-- its model (fade steps, nothing at rest); with no 3D portrait, three reads.
local FollowPortraits
do
	local FRAMES = { "Player", "Pet", "Target", "TargetTarget", "Focus", "FocusTarget" }
	-- (The following itself is PortraitModels.lua's ns.FollowModelAlpha, shared with
	-- the other addons' 3D portraits; here the wrapper's product rule.)
	local function Wrapped(frame) return frame._visWrap end

	-- The frame's model, followed from the first time it's there (made when the
	-- portrait is first set to 3D).
	local function Follow(frame)
		local portrait = frame.Portrait
		local backdrop = portrait and portrait.backdrop
		local model = backdrop and backdrop._3d
		if model then ns.FollowModelAlpha(frame, model, Wrapped) end
		return model
	end

	function FollowPortraits()
		local hooked = {}
		local function Scan()
			for _, unit in ipairs(FRAMES) do
				local frame = _G["EllesmereUIUnitFrames_" .. unit]
				if frame then
					if not hooked[frame] then
						hooked[frame] = true
						-- (Only to find a model made later: following it is the helper's.)
						ns.TimedHook("Support/EllesmereUI.lua", frame, "SetAlpha", function()
							Follow(frame)
						end)
					end
					Follow(frame)
				end
			end
		end
		Scan()
		ns.AddScanner(Scan)
	end
end

ns.WhenAddonLoads("EllesmereUIUnitFrames", function()
	FollowPortraits()
	ns.FadeWithRows({
		{ "player", "player", "EllesmereUIUnitFrames_Player", "EllesmereUIUnitFrames_Pet" },
		{ "target", "target", "EllesmereUIUnitFrames_Target" },
		{ "tot", "target", "EllesmereUIUnitFrames_TargetTarget" },
		{ "focus", "target", "EllesmereUIUnitFrames_Focus", "EllesmereUIUnitFrames_FocusTarget" },
		{ "buffs", "buffs", "EllesmereUIPlayerAuraBars_Buffs", "EllesmereUIPlayerAuraBars_Debuffs" },
	})
	-- Its custom buff and debuff bars (EllesmereUIPlayerAuraBars_CustomBuff1...,
	-- numbered from 1 as you add them, each on UIParent): with the Buffs row.
	local custom = {}
	for i = 1, 20 do
		custom[#custom + 1] = "EllesmereUIPlayerAuraBars_CustomBuff" .. i
		custom[#custom + 1] = "EllesmereUIPlayerAuraBars_CustomDebuff" .. i
	end
	ns.FadeWithRow("buffs", "buffs", custom, true, true)
	-- Their icons are the game's AuraContainer buttons, whose IsVisible is secret
	-- even out of a fight, so the buffs' icon check never found one under the
	-- mouse: the tooltip came up, the bar didn't (B333, run qcfad 2026-12-31).
	-- Hovered by the bar's rect instead, as FlareUI's. Cost: one rect asked per
	-- bar, where every icon's was.
	ns.HOVER_BY_RECT.EllesmereUIPlayerAuraBars_Buffs = true
	ns.HOVER_BY_RECT.EllesmereUIPlayerAuraBars_Debuffs = true
	for _, name in ipairs(custom) do ns.HOVER_BY_RECT[name] = true end
	ns.AddPortraitFrame("EllesmereUIUnitFrames_Player")
end)

ns.WhenAddonLoads("EllesmereUIActionBars", function()
	ns.FadeWithRows({
		{ "mainbar", "bars", "EABBar_MainBar" },
		{ "bottomleft", "bars", "EABBar_Bar2" },
		{ "bottomright", "bars", "EABBar_Bar3" },
		{ "right1", "sidebars", "EABBar_Bar4" },
		{ "right2", "sidebars", "EABBar_Bar5" },
		{ "pet", "bars", "EABBar_PetBar" },
		{ "stance", "bars", "EABBar_StanceBar" },
		{ "xp", "bars", "EllesmereEAB_XPBar" },
		{ "rep", "bars", "EllesmereEAB_RepBar", "EllesmereEAB_FavorBar" },
	})
	-- It keeps retail's main bar at alpha 0.
	ns.LeaveAlone({ "MainActionBar" })

	-- The end caps (gryphons) it draws on its bag bar and micro menu sit on a
	-- frame of its own under its follower (EllesmereEAB_BagBar / _MicroBar), not
	-- on the game's bar, and it copies a bar's alpha onto them only from its own
	-- fader (a table private to it). Our fade writes the bar's alpha itself, so
	-- the caps stayed up round a hidden bar (bug list B83, a player 2026-12-17;
	-- run q34bc, Forever, EUI 10.2: bars at 0, caps at 1). Each time the game's
	-- bar's alpha is set, the same is set on its cap frame.
	-- Cost: one SetAlpha per write to those two bars (a fade step, not per
	-- frame at rest); the frame is found by a children walk at most once a
	-- second while there is none (a table or two, nothing once found).
	local CAP_BARS = {
		{ game = "BagsBar", holder = "EllesmereEAB_BagBar" },
		{ game = "MicroMenuContainer", holder = "EllesmereEAB_MicroBar" },
	}
	-- (Its cap frame: two textures and no children; on the micro menu it is one
	-- level down, under a frame of its own over the menu's buttons.)
	local function CapFrame(holder)
		local function Look(parent)
			for _, kid in ipairs({ parent:GetChildren() }) do
				if kid:GetNumRegions() == 2 and kid:GetNumChildren() == 0 then return kid end
			end
		end
		local found = Look(holder)
		if found then return found end
		for _, kid in ipairs({ holder:GetChildren() }) do
			found = Look(kid)
			if found then return found end
		end
	end
	local function SyncCap(bar, alpha)
		local host = bar.host
		if not host then
			local now = GetTime()
			if now < bar.next then return end
			bar.next = now + 1
			local holder = _G[bar.holder]
			host = holder and CapFrame(holder)
			if not host then return end
			bar.host = host
			local game = _G[bar.game]
			alpha = game and game:GetAlpha() or alpha
		end
		if type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
			host:SetAlpha(alpha)
		end
	end
	for _, bar in ipairs(CAP_BARS) do
		bar.next = 0
		local game = _G[bar.game]
		if type(game) == "table" and game.SetAlpha then
			ns.TimedHook("Support/EllesmereUI.lua", game, "SetAlpha", function(_, alpha) SyncCap(bar, alpha) end)
		end
	end
	-- (Caps built after the bar's last write: found with the scan, set to the bar's now.)
	ns.AddScanner(function()
		for _, bar in ipairs(CAP_BARS) do
			if not bar.host then
				local game = _G[bar.game]
				if game then SyncCap(bar, game:GetAlpha()) end
			end
		end
	end)
end)

-- Its frames standing in for the game's, linked as those parts (Addon Frame
-- Links: FrameLinks.lua), by its addon -> part -> its frame's name. Looked
-- up with each scan till found: most are made after loading.
local LINKS = {
	EllesmereUIUnitFrames = {
		unitplayer = "EllesmereUIUnitFrames_Player", unitpet = "EllesmereUIUnitFrames_Pet",
		unittarget = "EllesmereUIUnitFrames_Target", unittot = "EllesmereUIUnitFrames_TargetTarget",
		unitfocus = "EllesmereUIUnitFrames_Focus", unitfocustot = "EllesmereUIUnitFrames_FocusTarget",
		aurabuffs = "EllesmereUIPlayerAuraBars_Buffs", auradebuffs = "EllesmereUIPlayerAuraBars_Debuffs",
	},
	EllesmereUIMinimap = { mapzone = "_EBS_LocationBg", mapclock = "_EBS_ClockBg", mapcoords = "_EBS_CoordFrame" },
	EllesmereUICooldownManager = {
		cdessential = "ECME_CDMBar_cooldowns", cdutility = "ECME_CDMBar_utility", cdbuffs = "ECME_CDMBar_buffs",
	},
	EllesmereUIResourceBars = { prdbars = "EllesmereUIResourceBarsFrame", swingbars = "ERB_SwingTimerFrame" },
}
for addon, parts in pairs(LINKS) do
	ns.WhenAddonLoads(addon, function()
		ns.AddScanner(function()
			for part, name in pairs(parts) do
				local frame = _G[name]
				if type(frame) == "table" and type(frame.GetObjectType) == "function"
					and ns.Reachable(frame) then
					ns.ClaimLinkPart("EllesmereUI", part, frame)
				end
			end
		end)
	end)
end

-- Its raid and party frames fade with the game's on the Standard Frames page:
-- the raid ones (with its healer mana, boss and extra frames) as Players, the
-- party ones (unnamed) as Party frames.
ns.WhenAddonLoads("EllesmereUIRaidFrames", function()
	ns.FadeFoundByName("raidplayers", {
		"EllesmereUIRaidFrameContainer", "ERF_HealerMana", "ERFExtraFramesContainer", "ERFFriendlyBossContainer",
		-- (Its "your group number" label, on UIParent.)
		"ERF_PlayerGroup",
	})
	ns.AddPartyStandIn("EllesmereUI", function() return UnlockFrame("RF_PartyFrames") ~= nil end)
	ns.AddRaidStandIn("EllesmereUI", function() return _G.EllesmereUIRaidFrameContainer ~= nil end)
	-- Its party frames' 3D portraits: it sets them to the party holder's alpha
	-- times the member's range dimming, but only as either of its own changes. So
	-- on our fade they're set the same way: the dimming it keeps on the portrait's
	-- box (_rA1 in range, _rA2 out), picked by a secret answer while _rSecret.
	ns.AddModelFade(function(model)
		local box = model._bd
		if type(box) ~= "table" or box._3d ~= model then return nil end
		return function(face, alpha)
			if box._rSecret and face.SetAlphaFromBoolean then
				face:SetAlphaFromBoolean(box._rIn, alpha * box._rA1, alpha * box._rA2)
			else
				face:SetAlpha(alpha * (box._rA1 or 1))
			end
		end
	end)
	-- Its pet frames: a pet header in a screen-sized holder of no name, outside
	-- its raid container. With the Pets row.
	ns.FadeFoundByName("raidpets", { "ERFPetHeader" })
	ns.AddScanner(function()
		local party = UnlockFrame("RF_PartyFrames")
		if party and not ns.IsFaded(party) then
			ns.AddFoundFrame(party, "party", true, true)
		end
	end)
end)

-- Its nameplates are its own frames on the game's plates (its plate, or the
-- name over a friendly NPC), beside the game's unit frame, which it keeps at
-- alpha 0. The fade only reached that unit frame, so its plates popped up and
-- went at full as plates were switched on and off. Its frames on a plate fade
-- with it, as Plater's do: its alpha (target and range fading) times ours,
-- hooked (ns.SetPlateFrameAlpha). They're pooled and move from plate to plate: one moved takes the
-- alpha of the plate it lands on.
do
	local pieces = setmetatable({}, { __mode = "k" }) -- [game plate] = its frames on it (and how many children it had)
	local hooked = setmetatable({}, { __mode = "k" })
	local LABEL = "EllesmereUI plate SetAlpha hook"

	local function HookPiece(frame)
		if hooked[frame] then
			return
		end
		hooked[frame] = true
		ns.HookPlateFrame(frame, LABEL)
		hooksecurefunc(frame, "SetParent", function(self, parent)
			local unitFrame = type(parent) == "table" and ns.Reachable(parent)
				and parent.UnitFrame
			ns.SetPlateFrameAlpha(self, type(unitFrame) == "table" and unitFrame.cinematicAlpha or nil, LABEL)
		end)
	end

	-- Its frames on a plate: the plate's unnamed children but the game's own
	-- (the widgets and interact prompt it moves off the unit frame). Game
	-- frames' methods aren't hooked: that breaks the game's calls to them.
	-- Looked for again when the plate's number of children changes.
	local function Pieces(plate)
		local count = plate:GetNumChildren()
		local list = pieces[plate]
		if list and list.count == count then
			return list
		end
		list = { count = count }
		local unitFrame = plate.UnitFrame
		for _, child in ipairs({ plate:GetChildren() }) do
			if child ~= unitFrame and not child:GetName() and not (unitFrame and (child == unitFrame.WidgetContainer
				or child == unitFrame.SoftTargetFrame)) and ns.Reachable(child) then
				HookPiece(child)
				list[#list + 1] = child
			end
		end
		pieces[plate] = list
		return list
	end

	local function SetPlateAlpha(plate, alpha)
		for _, frame in ipairs(Pieces(plate)) do
			if frame:GetParent() == plate then
				ns.SetPlateFrameAlpha(frame, alpha, LABEL)
			end
		end
	end

	ns.WhenAddonLoads("EllesmereUINameplates", function()
		-- (Its Show Friendly Pets toggle writes the game's friendly pet and
		-- minion plate settings, which the Nameplates page's rows decide: our
		-- rows go on again after it, as for Platynator.)
		ns.FollowOthersPlateWrites("EllesmereUINameplates", "EllesmereUI")
		ns.AddPlateAlpha(SetPlateAlpha)
		-- A new plate's frames are put on it in its own handler, which runs
		-- after ours (Core: NAME_PLATE_UNIT_ADDED): give them the plate's
		-- alpha straight after, before they're drawn. That handler also sets
		-- the game's unit frame of a friendly plate to 1 if it's below 0.01
		-- (ours, faded): put ours back too, or the name flashed up for a
		-- frame on every plate coming into view (turning the camera round in
		-- a city).
		ns.AfterPlateAdded(function(plate)
			local unitFrame = plate.UnitFrame
			if unitFrame then
				SetPlateAlpha(plate, unitFrame.cinematicAlpha)
				if unitFrame.cinematicAlpha then
					unitFrame:SetAlpha(unitFrame.cinematicAlpha)
				end
			end
		end)
	end)
end

-- Its quest tracker: the game's skinned (with a background of its own), or
-- on WoW Forever its Custom Quest Tracker, a tracker of its own in place of
-- the game's (which it keeps at alpha 0). Its item buttons sit in a layer
-- outside it that takes its alpha, so they fade with it. Linked as the
-- Quest tracker's tracker (Quest Tracker page's Addon Frame Links).
-- The Quest Tracker page's "Show just that quest" and "Close the gaps" on its
-- custom tracker (ns.AddQuestFocusTracker). Its rows are pooled Buttons in
-- its scroll frame's child, each with its kind ("zone", "quest", "obj"), id
-- (a quest's rows: the quest ID) and the spot it put it at (lastX, lastY,
-- under the child's top). The quests a reveal shows stay; the rest of the
-- rows, the zone names, its header, background and scroll bar fade. Closing
-- the gaps moves those quests' rows up under the first row, quest under
-- quest, and puts them back at their own spots after (it sets a row's spot
-- again only when its own changes). Its item buttons (secure, in a layer of
-- their own, by screen position) aren't moved: a moved quest's button fades
-- for the while, as the game tracker's copies do; the others' with the rest.
local customItemLayer -- (found by the scan: the layer holding its item buttons)
do
	local QUEST_GAP = 6 -- between quests moved up (its units)
	local moved = {} -- [row] = true while not at its own spot
	local wanted, shifted, place = {}, {}, {} -- (kept, refilled each tick)
	local function ScrollChild(tracker)
		for _, part in ipairs({ tracker:GetChildren() }) do
			if part:GetObjectType() == "ScrollFrame" and part.GetScrollChild then
				return part, part:GetScrollChild()
			end
		end
	end
	local function ByY(a, b) return a.lastY < b.lastY end
	local function Put(row, y)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", row:GetParent(), "TOPLEFT", row.lastX or 0, -y)
	end
	local function Apply(othersAlpha, quests, timers, active)
		local tracker = _G.EUI_CustomQuestTracker
		if type(tracker) ~= "table" or not tracker.GetChildren then return false end
		local scroll, child = ScrollChild(tracker)
		if not child then return false end
		for _, part in ipairs({ tracker:GetChildren() }) do
			if part ~= scroll then ns.FadeRelative(part, othersAlpha) end
		end
		wipe(wanted)
		wipe(shifted)
		local found, top = false, nil
		for _, row in ipairs({ child:GetChildren() }) do
			if type(row.lastY) == "number" and row:IsShown() then
				local want = (row.kind == "quest" or row.kind == "obj")
					and (quests[row.id] or (timers and timers[row.id])) and true or false
				ns.FadeRelative(row, want and 1 or othersAlpha)
				if want then
					found = true
					wanted[#wanted + 1] = row
				end
				if not top or row.lastY < top then top = row.lastY end
			elseif row.cinematicOwnAlpha then
				-- (A row its pool hid while we had it faded (it hides the lines past
				-- those it uses): back to full, or it shows dim when reused, as it
				-- never sets a line's alpha (EllesmereUIQuestTracker_Custom.lua's
				-- AcquireLine). As OneMoreQuest's, ee30725e. The checkup 2026-12-09,
				-- fix card Tools/audits/2026-12-09-eui-hidden-rows.md. A field read a hidden row.)
				ns.FadeRelative(row, 1)
			end
		end
		-- Close the gaps: only while just those quests are wanted.
		local collapse = active and ns.db.questRevealOnlyThat and ns.db.questRevealCollapse and #wanted > 0
		wipe(place)
		if collapse then
			table.sort(wanted, ByY)
			-- (A quest's focus ring, left of its title, rises above it: its
			-- tracker starts the first quest that far down, or the clip cuts
			-- the ring off. The same here: its button is 6 over the title's
			-- font, sits 3 higher, and its art reaches half its size above.)
			local ring = wanted[1].focus
			if ring and ring:IsShown() then
				top = math.max(top, math.ceil(3 + ring:GetHeight() * 0.5))
			end
			local cursor, offset, lastID, bottom = top, 0, nil, nil
			for _, row in ipairs(wanted) do
				if row.id ~= lastID then
					if bottom then cursor = bottom + QUEST_GAP end
					offset = cursor - row.lastY
					lastID = row.id
				end
				local y = row.lastY + offset
				local height = row:GetHeight()
				bottom = math.max(bottom or 0, y + (type(height) == "number" and height or 0))
				if offset < -0.5 then
					place[row] = y
					shifted[row.id] = true
				end
			end
		end
		for row in pairs(moved) do
			if not place[row] then
				Put(row, row.lastY)
				moved[row] = nil
			end
		end
		for row, y in pairs(place) do
			Put(row, y)
			moved[row] = true
		end
		-- Its item buttons, by their quest.
		if customItemLayer then
			for _, button in ipairs({ customItemLayer:GetChildren() }) do
				if button.questID then
					local want = quests[button.questID] or (timers and timers[button.questID])
					ns.FadeRelative(button, want and (shifted[button.questID] and 0 or 1) or othersAlpha)
				end
			end
		end
		ns.questFocusOthersUp = othersAlpha < 1 or next(moved) ~= nil or next(shifted) ~= nil
		return found
	end
	ns.WhenAddonLoads("EllesmereUIQuestTracker", function()
		ns.AddQuestFocusTracker(Apply, "EllesmereUI", function()
			local tracker = _G.EUI_CustomQuestTracker
			return type(tracker) == "table" and tracker.IsShown and ns.Flag(tracker:IsShown())
		end)
	end)
end

ns.WhenAddonLoads("EllesmereUIQuestTracker", function()
	ns.FadeWithRows({ { "quests", "quests", "EllesmereUIQTBackground", "EUI_CustomQuestTracker" } })
	ns.AddScanner(function()
		local tracker = _G.EUI_CustomQuestTracker
		if type(tracker) == "table" and type(tracker.GetObjectType) == "function" then
			ns.ClaimLinkPart("EllesmereUI", "questtracker", tracker)
			-- (On retail it holds the game's tracker at 0 and keeps its dungeon
			-- boss list and zone widgets up by having them ignore that
			-- (EllesmereUIQuestTracker_Skin.lua SetKept): they follow the Quest
			-- tracker row's fade, not that 0. B190; Tools/offline/euikeptscenario.lua.)
			local game = _G.ObjectiveTrackerFrame
			if ns.isRetail and type(game) == "table" and not ns.heldRoots[game] then
				ns.heldRoots[game] = function()
					local alpha = game:GetAlpha()
					return not (issecretvalue and issecretvalue(alpha)) and alpha == 0
				end
				-- (Drawn again now: faded before this, they'd wait for the row's next fade.)
				for _, entry in ipairs(ns.managed) do
					if entry.frame == game then ns.SetEntryAlpha(entry, entry.alpha) end
				end
			end
			-- (Its item buttons' layer: on UIParent, unnamed, holding buttons
			-- that each know their quest and have a cooldown.)
			-- (It hands the layer out itself, made with the tracker: qb312 found it
			-- only by its children, 4 s after the first hover.)
			local eqt = _G.EllesmereUIQuestTracker
			if not customItemLayer and type(eqt) == "table" and type(eqt.CustomItemLayer) == "table"
				and ns.Reachable(eqt.CustomItemLayer) then
				customItemLayer = eqt.CustomItemLayer
			end
			if not customItemLayer then
				-- (Forbidden frames first: even asking one its name errors.)
				-- (Also by its click overlay, a button with Arm and Resolve: made at
				-- the first hover, when no item button may be up yet.)
				for _, layer in ipairs({ UIParent:GetChildren() }) do
					if ns.Reachable(layer) and not layer:GetName() then
						for _, child in ipairs({ layer:GetChildren() }) do
							if type(child) == "table" and ns.Reachable(child)
								and ((child.questID ~= nil and child.cd) or (child.Arm and child.Resolve)) then
								customItemLayer = layer
								break
							end
						end
						if customItemLayer then break end
					end
				end
			end
			-- The mouse on its click overlay or an item button is on the tracker:
			-- they sit on that layer, outside it, and the hover dropped while its
			-- quest card was up, so it faded under the mouse (a player,
			-- 2026-12-17; Dev/EuiQuestHoverTest.lua).
			if customItemLayer and ns.hoverStandIn[customItemLayer] ~= tracker then
				ns.hoverStandIn[customItemLayer] = tracker
				ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1
			end
		end
	end)
end)

-- Its cooldown manager pins the game's Essential and Utility bars onto its own
-- and places their icons itself, with its own spacing: the Cooldown Manager
-- page's Close the gaps stands aside (moving them spread them out and off
-- to the right).
local function CooldownsTheirs()
	local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	return isLoaded("EllesmereUICooldownManager") and "EllesmereUI" or nil
end
ns.AddFeatureYield("cooldownCenter", CooldownsTheirs)
-- Its icons keep their slots, so an icon our page fades leaves an empty spot
-- (a player's 3rd cooldown "disappeared", 2026-11-16: Smart set had picked
-- When ready for it). The fades you didn't pick stand aside: Smart set's
-- picks and the Utility bar's built-in While recharging. A spell's or a
-- bar's mode set on the page still fades it.
ns.AddFeatureYield("cooldownDefaults", CooldownsTheirs)

-- Its icons stay children of the game's cooldown viewers (it only moves them onto
-- its bars), so they show only while the game's rows do too. Those start with In
-- combat off and its own row with it on: its bars never came up in fights (B346,
-- 2026-12-31). So the game's rows follow its row, ticks, rule and Always, while
-- they have nothing saved of their own; one that has keeps it, and the other
-- three then follow Essential Cooldowns, as without it.
-- Cost: ~50 table reads per settings change and frame scan, no garbage.
do
	local LEADER = "addon:euiCooldowns"
	local ROWS = { "cooldowns", "cooldownsutility", "cooldownsbuffs", "cooldownsbars" }
	local LISTS = { "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow",
		"worldShow", "cityShow", "groupShow", "instanceShow" }
	local function HasOwn(db, key)
		if db.rowFollow and db.rowFollow[key] ~= nil then return true end
		local rule = db.frameRules and db.frameRules[key]
		if type(rule) == "string" and rule:find("%S") then return true end
		for i = 1, #LISTS do
			local list = db[LISTS[i]]
			if type(list) == "table" and list[key] ~= nil then return true end
		end
		return false
	end
	-- Its row set to follow one of the game's, itself or through others: not back again.
	local function FollowsOurs(db)
		local at = db.rowFollow and db.rowFollow[LEADER]
		for _ = 1, 10 do
			if not at then return false end
			if ns.FOLLOW_WHILE_UNSET[at] then return true end
			at = db.rowFollow[at]
		end
		return true
	end
	local function FollowItsRow()
		local db = ns.db
		if not db then return end
		local essentialOwn = FollowsOurs(db) or HasOwn(db, "cooldowns")
		for i = 1, #ROWS do
			local key = ROWS[i]
			local follows = not essentialOwn and not HasOwn(db, key)
			ns.FOLLOW_DEFAULTS[key] = follows and LEADER or nil
		end
	end
	ns.WhenAddonLoads("EllesmereUICooldownManager", function()
		ns.ADDON_LEADERS[LEADER] = "euiCooldowns"
		for _, key in ipairs(ROWS) do ns.FOLLOW_WHILE_UNSET[key] = LEADER end
		FollowItsRow()
		ns.Listen("SETTINGS_CHANGED", FollowItsRow)
		ns.AddScanner(FollowItsRow)
	end)
end

-- Its resource bars ("Main Resources" on WoW Forever) stand in for the
-- personal bars, so they follow those rows on the Interface page's Personal Resources icon, as its unit
-- frames do theirs: its health bar the personal health bar, its power bar
-- and class resource the personal resource bar. (Till 2026-11-14 they were
-- one row of their own here, which started on Always when it was installed
-- after Cinematic: they never faded, and taking no mouse, /cine add couldn't
-- find them.) The bars sit in its 1x1 holder, never faded itself.
table.insert(ns.ADDON_NOTES, {
	addon = "EllesmereUIResourceBars", label = "Resource Bars",
	works = L["Follow the game's rows"],
	about = L["Its resource bars fade with the matching rows on the Interface page's Personal Resources icon."],
})

ns.WhenAddonLoads("EllesmereUIResourceBars", function()
	ns.FadeWithRows({
		{ "prd", "prd", "ERB_HealthBar" },
		{ "prdpower", "prdpower", "ERB_PrimaryBar", "ERB_SecondaryFrame" },
		{ "swing", "swing", "ERB_SwingTimerFrame" },
	})
	-- Its own cast bar in place of the game's: with the Cast bar row.
	ns.FadeWithRow("castbar", "castbar", { "ERB_CastBarFrame" }, true, true)
	-- Its mirror timers in place of the game's (breath, fatigue, Feign Death,
	-- and its battleground start and group countdown bars, made on UIParent as
	-- each is switched on): with the Breath bar row.
	ns.FadeWithRow("mirror", nil, { "ERB_Mirror_breath", "ERB_Mirror_fatigue", "ERB_Mirror_feign",
		"ERB_Mirror_pvp", "ERB_Mirror_countdown" })
end)

-- It moves the map out of the cluster and keeps the cluster at alpha 0, and
-- the calendar too (the tracking button and day/night dial, in the cluster,
-- go with it): it draws its own.
-- Its zone name bar is sized to the name, measured only when the name
-- changes: measured while the map is shrunk away (faded), the text reads far
-- too wide (it's never drawn smaller than a few pixels), and the bar stays
-- the width of the screen. So measure it again once the map has its size
-- back, the way it does (a frame later, once the text has its size again).
local function RefitLocationBar()
	local bar = _G._EBS_LocationBg
	if type(bar) ~= "table" or type(bar.GetRegions) ~= "function" then
		return
	end
	for _, region in ipairs({ bar:GetRegions() }) do
		if region:GetObjectType() == "FontString" then
			local width = region:GetStringWidth()
			if type(width) == "number" and width > 0 then
				bar:SetSize(width + 20, 18)
			end
			return
		end
	end
end

ns.WhenAddonLoads("EllesmereUIMinimap", function()
	ns.LeaveAlone({ "MinimapCluster", "GameTimeFrame" })
	ns.OnMinimapRestored(function()
		RefitLocationBar()
		C_Timer.After(0, RefitLocationBar)
	end)

	-- Its addon buttons menu: a panel on UIParent, made at the first click on
	-- its group button and anchored to it, on the map. The mouse on another
	-- addon's button in it wasn't on the minimap: the map faded, and the menu
	-- went where the faded map is parked, from under the mouse (a player,
	-- 2026-12-25; run qc2f9). So the menu stands in for the map for a hover,
	-- and while it's open the map stays up, with our button if it's in there.
	-- Cost: the scan's look ends once both are found; open or closed, one wake
	-- of the pass; one IsShown a pass while the map would be faded.
	local menu, toggle
	local function Wake() ns.WakeFramesPass("ellesmereui addon buttons menu") end
	local function FindMenu()
		if menu then return end
		local modules = type(_G.EllesmereUI) == "table" and _G.EllesmereUI._ModuleNS
		local module = type(modules) == "table" and modules.EllesmereUIMinimap
		local parts = type(module) == "table" and module.MinimapRowButtons
		if type(parts) ~= "function" then return end
		local ok, _, _, button, panel = pcall(parts)
		if not ok then return end
		if not toggle and type(button) == "table" and ns.Reachable(button) then
			toggle = button
			-- (After its own click handler, which makes the menu.)
			ns.TimedHookScript("Support/EllesmereUI.lua", toggle, "OnClick", FindMenu)
		end
		if type(panel) ~= "table" or not ns.Reachable(panel) then return end
		menu = panel
		ns.hoverStandIn[menu] = Minimap
		ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1
		ns.TimedHookScript("Support/EllesmereUI.lua", menu, "OnShow", Wake)
		ns.TimedHookScript("Support/EllesmereUI.lua", menu, "OnHide", Wake)
		Wake()
	end
	ns.AddScanner(FindMenu)
	local OPEN = L["EllesmereUI's addon buttons menu is open"]
	local function KeepUp()
		if menu and ns.Flag(menu:IsShown()) then return OPEN end
	end
	ns.KEEP_UP.Minimap = KeepUp
	ns.KEEP_UP.CinematicMinimapButton = KeepUp
end)

-- Its chat draws its panel, sidebar, border and tab strip in its own unnamed
-- frames on UIParent, so they don't fade with the chat frames. The panel and
-- sidebar are found through its per-chat-frame data; the rest by what
-- they're anchored to (those parts, or the tab dock).
-- (One that refuses our code in a fight is left alone: ns.Reachable. Its
-- anchors are counted with ns.NumPoints, which can be secret then.)
local function IsUsable(frame)
	return type(frame) == "table" and type(frame.GetObjectType) == "function"
		and type(frame.SetAlpha) == "function" and ns.Reachable(frame)
end

local function IsAnchoredTo(frame, targets)
	for i = 1, ns.NumPoints(frame) do
		local ok, _, relativeTo = pcall(frame.GetPoint, frame, i)
		if ok and relativeTo and targets[relativeTo] then
			return true
		end
	end
	return false
end

local function FindChat()
	local chatData = _G.EllesmereUI and _G.EllesmereUI._chatCFD
	if type(chatData) ~= "function" then
		return
	end
	local parts = {}
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local chatFrame = _G["ChatFrame" .. i]
		local ok, data = false, nil
		if chatFrame then
			ok, data = pcall(chatData, chatFrame)
		end
		if ok and type(data) == "table" then
			-- (Its panel draws the window's lines, not the chat frame: linked
			-- as the window's panel, a message peeking the window brings it up,
			-- its backdrop as the Chat page's Background says: FrameLinks.lua.
			-- The backdrop: the panel's own textures, and on WoW Forever the
			-- bronze boxes it builds on it. Its message frame is a child.)
			if IsUsable(data.bg) then
				local backdrop = {}
				for _, region in ipairs({ data.bg:GetRegions() }) do
					if region.GetObjectType and region:GetObjectType() == "Texture" then
						backdrop[#backdrop + 1] = region
					end
				end
				if IsUsable(data.fvHost) then backdrop[#backdrop + 1] = data.fvHost end
				ns.ClaimLinkPart("EllesmereUI", "chatwindow", data.bg, { window = chatFrame, backdrop = backdrop })
			end
			for _, key in ipairs({ "bg", "sidebar", "scrollBtn" }) do
				if IsUsable(data[key]) then
					parts[data[key]] = true
					ns.AddFoundFrame(data[key], "chat", true, true)
					if key ~= "bg" then ns.ClaimLinkPart("EllesmereUI", "chatbuttons", data[key]) end
				end
			end
		end
	end
	if not next(parts) then
		return
	end
	local dock = _G.GeneralDockManager
	if dock then
		parts[dock] = true
	end
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if IsUsable(frame) and not frame:GetName() and IsAnchoredTo(frame, parts) then
			if not ns.IsFaded(frame) then
				ns.AddFoundFrame(frame, "chat", true, true)
			end
			-- (Its tab strip lies over the dock, anchored to it.)
			if dock and IsAnchoredTo(frame, { [dock] = true }) then
				ns.ClaimLinkPart("EllesmereUI", "chattabs", frame)
			end
		end
	end
end

ns.WhenAddonLoads("EllesmereUIChat", function()
	ns.AddScanner(FindChat)
end)

-- Its Skyriding HUD (Blizz UI Enhanced): its own vigor charges and speed bar
-- in place of the game's, which sit in the Encounter bar: with that row.
ns.WhenAddonLoads("EllesmereUIBlizzardSkin", function()
	ns.FadeWithRow("encounter", "encounter", { "EllesmereUIDragonRidingAnchor" }, true, true)
end)

-- Its looks and its AFK screen against Cinematic's (Addon Conflicts rows).
-- Theirs: Cinematic's stands aside while its own is on. Ours: Cinematic's,
-- and its own held at alpha 0 where it can be found; its settings left be.
local function EuiDB()
	return type(_G.EllesmereUIDB) == "table" and _G.EllesmereUIDB or nil
end

local TOOLTIPS = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "EmbeddedItemTooltip" }

-- Its tooltip look on one tooltip: its background (an unnamed texture at the
-- very bottom of the tooltip's own BACKGROUND layer) and its border (an
-- unnamed backdrop frame laid over the tooltip). Ours on a tooltip is a plain
-- frame, not a backdrop one, so it's never among them.
local function TooltipSkinParts(tooltip, out)
	for _, region in ipairs({ tooltip:GetRegions() }) do
		if region:GetObjectType() == "Texture" and not region:GetName() then
			local layer, sub = region:GetDrawLayer()
			if layer == "BACKGROUND" and sub == -8 then out[#out + 1] = region end
		end
	end
	for _, child in ipairs({ tooltip:GetChildren() }) do
		if ns.Reachable(child) and not child:GetName()
			and child ~= tooltip.NineSlice and type(child.SetBackdrop) == "function" then
			local ok, _, relativeTo = pcall(child.GetPoint, child, 1)
			if ok and relativeTo == tooltip then out[#out + 1] = child end
		end
	end
end

ns.WhenAddonLoads("EllesmereUIBlizzardSkin", function()
	ns.AddConflict({ key = "style:tooltip", addon = "EllesmereUI", label = "Tooltip look", group = "style",
		noBoth = true, styleSwitch = "tooltipStyle",
		about = "How tooltips look: the Interface hub's Tooltip Style page, or EllesmereUI's tooltips",
		-- (On unless switched off, as it reads it.)
		theirs = function()
			local db = EuiDB()
			return not db or db.customTooltips ~= false
		end,
		ours = function() return ns.StyleOn("tooltipStyle") end,
		hide = function()
			local list = {}
			for _, name in ipairs(TOOLTIPS) do
				local tooltip = _G[name]
				if type(tooltip) == "table" and tooltip.GetRegions
					and ns.Reachable(tooltip) then
					TooltipSkinParts(tooltip, list)
				end
			end
			return list
		end,
		onPick = function() if ns.RefreshTooltipStyle then ns.RefreshTooltipStyle() end end })
end)

-- Its minimap: the Minimap Style page leaves it as it draws it
-- (Style/MinimapStyle.lua), unless this row says Ours.
ns.WhenAddonLoads("EllesmereUIMinimap", function()
	ns.AddConflict({ key = "style:minimap", addon = "EllesmereUI", label = "Minimap look", group = "style",
		noBoth = true,
		about = "Its minimap: left as EllesmereUI draws it, or also colored by the Style hub's Minimap " ..
			"page, which puts its ring and buttons in the theme's color",
		theirs = function() return true end,
		ours = function() return ns.StyleOn("minimapStyle") end,
		onPick = function() if ns.RefreshMinimapStyle then ns.RefreshMinimapStyle() end end })
end)

-- Its AFK screen (a full-screen card of its own while you're away, its
-- partyModeAfk setting) against Cinematic's AFK camera.
ns.WhenAddonLoads("EllesmereUI", function()
	ns.AddFeatureYield("scene:AFK", function()
		local db = EuiDB()
		return db and db.partyModeAfk and "EllesmereUI" or nil
	end, {
		key = "scene:AFK", addon = "EllesmereUI", label = "AFK scene", group = "scenes",
		ours = function() return ns.TriggerRowNow("AFK") ~= nil end, hide = { "EllesmereUIAfkScreen" },
		about = "What plays while you're away: Cinematic's AFK camera, or EllesmereUI's AFK screen",
	})
end)

-- Its action bars draw their own buttons, with key and macro texts set per
-- bar in its own options: the Standard Frames page's Hide keybinds and Hide
-- macro names never reached them, only the game's pet and stance buttons it
-- keeps in its bars. Those stand aside too, so its bars look one way.
ns.WhenAddonLoads("EllesmereUIActionBars", function()
	local function Theirs() return "EllesmereUI" end
	local row = ns.AddConflict({ key = "hideKeybinds", addon = "EllesmereUI", label = "Action button texts",
		group = "frames", noBoth = true,
		about = "Key and macro names on action buttons: the Standard Frames page's Hide keybinds and " ..
			"Hide macro names, or EllesmereUI's own per-bar settings",
		theirs = Theirs,
		ours = function() return ns.db and (ns.db.hideKeybinds or ns.db.hideMacroText) and true or false end,
		onPick = function() if ns.ApplyHideKeybinds then ns.ApplyHideKeybinds() end end })
	ns.AddFeatureYield("hideKeybinds", Theirs, row)
	ns.AddFeatureYield("hideMacroText", Theirs, row)
end)

-- Its party and raid frames stand in for the game's, which it hides: Heal
-- Vision (the game's frames only) had nothing to fade. Its nameplate part
-- (Heal Vision's plates) isn't touched by this.
ns.WhenAddonLoads("EllesmereUIRaidFrames", function()
	ns.AddFeatureYield("healVisionFrames", function() return "EllesmereUI" end, {
		key = "healVisionFrames", addon = "EllesmereUI", label = "Heal Vision on group frames", group = "frames",
		noBoth = true,
		about = "Heal Vision works on the game's party and raid frames, which EllesmereUI's own replace",
		ours = function() return ns.db and ns.HealVisionAny and ns.HealVisionAny() or false end,
		onPick = function() if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end end,
	})
end)

-- What the addon kit (Tools/addon-kit) is meant to find different with it
-- loaded, against the run with no addon (diff.py check EllesmereUI). Each
-- part hides or replaces the game's frames named here; its own fade with
-- the rows above. (Read from this file's text: literal strings only.)
-- Its frames linked as the game's parts (LINKS above, and its quest tracker).
ns.AddonKitExpect("EllesmereUI", "link.*", "*", "its frames claimed as the game's parts (LINKS)")
-- Action bars: the game's bars on its hidden parent, its own buttons in
-- their place; the game's pet and stance buttons moved into its bars.
ns.AddonKitExpect("EllesmereUIActionBars", "frame.*", "MultiBar*.*", "its own bars replace the game's (hidden parent)")
ns.AddonKitExpect("EllesmereUIActionBars", "frame.mainbar", "MainActionBar.alpha", "it keeps the main bar at 0")
ns.AddonKitExpect("EllesmereUIActionBars", "frame.mainbar", "MainMenuBarVehicleLeaveButton.parent",
	"its leave-vehicle button spot")
ns.AddonKitExpect("EllesmereUIActionBars", "frame.pet", "PetActionBar.parent", "its pet bar replaces the game's")
ns.AddonKitExpect("EllesmereUIActionBars", "frame.stance", "StanceBar.parent", "its stance bar replaces the game's")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.MultiBar*", "*", "its own bars replace the game's (hidden parent)")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.ActionButton_", "*", "the game's buttons hidden with their bar")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.MainActionBar", "alpha", "it keeps the main bar at 0")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.MainMenuBarVehicleLeaveButton", "parent",
	"its leave-vehicle button spot")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.PetActionBar", "parent", "its pet bar replaces the game's")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.PetActionButton_", "*", "the game's pet buttons in its pet bar")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.StanceBar", "parent", "its stance bar replaces the game's")
ns.AddonKitExpect("EllesmereUIActionBars", "touch.StanceButton_", "*", "the game's stance buttons in its stance bar")
ns.AddonKitExpect("EllesmereUIActionBars", "addons.yields", "hideKeybinds", "its bars' own texts: row above")
ns.AddonKitExpect("EllesmereUIActionBars", "addons.yields", "hideMacroText", "its bars' own texts: row above")
-- Unit frames and cast bar: the game's on a hidden parent of its own.
ns.AddonKitExpect("EllesmereUIUnitFrames", "frame.player", "PlayerFrame.*", "its player frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "frame.target", "TargetFrame.parent", "its target frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "frame.focus", "FocusFrame.parent", "its focus frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "frame.petframe", "PetFrame.parent", "its pet frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "touch.PlayerFrame", "*", "its player frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "touch.TargetFrame", "parent", "its target frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "touch.FocusFrame", "parent", "its focus frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "touch.PetFrame", "parent", "its pet frame replaces the game's")
ns.AddonKitExpect("EllesmereUIUnitFrames", "touch.PetFrameHappiness", "*", "hidden with the game's pet frame")
ns.AddonKitExpect("EllesmereUIResourceBars", "frame.castbar", "PlayerCastingBarFrame.parent",
	"its cast bar replaces the game's")
ns.AddonKitExpect("EllesmereUIResourceBars", "touch.PlayerCastingBarFrame", "parent", "its cast bar replaces the game's")
ns.AddonKitExpect("EllesmereUIResourceBars", "link.swingbars", "*", "its swing timer, claimed above (LINKS)")
-- Party and raid frames.
ns.AddonKitExpect("EllesmereUIRaidFrames", "touch.PartyFrame", "*", "its party frames replace the game's")
ns.AddonKitExpect("EllesmereUIRaidFrames", "touch.CompactPartyFrame", "alpha", "its party frames replace the game's")
ns.AddonKitExpect("EllesmereUIRaidFrames", "touch.CompactRaidFrameContainer", "*", "its raid frames replace the game's")
ns.AddonKitExpect("EllesmereUIRaidFrames", "addons.yields", "healVisionFrames", "its own group frames: row above")
-- Chat: its own window draws the lines (fed from the game's AddMessage by a
-- post-hook: ours still run), the game's buttons and tab dock at 0.
ns.AddonKitExpect("EllesmereUIChat", "frame.chat*", "*.alpha", "its own chat buttons and tabs in their place")
ns.AddonKitExpect("EllesmereUIChat", "touch.ChatFrame*Button", "alpha", "its own chat buttons in their place")
ns.AddonKitExpect("EllesmereUIChat", "touch.GeneralDockManager", "alpha", "its own tab strip in its place")
ns.AddonKitExpect("EllesmereUIChat", "touch.QuickJoinToastButton", "alpha", "its own chat buttons in their place")
ns.AddonKitExpect("EllesmereUIChat", "hook.ChatFrame1.AddMessage", "state", "its post-hook copies lines to its window")
-- (Its chat panels are made a moment after login: claimed then, FindChat.)
ns.AddonKitExpect("EllesmereUIChat", "link.chat*", "*", "its chat panel, buttons and tabs, claimed by FindChat")
ns.AddonKitExpect("EllesmereUIChat", "chat.linesOnly", "chatIsDefault", "false: its chat window draws the lines")
ns.AddonKitExpect("EllesmereUIChat", "chat.linesOnly", "linesOnly", "false: a message brings up its window")
-- Minimap: the map moved out of the cluster, the cluster and its parts at 0.
ns.AddonKitExpect("EllesmereUIMinimap", "touch.Minimap", "parent", "it moves the map out of the cluster")
ns.AddonKitExpect("EllesmereUIMinimap", "touch.MinimapCluster", "alpha", "it keeps the cluster at 0, drawing its own")
ns.AddonKitExpect("EllesmereUIMinimap", "touch.GameTimeFrame", "alpha", "its own calendar button")
ns.AddonKitExpect("EllesmereUIMinimap", "touch.MinimapCompassTexture", "*", "its own map border")
ns.AddonKitExpect("EllesmereUIMinimap", "touch.MinimapZoneText", "*", "its own zone name bar")
ns.AddonKitExpect("EllesmereUIMinimap", "touch.TimeManagerClockButton", "*", "its own clock")
ns.AddonKitExpect("EllesmereUIMinimap", "touch.AddonCompartmentFrame", "*", "its own addon buttons drawer")
-- Quest tracker (its custom one on Forever, the game's at 0) and cooldowns.
ns.AddonKitExpect("EllesmereUIQuestTracker", "frame.quests", "ObjectiveTrackerFrame.alpha", "its own tracker")
ns.AddonKitExpect("EllesmereUIQuestTracker", "touch.ObjectiveTrackerFrame", "alpha", "its own tracker")
ns.AddonKitExpect("EllesmereUICooldownManager", "frame.cooldownsbars", "BuffBarCooldownViewer.alpha",
	"its own buff bars")
ns.AddonKitExpect("EllesmereUICooldownManager", "touch.BuffBarCooldownViewer", "alpha", "its own buff bars")
ns.AddonKitExpect("EllesmereUICooldownManager", "addons.yields", "cooldown*", "its own icon spots: yields above")
-- Bags: the game's on a hidden parent; its toggles hooked (ToggleAllBags
-- replaced: it opens its own bags).
ns.AddonKitExpect("EllesmereUIBags", "touch.BankFrame", "parent", "its own bank window")
ns.AddonKitExpect("EllesmereUIBags", "touch.ContainerFrame*", "parent", "its own bag window")
ns.AddonKitExpect("EllesmereUIBags", "touch.*AllBags", "sameAsLogin", "it opens its own bags")
ns.AddonKitExpect("EllesmereUIBags", "touch.ToggleB*", "sameAsLogin", "it opens its own bags")
-- Game functions it post-hooks (hooksecurefunc: ours still run).
ns.AddonKitExpect("EllesmereUIBlizzardSkin", "*.InspectUnit", "*", "post-hook for its tooltip's item level")
ns.AddonKitExpect("EllesmereUIBlizzardSkin", "*.MerchantFrame_Update", "*", "post-hooks for its merchant window")
ns.AddonKitExpect("EllesmereUIForeverEssentials", "*.TakeTaxiNode", "*", "post-hook for its flight timer")

-- Its parts that draw only windows you open (bags and bank, group finder,
-- friends list) or a palette shown while you hold its key (Quickdraw): left
-- as they are. A note each, so they're not looked for on the Addons page.
for _, part in ipairs({
	{ "EllesmereUIBags", "Bags", "Its bag and bank windows open and close as you use them." },
	{ "EllesmereUIGroupFinder", "Group Finder", "Its Group Finder changes show only in the game's window." },
	{ "EllesmereUIFriends", "Friends", "Its friends list shows only in the game's window." },
	{ "EllesmereUIQuickdraw", "Quickdraw", "Its action palette shows only while you hold its key." },
}) do
	table.insert(ns.ADDON_NOTES, {
		addon = part[1], label = part[2],
		works = L["Left as it is"],
		about = L[part[3]],
	})
end
