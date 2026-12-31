-- Profiles: named sets of settings to switch between.
--
-- The settings themselves stay where they always were (ns.db, flat), so the
-- rest of the addon never knows about profiles. Each profile is stored as the
-- settings that differ from its base: the built-in profile's own values (the
-- defaults with its changes on top), or the defaults for the player's own.
-- Switching saves the one you're leaving and loads the next; so does logging
-- out. Every character uses the account's profile (db.profile) unless it's
-- been given one of its own (CinematicCharDB.profile); db.liveProfile is the
-- one whose settings are live, so logging in on a character with a different
-- one swaps them over. Built-in profiles keep your changes too, until you reset them, and
-- settings you never changed follow the built-in's values as they're updated.
--
-- Not part of a profile: the minimap button and its position, the on/off
-- switch, debug options, frames you added or stopped fading, zone and time
-- tint colours you picked, the master wheel's wheels and your own wheels, and things the addon keeps for itself (flight
-- times, the log, game settings it's holding).

local _, ns = ...
local CreateFrame = ns.TimedFile("Profiles/Profiles.lua")
local L = ns.L

local GLOBAL_KEYS = {
	enabled = true, minimapButton = true, addonCompartment = true, minimapAngle = true, logDetail = true, language = true,
	slashComplete = true, slashUsage = true, -- (SlashComplete.lua: the account's)
	menuBacking = true, -- (Skin.lua: a solid backing behind the settings window, the account's)
	masterWheelOrder = true, masterWheelOff = true, customWheels = true, wheelExtras = true, -- (Wheels pages)
	cameraScripts = true, -- (CameraScripts.lua: your scripts, the same in every profile)
	cdmRingCharges = true, -- (UI/CooldownRing.lua: the most charges seen per buff, a fact, not a setting)
	stylePreviewPos = true, -- (StylePages.lua: where you dragged the Style preview window)
	stylePreviewBack = true, stylePreviewFolded = true, stylePreviewOut = true, -- (StylePages.lua: the previews' backdrop pick, their sticky fold)
	dockSpots = true, -- (Skin.lua's DockBeside: where you dragged popped-out windows)
	ruleEditorOpen = true, -- (the old rule editor's lines opened past their +N: cleared as the new one opens)
	ruleEditorCat = true, ruleEditorUnit = true, -- (UI/RuleEditor.lua: the category and unit last shown)
	hubLastTab = true, -- (Options.lua's Select: the tab last open under each settings icon)
	hubLastLook = true, -- (the same: the look last open under each, for its Style tab)
	peeksLog = true, -- (/cine debug peeks log)
	addonSupportOff = true, -- (Addons page: supported addons switched off, AddonSupport.lua)
	craftVisionFilter = true, hiderSets = true, -- (Craft Vision's skipped items; the frame hider's lists: the user, 2026-12-24)
	conflictPicks = true, -- (Addon Conflicts: whose version plays, AddonSupport.lua)
	frameMethods = true, -- (Addon Conflicts: how a fought frame is held, Conflicts.lua)
	frameMaps = true, -- (Scan frames: the frames you turned on per addon, FrameMaps.lua)
	joinedFrames = true, -- (Addons: the boxes you added that fade with the row inside them, FrameGuess.lua)
	addonLooks = true, -- (Addons: what each addon had when last looked at, FrameGuess.lua)
	pinClick = true, pinClickSlot = true, -- (the pin key as a mouse click: a key binding, so the account's like the keys, Frames.lua)
	frameForce = true, frameKeysReset = true, frameForceAt = true, keyGroups = true, keyGroupTop = true, hoverKeyTop = true, -- (hoverKeyTop: ids of Hover Group keys, one count for every profile)
	keyGroupsSeeded = true, keyGroupsRowKeysMoved = true, keyGroupsFolded = true, tooltipKeysMoved = true, frameKeysResetV1 = true, -- (Keybinds page, Frames tab: rows hidden by their key, Frames.lua)
}
-- Lists kept as tables that belong to a profile (their defaults are in code;
-- see EnsureTables in Core.lua). Missing from a profile: emptied, which means defaults.
local PROFILE_TABLES = {
	"chatPeekTypes", "chatPeekChannelList", "combatShow", "calmShow", "quietShow", "camShow", "cineShow", "targetShow", "enemyShow",
	"friendlyShow", "bgShow", "worldShow", "cityShow", "groupShow", "instanceShow", "addonFrames", "gamepadPressButtons",
	"hoverGroups", "cooldownReadyOnly", "cooldownReadyEarly", "cooldownEarlyOn", "cooldownRechargeOnly", "cooldownNeedsPower",
	"cooldownReadyAnyTime",
	"cooldownGroupDefaults", "cooldownProcOnly", "cooldownMissingOnly", "cooldownAlwaysShow", "cooldownNeverShow", "cooldownBuffMode", "cooldownBuffGroups",
	"cooldownFlashReady",
	-- (the place groups and the rows' cells for them: CooldownRules.lua)
	"cooldownPlaceGroups", "cooldownSpellCells", "cooldownBuffCells", "cooldownGroupCells",
	"cooldownRowSettings", -- (the grid's Look: profiles skipped it, audit 2026-11-22)
	"frameRules", -- (none in any built-in profile: each starts with no Custom Visibility Rules)
	"rowFollow", -- (the grids' Follow: which row each follows; Cinema's mana bar its resource bar)
	"rowHiddenAlpha", -- (a row's own Opacity while hidden, its Rule editor: Frames.lua ns.RowHiddenAlpha)
	"prOwn", -- (each resource's own numbers, Mana, Rage...: UI/PersonalResources.lua. Not in db until one's changed)
	"rowWas", -- (what a line was before Never or its switch: UI/ShowRow.lua. Not in db until a click needs it)
	"tankHide", "healerHide", "damageHide", -- (the old Roles column's: loaded to become rules, ns.MigrateRoleHides)
	"markNames", -- (the Nameplates page's rows' own names)
	"cameraRows", -- (the Cameras page's rows: CameraRows.lua)
	"lowHealthThemeEdits", "lowHealthMyThemes", -- (Vitals Vision's themes: players' versions of ours, and their own)
	"lowHealthFromTheme", -- (which of the profile's Vitals settings its theme put on, not the player)
	"combatTextSpells", -- (Combat Text Style's Spells tab: which spells have a look of their own, CombatTextTexts.lua)
	"padStash", -- (the other input's values of the settings that differ by input: ns.PadValuesSync)
	-- (What a switch over several turned off, for turning just those back on: a
	-- camera's scenes, a page's tabs. Their ticks are the profile's: kept once
	-- for all, one profile's was used up or brought back on another, 2026-12-12.)
	"groupKept",
	-- (A kind of nameplate's own values, and the look kept as Yours before a theme was picked: kept once for
	-- all, one profile's sizes showed on another, and Yours put them there for good. 2026-12-25.)
	"plateTypes", "plateThemeYours",
}
ns.PROFILE_TABLES = PROFILE_TABLES
ns.IS_PROFILE_TABLE = {}
for _, key in ipairs(PROFILE_TABLES) do ns.IS_PROFILE_TABLE[key] = true end

local DEFAULT_PROFILE -- (this client's default built-in: set after the list)

-- The built-in profiles (ns.BUILTIN_PROFILES) are in ProfileChoices.lua.
-- Each client's order, by name, where it isn't the list's (those not in it
-- come after, in the list's order).
-- (e.g. retail = { "Immersive (CDM)", "Immersive" }: those two first on retail)
local BUILTIN_ORDER = {}

-- Every client's (ALL_BUILTIN_PROFILES, for the dev build), and this one's
-- in its order (BUILTIN_PROFILES). The default is the one marked so, else
-- the first.
ns.ALL_BUILTIN_PROFILES = ns.BUILTIN_PROFILES
do
	local order, list = {}, {}
	for i, name in ipairs(BUILTIN_ORDER[ns.CLIENT] or {}) do order[name] = i end
	for i, profile in ipairs(ns.ALL_BUILTIN_PROFILES) do
		if (not profile.client or profile.client == ns.CLIENT) and (not profile.dev or ns.isDev)
			and not profile.hidden then
			list[#list + 1] = { profile = profile, rank = order[profile.name] or 1000 + i }
		end
	end
	table.sort(list, function(a, b) return a.rank < b.rank end)
	ns.BUILTIN_PROFILES = {}
	for i, entry in ipairs(list) do ns.BUILTIN_PROFILES[i] = entry.profile end
end
DEFAULT_PROFILE = ns.BUILTIN_PROFILES[1].name
for _, profile in ipairs(ns.BUILTIN_PROFILES) do
	if profile.default then DEFAULT_PROFILE = profile.name end
end
ns.DEFAULT_PROFILE = DEFAULT_PROFILE
ns.OnLanguage(function() ns.TranslateFields(ns.ALL_BUILTIN_PROFILES, "tip", "label") end)
local builtinByName, allBuiltinNames, allBuiltinByName = {}, {}, {}
for _, profile in ipairs(ns.BUILTIN_PROFILES) do builtinByName[profile.name] = profile end
for _, profile in ipairs(ns.ALL_BUILTIN_PROFILES) do
	allBuiltinNames[profile.name] = true
	allBuiltinByName[profile.name] = profile
end
ns.ALL_BUILTIN_BY_NAME = allBuiltinByName
-- Built-ins' old names: what was saved under one is a change from its values
-- until it's moved over at login (ns.InitProfiles).
local oldNameOf = {}
for _, profile in ipairs(ns.BUILTIN_PROFILES) do
	for _, old in ipairs(profile.oldNames or {}) do oldNameOf[old] = profile end
end

-- Just switched to a profile (Profiles page, welcome window): a built-in
-- with a preview shows its mouseover group of that preset for a few
-- seconds, as its settings and layout have it now, with the rest of the UI
-- faded (Core.lua, Frames.lua). Another profile: none.
local PREVIEW_TIME = 3
function ns.PreviewProfile(name)
	local builtin = builtinByName[name]
	ns.previewRows = nil
	if not (builtin and builtin.preview) then return end
	-- (The UI fading out for a layout change first: once it's switched, Layouts.lua.)
	if ns.layoutFadeUntil then
		ns.pendingPreview = name
		return
	end
	local rows = {}
	for _, group in ipairs(ns.GetHoverGroups()) do
		if group.preset == builtin.preview then
			for _, member in ipairs(group.members or {}) do rows[member] = true end
		end
	end
	ns.previewRows, ns.previewUntil = rows, GetTime() + PREVIEW_TIME
end

-- The name a profile is shown by: a built-in's label, or its name.
function ns.ProfileLabel(name)
	local builtin = builtinByName[name]
	return builtin and builtin.label or name
end

function ns.IsBuiltinProfile(name)
	return builtinByName[name] ~= nil
end

local function IsProfileKey(key)
	-- (Graphics+ is the machine's: a shared or switched profile leaves it as it is.)
	return not GLOBAL_KEYS[key] and not key:find("^debug") and not key:find("^graphicsPlus")
end
ns.IsProfileKey = IsProfileKey

local function CopyTable(source)
	if type(source) ~= "table" then return source end
	local result = {}
	for k, v in pairs(source) do result[k] = CopyTable(v) end
	return result
end

-- A built-in's modules on this client, resolved (ns.ResolveModules), with
-- the dev build's Module Editor changes (ns.DevEdits).
function ns.BuiltinModules(profile)
	local edits = ns.DevEdits()
	return ns.ResolveModules(profile, ns.CLIENT, allBuiltinByName, function(name)
		return edits and edits.profiles and edits.profiles[name]
	end)
end

-- A profile's built-in modules: a built-in's, or (until moved over at
-- login) an old name's. nil: your own.
-- oldPicks: a built-in's picks as they were, by its name (ns.RawProfileBase).
local function ModulesFor(name, oldPicks)
	local builtin = builtinByName[name]
	if not builtin then
		local db = ns.db or {}
		builtin = oldNameOf[name]
		if not builtin or (db.profiles and db.profiles[builtin.name]) then return nil end
	end
	local were = oldPicks and oldPicks[builtin.name]
	if were then
		local picks = {}
		for slot, part in pairs(builtin.picks or {}) do picks[slot] = part end
		for slot, part in pairs(were) do picks[slot] = part end
		builtin = setmetatable({ picks = picks }, { __index = builtin })
	end
	return ns.BuiltinModules(builtin)
end

-- Whether a profile's built-in modules include one (a migration's old values).
function ns.ProfileHasModule(name, key)
	for _, entry in ipairs(ModulesFor(name) or {}) do
		if entry.key == key then return true end
	end
	return false
end

-- The rows' default rules (ns.RULE_DEFAULTS) put into values.frameRules where
-- it has none for the row (a copy: the table may be a built-in's or a reset
-- point's). A row's rule cleared on purpose ("") stays cleared.
local function WithRuleDefaults(values)
	local rules = type(values.frameRules) == "table" and values.frameRules or nil
	local copy
	for key, rule in pairs(ns.RULE_DEFAULTS or {}) do
		if not (rules and rules[key] ~= nil) then
			copy = copy or CopyTable(rules or {})
			copy[key] = rule
		end
	end
	if copy then values.frameRules = copy end
	return values
end

-- The values a profile starts from: the defaults, with a built-in's modules.
local baseCache = {}
function ns.ProfileBase(name)
	name = name or ns.ActiveProfile()
	if baseCache[name] then return baseCache[name] end
	local base = {}
	for k, v in pairs(ns.DEFAULTS) do base[k] = v end
	local modules = ModulesFor(name)
	if modules then ns.ApplyModules(modules, base, ns.CLIENT) end
	WithRuleDefaults(base)
	baseCache[name] = base
	return base
end

-- The same before the old grids' settings go over (ns.ConvertOffGrids, Core.lua):
-- what a profile saved before they did was a change from. Not kept.
-- (over: defaults to use in place of today's, key -> value: a migration's old
-- ones, ns.PlateIconsOnForOld. ns.DEFAULTS itself is never changed.)
-- (oldPicks: the same for the built-ins' picks, ns.FollowHudKeep.)
function ns.RawProfileBase(name, over, oldPicks)
	local base = {}
	for k, v in pairs(ns.DEFAULTS) do base[k] = v end
	for k, v in pairs(over or {}) do base[k] = v end
	local modules = ModulesFor(name, oldPicks)
	if modules then ns.ApplyModules(modules, base, ns.CLIENT, nil, true) end
	return WithRuleDefaults(base)
end

-- After a built-in's modules change (Module Editor): worked out again when
-- next wanted. The live settings stay as they are.
function ns.ForgetProfileBases()
	wipe(baseCache)
	if ns.ForgetPartValues then ns.ForgetPartValues() end
end

-- The settings of rows added on the Style hub's Nameplates page in a
-- table (no defaults of their own: Core's MarkRowDefault): fn(key, value).
local function EachRowSetting(t, fn)
	local keys = {}
	-- (A key with a default of its own is never a row's: MarkRowDefault says nil to it at once, so it's
	-- not asked, ~9000 calls a scan. The sweep's profile, 2026-12-17: the two scans a SlotPartMatches
	-- made were a third of its work.)
	local defaults, markRowDefault = ns.DEFAULTS, ns.MarkRowDefault
	for k in pairs(t) do
		if defaults[k] == nil and markRowDefault(k) ~= nil then keys[#keys + 1] = k end
	end
	for _, k in ipairs(keys) do fn(k, t[k]) end
end

-- The looks with no default that aren't a Nameplates row's own: the nameplates' cast
-- bars' (PlateCastStyle.lua), the rows' Looks (PlateRowLook.lua), and Combat Text Style's
-- texts' and spells' own (CombatTextTexts.lua, 2026-12-16).
local function OwnLookSetting(k)
	return ns.CastPlateDefault ~= nil and ns.CastPlateDefault(k) ~= nil or ns.MarkLookKey(k)
		or ns.CombatTextOwnDefault ~= nil and ns.CombatTextOwnDefault(k) ~= nil
end

-- A profile's settings as they'd be live: the active one's are; another's,
-- its base with its saved changes (for comparing them).
function ns.ProfileSettings(name)
	local settings = {}
	if name == ns.ActiveProfile() then
		for k in pairs(ns.DEFAULTS) do settings[k] = ns.db[k] end
		for _, k in ipairs(PROFILE_TABLES) do settings[k] = ns.db[k] end
		EachRowSetting(ns.db, function(k, v) settings[k] = v end)
		return settings
	end
	local base, saved = ns.ProfileBase(name), ns.db.profiles[name] or {}
	for k in pairs(ns.DEFAULTS) do
		if saved[k] ~= nil then settings[k] = saved[k] else settings[k] = base[k] end
	end
	for _, k in ipairs(PROFILE_TABLES) do settings[k] = saved[k] or base[k] end
	EachRowSetting(base, function(k, v) settings[k] = v end)
	EachRowSetting(saved, function(k, v) settings[k] = v end)
	return settings
end

-- A new player has none until they pick one (Welcome.lua): Cinematic does
-- nothing meanwhile. (The default profile's settings are the live ones.)
function ns.ProfileChosen()
	return not ns.db or ns.db.profileChosen ~= false
end

-- Until then every page's switch is off too, so nothing of Cinematic's runs
-- or shows as on in the settings (db.offUntilPicked: each one's value from
-- before, put back as a profile's picked, then the profile loaded over it).
-- Kept: the switches that only change a look of Cinematic's own (the
-- letterbox's, Vitals', a Vision's), which do nothing with their feature off
-- and give the welcome window's demos (ShowMe.lua) their proper look.
local OFF_UNTIL_PICKED = {
	"handleFrames", "handleAddonFrames", "mouseover", "handleGamepad", "personalResources", "prdKeepUp",
	"handleBuffs", "handleCooldowns", "handleSwing", "handleMinimap", "minimapKeepOpen", "handleQuests", "handleTooltips",
	"handleChat", "handlePlates", "handleNames", "handleBubbles",
	"cameraModes", "shoulderCam", "skyrideCam",
	"visualEffects", "letterboxPage", "tintPage", "weatherPage", "screenEffectsPage", "graphicsPlus", "musicInCinematic",
	"styleGeneral", "ufStyle", "rfStyle", "abStyle", "prdStyle", "tooltipStyle", "handlePlateStyle", "plateNameStyle",
	"plateCastStyle", "irStyle", "minimapStyle", "chatStyle", "combatTextStyle",
	"handleHealVision", "damageVision", "lowHealth", "questVision", "rollWindow", "teleportVision", "deathScreen",
	"duelPlates", "emoteVision", "cards", "windGuide", "craftVision", "handleRangeHint",
	"handleFishing", "handleHunter", "handleDruid",
	"cooldownManagerOn", "prdOn", "prdOnFights", -- (the game switches a profile turns on: ApplyProfileSwitches)
}
ns.OFF_UNTIL_PICKED = OFF_UNTIL_PICKED

function ns.SwitchOffUntilPicked()
	local db = ns.db
	if not db or db.offUntilPicked then return end
	local before = {}
	for _, key in ipairs(OFF_UNTIL_PICKED) do
		if ns.DEFAULTS[key] ~= nil then
			before[key] = db[key]
			db[key] = false
		end
	end
	db.offUntilPicked = before
end

-- Picking a profile (or making one of your own) while they're off: back as
-- they were first, so the live settings are the profile's again.
local function LeaveOffState()
	local db = ns.db
	local before = db and db.offUntilPicked
	if type(before) ~= "table" then
		if db then db.offUntilPicked = nil end
		return false
	end
	db.offUntilPicked = nil
	for key, value in pairs(before) do db[key] = value end
	return true
end

function ns.ActiveProfile()
	return ns.db and ns.db.liveProfile or DEFAULT_PROFILE
end

-- On Blank Slate (every page off, no Customize step): nothing is worked out
-- ahead for Customize at login.
function ns.OnBlankSlate()
	return ns.ActiveProfile() == "Blank Slate"
end

-- This character has a profile of its own (not the account's).
function ns.IsCharacterProfile()
	return ns.chardb ~= nil and ns.chardb.profile ~= nil
end

-- Makes name the active one: this character's, or the account's.
local function Choose(name)
	if ns.IsCharacterProfile() then
		ns.chardb.profile = name
	else
		ns.db.profile = name
	end
	ns.db.liveProfile = name
end

-- The live settings as a profile: what differs from the base, and the lists.
local function Snapshot(name)
	local db, base = ns.db, ns.ProfileBase(name)
	local saved = {}
	for k in pairs(ns.DEFAULTS) do
		if IsProfileKey(k) and db[k] ~= base[k] then
			saved[k] = db[k]
		end
	end
	for _, k in ipairs(PROFILE_TABLES) do
		if type(db[k]) == "table" then
			-- (An empty one too where the base's has rows: left out, Load took the base's for it, so Classic
			-- group picked on retail came back with Retail group's menus hidden in fights. 2026-12-26.)
			local from = base[k]
			if next(db[k]) ~= nil or (type(from) == "table" and next(from) ~= nil) then saved[k] = CopyTable(db[k]) end
		end
	end
	-- (The Style hub's Nameplates page's added rows: all of theirs.)
	EachRowSetting(db, function(k, v) saved[k] = v end)
	return saved
end

-- Puts a profile's settings into the live ones.
local function Load(name)
	local db, base = ns.db, ns.ProfileBase(name)
	local saved = db.profiles[name] or {}
	-- (A style demo's put-back is the old profile's look: dropped, or it
	-- went onto this one as the demo ended, or as a fight that cut it off
	-- ended. Audit 2026-11-22. SetProfile ends the demo before saving.)
	if ns.StyleDemo and (ns.StyleDemoRunning() or db.styleDemoRestore) then ns.StyleDemo(nil) end
	db.styleDemoRestore = nil
	-- (The Style hub's Nameplates page's added rows: the built-in's and the
	-- profile's, none else.)
	EachRowSetting(db, function(k) db[k] = nil end)
	EachRowSetting(base, function(k, v) db[k] = v end)
	EachRowSetting(saved, function(k, v) db[k] = v end)
	for k in pairs(ns.DEFAULTS) do
		if IsProfileKey(k) then
			if saved[k] ~= nil then
				db[k] = saved[k]
			else
				db[k] = base[k]
			end
		end
	end
	for _, k in ipairs(PROFILE_TABLES) do
		-- (A built-in's own list when it has one; a copy, so the base isn't changed.)
		db[k] = CopyTable(saved[k] or base[k])
	end
	ns.EnsureTables()
	ns.MigrateRoleHides()
	if ns.DropCineModeWord then ns.DropCineModeWord(db) end -- (an imported profile's old CineMode word: Core.lua)
	ns.SplitAddonRows(db) -- (an imported profile's old rows: AddonSupport.lua)
	if ns.ResyncVitalsLook then ns.ResyncVitalsLook() end -- (its theme's own look onto settings at their defaults)
	ns.PadValuesSync(true) -- (the gamepad's copy if the gamepad UI's on: its callers refresh)
end

-- Game switches for profiles that use them: the Cooldown Manager
-- (db.cooldownManagerOn, the CDM part; cooldownViewerEnabled, the same on
-- both clients) and the personal resource display (db.prdOn, the Personal
-- Resource Centered layout, or also db.prdOnFights, Cinema's fights;
-- nameplateShowSelf). Each turned on if it's off, and back off on switching to a profile without it, if Cinematic turned it
-- on (db[turnedOn]). The player's own choice stands: switched by them
-- meanwhile, it's left as they put it (db[leftAlone]) until they're on a
-- profile without it again. Not in fights: once one ends.
local PROFILE_SWITCHES = {
	{ key = "cooldownManagerOn", cvar = "cooldownViewerEnabled", turnedOn = "cdmTurnedOn",
		leftAlone = "cdmLeftAlone", name = "cooldown manager" },
	{ key = "prdOn", also = "prdOnFights", cvar = "nameplateShowSelf", turnedOn = "prdTurnedOn",
		leftAlone = "prdLeftAlone", name = "personal resource display" },
}
-- (turnedOn and leftAlone are kept per character, as the game keeps the
-- switches: one character's choice mustn't hold back a new one's, 2026-11-13.)
local function Marks() return ns.chardb or ns.db end
ns.ProfileSwitchMarks = Marks
-- Whether the player has the personal resource display on themselves: on in
-- the game, and not by a profile of ours (its mark). Asked by Dev/WelcomeWinTest.lua
-- only, since the welcome window's pair no longer does (b8adafea).
function ns.OwnPrdOn()
	return GetCVar("nameplateShowSelf") == "1" and not Marks().prdTurnedOn
end
local switchFrame = CreateFrame("Frame")
local switchWritten = {} -- (by cvar, the value just written: its CVAR_UPDATE isn't the player's)
-- Whether the profile wants a switch on.
local function Wanted(db, switch)
	return db[switch.key] or (switch.also and db[switch.also]) or false
end
local function ApplyProfileSwitches()
	local db = ns.db
	-- (None between a reset and its reload: they're back off, ns.ResetAddon.)
	if not db or ns.resetUnderWay then return end
	local marks = Marks()
	if InCombatLockdown() then
		switchFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	for _, switch in ipairs(PROFILE_SWITCHES) do
		local cvar = switch.cvar
		if GetCVar(cvar) ~= nil then
			local on = GetCVar(cvar) == "1"
			local want
			-- (Kept as yours on the Game Settings page: as if no profile wanted it.)
			local lone = db.cvarsLeftAlone and db.cvarsLeftAlone[cvar]
			if Wanted(db, switch) and db.enabled and not lone then
				-- (Our turnedOn with it off: switched off where its CVAR_UPDATE wasn't
				-- seen, e.g. logged out. Stale: on again.)
				if not on and not marks[switch.leftAlone] then want = "1" end
			else
				marks[switch.leftAlone] = nil
				if marks[switch.turnedOn] then
					marks[switch.turnedOn] = nil
					if on then want = "0" end
				end
			end
			if want then
				switchWritten[cvar] = want
				SetCVar(cvar, want)
				marks[switch.turnedOn] = want == "1" or nil
				ns.Log("state", switch.name .. (want == "1" and " turned on for the profile" or " back off"))
			end
		end
	end
end
ns.ApplyProfileSwitches = ApplyProfileSwitches
-- Logging out (Core.lua): each switch a profile turned on, off again as the
-- game saves it, so it's never left on by Cinematic not loading again
-- (removed, turned off). Its mark stays, so logging in turns it on again
-- (ApplyProfileSwitches at PLAYER_LOGIN: ours with it off). Not in a fight
-- (a /reload): the game won't take it then. (2026-11-17, a player's report.)
function ns.GiveBackProfileSwitches()
	if not ns.db or InCombatLockdown() then return end
	local marks = Marks()
	for _, switch in ipairs(PROFILE_SWITCHES) do
		if marks[switch.turnedOn] and GetCVar(switch.cvar) == "1" then
			switchWritten[switch.cvar] = "0"
			SetCVar(switch.cvar, "0")
		end
	end
end
-- The switches for the Game Settings page (GameSettingsPage.lua): each one's
-- setting, its name, and whether the profile wants it on now.
function ns.ProfileSwitchRows()
	local rows = {}
	for _, switch in ipairs(PROFILE_SWITCHES) do
		rows[#rows + 1] = { cvar = switch.cvar, name = switch.name, wanted = ns.db and Wanted(ns.db, switch) or false,
			turnedOn = ns.db and Marks()[switch.turnedOn] or false, leftAloneKey = switch.leftAlone }
	end
	return rows
end
switchFrame:RegisterEvent("PLAYER_LOGIN")
switchFrame:RegisterEvent("CVAR_UPDATE")
switchFrame:SetScript("OnEvent", function(self, event, name)
	if event == "CVAR_UPDATE" then
		if type(name) ~= "string" or not ns.db then return end
		for _, switch in ipairs(PROFILE_SWITCHES) do
			local cvar = switch.cvar
			if name:lower() == cvar:lower() then
				if switchWritten[cvar] and GetCVar(cvar) == switchWritten[cvar] then
					switchWritten[cvar] = nil -- (ours)
					return
				end
				-- (the player switching it themselves: theirs from now on)
				switchWritten[cvar] = nil
				Marks()[switch.turnedOn] = nil
				if Wanted(ns.db, switch) then Marks()[switch.leftAlone] = true end
				return
			end
		end
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then self:UnregisterEvent(event) end
	ApplyProfileSwitches()
end)

-- Everything that reads settings once picks up the new ones. (optionsMs:
-- how long the settings pages took to refresh, for SetProfile's log line.)
local optionsMs = 0
-- oneSetting: one setting switched, not a profile (ns.RestartTimers: no snap
-- of every frame to hidden, so the ones that stay shown don't blink).
-- "edit": a settings page's Undo or Redo (UI/Undo.lua), the same, the layout and the steps left alone.
local function SettingsChanged(oneSetting)
	ns.letterboxDirty = true
	if ns.BumpSettings then ns.BumpSettings() end -- (every ns.SettingsGate asks again: Core.lua)
	-- (Audit 2026-11-25: the steps to undo were the settings left's.)
	if not oneSetting then ns.ClearEdits() end
	if ns.RestartTimers then ns.RestartTimers(oneSetting and true or false) end
	-- (Holiday moods on or off with the profile: the calendar read or the
	-- holiday dropped at once, not at the next /reload. Before RefreshTint,
	-- whose page check then sees nothing new: one read, not two. Audit
	-- 2026-12-10, Tools/audits/2026-12-10-holiday-moods-profile-switch.md.)
	if ns.RefreshHolidays then ns.RefreshHolidays() end
	if ns.RefreshTint then ns.RefreshTint() end
	if ns.RefreshLowHealth then ns.RefreshLowHealth() end -- (Vitals: asleep with secret health, its edges stayed up. Audit 2026-11-25)
	if ns.BuildManagedList then ns.BuildManagedList() end
	if ns.ForgetCombatShown then ns.ForgetCombatShown() end -- (the kept Show in list: Frames.lua)
	if ns.plates and ns.plates.seen then ns.plates.seen.at = nil end -- (the plates' pass in full next: Effects.lua)
	if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
	if ns.RefreshActionBarStyle then ns.RefreshActionBarStyle() end
	if ns.RefreshMinimapStyle then ns.RefreshMinimapStyle() end
	if ns.RefreshChatStyle then ns.RefreshChatStyle() end
	if ns.RefreshQuestTrackerStyle then ns.RefreshQuestTrackerStyle() end
	if ns.RefreshInterfaceRecolor then ns.RefreshInterfaceRecolor() end
	if oneSetting ~= "edit" and ns.SwitchProfileLayout then ns.SwitchProfileLayout() end
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	-- (Head sway's settings, read by the game only as the UI loads: a profile
	-- with others files a reload into our box, asked as the settings close.
	-- 8 number compares.)
	if ns.CheckHeadSwayReload then ns.CheckHeadSwayReload() end
	if ns.ApplyWheelSwitches then ns.ApplyWheelSwitches() end -- (MarkerWheel.lua: the Wheels pages' switches)
	if ns.ApplyFrameLinks then ns.ApplyFrameLinks() end -- (FrameLinks.lua: the Links page tabs' switches)
	-- (Audit 2026-11-25: a profile with these off put them back only at the next reload:
	-- Graphics+, the XP bar's "(N left)", the dressing room
	-- by the auction house, a vendor's Fill buttons, the hunter's right-click pull, the
	-- windows' drag strips.)
	if ns.ApplyGraphicsPlus then ns.ApplyGraphicsPlus() end
	if ns.RefreshXpLeft then ns.RefreshXpLeft() end
	if ns.RefreshTalentCalc then ns.RefreshTalentCalc() end
	if ns.RefreshAhDressUp then ns.RefreshAhDressUp() end
	if ns.RefreshHunterFill then ns.RefreshHunterFill() end
	if ns.RefreshHunterPull then ns.RefreshHunterPull() end
	if ns.RefreshDruidProwl then ns.RefreshDruidProwl() end
	if ns.RefreshPanelStrips then ns.RefreshPanelStrips() end
	-- (A profile with the Keyboard Map's page off: an open map closes, as its switch does.)
	if ns.KeyboardMapClose and ns.KeyboardMapShown and ns.KeyboardMapShown() and not ns.PageOn("keyboardMap") then
		ns.KeyboardMapClose()
	end
	ApplyProfileSwitches()
	local started = debugprofilestop()
	if ns.RefreshOptions then ns.RefreshOptions() end
	optionsMs = debugprofilestop() - started
end
ns.SettingsChanged = SettingsChanged

-- Keeps the live settings in the active profile (on switching and logout).
function ns.SaveProfile()
	-- (Not while the pages' switches are off for no profile picked: they're
	-- not the profile's.)
	if ns.db and ns.db.profiles and not ns.db.offUntilPicked then
		ns.db.profiles[ns.ActiveProfile()] = Snapshot(ns.ActiveProfile())
	end
end

function ns.ProfileExists(name)
	return builtinByName[name] ~= nil or (ns.db.profiles[name] ~= nil)
end

-- Every profile's name: the built-in ones in order, then the player's A to Z.
function ns.ProfileNames()
	local names, own = {}, {}
	for _, profile in ipairs(ns.BUILTIN_PROFILES) do
		-- (A testers' one: only with what it's for unlocked, the Shoulder Cam's.)
		if not profile.tester or (ns.ShoulderCamUnlocked and ns.ShoulderCamUnlocked()) then
			names[#names + 1] = profile.name
		end
	end
	for name in pairs(ns.db.profiles) do
		-- (Not one of the other built-ins: another client's, or hidden. Their
		-- settings stay saved for when they're listed again.)
		if not builtinByName[name] and not allBuiltinNames[name] then
			own[#own + 1] = name
		end
	end
	table.sort(own, function(a, b) return a:lower() < b:lower() end)
	for _, name in ipairs(own) do names[#names + 1] = name end
	return names
end

-- Finds a profile by its name or label, ignoring case (for /cine profile).
function ns.FindProfile(text)
	text = text:lower()
	for _, name in ipairs(ns.ProfileNames()) do
		if name:lower() == text or ns.ProfileLabel(name):lower() == text then return name end
	end
end

-- Not in fights: a switch reloads every setting and restyles the UI, which
-- the game's protected frames refuse mid-fight (left half-switched). Says so.
function ns.ProfileSwitchBlocked()
	if not InCombatLockdown() then return false end
	ns.Print(L["can't switch profiles in a fight: try again once it's over"])
	if ns.PeekChat then ns.PeekChat(DEFAULT_CHAT_FRAME, 8) end -- (up through CineMode, to be seen)
	return true
end

-- The first profile ever picked: a box saying Cinematic changes some game
-- settings for its features, and that Reset addon puts them all back
-- (ns.ResetAddon), asked before anything's changed. Continue: picked
-- (then: what to do, the pick again); Cancel: nothing picked, Cinematic stays
-- off. Asked where a player picks (the welcome window, the Profiles page,
-- /cine profile), not in ns.SetProfile: code picking one (an import, the
-- offline checks) goes ahead. After a player's report, 2026-11-17: removing the addon left settings
-- and layouts they never saw it change. Once per account
-- (db.gameSettingsNoticeSeen; Reset Everything asks again, Reset Settings
-- keeps it). True: go ahead now.
function ns.GameSettingsAgreed(after)
	if ns.ProfileChosen() or ns.db.gameSettingsNoticeSeen then return true end
	StaticPopupDialogs.CINEMATIC_GAME_SETTINGS_NOTICE = {
		text = L["To make its features work, Cinematic changes some of your game settings, like nameplates and " ..
			"names. They go back when you log out. It may also add an Edit Mode layout, which Reset EVERYTHING " ..
			"(Reset addon on Cinematic's main settings page) deletes, so do that before removing it."],
		button1 = L["Agree"], button2 = _G.CANCEL or L["Cancel"],
		OnAccept = function(_, data)
			ns.db.gameSettingsNoticeSeen = true
			-- (The pick a moment on, once this box has gone: its Reload box
			-- showed under this one for a moment, the welcome audit 2026-11-22.)
			if data then C_Timer.After(0, data) end
		end,
		OnCancel = function() ns.Print(L["nothing changed: no profile picked yet."]) end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	ns.ShowPopup("CINEMATIC_GAME_SETTINGS_NOTICE", nil, nil, after)
	return false
end

-- True once on that profile (false: no such profile, or in a fight).
-- A profile loaded or reset: the Style hub's Interface pages it has on at the
-- game's look, off (StylePages.lua's ns.SettleStyleToGame; a copy saved
-- before 2026-12-10 had them on: Migrations.lua's ns.StyleGameOffForOld).
-- Before the refresh, which then goes by it. Cost: a profile pick, the
-- pages' own checks. (ns., not a local: the file's chunk near Lua's 200.)
function ns.SettleProfileStyle(reason)
	if ns.SettleStyleToGame then ns.SettleStyleToGame(reason) end
end

function ns.SetProfile(name)
	if not ns.ProfileExists(name) then return false end
	if ns.ProfileSwitchBlocked() then return false end
	local first = not ns.ProfileChosen()
	-- (the pages' switches off till now: the active profile's again, loaded
	-- below if it's the one picked)
	local wasOff = LeaveOffState()
	ns.db.profileChosen = true
	if name == ns.ActiveProfile() then
		if wasOff then
			Load(name)
			ns.SettleProfileStyle("profile")
		end
		if first or wasOff then SettingsChanged() end -- (the first pick: Cinematic starts)
		return true
	end
	-- (A rule being edited goes with the profile it's in: closed after, it was put into the new one.)
	if ns.CloseRuleEditor then ns.CloseRuleEditor() end
	-- (How long it took, in the log: the settings pages' refresh is most of it.)
	local started = debugprofilestop()
	-- (A style demo on: yours back first, so the profile left keeps its own
	-- look, not the demo's. Audit 2026-11-22.)
	if ns.StyleDemo and (ns.StyleDemoRunning() or ns.db.styleDemoRestore) then ns.StyleDemo(nil) end
	ns.SaveProfile()
	Choose(name)
	Load(name)
	ns.SettleProfileStyle("profile")
	local loaded = debugprofilestop()
	SettingsChanged()
	local applied = debugprofilestop() - loaded
	ns.Log("state", ("profile: %s (%.0f ms: load %.0f, apply %.0f, settings pages %.0f)"):format(name,
		debugprofilestop() - started, loaded - started, applied - optionsMs, optionsMs))
	return true
end

-- The parts a built-in leaves out (its leaveOut, Modules.lua: Auto-Hide UI and
-- Blank Slate don't load Visions or Cameras, the user's ask 2026-11-22), set as a
-- player picks one (the welcome window, the Profiles page, /cine profile; not
-- in ns.SetProfile: code switching for a moment, a demo or a test, leaves
-- them). A built-in that doesn't leave one out loads it again; your own
-- profiles leave the Load boxes as they are. Then the Load boxes' own Reload
-- box (ns.AskModulesReload: the same box and words, where the game puts it;
-- nothing to reload, it goes). Returns the parts changed, part -> wanted.
function ns.ProfilePartsPicked(name)
	local builtin = builtinByName[name]
	if not builtin or not ns.SetModuleWanted then return {} end
	-- (Only the parts some built-in leaves out: no built-in decides another.)
	local decided, out = {}, {}
	for _, each in pairs(builtinByName) do
		for _, part in ipairs(each.leaveOut or {}) do
			-- (Only parts this copy has: Modules.lua's PARTS.)
			if ns.MODULE_KEYS and ns.MODULE_KEYS[part] then decided[part] = true end
		end
	end
	for _, part in ipairs(builtin.leaveOut or {}) do out[part] = true end
	local changed, count = {}, 0
	for part in pairs(decided) do
		local wanted = not out[part]
		if ns.ModuleWanted(part) ~= wanted then
			ns.SetModuleWanted(part, wanted)
			changed[part] = wanted
			count = count + 1
		end
	end
	-- (Quality of Life alone: at once. With another it waits for the reload that one needs.)
	if count == 1 and ns.SyncPart(next(changed)) then return changed end
	if count > 0 then ns.AskModulesReload() end
	return changed
end

-- One choice on its own over the live settings (the welcome window's
-- Customize pages, the Profiles demo): just its slot's settings (the ones
-- any of the slot's choices change, ns.SettingSlot, and their rows of shared
-- lists) are set as the choice has them, the rest left as they are.
do
	-- The settings with that choice: the defaults, with its modules on top.
	-- Kept (by slot and part): matching every choice on the Profiles page's
	-- Customize took ~6 ms each. Not to be changed by whoever asks for it.
	-- (Only what the choice's modules write is its own; the rest is read from
	-- the defaults through __index. Each was a whole copy of the defaults,
	-- ~8400 keys, 640 KB a choice: warmed 15 s after login, that was 3-4 ms of
	-- every frame and ~25 MB kept for the session, runs q0df8 and qc9ff,
	-- 2026-12-03. Those who read it ask by key: EachInSlot; its EachRowSetting
	-- walks own keys, and rows have no defaults. Tools/offline/partvalues.lua.)
	local partCache, slotKeys = {}, {}
	local WHOLE_TABLES = { hoverGroups = true } -- (written whole: EachInSlot)
	local FROM_DEFAULTS = { __index = function(_, k) return ns.DEFAULTS[k] end }
	local function PartValues(slot, part)
		local id = slot .. "|" .. tostring(part)
		if partCache[id] then return partCache[id] end
		local values = setmetatable({}, FROM_DEFAULTS)
		values = ns.ApplyModules(ns.ChoiceModules(slot, part, ns.CLIENT) or {}, values, ns.CLIENT)
		partCache[id] = values
		return values
	end
	-- (After a built-in's modules change: ns.ForgetProfileBases.)
	ns.ForgetPartValues = function() wipe(partCache) end
	-- The slot's settings, found once.
	local function SlotKeys(slot)
		local keys = slotKeys[slot]
		if not keys then
			keys = {}
			for k in pairs(ns.DEFAULTS) do
				if IsProfileKey(k) and ns.SettingSlot(k) == slot then keys[#keys + 1] = k end
			end
			slotKeys[slot] = keys
		end
		return keys
	end
	-- fn(key, row, value) for each of the slot's settings and list rows.
	local function EachInSlot(slot, values, fn)
		for _, k in ipairs(SlotKeys(slot)) do
			if type(values[k]) ~= "table" then fn(k, nil, values[k]) end
		end
		-- (The Nameplates page's added rows' settings: the choice's, and the
		-- live ones it hasn't got, which go.)
		local rowKeys = {}
		EachRowSetting(values, function(k) rowKeys[k] = true end)
		EachRowSetting(ns.db, function(k) rowKeys[k] = true end)
		for k in pairs(rowKeys) do
			if IsProfileKey(k) and ns.SettingSlot(k) == slot then fn(k, nil, values[k]) end
		end
		for _, k in ipairs(PROFILE_TABLES) do
			local want, live, seen = values[k], ns.db[k], {}
			-- (The hover groups go whole, nil being the defaults, as the
			-- modules write them: row by row, Classic group over Retail group
			-- left an empty list, no hover groups at all, 2026-12-08.)
			if WHOLE_TABLES[k] then
				if ns.SettingSlot(k) == slot then fn(k, nil, want) end
				live = nil
				want = nil
			end
			for _, list in ipairs({ type(want) == "table" and want or {}, type(live) == "table" and live or {} }) do
				for row in pairs(list) do
					if not seen[row] and ns.SettingSlot(k, row) == slot then
						seen[row] = true
						-- (Not want[row] or nil: a row turned off is false.)
						local value
						if type(want) == "table" then value = want[row] end
						fn(k, row, value)
					end
				end
			end
		end
	end

	-- The live settings are that part's, in its slot. (A list row holding a
	-- table isn't compared, but the hover groups are, whole.)
	-- Two values the same all through (the hover groups: a few groups of a
	-- few fields each, no garbage).
	local function SameWhole(a, b)
		if a == b then return true end
		if type(a) ~= "table" or type(b) ~= "table" then return false end
		for key, v in pairs(a) do
			if not SameWhole(v, b[key]) then return false end
		end
		for key in pairs(b) do
			if a[key] == nil then return false end
		end
		return true
	end
	-- (The Target line's rule as the Cinema nameplates wrote it till 2026-12-30: "enemy" now, the same targets.
	-- Saved setups keep the old text and still match their choice.)
	local TARGET_RULE_WAS = "enemyplayer or hostilenpc or neutralplayer or neutralnpc"
	-- (keep: settings left out of it, key -> true; nil: none.)
	function ns.SlotPartMatches(slot, part, keep)
		local same = true
		EachInSlot(slot, PartValues(slot, part), function(k, row, value)
			if keep and keep[k] then return end
			local live = ns.db[k]
			if row ~= nil then
				local list = live
				live = nil
				if type(list) == "table" then live = list[row] end
				if live == TARGET_RULE_WAS and row == "plate:YourTarget" and k == "frameRules" then live = "enemy" end
			end
			if WHOLE_TABLES[k] then
				-- (The hover groups as the game uses them, nil being the default
				-- groups (ns.GetHoverGroups): a choice matches only with its own
				-- groups in use, edited ones match none. Skipped since 5c59149c,
				-- Classic group matched every setup: the checkup 2026-12-09, fix
				-- card Tools/audits/2026-12-09-bars-match-groups.md.)
				local default = ns.HOVER_GROUPS_DEFAULT
				if not SameWhole(value or default, live or default) then same = false end
			elseif type(value) ~= "table" and live ~= value then
				same = false
			end
		end)
		return same
	end

	-- Worked out ahead (ns.InitProfiles): every choice's settings, one a
	-- moment, so the Profiles page's Customize is quick the first time too.
	-- (Not in fights: it waits.)
	local WARM_DELAY, WARM_STEP = 15, 0.1 -- seconds after login; between choices
	function ns.WarmPartValues()
		if ns.OnBlankSlate() then return end -- (worked out if Customize asks)
		local todo = {}
		for _, slot in ipairs(ns.PROFILE_SLOTS or {}) do
			for _, choice in ipairs(ns.SlotChoices(slot.key) or {}) do
				todo[#todo + 1] = { slot.key, choice.part }
			end
		end
		local i = 0
		-- (Its figures, for /cine debug perf's turn step: when, how long.)
		local warm = { steps = 0, longest = 0, work = 0, over = 0 }
		ns.partWarm = warm
		local function Step()
			if InCombatLockdown() then return C_Timer.After(1, Step) end
			i = i + 1
			local item = todo[i]
			warm.started = warm.started or GetTime()
			if not item then
				warm.done = GetTime()
				return
			end
			local t0 = debugprofilestop()
			-- (What's kept: the values and the slot's settings. Not EachInSlot:
			-- its walk of the live settings for rows isn't kept, runs again each
			-- time it's asked, and was most of a step's time here for nothing.)
			SlotKeys(item[1])
			PartValues(item[1], item[2])
			local ms = debugprofilestop() - t0
			warm.steps, warm.work, warm.longest = warm.steps + 1, warm.work + ms, math.max(warm.longest, ms)
			if ms >= 10 then warm.over = warm.over + 1 end -- (the offline bench judges these, not the longest alone: PerfTest.lua)
			C_Timer.After(WARM_STEP, Step)
		end
		C_Timer.After(WARM_DELAY, Step)
	end

	-- On a built-in, a profile of your own (named ownName, numbered if
	-- taken) from it, switched to, so a change leaves the built-in as it is.
	function ns.EnsureOwnProfile(ownName)
		if builtinByName[ns.ActiveProfile()] and ownName then
			local name, n = ownName, 1
			while ns.ProfileExists(name) do
				n = n + 1
				name = ownName .. " " .. n
			end
			ns.NewProfile(name)
		end
	end

	-- (keep: settings of the slot left as they are, key -> true; nil: none.)
	function ns.ApplyPart(slot, part, ownName, keep)
		ns.EnsureOwnProfile(ownName)
		local padBefore = ns.PadValuesBegin() -- (a choice is the mouse's: the gamepad's copy after it, End)
		EachInSlot(slot, PartValues(slot, part), function(k, row, value)
			if keep and keep[k] then return end
			if row == nil then
				-- (A copy: the part's values are kept, PartValues.)
				ns.db[k] = type(value) == "table" and CopyTable(value) or value
			else
				if type(ns.db[k]) ~= "table" then ns.db[k] = {} end
				ns.db[k][row] = CopyTable(value)
			end
		end)
		ns.PadValuesEnd(padBefore)
		ns.SaveProfile()
		SettingsChanged()
		ns.Log("state", ("part: %s %s on %s"):format(slot, part, ns.ActiveProfile()))
	end
end

-- Swapping sets of settings, for any page that offers choices:
--   ns.ApplyChoice(slot, part[, ownName]): the slot's settings as the choice
--     has them, the rest as they are (on a built-in, first a profile of your
--     own called ownName, if given).
--   ns.LiveChoice(slot): the offered choice the live settings match (the
--     first, as two can match), or nil: a mix of its own.
--   ns.ApplyModulesLive(keys[, ownName]): just what the modules change
--     (module keys), over the live settings, the rest as they are.
ns.ApplyChoice = function(slot, part, ownName) return ns.ApplyPart(slot, part, ownName) end

function ns.LiveChoice(slot)
	for _, choice in ipairs(ns.SlotChoices(slot) or {}) do
		if ns.SlotPartMatches(slot, choice.part) then return choice end
	end
end

function ns.ApplyModulesLive(keys, ownName)
	ns.EnsureOwnProfile(ownName)
	local padBefore = ns.PadValuesBegin() -- (modules are the mouse's: the gamepad's copy after them, End)
	local resolved = {}
	for _, key in ipairs(keys) do
		local module = ns.GetModule(key)
		if module then resolved[#resolved + 1] = { key = key, module = module } end
	end
	for _, change in ipairs(ns.ModuleEffect(resolved, ns.CLIENT)) do
		local key, row, value = change[1], change[2], change[3]
		if row == nil then
			ns.db[key] = CopyTable(value)
		else
			if type(ns.db[key]) ~= "table" then ns.db[key] = {} end
			ns.db[key][row] = CopyTable(value)
		end
	end
	ns.PadValuesEnd(padBefore)
	ns.SaveProfile()
	SettingsChanged()
	ns.Log("state", ("modules: %s on %s"):format(table.concat(keys, ", "), ns.ActiveProfile()))
end

-- Gamepad values: WoW Forever's gamepad UI draws its own action bars over the layout and gets its own
-- Edit Mode layout, not ours (Layouts.lua PadUILayouts), so the settings that hang on our
-- layouts get a copy for the gamepad UI (the user 2026-12-10: "with gamepad on we want player frame for both with and without
-- shoulder cam"). The live settings are one input's (db.padValuesMode), the other's kept in db.padStash;
-- swapped as the gamepad UI goes on or off (a login, its bar's show or hide: Frames.lua). The first time
-- in the gamepad UI its copy's made from the mouse's: your portrait up in fights and kept up while you
-- recover (as without the Shoulder Cam), no personal resource display in fights on one of our layouts,
-- no Frames follow you. Changes you make in the menu then are the gamepad's; a choice, a module or the
-- welcome window writes the mouse's (ns.PadValuesBegin / End), and when that changes these settings the
-- gamepad's copy is made again from them.
-- Cost: a compare per call; a swap (a mode change, ~30 values and three small tables) only when it changes.
do
	local PAD_ROWS = { combatShow = { "player", "prd", "prdpower" }, enemyShow = { "player", "prd", "prdpower" } }
	local PAD_KEYS = { "shoulderCamFrames" }
	for _, row in ipairs({ "prHealthPlayer", "prPowerPlayer", "prHealthPrd", "prPowerPrd" }) do
		for _, part in ipairs({ "", "Calm", "Always", "LinkCalm", "LinkAlways" }) do
			PAD_KEYS[#PAD_KEYS + 1] = row .. part
		end
	end
	-- (Each resource's own numbers go with their rows: UI/PersonalResources.lua.)
	PAD_ROWS.prOwn = {}
	for _, row in ipairs({ "prPowerPlayer", "prPowerPrd" }) do
		for _, kind in ipairs(ns.POWER_KINDS) do PAD_ROWS.prOwn[#PAD_ROWS.prOwn + 1] = ns.OwnPowerId(row, kind[1]) end
	end
	ns.PAD_VALUE_ROWS, ns.PAD_VALUE_KEYS = PAD_ROWS, PAD_KEYS -- (offline checks)

	-- The live values of the settings that differ by input.
	local function Take(db)
		local out = { rows = {}, keys = {} }
		for list, rows in pairs(PAD_ROWS) do
			local live, kept = db[list], {}
			out.rows[list] = kept
			if type(live) == "table" then
				for _, row in ipairs(rows) do kept[row] = live[row] end
			end
		end
		for _, key in ipairs(PAD_KEYS) do out.keys[key] = db[key] end
		return out
	end
	-- Values taken by Take put back live (a row missing: back to its default).
	local function Put(db, values)
		for list, rows in pairs(PAD_ROWS) do
			if type(db[list]) ~= "table" then db[list] = {} end
			local from = values.rows and values.rows[list] or {}
			for _, row in ipairs(rows) do db[list][row] = from[row] end
		end
		for _, key in ipairs(PAD_KEYS) do
			local value = values.keys and values.keys[key]
			if value ~= nil then db[key] = value end
		end
	end
	-- A keep-up row off (all three columns 0: follow-no-portrait's) given the page's start values.
	local function KeepUpBack(keys, row, values)
		if (keys[row] or 0) == 0 and (keys[row .. "Calm"] or 0) == 0 and (keys[row .. "Always"] or 0) == 0 then
			ns.SetKeepUp(function(k, v) keys[k] = v end, row, unpack(values))
		end
	end
	-- The gamepad's copy, made from the mouse's values.
	local function PadFrom(mouse, db)
		local pad = CopyTable(mouse)
		local combat, enemy = pad.rows.combatShow, pad.rows.enemyShow
		-- (Your portrait as without the Shoulder Cam: up in fights, kept up while you recover.)
		if combat.player == false then combat.player = nil end
		KeepUpBack(pad.keys, "prHealthPlayer", ns.KEEP_UP_HEALTH)
		KeepUpBack(pad.keys, "prPowerPlayer", ns.KEEP_UP_POWER)
		-- (The personal resource display where one of our layouts put it: not there in the gamepad UI.)
		if ns.EDIT_MODE_LAYOUTS and ns.EDIT_MODE_LAYOUTS[db.editModeLayout or ""] then
			combat.prd, combat.prdpower, enemy.prd, enemy.prdpower = false, false, false, false
			for _, row in ipairs({ "prHealthPrd", "prPowerPrd" }) do
				ns.SetKeepUp(function(k, v) pad.keys[k] = v end, row, 0)
			end
		end
		-- (Frames follow you slides frames the gamepad UI has elsewhere.)
		pad.keys.shoulderCamFrames = false
		return pad
	end

	-- The live settings made want's ("mouse" or "pad"). true: they changed.
	function ns.PadValuesSwap(want)
		local db = ns.db
		if not db or db.offUntilPicked then return false end
		local have = db.padValuesMode == "pad" and "pad" or "mouse"
		if want == have then return false end
		local stash = type(db.padStash) == "table" and db.padStash or {}
		local now = Take(db)
		local other = stash[want]
		if not other and want == "pad" then other = PadFrom(now, db) end
		if other then Put(db, other) end
		db.padStash = { [have] = now }
		db.padValuesMode = want
		ns.Log("state", ("gamepad values: %s's live, %s's kept"):format(want, have))
		return true
	end

	-- The live settings made the input's in use now. quiet: the caller refreshes. true: they changed.
	-- A profile's choice, a module or the welcome window writing (the mouse's): Begin before, End after.
	-- When the writes changed the mouse's values of these settings, the gamepad's copy is made again
	-- from them at the sync (your own gamepad changes kept till then). Nested: the outer one's End counts.
	local depth = 0
	-- (A Begin and its End run in one go, one frame. A count still up in a later frame is a
	-- write that errored before its End: dropped, else every later swap waited on it for the
	-- session. Checkup 2026-12-10, padvaluesdepthmatrix. Cost: a GetTime per call.)
	local depthAt
	local function DropStale()
		if depth > 0 and depthAt ~= GetTime() then
			depth = 0
			ns.Log("state", "gamepad values: a write before ended in an error; its hold dropped")
		end
	end
	local function Same(a, b)
		for list, rows in pairs(PAD_ROWS) do
			for _, row in ipairs(rows) do
				if a.rows[list][row] ~= b.rows[list][row] then return false end
			end
		end
		for _, key in ipairs(PAD_KEYS) do
			if a.keys[key] ~= b.keys[key] then return false end
		end
		return true
	end
	function ns.PadValuesBegin()
		DropStale()
		if depth == 0 then depthAt = GetTime() end
		depth = depth + 1
		if depth > 1 or not ns.db then return nil end
		ns.PadValuesSwap("mouse")
		return Take(ns.db)
	end
	function ns.PadValuesEnd(before)
		depth = math.max(0, depth - 1)
		if depth > 0 or not ns.db then return end
		if before and type(ns.db.padStash) == "table" and ns.db.padValuesMode ~= "pad"
			and not Same(before, Take(ns.db)) then
			ns.db.padStash.pad = nil
		end
		ns.PadValuesSync(true)
	end

	-- (Not between a Begin and its End, nor while the welcome window writes over a few calls.)
	function ns.PadValuesSync(quiet)
		DropStale()
		if depth > 0 then return false end
		local changed = ns.PadValuesSwap(ns.GamepadUIOn and ns.GamepadUIOn() and "pad" or "mouse")
		if changed and not quiet then
			ns.SaveProfile()
			SettingsChanged()
			if ns.ShoulderUpdateFollow then ns.ShoulderUpdateFollow() end
		end
		return changed
	end
end

-- A profile of your own's description (db.profileNotes: kept apart from its
-- settings, which are written over each time it's saved).
function ns.ProfileNote(name)
	return ns.db.profileNotes[name]
end

function ns.SetProfileNote(name, text)
	if builtinByName[name] then return end
	ns.db.profileNotes[name] = text ~= "" and text or nil
end

-- A profile's icon: a built-in's own, or the one picked for yours
-- (db.profileIcons: any of the game's icons, picked on the Profiles page).
function ns.ProfileIcon(name)
	local builtin = builtinByName[name]
	return builtin and builtin.icon or ns.db.profileIcons[name] or ns.HOVER_GROUP_ICONS[1]
end

function ns.SetProfileIcon(name, file)
	if builtinByName[name] then return end
	ns.db.profileIcons[name] = file
end

-- A random icon no profile has yet (for a new one), else any.
function ns.UnusedProfileIcon()
	local used, free = {}, {}
	for _, name in ipairs(ns.ProfileNames()) do used[ns.ProfileIcon(name)] = true end
	for i = 2, #ns.HOVER_GROUP_ICONS do
		if not used[ns.HOVER_GROUP_ICONS[i]] then free[#free + 1] = ns.HOVER_GROUP_ICONS[i] end
	end
	if #free == 0 then free = ns.HOVER_GROUP_ICONS end
	return free[math.random(#free)]
end

-- A new profile of your own from the current settings.
function ns.NewProfile(name)
	if ns.ProfileExists(name) then return false end
	LeaveOffState() -- (from the profile's settings, not the switches off for none picked)
	local saved = Snapshot(ns.ActiveProfile())
	-- Stored against the defaults (a player's profile has no built-in under it).
	local base, own = ns.ProfileBase(ns.ActiveProfile()), ns.ProfileBase(name)
	for k in pairs(ns.DEFAULTS) do
		if IsProfileKey(k) then
			local value = saved[k]
			if value == nil then value = base[k] end
			if value == own[k] then value = nil end
			saved[k] = value
		end
	end
	ns.SaveProfile()
	ns.db.profiles[name] = saved
	ns.db.profileNotes[name] = L["Started from %s."]:format(ns.ProfileLabel(ns.ActiveProfile()))
	-- (The profile it started from, by name: the welcome window's level for it,
	-- ns.ProfileFrom.)
	ns.db.profileFrom = ns.db.profileFrom or {}
	ns.db.profileFrom[name] = ns.db.profileFrom[ns.ActiveProfile()] or ns.ActiveProfile()
	ns.db.profileIcons[name] = ns.UnusedProfileIcon()
	Choose(name)
	ns.db.profileChosen = true
	return true
end

-- The profile one of your own started from (a built-in's name), or nil.
function ns.ProfileFrom(name)
	return name and ns.db and ns.db.profileFrom and ns.db.profileFrom[name] or nil
end

function ns.RenameProfile(old, new)
	if builtinByName[old] or ns.ProfileExists(new) then return false end
	if old == ns.ActiveProfile() then ns.SaveProfile() end
	if ns.RenameBackups then ns.RenameBackups(old, new) end -- (Backups.lua)
	ns.db.profiles[new], ns.db.profiles[old] = ns.db.profiles[old], nil
	ns.db.profileNotes[new], ns.db.profileNotes[old] = ns.db.profileNotes[old], nil
	ns.db.profileIcons[new], ns.db.profileIcons[old] = ns.db.profileIcons[old], nil
	if ns.db.profileFrom then ns.db.profileFrom[new], ns.db.profileFrom[old] = ns.db.profileFrom[old], nil end
	local points = ns.db.profileResetPoints
	if points then points[new], points[old] = points[old], nil end
	-- (Other characters with it as their own go back to the account's next login.)
	for _, holder in ipairs({ ns.db, ns.chardb }) do
		if holder.profile == old then holder.profile = new end
	end
	if ns.db.liveProfile == old then ns.db.liveProfile = new end
	return true
end

-- Deleting the active one switches to the default profile first.
function ns.DeleteProfile(name)
	if builtinByName[name] then return false end
	if name == ns.ActiveProfile() and ns.ProfileSwitchBlocked() then return false end
	if ns.BackupDeleted then ns.BackupDeleted(name) end -- (its last copy kept a while: Backups.lua)
	if name == ns.ActiveProfile() then ns.SetProfile(DEFAULT_PROFILE) end
	if ns.db.profile == name then ns.db.profile = DEFAULT_PROFILE end
	ns.db.profiles[name] = nil
	ns.db.profileNotes[name] = nil
	ns.db.profileIcons[name] = nil
	if ns.db.profileFrom then ns.db.profileFrom[name] = nil end
	ns.ForgetResetPoint(name)
	return true
end

local AgainstDefaults -- (below)

-- Reset points: a profile's settings as the player saved them, for Reset
-- profile and each page's Reset to go back to instead of the profile's
-- base. db.profileResetPoints[name] is stored as the profile is (changes
-- from its base, and its lists), so settings it doesn't change still follow
-- a built-in's values as they're updated.
function ns.HasResetPoint(name)
	local points = ns.db and ns.db.profileResetPoints
	return points ~= nil and points[name or ns.ActiveProfile()] ~= nil
end

function ns.SaveResetPoint(name)
	name = name or ns.ActiveProfile()
	if name == ns.ActiveProfile() then ns.SaveProfile() end
	ns.db.profileResetPoints = ns.db.profileResetPoints or {}
	-- (The one it replaces kept among the backups, to go back to: Backups.lua.)
	local old = ns.db.profileResetPoints[name]
	if old and ns.BackupProfile then
		ns.BackupProfile(name, "save", AgainstDefaults(old, ns.ProfileBase(name)))
	end
	ns.db.profileResetPoints[name] = CopyTable(ns.db.profiles[name] or {})
	ns.Log("state", "reset point saved: " .. name)
end

function ns.ForgetResetPoint(name)
	if ns.db.profileResetPoints then ns.db.profileResetPoints[name or ns.ActiveProfile()] = nil end
end

-- What a Reset goes back to: the profile's base, with its reset point on top.
function ns.ResetBase(name)
	name = name or ns.ActiveProfile()
	local base = ns.ProfileBase(name)
	local point = ns.db.profileResetPoints and ns.db.profileResetPoints[name]
	if not point then return base end
	local values = {}
	for k, v in pairs(base) do values[k] = v end
	for k, v in pairs(point) do values[k] = v end
	return WithRuleDefaults(values) -- (a point saved before a row had its rule)
end

-- Back to the profile's reset point if it has one, else its base: a
-- built-in's own values, or the defaults. True once done (false: in a fight).
-- original: a built-in's own values though the player saved over it. That save
-- is let go (each page's Reset goes to the original too, then), a copy of it
-- kept among the backups. (B245: there was no way back.)
function ns.ResetProfile(original)
	if ns.ProfileSwitchBlocked() then return false end
	if ns.CloseRuleEditor then ns.CloseRuleEditor() end -- (closed after, its rule came back over the reset)
	local name = ns.ActiveProfile()
	local letGo = original and ns.IsBuiltinProfile(name) and ns.HasResetPoint(name)
	if letGo then
		if ns.BackupProfile then
			ns.BackupProfile(name, "save", AgainstDefaults(ns.db.profileResetPoints[name], ns.ProfileBase(name)))
		end
		ns.ForgetResetPoint(name)
	end
	if ns.BackupProfile then ns.BackupProfile(name, "reset", nil, letGo) end -- (Backups.lua)
	local point = ns.db.profileResetPoints and ns.db.profileResetPoints[name]
	ns.db.profiles[name] = point and CopyTable(point) or nil
	-- (The game switches back to the profile's too: the Cooldown Manager or
	-- personal resource display turned on again if the player had switched it off.)
	for _, switch in ipairs(PROFILE_SWITCHES) do Marks()[switch.leftAlone] = nil end
	Load(name)
	ns.SettleProfileStyle("reset")
	SettingsChanged()
	return true
end

-- Kept by Reset Settings: what you made, and what the addon learned as you
-- played (not settings: losing them only makes it learn again).
local RESET_KEEPS = {
	"profileBackups", "deletedProfiles", "profileBackupsKeep", "profileBackupsDaily", -- (Backups.lua)
	"profileResetPoints", -- (your profiles' reset points)
	"cameraScripts", "customWheels", -- (your scripts, your own wheels)
	"zoneTints", "zonePresets", "zoneTintStrength", "timePhaseColors", "timePhaseStrength", -- (tints you picked)
	"myTints", "myTintNext", -- (tints you made)
	"styleMyThemes", "styleThemeBackups", "styleThemesDeleted", -- (your themes, for the account: StyleThemes.lua)
	"extraFrames", -- (frames you added)
	"cvarsLeftAlone", -- (game settings you kept as yours: the Game Settings page)
	"devEdits", -- (the dev copy's Module Editor)
	"flightTimes", "questDrops", "fishGotAway", "frameAddons", "smartFindLooks", "addonLooks", "goodSpeeds", "ownSpeeds", "selfTest",
	"slashUsage", -- (the /cine commands you use most: SlashComplete.lua)
	"shoulderCamScales", "shoulderCalibrations", -- (Shoulder Cam size factors measured per race/sex)
	"exploreIndex", -- (the game's Explore achievements' places, for this game build: CardMoments.lua)
}
-- What a built-in profile keeps of your changes on Reset Settings: the lists
-- you made in it (its settings go back to the built-in's).
local RESET_PROFILE_KEEPS = {
	"cameraRows", -- (your cameras and triggers)
	-- (Not frameRules: every Show in row's rule is a setting now, reset with
	-- the rest, at the user's ask.)
	"lowHealthMyThemes", "lowHealthThemeEdits", -- (your Vitals themes, and your versions of ours)
	"markNames", -- (the Nameplates page's rows' own names)
}

-- Back to a fresh install, and the UI reloads so it starts over (the welcome
-- window too). Every character back on the default profile, the account's
-- next login. settingsOnly (Reset Settings): every setting goes back, but
-- nothing you made: your own profiles stay as they are, the built-ins keep
-- the cameras, rules, themes and nameplate rows you made in them (their
-- changes backed up first), and your scripts, wheels, tints, backups and what
-- the addon learned stay. Without it (Reset Everything): all of it goes.
function ns.ResetAddon(settingsOnly)
	-- (Not in a fight: Edit Mode's layouts can't change then, nor the game
	-- settings put back.) Reset Settings leaves the layouts alone: Cinematic's
	-- stay, as you may have moved things in them (user's ask, 2026-11-18).
	local blocked
	if settingsOnly then
		blocked = InCombatLockdown()
	else
		blocked = ns.ResetLayouts and not ns.ResetLayouts()
	end
	if blocked then
		ns.Print(L["can't reset Cinematic in a fight: try again once it's over"])
		return
	end
	-- The Cooldown Manager and personal resource display off again if a
	-- profile turned them on.
	for _, switch in ipairs(PROFILE_SWITCHES) do
		if Marks()[switch.turnedOn] and GetCVar(switch.cvar) == "1" then SetCVar(switch.cvar, "0") end
	end
	-- The game's own settings put back first: Graphics+'s and those held for
	-- a feature (savedCVars). Wiped unrestored, ours stayed written for good
	-- and Graphics+ took them for the game's own.
	-- (The render distances first: one Graphics+ holds goes back through its note.)
	if ns.PlateWithin then ns.PlateWithin.PutBackRender() end
	if ns.GraphicsPlusPutBack then ns.GraphicsPlusPutBack() end
	-- (Every set holding one let go first, as the safety stop does: the
	-- last to let go writes yours. Left held, the reload's logout let go of
	-- them one by one: the first wrote the other's value, and the last found
	-- yours wiped, so CineMode's and Combat Text Style's Damage numbers
	-- stayed off. Audit 2026-11-23, Tools/audits/2026-11-23-reset-let-go-sets.md.)
	for _, set in ipairs(ns.cvarSets or {}) do
		if set.active then pcall(ns.ApplyCVarSet, set, false) end
	end
	-- (The Style pages' nameplate ticks too, kept apart in savedCVarBits: left to the reload's logout,
	-- one in a fight couldn't write them, and yours were wiped below. The mark: not held again before
	-- the reload. The picks stay as they are: ns.SaveProfile, below, saves them in your own profile.
	-- Fix card Tools/audits/2026-12-31-plate-holds-reset.md.)
	ns.resetUnderWay = true
	if ns.ReleaseStyleHolds then pcall(ns.ReleaseStyleHolds, "reset") end
	if ns.db.savedCVars then
		local held = {}
		for cvar in pairs(ns.db.savedCVars) do held[#held + 1] = cvar end
		for _, cvar in ipairs(held) do ns.RestoreCVar(cvar) end
	end
	-- The plate and name settings the Nameplates page's rows turned on for
	-- good, back to the player's own (Effects.lua).
	if ns.PutBackOwnCVars then ns.PutBackOwnCVars() end
	-- (The dev copy keeps the Vitals Vision theme looks made with DEV SET
	-- DEFAULT: work for LowHealthThemes.lua, not settings. resetKept: still a
	-- fresh install to Core.lua.)
	local kept = {}
	kept.vitalsThemeEdits = ns.isDev and CinematicDB and CinematicDB.vitalsThemeEdits or nil
	-- (The dev copy's test queue, both resets: its done marks, results and
	-- logs, Dev/TestQueue.lua. Wiped, a test already run came back checked in
	-- the picker at the reset's reload, and its session never got its result.
	-- The user, 2026-11-23: "i keep needing to do this test on reset".)
	if ns.isDev and type(CinematicDB) == "table" then
		for k, v in pairs(CinematicDB) do
			if type(k) == "string" and k:find("^testQueue") then kept[k] = v end
		end
	end
	-- (What the game's floating text draws until a restart: not a setting.
	-- Hide all floating text reset off still says "log out and back in to apply".)
	kept.worldTextLive = ns.db.worldTextLive or nil
	-- (A Skyriding probe's camera setting, mid-probe: yours, noted for the
	-- next login to put back (SkyrideCam.lua). Wiped, the probe's stayed for
	-- good. Audit 2026-11-23, Tools/audits/2026-11-23-skyride-probe-reset.md.)
	kept.skyrideProbeRestore = type(ns.db.skyrideProbeRestore) == "table" and next(ns.db.skyrideProbeRestore) ~= nil
		and ns.db.skyrideProbeRestore or nil
	-- (The dev copy keeps the flight times learned, Reset Everything too: each
	-- route takes a flight to learn again. The speed scale goes with them, as
	-- the times are saved at it: Camera.lua's RecordFlightTime.)
	if ns.isDev and type(ns.db.flightTimes) == "table" and next(ns.db.flightTimes) ~= nil then
		kept.flightTimes = ns.db.flightTimes
		kept.flightSpeedScale = ns.db.flightSpeedScale
	end
	if settingsOnly then
		ns.SaveProfile()
		local profiles = {}
		for name, saved in pairs(ns.db.profiles) do
			if type(saved) ~= "table" then
				-- (nothing to keep)
			elseif not builtinByName[name] and not allBuiltinNames[name] then
				profiles[name] = saved -- (your own: as it is)
			else
				-- A built-in: its changes backed up, then only what you made in it.
				if next(saved) and ns.BackupProfile and builtinByName[name] then ns.BackupProfile(name, "reset") end
				local mine = {}
				for _, k in ipairs(RESET_PROFILE_KEEPS) do
					if type(saved[k]) == "table" and next(saved[k]) ~= nil then mine[k] = saved[k] end
				end
				-- (Nameplates rows you added. Not the nameplates' own cast bar settings, any
				-- row's Look, or a combat text's or spell's own: settings, reset with the rest, 2026-11-26.)
				EachRowSetting(saved, function(k, v)
					if not OwnLookSetting(k) then mine[k] = v end
				end)
				if next(mine) then
					-- (With the once-only marks, as below: some updates mark each
					-- profile, Core.lua's TargetUpgrades. Built-ins' saved changes
					-- carry none, so the db's.)
					for k, v in pairs(ns.db) do
						if v == true and type(k) == "string" and k:find("V%d+$") and ns.DEFAULTS[k] == nil then mine[k] = v end
					end
					profiles[name] = mine
				end
			end
		end
		kept.profiles = profiles
		for _, k in ipairs(RESET_KEEPS) do
			local v = ns.db[k]
			if type(v) == "table" and next(v) ~= nil then kept[k] = v end
		end
		-- (The first pick's game settings box, seen once: not asked again.)
		kept.gameSettingsNoticeSeen = ns.db.gameSettingsNoticeSeen or nil
		-- (The yes to the game's experimental camera settings, the Shoulder
		-- Cam's: an agreement, not a setting. Reset Everything asks again.)
		kept.shoulderCamNoticed = ns.db.shoulderCamNoticed or nil
		-- The once-only updates done (Core.lua's ...V1, ...V2 marks): the kept
		-- profiles have them already. Without the marks they ran again at the
		-- reload, writing their old values into the built-ins (the profile came
		-- up "(changed)" straight after a reset) and over your own profiles.
		for k, v in pairs(ns.db) do
			if v == true and type(k) == "string" and k:find("V%d+$") and ns.DEFAULTS[k] == nil then kept[k] = v end
		end
	end
	if next(kept) then kept.resetKept = true end
	CinematicDB = next(kept) and kept or nil
	-- (The character's memory of play stays: places Discovered's card has
	-- shown, talking heads heard, totems put down. Not settings, and losing
	-- them replays them.)
	-- Reset Settings: Edit Mode's side too (your own layout to go back to, the
	-- action bars a layout of ours switched on), as its layouts stay.
	local char = CinematicCharDB
	-- (fiTicked: Forever Immersion's Don't fade boxes we ticked for Ours, so
	-- they're still unticked again after a reset: Support/ForeverImmersion.lua.)
	-- (trackQuestOwed: quest tracking a search still has to give back, UI/NodeSweep.lua.)
	local keepChar = { cardSeen = true, talkingHeadSeen = true, cooldownTotemSpells = true, fiTicked = true,
		trackQuestOwed = true, questPOIsRepaired = true } -- (and its once-only repair, done)
	if settingsOnly then keepChar.layoutOwn, keepChar.layoutBarsOn = true, true end
	local charKept = {}
	if type(char) == "table" then
		for k in pairs(keepChar) do charKept[k] = char[k] end
	end
	CinematicCharDB = next(charKept) and charKept or nil
	ns.db.profiles = {} -- (so logout's ns.SaveProfile writes into nothing kept)
	ns.Reload() -- (Forever: the popup's secure Reload button does it, QoL/Reload.lua)
end

-- (2026-11-26: the nameplates' own cast bar settings, <key>_PLATE (PlateCastStyle.lua's
-- CastPlateDefault): no defaults, so not in the DEFAULTS loops below. fn(key) for each the
-- live settings have otherwise than the base.) (And the rows' Looks, 2026-12-13; Combat Text
-- Style's texts' and spells' own, 2026-12-16.)
local function LookChanges(base, fn)
	local seen = {}
	for _, t in ipairs({ ns.db, base }) do
		for k in pairs(t) do
			-- (None of them has a default: nearly every key is passed over by that alone.)
			if ns.DEFAULTS[k] == nil and not seen[k] and OwnLookSetting(k) then
				seen[k] = true
				if ns.db[k] ~= base[k] then fn(k) end
			end
		end
	end
end

-- (2026-12-13: the Follow HUD's two, kept as they were when their defaults
-- changed, ns.FollowHudOffKeep and ns.FollowTextKeep: nothing to see with the
-- Shoulder Cam off, so not a change of the player's then.)
local FOLLOW_IDLE = { shoulderCamFrames = true, shoulderCamFollowSelfText = true }
-- (And 2026-12-27: what a player from before keeps as its start changed for new installs, Migrations.lua's
-- enemyAnyDistanceV1 and enemyNamesAlwaysV1: not theirs either.)
local FROM_BEFORE = { plateNearYards = 30, nameAlwaysEnemies = false }
-- (With that distance kept, the nearby line is still what's on Always: Migrations.lua's nearbyIntoKindsV1.)
local WITH_30 = { plateAlwaysNearbyEnemies = true, plateAlwaysEnemies = false, plateAlwaysEnemyNPCs = false,
	plateNearWasPlayers = false, plateNearWasMobs = false }
-- (And what is on for new installs only, kept off for them: Migrations.lua's ns.CardsOnForNewOnly and its lists. Not one
-- the profile had on before that too, nor one off while others of its list are on: those are the player's. Each base's
-- lists worked out once, only when one differs; a list is walked till the first one on.)
local keptOff, keptOffBase
local function KeptOff(k)
	if ns.db[k] ~= false then return false end
	local base = ns.ProfileBase()
	if keptOffBase ~= base then
		local lists, old, byKey = { ns.CARDS_ON_NEW or {}, ns.NEW_ZONE_ON_NEW or {}, ns.BOAT_CARDS_ON_NEW or {},
			ns.GAINS_CARD_ON_NEW or {}, ns.PET_CARD_ON_NEW or {}, ns.POWER_LINES_ON_NEW or {}, ns.NEAR_LEVEL_ON_NEW or {} }, {}, {}
		for _, list in ipairs(lists) do
			for _, key in ipairs(list) do
				if ns.DEFAULTS[key] ~= nil then old[key] = false end
			end
		end
		local raw = ns.RawProfileBase(ns.ActiveProfile(), old)
		for _, list in ipairs(lists) do
			local kept = {}
			for _, key in ipairs(list) do
				if old[key] == false and raw[key] == false then
					kept[#kept + 1] = key
					byKey[key] = kept
				end
			end
		end
		keptOff, keptOffBase = byKey, base
	end
	local kept = keptOff[k]
	if not kept then return false end
	for _, key in ipairs(kept) do
		if ns.db[key] ~= false then return false end
	end
	return true
end
local function IdleKept(k)
	if WITH_30[k] ~= nil then return ns.db.startsFromBefore and ns.db.plateNearYards == 30 and ns.db[k] == WITH_30[k] end
	if FROM_BEFORE[k] ~= nil then return ns.db.startsFromBefore and ns.db[k] == FROM_BEFORE[k] end
	if ns.db.startsFromBefore and KeptOff(k) then return true end
	return FOLLOW_IDLE[k] and not ns.db.shoulderCam
end

-- Settings changed from the active profile's base, for the Profiles page's
-- "(changed)". (Not the lists: those are tables whatever's in them. Nor what
-- the Vitals theme put on: LowHealth.lua's SyncThemeLook, not the player.)
function ns.ProfileChanged()
	local base = ns.ProfileBase()
	local fromTheme = type(ns.db.lowHealthFromTheme) == "table" and ns.db.lowHealthFromTheme.values or {}
	for k in pairs(ns.DEFAULTS) do
		if IsProfileKey(k) and ns.db[k] ~= base[k] and not (fromTheme[k] ~= nil and fromTheme[k] == ns.db[k]) and not IdleKept(k) then
			return true
		end
	end
	local changed = false
	LookChanges(base, function() changed = true end)
	return changed
end

-- /cine debug changed: what makes the Profiles page say "(changed)", each
-- setting with its value, the profile's and the default.
function ns.ProfileChangedDebug()
	local base = ns.ProfileBase()
	local fromTheme = type(ns.db.lowHealthFromTheme) == "table" and ns.db.lowHealthFromTheme.values or {}
	local keys = {}
	for k in pairs(ns.DEFAULTS) do
		if IsProfileKey(k) and ns.db[k] ~= base[k] and not (fromTheme[k] ~= nil and fromTheme[k] == ns.db[k]) and not IdleKept(k) then
			keys[#keys + 1] = k
		end
	end
	LookChanges(base, function(k) keys[#keys + 1] = k end)
	table.sort(keys)
	local head = ("profile %s, changed %s, picked %s, new install %s, Vitals theme %s: %d setting(s) differ")
		:format(tostring(ns.ActiveProfile()), tostring(ns.ProfileChanged()), tostring(ns.db.profileChosen), tostring(ns.newInstall),
			tostring(ns.db.lowHealthTheme), #keys)
	ns.Print(head) -- (printed lines go in the log too: Diagnostics.lua)
	for _, k in ipairs(keys) do
		ns.Print(("%s = %s (profile's %s, default %s)"):format(k, tostring(ns.db[k]), tostring(base[k]),
			tostring(ns.DEFAULTS[k])))
	end
end

-- A profile's saved changes over its base, as changes from the defaults
-- (as your own profiles are stored), and its lists.
function AgainstDefaults(saved, base)
	local shared = {}
	for k, default in pairs(ns.DEFAULTS) do
		if IsProfileKey(k) then
			local value = saved[k]
			if value == nil then value = base[k] end
			if value ~= default then shared[k] = CopyTable(value) end
		end
	end
	for _, k in ipairs(PROFILE_TABLES) do
		local list = saved[k] or base[k]
		-- (Not Yours: a way back to a look on this profile, not part of how it looks.)
		if type(list) == "table" and next(list) ~= nil and k ~= "plateThemeYours" and k ~= "rowWas" then shared[k] = CopyTable(list) end
	end
	EachRowSetting(saved, function(k, v) shared[k] = v end)
	-- (Always said, so a code keeps each box as its maker had it.)
	for _, k in ipairs({ "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs", "followEnemyNames",
		"followFriendlyNames", "followFriendlyNPCNames" }) do
		shared[k] = saved[k]
		if shared[k] == nil then shared[k] = base[k] end
	end
	return shared
end

-- A profile's settings for sharing (Share.lua): what differs from the
-- defaults, and its lists. (Against the defaults, not a built-in's values,
-- so it comes out the same on a version whose built-ins have changed.)
function ns.ProfileForSharing(name)
	if name == ns.ActiveProfile() then ns.SaveProfile() end
	return AgainstDefaults(ns.db.profiles[name] or {}, ns.ProfileBase(name))
end

-- Settings that are a word or a number: "auto"/"game" or a file number,
-- the nameplate style's number. (Same-kind only, a picked one was skipped
-- on import and backup restores, 2026-11-18.)
local WORD_OR_NUMBER = {
	stylePlate = true, -- (PlateHealthStyle.lua: "game" or the style's number)
	-- (PlateHealthStyle.lua's game nameplate settings: "game" or the number picked.)
	plateGameSize = true, plateGameAuraScale = true, plateGameDebuffPadding = true,
	lowHealthSound = true, lowHealthGamePattern = true, lowHealthGamePattern2 = true, lowHealthGameMask = true, -- (LowHealth.lua)
	cardOffsetY_revived = true, -- (Cards.lua: "default", as its card type, or the 0.15 it started at in v2.1.73 and v2.1.74)
}

-- Whether a shared setting is one this version has: a list, or a setting
-- of the same kind as its default. (The rest are skipped on import.)
function ns.KnownProfileSetting(key, value)
	if type(key) ~= "string" then return false end
	for _, k in ipairs(PROFILE_TABLES) do
		if k == key then return type(value) == "table" and ns.ProfileTableShaped(key, value) end
	end
	local default = ns.DEFAULTS[key]
	-- (An old grid's setting, from before they went over: kept, to go over as it's added.)
	if default == nil then default = ns.OldGridDefault(key) end
	-- (A row added on the Style hub's Nameplates page: as its kind's.)
	if default == nil then default = ns.MarkRowDefault(key) end
	if default == nil or not IsProfileKey(key) then return false end
	if WORD_OR_NUMBER[key] then return type(value) == "string" or type(value) == "number" end
	-- (Name Style's settings start as the word "inherit", whatever kind their values are: NameRowLook.lua.)
	return type(value) == type(default) or ns.NameValueFits ~= nil and ns.NameValueFits(key, value)
end

-- The lists read entry by entry, from a shared string: each entry as the
-- code reads it, or the whole list refused (it isn't one of ours).
-- Mouseover groups: each a table (ns.PreviewProfile reads group.preset), its
-- Hover reach and Stays after mouseover numbers (compared every frames pass:
-- a word there errored each time. Checkup 2026-12-12).
-- (Audit 2026-11-22: any table was taken.)
function ns.ProfileTableShaped(key, value)
	if key == "hoverGroups" then
		for _, group in pairs(value) do
			if type(group) ~= "table" or (group.members ~= nil and type(group.members) ~= "table") then return false end
			if group.reach ~= nil and type(group.reach) ~= "number" then return false end
			if group.stay ~= nil and type(group.stay) ~= "number" then return false end
		end
	elseif key == "rowHiddenAlpha" then
		-- (Each row's Opacity while hidden: a number, or ns.RowHiddenAlpha errors
		-- at every fade of that row. 2026-12-10.)
		for _, alpha in pairs(value) do
			if type(alpha) ~= "number" then return false end
		end
	elseif key == "prOwn" then
		for _, text in pairs(value) do
			if type(text) ~= "string" then return false end
		end
	elseif key == "rowWas" then
		for _, was in pairs(value) do
			if type(was) ~= "table" then return false end
		end
	elseif key == "padStash" then
		-- (The other input's kept values, as Take makes them: per side, rows' lists of
		-- on/off and keys of numbers or on/off. Anything else made ns.PadValuesSwap's Put
		-- error at load and at every gamepad UI switch, or wrote it live. 2026-12-10.)
		for _, side in pairs(value) do
			if type(side) ~= "table" then return false end
			if side.rows ~= nil then
				if type(side.rows) ~= "table" then return false end
				for _, list in pairs(side.rows) do
					if type(list) ~= "table" then return false end
					for _, on in pairs(list) do
						if type(on) ~= "boolean" then return false end
					end
				end
			end
			if side.keys ~= nil then
				if type(side.keys) ~= "table" then return false end
				for _, v in pairs(side.keys) do
					if type(v) ~= "number" and type(v) ~= "boolean" then return false end
				end
			end
		end
	elseif key == "groupKept" then
		-- (Each switch: a list of what was on.)
		for _, kept in pairs(value) do
			if type(kept) ~= "table" then return false end
		end
	elseif key == "plateThemeYours" then
		return false -- (never shared: AgainstDefaults)
	elseif key == "plateTypes" then
		-- (Each kind: settings' keys to values, of the same kind as All plates' take. PlateTypes.lua.)
		for _, own in pairs(value) do
			if type(own) ~= "table" then return false end
			for at, v in pairs(own) do
				if type(at) ~= "string" or type(v) == "table" then return false end
				local all = ns.DEFAULTS[at] ~= nil and at or "othersMark" .. at
				if (ns.DEFAULTS[all] ~= nil or ns.MarkRowDefault(all) ~= nil) and not ns.KnownProfileSetting(all, v) then
					return false
				end
			end
		end
	elseif key == "combatTextSpells" then
		-- (Each: a spell's name to { school, kind, icon, ticks }.)
		for name, info in pairs(value) do
			if type(name) ~= "string" or type(info) ~= "table" then return false end
			if info.school ~= nil and type(info.school) ~= "number" then return false end
			if info.kind ~= nil and info.kind ~= "damage" and info.kind ~= "heal" and info.kind ~= "pet" then return false end
			if info.icon ~= nil and type(info.icon) ~= "number" and type(info.icon) ~= "string" then return false end
		end
	end
	return true
end
-- One entry of the old Follow HUD pick's undo list (ns.FollowHudPicksBack,
-- Migrations.lua): a profile setting's key (a row's: a string or number),
-- what was there and what it set.
function ns.FollowHudEntryOk(entry)
	if type(entry) ~= "table" or type(entry.key) ~= "string" then return false end
	if entry.row ~= nil and type(entry.row) ~= "string" and type(entry.row) ~= "number" then return false end
	if not IsProfileKey(entry.key) then return false end
	return ns.DEFAULTS[entry.key] ~= nil or ns.IS_PROFILE_TABLE[entry.key] == true
end

-- A new profile of your own from shared settings (stored against the
-- defaults, as your own are), switched to.
function ns.AddSharedProfile(name, settings, note, icon)
	if ns.ProfileExists(name) then return false end
	if ns.ProfileSwitchBlocked() then return false end -- (switched to below)
	-- (One shared from before the old grids went over: theirs go over now. Not
	-- an effect's switch being off: that's a setting of today's too, and taking
	-- it as an old one cleared its Show in row, 2026-11-18.)
	ns.ConvertOffGrids(settings, ns.OldGridDefault)
	ns.db.profileIcons[name] = icon or ns.UnusedProfileIcon()
	ns.db.profiles[name] = settings
	ns.db.profileNotes[name] = note
	ns.SetProfile(name)
	ns.Log("state", "profile imported: " .. name)
	-- Some looks (the Personal Resource Display's style, tested) only come
	-- right after a reload, so one's offered: restoring a backup or a deleted
	-- profile, or an import, all come through here.
	StaticPopupDialogs.CINEMATIC_PROFILE_ADDED_RELOAD = {
		text = L["Some style settings only show right after a reload. Reload now?"],
		button1 = RELOADUI or L["Reload"], button2 = L["Later"],
		OnAccept = function() ns.Reload() end, cineReload = 1,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	ns.ShowPopup("CINEMATIC_PROFILE_ADDED_RELOAD")
	return true
end

-- Ticked: this character keeps the profile it's on as its own, and
-- switching changes only its. Unticked: back to the account's profile.
function ns.SetCharacterProfile(own)
	if own then
		ns.chardb.profile = ns.ActiveProfile()
	elseif ns.IsCharacterProfile() then
		-- (Back to the account's: a switch, so not in a fight.)
		if ns.db.profile ~= ns.ActiveProfile() and ns.ProfileSwitchBlocked() then return end
		if ns.CloseRuleEditor then ns.CloseRuleEditor() end -- (as ns.SetProfile)
		ns.chardb.profile = nil
		if ns.db.profile ~= ns.ActiveProfile() then
			ns.SaveProfile()
			ns.db.liveProfile = ns.db.profile
			Load(ns.db.profile)
			ns.SettleProfileStyle("profile")
			SettingsChanged()
		end
	end
end

-- After the settings load (Core.lua). Settings from before profiles become
-- the default profile's, changes and all.
function ns.InitProfiles()
	CinematicCharDB = CinematicCharDB or {}
	ns.chardb = CinematicCharDB
	local db, chardb = ns.db, ns.chardb
	-- (The profile switches' marks were account-wide before 2026-11-13: dropped.)
	db.cdmTurnedOn, db.cdmLeftAlone, db.prdTurnedOn, db.prdLeftAlone = nil, nil, nil, nil
	db.profiles = db.profiles or {}
	db.profileNotes = db.profileNotes or {}
	db.profileIcons = db.profileIcons or {}
	db.devRecipes, db.devModules = nil, nil -- (the Profile Builder's changes, from before the Module Editor)
	-- Built-ins called something else before: their settings and picks move over.
	local liveRenamed = false
	for _, profile in ipairs(ns.BUILTIN_PROFILES) do
		for _, old in ipairs(profile.oldNames or {}) do
			if db.profiles[old] and not db.profiles[profile.name] then
				db.profiles[profile.name], db.profiles[old] = db.profiles[old], nil
			end
			for _, holder in ipairs({ db, chardb }) do
				if holder.profile == old then holder.profile = profile.name end
			end
			if db.liveProfile == old then
				db.liveProfile = profile.name
				liveRenamed = true
			end
		end
	end
	-- Built-ins Cinematic no longer has (ns.OLD_PROFILES): the one you're on
	-- becomes a profile of your own, named as it was shown, your settings as
	-- they are; one you're not on is deleted, its modules gone with it.
	-- Characters with a kept one as theirs follow when they next log in
	-- (db.retiredProfiles: the old name, and what it's called now).
	db.retiredProfiles = db.retiredProfiles or {}
	for _, profile in ipairs(ns.OLD_PROFILES) do
		local old = profile.name
		if profile.drop then
			-- (Forever's old built-ins date from before it was out: nobody's to
			-- keep, so only the three built-ins show. Ones kept before go too;
			-- whoever was on one gets the default profile, below.)
			local kept = db.retiredProfiles[old]
			if kept and db.profileNotes[kept]
				and db.profileNotes[kept]:find(profile.label or old, 1, true) then
				db.profiles[kept], db.profileIcons[kept], db.profileNotes[kept] = nil, nil, nil
			end
			db.profiles[old], db.retiredProfiles[old] = nil, nil
		elseif db.retiredProfiles[old] == old then
			-- (Kept under the same name: yours now, not the old built-in's.)
		elseif db.liveProfile ~= old or db.retiredProfiles[old] then
			db.profiles[old] = nil
		else
			local own = AgainstDefaults(Snapshot(old), ns.ProfileBase(old))
			db.profiles[old] = nil
			local label = profile.label or old
			local name, n = label, 1
			while ns.ProfileExists(name) do
				n = n + 1
				name = label .. " " .. n
			end
			db.profiles[name] = own
			db.profileNotes[name] = L["Kept from the %s profile, which Cinematic no longer has."]:format(label)
			db.retiredProfiles[old] = name
		end
		local moved = db.retiredProfiles[old]
		if moved then
			for _, holder in ipairs({ db, chardb }) do
				if holder.profile == old then holder.profile = moved end
			end
			if db.liveProfile == old then db.liveProfile = moved end
		end
	end
	wipe(baseCache) -- (worked out under the old names before)
	-- Your own profiles made before they had icons get one each.
	for _, name in ipairs(ns.ProfileNames()) do
		if not builtinByName[name] and not db.profileIcons[name] then
			db.profileIcons[name] = ns.UnusedProfileIcon()
		end
	end
	-- Only a new player is asked to pick one (Welcome.lua); everyone else has
	-- their settings already.
	if db.profileChosen == nil then
		db.profileChosen = not ns.newInstall
	end
	if not db.profile or not ns.ProfileExists(db.profile) then
		db.profile = DEFAULT_PROFILE
	end
	-- (One deleted or renamed on another character: the account's again.)
	if chardb.profile and not ns.ProfileExists(chardb.profile) then
		chardb.profile = nil
	end
	db.liveProfile = db.liveProfile or db.profile
	local wanted = chardb.profile or db.profile
	if wanted ~= db.liveProfile then
		LeaveOffState() -- (loaded over below: switched off again after)
		if ns.ProfileExists(db.liveProfile) then ns.SaveProfile() end
		db.liveProfile = wanted
		Load(wanted)
		-- (Its Style pages at the game's look off, as a profile picked: at
		-- login, once the pages' own checks can run. Migrations.lua's
		-- ns.StyleGameOffOnce; card Tools/audits/2026-12-10-style-game-off-character.md.)
		ns.settleStyleAtLogin = true
	elseif liveRenamed or ns.newInstall then
		LeaveOffState()
		-- (The one in use renamed: loaded again from its saved changes, so what
		-- its new built-in adds, like retail's own action bar groups, comes in.
		-- A fresh install or Reset addon too: the default profile's own lists,
		-- like those groups, aren't in the defaults the live settings start from.)
		Load(wanted)
	end
	-- (No profile picked yet: every page off till one is.)
	if not db.profileChosen then ns.SwitchOffUntilPicked() end
	ns.WarmPartValues()
end
