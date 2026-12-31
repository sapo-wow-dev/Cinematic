-- Cinematic: effects that follow cinematic mode. Hidden names, music,
-- nameplates, world tooltips and the letterbox bars.
local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Effects.lua")
local L = ns.L

ns.letterboxDirty = false
-- Game settings (CVars) that change while cinematic. The player's original
-- values are saved on the way in and put back on the way out. Originals are
-- also kept in the saved variables so a crash or disconnect can't leave names
-- switched off for good. CVars this client doesn't have are skipped.
-- Names, in the rows the Nameplates page lists: the game's own name
-- options, in its order. In cinematic mode each row hides unless kept up:
-- nameCombat<key> in fights, otherwise nameKeep<key> in the open world and
-- nameIn<place><key> elsewhere, like the plates. Minions rows (indent) sit
-- under their players' rows and cover pets, guardians and totems too.
-- Rows marked plate are for units with nameplates: in CineMode away from
-- dungeons and raids (ns.PlatesForcedHere) a kept name shows on the unit's
-- plate, the rest of the plate hidden, as a unit with a plate switched on
-- gets no name over its head (even with the plate faded out). Beyond plate
-- range, where no unit has one, the game's own names still show as the rows
-- say. Your own name and critters' have no plate.
ns.NAME_GROUPS = {
	{ key = "Self", label = L["My name"], cvars = { "UnitNameOwn" } },
	-- The game's NPC Names choice (None, quest NPCs... all NPCs) split three
	-- ways: hostile, neutral and friendly NPCs. On plates (CineMode, near
	-- enough) each row decides its own; beyond them, and in dungeons and raids,
	-- the game's settings do: hostile ones have one of their own, friendly ones
	-- only quest and interactive NPCs', neutral ones none. Its All NPCs setting
	-- (UnitNameNPC: the only one with neutral NPCs, and friendly ones you can't
	-- talk to, guards say) shows them all: up only while all three rows are
	-- (see the AllNPCs set, SyncNameRow).
	{ key = "HostileNPCs", label = L["Hostile NPCs"], plate = true, npcs = true,
		cvars = { "UnitNameHostleNPC" } },
	{ key = "NeutralNPCs", label = L["Neutral NPCs"], plate = true, npcs = true, cvars = {} },
	{ key = "FriendlyNPCs", label = L["Friendly NPCs"], plate = true, npcs = true,
		cvars = { "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName" } },
	-- Friendly and neutral NPCs with a title under their names (<Repair
	-- Vendor>, <Innkeeper>), of the kinds its Kinds menu ticks (PlateGuild's
	-- ns.PlateServiceMatch): their names kept on their plates whatever their
	-- kind's row says, or just their titles (nameServiceShow). Beyond plate
	-- range the game's own names for NPCs with something for you
	-- (UnitNameInteractiveNPC, shared with Friendly NPCs: see cvarKeys).
	{ key = "ServiceNPCs", label = L["Service NPCs"], indent = true, plate = true, cvars = { "UnitNameInteractiveNPC" },
		shared = true,
		tip = L[" NPCs with a title under their name, like vendors and innkeepers."] },
	{ key = "Critters", label = L["Critters and pets"], cvars = { "UnitNameNonCombatCreatureName" } },
	-- (groupRow: the group's row that keeps these names up too, in dungeons and
	-- raids: see NameKeptHere.)
	{ key = "Friends", label = L["Friendly players"], plate = true, cvars = { "UnitNameFriendlyPlayerName" },
		groupRow = "GroupMembers" },
	{ key = "FriendlyMinions", label = L["Minions"], indent = true, plate = true, groupRow = "GroupMinions",
		cvars = {
			"UnitNameFriendlyMinionName", "UnitNameFriendlyPetName", "UnitNameFriendlyGuardianName",
			"UnitNameFriendlyTotemName",
		} },
	-- Friendly players while they fight themselves, by plate (2026-12-27, Plates/PlateFighting.lua). Off to start. Their
	-- plates are asked for only where the row can show now: ns.plates.FightingWants.
	-- (Not L["Fighting"]: that's /cine why's two addons fighting over a frame, another word in most languages.)
	{ key = "FriendsFighting", label = L["While fighting"], indent = true, plate = true, plateOnly = true, unitRow = true,
		cvars = {}, ofKind = "Friends",
		tip = L[" Friendly players while they fight: their names on their nameplates in CineMode."] },
	-- The players in your party or raid, and their pets and minions (yours
	-- left out), their names alone kept on their plates whatever Friendly
	-- players and its Minions say. The game has no setting of its own for them
	-- (plateOnly): beyond plate range, the Friendly players rows decide. In
	-- dungeons and raids, where friendly plates are locked, a row kept up keeps
	-- the game's friendly names (ofKind's) up while you're grouped: the friendly
	-- players in there are your group.
	{ key = "GroupMembers", label = L["Group members"], plate = true, plateOnly = true, unitRow = true, cvars = {},
		ofKind = "Friends",
		tip = L[" Your party or raid members' names on their nameplates in CineMode."] },
	{ key = "GroupMinions", label = L["Minions"], indent = true, plate = true, plateOnly = true, unitRow = true,
		cvars = {}, ofKind = "FriendlyMinions",
		tip = L[" Your party or raid members' pet and minion names in CineMode."] },
	{ key = "Enemies", label = L["Enemy players"], plate = true, cvars = { "UnitNameEnemyPlayerName" } },
	{ key = "EnemyMinions", label = L["Minions"], indent = true, plate = true,
		cvars = {
			"UnitNameEnemyMinionName", "UnitNameEnemyPetName", "UnitNameEnemyGuardianName",
			"UnitNameEnemyTotemName",
		} },
	-- Players' guilds (<Guild>) under their names, wherever their names show:
	-- over their heads, and on plates showing just the name (PlateGuild.lua).
	{ key = "Guild", label = L["Guild names"], cvars = { "UnitNamePlayerGuild" },
		tip = L[" Players' guild names, shown under their names."] },
	-- Not in the game's menu: whatever you've targeted shows its name
	-- even with its kind's names off, unless this is off too. Its boxes are
	-- the Target section's Names row (ns.NAME_TARGET_ROWS: YourTarget, its rule
	-- naming kinds), which the game's one setting follows. On a plate: your
	-- target's, as its row says, whatever its kind's row says.
	{ key = "Target", label = L["Target"], plate = true, cvars = { "UnitNameFocused" }, rows = ns.NAME_TARGET_ROWS },
	-- The Target section's Mouseover names row: the unit under the mouse shows
	-- its name on its plate while the mouse is on it (ns.plates.hover), whatever
	-- its kind's row says. No game setting of its own (plateOnly). Laid out on
	-- the Target tab (mouse), not with the kinds.
	{ key = "YourMouseover", label = L["Mouseover names"], plate = true, plateOnly = true, mouse = true, cvars = {} },
}
-- Recent allies (WoW Forever, 2026-12-03): the players on your Recent Allies
-- list, their names alone kept on their plates whatever Friendly players
-- says (on by default: Always). No game setting (plateOnly). Friendly player
-- plates come on for it only while an online ally is in your zone
-- (ns.RecentAllyHere: FriendWants). Not on retail (NameRowLook.lua's gate).
if ns.RECENT_ALLIES_ON then
	for i, group in ipairs(ns.NAME_GROUPS) do
		if group.key == "GroupMinions" then
			table.insert(ns.NAME_GROUPS, i + 1, { key = "RecentAllies", label = L["Recent allies"], indent = true,
				plate = true, plateOnly = true, unitRow = true, cvars = {}, ofKind = "Friends",
				tip = L[" The players on your Recent allies list: their names on their nameplates in CineMode."] })
			break
		end
	end
end
-- TRP3 players (with Total RP 3, 2026-12-10): the players it knows as
-- roleplayers, their names alone kept on their plates whatever Friendly
-- players says (off by default), its [OOC] mark with them. No game setting
-- (plateOnly). Next to Recent allies; only with Total RP 3 on for this
-- character (Support/TotalRP3.lua's ns.TRP3_NAMES_ON): no row without it.
if ns.TRP3_NAMES_ON then
	for i, group in ipairs(ns.NAME_GROUPS) do
		if group.key == (ns.RECENT_ALLIES_ON and "RecentAllies" or "GroupMinions") then
			table.insert(ns.NAME_GROUPS, i + 1, { key = "TRP3Players", label = L["TRP3 players"], indent = true,
				plate = true, plateOnly = true, unitRow = true, cvars = {}, ofKind = "Friends",
				tip = L[" Players with a Total RP 3 profile: their names on their nameplates in CineMode."] })
			break
		end
	end
end
ns.OnLanguage(function() ns.TranslateFields(ns.NAME_GROUPS, "label") end)
-- (The Names rows for particular units: your group's, recent allies', TRP3
-- players'. See PlateAlphas. On ns: this file's main chunk is at Lua's 200 locals.)
ns.UNIT_NAME_ROWS = { "GroupMembers", "GroupMinions", "FriendsFighting" }
if ns.RECENT_ALLIES_ON then ns.UNIT_NAME_ROWS[#ns.UNIT_NAME_ROWS + 1] = "RecentAllies" end
if ns.TRP3_NAMES_ON then ns.UNIT_NAME_ROWS[#ns.UNIT_NAME_ROWS + 1] = "TRP3Players" end
-- (And its Nameplates row, 2026-12-15: the Friendly tab's, under Recent allies'.)
if ns.TRP3_NAMES_ON then ns.PLATE_UNIT_ROWS[#ns.PLATE_UNIT_ROWS + 1] = "TRP3Players" end

local CVAR_SETS = {}
for _, group in ipairs(ns.NAME_GROUPS) do
	group.keys = group.rows or { group.key } -- (the grid rows its boxes are in)
	-- Secure: the game blocks changing name settings in combat. A fight's
	-- names are set just before it starts (ns.UpdateCVarsForFight).
	-- A setting a shared row (Service NPCs) has too goes in a set of its own,
	-- kept while either row is up (InteractiveNPCs: see NameKeptHere), so no
	-- two sets hold it. The shared row has no set of its own.
	local values = {}
	for _, cvar in ipairs(group.shared and {} or group.cvars) do
		if cvar == "UnitNameInteractiveNPC" then
			CVAR_SETS[#CVAR_SETS + 1] = ns.CVarSet("Names: interactive NPCs",
				"CineMode hides them unless Friendly NPCs or Service NPCs names stay up",
				{ key = "InteractiveNPCs", values = { [cvar] = "0" }, secure = true, playerWins = true })
		else
			values[cvar] = "0"
		end
	end
	if not group.shared and not group.plateOnly then
		CVAR_SETS[#CVAR_SETS + 1] = ns.CVarSet("Names: " .. group.key, "CineMode hides this kind's names over heads",
			{ key = group.key, values = values, secure = true, playerWins = true })
	end
end
-- The game's All NPCs names: off unless all three NPC rows are kept up here.
local NPC_ALL = "UnitNameNPC"
CVAR_SETS[#CVAR_SETS + 1] = ns.CVarSet("Names: All NPCs", "off unless all three NPC name rows stay up",
	{ key = "AllNPCs", values = { [NPC_ALL] = "0" }, secure = true, playerWins = true })
-- With your game on All NPC Names the hostile setting is off, so taking All
-- NPCs away left enemies past plate range unnamed: that setting on instead,
-- while All NPCs is held off and the Hostile row doesn't hide them.
CVAR_SETS[#CVAR_SETS + 1] = ns.CVarSet("Names: enemies, for All NPCs",
	"enemy names stay while All NPC names is held off",
	{ key = "EnemiesForAll", values = { UnitNameHostleNPC = "1" }, secure = true, playerWins = true })
-- Your target's name on its plate in dungeons and raids. "All plates on" (its
-- nameplateForceShowUnitName) is let go there for the friendly plates' sake,
-- and with its kind's names held off the game left your target a bar with no
-- name out of fights (Windrunner Spire, 2026-12-26). This one names your
-- target's plate alone (CompactUnitFrame's ShouldShowName). Fix card
-- Tools/audits/2026-12-26-dungeon-target-name.md.
CVAR_SETS[#CVAR_SETS + 1] = ns.CVarSet("Names: target, in dungeons",
	"your target's plate keeps its name in dungeons and raids",
	{ key = "TargetInInstances", values = { UnitNameFocused = "1" }, secure = true, playerWins = true })

-- The Nameplates and Names icons' tabs (Options.lua's folder tabs, each a
-- switch: tabOn:Nameplates:<key>, a right-click). Their rows are list rows,
-- read raw, so a tab off did nothing. Off now: none of its rows hides or adds
-- anything, its units left to the game, as with the page's own switch off
-- (the page's switch is read by the callers). Audit 2026-11-25.
do
	local TAB = "tabOn:Nameplates:"
	local plateTab = { YourTarget = TAB .. "Target", YourMouseover = TAB .. "Target", PartMarker = TAB .. "NamesExtras" }
	for _, row in ipairs({ "NearbyEnemies", "Enemies", "EnemyMinions", "EnemyNPCs", "EnemyMinor", "NeutralNPCs",
		"NeutralMinor" }) do
		plateTab[row] = TAB .. "Enemy"
	end
	for _, row in ipairs({ "MyPet", "Friends", "FriendlyMinions", "GroupMembers", "GroupMinions", "RecentAllies",
		"TRP3Players", "FriendsFighting" }) do
		plateTab[row] = TAB .. "Friendly"
	end
	-- (Friendly NPCs and Service NPCs: a tab of their own since 2026-12-15.)
	for _, row in ipairs({ "FriendlyNPCs", "ServiceNPCs" }) do
		plateTab[row] = TAB .. "FriendlyNPCs"
	end
	-- (Parts: the Default parts tab's, and a kind's own on its kind's tab.)
	for _, part in ipairs(ns.PLATE_PARTS) do
		plateTab["Part" .. part] = TAB .. "Parts"
		for _, kind in ipairs(ns.PLATE_OWN_PART_KINDS) do plateTab["Part" .. kind .. part] = plateTab[kind] end
	end
	local nameTab = { Guild = TAB .. "NamesExtras", YourTarget = TAB .. "NamesTarget",
		YourMouseover = TAB .. "NamesTarget", Target = TAB .. "NamesTarget", HostileNPCs = TAB .. "Names",
		NeutralNPCs = TAB .. "Names", Critters = TAB .. "Names", FriendlyNPCs = TAB .. "NamesService",
		ServiceNPCs = TAB .. "NamesService", InteractiveNPCs = TAB .. "NamesService" }
	for _, key in ipairs({ "Self", "Friends", "FriendlyMinions", "GroupMembers", "GroupMinions", "RecentAllies",
		"TRP3Players", "FriendsFighting" }) do
		nameTab[key] = TAB .. "NamesPlayers"
	end
	-- (Enemy players' names on the Enemy tab with the NPCs', 2026-12-15.)
	nameTab.Enemies = TAB .. "Names"
	nameTab.EnemyMinions = TAB .. "Names"
	-- Whether a Nameplates row's tab (row: a plates row's key) is off.
	-- (Names on their own, the Nameplates page off (ns.plates.alone): every
	-- plates row's is, so each plate's bar is the game's. Not Raid marker's:
	-- that row is on a Names tab.)
	function ns.PlateTabOff(row)
		if ns.plates.alone and row ~= "PartMarker" then return true end
		local tab = plateTab[row]
		return tab ~= nil and ns.db[tab] == false
	end
	-- And a Names row's (key: a names row's or names setting set's).
	function ns.NameTabOff(key)
		local tab = nameTab[key]
		return tab ~= nil and ns.db[tab] == false
	end
	-- Blizzard's names in CineMode (Nameplates & Names, + More): the setting that hides each of the names setting sets
	-- (true: hidden). Interactive NPCs' are off in CineMode anyway (ns.UpdateCVars).
	ns.HEAD_NAME_HIDES = { Friends = "hidePlayerHeadNames", FriendlyMinions = "hideHeadNamesFriendlyMinions",
		Enemies = "hideHeadNamesEnemies", EnemyMinions = "hideHeadNamesEnemyMinions", HostileNPCs = "hideHeadNamesNPCs",
		FriendlyNPCs = "hideHeadNamesNPCs", AllNPCs = "hideHeadNamesNPCs" }
	-- Whether a set's are hidden by it. Not with its row's tab off: the game's own names (All NPCs': with all three's).
	function ns.HeadNamesHidden(key)
		local setting = ns.HEAD_NAME_HIDES[key]
		if not (setting and ns.db[setting]) then return false end
		if key == "AllNPCs" then
			return not (ns.NameTabOff("HostileNPCs") and ns.NameTabOff("NeutralNPCs") and ns.NameTabOff("FriendlyNPCs"))
		end
		return not ns.NameTabOff(key)
	end
	-- The Friendly plates in dungeons and raids tab's.
	function ns.InstancePlatesTabOff()
		return ns.db[TAB .. "Instances"] == false
	end
end

-- Whether CineMode keeps every nameplate switched on (see FORCED_PLATE_CVARS),
-- leaving what shows to the plates' fades: everywhere but dungeons and raids,
-- where the game locks friendly plates away from addons.
-- (With the Nameplates page off too, for the Names page's sake: ns.NamesAlone.)
function ns.PlatesForcedHere(cinematic)
	return cinematic and (ns.db.handlePlates or ns.NamesAlone()) and ns.PlateSuffix() ~= "Instances" or false
end
-- In dungeons and raids: the enemy ones alone (ns.plates.ENEMY_CVARS). The
-- game locks only friendly plates there; enemy ones fade as anywhere.
function ns.EnemyPlatesForcedHere(cinematic)
	return cinematic and ns.db.handlePlates and ns.PlateSuffix() == "Instances" or false
end

-- Whether this client has any of a group's name settings.
function ns.HasNameSettings(group)
	if group.plateOnly then
		return true -- (plates only: every client)
	end
	for _, cvar in ipairs(group.cvars) do
		if GetCVar(cvar) ~= nil then
			return true
		end
	end
	return group.npcs and GetCVar(NPC_ALL) ~= nil or false
end

-- The player's own value for a game setting: what comes back after cinematic
-- mode if it's put away for now.
local function OwnValue(cvar)
	local saved = ns.db.savedCVars[cvar]
	if saved ~= nil then
		return saved
	end
	return GetCVar(cvar)
end

-- Sets a game setting for the rows: straight away, or, while cinematic mode
-- has it put away, in the value it comes back to. The player's own value
-- from before the first such write is kept for the account (db.cvarsBefore),
-- ours per character (chardb.cvarsOurs: each character's rows), and which
-- characters have ours of each (db.cvarsOursChars): logging out puts theirs
-- back and logging in ours again (ns.GiveBackOwnCVars), and a reset puts
-- theirs back for good (ns.PutBackOwnCVars). Till 2026-11-17 they stayed
-- written for good, and removing the addon left plates and names as the rows
-- had set them (a player's report). The player's own was per character too
-- till 2026-12-01, but the game keeps these per account (every one the rows
-- write is in the account's config-cache.wtf on Forever, retail and Classic
-- Era; only nameplateShowSelf is a character's, and no row writes it): a
-- Druid's logout gave its own 0 back to the whole account, and enemy plates
-- went off on every other character.
function ns.OwnCVarsBefore()
	ns.db.cvarsBefore = ns.db.cvarsBefore or {}
	return ns.db.cvarsBefore
end
-- (WoW Forever's GetRealmName came back empty: every character named Sapo was
-- one "Sapo-" till 2026-12-03. With no realm name, the character's GUID.)
function ns.OwnCVarsChar()
	local realm = _G.GetRealmName and _G.GetRealmName()
	if realm == nil or realm == "" then realm = _G.GetNormalizedRealmName and _G.GetNormalizedRealmName() end
	if realm == nil or realm == "" then realm = _G.UnitGUID and _G.UnitGUID("player") end
	return ("%s-%s"):format(tostring(UnitName("player") or "?"), tostring(realm or "?"))
end
-- This character's value of ours for a setting, set (value) or dropped (nil).
-- The player's own is forgotten once no character has one of ours, or at
-- once with forget (the player changed it: theirs now, for every character).
function ns.NoteOwnCVar(cvar, value, forget)
	local keep = ns.chardb or ns.db
	if value ~= nil then
		keep.cvarsOurs = keep.cvarsOurs or {}
		keep.cvarsOurs[cvar] = value
	elseif keep.cvarsOurs then
		keep.cvarsOurs[cvar] = nil
	end
	ns.db.cvarsOursChars = ns.db.cvarsOursChars or {}
	local chars = ns.db.cvarsOursChars[cvar] or {}
	chars[ns.OwnCVarsChar()] = value ~= nil or nil
	ns.db.cvarsOursChars[cvar] = next(chars) and chars or nil
	ns.follow.Changed() -- (whose value it is changed, the value maybe not)
	if (forget or not next(chars)) and ns.db.cvarsBefore then
		ns.db.cvarsBefore[cvar] = nil
	end
end

local function SetOwnValue(cvar, value)
	-- (None between a reset and its reload: yours is back, ns.PutBackOwnCVars.)
	if ns.resetUnderWay or GetCVar(cvar) == nil then
		return
	end
	if ns.db then
		local before = ns.OwnCVarsBefore()
		if before[cvar] == nil then
			local yours = ns.db.savedCVars and ns.db.savedCVars[cvar]
			if yours == nil then yours = GetCVar(cvar) end
			before[cvar] = yours
		end
		ns.NoteOwnCVar(cvar, value)
	end
	if ns.IsCVarHeld(cvar) then
		ns.db.savedCVars[cvar] = value
		return
	end
	-- (A value left over from a fight or a crash isn't holding it off.)
	ns.db.savedCVars[cvar] = nil
	if GetCVar(cvar) ~= value then
		SetCVar(cvar, value)
	end
end

-- Reset (Profiles.lua's ns.ResetAddon): the plate and name settings the
-- rows wrote back to the player's own, from before the first write, and
-- forgotten. Not in a fight (the reset waits for it to end).
function ns.PutBackOwnCVars()
	for _, keep in ipairs({ ns.chardb or false, ns.db or false }) do
		local before = keep and keep.cvarsBefore
		if before then
			for cvar, value in pairs(before) do
				if ns.db.savedCVars then ns.db.savedCVars[cvar] = nil end -- (a held one's "yours" is this now)
				if GetCVar(cvar) ~= nil and GetCVar(cvar) ~= value then
					ns.Log("cvar", ("%s back to %s (reset)"):format(cvar, tostring(value)))
					SetCVar(cvar, value)
				end
			end
		end
		if keep then keep.cvarsBefore, keep.cvarsOurs = nil, nil end
	end
	if ns.db then ns.db.cvarsOursChars = nil end
end

-- Logging out (Core.lua, after the held settings are let go): each setting
-- the rows wrote back to the player's own, so they're never left as ours by
-- Cinematic not loading again (removed, turned off); logging in writes ours
-- again (below). One changed since we wrote it (the game's options) is the
-- player's now: left as it is and forgotten. In a fight, those the game
-- won't take then are left as they are, the next logout tries again.
function ns.GiveBackOwnCVars()
	local keep = ns.chardb or ns.db
	local before, ours = ns.db and ns.db.cvarsBefore, keep and keep.cvarsOurs
	if not (before and ours) then return end
	for cvar, value in pairs(ours) do
		-- (Held by a set of ours now, "All plates on" in CineMode say: ours is
		-- in its saved value (SetOwnValue), and yours goes there, put back as
		-- it lets go or at the next login. Written past the hold, the hold's
		-- change check took it for your own change: it forgot the value it
		-- kept for you, and the next hold saved the given-back one as yours,
		-- carried from session to session. 2026-12-01, a Druid's logout:
		-- "nameplateShowEnemies changed to 0 outside the addon", then every
		-- CineMode off after it switched enemy plates off.)
		local held = ns.CVarHolder(cvar) and ns.db.savedCVars and ns.db.savedCVars[cvar] ~= nil
		local now = held and ns.db.savedCVars[cvar] or GetCVar(cvar)
		if GetCVar(cvar) == nil or before[cvar] == nil then
			ns.NoteOwnCVar(cvar, nil)
		elseif now ~= value then
			ns.Log("cvar", ("%s is %s, not ours (%s): yours now, left"):format(cvar, tostring(now), tostring(value)))
			ns.NoteOwnCVar(cvar, nil, true)
		elseif now ~= before[cvar] then
			local stopped = not held and ns.CVarFightStops(cvar)
			if held then
				ns.db.savedCVars[cvar] = before[cvar]
			elseif not stopped then
				SetCVar(cvar, before[cvar])
			end
			-- (Logged since 2026-12-03: a value that went with no line in the log
			-- between two runs was one of these.)
			ns.Log("cvar", ("%s %s at logout: %s, ours %s%s"):format(cvar,
				stopped and "not given back (a fight)" or "given back", tostring(before[cvar]),
				tostring(value), held and " (in the hold's saved value)" or ""))
		end
	end
end

-- Logging in: ours written again (after the logout put the player's back),
-- if the Nameplates page still wants them; else nothing to write, and
-- forgotten (theirs stays). After a fight if in one.
do
	local login = CreateFrame("Frame")
	login:RegisterEvent("PLAYER_LOGIN")
	login:SetScript("OnEvent", function(self, event)
		self:UnregisterEvent(event)
		if InCombatLockdown() then
			self:RegisterEvent("PLAYER_REGEN_ENABLED")
			return
		end
		local keep = ns.chardb or ns.db
		if not (keep and ns.db) then return end
		-- (The player's own from when it was kept per character: the account's
		-- now, the first character's to log in after 2026-12-01 kept where the
		-- account has none; and this character's settings of ours counted.)
		if keep ~= ns.db and keep.cvarsBefore then
			local before = ns.OwnCVarsBefore()
			for cvar, value in pairs(keep.cvarsBefore) do
				if before[cvar] == nil and keep.cvarsOurs and keep.cvarsOurs[cvar] ~= nil then
					before[cvar] = value
				end
			end
			keep.cvarsBefore = nil
		end
		local ours = keep.cvarsOurs
		if not ours then return end
		for cvar, value in pairs(ours) do ns.NoteOwnCVar(cvar, value) end
		local wanted = ns.db.enabled and (ns.db.handlePlates or ns.db.handleNames ~= false)
			and (not ns.ProfileChosen or ns.ProfileChosen())
		if not wanted then
			for cvar in pairs(ours) do ns.NoteOwnCVar(cvar, nil) end
			keep.cvarsOurs = nil
			return
		end
		local before = ns.OwnCVarsBefore()
		for cvar, value in pairs(ours) do
			-- (Changed while we weren't loaded: the player's, left and forgotten.)
			if before[cvar] ~= nil and GetCVar(cvar) ~= before[cvar] and GetCVar(cvar) ~= value then
				ns.NoteOwnCVar(cvar, nil, true)
			elseif ns.plates.NoRowWrites(cvar) then
				-- (A plate setting no ticked row writes now: unticked on another
				-- character since, rows being the account's. Ours dropped, yours
				-- kept. Till 2026-12-03 written again at every login: a Shaman's
				-- old Friends row put friendly player plates on for the whole
				-- account each time it logged in.)
				local yours = before[cvar]
				ns.NoteOwnCVar(cvar, nil)
				local back = yours ~= nil and GetCVar(cvar) == value and value ~= yours and not ns.IsCVarHeld(cvar)
				if back then SetCVar(cvar, yours) end
				ns.Log("cvar", ("%s: ours (%s) dropped at login, no ticked row writes it%s"):format(cvar,
					tostring(value), back and (": back to yours " .. tostring(yours)) or ""))
			else
				SetOwnValue(cvar, value)
			end
		end
	end)
end

-- Whether any box in a names row is ticked (or it has a rule: it may show).
local NAME_ROW_PREFIXES = { "nameAlways", "nameGroup", "nameCombat", "nameCombatPvP", "nameKeep",
	"nameInCities", "nameInInstances", "nameInPvP", "nameInBGs", "nameTargetEnemy", "nameTargetFriendly" }
-- (A kind's group row counts as its own: the game's friendly names stay on
-- for Group members in dungeons and raids.)
local function NameRowTicked(group)
	local keys, groupRow = group.keys, group.groupRow
	for i = 1, #keys + (groupRow and 1 or 0) do
		local key = keys[i] or groupRow
		if ns.RuleTest(ns.NameRuleKey(key)) then
			return true
		end
		for _, prefix in ipairs(NAME_ROW_PREFIXES) do
			if ns.db[prefix .. key] then
				return true
			end
		end
	end
	return false
end

-- Names on their own (2026-12-12): the Nameplates page off, the Names page on
-- with a row that shows names on plates. CineMode keeps the plates on for
-- them, away from dungeons and raids, and each plate's bar shows only where
-- the game's own options show it (every plates row as with its tab off:
-- ns.PlateTabOff). Before, the Names page read on and drew nothing. Fix card
-- Tools/audits/2026-12-12-names-without-nameplates.md.
-- (Asked each tick: a kept answer, worked out again as the settings change.)
do
	local Ask = ns.SettingsGate(function()
		if not ns.db or ns.db.handlePlates or ns.db.namesAlone == false or not ns.PageOn("handleNames") then return false end
		local anyNames, onPlates = false, false
		if ns.RuleTest(ns.NameRuleKey("AllNames")) then anyNames = true end
		for _, prefix in ipairs(NAME_ROW_PREFIXES) do anyNames = anyNames or ns.db[prefix .. "AllNames"] end
		for _, group in ipairs(ns.NAME_GROUPS) do
			for i = 1, group.plate and #group.keys or 0 do
				local key = group.keys[i]
				if not ns.NameTabOff(key) then
					if ns.RuleTest(ns.NameRuleKey(key)) then onPlates = true end
					for _, prefix in ipairs(NAME_ROW_PREFIXES) do onPlates = onPlates or ns.db[prefix .. key] end
				end
			end
		end
		return anyNames and onPlates
	end)
	function ns.NamesAlone()
		return not ns.db.handlePlates and Ask()
	end
end

-- A names row and the game's own option for it go together: anything ticked
-- in the row switches the game's names on (only names the game shows can stay
-- up), nothing ticked switches them off. The NPC rows share the game's All
-- NPCs: a row ticked from nothing leaves the game's own choice if it shows
-- them already, and with the others ticked too comes to All NPCs (as the one
-- row it was did); one unticked takes All NPCs away, the others' own settings
-- on in its place.
local function AllNPCRowsTicked()
	for _, other in ipairs(ns.NAME_GROUPS) do
		if other.npcs and not NameRowTicked(other) then
			return false
		end
	end
	return true
end

local function OwnOn(cvars)
	for _, cvar in ipairs(cvars) do
		local value = OwnValue(cvar)
		if value ~= nil and value ~= "0" then
			return true
		end
	end
	return false
end

-- (A game setting two rows share, Friendly NPCs' and Service NPCs' names of
-- NPCs with something for you, stays on while either row is ticked.)
function ns.SyncNameRow(group)
	-- (A group row has no game setting of its own: its kind's goes by it too.)
	if group.ofKind then
		for _, other in ipairs(ns.NAME_GROUPS) do
			if other.key == group.ofKind then
				ns.SyncNameRow(other)
			end
		end
		return
	end
	-- (Its tab respecting the game's options: they're yours alone.)
	if ns.follow.Names(group.key) or group.cvars[1] and ns.follow.KeepsName(group.cvars[1]) then return end
	ns.SyncNameRowAlone(group)
	for _, cvar in ipairs(group.cvars) do
		for _, other in ipairs(ns.NAME_GROUPS) do
			if other ~= group and NameRowTicked(other) then
				for _, theirs in ipairs(other.cvars) do
					if theirs == cvar then
						SetOwnValue(cvar, "1")
					end
				end
			end
		end
	end
end

function ns.SyncNameRowAlone(group)
	local on = NameRowTicked(group)
	if not group.npcs then
		for _, cvar in ipairs(group.cvars) do
			SetOwnValue(cvar, on and "1" or "0")
		end
		return
	end
	local all = OwnValue(NPC_ALL) == "1"
	if on then
		if not (all or OwnOn(group.cvars)) then
			for _, cvar in ipairs(group.cvars) do
				SetOwnValue(cvar, "1")
			end
			if AllNPCRowsTicked() and not ns.follow.KeepsName(NPC_ALL) then
				SetOwnValue(NPC_ALL, "1")
			end
		end
		return
	end
	for _, cvar in ipairs(group.cvars) do
		SetOwnValue(cvar, "0")
	end
	-- (All NPCs is the other NPC tab's too: yours while that one respects the game's options.)
	if ns.follow.KeepsName(NPC_ALL) then return end
	SetOwnValue(NPC_ALL, "0")
	if all then
		for _, other in ipairs(ns.NAME_GROUPS) do
			if other.npcs and other ~= group and NameRowTicked(other) then
				for _, cvar in ipairs(other.cvars) do
					SetOwnValue(cvar, "1")
				end
			end
		end
	end
end

-- A Names tab's Respect Blizzard box unticked: its ticked rows' settings on,
-- as the Nameplates page's do (ns.EnsurePlateRows). Only ever on: an unticked
-- row's are left as they are. In a fight, as it ends (pendingPlateRows.names).
function ns.EnsureNameRows(box)
	if ns.db.handleNames == false or ns.db[box] == true then return end
	if InCombatLockdown() then
		ns.plates.NamesPending(box)
		return
	end
	for _, group in ipairs(ns.NAME_GROUPS) do
		if ns.follow.nameBoxOf[group.key] == box and not group.ofKind and not ns.NameTabOff(group.key)
			and NameRowTicked(group) then
			ns.SyncNameRow(group)
		end
	end
end

-- Switched off once plates have faded out (so invisible plates can't be
-- clicked). Can't be changed during combat lockdown.
local PLATE_CVARS = ns.CVarSet("Plates off", "every plate faded out: switched off so they can't be clicked", {
	secure = true,
	playerWins = true,
	values = {
		nameplateShowEnemies = "0", nameplateShowFriends = "0", nameplateShowFriendlyPlayers = "0",
		nameplateShowFriendlyNPCs = "0",
	},
})

-- The selection circle the game draws on the ground under your target (a box
-- on WoW Forever): off in CineMode unless its Standard Frames row
-- (targetcircle) says to show it now.
local TARGET_CIRCLE_CVARS = ns.CVarSet("Target circle off", "CineMode, unless its HUD row shows it", {
	playerWins = true,
	values = { ObjectSelectionCircle = "0" },
})
-- The game's Self Highlight (circle/outline on your own character): off in
-- CineMode unless its HUD Highlight tab row (selfhighlight) shows it. Off =
-- none of its "where" settings on; a client without one skips it (GetCVar nil).
-- (On ns: this file's main chunk is at Lua's 200 locals.)
ns.selfHighlightCVars = ns.CVarSet("Self highlight off", "CineMode, unless its HUD row shows it", {
	playerWins = true,
	values = { findYourselfAnywhere = "0", findYourselfInRaid = "0", findYourselfInBG = "0" },
})
-- Your Self Highlight choice in the game's options, as its dropdown names it
-- (nil: the client has none), for the HUD Highlight row. Clients with an Icon
-- choice keep one on/off setting per part (findYourselfModeCircle, Outline,
-- Icon); Off turns them all off and findYourselfAnywhere too (Forever, tested
-- 2026-11-17). Older ones: findYourselfMode 0 circle, 1 outline, 2 both.
-- Read from the value saved while CineMode holds a setting.
function ns.SelfHighlightChoice()
	local saved = ns.db and ns.db.savedCVars or {}
	local function Yours(cvar)
		local value = saved[cvar]
		if value == nil then value = GetCVar(cvar) end
		return value
	end
	if Yours("findYourselfAnywhere") == nil then return nil end
	local on = Yours("findYourselfAnywhere") ~= "0"
	local parts = {}
	if Yours("findYourselfModeCircle") ~= nil then
		if Yours("findYourselfModeCircle") == "1" then parts[#parts + 1] = L["Circle"] end
		if Yours("findYourselfModeOutline") == "1" then parts[#parts + 1] = L["Outline"] end
		if Yours("findYourselfModeIcon") == "1" then parts[#parts + 1] = L["Icon"] end
	elseif on then
		local mode = Yours("findYourselfMode")
		parts = mode == "1" and { L["Outline"] } or mode == "2" and { L["Circle"], L["Outline"] } or { L["Circle"] }
	end
	if not on or #parts == 0 then return L["Off"], true end
	return table.concat(parts, " + ")
end

-- Your Target circle choice in the game's options (On or Off, nil: the client
-- has none), for the HUD Highlight row, read from the value saved while CineMode
-- holds the setting, as SelfHighlightChoice does. Off shows in red.
function ns.TargetCircleChoice()
	local saved = ns.db and ns.db.savedCVars or {}
	local value = saved.ObjectSelectionCircle
	if value == nil then value = GetCVar("ObjectSelectionCircle") end
	if value == nil then return nil end
	if value == "0" then return L["Off"], true end
	return L["On"]
end

-- Whether you were PvP flagged as the fight now under way started: names
-- can't change mid-fight, so In PvP combat names go by that.
local pvpNamesFight = false

-- Names ticked In combat (or In PvP combat, in such fights) stay up through
-- the fight and for the Calm Timer (calmTime) after it, like the plates.
-- (Always on the Nameplates page keeps a row up everywhere, and Grouped in a
-- party or raid, whatever its other boxes say.)
-- The All names row (AllNames, 2026-11-24): every other row's names only
-- where it says (its ticks or rule: "not interacting" for none while you talk
-- to an NPC). Asked once a frame. (On ns: this file's main chunk is at 200 locals.)
ns.allNamesGate = { at = -1, up = true, combat = false }
local function NameKeptHere(key, inCombat)
	-- (Its tab off: kept nowhere, nor are its names held off: ns.UpdateCVars. Audit 2026-11-25)
	if ns.NameTabOff(key) then
		return false
	end
	if key ~= "AllNames" then
		local gate, now = ns.allNamesGate, GetTime()
		if gate.at ~= now or gate.combat ~= (inCombat and true or false) then
			gate.at, gate.combat = now, inCombat and true or false
			gate.up = NameKeptHere("AllNames", inCombat) and true or false
		end
		if not gate.up then
			return false
		end
	end
	if key == "AllNPCs" then
		-- (A row whose tab is off has no say over the game's All NPCs: all
		-- three off, it's the game's. Audit 2026-11-25)
		local TabOff = ns.NameTabOff
		return (TabOff("HostileNPCs") or NameKeptHere("HostileNPCs", inCombat))
			and (TabOff("NeutralNPCs") or NameKeptHere("NeutralNPCs", inCombat))
			and (TabOff("FriendlyNPCs") or NameKeptHere("FriendlyNPCs", inCombat))
	end
	if key == "Target" then
		return NameKeptHere("YourTarget", inCombat) -- (the Target section's Names row)
	end
	-- (Following your game settings, its option off: Plates/FollowGame.lua.)
	if ns.follow.HoldsName(key) then
		return false
	end
	if key == "InteractiveNPCs" then
		return NameKeptHere("FriendlyNPCs", inCombat) or NameKeptHere("ServiceNPCs", inCombat)
	end
	-- In dungeons and raids, where the group's rows have no plates to show
	-- names on, they keep the game's friendly names up instead: the friendly
	-- players (and minions) in there are your group's.
	if (key == "Friends" or key == "FriendlyMinions") and ns.PlateSuffix() == "Instances" and ns.InGroup()
		and NameKeptHere(key == "Friends" and "GroupMembers" or "GroupMinions", inCombat) then
		return true
	end
	-- (The names test keeps friendly names up, as a player with them ticked
	-- has it, whatever the profile's rows say: NamesTest.lua.)
	if ns.namesTestKeepFriends and (key == "Friends" or key == "FriendlyMinions" or key == "FriendlyNPCs") then
		return true
	end
	-- (Its rule, edited on its row: name:<row>.)
	local facts = ns.RuleFactsNow()
	local ruleKey = ns.NameRuleKey(key)
	local rule = ns.RuleShows(ruleKey, facts)
	if rule ~= nil then
		return rule
	end
	if ns.db["nameAlways" .. key] or (ns.db["nameGroup" .. key] and ns.InGroup()) then
		return true
	end
	local fightKept = ns.db["nameCombat" .. key] or (pvpNamesFight and ns.db["nameCombatPvP" .. key])
	if inCombat or (ns.FightLingering() and fightKept) then
		return fightKept
	end
	-- (Its Target dropdown, out of fights: an enemy targeted, or anything else.)
	if not facts.combat and (ns.db["nameTargetEnemy" .. key] and facts.enemy or ns.db["nameTargetFriendly" .. key] and facts.friendly) then
		return true
	end
	local place = ns.PlateSuffix()
	return ns.db[place and ("nameIn" .. place .. key) or ("nameKeep" .. key)]
end
-- One answer per row (and fight or not) a frame, as KeptHere's, worked out
-- again if the rule facts change within the frame (ns.factsStamp). Asked
-- ~13 times a plates pass and again by ns.UpdateCVars each tick, each the
-- whole row (its rule, the All names gate). Turning in a crowd, 2026-12-03:
-- Tools/offline/simturnchurn.lua. (Its answer: false where it was nil.)
do
	local Work = NameKeptHere
	local at, stamp, inFight, outFight = -1, nil, {}, {}
	NameKeptHere = function(key, inCombat)
		local now = GetTime()
		if now ~= at or ns.factsStamp ~= stamp then
			at, stamp = now, ns.factsStamp
			wipe(inFight)
			wipe(outFight)
		end
		local answers = inCombat and inFight or outFight
		local answer = answers[key]
		if answer == nil then
			answer = Work(key, inCombat) or false
			answers[key] = answer
		end
		return answer
	end
end

local lastCinematic = false

-- A names row's key for its rule and roles (name:<row>), made once each, not each tick.
do
	local keys = {}
	function ns.NameRuleKey(key)
		local ruleKey = keys[key]
		if not ruleKey then
			ruleKey = "name:" .. key
			keys[key] = ruleKey
		end
		return ruleKey
	end
end

-- A names or plates row's ticks as a rule (name:<row>, plate:<row>), for
-- the old Roles column's going over (Frames.lua's ns.RowTicksRule).
do
	local function TicksRule(prefix, world, row)
		local db = ns.db
		if db[prefix .. "Always" .. row] then return "always" end
		local words = {}
		for _, tick in ipairs({ { "Combat", "(combat or calm)" }, { "CombatPvP", "((combat or calm) and flagged)" },
			{ "Group", "group" }, { world, "(not combat and world)" }, { "InCities", "(not combat and city and not taxi)" },
			{ "InPvP", "(not combat and flagged and not bg)" }, { "InBGs", "(not combat and bg)" },
			{ "InInstances", "(not combat and instance)" }, { "TargetEnemy", "(not combat and enemy)" },
			{ "TargetFriendly", "(not combat and friendly)" } }) do
			if db[prefix .. tick[1] .. row] then words[#words + 1] = tick[2] end
		end
		return #words > 0 and table.concat(words, " or ") or "never"
	end
	ns.TICKS_RULE["^name:"] = function(key) return TicksRule("name", "Keep", key:sub(6)) end
	ns.TICKS_RULE["^plate:"] = function(key) return TicksRule("plate", "Cinematic", key:sub(7)) end
end

-- fightStarting: called as a fight starts, just before combat lockdown.
-- (Asked every tick, it sets them only as what they go by changes: CineMode,
-- a fight and its linger, Chat Cam's Ultra immersive, your target, the place,
-- the rule facts (ns.factsGen: a row's rule; not ns.factsStamp, which
-- carries each caller's tooltip words) and the settings (ns.settingsStamp);
-- and every half second (cvarsSeen.every) for the rest, every 2 s (SLOW) with the
-- "in case" checks slowed (ns.SlowChecks: settings closed, no Calm Timer, no
-- preview). It re-decided every name row twice a second for the same answer,
-- 0.25-0.5 ms each, in the slowest frames walking in a city, /perf 2026-12-06.
-- (ns.perfOld.cvarsSlow: every half second, the stamps not asked, as before.)
-- A fight starting, fightStarting, always.)
-- (On ns: this file's main chunk is at Lua's 200 locals.)
ns.cvarsSeen = { at = -math.huge, every = 0.5, SLOW = 2 }
function ns.UpdateCVars(cinematic, fightStarting)
	lastCinematic = cinematic
	local inCombat = fightStarting or InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	-- (Chat Cam's Ultra immersive: names and the target circle go too.)
	local immersive = ns.ChatCamImmersive and ns.ChatCamImmersive() or false
	local now = GetTime()
	local lingering = (ns.FightLingering and ns.FightLingering()) and true or false
	local target = ns.Flag(UnitExists("target"))
	local place = ns.GetPlaceType() or false
	local seen = ns.cvarsSeen
	local every, old = seen.every, ns.perfOld and ns.perfOld.cvarsSlow
	if not old then
		if seen.facts ~= ns.factsGen or seen.settings ~= ns.settingsStamp then every = 0 end
		if every > 0 and ns.SlowChecks() then every = seen.SLOW end
	end
	if not fightStarting and seen.cinematic == (cinematic and true or false) and seen.inCombat == (inCombat and true or false)
		and seen.immersive == immersive and seen.lingering == lingering and seen.target == target and seen.place == place
		and seen.enabled == ns.db.enabled and now - seen.at < every then
		return
	end
	seen.facts, seen.settings = ns.factsGen, ns.settingsStamp
	seen.cinematic, seen.inCombat, seen.immersive, seen.lingering = cinematic and true or false, inCombat and true or false,
		immersive, lingering
	seen.target, seen.place, seen.enabled, seen.at = target, place, ns.db.enabled, now
	local namesFrom = fightStarting and ns.profiling and debugprofilestop()
	-- (While profiling a pull: the rows' choices timed apart from their
	-- writes, as "fight start: names" held 1.5 ms of our own with the game's
	-- SetCVar already out of it, recording qe8a8 2026-12-04.)
	local hostileOff, allOff = false, false
	for _, set in ipairs(CVAR_SETS) do
		-- (The Names icon's switch off (handleNames, its own since 2026-11-17,
		-- was the Nameplates page's): names are left to the game.)
		-- (Allow outside CineMode's Nameplates: the names too, CineMode on or off.)
		-- (Nor while its kind's plates are up: see ns.plates.NamesOnPlates. Only
		-- while CineMode handles the plates: with them off, the names do it.)
		-- Interactive NPCs' names (vendors, innkeepers...) off wherever CineMode
		-- keeps the plates on, whatever the rows say: the plates show them, and
		-- the game's own drew them past plate range too, where nothing fades
		-- them (an innkeeper 60 yards off, 2026-11-18). Only in dungeons and
		-- raids, plates locked, do the rows keep them up. (Past the 40 plates up
		-- at once in a city crowd, a vendor close by has no name: the user's call.)
		-- (A kind's likewise with its Blizzard's names in CineMode switch off: only the names on plates, which Name
		-- Style can color and size. Not with the row's tab off.)
		local forcedOff = (set.key == "InteractiveNPCs" or ns.HeadNamesHidden(set.key)) and ns.PageOn("handleNames") and ns.PlatesForcedHere(cinematic)
		-- (Nor with its row's tab off: the game's own names. Audit 2026-11-25)
		local want
		if set.key == "EnemiesForAll" then
			-- (After the Hostile and All NPCs sets above, which say what's held.)
			want = allOff and not hostileOff and not immersive and ns.follow.Own(NPC_ALL) == "1"
		elseif set.key == "TargetInInstances" then
			-- (The Target set above holds the same setting off where the row doesn't keep the name: never both.)
			want = not immersive and ns.PlatesCinematic(cinematic) and ns.PlateSuffix() == "Instances"
				and ns.PageOn("handleNames") and NameKeptHere("YourTarget", inCombat)
		else
			want = forcedOff or (ns.PlatesCinematic(cinematic) and ns.PageOn("handleNames")
				and not ns.NameTabOff(set.key) and not NameKeptHere(set.key, inCombat)
				-- (Not enemy players': one who isn't PvP flagged never gets a plate, and kept the game's
				-- name with the row on Never (B224, the user's OK 2026-12-27: far ones go too). Only
				-- where "All plates on" keeps the names on the plates themselves.)
				and not (ns.db.handlePlates and not (set.key == "Enemies" and ns.PlatesForcedHere(cinematic))
					and ns.plates.NamesOnPlates(set.key, inCombat))) or immersive
			if set.key == "HostileNPCs" then
				hostileOff = want and true or false
			elseif set.key == "AllNPCs" then
				allOff = want and true or false
			end
		end
		local applyAt = namesFrom and debugprofilestop()
		ns.ApplyCVarSet(set, want or false)
		if applyAt then ns.ProfileAdd("fight start: names written", debugprofilestop() - applyAt, 0, applyAt) end
	end
	-- (The names decided and set, apart from the rest, while profiling: a
	-- pull's 1.5 ms of our own here was unnamed, /perf 2026-12-04.)
	local othersFrom = namesFrom and debugprofilestop()
	if namesFrom then
		ns.ProfileAdd("fight start: names", othersFrom - namesFrom, 0, namesFrom)
	end
	-- (Kept through the Calm Timer after a fight, like the plates.)
	local fighting = inCombat or (ns.FightLingering and ns.FightLingering())
	ns.ApplyCVarSet(TARGET_CIRCLE_CVARS, (cinematic and ns.PageOn("showInHighlight")
		and not ns.RowOnNow("targetcircle", nil, true)) or immersive)
	-- (Not while Range Vision's Self highlight look holds it: that tick was
	-- picked to show it, Visions/RangeLooks.lua.)
	ns.ApplyCVarSet(ns.selfHighlightCVars, (cinematic and ns.PageOn("showInHighlight")
		and not ns.RowOnNow("selfhighlight", nil, true)
		and not (ns.RangeSelfHighlightHeld and ns.RangeSelfHighlightHeld())) or false)
	-- The game's error text: its Show in row, and the errors never shown (UI/ErrorText.lua).
	ns.ErrorText.Update(cinematic, fighting)
	if othersFrom then
		ns.ProfileAdd("fight start: other settings", debugprofilestop() - othersFrom, 0, othersFrom)
	end
end

-- Name and plate settings changed in a fight wait for it to end: a chat line
-- says so on each change (not again for clicks a few seconds apart), and chat
-- shows for it while the UI is faded.
local plateWarnedAt = 0
local PLATE_WARN_GAP = 5 -- seconds

-- The last chance to switch names to the "In combat" choices before lockdown.
-- (Allow outside CineMode's Nameplates ticked or not: the names as it says now.)
function ns.RefreshNameCVars()
	ns.UpdateCVars(lastCinematic, true)
end

function ns.UpdateCVarsForFight()
	pvpNamesFight = ns.InPvPFight()
	ns.UpdateCVars(lastCinematic, true)
end

-- From the Nameplates page, as a setting the game holds in fights changes.
function ns.WarnPlatesInCombat()
	if not InCombatLockdown() then
		return
	end
	local now = GetTime()
	if now - plateWarnedAt >= PLATE_WARN_GAP then
		ns.Print(L["Some nameplate and name changes only take effect once the fight ends."])
	end
	plateWarnedAt = now
	if ns.PeekChat then ns.PeekChat(DEFAULT_CHAT_FRAME, 8) end
end

-- Nameplates fade by setting the alpha of each plate's unit frame, then get
-- switched off once invisible. On the way back they're switched on straight
-- away and faded in.
ns.plates = { level = 1, off = false }

-- The game resets a plate's alpha itself (for one, when its unit enters
-- combat), so while a plate is faded or hidden, its alpha is put back to
-- ours: at once after the game's own calls (hooked, below), and by a net
-- every EVERY seconds. At full alpha the game is left to do as it likes.
-- (Not by hooking the plate's SetAlpha: that broke the game's own calls to
-- it, "attempt to call a nil value" in SetAlpha, 9ce4d947 2026-10-09.)
-- (A list in the order they faded, so the keeper's turn goes the same way
-- each time: walked by next(), which plates it reached in a frame hung on
-- the frames' addresses, and the replay bench's same play twice differed.)
local fadedPlates = {} -- [plate unit frame] = its place in fadedList while it has a cinematicAlpha
local fadedList = {}
local function AddFaded(frame)
	if fadedPlates[frame] then return end
	fadedList[#fadedList + 1] = frame
	fadedPlates[frame] = #fadedList
end
-- (The last one takes its place: only plates after it in the list move.)
local function RemoveFadedAt(i)
	local n = #fadedList
	fadedPlates[fadedList[i]] = nil
	if i < n then
		local last = fadedList[n]
		fadedList[i], fadedPlates[last] = last, i
	end
	fadedList[n] = nil
end
local plateKeeper = CreateFrame("Frame")
plateKeeper:Hide()
-- One plate's alpha put back to ours if the game moved it; false once it's
-- no longer ours to hold (let go).
function plateKeeper.Check(frame, profiling, byHook)
	local wanted = frame.cinematicAlpha
	if not wanted then return false end
	-- A unit frame with no unit is no plate's: its plate went. On WoW Forever
	-- the game gives a plate's unit frame back to its pool before our
	-- NAME_PLATE_UNIT_REMOVED (Blizzard_NamePlateBase's ClearUnit, then
	-- ReleaseUnitFrame: plate.UnitFrame nil), so LetGoOfPlate never reached
	-- it and the keeper ran every frame with 0 plates up (/perf 2026-12-03:
	-- "plates checked" ~1 a frame standing still). Let go here, back at full
	-- for the next plate the pool hands it to. (ns.perfOld.plateKeeperGone: kept, as before.)
	if frame.unit == nil and not (ns.perfOld and ns.perfOld.plateKeeperGone) then
		plateKeeper.LetGoFrame(frame)
		if profiling then ns.ProfileCount("plate keeper: let go, its plate gone") end
		return false
	end
	-- (Given to another plate while still held: on WoW Forever the pool hands a
	-- unit frame to a new plate (NamePlateBase AcquireUnitFrame, then SetUnit's
	-- range fade, hooked) before this let go of it, and ours, the old plate's
	-- alpha, went onto the new plate (probe q81b5, 2026-12-04). Its old plate
	-- no longer has it: let go, as a gone plate. Read on the plate, not the
	-- frame's parent: an addon may move the frame. By the hook, the game's
	-- call just set the new plate's alpha: left as it is. ns.perfOld's
	-- plateKeeperReuse (or plateKeeperGone, from before either): kept.)
	local plate = frame.cinematicPlate
	if plate and plate.UnitFrame ~= frame
		and not (ns.perfOld and (ns.perfOld.plateKeeperReuse or ns.perfOld.plateKeeperGone)) then
		plateKeeper.LetGoFrame(frame, byHook)
		if profiling then ns.ProfileCount("plate keeper: let go, given to another plate") end
		return false
	end
	if profiling and not byHook then ns.ProfileCount("plate keeper: plates checked") end
	-- (A secret alpha can't be compared: set ours again.)
	local alpha = frame:GetAlpha()
	local secret = issecretvalue and issecretvalue(alpha)
	-- (Within STEP of ours: the alpha as the game keeps it, not moved. A
	-- frame's alpha reads back at the nearest 1/255 (run qb379: 0.94 reads
	-- 0.9412, 0.37 reads 0.3686, 0.5 reads 0.5020), so a plate set mid-fade
	-- never read equal and was "put back" again: every "put back late" in
	-- that run was this, 0.0016 off at most. ns.perfOld.plateKeeperPace:
	-- equal only, as before.)
	if not secret and alpha ~= wanted and not (ns.perfOld and ns.perfOld.plateKeeperPace)
		and alpha - wanted < plateKeeper.STEP and wanted - alpha < plateKeeper.STEP then
		if profiling then ns.ProfileCount("plate keeper: within a step of ours, left") end
		if ns.plateWatch and ns.plateWatch.Near then ns.plateWatch.Near(frame, alpha, wanted, byHook) end
		return true
	end
	if secret or alpha ~= wanted then
		-- (By the hook: at once; by the check in turn: up to a few frames late, a
		-- plate the game moved where no hook sees, run q0491 2026-12-02.)
		if profiling then
			ns.ProfileCount(secret and "plate keeper: set again (secret)"
				or byHook and "plate keeper: put back at once (the game's call, hooked)"
				or "plate keeper: put back late (found by the check in turn)")
		end
		if ns.plateWatch then
			ns.plateWatch.PutBack(frame, alpha, wanted, byHook)
		end
		frame:SetAlpha(wanted)
	end
	return true
end
-- (Below, once the bar highlight's and marker's helpers are made.)
function plateKeeper.LetGoFrame(frame, gameAlpha)
	frame.cinematicAlpha, frame.cinematicBodyAlpha = nil, nil
	if not gameAlpha then frame:SetAlpha(1) end
end
-- Where the game sets a plate's unit frame alpha in its own code (Blizzard's
-- CompactUnitFrame.lua: the range fade in UpdateCenterStatusIcon, and the
-- frame's setup): ours put back right after. On WoW Forever that range fade
-- is the only place its Lua sets a plate unit frame's alpha (its exported UI
-- code, 2026-12-03: Blizzard_NamePlates never does, and plates are set up by
-- NamePlateBaseMixin:ApplyFrameOptions, not the two setups, which stay
-- hooked for other clients). Every plate is checked by a net every EVERY
-- seconds, in a fight too (fights 2026-12-03 /perf: 0 put back late in
-- either); retail keeps every frame (OldPace, below). As before
-- (ns.perfOld.plateKeeperPace): every frame, out of a
-- fight ROLL plates a frame in turn, in one every plate (0.019 ms a frame
-- at rest in Westfall, run qa976).
plateKeeper.ROLL = 8
plateKeeper.EVERY = 0.25 -- seconds
-- (Under one 8-bit step of alpha (1/255): no change on screen.)
plateKeeper.STEP = 0.005
ns.platesKeeper = plateKeeper -- (Tools/offline/platekeeperroll.lua)
local function PlateSetByGame(frame)
	if frame and fadedPlates[frame] and not (ns.perfOld and ns.perfOld.plateKeeper) then
		plateKeeper.Check(frame, ns.profiling, true)
	end
end
for _, name in ipairs({ "CompactUnitFrame_UpdateCenterStatusIcon", "DefaultCompactUnitFrameSetup",
	"DefaultCompactMiniFrameSetup" }) do
	if type(_G[name]) == "function" then hooksecurefunc(name, PlateSetByGame) end
end
if type(_G.CompactUnitFrameUtil) == "table" and type(_G.CompactUnitFrameUtil.ApplyConfig) == "function" then
	hooksecurefunc(_G.CompactUnitFrameUtil, "ApplyConfig", PlateSetByGame)
end
-- (Old pace: every frame. ns.perfOld.plateKeeper, before f772b3c, is every frame too.
-- Retail keeps it: its game sets a faded plate's unit frame to 0.5 (its range fade)
-- where the hooks don't see, ~279 times a second in a fight (recording
-- range-retail, 2026-12-03), and its UI code isn't exported to find where. A
-- net every 0.25 s would leave those plates showing at 0.5.)
plateKeeper.everyFrameHere = ns.isRetail and true or false
local function OldPace()
	return plateKeeper.everyFrameHere
		or ns.perfOld and (ns.perfOld.plateKeeperPace or ns.perfOld.plateKeeper) and true or false
end
local EveryFrame
-- The net's own pace while the keeper holds a plate: a timer every EVERY
-- seconds (C_Timer.After with the one function: nothing made per look), or
-- the old pace's OnUpdate. Asked again by each look, so a pace switched by
-- ns.perfOld takes over at the next one.
function plateKeeper.Arm()
	if OldPace() then
		if not plateKeeper.everyFrame then
			plateKeeper.everyFrame = true
			ns.SetOnUpdate(plateKeeper, EveryFrame)
		end
		return
	end
	if plateKeeper.everyFrame then
		plateKeeper.everyFrame = false
		ns.SetOnUpdate(plateKeeper, nil)
	end
	if not plateKeeper.armed then
		plateKeeper.armed = true
		C_Timer.After(plateKeeper.EVERY, plateKeeper.Net)
	end
end
-- A plate faded by us: held, the net on.
function plateKeeper.Hold()
	plateKeeper:Show()
	plateKeeper.Arm()
end
-- The net's look: every plate held, from the end (one let go takes the
-- last's place, already checked); asleep once it holds none.
plateKeeper.Net = ns.Profiled("Plate keeper", function()
	plateKeeper.armed = false
	local profiling = ns.profiling -- (how many it holds, and how often the game moved one: /cine debug perf 12)
	for i = #fadedList, 1, -1 do
		if not plateKeeper.Check(fadedList[i], profiling) then RemoveFadedAt(i) end
	end
	if #fadedList == 0 then
		plateKeeper:Hide()
		return
	end
	plateKeeper.Arm()
end)
EveryFrame = ns.Profiled("Plate keeper", function(self)
	local profiling = ns.profiling
	local pace = ns.Pace and ns.Pace()
	-- (ns.perfOld.plateKeeper: as before f772b3c, every plate every frame, no
	-- hooks: Dev/PerfTest.lua's turn step weighs it against today's.)
	if not pace or pace.fight or (ns.perfOld and ns.perfOld.plateKeeper) then
		self.cursor = nil
		-- (From the end: one let go takes the last's place, already checked.)
		for i = #fadedList, 1, -1 do
			if not plateKeeper.Check(fadedList[i], profiling) then RemoveFadedAt(i) end
		end
	else
		-- (cursor: the place in the list to check next. One let go takes the
		-- last's place, which is checked next. At the end, round to the start
		-- once, so every frame reads ROLL.)
		local i = self.cursor or 1
		local wrapped = false
		for _ = 1, plateKeeper.ROLL do
			if i > #fadedList then
				if wrapped or #fadedList == 0 then break end
				wrapped = true
				i = 1
			end
			if plateKeeper.Check(fadedList[i], profiling) then
				i = i + 1
			else
				RemoveFadedAt(i)
			end
		end
		self.cursor = i
	end
	if #fadedList == 0 then
		self:Hide()
	elseif not OldPace() then
		plateKeeper.Arm() -- (back to the timer)
	end
end)
-- What the keeper holds, for /cine debug perf idlekeepers: the count and up to
-- 6 "unit shown personal listed alpha ours" (a frame it holds with no plate
-- listed: your own plate's, or one the game's pool took back).
function plateKeeper.Describe()
	local listed = {}
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
		if plate.UnitFrame then listed[plate.UnitFrame] = true end
	end
	local own = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
	local personal = own and own.UnitFrame
	local lines = {}
	for i = 1, math.min(#fadedList, 6) do
		local frame = fadedList[i]
		local alpha = frame:GetAlpha()
		lines[#lines + 1] = ("unit=%s shown=%s personal=%s listed=%s alpha=%s ours=%s"):format(tostring(frame.unit),
			tostring(frame:IsShown()), tostring(frame == personal), tostring(listed[frame] == true),
			(issecretvalue and issecretvalue(alpha)) and "secret" or ("%.2f"):format(alpha), tostring(frame.cinematicAlpha))
	end
	return #fadedList, table.concat(lines, "; ")
end

-- /cine debug platewatch: logs, as it changes, how each faded plate is drawn
-- (its unit frame and name: alpha, shown, parent, ignoring the parent's
-- alpha), and each time the keeper above finds its alpha changed, to track
-- down a faded plate flashing up. Read at the start of each frame and again
-- once the frame's updates are done (OnUpdate here, and a C_Timer after).
do
	local LIMIT = 400
	local watch
	local function Num(value)
		if issecretvalue and issecretvalue(value) then
			return "secret"
		end
		return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
	end
	local function State(plate, frame)
		local name = frame.name
		local nameState = "-"
		if type(name) == "table" and name.GetAlpha then
			local parent = name:GetParent()
			nameState = ("name a=%s shown=%s visible=%s ignoreParent=%s parent=%s"):format(Num(name:GetAlpha()),
				tostring(name:IsShown()), tostring(name:IsVisible()),
				tostring(name.IsIgnoringParentAlpha and name:IsIgnoringParentAlpha()),
				parent == frame and "unitframe" or (parent and (parent:GetName() or tostring(parent)) or "nil"))
		end
		local parent = frame:GetParent()
		return ("plate a=%s shown=%s | unitframe a=%s effective=%s shown=%s parent=%s | %s"):format(
			Num(plate:GetAlpha()), tostring(plate:IsShown()), Num(frame:GetAlpha()),
			Num(frame.GetEffectiveAlpha and frame:GetEffectiveAlpha()), tostring(frame:IsShown()),
			parent == plate and "plate" or (parent and (parent:GetName() or tostring(parent)) or "nil"), nameState)
	end
	local function Line(text)
		if watch.lines >= LIMIT then
			return
		end
		watch.lines = watch.lines + 1
		ns.Log("platewatch", text)
		if watch.lines == LIMIT then
			ns.Log("platewatch", "line limit reached: /reload and run it again for more")
		end
	end
	local function Scan(when)
		if not (C_NamePlate and C_NamePlate.GetNamePlates) then
			return
		end
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			local frame = plate.UnitFrame
			if frame and frame.cinematicAlpha and ns.Reachable(plate) then
				local state = State(plate, frame)
				if watch.last[frame] ~= state then
					watch.last[frame] = state
					local unit = frame.unit
					local name = unit and UnitName(unit)
					Line(("%s %s (%s, ours %.2f): %s"):format(when,
						(name and not (issecretvalue and issecretvalue(name))) and name or "?", tostring(unit),
						frame.cinematicAlpha, state))
				end
			end
		end
	end
	function ns.TogglePlateWatch()
		if ns.plateWatch then
			ns.SetOnUpdate(ns.plateWatch.frame, nil)
			ns.plateWatch = nil
			return false
		end
		watch = { lines = 0, last = setmetatable({}, { __mode = "k" }), frame = CreateFrame("Frame") }
		function watch.PutBack(frame, alpha, wanted)
			local unit = frame.unit
			local name = unit and UnitName(unit)
			Line(("keeper: %s (%s) was at %s, put back to %.2f"):format(
				(name and not (issecretvalue and issecretvalue(name))) and name or "?", tostring(unit), Num(alpha), wanted))
		end
		ns.SetOnUpdate(watch.frame, function()
			Scan("start")
			C_Timer.After(0, function()
				if ns.plateWatch == watch then
					Scan("after")
				end
			end)
		end)
		ns.plateWatch = watch
		return true
	end
end

-- The interact prompt on a plate (gamepad mode's button, over a bobber or
-- someone you can talk to: the plate's SoftTargetFrame) stays up while the
-- plate fades, with showInteractPrompt (Gamepad page).
local function KeepInteractPrompt(frame)
	local prompt = frame.SoftTargetFrame
	if not (prompt and prompt.SetIgnoreParentAlpha) or not ns.Reachable(prompt) then
		return
	end
	local keep = ns.db and ns.db.showInteractPrompt and ns.db.handleGamepad ~= false or false
	if prompt.cinematicKept ~= keep then
		prompt:SetIgnoreParentAlpha(keep)
		prompt.cinematicKept = keep
	end
end

-- Classic Era's health bar has a highlight that ignores the plate's alpha:
-- hovering a faded plate's unit showed it as a grey bar over their head.
-- While the plate is faded it fades with it.
local function FadeBarHighlight(frame, faded)
	local bar = frame.healthBar or (frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar)
	if type(bar) ~= "table" or not bar.GetRegions or not ns.Reachable(bar) then
		return
	end
	-- (Found once per bar: the regions that ignored their parent's alpha.)
	local lone = bar.cinematicLoneRegions
	if not lone then
		lone = {}
		for _, region in ipairs({ bar:GetRegions() }) do
			if region.IsIgnoringParentAlpha and ns.Flag(region:IsIgnoringParentAlpha()) then
				lone[#lone + 1] = region
			end
		end
		bar.cinematicLoneRegions = lone
	end
	if #lone == 0 or bar.cinematicHighlightFaded == faded then
		return
	end
	bar.cinematicHighlightFaded = faded
	for _, region in ipairs(lone) do
		region:SetIgnoreParentAlpha(not faded)
	end
end

-- The raid marker on a plate (skull, moon...) likewise, as the Nameplates
-- page's Raid Markers grid says for the unit's side: the rest of the plate
-- fades, and a marker of our own
-- fades in over the middle of the plate, above the unit's head. (The game's
-- sits left of the health bar, which looks off with no bar there.) WoW
-- Forever won't say which marker a unit has (GetRaidTargetIndex is secret),
-- so ours copies the game's icon: its texture and its part of the sheet.
-- Retail hides the marker on some plates itself (a friendly NPC's in an
-- instance): ours stands in for it there, with the plate up too. Which marker
-- is secret, but whether there's one isn't (nil without), and the hidden icon
-- still holds it. Returns the icon, its frame, and true for a stand-in.
local function GameMarkerIcon(frame)
	local marker = frame.RaidTargetFrame
	if not (type(marker) == "table" and marker.GetRegions) or not ns.Reachable(marker) then
		return nil
	end
	local icon = marker.RaidTargetIcon or marker.icon or marker.Icon or marker:GetRegions()
	if not (type(icon) == "table" and icon.GetTexCoord) then
		return nil
	end
	if ns.Flag(marker:IsShown()) and ns.Flag(icon:IsShown()) then
		return icon, marker, false
	end
	if ns.isRetail then
		local ok, index = pcall(GetRaidTargetIndex, frame.unit)
		if ok and index ~= nil then
			return icon, marker, true
		end
	end
	return nil
end

-- Where ours sits from the middle of the health bar, and its size: lined up
-- with the marker the game draws over units beyond nameplate range, so going
-- in and out of range doesn't move it. (/cine debug marker tries others.)
local markerSpot = { x = 0, y = -15, size = 28 } -- (tested on WoW Forever)

local function PlaceKeptMarker(ours)
	ours:ClearAllPoints()
	ours:SetPoint("CENTER", ours.bar, "CENTER", markerSpot.x, markerSpot.y)
	ours:SetSize(markerSpot.size, markerSpot.size)
end

local function KeptMarker(frame)
	local ours = frame.cinematicMarker
	if not ours then
		ours = CreateFrame("Frame", nil, frame)
		ours.bar = frame.HealthBarsContainer or frame.healthBar or frame
		PlaceKeptMarker(ours)
		ours:SetIgnoreParentAlpha(true)
		ours.texture = ours:CreateTexture(nil, "OVERLAY")
		ours.texture:SetAllPoints()
		frame.cinematicMarker = ours
	end
	return ours
end

-- (The keeper's let go of a unit frame whose plate went: as LetGoOfPlate, from
-- the frame. gameAlpha: the game has just set its alpha, left as it is.)
function plateKeeper.LetGoFrame(frame, gameAlpha)
	frame.cinematicAlpha, frame.cinematicBodyAlpha = nil, nil
	FadeBarHighlight(frame, false)
	if frame.cinematicMarker then frame.cinematicMarker:Hide() end
	if not gameAlpha then frame:SetAlpha(1) end
end

local function KeepRaidMarker(frame, alpha, plate)
	-- (A plate up for its name alone: its marker goes by the rest of it.)
	local bodyAlpha = frame.cinematicBodyAlpha
	alpha = bodyAlpha or alpha
	-- (Less the Style hub's Nameplates page's Opacity: a see-through plate is
	-- still up, with the game's marker on it, so ours isn't added to it.)
	local opacity = plate and ns.PlateStyleOpacity and ns.PlateStyleOpacity(plate) or 1
	if opacity > 0 and opacity < 1 then
		alpha = alpha / opacity
		if alpha > 0.999 then
			alpha = 1
		end
	end
	local icon, standIn, kept
	if ns.db and (ns.db.handlePlates or ns.plates.alone) then
		local _
		icon, _, standIn = GameMarkerIcon(frame)
		if icon then
			kept = ns.PlateRowWanted("PartMarker")
			-- (The game's own shows on a plate that's up. A stand-in only while
			-- its row is ticked: unticked, it's as the game has it, none.)
			if not kept or (not standIn and alpha >= 1) then
				icon = nil
			end
		end
	end
	local ours = frame.cinematicMarker
	if not icon then
		if ours then
			ours:Hide()
		end
		return
	end
	-- (A plate asleep, marked since: woken, or ours stays hidden with its frame.
	-- See ns.PlateMarkerKept.)
	if plate and ns.PlateAsleep(plate) and not (ns.perfOld and ns.perfOld.sleepMarker) then
		ns.plateSleep.Wake(plate)
	end
	ours = KeptMarker(frame)
	-- (Secret values can be handed on as they are.)
	local ok = pcall(function()
		ours.texture:SetTexture(icon:GetTexture())
		ours.texture:SetTexCoord(icon:GetTexCoord())
	end)
	if not ok then
		ours:Hide()
		return
	end
	-- (A stand-in shows with its plate up as well, the game's own being hidden.)
	local level = standIn and 1 or (1 - alpha)
	ours:SetAlpha(level)
	ours:Show()
end

-- Whether a plate's raid marker is kept up over it (as KeepRaidMarker keeps
-- it: a marker on it, the Raid marker row ticked). PlateSleep asks before a
-- plate showing nothing else sleeps: asleep, the game's unit frame is hidden,
-- and ours, on it, with it, while the game draws none over a unit with a
-- plate. The mark went with every fade of the unit's name to nothing, and came
-- back as it woke (the user 2026-12-09, "the mark fades away intermittently";
-- run qc838: a Stormwind Guard's mark gone 3.8 s, then 7.7 s, ours "shown").
-- Only asked of a plate about to sleep: one IsShown on an unmarked plate on
-- Forever, a GetRaidTargetIndex more on retail. ns.perfOld.sleepMarker: as before.
function ns.PlateMarkerKept(plate)
	local frame = plate and plate.UnitFrame
	if not (frame and ns.db and (ns.db.handlePlates or ns.plates.alone))
		or (ns.perfOld and ns.perfOld.sleepMarker) then
		return false
	end
	return GameMarkerIcon(frame) ~= nil and ns.PlateRowWanted("PartMarker") and true or false
end

-- Markers put on or taken off while plates are faded (a moment later: the
-- game's markers change on the same event).
local function RefreshKeptMarkers()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then
		return
	end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local frame = plate.UnitFrame
		if frame and ns.Reachable(plate) then
			KeepRaidMarker(frame, frame.cinematicAlpha or 1, plate)
		end
	end
end
-- For /cine debug marker: moves (and sizes) the kept markers, to line them up.
function ns.KeptMarkerSpot(x, y, size)
	if x then
		markerSpot.x, markerSpot.y, markerSpot.size = x, y or markerSpot.y, size or markerSpot.size
		if C_NamePlate and C_NamePlate.GetNamePlates then
			for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
				local ours = plate.UnitFrame and plate.UnitFrame.cinematicMarker
				if ours then
					PlaceKeptMarker(ours)
				end
			end
		end
	end
	return markerSpot.x, markerSpot.y, markerSpot.size
end
local markerWatcher = CreateFrame("Frame")
markerWatcher:RegisterEvent("RAID_TARGET_UPDATE")
-- (And plates given a unit: a stand-in shows on plates that are up, which
-- otherwise aren't looked at.)
markerWatcher:RegisterEvent("NAME_PLATE_UNIT_ADDED")
-- (One refresh a frame however many plates came up in it: each walks them
-- all. The flag is on our own frame: this file's main chunk is at Lua's
-- 200-local cap.)
-- (A plate given a unit: only that plate looked at, not every plate up. Turning in a crowd plates come
-- 16 a second, and each frame with one walked all ~40 with a fresh list of them: the turning bench,
-- 2026-12-03. A marker change still looks at every plate.)
markerWatcher.added = {}
function markerWatcher.RefreshOnce()
	markerWatcher.pending = nil
	local added = markerWatcher.added
	if markerWatcher.all then
		markerWatcher.all = nil
		for plate in pairs(added) do added[plate] = nil end
		RefreshKeptMarkers()
		return
	end
	for plate in pairs(added) do
		added[plate] = nil
		local frame = plate.UnitFrame
		if frame and ns.Reachable(plate) then
			KeepRaidMarker(frame, frame.cinematicAlpha or 1, plate)
		end
	end
end
markerWatcher:SetScript("OnEvent", function(_, event, unit)
	if event == "NAME_PLATE_UNIT_ADDED" then
		local secret = issecretvalue and issecretvalue(unit)
		if secret then ns.NoteSecretSkip("Marker watcher plate added") end
		-- (A secret unit finds no plate: every plate's marks looked at, as for a plate not found.)
		local plate = not secret and C_NamePlate and C_NamePlate.GetNamePlateForUnit and unit and C_NamePlate.GetNamePlateForUnit(unit)
		if plate then markerWatcher.added[plate] = true else markerWatcher.all = true end
	else
		markerWatcher.all = true
	end
	if not markerWatcher.pending then
		markerWatcher.pending = true
		C_Timer.After(0, markerWatcher.RefreshOnce)
	end
	-- (Markers of your own, out of a group: see MarkersHiddenOverFriends.)
	if event == "RAID_TARGET_UPDATE" and not ns.InGroup() then
		markerWatcher.solo = true
	end
end)

-- A nameplate addon drawing plates of its own sets this (see Support/Plater.lua):
-- fn(plate, alpha, bodyAlpha), alpha nil to let go of the plate (ns.AddPlateAlpha).
ns.addonPlateAlpha = nil
-- And this, if it keeps the game's unit frame at alpha 0 under its own
-- (Support/DaylightUI.lua): fn(plate), true to leave that frame's alpha be.
ns.addonPlateHidden = nil
-- And this, for an addon's bits by the game's own plate, not on it (Blackthornes
-- Farmer's counts): fn(plate, alpha, body, name), as SetPlateAlphas has them,
-- alpha nil to let go. The plate stays the game's: its clicks and stacking as ever.
ns.plateFaded = nil

-- bodyAlpha: for a plate up for its name alone, how far the rest of it shows.
function ns.SetPlateAlpha(plate, alpha, bodyAlpha)
	if alpha > 0 and plate then ns.plateSleep.Shown(plate) end -- (PlateSleep.lua)
	if ns.addonPlateAlpha and plate and ns.Reachable(plate) then
		ns.addonPlateAlpha(plate, alpha, bodyAlpha)
	end
	if ns.addonPlateHidden and plate and ns.Reachable(plate)
		and ns.addonPlateHidden(plate) then
		if plate.UnitFrame then
			plate.UnitFrame.cinematicAlpha = nil -- (the keeper lets go of it)
		end
		return
	end
	if plate and plate.UnitFrame and ns.Reachable(plate) then
		local frame = plate.UnitFrame
		KeepInteractPrompt(frame)
		FadeBarHighlight(frame, alpha < 1)
		frame.cinematicAlpha = alpha < 1 and alpha or nil
		frame.cinematicBodyAlpha = bodyAlpha ~= nil and bodyAlpha < alpha and bodyAlpha or nil
		frame.cinematicPlate = plate -- (the keeper's: whose alpha this is)
		if frame.cinematicAlpha then
			AddFaded(frame)
			plateKeeper.Hold()
		end
		frame:SetAlpha(alpha)
		KeepRaidMarker(frame, alpha, plate)
		-- (PlateParts: Questie's or another addon's quest mark slides with it; only with one in.)
		if ns.QuestiePlateFaded and (ns.plateQuestMarks.up or ns.AddonUp("Questie")) then ns.QuestiePlateFaded(plate, alpha) end
		-- (Better Blizz Plates' icons that ignore their plate's fade; nil without it.)
		if ns.RefreshPlateExtras then ns.RefreshPlateExtras(plate) end
	end
end

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end

-- The Nameplates page's rows: enemy players (their minions apart), hostile
-- and neutral NPCs (minor units apart), friendly players (their minions apart) and
-- friendly NPCs. Friendly or not is the game's own test, so the other
-- faction's players are enemies. Minions are anything a player controls
-- (pets, guardians, totems). An NPC's own totems are NPCs, as their owner is
-- (a Foulweald shaman's red totems with Hostile NPCs, not with enemy players'
-- minions, whose In PvP names kept them up while you were flagged). nil when
-- the game won't say (secret values in combat): such plates just follow the fade.
local function PlateKind(unit)
	local okFriend, friend = pcall(UnitIsFriend, "player", unit)
	local ok, isPlayer = pcall(UnitIsPlayer, unit)
	if not (okFriend and ok and Known(friend) and Known(isPlayer)) then
		return nil
	end
	-- (WoW Forever: after you buff a player, UnitIsPlayer and UnitIsFriend can
	-- say no for players, tested; their GUID still says Player, and their
	-- reaction still says friendly.)
	if not isPlayer then
		local okGuid, guid = pcall(UnitGUID, unit)
		isPlayer = okGuid and Known(guid) and type(guid) == "string" and guid:find("^Player%-") ~= nil
	end
	if isPlayer then
		if not friend then
			local okReaction, reaction = pcall(UnitReaction, unit, "player")
			friend = okReaction and Known(reaction) and type(reaction) == "number" and reaction >= 5
		end
		return friend and "Friends" or "Enemies"
	end
	local okControl, controlled = pcall(UnitPlayerControlled, unit)
	if not okControl or not Known(controlled) then
		return nil
	end
	if controlled then
		return friend and "FriendlyMinions" or "EnemyMinions"
	end
	if friend then
		return "FriendlyNPCs"
	end
	-- Neutral (yellow) NPCs apart; hostile when the game won't say.
	local okReaction, reaction = pcall(UnitReaction, unit, "player")
	local neutral = okReaction and Known(reaction) and reaction == 4
	local okClass, class = pcall(UnitClassification, unit)
	if okClass and Known(class) and class == "minus" then
		return neutral and "NeutralMinor" or "EnemyMinor"
	end
	return neutral and "NeutralNPCs" or "EnemyNPCs"
end
ns.PlateKind = PlateKind -- (Heal Vision's plates: HealVisionFrames.lua)
ns.PlateKindOf = PlateKind -- (the Style hub's Nameplates page's Players and Minions rows: PlateParts)

-- The Nameplates page only steers plates in cinematic mode: outside it the
-- game's own options decide. Set each frame.
local platesActive = false

-- Where you are, for the Nameplates page's place columns: "PvP", "BGs" or
-- "Instances", or nil for the open world. Set each frame.
local placeSuffix

-- For the In PvP combat columns: fights while you're PvP flagged (as you
-- always are in battlegrounds and arenas).
local function InPvPFight()
	return ns.IsPvPFlagged() and true or false
end
ns.InPvPFight = InPvPFight

-- Whether a kind shows in fights in cinematic mode (plateCombat<kind>,
-- plateCombatPvP<kind> while flagged for PvP, or Always or Grouped on the
-- Nameplates page, which keep a row up everywhere / in a party or raid
-- whatever its other boxes say).
-- A row with a rule (its row's Edit, key plate:<row>) goes by it instead,
-- in fights and out: nil without one. (Keys made once each, not each frame.)
local PLATE_RULE_KEY = setmetatable({}, { __index = function(keys, kind)
	keys[kind] = "plate:" .. kind
	return keys[kind]
end })
-- (A row whose tab is off goes by neither: its units are the game's. A kind's
-- plates as your own settings show them, a part shown, a unit row (your pet,
-- your target, raid markers) adding nothing. Audit 2026-11-25)
ns.plates.tabOffKinds = {}
for _, kind in ipairs(ns.PLATE_KINDS) do ns.plates.tabOffKinds[kind] = true end
local function RuleSays(kind)
	if ns.PlateTabOff(kind) then
		if ns.plates.tabOffKinds[kind] then return ns.plates.OwnKindShown(kind) and true or false end
		return kind ~= "PartMarker" and kind:find("^Part") ~= nil
	end
	local test = ns.RuleTest(PLATE_RULE_KEY[kind])
	if test then
		return test(ns.RuleFactsNow()) and true or false
	end
end
-- (Held back, following your game settings with its option off: false,
-- whatever it's ticked or its rule says; its tab off still comes first.
-- Plates/FollowGame.lua. Your target's row is held by its kind: AlwaysShownTarget.)
local function ShownInFights(kind)
	if ns.follow.HoldsPlate(kind, true) and not ns.PlateTabOff(kind) then
		return false
	end
	local rule = RuleSays(kind)
	if rule ~= nil then
		return rule
	end
	return (ns.db["plateCombat" .. kind] or ns.db["plateAlways" .. kind]
		or (ns.db["plateGroup" .. kind] and ns.InGroup()) or (ns.db["plateCombatPvP" .. kind] and InPvPFight())) and true or false
end

-- Whether a kind stays up in cinematic mode out of combat where you are:
-- plateCinematic<kind> in the open world, plateIn<place><kind> elsewhere.
local function KeptHere(kind)
	if ns.follow.HoldsPlate(kind, false) and not ns.PlateTabOff(kind) then
		return false
	end
	local rule = RuleSays(kind)
	if rule ~= nil then
		return rule
	end
	local key = placeSuffix and ("plateIn" .. placeSuffix .. kind) or ("plateCinematic" .. kind)
	if ns.db[key] or ns.db["plateAlways" .. kind] or (ns.db["plateGroup" .. kind] and ns.InGroup()) then
		return true
	end
	-- (Its Target dropdown, out of fights: an enemy targeted, or anything else.)
	local facts = ns.RuleFactsNow()
	return not facts.combat and (ns.db["plateTargetEnemy" .. kind] and facts.enemy or ns.db["plateTargetFriendly" .. kind] and facts.friendly)
		and true or false
end

-- Both asked for every kind by the pass and again for each plate: one answer
-- per kind a frame. (A profile showed them ~10 times a frame in CineMode.)
do
	local function PerFrame(fn)
		local at, answers = -1, {}
		return function(kind)
			local now = GetTime()
			if now ~= at then
				at = now
				wipe(answers)
			end
			local answer = answers[kind]
			if answer == nil then
				answer = fn(kind) and true or false
				answers[kind] = answer
			end
			return answer
		end
	end
	KeptHere, ShownInFights = PerFrame(KeptHere), PerFrame(ShownInFights)
end

-- The two enemy kinds whose Always can be the nearby line's, moved to them (Migrations.lua's ns.NearbyIntoKinds): kind ->
-- the setting saying so.
ns.plates.NEAR_WAS = { Enemies = "plateNearWasPlayers", EnemyNPCs = "plateNearWasMobs" }
-- What a kind's own ticks say with its Always left out: ShownInFights and KeptHere's, in one.
function ns.plates.TickedNow(kind, inCombat)
	local db = ns.db
	local grouped = db["plateGroup" .. kind] and ns.InGroup()
	if (inCombat or not (ns.perfOld and ns.perfOld.namesDropAtCalm) and ns.FightLingering())
		and not ns.follow.HoldsPlate(kind, true)
		and (grouped or db["plateCombat" .. kind] or db["plateCombatPvP" .. kind] and InPvPFight()) then
		return true
	end
	if ns.follow.HoldsPlate(kind, false) then return false end
	if grouped or db[placeSuffix and ("plateIn" .. placeSuffix .. kind) or ("plateCinematic" .. kind)] then return true end
	local facts = ns.RuleFactsNow()
	return not facts.combat and (db["plateTargetEnemy" .. kind] and facts.enemy or db["plateTargetFriendly" .. kind] and facts.friendly)
		and true or false
end

-- Whether a names row's units show their names on plates now: CineMode
-- keeping its kind's plates up (in a fight, those shown in fights). Then the
-- game's own names for that kind stay on too (ns.UpdateCVars): a unit with a
-- plate shows only the plate's name, but one without (past plate range, or
-- past the 40 plates seen up at once in a city crowd, Forever 2026-11-14)
-- had no name at all, close by too.
do
	local NAME_PLATE_KINDS = {
		HostileNPCs = { "EnemyNPCs", "EnemyMinor" }, FriendlyNPCs = { "FriendlyNPCs" },
		InteractiveNPCs = { "FriendlyNPCs" }, Friends = { "Friends" }, FriendlyMinions = { "FriendlyMinions" },
		Enemies = { "Enemies" }, EnemyMinions = { "EnemyMinions" },
	}
	-- (Through the Calm Timer too, as the plates are (the kinds' up just
	-- after a fight: their fight ticks or their place's). 2026-12-03, the
	-- user's OK: enemy names went off at each fight's end while their plates
	-- stayed up, and back at the next pull, 12 name settings written in two
	-- frames (~0.5 ms each, recording forever-1796346838). Now they go when the
	-- plates do. ns.perfOld.namesDropAtCalm: off at the fight's end, as before.)
	-- (An Always moved from the nearby line leaves no names on past nameplate range, as that line never did: the kind's own
	-- ticks answer here. Cost: asked with the name settings alone, not each frame.)
	local function KindShown(kind, inCombat)
		local moved = ns.plates.NEAR_WAS[kind]
		if moved and ns.db[moved] and ns.db["plateAlways" .. kind] and not ns.RuleTest(PLATE_RULE_KEY[kind]) and not ns.PlateTabOff(kind) then
			return ns.plates.TickedNow(kind, inCombat)
		end
		return (inCombat and ShownInFights(kind)) or KeptHere(kind)
			or (not (ns.perfOld and ns.perfOld.namesDropAtCalm) and ns.FightLingering() and ShownInFights(kind)) or false
	end
	function ns.plates.NamesOnPlates(key, inCombat)
		if key == "AllNPCs" then
			return KindShown("EnemyNPCs", inCombat) and KindShown("NeutralNPCs", inCombat)
				and KindShown("FriendlyNPCs", inCombat)
		end
		for _, kind in ipairs(NAME_PLATE_KINDS[key] or {}) do
			if KindShown(kind, inCombat) then return true end
			-- (An enemy held back: its name in fights, past plate range too, where its Names row keeps names up:
			-- a row with nothing ticked shows none, 2026-12-16.)
			if (inCombat or ns.FightLingering()) and ns.follow.NameForBar(kind) and NameKeptHere(key, inCombat) then return true end
		end
		return false
	end
end

-- How far each kind is held up by KeptHere, faded so moving between places
-- (or changing the ticks) doesn't pop plates on or off. kind -> 0 to 1.
local keptLevel = {}

-- Plates kept switched on (ns.PlatesForcedHere): set each frame. Their
-- settings (below).
local platesForced = false
local FORCED_PLATE_CVARS

-- Names kept on plates (Names rows marked plate), faded like keptLevel:
-- group key -> 0 to 1. A plate shows its name as far as its kind's group (or,
-- your target's, the Target row) says, the rest of it only as far as its
-- own alpha says.
local nameLevel = {}
local KIND_NAME_GROUP = {
	Friends = "Friends", FriendlyMinions = "FriendlyMinions", Enemies = "Enemies", EnemyMinions = "EnemyMinions",
	EnemyNPCs = "HostileNPCs", NeutralNPCs = "NeutralNPCs", EnemyMinor = "HostileNPCs", NeutralMinor = "NeutralNPCs",
	FriendlyNPCs = "FriendlyNPCs",
}

local function NamesOnPlates()
	for _, level in pairs(nameLevel) do
		if level > 0 then
			return true
		end
	end
	return false
end

local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	return ok and Known(value) and value and true or false
end

-- The Nameplates grid's rows for particular units (ns.PLATE_UNIT_ROWS): your
-- target, your pet, your party or raid's players and their pets. They only
-- add: a plate shows as far as its kind's row or any of these lets it. In
-- fights a row's In combat boxes count; out of them, where you are (and just
-- after a fight, both).
local function UnitRowWanted(row)
	if InCombatLockdown() then
		return ShownInFights(row)
	end
	return KeptHere(row) or (ns.FightLingering() and ShownInFights(row))
end
-- An enemy kind held back (Plates/FollowGame.lua): how far its names show on
-- its plates in a fight, faded like nameLevel. Empty with none. kind -> 0 to 1.
ns.plates.heldNames = {}
ns.PlateRowWanted = UnitRowWanted -- (the Plate parts rows go by the same columns: see PlateParts)

-- Whether a unit row has anyone to show now (your target's has its own fade, below).
-- Quest mobs (ns.QuestMobsShow, the Vision page's Quest Vision): units that
-- count for a quest objective you haven't finished, everywhere in CineMode,
-- fights included. Their plates, and/or (Name) the names on them, and/or a
-- quest mark: see PlateAlphas.
local function UnitRowActive(row)
	if row == "QuestMobs" then
		return not ns.plates.alone and ns.QuestMobsShow() -- (under the Nameplates page's switch)
	end
	if not UnitRowWanted(row) then
		return false
	end
	if row == "MyPet" then
		return Ask(UnitExists, "pet")
	end
	if row == "NearbyEnemies" or row == "ServiceNPCs" or row == "FriendsFighting" then
		return true -- (who's near, who's a service NPC, who fights: InUnitRow, per plate)
	end
	-- (Recent allies and TRP3 players, as on the Names grid: only while an online
	-- ally is in your zone, kept answers, or Total RP 3 is up. No plates for
	-- them else: a city crowd's costliest.)
	if row == "RecentAllies" then
		return ns.RecentAllyHere() == true
	end
	if row == "TRP3Players" then
		return ns.TRP3PlayersHere() == true
	end
	return ns.InGroup()
end

-- Whether a plate's unit is the one (or one of those) a unit row covers.
-- (plate: the unit's plate, when the caller has it; Service NPCs keeps its
-- answer per plate, and looks it up otherwise.)
local function InUnitRow(row, unit, kind, plate)
	-- (Service NPCs: a friendly or neutral NPC whose title fits a Kinds tick,
	-- PlateGuild's ns.PlateServiceUnit.)
	if row == "ServiceNPCs" then
		if kind ~= "FriendlyNPCs" and kind ~= "NeutralNPCs" or not ns.PlateServiceUnit then
			return false
		end
		plate = plate or (C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit))
		return plate ~= nil and ns.PlateServiceUnit(plate, unit) == true
	end
	if row == "MyPet" then
		return kind == "FriendlyMinions" and Ask(UnitIsUnit, unit, "pet")
	end
	if row == "QuestMobs" then
		return kind ~= "Friends" and kind ~= "Enemies" and ns.IsQuestMob(unit)
	end
	-- (Enemies in: hostile NPCs and enemy players as near as its pick; the
	-- test sets ns.plates.nearYards to try others.)
	-- (0: any distance, nothing measured.)
	if row == "NearbyEnemies" then
		if kind ~= "EnemyNPCs" and kind ~= "Enemies" then return false end
		local yards = ns.plates.nearYards or ns.db.plateNearYards or 0
		return yards == 0 or ns.UnitWithinYards ~= nil and ns.UnitWithinYards(unit, yards) == true
	end
	-- (A friendly player on your Recent Allies list: kept per GUID, NameRowLook.lua.)
	if row == "RecentAllies" then
		return kind == "Friends" and ns.IsRecentAlly(unit) == true
	end
	-- (A friendly player Total RP 3 knows as a roleplayer: kept per GUID, Support/TotalRP3.lua.)
	if row == "TRP3Players" then
		return kind == "Friends" and ns.IsTRP3Player(unit) == true
	end
	if row == "FriendsFighting" then return ns.PlateFighting.Level(unit, kind) > 0 end
	local wanted = row == "GroupMembers" and "Friends" or "FriendlyMinions"
	if kind ~= wanted or (row == "GroupMinions" and Ask(UnitIsUnit, unit, "pet")) then
		return false -- (your pet has its own row)
	end
	return Ask(UnitPlayerOrPetInParty, unit) or Ask(UnitPlayerOrPetInRaid, unit)
end

-- How far each unit row holds its plates up, faded like keptLevel. row -> 0 to 1.
local unitRowLevel = { MyPet = 0, GroupMembers = 0, GroupMinions = 0, QuestMobs = 0, NearbyEnemies = 0,
	ServiceNPCs = 0, FriendsFighting = 0 }
-- (Recent allies' and TRP3 players' plate rows, 2026-12-15: only where the client has them.)
if ns.RECENT_ALLIES_ON then unitRowLevel.RecentAllies = 0 end
if ns.TRP3_NAMES_ON then unitRowLevel.TRP3Players = 0 end

-- (Rows that say what kind of friend a unit is, not that it's yours: Show
-- within holds for them, as for their kind. PlateWithin.lua.)
ns.plates.WITHIN_ROWS = { ServiceNPCs = true, RecentAllies = true, TRP3Players = true, FriendsFighting = true }
local function UnitRowAlpha(unit, kind, plate)
	local alpha = 0
	local questPlates = ns.QuestMobsShowKept("plate")
	for row, level in pairs(unitRowLevel) do
		if row == "NearbyEnemies" then
			-- (Each plate eased in and out as it crosses the yards, not
			-- popped: ns.plates.NearUpdate keeps its level.)
			level = level * (ns.plates.nearLevels[unit] or 0)
			if level > alpha then alpha = level end
		elseif level > alpha and (questPlates or row ~= "QuestMobs") and not ns.follow.HoldsUnit(row, kind)
			and InUnitRow(row, unit, kind, plate) then
			if ns.plates.WITHIN_ROWS[row] then level = level * ns.PlateWithin.Level(unit, kind) end
			if row == "FriendsFighting" then level = level * ns.PlateFighting.Level(unit, kind) end
			if level > alpha then alpha = level end
		end
	end
	return alpha
end

-- Duels nearby (duelPlates, Nameplates page). In CineMode, in the open world
-- and out of fights, friendly players' plates are switched on but kept
-- invisible (and click-through), and the two players in a duel near you get
-- theirs back, so you can watch their health. A duel is two of your faction's
-- players, both in combat, who can attack each other. Not in cities,
-- instances, free-for-all areas (anyone can attack anyone there) or on
-- flights, nor while you're fighting or dueling yourself. Each duel has a
-- colour, a border round both players' health bars, with a class icon
-- badge beside each, so it's clear who's fighting whom. The game's "has defeated ... in a
-- duel" line ends it: the winner's badge turns to a crown, the loser's to a
-- cross, for a few seconds before their plates fade out.
local duels = {
	on = false, -- friendly plates switched on (and click-through) for watching
	watching = false,
	-- How far each duelist's plate is held up, 0 to 1, by name (by plate when
	-- the game won't say), so a plate taken away and given back (the player
	-- behind the camera a moment) comes back where it was, not faded in again.
	levels = {}, -- [name or plate] = 0 to 1
	keyOf = {}, -- [plate] = its key in levels
	shown = {}, -- [plate] = { pair = duel, name = player's name }: at the last scan
	infoByName = {}, -- [name] = the same, for a plate given to a duelist between scans
	pairs = {}, -- [key] = { color, names, seen, and once over: endedAt, winner, loser, fled }
	ended = {}, -- [name] = when their duel ended (not picked again while they cool down)
	scanAt = 0,
	selfUntil = 0, -- dueling yourself (asked or asking) until then, or until it ends
	-- (Name-only friendly players have no health bar to watch: off meanwhile.)
	cvars = ns.CVarSet("Duel plates", "Duel Vision: friendly player plates with health bars", { secure = true,
		playerWins = true, cineHold = true, values = { nameplateShowFriends = "1", nameplateShowFriendlyPlayers = "1",
			nameplateShowOnlyNameForFriendlyPlayerUnits = "0" } }),
}
do
	local SCAN_EVERY = 0.5
	local ENDED_COOLDOWN = 10
	local RESULT_TIME = 6 -- seconds the winner and loser show after a duel
	-- A duel with no sign of going on for this long is let go (out of plate
	-- range, or walked off). Signs: the two can attack each other, or one has
	-- the other targeted.
	local LOST_TIME = 10
	local NO_DUEL_ZONES = { arena = true, combat = true, sanctuary = true }
	local NO_DUEL_PLACES = { city = true, dungeon = true, raid = true, pvp = true }
	local ZonePvPInfo = (C_PvP and C_PvP.GetZonePVPInfo) or GetZonePVPInfo
	-- Each duel's colour, the first free one (not red or green: those read as
	-- enemy and friend).
	local COLORS = {
		{ 1, 0.82, 0 }, { 0.2, 0.85, 0.95 }, { 0.75, 0.45, 1 }, { 1, 0.55, 0.15 }, { 1, 0.45, 0.75 },
		{ 1, 1, 1 },
	}

	-- A global string such as DUEL_WINNER ("%1$s has defeated %2$s in a duel")
	-- as a pattern catching both names, and which argument each catch is.
	local function DuelPattern(text)
		if type(text) ~= "string" then
			return nil
		end
		local order, n = {}, 0
		local marked = text:gsub("%%(%d?)%$?s", function(index)
			n = n + 1
			order[n] = tonumber(index) or n
			return "\001"
		end)
		local pattern = marked:gsub("[%%%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("\001", "(.+)")
		return { pattern = "^" .. pattern .. "$", order = order }
	end
	-- DUEL_WINNER: winner, then loser. DUEL_FLED: who fled, then who won.
	-- (WoW Forever has neither: its lines are in English.)
	local WINNER = DuelPattern(DUEL_WINNER or "%1$s has defeated %2$s in a duel")
	local FLED = DuelPattern(DUEL_FLED or "%1$s has fled from %2$s in a duel")

	-- A name from the duel line, as every duel table keys it (ns.NameKey): no
	-- realm, and on WoW Forever with the surname ("Unholy Might"). (It kept
	-- only "Unholy" till 2026-12-07: a stranger sharing your first name
	-- dueling near you gave you the Duel card.)
	local ShortName = ns.NameKey

	-- The names a line catches, by argument: { [1] = ..., [2] = ... }.
	local function Catch(text, format)
		if not format then
			return nil
		end
		local caught = { text:match(format.pattern) }
		if #caught < 2 then
			return nil
		end
		local names = {}
		for i, value in ipairs(caught) do
			names[format.order[i] or i] = ShortName(value)
		end
		return names
	end

	local function PairKey(a, b)
		return a < b and (a .. "\n" .. b) or (b .. "\n" .. a)
	end

	local function FreeColor()
		local used = {}
		for _, pair in pairs(duels.pairs) do
			used[pair.color] = true
		end
		for i = 1, #COLORS do
			if not used[i] then
				return i
			end
		end
		return 1
	end

	local function PairFor(key, a, b)
		local pair = duels.pairs[key]
		if not pair then
			pair = { color = FreeColor(), names = { a, b } }
			duels.pairs[key] = pair
		end
		return pair
	end

	-- A duel's end: who won and who lost (or fled), shown for a while.
	local function DuelEnded(winner, loser, fled)
		if not (winner and loser) then
			return
		end
		local now = GetTime()
		local pair = PairFor(PairKey(winner, loser), winner, loser)
		if pair.endedAt and now - pair.endedAt < RESULT_TIME then
			return -- (the same line again)
		end
		pair.winner, pair.loser, pair.fled, pair.endedAt = winner, loser, fled, now
		duels.ended[winner], duels.ended[loser] = now, now
		duels.scanAt = 0
		-- (Your own: the Duel card's result.)
		local me = ns.UnitNameKey("player")
		if winner == me then
			duels.MyCard("won", loser, fled)
			if ns.EmoteVisionDuel then ns.EmoteVisionDuel("won", loser) end -- (EmoteVision.lua)
		elseif loser == me then
			duels.MyCard("lost", winner, fled)
			if ns.EmoteVisionDuel then ns.EmoteVisionDuel("lost", winner) end
		end
	end

	-- A line that may be a duel's end (source, for /cine debug duels). True
	-- if it was one.
	local function DuelLine(text, source)
		local names = Catch(text, WINNER)
		local fled = false
		if not names then
			names, fled = Catch(text, FLED), true
		end
		if not names then
			return false
		end
		duels.lastResult = { text = text, source = source, at = GetTime() }
		if fled then
			DuelEnded(names[2], names[1], true)
		else
			DuelEnded(names[1], names[2], false)
		end
		return true
	end

	-- Your own duel (the Cards page's Duel card): the other's name and whether
	-- it started, from a challenge until it ends.
	local mine
	function duels.MyCard(moment, other, fled)
		if ns.Cards and ns.Setting(ns.DUEL_MOMENT[moment]) then
			ns.Cards.Fire("duel", ns.DuelCard(moment, other, fled))
		end
	end
	local function Challenge(moment, name)
		duels.selfUntil = GetTime() + 60
		name = Known(name) and type(name) == "string" and ShortName(name) or nil
		mine = { other = name, at = GetTime() }
		duels.MyCard(moment, name)
	end
	local function Start(source)
		if mine and not mine.started and GetTime() - mine.at < 120 then
			mine.started, mine.source = true, source
			duels.MyCard("start", mine.other)
		end
	end

	-- For /cine debug duels: the last duel events and system lines (around a
	-- duel of your own), to find what fires as one starts on each client.
	duels.log = {}
	local function Log(event, ...)
		local args = {}
		for i = 1, select("#", ...) do
			local value = select(i, ...)
			args[i] = Known(value) and tostring(value) or "?"
		end
		table.insert(duels.log, ("%.1f %s %s"):format(GetTime(), event, table.concat(args, ", ")))
		if #duels.log > 20 then table.remove(duels.log, 1) end
	end

	local watcher = CreateFrame("Frame")
	for _, event in ipairs({ "CHAT_MSG_SYSTEM", "DUEL_REQUESTED", "DUEL_FINISHED", "DUEL_TO_THE_DEATH_REQUESTED",
		"DUEL_INBOUNDS", "DUEL_OUTOFBOUNDS", "START_TIMER" }) do
		pcall(watcher.RegisterEvent, watcher, event)
	end
	watcher:SetScript("OnEvent", function(_, event, text, ...)
		if event ~= "CHAT_MSG_SYSTEM" or GetTime() < duels.selfUntil then Log(event, text, ...) end
		if event == "DUEL_REQUESTED" or event == "DUEL_TO_THE_DEATH_REQUESTED" then
			Challenge("asked", text)
		elseif event == "DUEL_FINISHED" then
			duels.selfUntil = 0
			mine = nil
		elseif event == "START_TIMER" then
			Start(event)
		elseif event ~= "CHAT_MSG_SYSTEM" then
			return
		elseif Known(text) and type(text) == "string" then
			duels.lastSystem = text
			DuelLine(text, "event")
		else
			duels.lastSystem = "(unreadable: " .. type(text) .. ")"
		end
	end)

	-- Asking someone to a duel yourself (unit: a unit or a name), and saying
	-- yes to one.
	if StartDuel then
		hooksecurefunc("StartDuel", function(unit)
			Log("StartDuel", unit)
			local name = unit
			if type(unit) == "string" and Ask(UnitExists, unit) then name = ns.UnitNameKey(unit) end
			Challenge("ask", name)
		end)
	end
	if AcceptDuel then
		hooksecurefunc("AcceptDuel", function()
			Log("AcceptDuel")
			Start("AcceptDuel")
		end)
	end
	-- (What started yours, for /cine debug duels.)
	function duels.Mine()
		return mine
	end

	-- Why duels aren't watched now (nil: they are).
	local function NotWatchingWhy()
		if not (ns.Setting("duelPlates") or duels.test) then
			return "option off"
		elseif not platesActive then
			return "not in CineMode"
		elseif InCombatLockdown() or Ask(UnitAffectingCombat, "player") then
			return "in combat"
		elseif duels.test then
			return nil -- (pretend duels: anywhere, cities too)
		elseif GetTime() < duels.selfUntil and ns.Setting("duelHideOthers") then
			return "dueling yourself"
		elseif Ask(ns.OnTaxi) then
			return "on a flight"
		elseif NO_DUEL_PLACES[ns.GetPlaceType() or ""] then
			return "no duels here (" .. ns.GetPlaceType() .. ")"
		elseif (UnitIsPVPFreeForAll and Ask(UnitIsPVPFreeForAll, "player"))
			or (ZonePvPInfo and NO_DUEL_ZONES[ZonePvPInfo() or ""]) then
			return "free-for-all or no-duel zone"
		end
		return nil
	end
	duels.NotWatchingWhy = NotWatchingWhy

	-- Whether a duel near you is being watched now (the minimap button's glow).
	function ns.DuelVisionActive()
		return (duels.watching and next(duels.pairs) ~= nil) or false
	end

	local function SetClickThrough(on)
		local set = C_NamePlate and C_NamePlate.SetNamePlateFriendlyClickThrough
		local get = C_NamePlate and C_NamePlate.GetNamePlateFriendlyClickThrough
		if not (set and get) then
			return
		end
		if on then
			if ns.db.duelClickThrough == nil then
				ns.db.duelClickThrough = get() and true or false
			end
			pcall(set, true)
		elseif ns.db.duelClickThrough ~= nil then
			pcall(set, ns.db.duelClickThrough)
			ns.db.duelClickThrough = nil
		end
	end

	-- Friendly plates on or off for watching (from ns.UpdatePlates, before the
	-- other plate settings). Plate settings can't change in a fight: then it
	-- waits. Any plate switch-off goes first, so the two don't save each
	-- other's values.
	function duels.Sync(want)
		if InCombatLockdown() then
			return
		end
		if want and not duels.on then
			ns.ShowPlatesNow()
		end
		-- (With every plate kept switched on, the watch needs none of its own.)
		ns.ApplyCVarSet(duels.cvars, (want and not platesForced) or false)
		duels.on = duels.cvars.active or (want and platesForced) or false
		SetClickThrough(duels.on) -- (also puts back one left over from a reload)
	end

	-- Whether a unit has the named player targeted, and can attack them.
	local function Targets(unit, name)
		if not name then
			return false
		end
		local target = unit .. "target"
		local targetName = Ask(UnitExists, target) and ns.UnitNameKey(target)
		return Known(targetName) and targetName == name and Ask(UnitCanAttack, unit, target)
	end

	-- A unit's debuffs, as far as the game says: a list of { name, spellId,
	-- icon, duration, expirationTime } (any of them may be secret), and nil
	-- with why when it won't say at all.
	function duels.Debuffs(unit)
		local list = {}
		for i = 1, 40 do
			local aura
			if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
				-- (Errors rather than returning nil while auras are secret.)
				local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
				if not ok then
					return nil, "error"
				elseif not Known(data) then
					return nil, "secret"
				end
				aura = data
			elseif UnitDebuff then
				local values = { pcall(UnitDebuff, unit, i) }
				if not values[1] then
					return nil, "error"
				end
				aura = values[2] and { name = values[2], icon = values[3], duration = values[6],
					expirationTime = values[7], spellId = values[11] }
			end
			if not aura then
				break
			end
			list[#list + 1] = aura
		end
		return list
	end

	-- Crowd control on a duelist (feared, stunned, polymorphed, rooted,
	-- silenced...): matched by name, from these spells' names in the game's
	-- language, so every rank counts. Older and newer clients' spells both:
	-- ones a client hasn't are skipped.
	local CC_SPELLS = {
		-- Fears and horrors
		5782, 8122, 5484, 5246, 6789, 6358,
		-- Polymorphs, sleeps and other incapacitates
		118, 28272, 28271, 2637, 6770, 1776, 2094, 19503, 3355, 20066, 19386, 605, 51514, 115078, 99, 31661,
		82691, 217832, 360806, 710, 33786,
		-- Stuns
		853, 408, 1833, 7922, 20253, 5211, 9005, 12809, 20549, 24394, 12355, 15269, 5530, 20170, 18093,
		119381, 30283, 132169, 132168, 108194, 179057, 211881, 22570, 44572, 91800, 200200, 117526,
		-- Roots
		122, 339, 19975, 12494, 19229, 19185, 19675, 23694, 33395,
		-- Silences
		15487, 18469, 18425, 24259, 18498, 47476, 81261,
	}
	local CC_SIZE = 28
	-- Duel Vision's look: its colors, sizes and art, which the welcome
	-- window's stand-in duel draws with too (ShowMe.lua), so the two match.
	local LOOK = { colors = COLORS, ccSize = CC_SIZE, badge = 22, result = 24, instant = 24,
		classes = "Interface\\TargetingFrame\\UI-Classes-Circles", won = "Interface\\GroupFrame\\UI-Group-LeaderIcon",
		lost = "Interface\\RaidFrame\\ReadyCheck-NotReady", wonColor = { 1, 0.82, 0 }, lostColor = { 0.6, 0.6, 0.6 } }
	ns.DuelLook = LOOK
	local GetSpellName = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end
	local GetSpellIcon = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
	local ccNames -- [name] = a spell id with it, made on first use

	local function CCNames()
		if not ccNames then
			ccNames = {}
			for _, id in ipairs(CC_SPELLS) do
				local ok, name = pcall(GetSpellName, id)
				if ok and Known(name) and type(name) == "string" and name ~= "" then
					ccNames[name] = ccNames[name] or id
				end
			end
		end
		return ccNames
	end

	-- The crowd control holding a unit longest (one with no end, or none the
	-- game gives, first): its aura, or nil.
	function duels.HeldBy(unit)
		local list = duels.Debuffs(unit)
		if not list then
			return nil
		end
		local names, best, bestEnd = CCNames(), nil, nil
		for _, aura in ipairs(list) do
			local name = aura.name
			if Known(name) and type(name) == "string" and names[name] then
				local ends = aura.expirationTime
				ends = (Known(ends) and type(ends) == "number" and ends > 0) and ends or math.huge
				if not best or ends > bestEnd then
					best, bestEnd = aura, ends
				end
			end
		end
		-- (Pretend duels' made-up ones, where there's no real one.)
		if not best and duels.test then
			local name = ns.UnitNameKey(unit)
			for _, pair in pairs(duels.pairs) do
				local cc = pair.test and pair.test.cc
				if cc and Known(name) and cc.victim == name and cc.aura.expirationTime > GetTime() then
					return cc.aura
				end
			end
		end
		return best
	end

	-- The crowd control icon's time left, a few times a second while it shows.
	local function CCTick(cc, elapsed)
		cc.wait = (cc.wait or 0) - elapsed
		if cc.wait > 0 or not cc.ends then
			return
		end
		cc.wait = 0.1
		local left = cc.ends - GetTime()
		if left <= 0 then
			cc:Hide() -- (until the next look: the next one, if any)
			return
		end
		cc.time:SetText(left >= 10 and ("%d"):format(left) or ("%.1f"):format(left))
	end

	-- Pretend duels (/cine debug duels test), to see how they look: up to
	-- TEST_PAIRS pairs of friendly players near you, picked at random, each
	-- "dueling" a while with now and then a made-up crowd control on one of
	-- them, then a random winner (or one fled), and new pairs after.
	local TEST_PAIRS = 3
	local testCC -- the crowd control spells' names, as a list
	-- Instant spells a pretend duelist "uses" (ones a client hasn't are skipped).
	local TEST_INSTANTS = { 172, 589, 8921, 1752, 78, 2136, 122, 8042, 20271, 1978, 774, 139, 1022, 642, 17, 1766 }
	local testInstants -- the ids of those the client has
	local AddInstant -- (plate, spellId, test): below, with the overlays

	local function FakeInstant(pair, byName, now)
		pair.test.nextInstant = now + math.random(15, 40) / 10
		if not ns.Setting("duelInstants") then
			return
		end
		if not testInstants then
			testInstants = {}
			for _, id in ipairs(TEST_INSTANTS) do
				local ok, name = pcall(GetSpellName, id)
				if ok and Known(name) and type(name) == "string" and name ~= "" then
					testInstants[#testInstants + 1] = id
				end
			end
		end
		local found = byName[pair.names[math.random(2)] or ""]
		local id = testInstants[math.random(math.max(#testInstants, 1))]
		if found and id and AddInstant then
			AddInstant(found.plate, id)
		end
	end

	local function FakeCC(pair, now)
		if not testCC then
			testCC = {}
			for _, id in ipairs(CC_SPELLS) do
				local ok, name = pcall(GetSpellName, id)
				if ok and Known(name) and type(name) == "string" and name ~= "" then
					testCC[#testCC + 1] = { name = name, spellId = id }
				end
			end
		end
		local spell = testCC[math.random(math.max(#testCC, 1))]
		if not spell then
			return
		end
		local ok, icon = pcall(GetSpellIcon, spell.spellId)
		local duration = math.random(3, 8)
		pair.test.cc = { victim = pair.names[math.random(2)], aura = { name = spell.name, spellId = spell.spellId,
			icon = ok and icon or nil, duration = duration, expirationTime = now + duration } }
		pair.test.nextCC = now + duration + math.random(2, 6)
	end

	local function TestPairs(now, byName)
		local busy, count = {}, 0
		for _, pair in pairs(duels.pairs) do
			for _, name in ipairs(pair.names) do
				busy[name] = true
			end
			if pair.test and not pair.endedAt then
				count = count + 1
				if byName[pair.names[1]] or byName[pair.names[2]] then
					pair.seen = now
				end
				if now >= pair.test.endsAt then
					local i = math.random(2)
					DuelEnded(pair.names[i], pair.names[3 - i], math.random() < 0.25)
				elseif now >= pair.test.nextCC then
					FakeCC(pair, now)
				end
				if not pair.endedAt and now >= (pair.test.nextInstant or 0) then
					FakeInstant(pair, byName, now)
				end
			end
		end
		local free = {}
		for name in pairs(byName) do
			if not busy[name] and not duels.ended[name] then
				free[#free + 1] = name
			end
		end
		while count < TEST_PAIRS and #free >= 2 do
			local a = table.remove(free, math.random(#free))
			local b = table.remove(free, math.random(#free))
			local pair = PairFor(PairKey(a, b), a, b)
			pair.test = { endsAt = now + math.random(10, 18), nextCC = now + math.random(2, 4) }
			pair.seen = now
			count = count + 1
		end
	end

	-- Pretend duels on or off: on (and why they won't show, if they won't).
	-- They stop by themselves after seconds (five minutes when not given).
	function ns.ToggleDuelTest(seconds)
		if duels.test then
			duels.test = nil
			for key, pair in pairs(duels.pairs) do
				if pair.test then
					duels.pairs[key] = nil
				end
			end
		else
			duels.test = { stopAt = GetTime() + (seconds or 300) }
		end
		duels.scanAt = 0
		return duels.test ~= nil, duels.test and NotWatchingWhy()
	end

	-- The duels near you: [plate] = { pair, name } for each player in one
	-- (or whose one just ended), and the friendly players in combat looked at.
	function duels.Scan()
		local now = GetTime()
		local fighters, byName = {}, {}
		for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if unit and Ask(UnitIsPlayer, unit) and Ask(UnitIsFriend, "player", unit)
				and not Ask(UnitIsUnit, unit, "player") then
				local name = ns.UnitNameKey(unit) -- (nil when secret)
				if name then
					byName[name] = { plate = plate, unit = unit }
				end
				local ended = name and duels.ended[name]
				if Ask(UnitAffectingCombat, unit) and not Ask(UnitIsCharmed, unit)
					and not (ended and now - ended < ENDED_COOLDOWN) then
					fighters[#fighters + 1] = { plate = plate, unit = unit, name = name }
				end
			end
		end
		local shown = {}
		for i = 1, #fighters do
			for j = i + 1, #fighters do
				local a, b = fighters[i], fighters[j]
				if Ask(UnitCanAttack, a.unit, b.unit) then
					-- (Names the game won't give: the pair goes by its plates.)
					local key = (a.name and b.name) and PairKey(a.name, b.name)
						or PairKey(tostring(a.plate), tostring(b.plate))
					local pair = PairFor(key, a.name, b.name)
					pair.seen = now
					shown[a.plate] = { pair = pair, name = a.name }
					shown[b.plate] = { pair = pair, name = b.name }
				end
			end
		end
		if duels.test then
			TestPairs(now, byName)
		end
		-- A duel already found stays up until LOST_TIME passes with no sign of
		-- it going on, fighting or not (a few quiet seconds drop them out of
		-- combat), and one of them can stay up with the other's plate gone;
		-- once it's over, while its result shows.
		for _, pair in pairs(duels.pairs) do
			local a, b = byName[pair.names[1] or ""], byName[pair.names[2] or ""]
			if not pair.endedAt and ((a and b and Ask(UnitCanAttack, a.unit, b.unit))
				or (a and Targets(a.unit, pair.names[2])) or (b and Targets(b.unit, pair.names[1]))) then
				pair.seen = now
			end
			for i, found in ipairs({ a or false, b or false }) do
				if found then
					shown[found.plate] = { pair = pair, name = pair.names[i] }
				end
			end
		end
		return shown, fighters
	end

	-- Each duelist's plate: a border in the duel's colour round the health
	-- bar, and a badge beside it (their class icon; a crown or a cross once it's
	-- over, with Won or Lost below), and left of that any crowd control on
	-- them. On the plate's unit frame, so it fades with the plate. [plate] = frame.
	local overlays = {}

	local function Overlay(plate)
		local unitFrame = plate.UnitFrame
		if not unitFrame or not ns.Reachable(plate)
			or not ns.Reachable(unitFrame) then
			return nil
		end
		local overlay = overlays[plate]
		if overlay then
			local home, moved = ns.PlateIconHome(plate, overlay)
			if moved then
				overlay:ClearAllPoints()
				overlay:SetPoint("TOPLEFT", moved, "TOPLEFT", -2, 2)
				overlay:SetPoint("BOTTOMRIGHT", moved, "BOTTOMRIGHT", 2, -2)
				overlay.border:SetParent(moved)
				overlay.border:SetFrameLevel(overlay:GetFrameLevel())
			end
			return home
		end
		local bar = unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame
		overlay = CreateFrame("Frame", nil, unitFrame)
		overlay:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 2)
		overlay:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 2, -2)
		overlay:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 0) + 5)
		-- The border is on the bar itself, so it hides and fades with it: a
		-- name-only plate (a friendly player's) or a faded Health part would
		-- otherwise leave an empty box that looks like a bar at 0%.
		local border = CreateFrame("Frame", nil, bar)
		border:SetAllPoints(overlay)
		border:SetFrameLevel(overlay:GetFrameLevel())
		overlay.border = border
		overlay.edges = {}
		for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
			local edge = border:CreateTexture(nil, "OVERLAY")
			edge:SetColorTexture(1, 1, 1)
			if side == "TOP" or side == "BOTTOM" then
				edge:SetPoint(side .. "LEFT")
				edge:SetPoint(side .. "RIGHT")
				edge:SetHeight(2)
			else
				edge:SetPoint("TOP" .. side)
				edge:SetPoint("BOTTOM" .. side)
				edge:SetWidth(2)
			end
			overlay.edges[#overlay.edges + 1] = edge
		end
		overlay.badge = overlay:CreateTexture(nil, "OVERLAY")
		overlay.badge:SetPoint("RIGHT", overlay, "LEFT", -1, 0)
		overlay.result = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		overlay.result:SetPoint("TOP", overlay, "BOTTOM", 0, -1)
		local cc = CreateFrame("Frame", nil, overlay)
		cc:SetSize(CC_SIZE, CC_SIZE)
		cc:SetPoint("RIGHT", overlay.badge, "LEFT", -2, 0)
		local back = cc:CreateTexture(nil, "BACKGROUND")
		back:SetPoint("TOPLEFT", -1, 1)
		back:SetPoint("BOTTOMRIGHT", 1, -1)
		back:SetColorTexture(0, 0, 0, 0.8)
		cc.icon = cc:CreateTexture(nil, "ARTWORK")
		cc.icon:SetAllPoints()
		cc.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		cc.cooldown = CreateFrame("Cooldown", nil, cc, "CooldownFrameTemplate")
		cc.cooldown:SetAllPoints()
		if cc.cooldown.SetHideCountdownNumbers then
			cc.cooldown:SetHideCountdownNumbers(true)
		end
		-- (Its own frame, above the cooldown's swipe.)
		local front = CreateFrame("Frame", nil, cc)
		front:SetAllPoints()
		front:SetFrameLevel(cc.cooldown:GetFrameLevel() + 2)
		cc.time = front:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		cc.time:SetPoint("CENTER", 0, 0)
		ns.SetOnUpdate(cc, CCTick)
		cc:Hide()
		overlay.cc = cc
		overlays[plate] = overlay
		return overlay
	end

	-- The crowd control icon on a duelist's overlay, as their debuffs are now
	-- (none once the duel's over).
	local function ShowCC(plate, overlay)
		local cc, info = overlay.cc, overlay.info
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local aura = info and not info.pair.endedAt and unit and ns.Setting("duelCC") and duels.HeldBy(unit)
		if not aura then
			cc:Hide()
			return
		end
		local icon = aura.icon
		if not (Known(icon) and icon) then
			local ok, art = pcall(GetSpellIcon, CCNames()[aura.name])
			icon = ok and Known(art) and art or nil
		end
		cc.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		local duration, ends = aura.duration, aura.expirationTime
		if Known(duration) and Known(ends) and type(duration) == "number" and type(ends) == "number"
			and duration > 0 and ends > 0 then
			if cc.ends ~= ends then
				cc.cooldown:SetCooldown(ends - duration, duration)
			end
			cc.ends = ends
			cc.cooldown:Show()
		else
			cc.ends = nil
			cc.cooldown:Hide()
			cc.time:SetText("")
		end
		cc.wait = 0
		cc:Show()
	end

	-- A duelist's badge once their duel's over: "won" or "lost" (the line
	-- named them), else nil (their class). (Duel Vision page's preview too.)
	local function DuelResult(pair, name)
		if pair.endedAt and name and name == pair.winner then return "won" end
		if pair.endedAt and name and name == pair.loser then return "lost" end
		return nil
	end

	local function ShowOverlay(plate, info)
		local overlay = Overlay(plate)
		if not overlay then
			return
		end
		local pair = info.pair
		local r, g, b = unpack(COLORS[pair.color] or COLORS[1])
		for _, edge in ipairs(overlay.edges) do
			edge:SetVertexColor(r, g, b)
		end
		local badge, text = overlay.badge, overlay.result
		local result = DuelResult(pair, info.name)
		if result == "won" then
			badge:SetSize(LOOK.result, LOOK.result)
			badge:SetTexture(LOOK.won)
			badge:SetTexCoord(0, 1, 0, 1)
			badge:SetDesaturated(false)
			badge:SetVertexColor(1, 1, 1)
			text:SetText(L["Won"])
			text:SetTextColor(unpack(LOOK.wonColor))
		elseif result == "lost" then
			badge:SetSize(LOOK.result, LOOK.result)
			badge:SetTexture(LOOK.lost)
			badge:SetTexCoord(0, 1, 0, 1)
			badge:SetDesaturated(false)
			badge:SetVertexColor(1, 1, 1)
			text:SetText(pair.fled and L["Fled"] or L["Lost"])
			text:SetTextColor(unpack(LOOK.lostColor))
		else
			-- The player's class icon (kept once read, for a plate that's lost
			-- its unit); the crossed swords from the player frame's combat icon,
			-- in the duel's colour, if the class can't be read.
			if not info.class then
				local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
				local class
				if unit then
					class = select(2, UnitClass(unit))
				end
				info.class = Known(class) and type(class) == "string" and class or nil
			end
			local coords = CLASS_ICON_TCOORDS and info.class and CLASS_ICON_TCOORDS[info.class]
			if coords then
				badge:SetSize(LOOK.badge, LOOK.badge)
				badge:SetTexture(LOOK.classes)
				badge:SetTexCoord(unpack(coords))
				badge:SetDesaturated(false)
				badge:SetVertexColor(1, 1, 1)
			else
				-- (The swords fill little of their square: drawn larger to match.)
				badge:SetSize(40, 40)
				badge:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
				badge:SetTexCoord(0.55, 0.95, 0.04, 0.445)
				badge:SetDesaturated(true)
				badge:SetVertexColor(r, g, b)
			end
			text:SetText("")
		end
		overlay.info = info
		overlay:Show()
		overlay.border:Show()
		if overlay.instants and (pair.endedAt or not ns.Setting("duelInstants")) then
			overlay.instants:Clear()
		end
		ShowCC(plate, overlay)
		ns.RefreshPlateLook(plate) -- (the Plate parts class icon gives way to the badge)
	end

	-- A duelist's debuffs changing: their crowd control icon at once, not at
	-- the next scan. Only listened to while a duel is shown.
	local auraWatcher = CreateFrame("Frame")
	auraWatcher:SetScript("OnEvent", function(_, _, unit)
		if not (Known(unit) and type(unit) == "string" and unit:find("^nameplate")) then
			return
		end
		local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
		local overlay = ok and plate and overlays[plate]
		if overlay and overlay.info then
			ShowCC(plate, overlay)
		end
	end)
	local function WatchAuras(on)
		if on ~= (auraWatcher.on or false) then
			auraWatcher.on = on
			if on then
				auraWatcher:RegisterEvent("UNIT_AURA")
			else
				auraWatcher:UnregisterEvent("UNIT_AURA")
			end
		end
	end

	-- Instant spells a duelist uses (Duel Vision's Instant spells tick): the
	-- game's cast bar shows spells with a cast time, these never reach it. A
	-- row of icons right of the plate's health bar, the newest nearest it with
	-- its name above, each fading after a few seconds. Made on the first one.
	-- (InstantAlpha, INSTANT_LIFE, INSTANT_MAX: its rules, for the Duel Vision
	-- page's preview below.)
	local InstantAlpha, INSTANT_LIFE, INSTANT_MAX
	do
		local SIZE, MAX = LOOK.instant, 3
		-- Each icon's life, as a running-out buff's: in over IN, then blinking
		-- the rest of the way (down to 0.7 and back, every PERIOD, as the game's
		-- buff flash), fading away over its last OUT.
		local LIFE, IN, PERIOD, OUT, LOW = 4.5, 0.15, 0.6, 0.4, 0.7
		local BLINK = LIFE - IN
		-- Auto attack, Auto Shot and wand Shoot: not worth an icon.
		local IGNORE = { [6603] = true, [75] = true, [5019] = true }

		local function Alpha(age)
			local left = LIFE - age
			if age < IN then
				return age / IN
			end
			local wave = (1 + LOW) / 2 + (1 - LOW) / 2 * math.cos(2 * math.pi * (BLINK - left) / PERIOD)
			return wave * math.min(left / OUT, 1)
		end
		InstantAlpha, INSTANT_LIFE, INSTANT_MAX = Alpha, LIFE, MAX

		local function Render(row)
			local now, any = GetTime(), false
			for i, slot in ipairs(row.slots) do
				local entry = row.recent[i]
				local left = entry and (LIFE - (now - entry.at))
				if left and left > 0 then
					slot:SetAlpha(Alpha(now - entry.at))
					slot:Show()
					any = true
				else
					slot:Hide()
				end
			end
			local newest = row.recent[1]
			if newest and row.slots[1]:IsShown() and ns.Setting("duelInstantNames") then
				row.name:SetAlpha(row.slots[1]:GetAlpha())
				row.name:Show()
			else
				row.name:Hide()
			end
			if not any then
				wipe(row.recent)
				row:Hide()
			end
		end

		-- Where the row starts: past the level box when the plate shows one
		-- (Forever's sits right of the bar), else right of the bar's border.
		local function Place(row, overlay, plate)
			local level = plate.UnitFrame and plate.UnitFrame.PlayerLevelDiffFrame
			local okShown, shown = pcall(function() return level and level:IsVisible() end)
			local okAlpha, alpha = pcall(function() return level and level:GetAlpha() end)
			local after = okShown and Known(shown) and shown and okAlpha and Known(alpha)
				and type(alpha) == "number" and alpha > 0.05 and level or nil
			if row.after ~= (after or overlay) then
				row.after = after or overlay
				row:ClearAllPoints()
				row:SetPoint("LEFT", row.after, "RIGHT", after and 4 or 2, 0)
			end
		end

		local function Row(overlay)
			if overlay.instants then
				return overlay.instants
			end
			local row = CreateFrame("Frame", nil, overlay)
			row:SetSize(1, SIZE)
			row:SetPoint("LEFT", overlay, "RIGHT", 2, 0)
			row.after = overlay
			row.recent, row.slots = {}, {}
			for i = 1, MAX do
				local slot = CreateFrame("Frame", nil, row)
				slot:SetSize(SIZE, SIZE)
				if i == 1 then
					slot:SetPoint("LEFT", row, "LEFT", 0, 0)
				else
					slot:SetPoint("LEFT", row.slots[i - 1], "RIGHT", 2, 0)
				end
				local back = slot:CreateTexture(nil, "BACKGROUND")
				back:SetPoint("TOPLEFT", -1, 1)
				back:SetPoint("BOTTOMRIGHT", 1, -1)
				back:SetColorTexture(0, 0, 0, 0.8)
				slot.icon = slot:CreateTexture(nil, "ARTWORK")
				slot.icon:SetAllPoints()
				slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				slot:Hide()
				row.slots[i] = slot
			end
			row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			row.name:SetPoint("BOTTOMLEFT", row.slots[1], "TOPLEFT", 0, 2)
			row.name:SetWordWrap(false)
			function row.Clear()
				wipe(row.recent)
				Render(row)
			end
			-- (Every frame while it shows, so the blink and fade are smooth.)
			ns.SetOnUpdate(row, Render)
			row:Hide()
			overlay.instants = row
			return row
		end

		-- A spell (its id, maybe secret) a duelist's plate's player just used.
		function AddInstant(plate, spellId)
			local overlay = plate and overlays[plate]
			local info = overlay and overlay.info
			if not (info and not info.pair.endedAt and ns.Setting("duelInstants")) then
				return
			end
			local known = Known(spellId) and type(spellId) == "number"
			if known and IGNORE[spellId] then
				return
			end
			local row, now = Row(overlay), GetTime()
			Place(row, overlay, plate)
			local newest = row.recent[1]
			if known and newest and newest.id == spellId and now - newest.at < 0.3 then
				return -- (the same one twice)
			end
			local okIcon, icon = pcall(GetSpellIcon, spellId)
			if not okIcon or type(icon) == "nil" then
				return -- (a hidden spell with no icon)
			end
			local okName, name = pcall(GetSpellName, spellId)
			table.insert(row.recent, 1, { id = known and spellId or nil, at = now })
			row.recent[MAX + 1] = nil
			-- Each slot's icon moves along with its spell.
			for i = MAX, 2, -1 do
				local from, to = row.slots[i - 1], row.slots[i]
				if row.recent[i] then
					to.icon:SetTexture(from.icon:GetTexture())
				end
			end
			if not pcall(row.slots[1].icon.SetTexture, row.slots[1].icon, icon) then
				row.slots[1].icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			end
			if not (okName and type(name) ~= "nil" and pcall(row.name.SetText, row.name, name)) then
				row.name:SetText("")
			end
			row:Show()
			Render(row)
		end

		-- Which spells were instant: a SUCCEEDED with no cast or channel going
		-- (a cast's own SUCCEEDED comes by its START and STOP). Decided a frame
		-- later, so a channel's START landing just after its SUCCEEDED counts.
		local busy, stopped, pending = {}, {}, {}
		local castWatcher = CreateFrame("Frame")
		castWatcher:Hide()
		castWatcher:SetScript("OnEvent", function(self, event, unit, _, spellId)
			if not (Known(unit) and type(unit) == "string" and unit:find("^nameplate")) then
				return
			end
			local now = GetTime()
			if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START"
				or event == "UNIT_SPELLCAST_EMPOWER_START" then
				busy[unit] = now
			elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
				pending[#pending + 1] = { unit = unit, spellId = spellId, at = now }
				self:Show()
			elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
				busy[unit] = nil -- (a failed instant press says FAILED: no STOP to wait for)
			else
				busy[unit], stopped[unit] = nil, now
			end
		end)
		ns.SetOnUpdate(castWatcher, function(self)
			local now = GetTime()
			for _, p in ipairs(pending) do
				local unit = p.unit
				local casting = (busy[unit] and now - busy[unit] < 15)
					or (stopped[unit] and math.abs(stopped[unit] - p.at) < 0.15)
				if not casting then
					local ok, channel = pcall(UnitChannelInfo, unit)
					casting = ok and type(channel) ~= "nil"
				end
				if not casting then
					local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
					if ok and plate then
						AddInstant(plate, p.spellId)
					end
				end
			end
			wipe(pending)
			self:Hide()
		end)
		local EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_EMPOWER_START",
			"UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_EMPOWER_STOP",
			"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED" }
		-- Only listened to while a duel is shown.
		function duels.WatchCasts(on)
			if on ~= (castWatcher.on or false) then
				castWatcher.on = on
				for _, event in ipairs(EVENTS) do
					if on then
						pcall(castWatcher.RegisterEvent, castWatcher, event)
					else
						pcall(castWatcher.UnregisterEvent, castWatcher, event)
					end
				end
				if not on then
					wipe(busy)
					wipe(stopped)
					wipe(pending)
				end
			end
		end
	end

	-- The plates in Duel Vision's page's picture (Visions/DuelPage.lua): two
	-- made-up duels at once, the near one across the middle, a smaller one
	-- behind it that ends first, drawn as ShowOverlay dresses a duelist's
	-- (the duel's colored border, the class badge, the crowd control icon left
	-- of it, the instant spells right of the bar), each part by its setting, then
	-- the winner's crown and the loser's cross (or Fled) for RESULT_TIME. Its
	-- rules are the real ones: DuelResult, ShowCC's
	-- (duelCC, none once it's over), AddInstant's and Render's (duelInstants,
	-- the last INSTANT_MAX, InstantAlpha over INSTANT_LIFE, the newest's name
	-- with duelInstantNames, none once it's over), CCTick's time left. Plain
	-- frames for the plates (the game's own would need a unit). Every frame
	-- worked out from the scene's time alone. Cost: drawn once a change; every
	-- frame only while its eye plays, a few dozen setters, nothing made (the
	-- time left by SetFormattedText).
	do
		local OVER, CC_FROM, CC_FOR = 8.6, 4, 3
		-- (STILL: the moment it stands at, every part on show, the far duel just won. OUT: the near one fades, and the
		-- eye's play ends with it: 3 seconds of its result are enough here.)
		local STILL, OUT = 5, OVER + 3
		local CC_SPELL, CC_ICON = 118, "Interface\\Icons\\Spell_Nature_Polymorph"
		-- (Two duels at once, as the real one shows them: each its own color, ending
		-- on its own. The second ends first, so it's over while the first goes on.)
		local DUELS = {
			{ over = OVER, color = 1, winner = "Varian", loser = "Jaina", flees = true },
			{ over = 4.4, color = 2, winner = "Sylvanas", loser = "Thrall" },
		}
		-- (x, y: a bar's top left from the picture's, before its scale. In a duel, the
		-- left one's three instants end before the right one's badge.)
		local SIDES = {
			{ duel = 1, x = 70, y = -128, scale = 1, name = "Varian", class = "WARRIOR",
				health = { { 0, 1 }, { 2.6, 1 }, { 3.6, 0.64 }, { 5.8, 0.64 }, { 6.4, 0.52 } },
				instants = { { 1.8, 100, "Interface\\Icons\\Ability_Warrior_Charge" },
					{ 3.0, 1715, "Interface\\Icons\\Ability_ShockWave" },
					{ 7.3, 12294, "Interface\\Icons\\Ability_Warrior_SavageBlow" } } },
			{ duel = 1, x = 324, y = -128, scale = 1, name = "Jaina", class = "MAGE",
				health = { { 0, 1 }, { 1.9, 1 }, { 3.3, 0.7 }, { 7.3, 0.7 }, { 8.5, 0.04 } },
				instants = { { 2.6, 122, "Interface\\Icons\\Spell_Frost_FrostNova" },
					{ 3.5, 1953, "Interface\\Icons\\Spell_Arcane_Blink" },
					{ 6.0, 2136, "Interface\\Icons\\Spell_Fire_Fireball" } } },
			{ duel = 2, x = 180, y = -62, scale = 0.72, name = "Thrall", class = "SHAMAN",
				health = { { 0, 0.8 }, { 1.4, 0.8 }, { 2.4, 0.42 }, { 3.4, 0.3 }, { 4.3, 0.03 } },
				instants = { { 0.8, 8042, "Interface\\Icons\\Spell_Nature_EarthShock" },
					{ 2.6, 8056, "Interface\\Icons\\Spell_Frost_FrostShock" },
					{ 3.5, 8050, "Interface\\Icons\\Spell_Fire_FlameShock" } } },
			{ duel = 2, x = 440, y = -62, scale = 0.72, name = "Sylvanas", class = "HUNTER",
				health = { { 0, 0.9 }, { 1.2, 0.9 }, { 2.2, 0.74 }, { 3.0, 0.74 }, { 3.6, 0.6 } },
				instants = { { 1.4, 5116, "Interface\\Icons\\Spell_Frost_Stun" },
					{ 2.8, 781, "Interface\\Icons\\Ability_Rogue_Feint" },
					{ 4.1, 3044, "Interface\\Icons\\Ability_ImpalingBolt" } } },
		}
		local CC_VICTIM = 1 -- (Varian polymorphed)
		local BAR_W, BAR_H = 130, 12
		local function HealthAt(keys, t)
			for i = #keys, 2, -1 do
				local a, b = keys[i - 1], keys[i]
				if t >= a[1] then
					if t >= b[1] then return b[2] end
					return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
				end
			end
			return keys[1][2]
		end
		-- (Fire Blast, Flame Shock, Frost Shock, Arcane Shot: retail's are others.)
		local RETAIL_ID = { [2136] = 108853, [8050] = 188389, [8056] = 196840, [3044] = 185358 }
		local function Art(id, fallback)
			local okName, name = pcall(GetSpellName, id)
			if not (okName and name) and RETAIL_ID[id] then
				id = RETAIL_ID[id]
				okName, name = pcall(GetSpellName, id)
			end
			local okIcon, icon = pcall(GetSpellIcon, id)
			return okName and type(name) == "string" and name or "", okIcon and icon or fallback
		end

		-- parent: the picture's own frame. The plates' frame: .Draw(t) (nil: still) and .Seconds(), a play's length.
		function ns.MakeDuelPlates(parent)
			local plates = {}
			local duelPairs = {}
			for d, duel in ipairs(DUELS) do
				duelPairs[d] ={ color = duel.color, winner = duel.winner, loser = duel.loser }
			end
			local WORDS = { won = L["Won"], lost = L["Lost"], fled = L["Fled"] }
			local p = CreateFrame("Frame", nil, parent)
			p:SetAllPoints()
			function p.Seconds() return OUT + math.max(ns.FadeOutTime(), 0.05) end
			local was, fled = nil, true
			p.Draw = function(time, isFled)
					local set, t, still = ns.GetDB(), time or STILL, time == nil
					if isFled ~= nil then
						fled = isFled
					elseif time and (not was or time < was) then
						fled = not fled -- (every other play ends with Jaina fleeing)
					end
					was = time
					local fadeIn = still and 1 or math.min(t / math.max(ns.FadeInTime(), 0.05), 1)
					local fadeOut = math.max(ns.FadeOutTime(), 0.05)
					for i, side in ipairs(SIDES) do
						local plate, duel, pair = plates[i], DUELS[side.duel], duelPairs[side.duel]
						local over = t >= duel.over
						pair.endedAt, pair.fled = over and 1 or nil, duel.flees and fled
						-- (In over the game's fade-in time, out over its fade-out once its duel's
						-- result's shown, or the play's about to end.)
						local alpha, outAt = fadeIn, math.min(duel.over + RESULT_TIME, OUT)
						if t > outAt then alpha = math.max(0, 1 - (t - outAt) / fadeOut) end
						plate:SetAlpha(alpha)
						plate.health:SetValue(HealthAt(side.health, t))
						local result = DuelResult(pair, side.name) or "class"
						if result == "lost" and pair.fled then result = "fled" end
						if plate.state ~= result then
							plate.state = result
							local badge = plate.badge
							if result == "class" then
								local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[side.class]
								badge:SetSize(LOOK.badge, LOOK.badge)
								badge:SetTexture(LOOK.classes)
								if coords then badge:SetTexCoord(unpack(coords)) end
								plate.result:SetText("")
							else
								badge:SetSize(LOOK.result, LOOK.result)
								badge:SetTexture(result == "won" and LOOK.won or LOOK.lost)
								badge:SetTexCoord(0, 1, 0, 1)
								plate.result:SetText(WORDS[result])
								local color = result == "won" and LOOK.wonColor or LOOK.lostColor
								plate.result:SetTextColor(color[1], color[2], color[3])
							end
						end
						-- Crowd control (ShowCC: with its tick, not once it's over; CCTick's time left).
						local cc = plate.cc
						local left = i == CC_VICTIM and CC_FROM + CC_FOR - t
						if set.duelCC and not over and left and t >= CC_FROM and left > 0 then
							local start = GetTime() - (t - CC_FROM)
							if still or cc.still or not cc.start or math.abs(cc.start - start) > 0.05 then
								cc.start = start
								if cc.still and cc.cooldown.Resume then cc.cooldown:Resume() end
								cc.cooldown:SetCooldown(start, CC_FOR)
								if still and cc.cooldown.Pause then cc.cooldown:Pause() end
								cc.still = still
							end
							cc.left = left
							cc.time:SetFormattedText(left >= 10 and "%d" or "%.1f", left)
							cc:Show()
						elseif cc:IsShown() then
							cc.start, cc.left = nil, nil
							cc:Hide()
						end
						-- Instants (AddInstant and Render): the last INSTANT_MAX used, newest
						-- nearest the bar, each while its life lasts; none off or once it's over.
						local slot = 0
						if set.duelInstants and not over then
							for n = #side.instants, 1, -1 do
								local age = t - side.instants[n][1]
								if age >= 0 then
									slot = slot + 1
									if slot > INSTANT_MAX then break end
									local each = plate.slots[slot]
									if INSTANT_LIFE - age > 0 then
										if each.n ~= n then
											each.n = n
											each.icon:SetTexture(plate.art[n].icon)
										end
										each:SetAlpha(still and 1 or InstantAlpha(age))
										each:Show()
										if slot == 1 and plate.spellN ~= n then
											plate.spellN = n
											plate.spell:SetText(plate.art[n].name)
										end
									else
										each.n = nil
										each:Hide()
									end
								end
							end
						end
						for s = math.min(slot, INSTANT_MAX) + 1, INSTANT_MAX do
							plate.slots[s].n = nil
							plate.slots[s]:Hide()
						end
						local first = plate.slots[1]
						if first:IsShown() and set.duelInstantNames then
							plate.spell:SetAlpha(first:GetAlpha())
							plate.spell:Show()
						else
							plate.spell:Hide()
						end
					end
			end
			for i, side in ipairs(SIDES) do
				local plate = CreateFrame("Frame", nil, p)
				plate:SetSize(BAR_W, BAR_H)
				plate:SetScale(side.scale)
				plate:SetPoint("TOPLEFT", p, "TOPLEFT", side.x, side.y)
				local r, g, b = unpack(COLORS[DUELS[side.duel].color])
				plate.name = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				plate.name:SetPoint("BOTTOM", plate, "TOP", 0, 4)
				plate.name:SetText(L[side.name])
				plate.name:SetTextColor(1, 1, 1)
				local ground = plate:CreateTexture(nil, "BACKGROUND")
				ground:SetAllPoints()
				ground:SetColorTexture(0, 0, 0, 0.7)
				plate.health = CreateFrame("StatusBar", nil, plate)
				plate.health:SetAllPoints()
				plate.health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
				plate.health:SetMinMaxValues(0, 1)
				local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[side.class]
				plate.health:SetStatusBarColor(color and color.r or 0, color and color.g or 0.8, color and color.b or 0)
				-- (As Overlay: the border round the bar, the badge left of it, the
				-- result under it, the crowd control left of the badge.)
				local overlay = CreateFrame("Frame", nil, plate)
				overlay:SetPoint("TOPLEFT", -2, 2)
				overlay:SetPoint("BOTTOMRIGHT", 2, -2)
				overlay:SetFrameLevel(plate.health:GetFrameLevel() + 5)
				for _, edge in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
					local line = overlay:CreateTexture(nil, "OVERLAY")
					line:SetColorTexture(1, 1, 1)
					line:SetVertexColor(r, g, b)
					if edge == "TOP" or edge == "BOTTOM" then
						line:SetPoint(edge .. "LEFT")
						line:SetPoint(edge .. "RIGHT")
						line:SetHeight(2)
					else
						line:SetPoint("TOP" .. edge)
						line:SetPoint("BOTTOM" .. edge)
						line:SetWidth(2)
					end
				end
				plate.badge = overlay:CreateTexture(nil, "OVERLAY")
				plate.badge:SetPoint("RIGHT", overlay, "LEFT", -1, 0)
				plate.result = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				plate.result:SetPoint("TOP", overlay, "BOTTOM", 0, -1)
				local cc = CreateFrame("Frame", nil, overlay)
				cc:SetSize(LOOK.ccSize, LOOK.ccSize)
				cc:SetPoint("RIGHT", overlay, "LEFT", -1 - LOOK.badge - 2, 0)
				local back = cc:CreateTexture(nil, "BACKGROUND")
				back:SetPoint("TOPLEFT", -1, 1)
				back:SetPoint("BOTTOMRIGHT", 1, -1)
				back:SetColorTexture(0, 0, 0, 0.8)
				cc.icon = cc:CreateTexture(nil, "ARTWORK")
				cc.icon:SetAllPoints()
				cc.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				cc.icon:SetTexture(select(2, Art(CC_SPELL, CC_ICON)) or CC_ICON)
				cc.cooldown = CreateFrame("Cooldown", nil, cc, "CooldownFrameTemplate")
				cc.cooldown:SetAllPoints()
				if cc.cooldown.SetHideCountdownNumbers then cc.cooldown:SetHideCountdownNumbers(true) end
				local front = CreateFrame("Frame", nil, cc)
				front:SetAllPoints()
				front:SetFrameLevel(cc.cooldown:GetFrameLevel() + 2)
				cc.time = front:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
				cc.time:SetPoint("CENTER", 0, 0)
				cc:Hide()
				plate.cc = cc
				-- (As Row: the instants right of the border, the newest's name above it.)
				local row = CreateFrame("Frame", nil, overlay)
				row:SetSize(INSTANT_MAX * (LOOK.instant + 2), LOOK.instant)
				row:SetPoint("LEFT", overlay, "RIGHT", 2, 0)
				plate.slots = {}
				for s = 1, INSTANT_MAX do
					local slot = CreateFrame("Frame", nil, row)
					slot:SetSize(LOOK.instant, LOOK.instant)
					slot:SetPoint("LEFT", s == 1 and row or plate.slots[s - 1], s == 1 and "LEFT" or "RIGHT", s == 1 and 0 or 2, 0)
					local sb = slot:CreateTexture(nil, "BACKGROUND")
					sb:SetPoint("TOPLEFT", -1, 1)
					sb:SetPoint("BOTTOMRIGHT", 1, -1)
					sb:SetColorTexture(0, 0, 0, 0.8)
					slot.icon = slot:CreateTexture(nil, "ARTWORK")
					slot.icon:SetAllPoints()
					slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
					slot:Hide()
					plate.slots[s] = slot
				end
				plate.spell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				plate.spell:SetPoint("BOTTOMLEFT", plate.slots[1], "TOPLEFT", 0, 2)
				plate.spell:SetWordWrap(false)
				plate.spell:SetWidth(row:GetWidth() + 18) -- (a long one, as in some languages, cut before the next plate)
				plate.spell:SetJustifyH("LEFT")
				plate.art = {}
				for n, each in ipairs(side.instants) do
					local name, icon = Art(each[2], each[3])
					plate.art[n] = { name = name, icon = icon }
				end
				plates[i] = plate
			end

			p.plates = plates
			-- (The tests', Tools/offline/duelpage.lua.) A plate as drawn: its badge ("class", "won", "lost" or "fled"), result
			-- text, crowd control time left (nil: none), instants shown, spell name shown.
			function p:Plate(i)
				local plate, shown = plates[i], 0
				for _, slot in ipairs(plate.slots) do
					if slot:IsShown() then shown = shown + 1 end
				end
				return plate.state, plate.result:GetText(), plate.cc:IsShown() and plate.cc.left or nil, shown,
					plate.spell:IsShown(), plate:GetAlpha()
			end
			return p
		end
	end

	-- Whether a plate has a duel's border and badge on it.
	function ns.DuelBadgeShown(plate)
		local overlay = overlays[plate]
		return overlay ~= nil and overlay.info ~= nil
	end

	-- A plate given a new unit (or let go of): its duel and its border go.
	function duels.Forget(plate)
		duels.keyOf[plate], duels.shown[plate] = nil, nil
		local overlay = overlays[plate]
		if overlay then
			overlay.info = nil
			overlay:Hide()
			overlay.border:Hide()
			if overlay.instants then
				overlay.instants:Clear()
			end
			ns.RefreshPlateLook(plate)
		end
	end

	-- A plate just given to a duelist (as the player comes back into view):
	-- their border, at once, and their plate where it was.
	function duels.Attach(plate, unit)
		-- (The name only while a duel's info is kept: each plate coming read it
		-- for nothing in a city, /perf 2026-12-06.)
		if not (duels.watching and next(duels.infoByName)) and not (ns.perfOld and ns.perfOld.plateReads) then return end
		local name = unit and ns.UnitNameKey(unit)
		local info = name and duels.watching and duels.infoByName[name]
		if info then
			duels.shown[plate], duels.keyOf[plate] = info, name
			ShowOverlay(plate, info)
		end
	end

	function duels.Level(plate)
		local key = plate and duels.keyOf[plate]
		return key and duels.levels[key] or 0
	end

	function duels.Clear()
		for plate in pairs(overlays) do
			duels.Forget(plate)
		end
		wipe(duels.levels)
		wipe(duels.keyOf)
		wipe(duels.shown)
		wipe(duels.infoByName)
		wipe(duels.pairs)
	end

	-- Moves the duelists' plates' fades on; true while any of them is moving.
	function duels.Update(elapsed)
		local now = GetTime()
		if duels.test and now >= duels.test.stopAt then
			ns.ToggleDuelTest()
		end
		duels.watching = duels.on and NotWatchingWhy() == nil
		for key, pair in pairs(duels.pairs) do
			if (pair.endedAt and now - pair.endedAt >= RESULT_TIME)
				or (not pair.endedAt and now - (pair.seen or 0) >= LOST_TIME) then
				duels.pairs[key] = nil
			end
		end
		for name, at in pairs(duels.ended) do
			if now - at >= ENDED_COOLDOWN then
				duels.ended[name] = nil
			end
		end
		if not duels.watching then
			wipe(duels.shown)
			wipe(duels.infoByName)
		elseif now >= duels.scanAt then
			duels.scanAt = now + SCAN_EVERY
			duels.shown = duels.Scan()
			wipe(duels.infoByName)
			for plate, info in pairs(duels.shown) do
				duels.keyOf[plate] = info.name or plate
				if info.name then
					duels.infoByName[info.name] = info
				end
				ShowOverlay(plate, info)
			end
		end
		-- (Since the tick's second half runs on changes (2026-12-07): its next
		-- scan asked for while watching, or a pair or cooldown still to run
		-- out. No event: proven by the API docs, DuelInfoDocumentation's five
		-- DUEL_ events are all your own duel's, none says two others started;
		-- the scan reads the plates' names. Only with duel plates on.)
		-- (At its old pace: the scan came with a whole plates pass, which the
		-- plates' settled timer let through every 0.5 s, 2 s with the checks
		-- slowed (ns.plates.SettledWait). Asked at each scan's due time it
		-- made most whole passes on the retail minute, 2026-12-07.)
		if ns.RestAt then
			local wait = math.max(SCAN_EVERY, ns.plates.SettledWait())
			local soon = duels.watching and math.max(duels.scanAt, now + wait)
				or ((next(duels.pairs) or next(duels.ended)) and now + wait) or nil
			ns.RestAt(soon, "plates: duel scan")
		end
		WatchAuras(duels.watching and next(duels.shown) ~= nil and ns.Setting("duelCC") or false)
		duels.WatchCasts(duels.watching and next(duels.shown) ~= nil and ns.Setting("duelInstants") or false)
		local moving = false
		local wanted = {}
		for plate in pairs(duels.shown) do
			local key = duels.keyOf[plate]
			wanted[key] = true
			duels.levels[key] = duels.levels[key] or 0
		end
		-- Both players of a duel still going stay held up with their plates
		-- gone (off screen, behind the camera), so a plate given back shows at
		-- once rather than fading in again.
		if duels.watching then
			for _, pair in pairs(duels.pairs) do
				for _, name in ipairs(pair.names) do
					if duels.levels[name] then
						wanted[name] = true
						duels.infoByName[name] = duels.infoByName[name] or { pair = pair, name = name }
					end
				end
			end
		end
		for key, level in pairs(duels.levels) do
			local target = wanted[key] and 1 or 0
			if level ~= target then
				duels.levels[key] = ns.Approach(level, target, elapsed,
					target > level and ns.FadeInTime() or ns.FadeOutTime())
				moving = true
			elseif target == 0 then
				duels.levels[key] = nil
			end
		end
		-- (Borders stay as they last were while a plate fades out.)
		for plate, overlay in pairs(overlays) do
			if overlay.info and not duels.shown[plate] and duels.Level(plate) <= 0 then
				duels.Forget(plate)
			end
		end
		return moving
	end
end

-- Any kind kept up in cinematic mode keeps the plates switched on.
local function AnyPlatesKeptCinematic()
	if duels.on or next(duels.levels) then
		return true
	end
	for row, level in pairs(unitRowLevel) do
		if level > 0 or UnitRowActive(row) then
			return true
		end
	end
	for _, kind in ipairs(ns.PLATE_KINDS) do
		if KeptHere(kind) or (keptLevel[kind] or 0) > 0 then
			return true
		end
	end
	return false
end

-- Which kind your target is (the rules' words for your target: see
-- ns.RuleFacts), players and NPCs apart: Enemy (those you can attack), Neutral (NPCs the game calls neutral,
-- and the other faction's players you can't attack) or Friendly (the rest,
-- and the dead). nil when the game won't say.
-- corpse: a dead one by what it was alive (the words hostile and neutral, ns.SetKindAtoms).
local function TargetRow(unit, corpse)
	local who = Ask(UnitIsPlayer, unit) and "Player" or "NPC"
	if not corpse and Ask(UnitIsDeadOrGhost, unit) then
		return "MyFriendly" .. who .. "Target"
	end
	local enemy = ns.IsEnemyUnit(unit)
	if corpse and enemy == false and who == "NPC" then
		-- (Whether the game still calls a corpse attackable isn't proven: how it feels about you, too.)
		local ok, reaction = pcall(UnitReaction, unit, "player")
		enemy = ok and Known(reaction) and type(reaction) == "number" and reaction <= 4
	end
	if enemy == nil then
		return nil
	end
	if not enemy then
		return "MyFriendly" .. who .. "Target"
	end
	local neutral
	if who == "Player" then
		neutral = not Ask(UnitCanAttack, "player", unit)
	else
		local ok, reaction = pcall(UnitReaction, unit, "player")
		neutral = ok and Known(reaction) and reaction == 4
	end
	return (neutral and "MyNeutral" or "MyEnemy") .. who .. "Target"
end

-- Which kind a unit is as your target ("TargetEnemyPlayer"...: the rules'
-- enemyplayer and the rest, see ns.RuleFacts), or nil. corpse: a dead one by what it was.
function ns.TargetNameRow(unit, corpse)
	local row = Ask(UnitExists, unit) and TargetRow(unit, corpse)
	return row and "Target" .. row:match("^My(.-)Target$") or nil
end

-- Whether your target's plate shows now (the Target section's Nameplates
-- row, YourTarget: its rule names kinds), whatever its kind's row says.
-- (Held back for a target your own game settings show no plate for, its
-- side's tab respecting them: by its kind, or the side it's on while the game won't say.)
local TARGET_SIDE = { MyEnemyPlayerTarget = "Enemies", MyNeutralPlayerTarget = "Enemies", MyEnemyNPCTarget = "EnemyNPCs",
	MyNeutralNPCTarget = "NeutralNPCs", MyFriendlyPlayerTarget = "Friends", MyFriendlyNPCTarget = "FriendlyNPCs" }
local function AlwaysShownTarget(unit)
	local row = TargetRow(unit)
	if row == nil or not UnitRowWanted("YourTarget") then return false end
	return not ns.follow.HoldsTarget(PlateKind(unit) or TARGET_SIDE[row], InCombatLockdown() or ns.FightLingering())
end

local function TargetKeptUp()
	return ns.HasTarget() and AlwaysShownTarget("target") -- (not one dropped at takeoff)
end

-- Kept raid markers (see KeepRaidMarker) need their plates switched on: in a
-- group, where markers are used, or while your target has one.
local function MarkersKeptUp()
	if not UnitRowWanted("PartMarker") then
		return false
	end
	if ns.InGroup() then
		return true
	end
	local ok, index = pcall(GetRaidTargetIndex, "target")
	if ok and Known(index) then
		return index ~= nil
	end
	-- (Secret on WoW Forever: the target's plate's marker says.)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	return plate ~= nil and plate.UnitFrame ~= nil and GameMarkerIcon(plate.UnitFrame) ~= nil
end

-- Friendly units' markers that fade with the plates (the Names grid's Raid
-- Marker row unticked) need
-- friendly players' plates switched on, kept invisible like the duel watch's: a friendly player with no plate has the
-- game draw its marker over their head itself, and nothing hides that one
-- (tested on WoW Forever; nor the one over your own head). Only where
-- markers are seen: in a group, or once you've marked something yourself.
-- Not in dungeons and raids: there the Friendly plates in dungeons and raids
-- choices switch the same settings, and the two put back each other's
-- saved values (tested: a delve companion's plate stayed up).
local function MarkersHiddenOverFriends()
	if not platesActive or placeSuffix == "Instances" then
		return false
	end
	-- (Nor with its tab off: markers as the game has them. Audit 2026-11-25)
	if UnitRowWanted("PartMarker") or ns.PlateTabOff("PartMarker") then
		return false
	end
	return ns.InGroup() or markerWatcher.solo or false
end

-- The always-shown target's plate fades in (at the UI's fade-in time) rather
-- than popping up, and
-- once it's no longer your target fades back down to where the other plates
-- are. Tracked by plate frame: `targetFade` is the current target's,
-- `leavingTargets` maps old targets' plates to their fade on the way out.
local targetFade = { plate = nil, level = 0, enemy = false }
local leavingTargets = {}
-- The other way round: in CineMode, your target's plate goes while Your
-- Target doesn't keep it up here, whatever its kind's row says (the
-- Target section's Nameplates row overrides the kinds' rows both ways). It fades
-- down, and back up if the row lets it again; a plate that stops being your
-- target is its kind's again at once. level: 1 untouched, 0 hidden.
local targetHidden = { plate = nil, level = 1 }

local function TargetHeldDown()
	if not (platesActive and ns.HasTarget()) then
		return false
	end
	-- (Dev/DuelTargetTest.lua: Your Target not keeping it up, whatever the row says.)
	if ns.testTargetHeldDown then
		return TargetRow("target") ~= nil
	end
	-- (The Target tab off: its kind's row decides, nothing held down. Audit 2026-11-25)
	return TargetRow("target") ~= nil and not UnitRowWanted("YourTarget") and not ns.PlateTabOff("YourTarget")
end

local function TargetFadeTime(fadeIn)
	return fadeIn and ns.FadeInTime() or ns.FadeOutTime()
end

-- Moves the target fades on by `elapsed`; true while any of them is moving.
local function UpdateTargetFade(elapsed)
	local plate
	if TargetKeptUp() and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
		plate = C_NamePlate.GetNamePlateForUnit("target")
	end
	if plate ~= targetFade.plate then
		if targetFade.plate and targetFade.level > 0 then
			leavingTargets[targetFade.plate] = { level = targetFade.level, enemy = targetFade.enemy }
		end
		-- Targeting a plate still on its way out carries on from there.
		local leaving = plate and leavingTargets[plate]
		targetFade.plate, targetFade.level = plate, leaving and leaving.level or 0
		if plate then
			leavingTargets[plate] = nil
		end
	end
	local moving = false
	if plate then
		targetFade.enemy = ns.IsEnemyUnit("target") or false
		if targetFade.level < 1 then
			targetFade.level = ns.Approach(targetFade.level, 1, elapsed, TargetFadeTime(true))
			moving = true
		end
	end
	for leavingPlate, fade in pairs(leavingTargets) do
		fade.level = ns.Approach(fade.level, 0, elapsed, TargetFadeTime(false))
		if fade.level <= 0 then
			leavingTargets[leavingPlate] = nil
		end
		moving = true
	end
	local targetPlate = ns.HasTarget() and C_NamePlate and C_NamePlate.GetNamePlateForUnit
		and C_NamePlate.GetNamePlateForUnit("target") or nil
	local heldPlate = targetPlate and TargetHeldDown() and targetPlate or nil
	if targetHidden.plate and targetHidden.plate ~= targetPlate then
		-- (No longer your target: its kind's again at once.)
		targetHidden.plate, targetHidden.level = nil, 1
		moving = true
	end
	if heldPlate and not targetHidden.plate then
		targetHidden.plate, targetHidden.level = heldPlate, 1
	end
	if targetHidden.plate then
		local goal = heldPlate == targetHidden.plate and 0 or 1
		if targetHidden.level ~= goal then
			targetHidden.level = ns.Approach(targetHidden.level, goal, elapsed, TargetFadeTime(goal == 1))
			moving = true
		elseif goal == 1 then
			targetHidden.plate = nil
		end
	end
	return ns.plates.UpdateHover(elapsed) or moving
end

-- The Target section's Mouseover row (YourMouseover, under Your target): the
-- unit under the mouse has its whole plate faded in (at the UI's fade-in
-- time) while the row is on here, whatever its kind's row says, and faded
-- back down once the mouse leaves it. The game has no event for the mouse
-- leaving a unit: a watcher looks while a plate is held up. (On ns.plates:
-- this file's main chunk is at Lua's 200 locals.)
ns.plates.hover = { plate = nil, level = 0, leaving = {} }
function ns.plates.HoverWanted()
	return ns.db.handlePlates and UnitRowWanted("YourMouseover") or false
end
-- The Mouseover names row's (YourMouseover in the Names groups): the same
-- watcher, the name alone. (nameLevel: its row's fade, see PlateAlphas.)
function ns.plates.HoverNameWanted()
	return (ns.db.handlePlates or ns.plates.alone) and (nameLevel.YourMouseover or 0) > 0 or false
end
-- How far the Mouseover nameplates row lifts a plate: only while that row is
-- on (the names row alone tracks the same plate for its name).
-- (Its level first: 0 on nearly every plate, so the row's check, run twice
-- per plate a pass, only where a plate is lifted.)
function ns.plates.HoverBodyLevel(plate)
	local level = ns.plates.HoverLevel(plate)
	return level > 0 and ns.plates.HoverWanted() and level or 0
end
-- The plate under the mouse now, for the rows (not your own).
function ns.plates.HoverPlate()
	-- (Paused while Inspect picks, as the frames' Mouseover is: pointing must not bring up what you ask about.)
	if ns.whyPicking or not ((ns.plates.HoverWanted() or ns.plates.HoverNameWanted()) and Ask(UnitExists, "mouseover"))
		or Ask(UnitIsUnit, "mouseover", "player") then
		return nil
	end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "mouseover")
	return ok and plate or nil
end
function ns.plates.HoverLevel(plate)
	local hover = ns.plates.hover
	if not plate then return 0 end
	if plate == hover.plate then return hover.level end
	return hover.leaving[plate] or 0
end
function ns.plates.HoverActive()
	return ns.plates.hover.plate ~= nil or next(ns.plates.hover.leaving) ~= nil
end
ns.plates.hoverWatch = CreateFrame("Frame")
ns.plates.hoverWatch:Hide()
do
	local at = 0
	ns.SetOnUpdate(ns.plates.hoverWatch, ns.Profiled("Plate mouseover watch", function(self)
		local now = GetTime()
		if now < at then return end
		at = now + 0.1
		if ns.plates.HoverPlate() ~= ns.plates.hover.plate then
			ns.plates.seen.at = nil -- (the next pass runs: the plate goes back down)
			self:Hide()
		end
	end))
end
function ns.plates.UpdateHover(elapsed)
	local hover = ns.plates.hover
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and ns.plates.HoverPlate() or nil
	-- (Its look redrawn as it starts fading down and once it's gone: Nameplate
	-- Style's Mouseover row keeps it through the fade, PlateParts' FittingRow.
	-- PlateParts' own mouse check could run before this, see the plate no
	-- longer under the mouse nor leaving, and give it the plain look for the
	-- whole fade: run 7, 2026-11-23.)
	local left
	if plate ~= hover.plate then
		if hover.plate and hover.level > 0 then
			hover.leaving[hover.plate] = hover.level
			left = hover.plate
		end
		-- (Back on a plate still on its way down: carries on from there.)
		hover.plate, hover.level = plate, plate and hover.leaving[plate] or 0
		if plate then hover.leaving[plate] = nil end
	end
	local moving = false
	if plate then
		ns.plates.hoverWatch:Show()
		if hover.level < 1 then
			hover.level = ns.Approach(hover.level, 1, elapsed, ns.FadeInTime())
			moving = true
		end
	end
	for leavingPlate, level in pairs(hover.leaving) do
		level = ns.Approach(level, 0, elapsed, ns.FadeOutTime())
		hover.leaving[leavingPlate] = level > 0 and level or nil
		if level <= 0 and ns.RefreshPlateLook then ns.RefreshPlateLook(leavingPlate) end
		moving = true
	end
	if left and ns.RefreshPlateLook then ns.RefreshPlateLook(left) end
	return moving
end

-- A plate just given to a new unit: whatever fade it had was its last unit's.
local function ForgetTargetFade(plate)
	leavingTargets[plate] = nil
	if targetFade.plate == plate then
		targetFade.plate, targetFade.level = nil, 0
	end
	if targetHidden.plate == plate then
		targetHidden.plate, targetHidden.level = nil, 1
	end
	local hover = ns.plates.hover
	if plate then hover.leaving[plate] = nil end
	if plate and hover.plate == plate then
		hover.plate, hover.level = nil, 0
	end
end

-- How far a plate is held up for being (or having just been) your target.
local function TargetPlateLevel(plate)
	if not plate then
		return 0
	end
	if plate == targetFade.plate then
		return targetFade.level
	end
	local leaving = leavingTargets[plate]
	return leaving and leaving.level or 0
end

-- Kinds hidden in cinematic fights (plateCombat<kind> off) come out of combat at 0 and
-- only rise again as far as the shared fade level lets them, rather than
-- jumping to it: it's still at 1 from the fight, so they'd flash up before
-- fading out again. kind -> highest alpha allowed (nil for no limit).
local combatCap = {}

-- Kinds shown in fights (plateCombat<kind> on) stay up for the Calm Timer (calmTime)
-- seconds after one in cinematic mode, then fade out at the fade-out speed
-- (unless kept up where you are).
local fightEndedAt = -math.huge
local fightWatcher = CreateFrame("Frame")
fightWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
fightWatcher:SetScript("OnEvent", function()
	fightEndedAt = GetTime()
end)
ns.OnCalmEnd(function(cut)
	fightEndedAt = math.min(fightEndedAt, cut)
	if ns.combatMusic then -- (Atmosphere/Music.lua: with Atmosphere loaded)
		ns.combatMusic.lastFightAt = math.min(ns.combatMusic.lastFightAt, cut)
	end
end)

local function FightLingering()
	return not InCombatLockdown() and GetTime() - fightEndedAt < (ns.db.calmTime or 0)
end
ns.FightLingering = FightLingering -- (names linger too)

local function AnyFightKinds()
	for _, kind in ipairs(ns.PLATE_KINDS) do
		if ShownInFights(kind) then
			return true
		end
	end
	return false
end

-- Whether some plates need an alpha other than the shared fade level.
local function PlatesFiltered()
	if next(combatCap) or targetHidden.plate then
		return true
	end
	-- (CineMode gone in a fight, its every-plate hold stuck on till the end:
	-- kinds held back stay hidden, KindLevel.)
	if not platesActive and FORCED_PLATE_CVARS.active then
		for _, kind in ipairs(ns.PLATE_KINDS) do
			if ns.follow.HoldsPlate(kind, true) then return true end
		end
	end
	if platesActive and InCombatLockdown() then
		for _, kind in ipairs(ns.PLATE_KINDS) do
			if not ShownInFights(kind) then
				return true
			end
		end
	end
	return ns.plates.level < 1
		and (AnyPlatesKeptCinematic() or TargetKeptUp() or next(leavingTargets) ~= nil or NamesOnPlates()
			or ns.plates.HoverActive())
end

local function IsTarget(unit)
	local ok, same = pcall(UnitIsUnit, unit, "target")
	return ok and Known(same) and same
end

-- A kind's level from its own rows and the fade, before the unit rows
-- (Enemies in, your pet...) lift a plate of it. Plates can't be
-- switched off in fights, only made invisible: 0 there for a kind not shown
-- in fights. (On ns.plates: this file's main chunk is at Lua's 200 locals.
-- The Enemies in yd fade asks it too: NearKindShown.)
function ns.plates.KindLevel(kind)
	-- (Names on their own: up or not as the game's options say, no fade.)
	if ns.plates.alone then return KeptHere(kind) and 1 or 0 end
	-- (Held back, its game option off: its plate is only up for our hold.)
	if FORCED_PLATE_CVARS.active and ns.follow.HoldsPlate(kind, true) and not ns.PlateTabOff(kind) then return 0 end
	if platesActive and InCombatLockdown() and not ShownInFights(kind) then
		return 0
	end
	return math.min(math.max(ns.plates.level, keptLevel[kind] or 0), combatCap[kind] or 1)
end

-- The plate's alpha from the Nameplates page's rows and the fade, before any
-- target fade lifts it.
-- A plate's kind and your own plate, asked once while PlateAlphas works one
-- plate out (it, PlateAlpha and KindAlpha asked them up to 4 and 2 times a
-- plate, ~180 game reads and 32 GetNamePlateForUnit a second walking a city
-- street, replay bench 2026-12-06). Kept for that call only: its unit, and
-- the frame it was asked in, so an error mid-call leaves nothing stale past
-- the frame. ns.perfOld.kindMemo: asked each time, as before.
local kindMemo = { on = false }
local function MemoKind(unit)
	local memo = kindMemo
	if memo.on and memo.unit == unit and memo.at == GetTime() and memo.kindAsked then return memo.kind end
	local kind = PlateKind(unit)
	if memo.on and memo.unit == unit then memo.kind, memo.kindAsked = kind, true end
	return kind
end
local function KindAlpha(unit, plate)
	local kind = unit and MemoKind(unit)
	if kind then
		local level = ns.plates.KindLevel(kind)
		-- (Show within: a friend past its yards. Neutral NPCs have none of their own.)
		if level > 0 and kind ~= "NeutralNPCs" then level = level * ns.PlateWithin.Level(unit, kind) end
		return math.max(level, UnitRowAlpha(unit, kind, plate))
	end
	-- (A kind the game won't name: hidden only if every kind is held back.)
	if FORCED_PLATE_CVARS.active and ns.follow.EnemiesHeld() and ns.follow.HoldsPlate("Friends", true)
		and ns.follow.HoldsPlate("FriendlyNPCs", true) then
		return 0
	end
	return ns.plates.level
end
-- Whether a plate is up only for our hold, its kind and your target's row
-- both held back: your target's mark doesn't show over it (PlateParts).
function ns.plates.HeldBack(unit)
	local kind = FORCED_PLATE_CVARS.active and unit and PlateKind(unit)
	return kind and ns.follow.HoldsPlate(kind, true) and ns.follow.HoldsTarget(kind, true)
		and not ns.follow.SoftEnemy(unit) or false
end

-- WoW Forever's personal resource bars are your own nameplate: it follows
-- the Standard Frames page's row (its stand-in's fade, from Frames), not the
-- Nameplates page's rows. (Retail's are a frame of their own.)
local personalAlpha = 1
local personalHeld = false -- (faded last time: put back to full once)

local function PersonalPlate()
	return C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
end
-- (Your target or not, once a PlateAlphas call: asked up to 3 times a plate,
-- /perf 2026-12-06. On kindMemo: the main chunk is at Lua's 200 locals.)
function kindMemo.Target(unit)
	local memo = kindMemo
	if memo.on and memo.unit == unit and memo.at == GetTime() then
		if not memo.targetAsked then memo.target, memo.targetAsked = IsTarget(unit), true end
		return memo.target
	end
	return IsTarget(unit)
end
-- (Your own plate, once a PlateAlphas call: see kindMemo.)
local function MemoPersonal()
	local memo = kindMemo
	if memo.on and memo.at == GetTime() then
		if not memo.personalAsked then memo.personal, memo.personalAsked = PersonalPlate(), true end
		return memo.personal
	end
	return PersonalPlate()
end

function ns.SetPersonalPlateAlpha(alpha)
	personalAlpha = alpha
	local plate = PersonalPlate()
	if plate and (alpha < 1 or personalHeld) then
		ns.SetPlateAlpha(plate, alpha)
	end
	personalHeld = alpha < 1
end

local PlateAlphas -- (below: Heal Vision's plates ask it for their kept parts' level)
local function PlateAlpha(unit, plate, besidesHeal)
	if plate and plate == MemoPersonal() then
		return personalAlpha
	end
	if ns.SoftPlateHidden(unit) then
		return 0 -- (a plate only Quest Vision's soft targeting gave it: see QuestGlow)
	end
	local alpha = KindAlpha(unit, plate)
	-- (The gamepad's soft target: the game shows its plate with enemy plates off.)
	if alpha < 1 and unit and platesForced and ns.follow.SoftEnemy(unit) then alpha = 1 end
	-- (Heal Vision's Nameplates tick: a friendly player's or minion's plate it
	-- fades stays up whole, its own fade showing the hurt. Its Don't fade
	-- parts, the name to start with, are given the level the plate has
	-- without it, so in CineMode the Names rows still decide the name.
	-- HealVisionFrames.lua.)
	-- (Not with names on their own: the plate's bar is the game's then.)
	if not besidesHeal and not ns.plates.alone and ns.HealVisionPlateUnit and ns.HealVisionPlateUnit(unit) then
		if ns.SetHealVisionKeptLevel then ns.SetHealVisionKeptLevel(unit, (PlateAlphas(unit, plate, true))) end
		return 1
	end
	-- (The Target section's Mouseover row: the plate under the mouse, whole.)
	alpha = math.max(alpha, ns.plates.HoverBodyLevel(plate))
	if plate == targetFade.plate and not (unit and kindMemo.Target(unit) and AlwaysShownTarget(unit)) then
		-- a frame before the target fade catches up with a new target
		return math.max(alpha, duels.Level(plate))
	end
	alpha = math.max(alpha, TargetPlateLevel(plate))
	if plate and plate == targetHidden.plate then
		alpha = math.min(alpha, targetHidden.level)
		-- (My pet and the group rows name the unit itself: they still keep
		-- it up when Your target's rule leaves its kind out, your imp included.)
		local kind = unit and MemoKind(unit)
		if kind then
			alpha = math.max(alpha, UnitRowAlpha(unit, kind, plate))
		end
	end
	-- (A duelist's plate stays up whole even as your target: Your Target
	-- hiding it after a fight left it a name alone, every part at 0, user
	-- 2026-11-20. Dev/DuelTargetTest.lua.) The Mouseover row's too, under Your
	-- target's hold: the mouse on it asks for it.
	return math.max(alpha, duels.Level(plate), ns.plates.HoverBodyLevel(plate))
end
-- Another addon switched one of the friendly players' plate settings off again
-- (Core.lua's WriteBackCine, about to write ours back). On for Duel Vision
-- alone, the most'th time in a session is the last: it stops asking for them
-- till the next /reload, and finds duels only by plates something else has on.
-- The write-back's own limit is for a quick fight (5 in 10 s): an addon
-- switching it off every 15 s had every friendly player's plate made again
-- each time, without end (B58, the bench 2026-12-14; fix card
-- Tools/audits/2026-12-14-duel-plates-yield.md). True: let go, nothing to write.
-- Cost: only as another addon changes a held plate setting: a few compares.
function ns.DuelPlatesRefused(cvar, most)
	local alone = cvar == "nameplateShowFriendlyPlayers" and duels.alonePlayers
		or cvar == "nameplateShowOnlyNameForFriendlyPlayerUnits" and duels.aloneBody
	if not alone then return false end
	if duels.yielded then return true end -- (the pass that lets go still to come)
	duels.refused = (duels.refused or 0) + 1
	if duels.refused <= most then return false end
	duels.yielded = true
	ns.plates.seen.at = nil -- (the next pass runs in full, and lets go)
	ns.Log("cvar", ("%s: another addon keeps switching it, Duel Vision leaves friendly players' nameplates alone till a /reload"):format(cvar))
	return true
end
-- Why duels aren't watched now, nil while they are (for /cine debug cinereturn).
function ns.DuelsNotWatchedWhy() return duels.NotWatchingWhy() end
-- (For Dev/DuelTargetTest.lua: a plate's duel level, and Your Target's hold
-- on it: held, and how far down.)
function ns.DuelTargetState(plate)
	return duels.Level(plate), plate ~= nil and plate == targetHidden.plate, targetHidden.level
end

-- Whether the game's name settings, as they are now, show a unit's name over
-- its head (a plate takes that name away, even faded out).
local function GameNameShown(unit)
	local group = KIND_NAME_GROUP[PlateKind(unit) or ""]
	for _, info in ipairs(ns.NAME_GROUPS) do
		if info.key == group then
			for _, cvar in ipairs(info.cvars) do
				if GetCVar(cvar) == "1" and (cvar ~= "UnitNameHostleNPC" or Ask(UnitCanAttack, "player", unit)) then
					return true
				end
			end
			if info.npcs and GetCVar(NPC_ALL) == "1" then
				return true
			end
		end
	end
	return false
end

-- How far Quest Vision's Quest mark shows quest marks (0 to 1), for PlateParts.
function ns.QuestMarkLevel()
	return ns.QuestMobsShowKept("mark") and unitRowLevel.QuestMobs or 0
end

-- The plate's alpha with its name kept (see nameLevel), and how much of that
-- the rest of the plate gets (body), the name (name) and a quest mark on its
-- own (mark: Quest Vision's ! only), for PlateParts.
-- Chat Cam's Ultra immersive: 1 with every plate faded out for a conversation.
local immersiveLevel = 0

-- besidesHeal: the plate's level without Heal Vision's hold (its first
-- return alone, before the Style hub's opacity).
-- (The call itself: PlateAlphas, below, keeps its kind and your plate asked once.)
local function PlateAlphasOnce(unit, plate, besidesHeal)
	local body = PlateAlpha(unit, plate, besidesHeal)
	local notMine = plate ~= MemoPersonal() -- (asked once, not up to four times a plate a pass)
	local name = 0
	-- (Your target, with a rule on the Target section's Names row: that rule
	-- alone decides its name, both ways, whatever its kind's, a group's or
	-- Service NPCs' row says; no title in its place. Without a rule, the row
	-- only adds, as before. 2026-11-24: "not interacting" there left a
	-- vendor's title up through the talk, Service NPCs keeping it.)
	local targetDecides = platesForced and unit and notMine and kindMemo.Target(unit)
		and ns.TargetNameRow(unit) ~= nil and ns.RuleTest(ns.NameRuleKey("YourTarget")) ~= nil
		and not ns.NameTabOff("YourTarget") or false -- (its tab off: no say. Audit 2026-11-25)
	if body <= 0 and unit and ns.SoftPlateHidden(unit) then
		-- (A plate only soft targeting gave it: its name stays, as without one.)
		name = GameNameShown(unit) and 1 or 0
	elseif targetDecides then
		-- (Not while its Nameplates row keeps the whole plate up: that brings its name.)
		name = not (ns.HasTarget() and AlwaysShownTarget(unit)) and nameLevel.YourTarget or 0
		if name > 0 and ns.follow.TargetNameHeld(MemoKind(unit)) then name = 0 end -- (its kind shows nothing: FollowGame.lua)
		-- (The Mouseover names row still adds: the mouse on it.)
		local hover = (nameLevel.YourMouseover or 0) > 0 and ns.plates.HoverLevel(plate) * nameLevel.YourMouseover or 0
		if hover > name then
			name = hover
		end
	elseif platesForced and unit and notMine then
		local kind = MemoKind(unit)
		name = kind and nameLevel[KIND_NAME_GROUP[kind]] or 0
		-- (Show within takes the name along; a group member's row below has its own say.)
		if name > 0 and kind ~= "NeutralNPCs" then name = name * ns.PlateWithin.Level(unit, kind) end
		-- (The Names grid's Group members rows: your party or raid's players, and their minions.)
		for _, row in ipairs(ns.UNIT_NAME_ROWS) do
			local group = nameLevel[row] or 0
			if group > name and InUnitRow(row, unit, kind) then
				if ns.plates.WITHIN_ROWS[row] then group = group * ns.PlateWithin.Level(unit, kind) end
				if row == "FriendsFighting" then group = group * ns.PlateFighting.Level(unit, kind) end
				if group > name then name = group end
			end
		end
		-- (Your target's, as the Target section's Names row says. Not while its
		-- Nameplates row keeps the plate up: the plate wins, fading in whole
		-- with its own name, rather than a name-only look flashing first.)
		-- (Nor its kind's or group's Names rows then: the Enemies row held an
		-- enemy player's name-only look on your target while its plate faded
		-- in, our name shown at the click and gone 0.6 s later, overlapping
		-- the game's. Run q2689, the user 2026-12-05. ns.plateTargetNameOld:
		-- as before, for the test's before half.)
		if kindMemo.Target(unit) then
			local plateWins = ns.HasTarget() and AlwaysShownTarget(unit)
			if plateWins and not ns.plateTargetNameOld then
				name = 0
			elseif ns.TargetNameRow(unit) and (nameLevel.YourTarget or 0) > name and not plateWins
				and not ns.follow.TargetNameHeld(MemoKind(unit)) then
				name = nameLevel.YourTarget
			end
		end
		-- (The Mouseover names row's: the unit under the mouse, its name faded
		-- in and out with the mouse, as far as the row's own fade says.)
		local hover = (nameLevel.YourMouseover or 0) > 0 and ns.plates.HoverLevel(plate) * nameLevel.YourMouseover or 0
		if hover > name then
			name = hover
		end
	end
	-- (An enemy held back, in a fight: its name in place of the bar.)
	if next(ns.plates.heldNames) and body <= 0 and unit and notMine and not targetDecides then
		name = math.max(name, ns.plates.heldNames[MemoKind(unit) or ""] or 0)
	end
	-- Quest Vision's Name: a quest mob's name kept on its plate. Its Quest
	-- mark: the plate kept up for a quest mark.
	local mark = 0
	if unitRowLevel.QuestMobs > 0 and unit and notMine then
		local questName, questMark = ns.QuestMobsShowKept("name"), ns.QuestMobsShowKept("mark")
		local kind = (questName or questMark) and MemoKind(unit)
		if kind and InUnitRow("QuestMobs", unit, kind) then
			if questName then
				name = math.max(name, unitRowLevel.QuestMobs)
			end
			if questMark then
				mark = unitRowLevel.QuestMobs
			end
		end
	end
	-- The Names grid's Service NPCs row: friendly and neutral NPCs with a
	-- title of its kinds, their names kept up, or just their titles (text:
	-- how much of the name's own text shows, the rest only the title's).
	-- (A quest giver kept by Quest givers alone shows its name: most have no title.)
	local own, service, nameNotTitle = name, nameLevel.ServiceNPCs or 0, false
	if service > name and not targetDecides and platesForced and unit and notMine then
		local kind = MemoKind(unit)
		if kind == "FriendlyNPCs" or kind == "NeutralNPCs" then
			local match, byQuest = ns.PlateServiceMatch(plate, unit)
			service = service * ns.PlateWithin.Level(unit, kind)
			if match and service > name then
				name, nameNotTitle = service, byQuest
			end
		end
	end
	local text = name > own and not nameNotTitle and ns.db.nameServiceShow == "title" and own / name or 1
	local alpha = math.max(body, name, mark)
	if alpha <= 0 or immersiveLevel >= 1 then
		return 0, 1, 0, 0, 1
	end
	if besidesHeal then return alpha end
	-- (The Style hub's Nameplates page: its row's Opacity, over the whole plate;
	-- Chat Cam's Ultra immersive fading every plate out.)
	local opacity = (ns.PlateStyleOpacity and ns.PlateStyleOpacity(plate) or 1) * (1 - immersiveLevel)
	-- (Last: 1 when the Service NPCs row is what keeps the name, for its far
	-- behind-walls fade in PlateParts. A number: /cine debug names concats these.)
	return alpha * opacity, body / alpha, name / alpha, mark / alpha, text, name > own and 1 or 0
end
function PlateAlphas(unit, plate, besidesHeal)
	local memo = kindMemo
	-- (Heal Vision's own call from inside one: the outer call's memo kept.)
	if memo.on and memo.at == GetTime() and memo.unit == unit then
		return PlateAlphasOnce(unit, plate, besidesHeal)
	end
	if ns.perfOld and ns.perfOld.kindMemo then
		memo.on = false
		return PlateAlphasOnce(unit, plate, besidesHeal)
	end
	memo.on, memo.unit, memo.at, memo.kindAsked, memo.personalAsked = true, unit, GetTime(), false, false
	memo.kind, memo.personal, memo.targetAsked, memo.target = nil, nil, false, nil
	local a, b, c, d, e, f = PlateAlphasOnce(unit, plate, besidesHeal)
	memo.on, memo.unit, memo.kind, memo.personal = false, nil, nil, nil
	return a, b, c, d, e, f
end

-- (For tests: how much of a plate's name shows now, 0 to 1, and how much of
-- that is the name's own text, the rest a title in its place.)
function ns.PlateNameLevel(unit, plate)
	local alpha, _, name, _, text = PlateAlphas(unit, plate)
	return alpha * name, text
end
-- (For tests: how much of a plate's body (its bar and the rest) shows now, 0 to 1.)
function ns.PlateBodyLevel(unit, plate)
	local alpha, body = PlateAlphas(unit, plate)
	return (alpha or 0) * (body or 0)
end
-- (For tests: a Names row's own fade level, 0 to 1: ServiceNPCs, YourTarget...)
function ns.NameRowLevel(key)
	return nameLevel[key] or 0
end

-- (For /cine debug names: why a plate's name is kept or not.)
function ns.DescribePlateNameKept(unit, plate)
	local kind = unit and PlateKind(unit)
	local targetRow = unit and IsTarget(unit) and ns.TargetNameRow(unit)
	return ("kind=%s group=%s level=%s service=%s/%s/%s %s soft=%s forced=%s body=%.2f targetRow=%s targetLevel=%s " ..
		"kept=%s plateWins=%s mouseName=%s/%s alphas=%s"):format(tostring(kind),
		tostring(kind and KIND_NAME_GROUP[kind]), tostring(kind and nameLevel[KIND_NAME_GROUP[kind]]),
		tostring(nameLevel.ServiceNPCs), tostring(unit and ns.PlateServiceMatch(plate, unit)), tostring(ns.db.nameServiceShow),
		ns.DescribePlateTitle and ns.DescribePlateTitle(plate, unit) or "",
		tostring(unit and ns.SoftPlateHidden(unit)), tostring(platesForced), PlateAlpha(unit, plate),
		tostring(unit and IsTarget(unit) and (targetRow or "none")), tostring(targetRow and nameLevel.YourTarget),
		tostring(targetRow and NameKeptHere("YourTarget", InCombatLockdown())),
		tostring(targetRow and ns.HasTarget() and AlwaysShownTarget(unit) or false),
		tostring(nameLevel.YourMouseover), tostring(ns.plates.HoverLevel(plate)),
		table.concat({ PlateAlphas(unit, plate) }, "/"))
end

local function SetPlateAlphas(plate, alpha, body, name, mark, text, service)
	-- (Showing nothing: asleep, its parts' work skipped. PlateSleep.lua.)
	ns.plateSleep.Decide(plate, alpha, name, mark)
	ns.SetPlateBody(plate, body, name, mark, text, service)
	ns.SetPlateAlpha(plate, alpha, alpha * body)
	ns.plateSleep.After(plate)
	-- (A plate you can't see takes no clicks: Plates/PlateClicks.lua.)
	if ns.PlateClicks then ns.PlateClicks.Update(plate, alpha, body or 1, name or 0, mark or 0) end
	if ns.plateFaded then ns.plateFaded(plate, alpha, body, name) end
end

-- Leaves a plate's alpha to the game (or its nameplate addon) again.
local function LetGoOfPlate(plate)
	ns.plateSleep.Shown(plate)
	if ns.PlateClicks then ns.PlateClicks.Full(plate) end
	if plate.UnitFrame then
		FadeBarHighlight(plate.UnitFrame, false)
		plate.UnitFrame.cinematicAlpha = nil
		if plate.UnitFrame.cinematicMarker then
			plate.UnitFrame.cinematicMarker:Hide() -- (its last unit's)
		end
	end
	if ns.addonPlateAlpha and ns.Reachable(plate) then
		ns.addonPlateAlpha(plate, nil)
	end
	if ns.plateFaded then ns.plateFaded(plate, nil) end
end

-- With the Nameplates page's switch off: just the Style hub's Nameplates
-- page's opacity, or the plate left to the game.
local function StyleOnly(plate)
	local opacity = ns.PlateStyleOpacity and ns.PlateStyleOpacity(plate) or 1
	if opacity < 1 then
		ns.SetPlateAlpha(plate, opacity)
		if ns.plateFaded then ns.plateFaded(plate, opacity) end
	else
		if plate.UnitFrame and plate.UnitFrame.cinematicAlpha and ns.Reachable(plate) then
			ns.SetPlateAlpha(plate, 1) -- (back from an opacity of ours)
		end
		LetGoOfPlate(plate) -- (left to the game: Nameplates page's switch off)
	end
end

-- Sets a plate's alpha as worked out now (or lets go of it at full).
local function ApplyPlateAlpha(plate, unit)
	local alpha, body, name, mark, text, service = PlateAlphas(unit, plate)
	if alpha < 1 or body < 1 or PlatesFiltered() then
		SetPlateAlphas(plate, alpha, body, name, mark, text, service)
	else
		ns.SetPlateBody(plate, 1, 0)
		if plate.UnitFrame and plate.UnitFrame.cinematicAlpha and ns.Reachable(plate) then
			ns.SetPlateAlpha(plate, 1) -- (back from a fade of ours)
		end
		LetGoOfPlate(plate) -- a reused plate: let go of its last unit's alpha
	end
end

function ns.RefreshPlate(plate, unit)
	if not plate then
		return
	end
	if not (ns.db.handlePlates or ns.plates.alone) then
		StyleOnly(plate)
		return
	end
	unit = unit or plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	ForgetTargetFade(plate) -- only called for a plate given a new unit
	duels.Forget(plate)
	duels.Attach(plate, unit)
	ApplyPlateAlpha(plate, unit)
end

-- A plate's alpha again, its unit the same (its Style hub opacity changed:
-- PlateParts).
function ns.RefreshPlateAlpha(plate)
	if not plate or not ns.Reachable(plate) or not ns.db then
		return
	end
	if not (ns.db.handlePlates or ns.plates.alone) then
		StyleOnly(plate)
		return
	end
	ApplyPlateAlpha(plate, plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
end

local function RefreshAllPlates()
	ns.FrameKeptDrop() -- (a setting may just have changed: the switches read afresh)
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then
		return
	end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		SetPlateAlphas(plate, PlateAlphas(unit, plate))
	end
end
RefreshAllPlates = ns.Profiled("RefreshAllPlates", RefreshAllPlates)
ns.RefreshAllPlates = RefreshAllPlates -- (the Names grid's Service NPCs Show and Kinds: Options)

-- The filtered plates' timed refresh (FilteredInputsChanged's every half
-- second) spread over a few frames, ROLL_STEP plates a frame: all at once
-- it was a 2-5 ms frame twice a second in a city's worth of plates. A
-- change that needs them all now still refreshes them all at once.
-- (On ns.plates, not locals: this file is at Lua's 200 locals cap.)
ns.plates.ROLL_STEP = 8
function ns.plates.StartRoll()
	if C_NamePlate and C_NamePlate.GetNamePlates then
		ns.plates.roll, ns.plates.rollAt = C_NamePlate.GetNamePlates(), 0
	end
end
-- One frame's share; whether any are left.
function ns.plates.RollStep()
	local list = ns.plates.roll
	if not list then return false end
	local from = ns.plates.rollAt
	local to = math.min(#list, from + ns.plates.ROLL_STEP)
	for i = from + 1, to do
		local plate = list[i]
		if ns.Reachable(plate) then
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			SetPlateAlphas(plate, PlateAlphas(unit, plate))
		end
	end
	if to >= #list then
		ns.plates.roll = nil
		return false
	end
	ns.plates.rollAt = to
	return true
end
ns.plates.RollStep = ns.Profiled("Plates refresh step", ns.plates.RollStep)

-- Enemies in's plates fade in and out as they cross it, at the
-- Fade in / Fade out times, instead of popping (user, 2026-11-25). Who's
-- inside is looked at every NEAR_EVERY s (Frames' ns.UnitWithinYards keeps
-- its answers a pass anyway); each frame only the plates still fading are
-- set again, not every plate. Levels by unit token, cleared as a plate's
-- unit comes and goes. In CineMode with the Nameplates page on only.
-- (On ns.plates, not locals: this file's main chunk is at Lua's 200.)
ns.plates.nearLevels, ns.plates.nearPlates, ns.plates.nearInside = {}, {}, {}
ns.plates.NEAR_EVERY, ns.plates.nearAt, ns.plates.NEAR_STEP = 0.2, 0, 1 / 30
function ns.plates.NearUpdate(_, elapsed)
	local p = ns.plates
	local on = platesActive and ns.db and ns.db.handlePlates and (unitRowLevel.NearbyEnemies or 0) > 0
	if not on then
		-- (Out of CineMode, or the row off: the plates go by the rest; the
		-- row's own level already faded it. Nothing set from here.)
		if next(p.nearPlates) then wipe(p.nearPlates) wipe(p.nearLevels) end
		-- (Its frame hidden till the row's on in CineMode again: shown from
		-- the plates' update (nearOff). Its events still come while hidden.
		-- The replay bench's fight minute had it run every frame, 106 a
		-- second, doing nothing, 2026-12-01.)
		p.nearFrame:Hide()
		p.nearOff = true
		p.nearSkip.EnemyNPCs, p.nearSkip.Enemies = false, false -- (back on: from 0, as before)
		return
	end
	p.nearOff = nil
	local now = GetTime()
	-- (A fade stepped at most NEAR_STEP apart between looks, the time since
	-- the last step added up: every frame, a plate's whole look was worked
	-- out again ~120 times a 1.5 s fade, 30 runs a second walking past mobs,
	-- 0.056 ms a frame, run q6853 2026-12-05. ns.perfOld.nearStep: every frame.)
	p.nearAcc = (p.nearAcc or 0) + (elapsed or 0)
	-- (Counted while recording, q9bdd: its runs a second walking were frames
	-- skipped, looks and plate steps together, what each costs not known.)
	if now < p.nearAt and p.nearAcc < p.NEAR_STEP and not (ns.perfOld and ns.perfOld.nearStep) then
		if ns.profiling then ns.ProfileCount("near fade: frame skipped") end
		return
	end
	elapsed, p.nearAcc = p.nearAcc, 0
	if now >= p.nearAt then
		if ns.profiling then ns.ProfileCount("near fade: look") end
		p.nearAt = now + p.NEAR_EVERY
		wipe(p.nearInside)
		-- (A kind whose own rows hold its plates up whole gains nothing from
		-- this row: its plates aren't looked at. Both: asleep till one drops,
		-- woken by the plates' update (NearCheckSkip). At rest in Westfall
		-- with the Enemies rows on Always it looked 14 times a second for
		-- nothing, ~0.02 ms a frame, qa976 2026-12-03. ns.perfOld.nearShown:
		-- every plate looked at, as before.)
		local skip = p.nearSkip
		local wasNPCs, wasPlayers = skip.EnemyNPCs, skip.Enemies
		local gate = not (ns.perfOld and ns.perfOld.nearShown)
		skip.EnemyNPCs = gate and p.NearKindShown("EnemyNPCs")
		skip.Enemies = gate and p.NearKindShown("Enemies")
		if skip.EnemyNPCs and skip.Enemies then
			wipe(p.nearPlates)
			wipe(p.nearLevels)
			p.nearShown = true
			p.nearFrame:Hide()
			return
		end
		if C_NamePlate and C_NamePlate.GetNamePlates then
			-- (The enemy plates, unit -> plate (nearEnemies) and kind
			-- (nearKinds): made again only after a plate came, went or changed
			-- sides (its events below set nearSync), each plate's kind kept
			-- till then. Every look read the game's plate list (a new table)
			-- and worked out each plate's side, up to 7 game questions a plate
			-- five times a second: 0.8 to 2.3 KB/s in the recordings of
			-- 2026-12-04/05, user audit 2026-12-05. ns.perfOld.nearList: read
			-- and worked out every look, as before.)
			local oldList = ns.perfOld and ns.perfOld.nearList
			if p.nearSync or oldList then
				p.nearSync = nil
				p.NearSync(oldList)
			end
			-- (No enemy plate up and none fading: asleep till a plate comes or
			-- changes sides (its events below), not a look every NEAR_EVERY
			-- finding none. 2026-12-03, the rest sleep; friendly plates kept
			-- it looking till 2026-12-05, 5 looks a second in a city for
			-- nothing. ns.perfOld.nearEmpty: looking on, as before.)
			local none = next(p.nearEnemies) == nil
			if oldList then none = p.nearCount == 0 end
			if none and not next(p.nearPlates) and not (ns.perfOld and ns.perfOld.nearEmpty) then
				p.nearEmpty = true
				p.nearFrame:Hide()
				return
			end
			for unit, plate in pairs(p.nearEnemies) do
				local kind = p.nearKinds[unit]
				if kind and skip[kind] then
					p.nearPlates[unit], p.nearLevels[unit] = nil, nil
				elseif kind and not ns.follow.HoldsUnit("NearbyEnemies", kind) and InUnitRow("NearbyEnemies", unit, kind) then
					p.nearInside[unit] = true
					p.nearPlates[unit] = plate
					-- (Its kind held up whole at the last look: inside, it was up
					-- by this row too, as the old code had it. It starts there,
					-- not at 0: no dip as its kind's rows fade out, nor a fight's
					-- drop to this row alone with In combat unticked.)
					if not p.nearLevels[unit] and (kind == "EnemyNPCs" and wasNPCs or kind == "Enemies" and wasPlayers) then
						p.nearLevels[unit] = 1
						if ns.Reachable(plate) then SetPlateAlphas(plate, PlateAlphas(unit, plate)) end
					end
				end
			end
		end
	end
	local fading = false
	for unit, plate in pairs(p.nearPlates) do
		local level, target = p.nearLevels[unit] or 0, p.nearInside[unit] and 1 or 0
		if level ~= target then
			if ns.profiling then ns.ProfileCount("near fade: plate stepped") end
			level = ns.Approach(level, target, elapsed, target > level and ns.FadeInTime() or ns.FadeOutTime())
			p.nearLevels[unit] = level > 0 and level or nil
			if ns.Reachable(plate) and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)) == unit then
				SetPlateAlphas(plate, PlateAlphas(unit, plate))
			end
			if level ~= target then fading = true end
		end
		if level <= 0 and target == 0 then p.nearPlates[unit] = nil end
	end
	-- (Nothing fading: asleep till the next look, NEAR_EVERY after the last,
	-- rather than a frame each in between doing nothing: the replay bench's
	-- fight minute, 106 a second with the row on. A plate crossing in or out
	-- is seen at that look, as before.)
	if not fading then
		p.nearFrame:Hide()
		p.nearAcc = 0
		if not p.nearTimer then
			p.nearTimer = true
			C_Timer.After(math.max(0, p.nearAt - now), p.NearWake) -- (made once: no closure a sleep)
		end
	end
end
function ns.plates.NearWake()
	ns.plates.nearTimer = nil
	if ns.plates.nearShown then return end -- (asleep on its kinds: NearCheckSkip wakes it)
	ns.plates.nearFrame:Show()
end
-- The enemy plates (the kinds this row takes: enemy NPCs, enemy players),
-- from the game's plate list: nearEnemies unit -> plate, nearKinds unit ->
-- kind (false: a plate this row never takes, friendly or your own). A kind
-- kept is worked out again only once its plate's events below drop it.
-- oldList: every plate worked out, as before (ns.perfOld.nearList).
ns.plates.nearEnemies, ns.plates.nearKinds, ns.plates.nearCount, ns.plates.nearSync = {}, {}, 0, true
-- (nearSeen unit -> the sync it was last up at, nearSyncs: syncs so far.)
ns.plates.nearSeen, ns.plates.nearSyncs = {}, 0
local NEAR_KINDS = { EnemyNPCs = true, Enemies = true }
-- One plate's kind for this row: EnemyNPCs or Enemies, false for a plate it
-- never takes (friendly or your own), nil while the game won't say yet.
-- (A unit the game plainly calls friendly left before its kind: PlateKind
-- gives it Friends, FriendlyMinions or FriendlyNPCs, never a kind this row
-- takes. Five game questions a plate five times a second, ~1100 a second
-- among a city's friendly plates, /perf 2026-12-03.)
function ns.plates.NearKind(unit, plate, own)
	if plate == own then return false end
	local okFriend, friend = pcall(UnitIsFriend, "player", unit)
	if okFriend and Known(friend) and friend == true and not (ns.perfOld and ns.perfOld.nearAll) then
		return false
	end
	local kind = PlateKind(unit)
	if kind == nil then return nil end
	return NEAR_KINDS[kind] and kind or false
end
function ns.plates.NearSync(oldList)
	local p = ns.plates
	local kinds, enemies = p.nearKinds, p.nearEnemies
	wipe(enemies)
	if oldList then wipe(kinds) end
	-- (Your own plate asked once a sync, not once a plate.)
	local own
	local list = C_NamePlate.GetNamePlates()
	p.nearCount = #list
	p.nearSyncs = p.nearSyncs + 1
	if ns.profiling then ns.ProfileCount("near fade: whole plate list read") end
	for _, plate in ipairs(list) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit then
			p.nearSeen[unit] = p.nearSyncs
			local kind = kinds[unit]
			if kind == nil then
				if own == nil then own = PersonalPlate() or false end
				kind = p.NearKind(unit, plate, own)
				-- (The game won't say yet: asked again at the next look, as before.)
				if kind == nil then p.nearSync = true end
				if kind ~= nil and not oldList then kinds[unit] = kind end
			end
			if kind then
				enemies[unit] = plate
				if oldList then kinds[unit] = kind end
			end
		end
	end
	-- (Tokens no longer up, dropped: a kind kept for a token gone without its
	-- event would go with the next unit given it.)
	if not oldList then
		for unit in pairs(kinds) do
			if p.nearSeen[unit] ~= p.nearSyncs then kinds[unit] = nil end
		end
	end
end
-- Enemy NPCs' and enemy players' own rows holding their plates up whole
-- (KindLevel at 1; in a fight, shown in fights) with no plate held down by
-- Your Target (that plate is held below its kind; this row still lifts it).
ns.plates.nearSkip = { EnemyNPCs = false, Enemies = false }
function ns.plates.NearKindShown(kind)
	return targetHidden.plate == nil and ns.plates.KindLevel(kind) >= 1
end
-- From the plates' update, once its kinds' levels are set: a kind the last
-- look skipped no longer held up whole is looked at at once, its enemies
-- inside starting up (NearUpdate), before the plates are set this pass.
-- (Two table reads a pass while nothing's skipped.)
function ns.plates.NearCheckSkip()
	local p = ns.plates
	local skip = p.nearSkip
	if (skip.EnemyNPCs and not p.NearKindShown("EnemyNPCs")) or (skip.Enemies and not p.NearKindShown("Enemies")) then
		if p.nearShown then
			p.nearShown = nil
			ns.NoteLoopWake("Enemies in yd fade", "kind below full")
		end
		p.nearAt = 0
		p.nearFrame:Show() -- (hidden again by the look below when nothing's fading)
		p.NearUpdate(p.nearFrame, 0)
	end
end
ns.plates.nearFrame = CreateFrame("Frame")
ns.plates.nearFrame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
ns.plates.nearFrame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
-- (A unit changing sides: its plate's kind worked out again; yours: every
-- plate's. A new place: every plate's.)
ns.plates.nearFrame:RegisterEvent("UNIT_FACTION")
ns.plates.nearFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.plates.nearFrame:SetScript("OnEvent", function(_, event, unit)
	local p = ns.plates
	-- (A secret unit can't key the kept tables or be compared: left out, as an error left it. 2026-12-16.)
	if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Enemies in yd fade plate events") end
	if event == "UNIT_FACTION" or event == "PLAYER_ENTERING_WORLD" then
		if ns.perfOld and ns.perfOld.nearList then return end -- (the old way: every look reads them)
		if event == "PLAYER_ENTERING_WORLD" or unit == "player" then
			wipe(p.nearKinds)
		elseif unit and p.nearKinds[unit] ~= nil then
			p.nearKinds[unit] = nil
		else
			return -- (a unit with no plate: nothing kept for it)
		end
		p.nearSync = true
		if p.nearEmpty then
			p.nearEmpty, p.nearAt = nil, 0
			p.nearFrame:Show()
			ns.NoteLoopWake("Enemies in yd fade", event)
		end
		return
	end
	-- (A token handed to another unit starts from nothing.)
	if unit then p.nearLevels[unit], p.nearPlates[unit], p.nearKinds[unit] = nil, nil, nil end
	-- (The enemy list kept from the plate's own event: a plate gone is taken
	-- out, a plate come is worked out alone, and only an enemy one wakes the
	-- look. Every plate come or gone read the game's whole plate list again
	-- (a new table, ~1.45 KB) and woke the look for any plate: turning in a
	-- city, ~24 plates a second, 20 KB/s, /perf 2026-12-06. Still the whole
	-- list: a kind the game won't say yet, the row off (its look then makes
	-- it once, as before), a new place or a side change (above).
	-- ns.perfOld.nearEvents: every plate event reads the list, as before.)
	if unit and not p.nearOff and not (ns.perfOld and (ns.perfOld.nearEvents or ns.perfOld.nearList)) then
		p.nearEnemies[unit] = nil
		if event == "NAME_PLATE_UNIT_REMOVED" then return end
		local plate = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
		local kind = plate and p.NearKind(unit, plate, PersonalPlate())
		if kind ~= nil then
			p.nearKinds[unit] = kind
			p.nearSeen[unit] = p.nearSyncs
			if not kind then return end
			p.nearEnemies[unit] = plate
			if p.nearEmpty then
				p.nearEmpty, p.nearAt = nil, 0
				p.nearFrame:Show()
				ns.NoteLoopWake("Enemies in yd fade", event)
			end
			return
		end
	end
	p.nearSync = true
	-- (Asleep with no enemy plate up: a plate added wakes the look at once.)
	if event == "NAME_PLATE_UNIT_ADDED" and p.nearEmpty then
		p.nearEmpty, p.nearAt = nil, 0
		p.nearFrame:Show()
		ns.NoteLoopWake("Enemies in yd fade", event)
	end
end)
ns.SetOnUpdate(ns.plates.nearFrame, ns.Profiled("Enemies in yd fade", ns.plates.NearUpdate))

-- For /cine debug plates: the game's plate settings, the fade, and how each
-- visible plate (and the target) is sorted.
function ns.PrintPlatesDebug()
	local function cvar(name)
		local value = GetCVar(name)
		local saved = ns.db.savedCVars[name]
		return ("%s=%s%s"):format(name, tostring(value), saved and (" (saved " .. saved .. ")") or "")
	end
	ns.Print(cvar("nameplateShowEnemies") .. ", " .. cvar("nameplateShowFriends") .. ", " ..
		cvar("nameplateShowFriendlyNPCs") .. ", " .. cvar("nameplateMaxDistance"))
	-- (Plates of units out of sight, behind a wall: dimmed by the game, where it does.)
	ns.Print(cvar("nameplateOccludedAlphaMult"))
	-- Settings only some clients have, listed where they exist.
	local extra = {}
	for _, name in ipairs({ "nameplateShowEnemyPlayers", "nameplateShowFriendlyPlayers", "nameplateShowAll",
		"nameplateShowOnlyNames", "nameplateShowOnlyNameForFriendlyPlayerUnits" }) do
		if GetCVar(name) ~= nil then
			extra[#extra + 1] = cvar(name)
		end
	end
	if #extra > 0 then
		ns.Print(table.concat(extra, ", "))
	end
	-- Name-only friendly players have no health bar, target or not.
	if GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits") == "1" then
		ns.Print("friendly players' plates are names only (the game's setting, not ours): no health bar, even on your target"
			.. (ns.AddOnLoaded("EllesmereUINameplates")
				and " - EllesmereUI sets it: untick its Make Friendly Nameplates Name Only (Nameplates, General)" or ""))
	end
	ns.Print(("fade level=%.2f, switched off=%s, filtered=%s, kept in cinematic=%s, cinematic=%s, combat=%s"):format(
		ns.plates.level, tostring(ns.plates.off), tostring(PlatesFiltered()),
		tostring(AnyPlatesKeptCinematic()), tostring(ns.lastCinematic), tostring(InCombatLockdown())))
	-- Plates kept switched on, names shown on plates, and sides made unclickable.
	local onPlates, unclickable = {}, {}
	for key, level in pairs(nameLevel) do
		if level > 0 then
			onPlates[#onPlates + 1] = ("%s %.2f"):format(key, level)
		end
	end
	for side in pairs(ns.db.savedPlateClicks or {}) do
		unclickable[#unclickable + 1] = side
	end
	ns.Print(("plates kept on=%s (settings %s), names on plates: %s, unclickable: %s"):format(tostring(platesForced),
		FORCED_PLATE_CVARS.active and "held" or "not held", #onPlates > 0 and table.concat(onPlates, ", ") or "none",
		#unclickable > 0 and table.concat(unclickable, ", ") or "none"))
	local keptHere = {}
	for _, kind in ipairs(ns.PLATE_KINDS) do
		if KeptHere(kind) then
			keptHere[#keptHere + 1] = kind
		end
	end
	ns.Print(("dungeon enemy plates: %s"):format(ns.plates.ENEMY_CVARS.active and "held on" or "not held"))
	ns.Print(("pvp fights=%s"):format(tostring(InPvPFight())))
	ns.Print(("place=%s, kept up here=%s"):format(placeSuffix or "open world",
		#keptHere > 0 and table.concat(keptHere, ", ") or "none"))
	-- Friendly plates in dungeons and raids: each kind's choice, and whether
	-- its game settings are held off now (only in CineMode, out of fights).
	local instanceKinds = {}
	for _, kind in ipairs(ns.PLATE_INSTANCE_KINDS) do
		local set = ns.LOCKED_PLATE_SETS and ns.LOCKED_PLATE_SETS[kind]
		instanceKinds[#instanceKinds + 1] = ("%s=%s (%s)"):format(kind, tostring(ns.db["plateInstance" .. kind]),
			set and set.active and "held off" or "not held")
	end
	ns.Print("dungeon friendly plates: " .. table.concat(instanceKinds, ", ") .. (", in instance=%s"):format(tostring((IsInInstance()))))
	local function describe(unit)
		local name = UnitName(unit)
		local isPlayer, faction = UnitIsPlayer(unit), UnitFactionGroup(unit)
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
		-- (A raid marker: its index, and our kept one over the faded plate.)
		-- (And the game's: shown or not, and its textures, for a client that names it otherwise.)
		local okMark, mark = pcall(GetRaidTargetIndex, unit)
		mark = not okMark and "error" or (Known(mark) and tostring(mark) or "secret")
		local ours = plate and plate.UnitFrame and plate.UnitFrame.cinematicMarker
		local game = plate and plate.UnitFrame and plate.UnitFrame.RaidTargetFrame
		local gameText = "none"
		if type(game) == "table" and game.GetRegions then
			local ok, text = pcall(function()
				local list = {}
				for _, region in ipairs({ game:GetRegions() }) do
					-- (And its part of the sheet: whether a hidden one still holds the marker.)
					local coords = {}
					if region.GetTexCoord then
						for _, value in ipairs({ region:GetTexCoord() }) do
							coords[#coords + 1] = (issecretvalue and issecretvalue(value)) and "secret"
								or ("%.3f"):format(value)
						end
					end
					list[#list + 1] = tostring(region:GetTexture()) .. (ns.Flag(region:IsShown()) and "" or "(hidden)")
						.. (#coords > 0 and ("[" .. table.concat(coords, ",") .. "]") or "")
				end
				return (ns.Flag(game:IsShown()) and "shown" or "hidden") .. ("@%.2f "):format(game:GetAlpha())
					.. table.concat(list, "+")
			end)
			gameText = ok and text or "?"
		end
		local body = plate and plate.UnitFrame and plate.UnitFrame.cinematicBodyAlpha
		local marker = (" marker=%s game=%s kept=%s%s"):format(mark, gameText,
			ours and (ours:IsShown() and ("%.2f"):format(ours:GetAlpha()) or "hidden") or "none",
			body and (", name only (rest at %.2f)"):format(body) or "")
		return ("%s: kind=%s, alpha=%.2f, can attack=%s, player=%s, faction=%s%s"):format(
			Known(name) and tostring(name) or "?", tostring(PlateKind(unit)), PlateAlpha(unit, plate),
			tostring(UnitCanAttack("player", unit)),
			Known(isPlayer) and tostring(isPlayer) or "secret", Known(faction) and tostring(faction) or "secret", marker)
	end
	local plates = C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
	-- Plates the game has locked away from addons aren't in the usual list.
	local all = C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates(true) or {}
	local units = 0
	for i = 1, 40 do
		if UnitExists("nameplate" .. i) then
			units = units + 1
		end
	end
	ns.Print(("%d plates up (%d counting locked ones, %d nameplate units)"):format(#plates, #all, units))
	-- (Marked ones and ones up for their name alone first: the list is cut short.)
	local function Notable(plate)
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local ok, mark = pcall(GetRaidTargetIndex, unit)
		return (ok and mark ~= nil) or (plate.UnitFrame and plate.UnitFrame.cinematicBodyAlpha ~= nil) or false
	end
	local sorted = {}
	for _, plate in ipairs(plates) do
		if Notable(plate) then
			table.insert(sorted, 1, plate)
		else
			sorted[#sorted + 1] = plate
		end
	end
	plates = sorted
	for i, plate in ipairs(plates) do
		if i > 8 then break end
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local shown = plate.UnitFrame and ("%.2f"):format(plate.UnitFrame:GetAlpha()) or "-"
		local okPlate, plateAlpha = pcall(function() return ("%.2f"):format(plate:GetAlpha()) end)
		ns.Print(("  %s (unit %s, frame alpha %s, plate alpha %s)"):format(unit and describe(unit) or "?",
			tostring(unit), shown, okPlate and plateAlpha or "secret"))
	end
	-- What still shows on the plate of the unit under the mouse (all of the
	-- plate, not just its unit frame): a part outside the unit frame, or one
	-- ignoring its parent's alpha, shows through a faded plate.
	local overPlate = UnitExists("mouseover") and C_NamePlate and C_NamePlate.GetNamePlateForUnit
		and C_NamePlate.GetNamePlateForUnit("mouseover")
	if overPlate then
		local found = 0
		local function Key(object, fallback)
			local ok, key = pcall(object.GetParentKey, object)
			local name = object:GetName()
			return (ok and Known(key) and key) or (Known(name) and name) or fallback
		end
		local function Visit(object, path)
			if found >= 20 then return end
			local okShown, shown = pcall(object.IsVisible, object)
			if not (okShown and ns.Flag(shown)) then return end
			local okAlpha, alpha = pcall(object.GetEffectiveAlpha, object)
			alpha = okAlpha and Known(alpha) and alpha or nil
			local ignoring = object.IsIgnoringParentAlpha and ns.Flag(object:IsIgnoringParentAlpha())
			if (alpha and alpha > 0.01) or ignoring then
				local w, h = object:GetSize()
				local art = ""
				-- (A debuff icon's art is secret in fights.)
				local atlas = object.GetAtlas and object:GetAtlas()
				local texture = object.GetTexture and object:GetTexture()
				if type(atlas) ~= "nil" then
					art = " atlas " .. (Known(atlas) and tostring(atlas) or "secret")
				elseif object.GetTexture then
					art = " texture " .. (Known(texture) and tostring(texture) or "secret")
				end
				found = found + 1
				ns.Print(("  shows: %s (%s) alpha %s%s, %.0fx%.0f%s"):format(path, object:GetObjectType(),
					alpha and ("%.2f"):format(alpha) or "?", ignoring and " IGNORES PARENT ALPHA" or "",
					Known(w) and w or 0, Known(h) and h or 0, art))
			end
			if object.GetRegions then
				for i, region in ipairs({ object:GetRegions() }) do
					Visit(region, path .. "." .. Key(region, "region" .. i))
				end
			end
			if object.GetChildren then
				for i, child in ipairs({ object:GetChildren() }) do
					Visit(child, path .. "." .. Key(child, "child" .. i))
				end
			end
		end
		ns.Print(("mouseover %s's plate, what shows (plate alpha %.2f):"):format(
			tostring(UnitName("mouseover")), overPlate:GetAlpha()))
		Visit(overPlate, "plate")
		if found == 0 then
			ns.Print("  nothing")
		end
		local nameColor = ns.DescribePlateName(overPlate.UnitFrame)
		ns.Print("  name color: " .. (Known(nameColor) and nameColor or "secret"))
	elseif UnitExists("mouseover") then
		ns.Print("mouseover " .. tostring(UnitName("mouseover")) .. ": NO plate")
	end
	if UnitExists("target") then
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit("target")
		ns.Print("target " .. describe("target") .. (plate and ", has a plate" or ", NO plate"))
		local okFriend, friend = pcall(UnitIsFriend, "player", "target")
		local okReaction, reaction = pcall(UnitReaction, "player", "target")
		ns.Print(("  enemy=%s, friend=%s, reaction=%s, as %s, kept up=%s"):format(
			tostring(ns.IsEnemyUnit("target")), okFriend and tostring(friend) or "?",
			okReaction and tostring(reaction) or "?", tostring(ns.TargetNameRow("target")), tostring(TargetKeptUp())))
		if plate and ns.PlateRowNow then
			local okRow, row, at = pcall(ns.PlateRowNow, plate, "target")
			ns.Print(("  mark row now: %s (place %s of %s)%s"):format(okRow and tostring(row) or "error",
				tostring(at), ns.TargetMarkOrder and table.concat(ns.TargetMarkOrder(), ",") or "?",
				ns.UnitInBand and (", out of range " .. tostring(ns.UnitInBand("target", "OutOfRange"))) or ""))
		end
		local frame = plate and plate.UnitFrame
		if frame then
			ns.Print(("  plate shown=%s alpha=%.2f, frame shown=%s alpha=%.2f, health bar shown=%s"):format(
				tostring(plate:IsShown()), plate:GetAlpha(), tostring(frame:IsShown()), frame:GetAlpha(),
				tostring(frame.healthBar and frame.healthBar:IsShown())))
			-- The health bar's value and fill, for a bar that looks empty.
			local bar = frame.healthBar
			if type(bar) == "table" and bar.GetValue then
				local function Show(fn)
					local ok, a, b = pcall(fn)
					if not ok then
						return "?"
					end
					local shown = {}
					for _, value in ipairs({ a, b }) do
						if issecretvalue and issecretvalue(value) then
							shown[#shown + 1] = "secret"
						else
							shown[#shown + 1] = type(value) == "number" and ("%.2f"):format(value) or tostring(value)
						end
					end
					return table.concat(shown, "/")
				end
				local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
				local container = frame.HealthBarsContainer
				ns.Print(("  health value=%s range=%s bar alpha=%s visible=%s size=%s | fill=%s shown=%s alpha=%s"
					.. " size=%s color=%s | container shown=%s alpha=%s | UnitHealth=%s"):format(
					Show(function() return bar:GetValue() end), Show(function() return bar:GetMinMaxValues() end),
					Show(function() return bar:GetAlpha() end), Show(function() return bar:IsVisible() end),
					Show(function() return bar:GetSize() end), Show(function() return fill:GetTexture() end),
					Show(function() return fill:IsShown() end), Show(function() return fill:GetAlpha() end),
					Show(function() return fill:GetSize() end),
					Show(function() local r, g = fill:GetVertexColor() return r, g end),
					Show(function() return container:IsShown() end), Show(function() return container:GetAlpha() end),
					Show(function() return UnitHealth("target"), UnitHealthMax("target") end)))
			end
			ns.Print("  name color: " .. ns.DescribePlateName(frame))
			local parts, fields, healthFields = ns.DescribePlateParts(frame)
			ns.Print("  parts: " .. parts)
			ns.Print("  fields: " .. fields)
			ns.Print("  health bar fields: " .. healthFields)
			if ns.DescribePlateCastBar then -- (PlateCastStyle.lua)
				ns.Print("  cast bar: " .. ns.DescribePlateCastBar(frame))
			end
		end
	end
	-- Your personal resource bars' power half (Frames), and on Forever your
	-- own plate's fields, for finding power bars a client names otherwise.
	if ns.DescribePersonalPower then
		ns.Print("personal resource bars: " .. ns.DescribePersonalPower())
		if ns.DescribePersonalMana then ns.Print("  " .. ns.DescribePersonalMana()) end
		if ns.DescribeManaCost then ns.Print("  " .. ns.DescribeManaCost()) end
		if ns.DescribeManaText then ns.Print("  " .. ns.DescribeManaText()) end
		local own = PersonalPlate()
		if own and own.UnitFrame and ns.Reachable(own) then
			local _, fields = ns.DescribePlateParts(own.UnitFrame)
			ns.Print("  your plate's fields: " .. fields)
		end
		local display = _G.PersonalResourceDisplayFrame
		if display and ns.Reachable(display) then
			local _, fields = ns.DescribePlateParts(display)
			ns.Print("  the frame's fields: " .. fields)
		end
	end
	-- Every nameplate setting this client has, for comparing.
	local names = {}
	for _, name in ipairs({ "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowEnemies",
		"nameplateShowEnemyPlayers", "nameplateShowOnlyNames", "nameplateShowAll" }) do
		if GetCVar(name) ~= nil then
			names[#names + 1] = cvar(name)
		end
	end
	ns.Print(table.concat(names, ", "))
end

-- /cine plates: a short report a player can copy and paste to us, of why
-- the friendly plates near them show. Where they are, the friendly rows'
-- ticks (a rule says "rule"), and each friendly plate up now with what holds
-- it up: its row (kind), a group or pet row, the target fade, a duel.
function ns.PlatesReport()
	local out = {}
	local function Add(text) out[#out + 1] = text end
	local function Flag(value) return value and "yes" or "no" end
	local function Level(value) return ("%.2f"):format(tonumber(value) or 0) end
	Add(("Cinematic %s, %s"):format(ns.Version and ns.Version() or "?",
		ns.isRetail and "retail" or ("game " .. tostring(select(4, GetBuildInfo())))))
	local inInstance, instanceType = IsInInstance()
	Add(("CineMode=%s, steering plates=%s, place=%s (%s), group=%s, raid=%s, combat=%s, pvp fight=%s"):format(
		Flag(ns.lastCinematic), Flag(platesActive), placeSuffix or "open world",
		inInstance and tostring(instanceType) or "not in instance", Flag(ns.InGroup and ns.InGroup()),
		Flag(IsInRaid and IsInRaid()), Flag(InCombatLockdown()), Flag(InPvPFight())))
	Add(("Nameplates page on=%s%s, all plates kept on=%s, fade=%s, duel plates=%s (watching %s), heal vision plates=%s")
		:format(Flag(ns.db.handlePlates), ns.plates.alone and " (names on their own)" or "", Flag(platesForced), Level(ns.plates.level), Flag(ns.db.duelPlates),
		Flag(duels.watching), Flag(ns.Setting(ns.HEAL_VISION_TABS.PLATES))))
	local PREFIXES = { "plateAlways", "plateGroup", "plateCombat", "plateCombatPvP", "plateCinematic", "plateInCities",
		"plateInInstances", "plateInPvP", "plateInBGs", "plateTargetEnemy", "plateTargetFriendly" }
	for _, row in ipairs({ "Friends", "FriendlyMinions", "MyPet", "GroupMembers", "GroupMinions" }) do
		local ticks = {}
		if ns.RuleTest(PLATE_RULE_KEY[row]) then ticks[#ticks + 1] = "rule" end
		for _, prefix in ipairs(PREFIXES) do
			if ns.db[prefix .. row] then ticks[#ticks + 1] = prefix:gsub("^plate", "") end
		end
		local kind = unitRowLevel[row] == nil and row or nil -- (the unit rows have a level of their own)
		Add(("  %s: %s%s"):format(row, #ticks > 0 and table.concat(ticks, ",") or "none",
			kind and (" | fights=%s here=%s kept=%s"):format(Flag(ShownInFights(kind)), Flag(KeptHere(kind)),
				Level(keptLevel[kind])) or (" | level=%s"):format(Level(unitRowLevel[row]))))
	end
	local instance = {}
	for _, kind in ipairs(ns.PLATE_INSTANCE_KINDS) do
		instance[#instance + 1] = kind .. "=" .. tostring(ns.db["plateInstance" .. kind])
	end
	Add("  dungeons and raids: " .. table.concat(instance, ", "))
	local shown = 0
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local kind = type(unit) == "string" and PlateKind(unit)
		if (kind == "Friends" or kind == "FriendlyMinions") and plate ~= PersonalPlate() then
			-- (PlateAlphas gives the whole plate's alpha, then the body's and
			-- the name's shares of it: a hidden plate's body share is 1.)
			local alpha, bodyShare, nameShare = PlateAlphas(unit, plate)
			local body, name = (alpha or 0) * (bodyShare or 0), (alpha or 0) * (nameShare or 0)
			if body > 0.05 or name > 0.05 then
				shown = shown + 1
				if shown <= 12 then
					local rows = {}
					for _, row in ipairs({ "MyPet", "GroupMembers", "GroupMinions" }) do
						if InUnitRow(row, unit, kind) then rows[#rows + 1] = row end
					end
					local who = UnitName(unit)
					Add(("  %s (%s): plate %s, name %s | row %s, unit rows %s (%s), target %s, duel %s"):format(
						Known(who) and tostring(who) or "?", kind, Level(body), Level(name), Level(KindAlpha(unit, plate)),
						#rows > 0 and table.concat(rows, ",") or "none", Level(UnitRowAlpha(unit, kind, plate)),
						Level(TargetPlateLevel(plate)), Level(duels.Level(plate))))
				end
			end
		end
	end
	Add(("%d friendly plates showing%s"):format(shown, shown > 12 and " (first 12 listed)" or ""))
	ns.ShowWhyReport(table.concat(out, "\n"))
end

-- The Why window's Nameplates row (WhyPanel.lua): which kinds of plate show
-- here and now and why, as UpdatePlates decides it. Gives a status ("shown",
-- "partly", "hidden") and its reasons ({ state, text, page }).
-- (No new locals here: this file's main chunk is at Lua's 200.)
function ns.PlatesWhy()
	local out, page = {}, "Nameplates"
	local function Add(state, text, where)
		out[#out + 1] = { state = state, text = text, page = where or page }
	end
	if not ns.db.handlePlates then
		Add("on", L["The Nameplates page is off, so the game's own nameplate options decide"])
		return "shown", out
	end
	if not platesActive then
		Add("on", L["CineMode is off, so the game's own nameplate options decide"], "CineMode")
		return "shown", out
	end
	if ns.ChatCamImmersive and ns.ChatCamImmersive() then
		Add("block", L["Chat Cam's Ultra immersive hides them in a conversation"], "Cameras")
		return "hidden", out
	end
	local labels = { Enemies = "Enemy players", EnemyMinions = "Enemy minions", EnemyNPCs = "Hostile NPCs",
		EnemyMinor = "Minor hostile NPCs", NeutralNPCs = "Neutral NPCs", NeutralMinor = "Minor neutral NPCs",
		Friends = "Friendly players", FriendlyMinions = "Friendly minions", FriendlyNPCs = "Friendly NPCs" }
	local fighting, lingering = InCombatLockdown(), FightLingering()
	local shown, hidden = {}, {}
	for _, kind in ipairs(ns.PLATE_KINDS) do
		-- (In a fight: its fight ticks. Just after: those or its place's. Else its place's.)
		local up = (fighting and ShownInFights(kind)) or (not fighting and KeptHere(kind))
			or (lingering and ShownInFights(kind))
		local label = L[labels[kind] or kind]
		if ns.PlateTabOff(kind) then -- (its tab off: the game's own. Audit 2026-11-25)
			label = L["%s (its tab is off, so the game's own options decide)"]:format(label)
		elseif ns.follow.HoldsPlate(kind, fighting or lingering) then -- (its tab respects the game's: Plates/FollowGame.lua)
			label = L["%s (off in your game settings)"]:format(label)
		elseif ns.RuleTest(PLATE_RULE_KEY[kind]) then
			label = L["%s (by its rule)"]:format(label)
		end
		if up then shown[#shown + 1] = label else hidden[#hidden + 1] = label end
	end
	local when = (fighting and L["in this fight"]) or (lingering and L["just after a fight"])
		or L["here, out of combat"]
	if #shown > 0 then Add("on", L["Showing %s: %s"]:format(when, table.concat(shown, ", "))) out[#out].short = table.concat(shown, ", ") end
	if #hidden > 0 then Add("block", L["Hidden %s: %s"]:format(when, table.concat(hidden, ", "))) end
	-- (What keeps single plates up whatever their kind's row says.)
	-- (Or the game's option that keeps it off, by name: B227, 2026-12-27.)
	local target, stopped = TargetKeptUp(), ns.plates.TargetOptionWhy(fighting or lingering)
	if stopped then
		table.insert(out, 1, { state = "block", text = stopped, page = page })
	elseif target then
		Add("on", L["Your target's plate stays up (Your target row)"])
	end
	local rowLabels = { MyPet = "Your pet's plate", GroupMembers = "Group members' plates",
		GroupMinions = "Group members' minions' plates", QuestMobs = "Quest mobs' plates",
		NearbyEnemies = "Plates of enemies near you", ServiceNPCs = "Service NPCs' plates",
		RecentAllies = "Recent allies' plates", TRP3Players = "TRP3 players' plates",
		FriendsFighting = "Fighting friendly players' plates" }
	for row, level in pairs(unitRowLevel) do
		if level > 0.5 and rowLabels[row] then
			Add("on", L["%s stay up (their own row)"]:format(L[rowLabels[row]]), row == "QuestMobs" and "Quest Vision" or page)
		end
	end
	if MarkersKeptUp() then Add("on", L["Plates with a raid marker stay up (Raid markers row)"]) end
	-- (Names kept on plates, the rest of the plate hidden: the Names grid's rows.)
	local named = {}
	for key, label in pairs(ns.plates.NAME_ROW_LABELS) do
		if (nameLevel[key] or 0) > 0.5 then named[#named + 1] = L[label] end
	end
	if #named > 0 then
		table.sort(named)
		Add("on", L["Names rows keep names on their plates and hide the rest: %s"]:format(
			table.concat(named, ", ")))
	end
	if placeSuffix == "Instances" then
		Add("off", L["In dungeons and raids the game doesn't let addons fade friendly plates, so the Friendly plates " ..
			"in dungeons and raids setting decides them"])
		if ns.InGroup() then
			for _, kind in ipairs(ns.PLATE_INSTANCE_KINDS) do
				if ns.db["plateGroup" .. kind] then
					Add("on", L["%s: Grouped is ticked, so they show here while you're in a group"]:format(
						L[labels[kind] or kind]))
				end
			end
		end
	end
	if #hidden > 0 then
		Add("off", L["Tick a kind's row for where you are, or for fights, to show it"])
	end
	return (#hidden == 0 and "shown") or ((#shown == 0 and not target) and "hidden") or "partly", out
end

-- /cine why's words for the game's option that keeps your target without its nameplate (its row set to show it), or nil;
-- then whether that option leaves only the name.
function ns.plates.TargetOptionWhy(fight)
	if ns.plates.off or not UnitRowWanted("YourTarget") then return nil end
	local cvar, nameOnly = ns.follow.TargetOption(fight)
	if not cvar then return nil end
	return (nameOnly and L["The game's option %s is on, so your target shows only its name"]
		or L["The game's option %s is off, so your target has no nameplate"]):format(ns.follow.OptionName(cvar)), nameOnly
end

-- The kinds of nameplate, as the Why window calls them.
ns.plates.KIND_LABELS = { Enemies = "Enemy players", EnemyMinions = "Enemy minions", EnemyNPCs = "Hostile NPCs",
	EnemyMinor = "Minor hostile NPCs", NeutralNPCs = "Neutral NPCs", NeutralMinor = "Minor neutral NPCs",
	Friends = "Friendly players", FriendlyMinions = "Friendly minions", FriendlyNPCs = "Friendly NPCs" }

-- The Names grid's rows that keep names on plates, as the Why window calls them.
ns.plates.NAME_ROW_LABELS = { Friends = "Friendly players", FriendlyMinions = "Friendly players' minions",
	GroupMembers = "Group members", GroupMinions = "Group members' minions", Enemies = "Enemy players",
	EnemyMinions = "Enemy players' minions", HostileNPCs = "Hostile NPCs", NeutralNPCs = "Neutral NPCs",
	FriendlyNPCs = "Friendly NPCs", ServiceNPCs = "Service NPCs", YourTarget = "Target", RecentAllies = "Recent allies",
	TRP3Players = "TRP3 players", FriendsFighting = "Fighting" }

-- The Why window's rows under Nameplates: each nameplate showing now (and
-- your target's, hidden or not), with what holds it up, as PlateAlphas works
-- it out: its kind's row (which ticks), a unit row (your pet, your group),
-- your target's row, a duel, Quest Vision, or a name kept on it by a Names
-- row. Gives { key, title, status, reasons = { state, text, page } } each,
-- showing ones first. Empty while the game's own options decide.
-- only: just that plate, hidden or not (Inspect on a unit: ns.PlateUnitWhy).
-- (No new locals here: this file's main chunk is at Lua's 200.)
function ns.PlateItemsWhy(only)
	local items = {}
	if not (ns.db.handlePlates and platesActive and C_NamePlate and C_NamePlate.GetNamePlates)
		or (ns.ChatCamImmersive and ns.ChatCamImmersive()) then
		return items
	end
	local page = "Nameplates"
	local kindLabels = ns.plates.KIND_LABELS
	local unitRowLabels = { MyPet = "Your pet", GroupMembers = "Group members", GroupMinions = "Group members' minions",
		NearbyEnemies = "Nearby enemies", ServiceNPCs = "Service NPCs", RecentAllies = "Recent allies",
		TRP3Players = "TRP3 players", FriendsFighting = "Fighting" }
	local placeLabels = { Cities = "Cities", Instances = "Dungeons and raids", PvP = "PvP", BGs = "Battlegrounds" }
	local nameLabels = ns.plates.NAME_ROW_LABELS
	local fighting, lingering = InCombatLockdown(), FightLingering()
	local stopped, stoppedName = ns.plates.TargetOptionWhy(fighting or lingering)
	-- A row's boxes that apply right now, in words (a rule: just that).
	local function Ticks(row, fight)
		if ns.RuleTest(PLATE_RULE_KEY[row]) then
			return L["its rule"]
		end
		local words = {}
		if ns.db["plateAlways" .. row] then words[#words + 1] = L["Always"] end
		if ns.db["plateGroup" .. row] and ns.InGroup() then words[#words + 1] = L["Grouped"] end
		if fight then
			if ns.db["plateCombat" .. row] then words[#words + 1] = L["In combat"] end
			if ns.db["plateCombatPvP" .. row] and InPvPFight() then words[#words + 1] = L["In PvP combat"] end
		else
			if ns.db[placeSuffix and ("plateIn" .. placeSuffix .. row) or ("plateCinematic" .. row)] then
				words[#words + 1] = L[placeSuffix and placeLabels[placeSuffix] or "Open world"]
			end
			local facts = ns.RuleFactsNow()
			if not facts.combat and (ns.db["plateTargetEnemy" .. row] and facts.enemy or ns.db["plateTargetFriendly" .. row] and facts.friendly) then
				words[#words + 1] = L["Target"]
			end
		end
		return #words > 0 and table.concat(words, ", ") or L["a box on its row"]
	end
	for _, plate in ipairs(only and { only } or C_NamePlate.GetNamePlates()) do
		local unit = ns.Reachable(plate) and plate ~= PersonalPlate()
			and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
		if type(unit) == "string" then
			local kind = PlateKind(unit)
			local alpha, bodyShare, nameShare, markShare = PlateAlphas(unit, plate)
			local body, name, mark = alpha * bodyShare, alpha * nameShare, alpha * markShare
			local target = IsTarget(unit)
			local status = (alpha <= 0.05 and "hidden") or (body > 0.05 and "shown") or "partly"
			local why = target and (stoppedName or body <= 0.05) and stopped or nil -- (the game's option, by name)
			if why and stoppedName and status == "shown" then status = "partly" end
			if status ~= "hidden" or target or only then
				local reasons = {}
				local function Add(state, text, where)
					reasons[#reasons + 1] = { state = state, text = text, page = where or page }
				end
				local kindLabel = L[kind and kindLabels[kind] or "Unknown kind"]
				-- The whole plate: its kind's row, then what adds to it.
				if ns.SoftPlateHidden(unit) then
					Add("block", L["Quest Vision's look for things to interact with gave it this plate, kept hidden"], "Quest Vision")
				elseif not kind then
					Add(body > 0.05 and "on" or "block", L["The game won't say what kind of unit this is right now, so it " ..
						"goes by the fade every plate shares"])
				else
					local fight = fighting and ShownInFights(kind)
					local here = not fighting and KeptHere(kind)
					local after = not fighting and lingering and ShownInFights(kind)
					if fight or here then
						Add("on", L["Its row, %s, shows it: %s"]:format(kindLabel, Ticks(kind, fighting)))
					elseif after then
						Add("on", L["Its row, %s, shows it in fights (%s), and the Calm Timer after the fight is still running"]
							:format(kindLabel, Ticks(kind, true)))
					else
						Add(body > 0.05 and "off" or "block", L["Its row, %s, has nothing ticked that applies right now"]
							:format(kindLabel))
					end
					for _, row in ipairs({ "MyPet", "GroupMembers", "GroupMinions", "NearbyEnemies", "ServiceNPCs",
						"RecentAllies", "TRP3Players", "FriendsFighting" }) do
						if (unitRowLevel[row] or 0) > 0.05 and InUnitRow(row, unit, kind, plate) then
							Add("on", L["The %s row keeps it up, whatever its kind's row says: %s"]:format(L[unitRowLabels[row]],
								Ticks(row, fighting)))
						end
					end
					if unitRowLevel.QuestMobs > 0.05 and ns.QuestMobsShow("plate") and InUnitRow("QuestMobs", unit, kind) then
						Add("on", L["Quest Vision keeps the plates of mobs you need for a quest"], "Quest Vision")
					end
				end
				if not why and target and ns.HasTarget() and AlwaysShownTarget(unit) then
					Add("on", L["It's your target, and the Your target row keeps your target's plate up: %s"]
						:format(Ticks("YourTarget", fighting)))
				elseif plate == targetHidden.plate and targetHidden.level < 0.95 then
					Add("block", L["It's your target, and the Your target row leaves its plate out here"])
				end
				if leavingTargets[plate] and TargetPlateLevel(plate) > 0.05 then
					Add("on", L["It was your target a moment ago, and is fading back out"])
				end
				if duels.Level(plate) > 0.05 then
					Add("on", L["Duel Vision shows the two players of a duel near you"], "Duel Vision")
				end
				-- (What holds its name down: the All names row, or your target's
				-- Names rule. 2026-11-24.)
				if platesForced and not NameKeptHere("AllNames", fighting) then
					Add("block", L["Names: the All names row hides every name here"])
				end
				if target and platesForced and ns.TargetNameRow(unit) and ns.RuleTest(ns.NameRuleKey("YourTarget"))
					and not ns.NameTabOff("YourTarget") and (nameLevel.YourTarget or 0) < 0.95 then -- (Audit 2026-11-25)
					Add("block", L["Names: the Target names rule hides your target's name, whatever its kind's rows say"])
				end
				-- Its name alone, kept by a Names row.
				if name > 0.05 and platesForced then
					local group = kind and KIND_NAME_GROUP[kind]
					if group and (nameLevel[group] or 0) > 0.05 then
						Add("on", L["Names: the %s row keeps its name on its plate"]:format(L[nameLabels[group] or group]))
					end
					for _, row in ipairs(ns.UNIT_NAME_ROWS) do
						if (nameLevel[row] or 0) > 0.05 and kind and InUnitRow(row, unit, kind) then
							Add("on", L["Names: the %s row keeps its name on its plate"]:format(L[nameLabels[row]]))
						end
					end
					if target and ns.TargetNameRow(unit) and (nameLevel.YourTarget or 0) > 0.05
						and not (ns.HasTarget() and AlwaysShownTarget(unit)) then
						Add("on", L["Names: the Target row keeps your target's name on its plate"])
					end
					if (nameLevel.YourMouseover or 0) > 0.05 and ns.plates.HoverLevel(plate) > 0.05 then
						Add("on", L["Names: the Mouseover names row shows its name while your mouse is on it"])
					end
					if (kind == "FriendlyNPCs" or kind == "NeutralNPCs") and (nameLevel.ServiceNPCs or 0) > 0.05
						and ns.PlateServiceMatch(plate, unit) then
						Add("on", L["Names: the Service NPCs row keeps its name or title on its plate"])
					end
					if unitRowLevel.QuestMobs > 0.05 and ns.QuestMobsShow("name") and kind and InUnitRow("QuestMobs", unit, kind) then
						Add("on", L["Quest Vision keeps the names of mobs you need for a quest"], "Quest Vision")
					end
				end
				if mark > 0.05 then
					Add("on", L["Quest Vision's quest mark shows over it"], "Quest Vision")
				end
				if status == "partly" then
					table.insert(reasons, 1, { state = "on", page = page,
						text = L["Only its name shows: the rest of the plate is hidden"] })
				end
				local doing = false
				for _, reason in ipairs(reasons) do doing = doing or reason.state == "on" end
				if status ~= "hidden" and not doing then
					table.insert(reasons, 1, { state = "on", page = page, text = L["It's fading in or out right now"] })
				end
				-- (Inspect pauses these two rows, so it says so.)
				if only and ns.plates.HoverWanted() then
					Add("off", L["The Mouseover row shows its plate while your mouse is on it (paused while you pick)"])
				end
				if only and ns.plates.HoverNameWanted() then
					Add("off", L["Names: the Mouseover names row shows its name while your mouse is on it (paused while you pick)"])
				end
				if why then table.insert(reasons, 1, { state = "block", page = page, text = why }) end
				if not plate.UnitFrame then
					Add("off", L["Another addon draws this plate, so Cinematic can only fade it if that addon is supported"],
						"Addon Support")
				end
				local okName, who = pcall(UnitName, unit)
				local okGuid, guid = pcall(UnitGUID, unit)
				local known = okName and Known(who) and type(who) == "string" and who ~= ""
				items[#items + 1] = {
					key = okGuid and Known(guid) and type(guid) == "string" and guid or tostring(plate),
					title = known and ("%s (%s)"):format(who, kindLabel) or kindLabel,
					status = status, reasons = reasons,
				}
			end
		end
	end
	local order = { shown = 1, partly = 2, hidden = 3 }
	table.sort(items, function(a, b)
		if a.status ~= b.status then return order[a.status] < order[b.status] end
		if a.title ~= b.title then return a.title < b.title end
		return a.key < b.key
	end)
	if only then return items end
	for i = #items, 41, -1 do items[i] = nil end -- (a city's worth: the first 40)
	-- Your target with no plate at all, a Names row wanting its name: the
	-- game's cap of about 40 plates left it out (rule
	-- forever.plate.cap-skips-target, 2026-11-29). First, past the cut.
	local okPlate, targetPlate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
	-- (Or one of the game's options keeps it off: that, by name. Yourself: never a plate, crowd or not, rule
	-- forever.plate.none-for-yourself.)
	if platesForced and ns.HasTarget() and okPlate and targetPlate == nil and ns.TargetNameRow("target")
		and (stopped or (nameLevel.YourTarget or 0) > 0.05) and not Ask(UnitIsUnit, "target", "player") then
		local okName, who = pcall(UnitName, "target")
		local known = okName and Known(who) and type(who) == "string" and who ~= ""
		table.insert(items, 1, {
			key = "target-no-plate",
			title = known and ("%s (%s)"):format(who, L["Target"]) or L["Target"],
			status = "hidden",
			reasons = { { state = "block", page = page, text = stopped or L["The game gave your target no nameplate: it shows " ..
				"about 40 at most, and in a crowd your target can be left out. Names sit on plates, so its name can't show"] } },
		})
	end
	return items
end

-- Inspect's card for one unit (UI/Why.lua): its title, status and reasons, for its nameplate and the name
-- on it, as it is now. plate: its own, or nil when it has none. Only while Inspect points at it or its card is up.
function ns.PlateUnitWhy(unit, plate)
	local kind = PlateKind(unit)
	local label = L[kind and ns.plates.KIND_LABELS[kind] or "Unknown kind"]
	local okName, who = pcall(UnitName, unit)
	local title = okName and Known(who) and type(who) == "string" and who ~= "" and ("%s (%s)"):format(who, label) or label
	local page = "Nameplates"
	if not plate then
		local text
		if Ask(UnitIsUnit, unit, "player") then
			text = L["It's you: the game gives your own character no nameplate here"]
		elseif Ask(UnitIsDead, unit) then
			text = L["It's dead: the game gives the dead no nameplate, and draws any name itself"]
		elseif placeSuffix == "Instances" and Ask(UnitIsFriend, "player", unit) then
			text = L["In dungeons and raids the game doesn't let addons fade friendly plates, so the Friendly plates " ..
				"in dungeons and raids setting decides them"]
		else
			text = Ask(UnitIsUnit, unit, "target") and ns.plates.TargetOptionWhy(InCombatLockdown() or FightLingering())
				or L["The game gave it no nameplate: its kind is off in the game's nameplate options, it's too far away, " ..
					"or about 40 others are up"]
		end
		return title, "hidden", { { state = "block", text = text, page = page } }
	end
	local item = ns.PlateItemsWhy(plate)[1]
	local status, reasons
	if item then
		title, status, reasons = item.title, item.status, item.reasons
	else -- (the page or CineMode off, Chat Cam's Ultra immersive: the same for every plate)
		status, reasons = ns.PlatesWhy()
	end
	-- (What makes its name the size it is, while ours is drawn.)
	local text = ns.PlateNameState and select(5, ns.PlateNameState(plate))
	if text and text.drawn and status ~= "hidden" then
		for _, line in ipairs(ns.PlateNameWhyLines(text)) do
			reasons[#reasons + 1] = { state = "on", text = L["Name: %s"]:format(line), page = "Name Style" }
		end
	end
	return title, status, reasons
end

-- One line of a unit's debuffs for /cine debug duels: name, spell id,
-- duration and time left (whether other players' are readable, for the
-- duel plates' crowd-control icon).
local function PrintDebuffs(unit)
	local list, why = duels.Debuffs(unit)
	if not list then
		ns.Print("    debuffs: " .. why)
		return
	end
	local now, parts = GetTime(), {}
	local function Show(value)
		return Known(value) and tostring(value) or "secret"
	end
	for _, aura in ipairs(list) do
		local left = aura.expirationTime
		if Known(left) and type(left) == "number" then
			left = left > 0 and ("%.1fs left"):format(left - now) or "no end"
		else
			left = Show(left)
		end
		parts[#parts + 1] = ("%s #%s %ss %s"):format(Show(aura.name), Show(aura.spellId), Show(aura.duration), left)
	end
	ns.Print(("    debuffs (%s): %s"):format(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and "C_UnitAuras" or "UnitDebuff",
		#parts > 0 and table.concat(parts, "; ") or "none"))
	local held = duels.HeldBy(unit)
	ns.Print("    crowd control icon: " .. (held and Show(held.name) or "none"))
end

-- For /cine debug duels: whether duels are watched (or why not), and each
-- friendly player in combat with a plate, against the others, with their
-- debuffs (and your target's).
function ns.PrintDuelsDebug()
	local why = duels.NotWatchingWhy()
	ns.Print(("duel plates: on=%s, watching=%s%s%s, for markers=%s, friendly plates=%s/%s, click-through=%s"):format(
		tostring(duels.on), tostring(duels.watching), why and (" (" .. why .. ")") or "",
		duels.test and (", PRETEND DUELS for %.0fs more"):format(duels.test.stopAt - GetTime()) or "",
		tostring(MarkersHiddenOverFriends()),
		tostring(GetCVar("nameplateShowFriends")), tostring(GetCVar("nameplateShowFriendlyPlayers")),
		tostring(C_NamePlate and C_NamePlate.GetNamePlateFriendlyClickThrough
			and C_NamePlate.GetNamePlateFriendlyClickThrough())))
	-- A duelist's health bar, for one that looks empty (0 hp).
	local function BarState(plate, unit)
		local frame = plate and plate.UnitFrame
		if frame and ns.Reachable(frame) then
			local bar, box = frame.healthBar, frame.HealthBarsContainer
			local function Show(fn)
				local ok, x, y = pcall(fn)
				if not ok then return "?" end
				local out = {}
				for _, v in ipairs({ x, y }) do
					out[#out + 1] = (issecretvalue and issecretvalue(v)) and "secret"
						or (type(v) == "number" and ("%.2f"):format(v) or tostring(v))
				end
				return table.concat(out, "/")
			end
			local fill = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
			ns.Print(("    frame alpha=%s body=%s | bar value=%s range=%s shown=%s alpha=%s size=%s"
				.. " | fill tex=%s shown=%s alpha=%s size=%s color=%s | box shown=%s alpha=%s | unit hp=%s"):format(
				Show(function() return frame:GetAlpha() end), tostring(frame.cinematicBodyAlpha),
				Show(function() return bar:GetValue() end), Show(function() return bar:GetMinMaxValues() end),
				Show(function() return bar:IsShown() end), Show(function() return bar:GetAlpha() end),
				Show(function() return bar:GetSize() end), Show(function() return fill:GetTexture() end),
				Show(function() return fill:IsShown() end), Show(function() return fill:GetAlpha() end),
				Show(function() return fill:GetSize() end),
				Show(function() local r, g = fill:GetVertexColor() return r, g end),
				Show(function() return box:IsShown() end), Show(function() return box:GetAlpha() end),
				Show(function() return UnitHealth(unit), UnitHealthMax(unit) end)))
			if ns.DescribePlateParts then
				ns.Print("    parts: " .. tostring((ns.DescribePlateParts(frame))))
			end
		end
	end
	-- (Your target's plate held down by the Target section's Nameplates row:
	-- under a duel, it used to empty a duelist's plate.)
	ns.Print(("your target's plate: kept up=%s, held down=%s (level %.2f, on %s), fade %.2f"):format(
		tostring(TargetKeptUp()), tostring(TargetHeldDown()), targetHidden.level,
		targetHidden.plate and (targetHidden.plate.namePlateUnitToken or (targetHidden.plate.UnitFrame
		and targetHidden.plate.UnitFrame.unit) or "a plate") or "none", targetFade.level))
	local found, fighters = duels.Scan()
	ns.Print(("%d friendly players in combat with a plate"):format(#fighters))
	for i, a in ipairs(fighters) do
		if i > 10 then break end
		local canAttack = {}
		for _, b in ipairs(fighters) do
			if b ~= a then
				local ok, value = pcall(UnitCanAttack, a.unit, b.unit)
				canAttack[#canAttack + 1] = ("%s=%s"):format(Known(b.name) and tostring(b.name) or "?",
					ok and (Known(value) and tostring(value) or "secret") or "error")
			end
		end
		local info = found[a.plate]
		ns.Print(("  %s (%s)%s, can attack: %s, shown %.2f"):format(Known(a.name) and tostring(a.name) or "?",
			a.unit, info and (" DUELING (color " .. info.pair.color .. ")") or "",
			#canAttack > 0 and table.concat(canAttack, ", ") or "-", duels.Level(a.plate)))
		BarState(a.plate, a.unit)
		PrintDebuffs(a.unit)
	end
	-- Plates shown as duelists but not in combat (pretend duels), health only.
	local listed = {}
	for _, a in ipairs(fighters) do listed[a.plate] = true end
	for plate, info in pairs(duels.shown) do
		if not listed[plate] then
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			ns.Print(("  %s (%s) DUELING, out of combat, shown %.2f"):format(tostring(info.name), tostring(unit),
				duels.Level(plate)))
			if unit then BarState(plate, unit) end
		end
	end
	-- (Your target too, so other players' debuffs can be checked without a duel.)
	if Ask(UnitExists, "target") and not Ask(UnitIsUnit, "target", "player") then
		local name = UnitName("target")
		ns.Print(("target %s:"):format(Known(name) and tostring(name) or "?"))
		PrintDebuffs("target")
	end
	ns.Print(("duel lines: %s / %s (the game's own; nil: English used)"):format(tostring(DUEL_WINNER),
		tostring(DUEL_FLED)))
	ns.Print("last system line: " .. tostring(duels.lastSystem))
	local result = duels.lastResult
	ns.Print(result and ("last result caught %.0fs ago from %s: %s"):format(GetTime() - result.at, result.source,
		result.text) or "no duel result caught yet")
	for _, pair in pairs(duels.pairs) do
		if pair.endedAt then
			ns.Print(("  %s %s %s %.0fs ago"):format(tostring(pair.winner), pair.fled and "saw off" or "beat",
				tostring(pair.loser), GetTime() - pair.endedAt))
		end
	end
	-- Your own duel, for the Cards page's Duel card.
	local mine = duels.Mine()
	ns.Print(("your duel: %s; Duel card row %s, Card Vision %s, hide others %s"):format(
		mine and ("with %s, %s %.0fs ago"):format(tostring(mine.other),
			mine.started and ("started by " .. mine.source) or "not started, asked", GetTime() - mine.at) or "none",
		tostring(ns.Setting("cardDuelOn")), tostring(ns.Setting("cards")), tostring(ns.Setting("duelHideOthers"))))
	ns.Print(("duel events (now %.1f), system lines only while dueling:"):format(GetTime()))
	for _, line in ipairs(duels.log) do ns.Print("  " .. line) end
	if #duels.log == 0 then ns.Print("  none yet") end
end

-- As a fight starts that CineMode leaves for (Exit CineMode's In combat),
-- just before lockdown: the hold that keeps every plate on is let go, your own
-- plate settings back. Left for the next pass it couldn't be (plate settings
-- can't change in a fight), and kinds you have switched off in the game,
-- friendly players' say, stayed up in full all through the fight.
-- (On ns.plates: this file's main chunk is at Lua's 200 locals.)
function ns.plates.LetGoForFight()
	if ns.plates.ENEMY_CVARS.active and not InCombatLockdown() then
		ns.plates.HoldEnemies(false)
		ns.plates.seen.at = nil
	end
	if FORCED_PLATE_CVARS.active and not InCombatLockdown() then
		-- (Friendly players' plates you switched off: yours back, the set left
		-- on, so the first pass after the fight doesn't put them up.)
		ns.plates.FriendsYours(false)
		platesForced = false
		ns.ApplyCVarSet(FORCED_PLATE_CVARS, false)
		ns.ApplyCVarSet(ns.plates.FRIEND_BODY_CVARS, false)
		ns.ApplyCVarSet(ns.plates.FRIEND_MINION_CVARS, false)
		if not ns.CVarIsYoursNow("nameplateShowFriendlyPlayers") then
			ns.ApplyCVarSet(ns.plates.FRIEND_PLAYER_CVARS, false)
		end
		ns.plates.seen.at = nil -- (the next pass runs in full)
	end
end

function ns.ShowPlatesNow()
	if ns.plates.off and not InCombatLockdown() then
		ns.ApplyCVarSet(PLATE_CVARS, false)
		ns.plates.off = false
		ns.plates.level = 0
		-- (Settings it shared with the locked friendly plates' switches went
		-- back with it: those go on again afresh.)
		for _, set in pairs(ns.LOCKED_PLATE_SETS or {}) do
			if set.active then
				ns.ApplyCVarSet(set, false)
				ns.ApplyCVarSet(set, true)
			end
		end
	end
end

-- Each row's game settings (older and newer clients' names, and the pets,
-- guardians and totems a Minions row covers). Anything ticked in a row
-- switches them on for good, and its parent's too (Minions and Minor need
-- their units' plates on); unticking leaves them alone. The game has one
-- switch for all enemy plates, so both enemy rows turn it on. Nameplate
-- settings can't change in a fight: then it happens once the fight ends.
local PLATE_KIND_CVARS = {
	Enemies = { "nameplateShowEnemies", "nameplateShowEnemyPlayers" },
	EnemyNPCs = { "nameplateShowEnemies" },
	NeutralNPCs = { "nameplateShowEnemies" },
	EnemyMinions = {
		"nameplateShowEnemyMinions", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians",
		"nameplateShowEnemyTotems",
	},
	EnemyMinor = { "nameplateShowEnemyMinus" },
	NeutralMinor = { "nameplateShowEnemyMinus" },
	Friends = { "nameplateShowFriends", "nameplateShowFriendlyPlayers" },
	FriendlyMinions = {
		"nameplateShowFriendlyMinions", "nameplateShowFriendlyPets", "nameplateShowFriendlyGuardians",
		"nameplateShowFriendlyTotems",
		-- (newer clients' names)
		"nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets",
		"nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems",
	},
	FriendlyNPCs = { "nameplateShowFriendlyNPCs" },
}
local PLATE_ROW_PARENT = { EnemyMinions = "Enemies", EnemyMinor = "EnemyNPCs", NeutralMinor = "NeutralNPCs",
	FriendlyMinions = "Friends" }
-- The unit rows go by their units' kinds (your target's could be any: none).
local UNIT_ROW_KIND = { MyPet = "FriendlyMinions", GroupMembers = "Friends", GroupMinions = "FriendlyMinions",
	NearbyEnemies = "EnemyNPCs", ServiceNPCs = "FriendlyNPCs", RecentAllies = "Friends", TRP3Players = "Friends", -- (enemy players' too: EnablePlateRow)
	FriendsFighting = "Friends" }
local pendingPlateRows = {}
-- (names: the Names tabs' boxes unticked in the fight, ns.EnsureNameRows.)
function ns.plates.NamesPending(box)
	pendingPlateRows.names = pendingPlateRows.names or {}
	pendingPlateRows.names[box] = true
end

-- The Game Settings page: the HUD row that sets your own value of a name or
-- plate setting (SetOwnValue wrote it: cvarsOurs), as its id (name:<row>,
-- plate:<row>) and its label; nil when no row does. Yours there follows the
-- row, so the page links to it instead of setting it.
function ns.CVarRowOwner(cvar)
	local keep = ns.chardb or ns.db
	if not (keep and keep.cvarsOurs and keep.cvarsOurs[cvar] ~= nil) then
		return nil
	end
	if cvar == NPC_ALL then
		return ns.NameRuleKey("NeutralNPCs"), L["Neutral NPCs"]
	end
	for _, group in ipairs(ns.NAME_GROUPS) do
		for _, each in ipairs(group.cvars) do
			if each == cvar then return ns.NameRuleKey(group.key), group.label end
		end
	end
	for _, kind in ipairs({ { "Enemies", "Enemy players" }, { "EnemyNPCs", "Enemy NPCs" },
		{ "EnemyMinions", "Minions" }, { "EnemyMinor", "Minor enemies" }, { "Friends", "Friendly players" },
		{ "FriendlyNPCs", "Friendly NPCs" }, { "FriendlyMinions", "Minions" } }) do
		for _, each in ipairs(PLATE_KIND_CVARS[kind[1]]) do
			if each == cvar then return "plate:" .. kind[1], L[kind[2]] end
		end
	end
end

-- Whether the player's own settings show a kind's plates (out of fights:
-- with "Always show nameplates" off they show only in fights). Settings this
-- client doesn't have count as on.
local function OwnKindShown(kind)
	if not InCombatLockdown() and OwnValue("nameplateShowAll") == "0" then
		return false
	end
	for _, row in ipairs({ kind, PLATE_ROW_PARENT[kind] }) do
		for _, cvar in ipairs(PLATE_KIND_CVARS[row]) do
			local value = OwnValue(cvar)
			if value ~= nil and tonumber(value) == 0 then
				return false
			end
		end
	end
	return true
end
ns.plates.OwnKindShown = OwnKindShown -- (a kind whose tab is off: RuleSays. Audit 2026-11-25)

-- Whether a unit would have a plate up without Quest Vision's soft targeting
-- (see QuestGlow): always in CineMode (every plate is kept on there, its fade
-- deciding), elsewhere if your own settings show its kind.
function ns.PlateShownAnyway(unit)
	if platesForced then
		return true
	end
	local kind = PlateKind(unit)
	if kind and ns.plates.ENEMY_CVARS.active and ns.plates.ENEMY_KINDS[kind] then return true end
	return not kind or OwnKindShown(kind)
end

-- Whether this client has any of a row's nameplate settings.
function ns.HasPlateSettings(kind)
	if kind:find("Target$") or kind == "YourMouseover" then
		return true
	end
	for _, cvar in ipairs(PLATE_KIND_CVARS[UNIT_ROW_KIND[kind] or kind]) do
		if GetCVar(cvar) ~= nil then
			return true
		end
	end
	return false
end

-- Friendly players' plates (nameplateShowFriendlyPlayers) are written for the
-- account only by a Friends or Group members row ticked for the open world
-- (or with a rule), never by another place's column (dungeons and raids, PvP,
-- battlegrounds, PvP fights), Friendly plates in dungeons and raids, or a
-- minions row (Friends is their parent: their plates need nameplateShowFriends,
-- not this). Those hold it on only there, by FRIEND_PLAYER_CVARS (UpdatePlates);
-- in dungeons and raids (Dungeons & raids tab on) only in CineMode, as
-- Friendly plates in dungeons and raids says (FriendPlayersHere).
-- Till 2026-12-03 any of them wrote it on for good, and the defaults tick
-- several: friendly player plates were on everywhere out of CineMode, the
-- costliest plates in a city crowd (40 of 40, rebuilt ~46 times a second).
local FRIEND_PLAYERS = "nameplateShowFriendlyPlayers"
local OPEN_WORLD_COLUMNS = { "plateAlways", "plateGroup", "plateCombat", "plateCinematic", "plateInCities",
	"plateTargetEnemy", "plateTargetFriendly" }
function ns.plates.FriendPlayersOpenWorld()
	for _, row in ipairs({ "Friends", "GroupMembers" }) do
		-- (A tab respecting your game settings writes none of them.)
		if not ns.PlateTabOff(row) and not ns.follow.Plates(row) then
			if ns.RuleTest(PLATE_RULE_KEY[row]) then return true end
			for _, prefix in ipairs(OPEN_WORLD_COLUMNS) do
				if ns.db[prefix .. row] then return true end
			end
		end
	end
	return false
end

-- A setting of yours another addon switched off, on again: where ours is
-- written over it, ours; else your own value, with no note of ours.
function ns.plates.PutBackOn(cvar)
	local ours = (ns.chardb or ns.db).cvarsOurs
	if ours and ours[cvar] ~= nil then return SetOwnValue(cvar, "1") end
	if GetCVar(cvar) == nil then return end
	if ns.IsCVarHeld(cvar) then
		ns.db.savedCVars[cvar] = "1"
	elseif GetCVar(cvar) ~= "1" then
		SetCVar(cvar, "1")
	end
	ns.follow.Changed()
end

-- Whether none of the rows writes this setting of the player's now.
function ns.plates.NoRowWrites(cvar)
	return ns.plates.RowsStillWant(cvar) == false or ns.follow.KeepsName(cvar)
end

-- A page's Respect Blizzard setting ticked (Plates/FollowGame.lua): what the
-- rows wrote that none writes now goes back to the player's own. One a fight
-- won't take keeps its note: follow.Own reads the player's under it, and the
-- logout gives it back.
function ns.plates.GiveBackRows()
	local ours, before = (ns.chardb or ns.db).cvarsOurs, ns.OwnCVarsBefore()
	local back = {}
	for cvar, value in pairs(ours or {}) do
		if ns.plates.NoRowWrites(cvar) then back[cvar] = value end
	end
	for cvar, value in pairs(back) do
		local yours, held = before[cvar], ns.IsCVarHeld(cvar)
		if held or not ns.CVarFightStops(cvar) then
			if yours ~= nil and yours ~= value then
				if held then
					if ns.db.savedCVars[cvar] == value then ns.db.savedCVars[cvar] = yours end
				elseif GetCVar(cvar) == value then
					SetCVar(cvar, yours)
				end
				ns.Log("cvar", ("%s back to yours (%s): its page respects the game's options"):format(cvar, tostring(yours)))
			end
			ns.NoteOwnCVar(cvar, nil)
		end
	end
end

-- only: just these settings ({ [lowercased cvar] = true }), nil for all of the row's.
function ns.EnablePlateRow(kind, only)
	-- (Enemies nearby covers enemy players too: their plates on as well.)
	if kind == "NearbyEnemies" then ns.EnablePlateRow("Enemies", only) end
	-- (Another addon switched off what a following row goes by: yours was on,
	-- so it's put back as yours, not as a value of ours.)
	local yoursBack = only ~= nil and ns.follow.Plates(kind)
	local yoursAlone = not only and ns.follow.Plates(kind) -- (its tab respects the game's options: none written)
	kind = UNIT_ROW_KIND[kind] or kind
	if yoursAlone then
		pendingPlateRows[kind] = nil
		return
	end
	if not PLATE_KIND_CVARS[kind] then
		return
	end
	if InCombatLockdown() then
		-- (Waiting: all of the row's if any call wanted all, else every one asked for.)
		local waiting = pendingPlateRows[kind]
		if not only or waiting == true then
			pendingPlateRows[kind] = true
		else
			waiting = waiting or {}
			for cvar in pairs(only) do waiting[cvar] = true end
			pendingPlateRows[kind] = waiting
		end
		return
	end
	pendingPlateRows[kind] = nil
	local players -- (asked once, only if this row has the setting)
	for _, row in ipairs({ kind, PLATE_ROW_PARENT[kind] }) do
		for _, cvar in ipairs(PLATE_KIND_CVARS[row]) do
			if not only or only[cvar:lower()] then
				if cvar == FRIEND_PLAYERS and players == nil then players = ns.plates.FriendPlayersOpenWorld() end
				if yoursBack then
					ns.plates.PutBackOn(cvar)
				elseif cvar ~= FRIEND_PLAYERS or players then
					SetOwnValue(cvar, "1")
				end
			end
		end
	end
end

-- As the Nameplates page's master switch goes on, every row with anything
-- ticked has its game settings switched on. Rows with nothing ticked are left
-- alone. Not at login: plates switched off in the game's options since stay
-- off (your choice wins). only ({ [lowercased cvar] = true }): just these, for another
-- addon's write (AddonSupport.lua, Support/Plater.lua): the settings it
-- switched off, never one that was already off. Till 2026-11-29 that put
-- every ticked row's settings on, undoing plates a player had switched off in
-- the game's options at each such addon's login write (a player's report).
function ns.EnsurePlateRows(only)
	ns.plates.TickedPlateRows(function(kind) ns.EnablePlateRow(kind, only) end, only ~= nil)
end
-- Each row EnsurePlateRows switches on (each(kind), maybe twice): one with
-- anything ticked or a rule, its tab on; friendly kinds shown in dungeons and
-- raids by their own setting. None with the Nameplates page's switch off.
-- A row following your game settings writes none of them, so it's left out;
-- following: those too (what another addon switched off).
function ns.plates.TickedPlateRows(each, following)
	if not ns.db.handlePlates then
		return -- (the game's own options decide: Nameplates page's switch off)
	end
	local rows = {}
	for _, kind in ipairs(ns.PLATE_KINDS) do rows[#rows + 1] = kind end
	for _, row in ipairs(ns.PLATE_UNIT_ROWS) do rows[#rows + 1] = row end
	for _, kind in ipairs(rows) do
		-- (A row whose tab is off: your settings left as they are. Audit 2026-11-25)
		local tabOff = ns.PlateTabOff(kind) or (not following and ns.follow.Plates(kind))
		if not tabOff and ns.RuleTest(PLATE_RULE_KEY[kind]) then
			each(kind) -- (a rule may show it)
		end
		for _, prefix in ipairs({ "plateAlways", "plateGroup", "plateCombat", "plateCombatPvP",
			"plateCinematic", "plateInCities", "plateInInstances", "plateInPvP", "plateInBGs", "plateTargetEnemy",
			"plateTargetFriendly" }) do
			if not tabOff and ns.db[prefix .. kind] then
				each(kind)
				break
			end
		end
	end
	-- (And friendly kinds shown in dungeons and raids, by their own setting.)
	for _, kind in ipairs(ns.PLATE_INSTANCE_KINDS) do
		if ns.db["plateInstance" .. kind] ~= "hide" and not ns.InstancePlatesTabOff() -- (Audit 2026-11-25)
			and (following or not ns.follow.Plates(kind)) then
			each(kind)
		end
	end
end
-- At login (once): whether a plate setting is still one a ticked row writes
-- (EnablePlateRow's cvars for TickedPlateRows' rows); false for a plate
-- setting no row wants now, nil for one that isn't a plate row's at all.
function ns.plates.RowsStillWant(cvar)
	local mine = false
	for _, cvars in pairs(PLATE_KIND_CVARS) do
		for _, each in ipairs(cvars) do
			if each == cvar then mine = true end
		end
	end
	if not mine then return nil end
	if cvar == FRIEND_PLAYERS and not ns.plates.FriendPlayersOpenWorld() then return false end
	local wanted = false
	ns.plates.TickedPlateRows(function(kind)
		local kinds = kind == "NearbyEnemies" and { "Enemies", "EnemyNPCs" } or { UNIT_ROW_KIND[kind] or kind }
		for _, one in ipairs(kinds) do
			for _, row in ipairs({ one, PLATE_ROW_PARENT[one] }) do
				for _, each in ipairs(PLATE_KIND_CVARS[row] or {}) do
					if each == cvar then wanted = true end
				end
			end
		end
	end)
	return wanted
end

-- In dungeons and raids the game locks friendly plates away from addons, so
-- they can't be faded. There, in cinematic mode, each friendly kind is on or
-- off as the Nameplates page's "Friendly plates in dungeons and raids" says
-- (plateInstance<kind>: "hide", "show", or "target": on while you have one of
-- that kind targeted). Off means its game settings switched off (put back on
-- the way out). Friendly players' setting covers their minions too, so it
-- only goes off with the minions off as well. Not in fights: the game won't
-- change plate settings then, so they stay as the fight found them.
local LOCKED_PLATE_KINDS = ns.PLATE_INSTANCE_KINDS
local LOCKED_PLATE_SETS = {}
for _, kind in ipairs(LOCKED_PLATE_KINDS) do
	local values = {}
	for _, cvar in ipairs(PLATE_KIND_CVARS[kind]) do
		values[cvar] = "0"
	end
	LOCKED_PLATE_SETS[kind] = ns.CVarSet("Instance plates off: " .. kind,
		"CineMode in dungeons and raids, as Friendly plates in dungeons and raids says",
		{ secure = true, playerWins = true, values = values })
end
ns.LOCKED_PLATE_SETS = LOCKED_PLATE_SETS -- (ns.ShowPlatesNow, above)

-- Which kind your target is, for the "target" choice.
local TARGET_ROW_KIND = { MyFriendlyPlayerTarget = "Friends", MyFriendlyNPCTarget = "FriendlyNPCs" }
local lockedHidden = {} -- (kept: made each tick, it was garbage)

local function UpdateLockedPlates()
	-- (Its tab off: the game's own. Audit 2026-11-25)
	local locked = platesActive and placeSuffix == "Instances" and not ns.InstancePlatesTabOff()
	local targetKind = locked and Ask(UnitExists, "target") and TARGET_ROW_KIND[TargetRow("target") or ""]
	local hidden = lockedHidden
	-- (A kind's Grouped tick counts here too: grouped is grouped, wherever.)
	local grouped = locked and ns.InGroup()
	for _, kind in ipairs(LOCKED_PLATE_KINDS) do
		local mode = ns.db["plateInstance" .. kind]
		hidden[kind] = locked and not (grouped and ns.db["plateGroup" .. kind])
			and (mode == "hide" or (mode == "target" and targetKind ~= kind)) or false
	end
	hidden.Friends = hidden.Friends and hidden.FriendlyMinions
	local changed = false
	for _, kind in ipairs(LOCKED_PLATE_KINDS) do
		local set = LOCKED_PLATE_SETS[kind]
		local was = set.active
		ns.ApplyCVarSet(set, hidden[kind] or false)
		changed = changed or (set.active ~= was)
	end
	-- These share settings with the switch that turns every plate off, and
	-- the first to let go puts a shared setting back from under the other:
	-- with plates switched off, that switch goes on again afresh.
	if changed and PLATE_CVARS.active and not InCombatLockdown() then
		ns.ApplyCVarSet(PLATE_CVARS, false)
		ns.ApplyCVarSet(PLATE_CVARS, true)
	end
end

-- In CineMode away from dungeons and raids (ns.PlatesForcedHere) every
-- nameplate is kept switched on, plates and their names only made visible or
-- not by their fades: fades can change in fights, plate settings can't, and a
-- unit whose plate is switched off shows the game's own name over its head
-- (or none). Plate names on: retail's plates otherwise follow the game's name
-- settings, off for rows whose names are hidden. The player's own settings come back after.
-- (cineHold: while CineMode is on they stay on, whatever changes them, the
-- player's own change waiting for its end: Core.lua's CineHoldChanged. The
-- sets that have plates on for CineMode: this one, friendly players', their
-- bars' and minions' (below), Duel Vision's (it shares friendly players') and
-- offscreen plates (Allow offscreen nameplates says so). Not the ones that
-- switch plates off, nor sizes and looks: there your change wins.)
FORCED_PLATE_CVARS = ns.CVarSet("All plates on", "CineMode away from instances: every plate on, fades decide",
	{ secure = true, playerWins = true, cineHold = true, values = {
		nameplateShowAll = "1", nameplateForceShowUnitName = "1",
	} })
for kind, cvars in pairs(PLATE_KIND_CVARS) do
	if kind ~= "FriendlyMinions" then
		for _, cvar in ipairs(cvars) do
			if cvar ~= "nameplateShowFriendlyPlayers" then -- (FRIEND_PLAYER_CVARS)
				FORCED_PLATE_CVARS.values[cvar] = "1"
			end
		end
	end
end
-- In dungeons and raids that set is let go for the friendly plates' sake, and
-- the enemy ones went with it: yours off (Forever's default), CineMode showed
-- no enemy plate there at all, your target's neither (The Hall of Thanes,
-- 2026-12-12). These hold them on there. Not nameplateShowAll nor the plate
-- names' switch: those work on friendly plates too. Fix card
-- Tools/audits/2026-12-12-dungeon-enemy-plates.md.
ns.plates.ENEMY_KINDS = { Enemies = true, EnemyNPCs = true, NeutralNPCs = true, EnemyMinions = true,
	EnemyMinor = true, NeutralMinor = true }
do
	local values = {}
	for kind in pairs(ns.plates.ENEMY_KINDS) do
		for _, cvar in ipairs(PLATE_KIND_CVARS[kind]) do values[cvar] = "1" end
	end
	ns.plates.ENEMY_CVARS = ns.CVarSet("Enemy plates on", "CineMode in dungeons and raids: enemy plates on, fades decide",
		{ secure = true, playerWins = true, cineHold = true, values = values })
end
-- Whether nothing of ours can show an enemy's plate: every row for them held
-- back (Plates/FollowGame.lua), no quest mobs' plates, no mouseover's.
function ns.plates.EnemiesQuiet()
	return ns.follow.EnemiesHeld() and not ns.QuestMobsShow() and not ns.plates.HoverWanted()
		and not ns.plates.HoverNameWanted()
end
-- Taken or let go as `want`. Taken: never under the switch that turns every
-- plate off (that goes on again on top), and kinds you have off start hidden.
function ns.plates.HoldEnemies(want)
	local set = ns.plates.ENEMY_CVARS
	if (set.active or false) == want then return end
	if want then ns.ShowPlatesNow() end
	ns.ApplyCVarSet(set, want)
	if want and set.active then
		for kind in pairs(ns.plates.ENEMY_KINDS) do
			if not OwnKindShown(kind) then combatCap[kind] = 0 end
		end
	end
end
-- Plates one size (WoW Forever, names over heads on: the Name Style page).
-- The game scales plates by their distance from the CAMERA (rule
-- forever.plate.no-distance-scale; its default nameplateMinScale 0.8 shrinks
-- them gradually), so zooming alone resized our names on them (/cine debug
-- zoomstep run 1: you moved 0.00 yd, 0.64 -> 0.42 between zoom 4 and 5).
-- Held at (nearly) one size with every plate on, our names styled; kept through
-- fights (plate settings can't change in one). Nearly: 2% smaller at the far
-- end, evenly from the camera on, too little to see (our names undo it) and all
-- it takes to tell each unit's distance from the camera, which Far names, our
-- own step, goes by (PlateParts' plateSightNear.FarLines; rules forever /
-- retail.plate.scale-gives-camera-distance). Classic Era: min = max = 1, its
-- step by 28 yards from you, as it was. Till 2026-11-23 this set was the game's
-- one step at ~40 yards from the camera: fix card
-- Tools/audits/2026-11-23-far-names-step.md. /cine debug farnames, nameprobe sizes.
ns.plates.FAR_NAME_CVARS = ns.CVarSet("Plates one size", "Names over heads: the game's plates one size at "
	.. "any camera distance, but for the 2% our Far names tell the distance by", { secure = true, playerWins = true,
	values = ns.isClassicEra and { nameplateMinScale = "1", nameplateMaxScale = "1" }
		or { nameplateMinScale = "0.98", nameplateMaxScale = "1", nameplateMinScaleDistance = "0", nameplateMaxScaleDistance = "0" } })
-- The Name Style page's Far names: the far size, of the near one (1: the same).
-- Two thirds when unset or not a number from 0.5 to 1.
function ns.plates.FarStep()
	local step = tonumber(ns.db and ns.db.plateNameFarStep)
	if not step or step < 0.5 or step > 1 then return 0.67 end
	return step
end
-- Whether plates are held one size now: every plate on (CineMode), names
-- styled (the name jump test's walk without it aside). "Names
-- styled" as PlateParts styles them: Name Style on, its default when unset,
-- and the Names icon's switch over it (Core.lua's ns.NameStyleOn). Not Enable
-- Style or Load Style since 2026-12-06: Name Style is its own feature (fix
-- cards Tools/audits/2026-11-23-far-names-style-gate.md, then
-- 2026-12-06-name-style-own-feature.md).
function ns.plates.FarWanted()
	if ns.farNamesTestOff or not platesForced or not ns.NameStyleOn() then return false end
	if not ns.isRetail then return true end
	-- (Retail: only where the names need it, a far size of their own on names kept one
	-- size, and your plates tell no distance themselves. Yours that shrink with distance do,
	-- so enemies' bars keep the look you have: PlateParts' FarLines reads any settings.)
	if ns.plates.FarStep() >= 1 or not ns.Setting("plateNameFixedSize") then return false end
	local saved = ns.db.savedCVars or {}
	local low = tonumber(saved.nameplateMinScale or GetCVar("nameplateMinScale")) or 1
	local high = tonumber(saved.nameplateMaxScale or GetCVar("nameplateMaxScale")) or 1
	return high - low < 0.01
end
-- The old set's leftovers (once): the game kept its distances 41 and 5 with
-- no saved value of yours to put back (zoomstep and farnames runs,
-- 2026-11-23: nameplateMinScale 0.8, 41, 5 with nothing held), so they go
-- back to the game's own defaults. 41 and 5 were only ever the old set's,
-- so a saved "yours" of 41 / 5 is a leftover too: V1 skipped when one was
-- saved and never ran again (farnames run 14 still had 41 / 5), so V2 puts
-- both back and logs what it found either way.
-- (On ns.plates: this file's main chunk is at Lua's 200 locals.)
-- Forever only: the old set was Forever's, so no other client has leftovers
-- (fix card Tools/audits/2026-11-23-far-names-leftovers.md); no default to
-- read (no GetCVarDefault): left as they are.
function ns.plates.FarLeftovers()
	if ns.isRetail or ns.isClassicEra or ns.db.farNamesLeftoversV2 or InCombatLockdown() then return end
	if GetCVar("nameplateMaxScaleDistance") == nil then return end
	ns.db.farNamesLeftoversV2, ns.db.farNamesLeftoversV1 = true, nil
	local saved = ns.db.savedCVars or {}
	local found = {}
	local GetDefault = C_CVar and C_CVar.GetCVarDefault or GetCVarDefault
	for name, old in pairs({ nameplateMaxScaleDistance = 41, nameplateMinScaleDistance = 5 }) do
		local ok, default = false, nil
		if type(GetDefault) == "function" then ok, default = pcall(GetDefault, name) end
		if not ok then default = nil end
		if default and tonumber(saved[name]) == old then saved[name] = default end
		local now = GetCVar(name)
		found[#found + 1] = ("%s %s (saved %s)"):format(name, tostring(now), tostring(saved[name]))
		if tonumber(now) == old and default then pcall(SetCVar, name, default) end
	end
	ns.Log("cvar", "Far names smaller leftovers: " .. table.concat(found, ", ") .. "; 41 / 5 put back to the game's")
end
-- Plates one size held or let go as wanted (a secure set: in a fight, it
-- waits like the rest). Called by each plate pass and the page's choice.
function ns.plates.FarStepChanged()
	if InCombatLockdown() then return end
	ns.plates.FarLeftovers()
	ns.ApplyCVarSet(ns.plates.FAR_NAME_CVARS, ns.plates.FarWanted())
end
-- Two parts of it only where a row can show them here: friendly players'
-- whole plates (else their plates stay names only, as your setting says),
-- and their pets', guardians', totems' and minions' plates (else as your
-- settings say). Built for every unit coming into view only to be faded out,
-- they made turning the camera fast in a crowded city drop from 19 fps to 8,
-- nearly all of it the game's own work (/cine debug turnlag, 2026-11-15).
-- (On ns.plates: this file's main chunk is at Lua's 200 locals.)
-- And friendly players' plates themselves, names only or not: in a city
-- crowd they were ~35 plates of the 40, rebuilt ~135 times a second turning
-- fast, all faded to nothing (22 ms a frame: /cine debug platecost,
-- 2026-11-17). On only where a row can show a friendly player here (their
-- Nameplates or Names rows, your group's while you're in one) or your target
-- is one. (Clients without the setting: nothing changes.)
ns.plates.FRIEND_PLAYER_CVARS = ns.CVarSet("Friendly player plates on",
	"CineMode away from instances, a row can show friendly players here",
	{ secure = true, playerWins = true, cineHold = true, values = { nameplateShowFriendlyPlayers = "1" } })
-- Plate settings you changed yourself (the game's options, its nameplate keys)
-- out of CineMode, while a set that has them on stays on there: a Friends or
-- Group members row keeps FRIEND_PLAYER_CVARS on, so it isn't taken afresh
-- with CineMode, and your off lasted through every later one (no group names
-- for the rest of the session). Ours again as CineMode comes on, yours back as
-- it ends (Core.lua's ns.CineHolds: one you changed in CineMode too). Only as
-- CineMode changes (Core.lua's tick), as a fight takes it down and as a fight
-- it changed in ends. Fix card Tools/audits/2026-12-12-friend-plates-retake.md.
function ns.plates.FriendsYours(cinematic)
	if not ns.CineHolds(cinematic) then return end
	-- (Kinds you have off start hidden, not at the full fade on its way out.)
	for _, kind in ipairs(ns.PLATE_KINDS) do
		if not OwnKindShown(kind) then combatCap[kind] = 0 end
	end
	ns.plates.seen.at = nil -- (the next pass runs in full)
end
ns.plates.FRIEND_BODY_CVARS = ns.CVarSet("Friendly player bars on",
	"CineMode away from instances, a row can show friendly players' plates here",
	{ secure = true, playerWins = true, cineHold = true, values = { nameplateShowOnlyNameForFriendlyPlayerUnits = "0" } })
do
	local values = {}
	for _, cvar in ipairs(PLATE_KIND_CVARS.FriendlyMinions) do values[cvar] = "1" end
	ns.plates.FRIEND_MINION_CVARS = ns.CVarSet("Friendly minion plates on",
		"CineMode away from instances, a row can show friendly pets, guardians, totems or minions here",
		{ secure = true, playerWins = true, cineHold = true, values = values })
end
-- The rows for each: their Nameplates rows (any place but another one's
-- column, fights too: plate settings can't change in one) and, for minions,
-- their Names rows (names in CineMode sit on plates). Your target's
-- Nameplates row counts only while your target is one of them (out of a
-- fight: with it, as you target a friend, their bars come on).
ns.plates.FRIEND_ROWS = { body = { "Friends", "GroupMembers" },
	minions = { "FriendlyMinions", "GroupMinions", "MyPet" }, target = { "YourTarget" },
	players = { "Friends" }, group = { "GroupMembers" }, allies = { "RecentAllies" }, trp3 = { "TRP3Players" },
	fighting = { "FriendsFighting" } }
ns.plates.friendWants = { at = -math.huge, body = true, minions = true, target = true, shownBody = true,
	shownMinions = true, players = true, groupRows = true, shownPlayers = true }
-- Every FRIEND_ROWS row's ticked Nameplates ("plate") and Names ("name")
-- columns here: [head][row] = true. (Each FriendRowWanted went over all the
-- settings itself, ~8,300 keys, six times every 10 s: the 6-9 ms plate pass,
-- 2026-11-22 recording, Tools/perf/ledger.md.) Now the row columns' keys
-- (~130) are listed once and only they are read. The list is made again
-- when a key is added to the settings (a box ticked for the first time:
-- ns.db's __newindex, which only new keys reach) or ns.db is another table.
-- (In a block: Effects.lua's main chunk is at Lua's 200 locals.)
do
local friendScan = { plate = {}, name = {}, rows = {}, list = nil, db = nil, stale = true }
for _, list in pairs(ns.plates.FRIEND_ROWS) do
	for _, row in ipairs(list) do friendScan.rows[row] = true end
end
local BYTE_P, BYTE_N = ("p"):byte(), ("n"):byte()
local function NewKey(t, key, value)
	rawset(t, key, value)
	-- (Only a plate.../name... key can be a row column, so only one of those
	-- makes the list again. A fight's sound cue adds combatHeldAmbience at
	-- every fight start and end: that relisted all ~8,300 keys, 3.8 ms, on the
	-- first pass out of each fight. Tools/perf/ledger.md 2026-11-23.)
	if not friendScan.stale and type(key) == "string" then
		local first = key:byte(1)
		if first == BYTE_P and key:find("^plate") or first == BYTE_N and key:find("^name") then
			friendScan.stale = true
		end
	end
end
-- The row columns' keys: { key, head, row, place or false, pvp only }, flat.
local function ListKeys(db)
	local list = {}
	for key in pairs(db) do
		if type(key) == "string" then
			local first = key:byte(1)
			local head = first == BYTE_P and key:match("^plate") or first == BYTE_N and key:match("^name")
			if head and not key:find("Part", 1, true) then
				for row in pairs(friendScan.rows) do
					if #key > #head + #row and key:sub(-#row) == row then
						local mid = key:sub(#head + 1, -#row - 1)
						local n = #list
						list[n + 1], list[n + 2], list[n + 3] = key, head, row
						list[n + 4], list[n + 5] = mid:match("^In(%u%a*)$") or false, mid == "CombatPvP"
					end
				end
			end
		end
	end
	return list
end
function ns.plates.FriendRowsTicked(suffix)
	local db = ns.db
	if friendScan.db ~= db then
		friendScan.db, friendScan.stale = db, true
		-- (Only on a table with no metatable of its own: else listed every time.)
		if getmetatable(db) == nil then setmetatable(db, { __newindex = NewKey }) end
	end
	local watched = getmetatable(db)
	if friendScan.stale or not (watched and watched.__newindex == NewKey) then
		friendScan.list, friendScan.stale = ListKeys(db), false
	end
	local plate, name = friendScan.plate, friendScan.name
	wipe(plate)
	wipe(name)
	local pvp = Ask(UnitIsPVP, "player") and true or false
	local list = friendScan.list
	for i = 1, #list, 5 do
		local key, head, row, place, pvpOnly = list[i], list[i + 1], list[i + 2], list[i + 3], list[i + 4]
		-- (Another place's column, or PvP fights while not flagged: not here.)
		if db[key] == true and not (place and place ~= suffix) and not (pvpOnly and not pvp) then
			if head == "plate" then plate[row] = true else name[row] = true end
		end
	end
	return friendScan
end
end
-- (ticked: FriendRowsTicked's answer, when asking for several row sets at once.)
-- (yours: only rows that don't follow your game settings count.)
function ns.plates.FriendRowWanted(rows, names, suffix, ticked, yours)
	-- (A row whose tab is off asks for nothing. Audit 2026-11-25)
	local PlateOff, NameOff = ns.PlateTabOff, ns.NameTabOff
	-- (Nor one held back by your own game settings: Plates/FollowGame.lua. For
	-- your target's row, a friendly player: what its plates are asked for.)
	local HoldsPlate, HoldsName = ns.follow.HoldsPlate, ns.follow.HoldsName
	ticked = ticked or ns.plates.FriendRowsTicked(suffix)
	for _, row in ipairs(rows) do
		if (ticked.plate[row] or ns.RuleTest(PLATE_RULE_KEY[row])) and not PlateOff(row) then
			local held
			if row == "YourTarget" then held = ns.follow.HoldsTarget("Friends", true) else held = HoldsPlate(row, true) end
			if not held and not (yours and ns.follow.Plates(row)) then return true end
		end
		if names and (ticked.name[row] or ns.RuleTest(ns.NameRuleKey(row))) and not NameOff(row) and not HoldsName(row) then
			return true
		end
	end
	return false
end
-- What the Fighting row asks for: friendly players' bars, their plates. In a city only where it can show now (Always,
-- the place, Grouped in a group, its rule true): Open world, In combat and any rule count everywhere for the other
-- rows, and a city's every plate built took turning from 19 to 8 fps (turnlag, 2026-11-15).
do
local ROW = "FriendsFighting"
local function CityHere(head, ruleKey, suffix)
	local db, rule = ns.db, ns.RuleShows(ruleKey, ns.RuleFactsNow())
	if rule ~= nil then return rule end
	return db[head .. "Always" .. ROW] or (suffix and db[head .. "In" .. suffix .. ROW])
		or (db[head .. "Group" .. ROW] and ns.InGroup()) or false
end
function ns.plates.FightingWants(suffix, ticked)
	local nameRule = ns.NameRuleKey(ROW)
	local plate = ns.plates.FriendRowWanted(ns.plates.FRIEND_ROWS.fighting, false, suffix, ticked)
	local name = (ticked.name[ROW] or ns.RuleTest(nameRule)) and not ns.NameTabOff(ROW) and not ns.follow.HoldsName(ROW)
	if ns.GetPlaceType() == "city" then
		plate = plate and CityHere("plate", PLATE_RULE_KEY[ROW], suffix)
		name = name and CityHere("name", nameRule, suffix)
	end
	-- (Just their names in your game settings: as the Friendly players row.)
	local body = plate and not (ns.follow.nameOnly and ns.follow.Plates(ROW))
	return body and true or false, (plate or name) and true or false
end
end
-- (Gone over again every 10 s or as the place changes, out of fights only.)
function ns.plates.FriendWants(suffix)
	local wants = ns.plates.friendWants
	local now = GetTime()
	if InCombatLockdown() then return wants.shownBody, wants.shownMinions, wants.shownPlayers end
	-- (And at once as a tab its rows are on flips: Audit 2026-11-25.)
	-- (And as names come to be on their own, or stop.)
	local tabs = (ns.PlateTabOff("Friends") and 1 or 0) + (ns.PlateTabOff("YourTarget") and 2 or 0)
		+ (ns.NameTabOff("Friends") and 4 or 0) + (ns.plates.alone and 8 or 0)
		+ (ns.GetPlaceType() == "city" and 16 or 0) -- (PvP flagged, the place stays PvP as you walk into one)
	if wants.place ~= suffix or now - wants.at >= 10 or wants.tabs ~= tabs then
		wants.place, wants.at, wants.tabs = suffix, now, tabs
		local rows, Wanted = ns.plates.FRIEND_ROWS, ns.plates.FriendRowWanted
		local ticked = ns.plates.FriendRowsTicked(suffix)
		wants.body = Wanted(rows.body, false, suffix, ticked)
		-- (Friendly players' plates just their names in your game settings: so
		-- here too, with the Friendly tab respecting them.)
		if wants.body and ns.follow.nameOnly then wants.body = Wanted(rows.body, false, suffix, ticked, true) end
		wants.minions = Wanted(rows.minions, true, suffix, ticked)
		wants.target = Wanted(rows.target, false, suffix, ticked)
		wants.targetNames = Wanted(rows.target, true, suffix, ticked)
		wants.players = Wanted(rows.players, true, suffix, ticked)
		wants.groupRows = Wanted(rows.group, true, suffix, ticked)
		-- (Their Nameplates columns alone: out of CineMode no names are on
		-- plates, so only those hold the plates there. Release review
		-- 2026-12-03: a group's names held every friendly player's plate.)
		wants.playersPlate = Wanted(rows.players, false, suffix, ticked)
		wants.groupPlate = Wanted(rows.group, false, suffix, ticked)
		wants.allies = ns.RECENT_ALLIES_ON and Wanted(rows.allies, true, suffix, ticked) or false
		wants.trp3 = ns.TRP3_NAMES_ON and Wanted(rows.trp3, true, suffix, ticked) or false
		wants.fightingBody, wants.fighting = ns.plates.FightingWants(suffix, ticked)
		-- (Emote Vision's Nameplates tab: a stranger's buff names its caster,
		-- and a guildie, ally or achiever is seen, only through a unit, a
		-- plate for most.)
		wants.plateCards = not ns.plates.alone and ns.EmoteWantsPlates and ns.EmoteWantsPlates() or false
	end
	-- (Your target a friendly player, or a friendly pet, guardian, totem or minion.)
	local friendTarget = wants.target and Ask(UnitExists, "target") and Ask(UnitIsFriend, "player", "target")
	local player = friendTarget and Ask(UnitIsPlayer, "target")
	local playerTarget = wants.targetNames and Ask(UnitExists, "target") and Ask(UnitIsFriend, "player", "target")
		and Ask(UnitIsPlayer, "target")
	wants.shownBody = wants.body or wants.fightingBody or (player and not (ns.follow.nameOnly and ns.follow.Plates("YourTarget"))) or false
	wants.shownMinions = wants.minions or (friendTarget and not player and Ask(UnitPlayerControlled, "target") and true)
		or false
	-- (Heal Vision's Nameplates tick: every friendly player's plate in full,
	-- faded by their health. Where Heal Vision's row says: HealVisionFrames.lua's PlatesOn.)
	local healVision = not ns.plates.alone and ns.HealVisionPlatesOn and ns.HealVisionPlatesOn() or false
	wants.shownBody = wants.shownBody or healVision
	wants.shownMinions = wants.shownMinions or healVision
	-- (Your group's rows only while you're in one; their bars need the plates.)
	-- (Recent allies' row only while an online ally is in your zone: else no
	-- plates for it, a city crowd's costliest. A kept answer, NameRowLook.lua.
	-- CineMode's hold only: out of it, or in dungeons and raids, our names
	-- aren't on plates, FriendPlayersHere.)
	wants.shownPlayers = wants.players or (wants.groupRows and IsInGroup()) or (playerTarget and true)
		or wants.plateCards or healVision or (wants.allies and ns.RecentAllyHere())
		or (wants.trp3 and ns.TRP3PlayersHere()) or wants.fighting or false
	-- (A kit test's crowd plate setup, Dev/TestKit.lua: every friendly plate
	-- whole, so runs on any character measure the same plates.)
	if ns.plates.testCrowd then wants.shownBody, wants.shownMinions, wants.shownPlayers = true, true, true end
	return wants.shownBody, wants.shownMinions, wants.shownPlayers
end

-- Out of CineMode's every-plate hold (UpdatePlates): whether friendly players'
-- plates are held on here. In dungeons and raids, while the Dungeons & raids
-- tab is on: in CineMode as Friendly plates in dungeons and raids says (not
-- Hidden: on, the locked set decides what shows); out of CineMode never, your
-- own game setting decides (as for pets). Till 2026-12-08 out of CineMode the
-- Friends row's hidden dungeons column (default ticked, not in the menu) held
-- them on there, Hidden or not. Else where a Friends or Group members row
-- shows them here (FriendWants' rows only: no Vision's want out of CineMode).
-- In a fight, as it was (the set can't change in one).
function ns.plates.FriendPlayersHere(active)
	local set = ns.plates.FRIEND_PLAYER_CVARS
	if not ns.db.handlePlates then return false end
	if InCombatLockdown() then return set.active or false end
	local suffix = placeSuffix
	if suffix == "Instances" and not ns.InstancePlatesTabOff() then
		return active and ns.db.plateInstanceFriends ~= "hide" or false
	end
	ns.plates.FriendWants(suffix)
	local wants = ns.plates.friendWants
	return wants.playersPlate or (wants.groupPlate and IsInGroup()) or false
end

-- The game's Show Offscreen Nameplates in CineMode as Settings > General's
-- Allow offscreen nameplates says (plateOffscreen): on, plates for units out
-- of view stay, pinned to the screen's edge, so rows and rules that look for
-- plates (the elite words) still find an elite behind you. Yours back after.
-- Clients without it are left alone.
ns.OFFSCREEN_PLATE_CVARS = ns.CVarSet("Offscreen plates on", "CineMode, Allow offscreen nameplates (Always, or Auto where a Vision needs them)",
	{ secure = true, playerWins = true, cineHold = true, values = { nameplateShowOffscreen = "1" } })
-- (Held off by CineMode before 2026-11-20; never taken up now, only let go
-- for anyone it still holds: on in the game's own settings stays on.)
ns.NO_OFFSCREEN_PLATE_CVARS = ns.CVarSet("Offscreen plates off", "no longer used: let go only",
	{ secure = true, playerWins = true, values = { nameplateShowOffscreen = "0" } })

-- Why CineMode holds offscreen plates on here (nil: it doesn't, and leaves
-- yours as it is). Never by default: they cost (the game builds a plate for
-- everyone in range, not just those in view) and the game's big head names
-- flash as units cross the screen's edge (Forever, 2026-11-05). On for:
--   Always              all through CineMode (elite rules)
--   Auto, where:
--   Emote Vision        its plate cards (Buff, Guild, Ally, Achievement) where
--                       their rows show: a buff's caster behind you has a unit
--                       only through their plate (2026-11-19)
--   Heal Vision         its Nameplates tick, where its row says: someone hurt
--                       behind you still counts
-- Both Visions only where CineMode holds plates (not dungeons and raids,
-- where friendly plates are the game's), by their own rows: their rule or
-- City columns decide cities too; and never with an attackable target. While on, the rule word "Plate off screen"
-- (noplate) only means too far: a target behind you keeps its plate.
-- (Emote Vision's want: FriendWants', gone over every 10 s, out of fights.)
function ns.plates.OffscreenWhy(cinematic)
	if not cinematic or ns.plates.alone then return nil end -- (the Nameplates page off: yours)
	local allow = ns.db.plateOffscreen
	if allow == "always" then return "Allow offscreen nameplates: Always" end
	if allow ~= "auto" or not ns.PlatesForcedHere(cinematic) then return nil end
	-- (Not with an attackable target: a fight's likely coming, and the game
	-- won't let plate settings change in one (tested 2026-11-19: SetCVar in a
	-- fight, blocked). Let go now, out of it, the fight's plates are as in
	-- view only: Combat Text Style's numbers never land on a plate pinned to
	-- the edge for someone behind you. Jumped with no target: that fight keeps
	-- them on.)
	if ns.Flag(UnitExists("target")) and ns.Flag(UnitCanAttack("player", "target")) then return nil end
	if ns.plates.friendWants.plateCards then return "Emote Vision's cards" end
	if ns.HealVisionPlatesOn and ns.HealVisionPlatesOn() then return "Heal Vision's nameplates" end
	return nil
end

-- Invisible plates still take clicks, so while every plate of a side
-- (friendly or enemy) is faded out, that side's plates are made unclickable
-- (their click area shrunk to nothing): clicks reach the world behind them.
-- Not in fights (the game won't allow it): every plate takes clicks again as
-- one starts. The game's own areas are kept in the saved variables and put
-- back. Clients without the setting are left alone.
local PlateManager = C_NamePlateManager
local PLATE_SIDES = {
	Friendly = { kinds = { Friends = true, FriendlyMinions = true, FriendlyNPCs = true } },
	Enemy = { kinds = {} },
}
for _, kind in ipairs(ns.PLATE_KINDS) do
	if not PLATE_SIDES.Friendly.kinds[kind] then
		PLATE_SIDES.Enemy.kinds[kind] = true
	end
end

local function SetPlateClicks(side, on)
	local plateType = Enum and Enum.NamePlateType and Enum.NamePlateType[side]
	if not (plateType and PlateManager and PlateManager.SetNamePlateHitTestInsets
		and PlateManager.GetNamePlateHitTestInsets) or InCombatLockdown() then
		return
	end
	ns.db.savedPlateClicks = ns.db.savedPlateClicks or {}
	local saved = ns.db.savedPlateClicks[side]
	if on then
		if saved then
			pcall(PlateManager.SetNamePlateHitTestInsets, plateType, unpack(saved))
			ns.db.savedPlateClicks[side] = nil
		end
	elseif not saved then
		local ok, left, right, top, bottom = pcall(PlateManager.GetNamePlateHitTestInsets, plateType)
		if ok and type(left) == "number" then
			ns.db.savedPlateClicks[side] = { left, right, top, bottom }
			pcall(PlateManager.SetNamePlateHitTestInsets, plateType, 1000, 1000, 1000, 1000)
		end
	end
end

-- Whether any plate of a side may be showing.
local function SideShown(side)
	if ns.plates.level > 0 or TargetKeptUp() or next(leavingTargets) ~= nil then
		return true
	end
	for _, row in ipairs(ns.NAME_TARGET_ROWS) do
		if (nameLevel[row] or 0) > 0 then
			return true
		end
	end
	if (nameLevel.YourMouseover or 0) > 0 then
		return true -- (the Mouseover names row: either side)
	end
	for kind in pairs(side.kinds) do
		if (keptLevel[kind] or 0) > 0 or (combatCap[kind] or 0) > 0 or (nameLevel[KIND_NAME_GROUP[kind]] or 0) > 0
			or ((kind == "FriendlyNPCs" or kind == "NeutralNPCs") and (nameLevel.ServiceNPCs or 0) > 0) then
			return true
		end
	end
	if unitRowLevel.QuestMobs > 0 then
		return true -- (quest mobs are on either side)
	end
	if side == PLATE_SIDES.Friendly then
		if (nameLevel.GroupMembers or 0) > 0 or (nameLevel.GroupMinions or 0) > 0 or (nameLevel.RecentAllies or 0) > 0
			or (nameLevel.TRP3Players or 0) > 0 or (nameLevel.FriendsFighting or 0) > 0 then
			return true
		end
		for _, level in pairs(unitRowLevel) do
			if level > 0 then
				return true
			end
		end
	end
	return false
end

local function UpdatePlateClicks()
	-- (In dungeons and raids the enemy side alone: see ns.plates.ENEMY_CVARS.)
	local enemies = ns.plates.ENEMY_CVARS.active
	for name, side in pairs(PLATE_SIDES) do
		local held = platesForced or (enemies and name == "Enemy")
		-- (Enemies all held back: their plates only ever show a name, as the
		-- game's own names, which take no clicks.)
		SetPlateClicks(name, not held or not (name == "Enemy" and ns.plates.EnemiesQuiet()) and (SideShown(side)
			or (not platesForced and (unitRowLevel.NearbyEnemies or 0) > 0)))
	end
end

-- As a fight starts (just before lockdown): every plate takes clicks. (But
-- enemies' all held back, which stay invisible through it.)
local clickWatcher = CreateFrame("Frame")
clickWatcher:RegisterEvent("PLAYER_REGEN_DISABLED")
clickWatcher:SetScript("OnEvent", function()
	if ns.db then
		for name in pairs(PLATE_SIDES) do
			SetPlateClicks(name, not (name == "Enemy" and platesForced and ns.plates.EnemiesQuiet()))
		end
	end
end)

local platesWereFiltered = false

-- While plates are filtered (each at its own alpha) and none of the fades is
-- moving, they're refreshed only when what decides their alphas changes: a
-- fight, a group, the place or PvP flag (filteredKey), a unit changing sides
-- or joining your group (the events below), and every FILTERED_REFRESH
-- seconds for anything else (a setting changed, say). Every tick was a lot
-- of work with a city's worth of plates.
local FILTERED_REFRESH = 0.5
local filteredKey, filteredPlace, filteredRefreshAt = nil, nil, 0
local platesDirty = false
local plateChangeWatcher = CreateFrame("Frame")
for _, event in ipairs({ "UNIT_FACTION", "UNIT_FLAGS", "UNIT_PET", "GROUP_ROSTER_UPDATE" }) do
	pcall(plateChangeWatcher.RegisterEvent, plateChangeWatcher, event)
end
pcall(plateChangeWatcher.RegisterEvent, plateChangeWatcher, "PLAYER_SOFT_ENEMY_CHANGED")
plateChangeWatcher:SetScript("OnEvent", function(_, event)
	-- (The gamepad's soft target: only with enemies held back, ns.follow.SoftEnemy.)
	if event == "PLAYER_SOFT_ENEMY_CHANGED" and not ns.follow.HoldsPlate("EnemyNPCs", true) then return end
	platesDirty = true
end)

-- (The timer's wait: every FILTERED_REFRESH in a fight, its Calm Timer, with
-- settings open or a preview; else ns.plates.SETTLED_SLOW (2 s), with the
-- other in-case checks (ns.SlowChecks): every plate redone twice a second
-- for nothing in a calm city, /perf 2026-12-03. ns.perfOld.plateRefreshEvery:
-- 0.5 s always, as before. On ns.plates: this file is at Lua's 200 locals.)
function ns.plates.FilteredWait()
	if ns.perfOld and ns.perfOld.plateRefreshEvery then return FILTERED_REFRESH end
	return ns.SlowChecks() and ns.plates.SETTLED_SLOW or FILTERED_REFRESH
end
local function FilteredInputsChanged(now)
	local key = (platesActive and 1 or 0) + (InCombatLockdown() and 2 or 0) + (ns.InGroup() and 4 or 0)
		+ (InPvPFight() and 8 or 0)
	if platesDirty or key ~= filteredKey or placeSuffix ~= filteredPlace then
		platesDirty, filteredKey, filteredPlace = false, key, placeSuffix
		filteredRefreshAt = now + ns.plates.FilteredWait()
		if ns.RestAt then ns.RestAt(filteredRefreshAt, "plates: filtered refresh") end
		return true
	end
	-- (Just the timer: spread over frames, ns.plates.StartRoll.)
	-- (Kept since the tick's second half runs on changes (2026-12-07), asked
	-- for as its time: each plate's own state with no event the plates hear
	-- (a mob joining your fight, tapped by others: UNIT_THREAT_LIST_UPDATE
	-- and kin not proven to cover it) is only seen by it. Only while the
	-- plates are filtered: this runs then only.)
	if now >= filteredRefreshAt then
		filteredRefreshAt = now + ns.plates.FilteredWait()
		if ns.RestAt then ns.RestAt(filteredRefreshAt, "plates: filtered refresh") end
		return "timer"
	end
	return false
end
-- Something with no event of the plates' own changed (your quest log: Quest
-- Vision's mob names): the timed refresh within FILTERED_REFRESH, as before
-- the slower wait, never sooner.
function ns.plates.RefreshSoon()
	filteredRefreshAt = math.min(filteredRefreshAt, GetTime() + FILTERED_REFRESH)
	if ns.RestAt then ns.RestAt(filteredRefreshAt, "plates: filtered refresh") end
end

-- The Nameplates page's master switch off (handlePlates): every plate back to
-- full, the game's plate settings put back, then nothing more until it's on
-- again. Tried each tick until done (settings can't change in a fight).
local platesReleased = false
local function ReleasePlates()
	-- (Names on their own let go: they fade in again next time, the passes
	-- that would fade them down not run with the Nameplates page off.)
	if ns.plates.alone then
		ns.plates.alone = false
		for key in pairs(nameLevel) do nameLevel[key] = 0 end
		ns.plateGuildLevel = 0
		if ns.RefreshPlateGuilds then ns.RefreshPlateGuilds() end
	end
	ns.ApplyCVarSet(ns.OFFSCREEN_PLATE_CVARS, false)
	ns.ApplyCVarSet(ns.NO_OFFSCREEN_PLATE_CVARS, false)
	platesActive = false
	platesForced = false
	ns.PlateWithin.SetOn(false)
	ns.PlateFighting.Off()
	ns.ApplyCVarSet(FORCED_PLATE_CVARS, false)
	ns.plates.HoldEnemies(false)
	ns.ApplyCVarSet(ns.plates.FAR_NAME_CVARS, false)
	ns.ApplyCVarSet(ns.plates.FRIEND_BODY_CVARS, false)
	ns.ApplyCVarSet(ns.plates.FRIEND_MINION_CVARS, false)
	ns.ApplyCVarSet(ns.plates.FRIEND_PLAYER_CVARS, false)
	UpdatePlateClicks()
	duels.Sync(false)
	duels.Clear()
	UpdateLockedPlates()
	ns.ShowPlatesNow()
	ns.plates.level = 1
	for kind in pairs(combatCap) do
		combatCap[kind] = nil
	end
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			SetPlateAlphas(plate, 1, 1, 0)
		end
	end
	platesWereFiltered = false
	local locked = false
	for _, set in pairs(LOCKED_PLATE_SETS) do
		locked = locked or set.active or false
	end
	platesReleased = not ns.plates.off and not locked and not duels.on and not FORCED_PLATE_CVARS.active
		and not ns.plates.ENEMY_CVARS.active
		and not ns.plates.FRIEND_BODY_CVARS.active and not ns.plates.FRIEND_MINION_CVARS.active
		and not ns.plates.FRIEND_PLAYER_CVARS.active
		and not ns.OFFSCREEN_PLATE_CVARS.active and not ns.NO_OFFSCREEN_PLATE_CVARS.active
		and not (ns.db.savedPlateClicks and next(ns.db.savedPlateClicks))
end
-- (Cinematic stopped, ns.Suspend: the plate settings let go too. The names
-- test found All plates on still held while paused, 2026-11-14.)
ns.plates.Release = ReleasePlates

-- Outside CineMode, once the last pass changed nothing: the pass runs again
-- only as something it goes by changes (CineMode, a fight, your target, the
-- place, Chat Cam's Ultra immersive) or every ns.plates.SETTLED_EVERY seconds (a
-- setting, a Show in row of its own...). In CineMode, every tick as before.
-- (A profile showed it every tick for everyone, mostly finding no change.)
-- (On ns.plates: this file's main chunk is at Lua's 200 locals.)
ns.plates.SETTLED_EVERY = 0.5
-- (2 s while the "in case" checks may slow, Core.lua's ns.SlowChecks: the
-- events below, and a profile picked, still bring the pass at once.)
ns.plates.SETTLED_SLOW = 2
function ns.plates.SettledWait()
	return ns.SlowChecks() and ns.plates.SETTLED_SLOW or ns.plates.SETTLED_EVERY
end
ns.plates.seen = {}
function ns.plates.SameAsBefore(cinematic, now)
	local seen = ns.plates.seen
	local fight = (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))) and true or false
	local target = ns.Flag(UnitExists("target")) and true or false
	local place = ns.GetPlaceType() or false
	local immersive = (ns.ChatCamImmersive and ns.ChatCamImmersive()) and true or false
	-- (The Calm Timer ending, or cut: the kinds it held let go at once.)
	local lingering = ns.FightLingering and ns.FightLingering() and true or false
	-- (The All names row and your target's Names row turning: at once, not at
	-- the next settled check. talknames run 3 (q0dec): All names read hidden
	-- at 0.5 s, its names fading only from 2 s. 2026-11-24.)
	local names = (NameKeptHere("AllNames", fight) and 1 or 0) + (NameKeptHere("YourTarget", fight) and 2 or 0)
	-- (Since 2026-12-07 the tick's second half runs on changes, not a clock,
	-- so this timer's "a setting, a Show in row of its own" are inputs too:
	-- the settings' stamp and the rule facts' (ns.factsGen, which the facts
	-- watch moves for words with no event). ns.perfOld.restEvent: the timer.)
	-- (Our settings window open: a setting changes with no bump, so the old
	-- timer there.)
	local event = not (ns.perfOld and ns.perfOld.restEvent) and not (ns.SettingsWindowOpen and ns.SettingsWindowOpen())
	-- (A rule word changing: at most every SETTLED_EVERY, as the timer took
	-- them, the rest asked for then (ns.RestAt): the mouse words move
	-- ns.factsGen as the mouse crosses units.)
	local factsSame = seen.facts == ns.factsGen
	if not factsSame and event and seen.at then
		local at = seen.at + ns.plates.SETTLED_EVERY
		factsSame = now < at
		if factsSame and ns.RestAt then ns.RestAt(at, "plates: rule words changed") end
	end
	local same = seen.cinematic == cinematic and seen.fight == fight and seen.target == target
		and seen.place == place and seen.immersive == immersive and seen.lingering == lingering and seen.names == names
		and (event and seen.settings == ns.settingsStamp and factsSame
			-- (Duel Vision's scan and the filtered plates' refresh, each due at
			-- its own time (they ask the tick for it, ns.RestAt): both start
			-- only in a whole pass, which this timer brought before. The scan
			-- at the timer's pace (SettledWait), as then: at each 0.5 s due
			-- time it made 2x the whole passes on the retail minute.)
			and not (duels.watching and now >= duels.scanAt and now - (seen.at or -math.huge) >= ns.plates.SettledWait())
			and not (platesWereFiltered and now >= filteredRefreshAt)
			or not event
			and now - (seen.at or -math.huge) < (ns.SlowChecks() and ns.plates.SETTLED_SLOW or ns.plates.SETTLED_EVERY))
		and seen.at ~= nil
	if not same then
		seen.cinematic, seen.fight, seen.target, seen.place, seen.immersive, seen.at = cinematic, fight, target, place,
			immersive, now
		seen.lingering, seen.names = lingering, names
		seen.settings, seen.facts = ns.settingsStamp, ns.factsGen
	end
	return same
end
-- (Its target changing to another one, and in CineMode what else the plates
-- go by: the mouse on a unit, raid markers, focus, a duel, plates coming and
-- going. The game's events, for the pass's skip.)
do
	local targetWatch = CreateFrame("Frame")
	for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT",
		"RAID_TARGET_UPDATE", "DUEL_REQUESTED", "DUEL_FINISHED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
		-- (An NPC talk starting or ending: the rules' interacting word, 2026-11-24.)
		"GOSSIP_SHOW", "GOSSIP_CLOSED", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_FINISHED", "MERCHANT_SHOW",
		"MERCHANT_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
		pcall(targetWatch.RegisterEvent, targetWatch, event)
	end
	targetWatch:SetScript("OnEvent", function(_, event, unit)
		if ns.plates.WakeFor(event, unit) then ns.plates.seen.at = nil end
		if event == "PLAYER_TARGET_CHANGED" then ns.plates.RefreshTargetNow() end
	end)
end
-- Whether a plate coming or going, or the mouse on another unit, can change
-- what the pass works out: then it runs at once, else at the settled check.
-- Turning in a crowd they woke ~90% of the passes for nothing (31 plates a
-- second, 2026-12-03, Tools/offline/simturnchurn.lua). What the pass takes
-- from them: your target's, focus's and the mouse's plates (the target and
-- Mouseover fades, noplate, the target's marker), a plate one of those fades
-- holds, a duelist's, Duel Vision's scan and the filtered plates' timed
-- refresh when due (so they keep their pace), and the rule words that
-- count plates (elite11/28/40). The mouse: the Mouseover rows and the mouse
-- words.
-- Your new target's plate and the old one's, set again as the target changes. The pass sets a
-- plate again only when a row level or a fade moved: your target's name text share (a Service
-- NPC's name against its title) changes with who is targeted and nothing moves, so the plate kept
-- the share of before for 0.15 to 1.6 s (run q5539, ms from the click: our name at alpha 0 for 10
-- frames, the plate's text share 0 until then, PlateAlphas right at 0 ms). Two plates' alphas
-- worked out, once a target change. ns.plateTargetFadeOld: as before.
function ns.plates.RefreshTargetNow()
	if ns.plateTargetFadeOld or not (ns.db and (ns.db.handlePlates or ns.plates.alone)) then return end
	local okNow, now = pcall(C_NamePlate.GetNamePlateForUnit, "target")
	now = okNow and now or nil
	local was = ns.plates.targetWas
	ns.plates.targetWas = now
	for i = 1, 2 do
		local plate = i == 1 and now or was
		if plate and (i == 1 or plate ~= now) and ns.Reachable(plate) then
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if unit then SetPlateAlphas(plate, PlateAlphas(unit, plate)) end
		end
	end
end
ns.plates.WAKE_UNITS = { "target", "focus", "mouseover" }
ns.plates.ELITE_WAKE = 0.25
ns.plates.passAt = -math.huge -- (the last full pass: ns.UpdatePlates)
function ns.plates.WakeForNow(event, unit)
	local mouse = event == "UPDATE_MOUSEOVER_UNIT"
	if not mouse and event ~= "NAME_PLATE_UNIT_ADDED" and event ~= "NAME_PLATE_UNIT_REMOVED" then
		return true
	end
	-- (Duel Vision's scan and the filtered plates' timed refresh, when due:
	-- both start only in a full pass, which these events brought.)
	local now = GetTime()
	if platesWereFiltered and now >= filteredRefreshAt then
		if ns.profiling then ns.ProfileCount("plates woken by: filtered refresh due") end
		return true
	end
	-- (Duel Vision's scan, due every half second: a plate coming wakes it only
	-- if it may be a duelist, a player in a fight (or the game won't say); one
	-- going only while a duel shows. Every plate coming or going woke the whole
	-- plates pass for it, ~2 a second turning in a city with no duel near (the
	-- pass's plate list ~1.5 KB each): 22 wakes a second, /perf 2026-12-06. A
	-- duel starting among plates already up is found at the pass's settled
	-- check, as standing still. ns.perfOld.duelWake: every one, as before.)
	if duels.watching and now >= duels.scanAt then
		local wake = mouse or (ns.perfOld and ns.perfOld.duelWake) or type(unit) ~= "string"
		if not wake and event == "NAME_PLATE_UNIT_REMOVED" then
			wake = next(duels.shown) ~= nil
		elseif not wake then
			local ok, player = pcall(UnitIsPlayer, unit)
			if not ok or not Known(player) or player then
				local okFight, fighting = pcall(UnitAffectingCombat, unit)
				wake = not okFight or not Known(fighting) or fighting and true or false
			end
		end
		if wake then
			if ns.profiling then ns.ProfileCount("plates woken by: duel scan due") end
			return true
		end
	end
	if mouse then
		return ns.plates.HoverWanted() or ns.plates.HoverNameWanted() or ns.HoverWordsWanted() or false
	end
	-- (The elite words: worked out again only every 0.25 s (Frames.lua's
	-- ELITE_EVERY), so a pass that recent has them already.)
	-- (A rule's elite words only: a plate coming only if it's an elite enemy's,
	-- one going only while an elite is counted near (ns.ElitesNearAny); the
	-- words count elite enemies' plates by distance. Every plate woke the
	-- whole pass for them, ~4 a second turning in a city once Duel Vision's
	-- wake no longer did, /perf 2026-12-06. ns.perfOld.eliteWake: every one.)
	local used, editor = ns.factsUsed, _G.CinematicRuleEditor
	local all = ns.factsEvery or (editor and editor:IsShown())
	if (all or (used and (used.elite11 or used.elite28 or used.elite40)))
		and now - ns.plates.passAt >= ns.plates.ELITE_WAKE then
		local wake = all or (ns.perfOld and ns.perfOld.eliteWake) or type(unit) ~= "string"
		if not wake and event == "NAME_PLATE_UNIT_REMOVED" then
			wake = not ns.ElitesNearAny or ns.ElitesNearAny()
		elseif not wake then
			wake = not ns.EnemyNPCRank or ns.EnemyNPCRank(unit) == "elite"
		end
		if wake then
			if ns.profiling then ns.ProfileCount("plates woken by: elite words") end
			return true
		end
	end
	if type(unit) ~= "string" then
		if ns.profiling then ns.ProfileCount("plates woken by: no unit") end
		return true
	end
	-- (The game won't say (secret, an instance on Retail): woken, as before.)
	for _, who in ipairs(ns.plates.WAKE_UNITS) do
		local ok, same = pcall(UnitIsUnit, unit, who)
		if not ok or not Known(same) or same then
			if ns.profiling then ns.ProfileCount("plates woken by: target, focus or mouseover's plate") end
			return true
		end
	end
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
	if not plate then
		return false
	end
	local hover = ns.plates.hover
	if ns.profiling and (plate == targetFade.plate or plate == targetHidden.plate or leavingTargets[plate] ~= nil
		or plate == hover.plate or hover.leaving[plate] ~= nil or duels.shown[plate] ~= nil) then
		ns.ProfileCount("plates woken by: a plate a fade holds")
	end
	return plate == targetFade.plate or plate == targetHidden.plate or leavingTargets[plate] ~= nil
		or plate == hover.plate or hover.leaving[plate] ~= nil or duels.shown[plate] ~= nil
end

-- (The answer kept for its event, unit and frame: the plates' watcher above
-- and the main tick's wake (Core.lua) both ask it of every plate come or
-- gone. A few game questions each; no garbage.)
ns.plates.wakeMemo = { at = -1 }
function ns.plates.WakeFor(event, unit)
	-- (A secret unit: wakes, as WakeForNow answers when the game won't say; not compared with the memo's, not kept.)
	if issecretvalue and issecretvalue(unit) then ns.NoteSecretSkip("Plate wake") return true end
	local memo, now = ns.plates.wakeMemo, GetTime()
	if memo.at == now and memo.event == event and memo.unit == unit then return memo.answer end
	local answer = ns.plates.WakeForNow(event, unit) and true or false
	memo.at, memo.event, memo.unit, memo.answer = now, event, unit, answer
	return answer
end

-- The plates a target or mouseover fade is on: your target's, the ones it
-- left, the one held down for Your Target, the one under the mouse and the
-- ones it left. Marked before the fades move and after (a plate whose fade
-- just ended is in the first only), so a step where only these moved
-- refreshes them alone: every plate again on each frame of a 1.5 s fade was
-- 40 plates' work 30-50 times per target or mouseover change in a city
-- (/perf 2026-12-03). (A kept set, wiped after each pass: nothing made.)
ns.plates.fading = {}
function ns.plates.MarkFading()
	local set, hover = ns.plates.fading, ns.plates.hover
	if targetFade.plate then set[targetFade.plate] = true end
	if targetHidden.plate then set[targetHidden.plate] = true end
	for plate in pairs(leavingTargets) do set[plate] = true end
	if hover.plate then set[hover.plate] = true end
	for plate in pairs(hover.leaving) do set[plate] = true end
end
-- Those plates' alphas again (a plate given back to the game since: skipped,
-- its next unit's add sets it).
function ns.plates.RefreshFading()
	for plate in pairs(ns.plates.fading) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and ns.Reachable(plate) then
			SetPlateAlphas(plate, PlateAlphas(unit, plate))
		end
	end
end
ns.plates.RefreshFading = ns.Profiled("Plates fading refresh", ns.plates.RefreshFading)

-- The Names rows tied to one kind of unit: as one fades, only plates of its
-- kind go by it (PlateAlphas reads it by the plate's kind and nowhere else),
-- so only those are done again, marked with the fading ones above. With none
-- up it goes straight to the end: nothing to see fade. The Enemy minions row,
-- up out of fights and down in them while flagged for PvP, had every plate
-- done again 2.3 times a second, /perf 2026-12-28. The rows that can touch
-- any plate (target, mouseover, group, service NPCs): every plate, as before.
-- ns.perfOld.nameFadeAll: these too. Fix card Tools/audits/2026-12-28-name-row-fade.md.
ns.plates.KIND_NAME_ROWS = {}
for _, row in pairs(KIND_NAME_GROUP) do ns.plates.KIND_NAME_ROWS[row] = true end
-- Marks the plates that go by a row; whether there were any. (One the game
-- won't name the kind of: marked too.)
function ns.plates.MarkNameRow(row)
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return false end
	local any = false
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local kind = unit and PlateKind(unit)
		if unit and (not kind or KIND_NAME_GROUP[kind] == row) then
			ns.plates.fading[plate] = true
			any = true
		end
	end
	return any
end

-- Whether names are on their own here now (ns.NamesAlone): in CineMode, away
-- from dungeons and raids; and on through a fight it ended in (CineMode off,
-- the Names page or its last row off), till the plates kept on can be let go
-- (their settings can't change in one, and let go of first, every plate you
-- have off would show whole).
function ns.plates.AloneNow(cinematic)
	if ns.db.handlePlates then return false end
	if ns.plates.alone and FORCED_PLATE_CVARS.active and InCombatLockdown() then return true end
	return cinematic and ns.NamesAlone() and ns.PlateSuffix() ~= "Instances" or false
end

-- (Profiling only: what had every plate redone this pass, for the next /perf. Called only as something moves.)
function ns.plates.Moved(what, which)
	if ns.profiling and ns.ProfileCount then
		ns.ProfileCount("plates all redone: " .. what .. (which and " " .. which or ""))
	end
end
function ns.UpdatePlates(cinematic, elapsed)
	local alone = ns.plates.AloneNow(cinematic)
	if alone ~= (ns.plates.alone or false) and (alone or ns.db.handlePlates) then
		ns.plates.alone = alone
		ns.plates.seen.at = nil -- (the next pass runs in full)
	end
	if not (ns.db.handlePlates or alone) then
		if ns.plates.alone then platesReleased = false end
		if not platesReleased then
			ReleasePlates()
		end
		-- (Moving only while its parts fade: Core.lua's idleTick.RestMoving. The
		-- pass below sets it with the page on; off, it stayed as the page left it,
		-- "fading" for good if it went off mid-fade. Audit 2026-12-03, F2.)
		ns.plates.quiet = not ns.UpdatePlateParts(false, elapsed, cinematic)
		ns.plates.rollOnly = false
		return
	end
	cinematic = cinematic and true or false
	-- (In CineMode too, once nothing's moving: filtered plates refresh on
	-- their own inputs anyway, platesDirty and the half-second cap.)
	if not cinematic and ns.plates.settled and not platesReleased and ns.plates.SameAsBefore(cinematic, GetTime()) then
		return
	end
	if cinematic and ns.plates.quiet and not platesDirty and not platesReleased
		and ns.plates.SameAsBefore(cinematic, GetTime()) then
		return
	end
	-- (Nothing moving but the timed refresh rolling over the plates: just its
	-- next step. The whole pass ran each frame of the roll for it, about a
	-- quarter of a ms a frame with names kept on plates, 2026-11-11.)
	if cinematic and ns.plates.rollOnly and not platesDirty and not platesReleased
		and ns.plates.SameAsBefore(cinematic, GetTime()) then
		if not ns.plates.RollStep() then
			ns.plates.rollOnly, ns.plates.quiet = false, true
		end
		return
	end
	-- (Only your target's or the mouse's fade moving since the last whole
	-- pass, nothing it goes by changed (SameAsBefore, its events, the
	-- settings): just those fades' steps and their plates, as the roll above.
	-- The whole pass ran every tick of each 1.5 s target fade, ~0.34 ms a run
	-- with 2 to 4 plates, its CVar sets, kinds and names finding nothing new:
	-- "tick rest ran: plates woken" 9% of frames in the 12-04 00:47 open world
	-- run. ns.perfOld.plateFadeOnly: the whole pass, as before.)
	if cinematic and ns.plates.fadeOnly and not platesDirty and not platesReleased
		and not (ns.perfOld and ns.perfOld.plateFadeOnly) and ns.plates.SameAsBefore(cinematic, GetTime()) then
		return ns.plates.FadeStep(cinematic, elapsed)
	end
	-- (Profiling only: what made it a whole pass, for the next /perf.)
	if ns.profiling and ns.ProfileCount then
		ns.ProfileCount(platesDirty and "plates pass whole: a unit's flags or faction" or "plates pass whole: other")
	end
	ns.follow.Look()
	ns.plates.fadeOnly = false
	platesReleased = false
	ns.plates.passAt = GetTime()
	platesActive = cinematic and true or false
	-- (CineMode's first second after a login or /reload: every fade below at its end in one pass, as
	-- the frames snap (Core.lua's startSnapUntil). Each step of the 1.5 s fade redid every plate: 22
	-- times, 59 ms, in the login recording of 2026-12-27. A second, not the first pass alone: something
	-- still arriving with the load began a fade after it (27 times, the 09:58 one). Once a load, over as
	-- a fight or CineMode's end comes: from then on the fade times, as ever. Your target's fade: the
	-- first pass only. ns.perfOld.plateLoadFade: faded, as before. Cost: one field read a whole pass.)
	local targetElapsed = elapsed
	if ns.plates.snapUntil and (platesActive or ns.plates.snapping) then
		local now = GetTime()
		if not platesActive or now >= ns.plates.snapUntil or (ns.perfOld and ns.perfOld.plateLoadFade) then
			ns.plates.snapUntil, ns.plates.snapping = nil, nil
		else
			elapsed = 60 -- (longer than any fade time)
			if not ns.plates.snapping then
				ns.plates.snapping, ns.plates.snapUntil = true, now + 1
				targetElapsed = elapsed
			end
		end
	end
	-- (The one let go first, so yours is what the other saves.)
	-- Offscreen plates: Allow offscreen nameplates Always, or Auto where
	-- something needs a unit for everyone around you, not only those in view
	-- (ns.plates.OffscreenWhy). Otherwise yours as it is: never turned off.
	local offscreen = cinematic and ns.plates.OffscreenWhy(cinematic) ~= nil
	ns.ApplyCVarSet(ns.NO_OFFSCREEN_PLATE_CVARS, false)
	ns.ApplyCVarSet(ns.OFFSCREEN_PLATE_CVARS, offscreen)
	placeSuffix = ns.PlateSuffix()
	platesForced = ns.PlatesForcedHere(cinematic)
	-- (Let go before the other plate switches take hold, and taken up after
	-- they let go: they share settings, and each puts back what it saved.)
	-- (Far names smaller: with every plate on, names over heads styled, Forever.)
	-- (ns.farNamesTestOff: the name jump test's walk without it, NameScaleTest.lua.
	-- Its step: the Name Style page's Far names, 1 = none.)
	-- (FarStepChanged holds or lets go the set itself; in a fight both waited.)
	ns.plates.FarStepChanged()
	if platesForced then
		ns.plates.HoldEnemies(false)
	else
		ns.ApplyCVarSet(FORCED_PLATE_CVARS, false)
		-- (Not where every enemy row is held back: your own game settings show
		-- none there, and without plates the game writes their names itself.)
		ns.plates.HoldEnemies(ns.EnemyPlatesForcedHere(cinematic) and not ns.plates.EnemiesQuiet())
		ns.ApplyCVarSet(ns.plates.FRIEND_BODY_CVARS, false)
		ns.ApplyCVarSet(ns.plates.FRIEND_MINION_CVARS, false)
		-- (Friendly players' plates held on where a row shows them here, out of
		-- CineMode or in dungeons and raids too (there in CineMode only, as
		-- Friendly plates in dungeons and raids says): the rows no longer write them
		-- for the whole account for another place's column. See
		-- FriendPlayersOpenWorld. Taking hold under the sets that switch them
		-- off, those go on again afresh, as below.)
		local was = ns.plates.FRIEND_PLAYER_CVARS.active
		ns.ApplyCVarSet(ns.plates.FRIEND_PLAYER_CVARS, ns.plates.FriendPlayersHere(platesActive))
		if ns.plates.FRIEND_PLAYER_CVARS.active and not was and not InCombatLockdown() then
			for _, set in ipairs({ ns.LOCKED_PLATE_SETS.Friends, PLATE_CVARS }) do
				if set and set.active then
					ns.ApplyCVarSet(set, false)
					ns.ApplyCVarSet(set, true)
				end
			end
		end
	end
	local notWatching = duels.NotWatchingWhy()
	local marks = notWatching ~= nil and MarkersHiddenOverFriends()
	duels.Sync(notWatching == nil or marks)
	-- (Whether the watch needs friendly players' plates and bars, CineMode's
	-- every-plate hold having neither since 2026-11-17: asked for below. As it
	-- was through a fight, or they'd go and come back with each one.)
	if notWatching ~= "in combat" then
		duels.needsPlates = notWatching == nil and ns.db.handlePlates and not duels.yielded or false
	end
	UpdateLockedPlates()
	if platesForced then
		ns.ShowPlatesNow()
		-- Kinds your own settings had switched off start hidden, not at the
		-- full fade on its way out: switched on, they'd pop up for the fade.
		local was = FORCED_PLATE_CVARS.active
		ns.ApplyCVarSet(FORCED_PLATE_CVARS, true)
		if not was and FORCED_PLATE_CVARS.active then
			for _, kind in ipairs(ns.PLATE_KINDS) do
				if not OwnKindShown(kind) then -- (your own values: saved as it switched them)
					combatCap[kind] = 0
				end
			end
		end
		-- (Friendly players' bars and minions' plates: where a row can show them.)
		local body, minions, players = ns.plates.FriendWants(placeSuffix)
		-- (Duel Vision reads both players' plates and bars: on while it watches.
		-- It only kept on what something else had turned on: no duel seen from a
		-- login with Emote Vision off, and a friend targeted once left every
		-- friendly player's plate on till CineMode ended. The markers hidden over
		-- friends still only keep what's on: every friendly plate in a city is
		-- the costliest thing here. Fix card 2026-12-12-duel-plates-hold.md.)
		duels.aloneBody = duels.needsPlates and not body
		if duels.needsPlates or (marks and ns.plates.FRIEND_BODY_CVARS.active) then body = true end
		ns.ApplyCVarSet(ns.plates.FRIEND_BODY_CVARS, body)
		local minionsWere = ns.plates.FRIEND_MINION_CVARS.active
		ns.ApplyCVarSet(ns.plates.FRIEND_MINION_CVARS, minions)
		if not minionsWere and ns.plates.FRIEND_MINION_CVARS.active and not OwnKindShown("FriendlyMinions") then
			combatCap.FriendlyMinions = 0
		end
		-- (Friendly players' plates: for a duel too, as above.)
		duels.alonePlayers = duels.needsPlates and not players
		if duels.needsPlates or (marks and ns.plates.FRIEND_PLAYER_CVARS.active) then players = true end
		local playersWere = ns.plates.FRIEND_PLAYER_CVARS.active
		ns.ApplyCVarSet(ns.plates.FRIEND_PLAYER_CVARS, players)
		if not playersWere and ns.plates.FRIEND_PLAYER_CVARS.active and not OwnKindShown("Friends") then
			combatCap.Friends = 0
		end
	end
	-- Plates show for every fight (bar kinds cinematic mode hides in fights)
	-- and hide again afterwards. Just after a fight, kinds ticked for fights
	-- stay up through their linger; the rest go as cinematic mode comes back.
	local inCombat = InCombatLockdown()
	local lingering = FightLingering()
	local holding = platesActive and lingering and AnyFightKinds()
	local hide = platesActive and not inCombat and not holding
	local keep = platesForced or AnyPlatesKeptCinematic() or TargetKeptUp() or next(leavingTargets) ~= nil
		or MarkersKeptUp() or ns.plates.HoverWanted()
	if not hide or keep then
		ns.ShowPlatesNow()
	end
	if next(pendingPlateRows) and not inCombat then
		local names = pendingPlateRows.names
		pendingPlateRows.names = nil
		for kind, only in pairs(pendingPlateRows) do
			ns.EnablePlateRow(kind, only ~= true and only or nil)
		end
		for box in pairs(names or {}) do ns.EnsureNameRows(box) end
	end

	local target = hide and 0 or 1
	-- (fadeMoved: only the target and mouseover fades, their own plates
	-- refreshed below; changed: what every plate follows.
	-- ns.perfOld.plateFadeAll: every plate on any fade, as before.)
	ns.plates.MarkFading()
	local fadeMoved = UpdateTargetFade(targetElapsed)
	local changed = fadeMoved and ns.perfOld ~= nil and ns.perfOld.plateFadeAll == true
	local immersiveTarget = ns.ChatCamImmersive and ns.ChatCamImmersive() and 1 or 0
	if immersiveLevel ~= immersiveTarget then
		immersiveLevel = ns.Approach(immersiveLevel, immersiveTarget, elapsed,
			immersiveTarget > immersiveLevel and ns.FadeOutTime() or ns.FadeInTime())
		changed = true
		ns.plates.Moved("chat camera")
	end
	if duels.Update(elapsed) then
		changed = true
		ns.plates.Moved("duels")
	end
	if ns.plates.level ~= target then
		changed = true
		ns.plates.Moved("all plates")
	end
	if changed then
		local duration = target > ns.plates.level and ns.FadeInTime() or ns.FadeOutTime()
		ns.plates.level = ns.Approach(ns.plates.level, target, elapsed, duration)
	end
	-- The unit rows' plates (your pet's, group members') fade up and down likewise.
	for row, level in pairs(unitRowLevel) do
		local rowTarget = UnitRowActive(row) and 1 or 0
		if level ~= rowTarget then
			unitRowLevel[row] = ns.Approach(level, rowTarget, elapsed,
				rowTarget > level and ns.FadeInTime() or ns.FadeOutTime())
			changed = true
			ns.plates.Moved("row", row)
		end
	end
	-- (The Enemies in yd fade's loop: on as its row is on in CineMode. It
	-- hides itself once off with nothing fading: NearUpdate.)
	-- (Only after it hid for being off: between its looks it sleeps on a timer.)
	if ns.plates.nearOff and platesActive and ns.db.handlePlates and (unitRowLevel.NearbyEnemies or 0) > 0 then
		ns.plates.nearOff = nil
		ns.plates.nearFrame:Show()
	end
	ns.PlateWithin.SetOn(platesForced and ns.db.handlePlates and true or false)
	-- (On by itself as a plate first asks: PlateFighting.lua.)
	if unitRowLevel.FriendsFighting <= 0 and (nameLevel.FriendsFighting or 0) <= 0 then ns.PlateFighting.Off() end
	-- Kinds hidden in cinematic fights: held at 0 in combat, then let back up
	-- at the fade-in speed, but only while plates are on their way in. Heading
	-- out (cinematic again), they stay hidden until the fade has caught up.
	-- Held up after a fight, the kinds not ticked for fights (bar those kept
	-- up where you are) fade down the same way.
	local capsHeld = 0 -- (kinds held at 0 for this fight: steady, see below)
	for _, kind in ipairs(ns.PLATE_KINDS) do
		local combat = ShownInFights(kind)
		local cinematicKept = KeptHere(kind)
		-- (An enemy held back: its name in fights and their Calm Timer, while
		-- its plate is up for our hold, unless All names says none now, or its
		-- own Names row has nothing ticked: 2026-12-16, the user.)
		local heldNames = ns.plates.heldNames
		local heldName = heldNames[kind]
		local nameGroup = KIND_NAME_GROUP[kind]
		local heldGoal = FORCED_PLATE_CVARS.active and not alone and (inCombat or lingering) and ns.follow.NameForBar(kind)
			and NameKeptHere("AllNames", inCombat) and (nameGroup == nil or ns.NameTabOff(nameGroup) or NameKeptHere(nameGroup, inCombat))
			and 1 or 0
		if heldName ~= heldGoal and (heldName or heldGoal > 0) then
			local level = ns.Approach(heldName or 0, heldGoal, elapsed, heldGoal == 1 and ns.FadeInTime() or ns.FadeOutTime())
			heldNames[kind] = level > 0 and level or nil
			changed = true
			ns.plates.Moved("held name", kind)
		end
		local keptTarget = cinematicKept and 1 or 0
		if keptLevel[kind] == nil then
			keptLevel[kind] = keptTarget -- logging in: no fade
		elseif keptLevel[kind] ~= keptTarget then
			keptLevel[kind] = ns.Approach(keptLevel[kind], keptTarget, elapsed,
				keptTarget > keptLevel[kind] and ns.FadeInTime() or ns.FadeOutTime())
			changed = true
			ns.plates.Moved("kind", kind)
		end
		if inCombat and platesActive and not combat then
			-- (Held at 0 for the fight: settled, not moving, once there. It
			-- kept the pass running every tick through every fight, 2026-11-21.)
			if combatCap[kind] ~= 0 then changed = true end
			combatCap[kind] = 0
			capsHeld = capsHeld + 1
		elseif holding and not combat and not cinematicKept then
			local from = combatCap[kind] or 1
			if from > 0 then
				changed = true
				combatCap[kind] = ns.Approach(from, 0, elapsed, ns.FadeOutTime())
			else
				-- (Held at 0 through the Calm Timer: settled too, like a fight's.
				-- It ran the whole pass every tick of every Calm Timer, ~27 a
				-- second, perf 2026-11-23. The Calm Timer's end is in SameAsBefore.)
				combatCap[kind] = 0
				capsHeld = capsHeld + 1
			end
		elseif combatCap[kind] then
			if hide and not cinematicKept then
				if ns.plates.level <= combatCap[kind] then
					combatCap[kind] = nil -- the fade is below the limit now: it takes over
				end
			else
				combatCap[kind] = ns.Approach(combatCap[kind], 1, elapsed, ns.FadeInTime())
				if combatCap[kind] >= 1 then
					combatCap[kind] = nil
				end
			end
			changed = true
			ns.plates.Moved("kind's limit", kind)
		end
	end
	-- (The Enemies in yd fade, skipping a kind held up whole: looked at
	-- again at once as it drops, before the plates are set below.)
	ns.plates.NearCheckSkip()
	-- Names kept on plates fade up and down likewise.
	-- (The Target group's by its one row, YourTarget: the Target section's Names.)
	local namesMoved = false -- (a kind's own row fading: its plates alone, marked)
	for _, group in ipairs(ns.NAME_GROUPS) do
		if group.plate then
			for _, key in ipairs(group.keys) do
				-- (A unit row only while it has anyone: your group, or an online
				-- recent ally in your zone, ns.RecentAllyHere: a kept answer; TRP3
				-- players while Total RP 3 is up, ns.TRP3PlayersHere.)
				local nameTarget = platesForced and NameKeptHere(key, inCombat)
					and (not group.unitRow or key == "FriendsFighting" or (key == "TRP3Players" and ns.TRP3PlayersHere())
						or (key ~= "TRP3Players" and (key == "RecentAllies" and ns.RecentAllyHere() or ns.InGroup())))
					and 1 or 0
				local level = nameLevel[key]
				if level == nil then
					nameLevel[key] = nameTarget
				elseif key == "YourTarget" and nameTarget > level and not ns.plateTargetFadeOld then
					-- (Your target's name comes in at once, no fade: its first frame is the final
					-- one. The user's decision 2026-12-16; run q65b3: the name came in over the
					-- Target row's fade, more than 10 frames after the click. Fading out stays.)
					nameLevel[key] = nameTarget
					changed = true
				elseif level ~= nameTarget and ns.plates.KIND_NAME_ROWS[key] and not (ns.perfOld and ns.perfOld.nameFadeAll) then
					-- (Only its kind's plates; none up: at its end at once, ns.plates.MarkNameRow.)
					if ns.plates.MarkNameRow(key) then
						nameLevel[key] = ns.Approach(level, nameTarget, elapsed,
							nameTarget > level and ns.FadeInTime() or ns.FadeOutTime())
						namesMoved = true
						if ns.profiling then ns.ProfileCount("plates of one kind redone: a name row") end
					else
						nameLevel[key] = nameTarget
					end
				elseif level ~= nameTarget then
					nameLevel[key] = ns.Approach(level, nameTarget, elapsed,
						nameTarget > level and ns.FadeInTime() or ns.FadeOutTime())
					changed = true
					ns.plates.Moved("name", key)
				end
			end
		end
	end
	-- The Guild names row likewise, for the guild line under those names (PlateGuild.lua).
	local guildTarget = platesForced and NameKeptHere("Guild", inCombat) and 1 or 0
	if ns.plateGuildLevel ~= guildTarget then
		ns.plateGuildLevel = ns.plateGuildLevel and ns.Approach(ns.plateGuildLevel, guildTarget, elapsed,
			guildTarget > ns.plateGuildLevel and ns.FadeInTime() or ns.FadeOutTime()) or guildTarget
		ns.RefreshPlateGuilds()
	end
	-- One more pass after filtering stops, to put every plate back. (Filtered
	-- with nothing moving: see FilteredInputsChanged.)
	local filtered = PlatesFiltered()
	local inputs = filtered and FilteredInputsChanged(GetTime())
	-- (Unfiltered, this whole pass took the change in: only the filter's
	-- check cleared it, so after the first UNIT_FLAGS it stayed set and every
	-- CineMode run took the whole pass, ~0.18 ms, never the quiet, roll or
	-- fade-step ones, /perf 2026-12-05. Filtering starting refreshes every
	-- plate anyway: filtered ~= platesWereFiltered below.
	-- ns.perfOld.platesDirtyLatch: kept set, as before.)
	if not filtered and not (ns.perfOld and ns.perfOld.platesDirtyLatch) then platesDirty = false end
	if changed or filtered ~= platesWereFiltered or inputs == true then
		ns.plates.roll = nil
		if not changed then ns.plates.Moved(inputs == true and "place, fight, group or flags" or "filter on or off") end
		RefreshAllPlates()
	else
		if fadeMoved or namesMoved then
			ns.plates.MarkFading()
			ns.plates.RefreshFading()
		end
		if inputs == "timer" and not ns.plates.roll then
			ns.plates.StartRoll()
		end
	end
	wipe(ns.plates.fading)
	local rolling = ns.plates.RollStep()
	platesWereFiltered = filtered
	changed = changed or namesMoved
	local setupChanged = changed -- (before the parts: their fades step in ns.plates.FadeStep too)
	-- (Names on their own: the parts are the game's, as out of CineMode.)
	if ns.UpdatePlateParts(platesActive and not alone, elapsed, cinematic) then changed = true end
	UpdatePlateClicks()

	if hide and not keep and ns.plates.level == 0 and not ns.plates.off and not InCombatLockdown() then
		ns.ApplyCVarSet(PLATE_CVARS, true)
		ns.plates.off = true
	end
	-- (Nothing moving: the next passes outside CineMode may be skipped.)
	local caps = 0
	for _ in pairs(combatCap) do caps = caps + 1 end
	local still = not changed and not fadeMoved and caps == capsHeld and next(leavingTargets) == nil
		and next(pendingPlateRows) == nil
	ns.plates.quiet = still and not rolling
	ns.plates.rollOnly = still and rolling and cinematic
	ns.plates.settled = ns.plates.quiet and not filtered
	-- (Moving, but only the fades FadeStep steps: the next passes may be just
	-- those, ns.plates.FadeStep. Nothing else of the pass moving or held.)
	ns.plates.fadeOnly = cinematic and not still and not setupChanged and caps == capsHeld
		and next(pendingPlateRows) == nil and not (ns.perfOld and ns.perfOld.plateFadeOnly) or false
	if not (ns.plates.quiet or ns.plates.rollOnly or ns.plates.fadeOnly)
		or (not cinematic and not ns.plates.settled) then
		ns.plates.seen.at = nil
	end
end
-- The fade-only pass (ns.UpdatePlates, above): your target's and the mouse's
-- fades a step, their plates set again, the timed roll and the plates' parts
-- a step. The rest of the pass found nothing new last time and nothing it
-- goes by has changed since (ns.plates.SameAsBefore, an event, the
-- settings): a change brings the whole pass back at once, and SameAsBefore's
-- own half second (2 s at rest) at the latest. Tools/offline/platefadeonly.lua.
function ns.plates.FadeStep(cinematic, elapsed)
	ns.plates.passAt = GetTime()
	ns.plates.MarkFading()
	local fadeMoved = UpdateTargetFade(elapsed)
	if fadeMoved then
		ns.plates.MarkFading()
		ns.plates.RefreshFading()
	end
	wipe(ns.plates.fading)
	local rolling = ns.plates.RollStep()
	local parts = ns.UpdatePlateParts(platesActive and not ns.plates.alone, elapsed, cinematic)
	UpdatePlateClicks()
	local still = not fadeMoved and not parts and next(leavingTargets) == nil
	ns.plates.quiet = still and not rolling
	ns.plates.rollOnly = still and rolling and cinematic
	ns.plates.settled = ns.plates.quiet and not platesWereFiltered
	ns.plates.fadeOnly = not still
	ns.plates.fadeSteps = (ns.plates.fadeSteps or 0) + 1 -- (counted for the tests)
end
ns.plates.FadeStep = ns.Profiled("Plates fade step", ns.plates.FadeStep)

-- World tooltips (units and objects under the cursor) use the default anchor,
-- owned by UIParent. They and unit frames' hide in CineMode as the Tooltips
-- page says; other UI elements' only in combat (Hide in combat: Everything
-- else), so hovering a faded button still explains it. Hidden outright:
-- fading them fought Blizzard's own tooltip alpha and flickered.
ns.lastCinematic = false

-- Minimap blips (tracked herbs, party members) use a world-style tooltip; with
-- the cursor on the minimap it's always left showing.
local function OverMinimap()
	return Minimap ~= nil and ns.Flag(Minimap:IsVisible()) and ns.Flag(Minimap:IsMouseOver())
end

local function WorldOwned()
	local owner = GameTooltip:GetOwner()
	return owner == nil or owner == UIParent or owner == WorldFrame
end

-- The Tooltips page's master switch (handleTooltips, off to start with): off,
-- every tooltip shows as the game has it.
local function Handling()
	return ns.db.enabled and ns.db.handleTooltips and not ns.MasterOff("handleTooltips") and true or false
end
-- (Core.lua's ns.Pace: a shown tooltip holds the tick's full pace only while
-- this page handles tooltips, for ns.UpdateTooltip's checks. Off, nothing
-- on the tick reads it: it held the full pace on 56% of frames standing in a
-- city, 2026-11-22, Tools/perf/ledger.md.)
ns.TooltipsHandled = Handling

-- The Show or hide tooltips keybind: the page's master switch.
function Cinematic_ToggleTooltips()
	if not ns.db then
		return
	end
	ns.db.handleTooltips = not ns.db.handleTooltips
	ns.Print(ns.db.handleTooltips and L["tooltip hiding on"] or L["tooltip hiding off"])
	if ns.RefreshOptions then
		ns.RefreshOptions()
	end
end

-- The Toggle visual effects keybind: the Visual Effects page's master switch
-- (visualEffects), as its Enable Visual Effects box does.
function Cinematic_ToggleVisualEffects()
	if not ns.db then
		return
	end
	-- (Atmosphere left out: says so, as its letterbox key does, Modules.lua's
	-- KEY_STAND_INS (this key's global is always here). Audit 2026-11-25.)
	if ns.ModuleLoaded and not ns.ModuleLoaded("atmosphere") then
		ns.Print(ns.ModuleLeftOutLine("atmosphere"))
		return
	end
	ns.db.visualEffects = not ns.db.visualEffects
	ns.letterboxDirty = true
	if ns.RefreshTint then
		ns.RefreshTint()
	end
	if ns.ApplyGraphicsPlus then
		ns.ApplyGraphicsPlus()
	end
	ns.Print(ns.db.visualEffects and L["visual effects on"] or L["visual effects off"])
	if ns.RefreshOptions then
		ns.RefreshOptions()
	end
end

local function InCombat()
	return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
end

-- The owner SetUnit was last called for: a unit frame's tooltip appears
-- (OnShow) before the mouseover and GetUnit catch up, so it's told apart by
-- that until it hides or another owner takes it over.
local unitTooltipOwner

local function TooltipHasUnit(tooltip)
	if unitTooltipOwner ~= nil and unitTooltipOwner == tooltip:GetOwner() then
		return true
	end
	if ns.Flag(UnitExists("mouseover")) then
		return true
	end
	local ok, unit = pcall(function()
		local _, unit = tooltip:GetUnit()
		return unit
	end)
	return ok and (type(unit) == "string" or (issecretvalue and issecretvalue(unit))) or false
end

-- (No closures: each made one a call, every tick while a tooltip shows,
-- ~3-5 KB/s; /perf garbage 2026-12-03. ns.perfOld.tooltipName: as before.)
local function TooltipName()
	if ns.perfOld and ns.perfOld.tooltipName then
		local ok, text = pcall(function() return GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText() end)
		return ok and text or nil
	end
	local line = GameTooltipTextLeft1
	if not line then return nil end
	local ok, text = pcall(line.GetText, line)
	return ok and text or nil
end

-- A name that can't be compared (secret) counts as the same thing.
local function SameName(a, b)
	if ns.perfOld and ns.perfOld.tooltipName then
		local ok, same = pcall(function() return a == b end)
		return not ok or same
	end
	if issecretvalue and (issecretvalue(a) or issecretvalue(b)) then return true end
	return a == b
end
ns.tooltipNameRead = { Name = TooltipName, Same = SameName } -- (the bench and the offline check)

-- The titles of the quests in your log. (Kept until the log changes: read
-- for every tooltip, and each quest's GetInfo is a big new table.)
local QuestTitles
do
local kept
local forgetter = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
	"PLAYER_ENTERING_WORLD" }) do
	pcall(forgetter.RegisterEvent, forgetter, event)
end
forgetter:SetScript("OnEvent", function()
	kept = nil
end)
function QuestTitles()
	if kept then
		return kept
	end
	local titles = {}
	if C_QuestLog and C_QuestLog.GetInfo then
		for i = 1, C_QuestLog.GetNumQuestLogEntries() do
			local title = ns.LogQuestTitle(i) -- (no table an entry: Checks.lua)
			if title then
				titles[title] = true
			end
		end
	elseif GetQuestLogTitle then
		for i = 1, GetNumQuestLogEntries() do
			local title, _, _, isHeader = GetQuestLogTitle(i)
			if title and not isHeader then
				titles[title] = true
			end
		end
	end
	kept = titles
	return titles
end
end

-- Whether the tooltip lists a quest objective: from the lines' own kinds where
-- the client gives them, or else (or as well) a line naming a quest in your log with an
-- objective (" - 5/7 Thistle Boar slain") under it. Unreadable (secret) lines
-- count as no.
local function ShowsQuestObjective(tooltip)
	local objective = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
	if objective and tooltip.GetTooltipData then
		local ok, found = pcall(function()
			local data = tooltip:GetTooltipData()
			for _, line in ipairs(data and data.lines or {}) do
				if line.type == objective then
					return true
				end
			end
			return false
		end)
		if ok and found then
			return true
		end
	end
	local ok, found = pcall(function()
		local titles = QuestTitles()
		for i = 1, tooltip:NumLines() - 1 do
			local line, under = _G["GameTooltipTextLeft" .. i], _G["GameTooltipTextLeft" .. (i + 1)]
			local text, below = line and line:GetText(), under and under:GetText()
			if issecretvalue and issecretvalue(text) then
				-- (An expected "no", not a lost feature: a node's lines are secret in a fight; no safety line, 2026-12-17.)
				return false
			end
			if text and titles[text] and below and below:find("^%s*%-") then
				return true
			end
		end
		return false
	end)
	return ok and found
end

-- Words that mark something gatherable, in the game's language: Herbalism and
-- Mining (from its "Requires Herbalism" and "Requires Mining" lines) and
-- "Skinnable" (English if those can't be read).
local gatherSkills
local function GatherSkills()
	if not gatherSkills then
		gatherSkills = {}
		local pattern
		if type(ITEM_REQ_SKILL) == "string" then
			pattern = "^" .. ITEM_REQ_SKILL:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
		end
		for _, entry in ipairs({ { UNIT_SKINNABLE_HERB, "Herbalism" }, { UNIT_SKINNABLE_ROCK, "Mining" } }) do
			local requires = entry[1]
			local name = pattern and type(requires) == "string" and requires:match(pattern)
			gatherSkills[#gatherSkills + 1] = name or entry[2]
		end
		gatherSkills[#gatherSkills + 1] = type(UNIT_SKINNABLE_LEATHER) == "string" and UNIT_SKINNABLE_LEATHER
			or "Skinnable"
	end
	return gatherSkills
end

-- Whether the tooltip is something gatherable: an herb or ore node, or a
-- creature to skin (a line under its name says Herbalism, Mining or
-- Skinnable). Unreadable lines count as no.
local function ShowsGatheringNode(tooltip)
	local ok, found = pcall(function()
		local skills = GatherSkills()
		for i = 2, tooltip:NumLines() do
			local line = _G["GameTooltipTextLeft" .. i]
			local text = line and line:GetText()
			if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
				for _, skill in ipairs(skills) do
					if text:find(skill, 1, true) then
						return true
					end
				end
			end
		end
		return false
	end)
	return ok and found
end

-- The tooltip's unit as a token that can be asked about, or nil. In a
-- dungeon the game gives a mob's as a secret no call takes (engine rule
-- forever.tooltip.unit-secret-in-instance): then the unit frame's own, or for
-- a tooltip in the world the mouseover, already the new unit as the tooltip's
-- filled (forever.tooltip.world-fill-order). Only those: "mouseover" isn't
-- set yet as a unit frame's tooltip fills. (Support, 2026-12-12: tipenemy and
-- tipfriendly knew no mob in a dungeon. TooltipStyle.lua's colors too.)
function ns.TooltipUnitToken(tooltip)
	local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
	if not ok then
		return nil
	end
	if not (issecretvalue and issecretvalue(unit)) then
		return unit
	end
	unit = ns.TooltipFrameUnit and ns.TooltipFrameUnit(tooltip)
	if unit then
		return unit
	end
	return tooltip == GameTooltip and WorldOwned() and ns.Flag(UnitExists("mouseover")) and "mouseover" or nil
end

-- Whether the tooltip is a unit's you can attack (true) or can't (false):
-- players, NPCs and their minions and totems alike; nil for an object, or
-- when the game won't say.
local function TooltipUnitIsEnemy(tooltip)
	local unit = ns.TooltipUnitToken(tooltip)
	if not unit then
		return nil
	end
	local ok, attackable = pcall(UnitCanAttack, "player", unit)
	if not ok or (issecretvalue and issecretvalue(attackable)) then
		return nil
	end
	return attackable and true or false
end

local function ShowsEnemy(tooltip)
	return TooltipUnitIsEnemy(tooltip) == true
end

local function ShowsFriend(tooltip)
	return TooltipUnitIsEnemy(tooltip) == false
end

-- The kinds a tooltip can be, each a word of the Tooltips row's rule
-- (tooltip:All, its Always tooltipAlways): one can be more than one (a quest
-- mob is an enemy too); none of them, tipother.
local HIDE_KINDS = {
	{ word = "tipquest", test = ShowsQuestObjective, why = "quest objective" },
	{ word = "tipgather", test = ShowsGatheringNode, why = "gatherable" },
	{ word = "tipenemy", test = ShowsEnemy, why = "enemy" },
	{ word = "tipfriendly", test = ShowsFriend, why = "friendly" },
}
local tooltipKinds = {}

-- Optional trace for /cine debug tooltip: what the tooltip did and why.
local function Trace(what, ...)
	local log = ns.tooltipTrace
	if log and #log < 60 then
		log[#log + 1] = ("%.2f %s"):format(GetTime() - log.started, what:format(...))
	end
end

-- When the cursor last moved (turning the camera with the mouse counts: the
-- cursor stays put then).
local stillX, stillY, stillSince = nil, nil, 0

local function NoteCursor()
	local x, y = ns.CursorPosition()
	if x ~= stillX or y ~= stillY or IsMouselooking() then
		stillX, stillY, stillSince = x, y, GetTime()
	end
end

-- With "Hide until the mouse is still" (tooltipStillMode "show"), whether
-- the mouse hasn't yet been still tooltipShowStill seconds.
local function StillWaiting()
	local wait = ns.db.tooltipShowStill
	return ns.db.tooltipStillMode == "show" and wait and wait > 0 and GetTime() - stillSince < wait
end

-- The Tooltips page's Filtered tooltips list (tooltipNeverShow, comma-
-- separated names), read again only when it changes: lower-cased name -> true.
-- Whether a tooltip with this name (its first line) is on that list, any
-- case. A secret or missing name never is. (In a do block: the main chunk
-- is at its 200-local cap: hence ns.TooltipNeverShown, not a local.)
do
local _ = L["Fishing Bobber"] -- (the default list's one name: translated as the game names the object)
local neverText, neverNames = nil, {}
function ns.TooltipNeverShown(name)
	local text = ns.db.tooltipNeverShow or ""
	if text == "" or type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then
		return false
	end
	if text ~= neverText then
		neverText, neverNames = text, {}
		for entry in text:gmatch("[^,]+") do
			entry = entry:match("^%s*(.-)%s*$")
			if entry ~= "" then
				-- (Its translation too, so the English default "Fishing Bobber"
				-- finds the game's own name for it in every language.)
				neverNames[entry:lower()] = true
				local translated = L[entry]
				if type(translated) == "string" then neverNames[translated:lower()] = true end
			end
		end
	end
	return neverNames[name:match("^%s*(.-)%s*$"):lower()] or false
end
end

-- Whether the tooltip should be hidden now, and why. Only in CineMode, with
-- the key not held, and never a minimap blip's. While the Tooltips row is
-- off, its rule reading the tooltip's kinds (HIDE_KINDS; a UI one is always
-- tipother). Then a world or unit frame one until the mouse has been still
-- a while, with Hide until the mouse is still.
local function HidesByKind(tooltip)
	if not Handling() or not ns.lastCinematic then
		return false
	end
	local world = WorldOwned()
	if world and OverMinimap() then
		return false
	end
	if ns.TooltipNeverShown(TooltipName()) then
		wipe(tooltipKinds)
		return true, "listed"
	end
	local unitOrWorld = world or TooltipHasUnit(tooltip)
	-- (Hidden: the Tooltips row, tooltip:All, off here and now for its kinds.)
	local why
	wipe(tooltipKinds)
	if unitOrWorld then
		for _, kind in ipairs(HIDE_KINDS) do
			if kind.test(tooltip) then
				tooltipKinds[kind.word] = true
				why = why and why .. ", " .. kind.why or kind.why
			end
		end
	end
	if why == nil then
		tooltipKinds.tipother, why = true, "else"
	end
	ns.tooltipKinds = tooltipKinds
	local hide = not ns.RowOnNow("tooltip:All", ns.db.tooltipAlways, true)
	ns.tooltipKinds = nil
	return hide, why
end

local function Hides(tooltip)
	local hide, why = HidesByKind(tooltip)
	if hide or not (Handling() and ns.lastCinematic) then
		return hide, why
	end
	NoteCursor() -- (the tick's note can be a frame old)
	if not StillWaiting() then
		return false
	end
	local world = WorldOwned()
	if (world and not OverMinimap()) or (not world and TooltipHasUnit(tooltip)) then
		return true, "until still"
	end
	return false
end

-- The decision for the tooltip up now, kept until it hides, shows something
-- else (the game reuses a world tooltip for the next unit without showing it
-- again: ns.HearTooltipMoves) or things change (combat, the camera mode, CineMode, the key), so
-- the tick doesn't read the quest log and the lines each time.
local checked

local function CheckState()
	return ("%s:%s:%s"):format(tostring(ns.lastCinematic), tostring(InCombat()),
		tostring(ns.activeCam ~= nil))
end

local function StillChecked(tooltip)
	return checked ~= nil and checked.owner == tooltip:GetOwner() and SameName(TooltipName(), checked.name)
		and checked.state == CheckState()
end

local function CheckTooltip(tooltip)
	local hide, why = Hides(tooltip)
	checked = { owner = tooltip:GetOwner(), name = TooltipName(), state = CheckState(), at = GetTime() }
	-- (Inspect's Last tooltip, Why.lua: what was decided and why. One table,
	-- filled afresh each time: tooltips show all the time, Inspect seldom.)
	local last = ns.lastTooltipWhy or { kinds = {} }
	ns.lastTooltipWhy = last
	wipe(last.kinds)
	for word in pairs(tooltipKinds) do last.kinds[word] = true end
	last.name, last.hide, last.why, last.at = checked.name, hide, why, checked.at
	last.handled, last.cinematic = Handling(), ns.lastCinematic
	return hide, why
end

-- Each line on its own, so one odd line (no text, an icon, a secret value)
-- doesn't lose the rest. Blank lines are kept as spacers.
local function NoteLines(tooltip)
	local lines = {}
	local ok, count = pcall(tooltip.NumLines, tooltip)
	for i = 1, ok and count or 0 do
		pcall(function()
			local left, right = _G["GameTooltipTextLeft" .. i], _G["GameTooltipTextRight" .. i]
			local line = { left = left:GetText() or " ", lr = { left:GetTextColor() } }
			if right and right:IsShown() and right:GetText() then
				line.right, line.rr = right:GetText(), { right:GetTextColor() }
			end
			lines[#lines + 1] = line
		end)
	end
	return lines
end

local MouseFocus = ns.MouseFocus

local function MouseOverWorld()
	local focus = MouseFocus()
	return focus == nil or focus == WorldFrame
end
ns.MouseOverWorld = MouseOverWorld -- (DragEquip.lua too)

-- Where the player is and faces. An object is only found by what's under the
-- cursor, and a parked cursor stays still while flying or turning moves the
-- world under it, so the view moving counts as leaving the object too.
local VIEW_SLACK_YARDS = 0.5
local VIEW_SLACK_FACING = math.rad(2)
local CURSOR_REACH = 32 -- UI pixels the cursor may wander over an object

-- Secret values (the game hiding them from addons) can't be compared, so
-- they count as unknown.
local function Readable(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function PlayerView()
	local okPos, y, x = pcall(UnitPosition, "player")
	local okFacing, facing = pcall(GetPlayerFacing)
	if not (okPos and Readable(x) and Readable(y)) then
		x, y = nil, nil
	end
	if not (okFacing and Readable(facing)) then
		facing = nil
	end
	return x, y, facing
end

local function ViewMoved(note)
	local ok, speed = pcall(GetUnitSpeed, "player")
	if (ok and Readable(speed) and speed > 0) or ns.OnTaxi() or IsMouselooking()
		or (ns.yawAxis and ns.yawAxis.moving) or (ns.pitchAxis and ns.pitchAxis.moving) then
		return true
	end
	local x, y, facing = PlayerView()
	local moved = false
	pcall(function()
		if x and note.px and (math.abs(x - note.px) > VIEW_SLACK_YARDS or math.abs(y - note.py) > VIEW_SLACK_YARDS) then
			moved = true
		end
		if facing and note.facing then
			local turn = math.abs(facing - note.facing) % (2 * math.pi)
			if math.min(turn, 2 * math.pi - turn) > VIEW_SLACK_FACING then
				moved = true
			end
		end
	end)
	return moved
end

-- What was hidden, to show again if the mouse goes still on it: a unit's
-- (in the world or on a unit frame) from the mouseover, a world object's
-- from its noted lines. Any other UI element's needs hovering again
-- (putting it back would mean running the game's own code). A unit counts as left once it's no
-- longer the mouseover; an object once the cursor strays from there or goes
-- over the UI, or the view moves (walking, flying, turning, the camera
-- orbiting).
local hid
local showingAgain -- (our own Show: not a new tooltip)

local function HideTooltip(tooltip, why)
	local world, hasUnit = WorldOwned(), TooltipHasUnit(tooltip)
	hid = nil
	if world or hasUnit then
		local x, y = ns.CursorPosition()
		local px, py, facing = PlayerView()
		hid = {
			name = TooltipName(), owner = tooltip:GetOwner(), world = world, unit = hasUnit,
			x = x, y = y, px = px, py = py, facing = facing,
			lines = not hasUnit and NoteLines(tooltip) or nil,
			untilStill = why == "until still",
		}
	end
	Trace("hiding %s (%s)", tostring(TooltipName()), tostring(why))
	tooltip:Hide()
end

local function StillOver(note)
	if not note.world and MouseFocus() ~= note.owner then
		return false
	end
	if note.unit then
		return ns.Flag(UnitExists("mouseover"))
	end
	local x, y = ns.CursorPosition()
	local reach = CURSOR_REACH * UIParent:GetEffectiveScale()
	return math.abs(x - note.x) <= reach and math.abs(y - note.y) <= reach and MouseOverWorld()
		and not ViewMoved(note)
end

local function ShowAgain(note)
	hid = nil
	local tooltip = GameTooltip
	showingAgain = true
	local ok, err = pcall(GameTooltip_SetDefaultAnchor, tooltip, note.world and UIParent or note.owner)
	if note.unit then
		ok, err = pcall(tooltip.SetUnit, tooltip, "mouseover")
	elseif note.lines and #note.lines > 0 then
		for _, line in ipairs(note.lines) do
			pcall(function()
				if line.right then
					tooltip:AddDoubleLine(line.left, line.right, line.lr[1], line.lr[2], line.lr[3],
						line.rr[1], line.rr[2], line.rr[3])
				else
					tooltip:AddLine(line.left, line.lr[1], line.lr[2], line.lr[3])
				end
			end)
		end
		ok, err = pcall(tooltip.Show, tooltip)
	end
	showingAgain = false
	checked = nil
	Trace("key down, showing %s ok=%s %s", tostring(note.name), tostring(ok), ok and "" or tostring(err))
end

-- At the mouse cursor (tooltipCursorMode "cursor", or "combat" in fights;
-- Tooltips page, with its switch on): tooltips the game puts in the
-- bottom-right corner follow the cursor instead. (SetDefaultAnchor runs before the tooltip gets its lines.)
function ns.OnTooltipDefaultAnchor(tooltip, parent)
	local db = ns.db
	local mode = db and db.enabled and db.handleTooltips and not ns.MasterOff("handleTooltips", db) and db.tooltipCursorMode
	if mode == "cursor" or (mode == "combat" and (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")))) then
		tooltip:SetOwner(parent or UIParent, "ANCHOR_CURSOR")
	end
end

-- Catches each new tooltip the moment it appears (a hidden tooltip shows
-- again for the next thing you mouse over, so this runs every time).
function ns.OnTooltipShow(self)
	ns.tooltipShownAt = GetTime() -- (the tick's pace holds full a moment: Core.lua idleTick.TooltipHolds)
	ns.HearTooltipMoves()
	if showingAgain then
		return
	end
	local hide, why = CheckTooltip(self)
	if ns.tooltipTrace then
		local owner = self:GetOwner()
		Trace("show %s owner=%s hide=%s (%s)", tostring(TooltipName()),
			tostring(owner and (owner:GetName() or "unnamed")), tostring(hide), tostring(why))
	end
	if hide then
		HideTooltip(self, why)
	else
		hid = nil
	end
end

-- The mouse moving on in the world within the ~2 s a tooltip stays up: the game
-- fills the same one again, with no hide or show. Its name tells it apart
-- (StillChecked), but not a secret one: a dungeon mob hovered after a brazier
-- kept the brazier's decision (2026-12-12, run q930a). The game's event for it
-- comes in the same frame, after the fill: decided again there, so it never
-- flashes, unless its own show just did (this frame's). Heard only with the
-- Tooltips page on, seen as a tooltip shows: the first always does.
do
local mover, hearing
local function OnMoved(_, _, anchor)
	-- (0: the mouse left; the words stay up a while.)
	if anchor == 0 or not checked or checked.at == GetTime() or not Handling()
		or not ns.Flag(GameTooltip:IsShown()) or not WorldOwned() then
		return
	end
	ns.OnTooltipShow(GameTooltip)
end
function ns.HearTooltipMoves()
	local want = Handling()
	if want == hearing then
		return
	end
	hearing = want
	if want then
		if not mover then
			mover = CreateFrame("Frame")
			mover:SetScript("OnEvent", OnMoved)
		end
		pcall(mover.RegisterEvent, mover, "WORLD_CURSOR_TOOLTIP_UPDATE")
	elseif mover then
		mover:UnregisterAllEvents()
	end
end
end

-- After GameTooltip:SetUnit (a unit frame's OnEnter): OnShow ran inside it,
-- before the unit was known, and took it for "everything else". Checked again
-- here, still before it's drawn, rather than flashing until the next tick.
function ns.OnTooltipSetUnit(self)
	ns.tooltipShownAt = GetTime()
	if showingAgain then
		return
	end
	unitTooltipOwner = self:GetOwner()
	if ns.Flag(self:IsShown()) and not WorldOwned() then
		local hide, why = CheckTooltip(self)
		if hide then
			HideTooltip(self, why)
		end
	end
end

function ns.OnTooltipHide()
	unitTooltipOwner = nil
	checked = nil
end

-- A world or unit tooltip that's been up tooltipHideStill seconds with the
-- mouse still (counted from whichever came later, it showing or the mouse
-- stopping), with Hide when the mouse is still. Not on the minimap.
local function StillTooLong(tooltip)
	local wait = ns.db.tooltipHideStill
	if ns.db.tooltipStillMode ~= "hide" or not (wait and wait > 0 and checked and ns.lastCinematic)
		or GetTime() - math.max(stillSince, checked.at) < wait then
		return false
	end
	if checked.stillKind == nil then -- (once per tooltip: a UI one can stay up a while)
		local world = WorldOwned()
		checked.stillKind = (world and not OverMinimap()) or (not world and TooltipHasUnit(tooltip)) or false
	end
	return checked.stillKind
end

-- Runs on the tick: hides a tooltip that was already up as hiding starts (or
-- as the key's let go, or the game reused it for something else, or the mouse
-- has stayed still too long), and shows a hidden one again while the key's
-- down (one hidden for the mouse staying still, once it moves again; one
-- waiting for the mouse to be still, once it has been).
-- (Since the tick's second half runs on changes (2026-12-07): a look asked
-- for every STILL_LOOK while a still check waits: a tooltip up with a still
-- mode set, or one hidden that may come back. No event: proven by the API
-- docs, InputDocumentation has no cursor-move event (only GLOBAL_MOUSE_DOWN/
-- UP, CURSOR_CHANGED, UPDATE_MOUSEOVER_UNIT), so the mouse standing still is
-- only seen by reading it. ns.perfOld.restEvent: none asked, the old clock.
-- In a do block: the main chunk is at its 200-local cap.)
do
local STILL_LOOK = 0.1
local function AskStillLook(pending)
	if ns.RestAt then
		ns.RestAt(pending and GetTime() + STILL_LOOK or nil, "tooltip: mouse still check")
	end
end
local function StillPending()
	local mode = ns.db.tooltipStillMode
	if hid then return true end
	if mode == "show" then return (ns.db.tooltipShowStill or 0) > 0 end
	if mode == "hide" then return (ns.db.tooltipHideStill or 0) > 0 end
	return false
end

function ns.UpdateTooltip()
	if not Handling() then
		hid, stillX = nil, nil
		AskStillLook(false)
		return
	end
	NoteCursor()
	AskStillLook(ns.lastCinematic and (hid ~= nil or ns.Flag(GameTooltip:IsShown())) and StillPending())
	if ns.Flag(GameTooltip:IsShown()) then
		if not StillChecked(GameTooltip) then
			local hide, why = CheckTooltip(GameTooltip)
			if hide then
				HideTooltip(GameTooltip, why)
				return
			end
		end
		if StillTooLong(GameTooltip) then
			-- (Faded out first, with Fade in and out: TooltipParts.lua.)
			local function Hide()
				HideTooltip(GameTooltip, "mouse still")
				if hid then
					hid.still = GetTime()
				end
			end
			if not ns.TooltipFadeOut(Hide) then
				Hide()
			end
		else
			ns.TooltipFadeCancel()
		end
		return
	end
	if hid then
		if not ns.lastCinematic or not StillOver(hid) then
			hid = nil
		elseif (hid.still and stillSince > hid.still) or (hid.untilStill and not StillWaiting()) then
			ShowAgain(hid)
		end
	end
end
end

-- The letterbox's look: the Style hub's Letterbox page's settings while
-- it's on, else Cinematic's own (the defaults: thin black bars sliding in
-- with the UI's fade).
function ns.LetterboxLook()
	return ns.StyleLook("letterboxStyle")
end

-- A vertical fade of one colour, opaque at the top (or at the bottom).
local function Feather(texture, r, g, b, opaqueTop)
	local top, bottom = opaqueTop and 1 or 0, opaqueTop and 0 or 1
	texture:SetColorTexture(1, 1, 1, 1)
	if texture.SetGradient and CreateColor then
		texture:SetGradient("VERTICAL", CreateColor(r, g, b, bottom), CreateColor(r, g, b, top))
	elseif texture.SetGradientAlpha then
		texture:SetGradientAlpha("VERTICAL", r, g, b, bottom, r, g, b, top)
	else
		texture:SetColorTexture(r, g, b, 0.5)
	end
end

-- A letterbox on frame: its top and bottom bars (top, bottom: kept as the
-- solid bars, what other parts read for their height), each with a feather
-- past its inner edge and a line along it. The real one and the Style page's
-- preview are both made by this and drawn by ns.DrawLetterbox.
function ns.MakeLetterboxBars(frame)
	local function Side(point, inner)
		local bar = frame:CreateTexture(nil, "BACKGROUND")
		bar:SetColorTexture(0, 0, 0, 1)
		bar:SetPoint(point .. "LEFT")
		bar:SetPoint(point .. "RIGHT")
		local feather = frame:CreateTexture(nil, "BACKGROUND")
		feather:SetPoint(point .. "LEFT", bar, inner .. "LEFT")
		feather:SetPoint(point .. "RIGHT", bar, inner .. "RIGHT")
		local line = frame:CreateTexture(nil, "BORDER")
		line:SetPoint(point .. "LEFT", bar, inner .. "LEFT")
		line:SetPoint(point .. "RIGHT", bar, inner .. "RIGHT")
		return bar, feather, line
	end
	frame.top, frame.topFeather, frame.topLine = Side("TOP", "BOTTOM")
	frame.bottom, frame.bottomFeather, frame.bottomLine = Side("BOTTOM", "TOP")
end

-- How tall look's bars are, all the way in, on a screen width x height: the
-- top's, the bottom's. A film's frame leaves them even; by height the bottom
-- goes by the top's while linked (letterboxLinked), else its own.
function ns.LetterboxHeight(look, width, height)
	if look.letterboxSizeBy == "aspect" then
		local bar = math.max(0, (height - width / look.letterboxAspect) / 2)
		return bar, bar
	end
	local top = height * (tonumber(look.letterboxSize) or 0)
	if look.letterboxLinked == false then
		return top, height * (tonumber(look.letterboxSizeBottom) or tonumber(look.letterboxSize) or 0)
	end
	return top, top
end

-- The taller of look's two bars (one number: "are there bars at all").
function ns.LetterboxTallest(look, width, height)
	local top, bottom = ns.LetterboxHeight(look, width, height)
	return math.max(top, bottom)
end

-- Draws frame's bars (ns.MakeLetterboxBars) as look says, on a screen
-- width x height, t of the way in (0-1, eased). scale: the frame's size next
-- to the real screen's (the preview's smaller), for the feather. Gives the
-- bars' heights now: the top's, the bottom's.
function ns.DrawLetterbox(frame, look, width, height, t, scale)
	local topBar, bottomBar = ns.LetterboxHeight(look, width, height)
	local slide = look.letterboxMotion ~= "fade"
	local shownAt = {
		top = math.max(slide and t * topBar or topBar, 0.01),
		bottom = math.max(slide and t * bottomBar or bottomBar, 0.01),
	}
	local r, g, b = 0, 0, 0
	if look.letterboxColor == "custom" then
		r, g, b = look.letterboxR, look.letterboxG, look.letterboxB
	end
	local feather = look.letterboxEdge == "soft" and look.letterboxFeather * (scale or 1) * (slide and t or 1) or 0
	local line
	if look.letterboxLine == "gold" then
		line = { 1, 0.82, 0 }
	elseif look.letterboxLine == "custom" then
		line = { look.letterboxLineR, look.letterboxLineG, look.letterboxLineB }
	end
	-- (The line one screen pixel thick, or the preview's own.)
	local px = 1
	if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
		local effective = frame:GetEffectiveScale()
		if effective and effective > 0 then px = PixelUtil.GetPixelToUIUnitFactor() / effective end
	end
	for _, side in ipairs({ "top", "bottom" }) do
		frame[side]:SetHeight(shownAt[side])
		frame[side]:SetColorTexture(r, g, b, 1)
		local fade = frame[side .. "Feather"]
		fade:SetShown(feather > 0)
		if feather > 0 then
			fade:SetHeight(feather)
			Feather(fade, r, g, b, side == "top")
		end
		local edge = frame[side .. "Line"]
		edge:SetShown(line ~= nil)
		if line then
			edge:SetHeight(px)
			edge:SetColorTexture(line[1], line[2], line[3], 1)
		end
	end
	frame:SetAlpha(look.letterboxAlpha * (slide and 1 or t))
	return shownAt.top, shownAt.bottom
end

-- How long the bars take to come in (or go): the page's time, else the UI's fades.
function ns.LetterboxTime(look, coming)
	if (look.letterboxTime or 0) > 0 then
		return look.letterboxTime
	end
	return coming and ns.FadeOutTime() or ns.FadeInTime()
end

-- On a Mac with a camera notch the game can move UIParent down under it (a
-- Graphics option), but the world still draws to the top of the screen. The
-- gap is that strip, in UIParent's units (0 elsewhere).
function ns.NotchGap()
	local scale = UIParent:GetEffectiveScale()
	local top, uiTop = WorldFrame:GetTop(), UIParent:GetTop()
	if type(top) ~= "number" or type(uiTop) ~= "number" or type(scale) ~= "number" or scale <= 0 then
		return 0
	end
	top = top + (ns.worldSqueezeTop or 0) -- (the world drawn between the bars: Letterbox.lua)
	local gap = top * WorldFrame:GetEffectiveScale() / scale - uiTop
	return gap > 0.5 and gap or 0
end

-- Whether this computer has a screen with a camera notch (a Mac's): Card
-- Vision's Keep cards clear of the camera notch row is shown only then.
-- (ns.notchFake: a test's stand-in notch.)
function ns.NotchPresent()
	if ns.notchFake then return true end
	local ui = _G.C_UI
	if not (ui and ui.DoesAnyDisplayHaveNotch) then return false end
	local ok, has = pcall(ui.DoesAnyDisplayHaveNotch)
	return ok and has == true
end

-- The camera notch where the game draws its UI under it (its Notch Mode on
-- Do nothing, NotchedDisplayMode 0): its left, right and bottom, UIParent's
-- units from the top left; nil with none in the way (no notch, the UI moved
-- down below it, a client without the calls). The game's calls give the
-- screen's parts left and right of the notch in pixels, the left one's
-- bottom the notch's height (as UIParentUtil.lua reads it). Kept till the
-- screen, the UI's scale or the notch's mode changes (ns.notchWatch, below):
-- read once a card row is laid out, never a frame. ns.notchFake: a test's
-- { left, right, bottom }.
function ns.NotchRect()
	local fake = ns.notchFake
	if fake then return fake.left, fake.right, fake.bottom end
	local kept = ns.notchKept
	if not kept then
		kept = {}
		ns.notchKept = kept
		local ui = _G.C_UI
		local ScreenSize = _G.GetPhysicalScreenSize
		if ns.NotchPresent() and ui.GetTopLeftNotchSafeRegion and ui.GetTopRightNotchSafeRegion and ScreenSize then
			local mode = tonumber(GetCVar("NotchedDisplayMode"))
			local avoids = true
			if ui.ShouldUIParentAvoidNotch then
				local ok, value = pcall(ui.ShouldUIParentAvoidNotch)
				avoids = not ok or value ~= false
			end
			if mode == 0 or (mode == nil and not avoids) then
				local okLeft, _, left, _, bottom = pcall(ui.GetTopLeftNotchSafeRegion)
				local okRight, right = pcall(ui.GetTopRightNotchSafeRegion)
				local pixelsWide, pixelsHigh = ScreenSize()
				local wide, high = UIParent:GetWidth(), UIParent:GetHeight()
				if okLeft and okRight and type(left) == "number" and type(right) == "number" and type(bottom) == "number"
					and type(pixelsWide) == "number" and type(pixelsHigh) == "number" and pixelsWide > 0 and pixelsHigh > 0
					and left > 0 and right > left and bottom > 0 then
					kept.left, kept.right = left / pixelsWide * wide, right / pixelsWide * wide
					kept.bottom = bottom / pixelsHigh * high
				end
			end
		end
	end
	return kept.left, kept.right, kept.bottom
end

-- A full-screen effect (tint edges, washes, the letterbox) covers UIParent and
-- the notch strip above it, so it reaches the screen's top edge. Fitted again
-- when shown and when the screen or UI scale changes.
ns.worldCovers = ns.worldCovers or {}
do
	-- The part of the window the game draws on, when it isn't all of it: a
	-- Support file (Offhand's: two monitors spanned, the game on one) sets
	-- ns.GameScreen to give that area's frame and its width and height in
	-- UIParent's units, or nothing for the whole window. The covers sit on it
	-- and the bars and edges are sized by it, so none reach the other screen.
	function ns.CoverSize()
		local screen, width, height
		if ns.GameScreen then screen, width, height = ns.GameScreen() end
		if screen then return width, height end
		return UIParent:GetWidth(), UIParent:GetHeight()
	end

	-- For what isn't a cover but has a place of its own on the screen (a line, a
	-- mark, a card). The frame to hang it on:
	function ns.ScreenFrame()
		return ns.GameScreen and (ns.GameScreen()) or UIParent
	end
	-- ...its left, bottom, width and height in UIParent's units, for a frame
	-- that has to stay anchored to UIParent (one that's protected, or holds
	-- something that is, would lock Offhand's own frame in a fight):
	function ns.ScreenRect()
		if ns.GameScreen then
			local screen, width, height, left, bottom = ns.GameScreen()
			if screen then return left or 0, bottom or 0, width, height end
		end
		return 0, 0, UIParent:GetWidth(), UIParent:GetHeight()
	end
	-- ...and how far its middle is from the window's (0, 0 with no span).
	function ns.ScreenShift()
		if not (ns.GameScreen and ns.GameScreen()) then return 0, 0 end
		local left, bottom, width, height = ns.ScreenRect()
		return left + width / 2 - UIParent:GetWidth() / 2, bottom + height / 2 - UIParent:GetHeight() / 2
	end

	-- Its height over its width (the tiles that stay square).
	function ns.CoverRatio()
		local width, height = ns.CoverSize()
		return height / math.max(width, 1)
	end

	function ns.FitWorldCover(frame)
		local screen
		if ns.GameScreen then screen = ns.GameScreen() end
		-- (On the game's screen there is no notch strip to reach over.)
		local gap = screen and 0 or ns.NotchGap()
		if frame.notchGap and frame.coverScreen == screen and math.abs(gap - frame.notchGap) <= 0.5 then
			return
		end
		frame.notchGap, frame.coverScreen = gap, screen
		-- (Art made bigger than its cover, so its edges look full, ran on over the
		-- other monitor: cut at the game screen's edge. Never called with no span. B95.)
		local cut = screen and true or false
		if cut ~= (frame.coverCut or false) then
			frame.coverCut = cut
			frame:SetClipsChildren(cut)
		end
		frame:ClearAllPoints()
		if screen then
			frame:SetPoint("TOPLEFT", screen, "TOPLEFT")
			frame:SetPoint("BOTTOMRIGHT", screen, "BOTTOMRIGHT")
			return
		end
		frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, gap)
		frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT")
	end

	function ns.CoverWorld(frame)
		if not ns.worldCovers[frame] then
			ns.worldCovers[frame] = true
			frame:HookScript("OnShow", ns.FitWorldCover)
		end
		frame.notchGap = nil
		ns.FitWorldCover(frame)
	end

	function ns.RefitWorldCovers()
		for frame in pairs(ns.worldCovers) do
			ns.FitWorldCover(frame)
		end
		if ns.RefitCards then ns.RefitCards() end -- (Visions/Cards.lua's slot frames)
		if ns.RefitSelfText then ns.RefitSelfText() end -- (Style/SelfTextStyle.lua's screen board)
	end

	-- (No locals here: Effects.lua's main chunk is at Lua's 200 cap.)
	ns.notchWatch = CreateFrame("Frame")
	ns.notchWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
	ns.notchWatch:RegisterEvent("DISPLAY_SIZE_CHANGED")
	ns.notchWatch:RegisterEvent("UI_SCALE_CHANGED")
	ns.notchWatch:RegisterEvent("CVAR_UPDATE")
	pcall(ns.notchWatch.RegisterEvent, ns.notchWatch, "NOTCHED_DISPLAY_MODE_CHANGED") -- (whichever client has it)
	-- (A frame after the screen or scale changed: the notch read again, as the
	-- game moves UIParent then; a card row laid out in between kept the old
	-- size. The release review, 2026-12-11.)
	ns.NotchForget = function() ns.notchKept = nil end
	ns.NotchRefitLater = function()
		ns.notchKept = nil
		ns.RefitWorldCovers()
	end
	ns.notchWatch:SetScript("OnEvent", function(_, event, name)
		-- (A setting written: only the UI's scale or the notch's own move the
		-- covers, and only one shown needs fitting now: a hidden one is fitted
		-- as it shows (ns.FitWorldCover on OnShow). Every CVar write in the
		-- game came here, ~20 a second while a camera script runs, each a refit
		-- and a timer. Inert plan 2026-12-03.)
		if event == "CVAR_UPDATE" then
			local key = type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name:lower() or ""
			if not (key:find("scale", 1, true) or key:find("notch", 1, true)) then return end
			ns.notchKept = nil
			local shown = false
			for frame in pairs(ns.worldCovers) do
				if frame:IsShown() then shown = true break end
			end
			if not shown then
				C_Timer.After(0, ns.NotchForget)
				return
			end
		else
			ns.notchKept = nil
		end
		ns.RefitWorldCovers()
		-- (Again a frame later: the game moves UIParent after these events.)
		C_Timer.After(0, ns.NotchRefitLater)
	end)
end
