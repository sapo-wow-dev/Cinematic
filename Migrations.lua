-- Once-only settings updates: each one changes saved settings made by an
-- older version (a setting renamed, split, moved to a new page) and sets its
-- done-flag (ns.db.<name>V1 = true), so it runs once per account. They run at
-- ADDON_LOADED (Core.lua calls ns.RunMigrations), in this order, after the
-- saved settings arrive and before the defaults fill in what's missing.
--
-- They're in steps (moved out of Core.lua's load handler as they were,
-- 2026-11-15) so that no function nears Lua's local and upvalue caps, and so
-- that one that errors stops only its own step: the rest still run, and its
-- update, its flag unset, tries again at the next login. A new update goes at
-- the end of the last step, or in a new step after it.
--
-- Checked outside the game by Tools/offline/migrate-test.lua: a real saved
-- settings file with every done-flag off, compared before and after a change.

local _, ns = ...
-- (Core.lua's, which loads first: the same tables.)
local DEFAULTS = ns.DEFAULTS
local ORBIT_PROFILE_KEYS, ZOOM_PROFILE_KEYS = ns.ORBIT_PROFILE_KEYS, ns.ZOOM_PROFILE_KEYS

local STEPS = {}
-- (Step 1.)
STEPS[#STEPS + 1] = function()
	-- Vitals Vision's reaches: one for all four edges, now the top and
	-- bottom's, with the sides' apart; the sides as they were. (Saved
	-- profiles too; a reach a theme set stays the theme's.)
	local function MigrateReaches(saved)
		local fromTheme = type(saved.lowHealthFromTheme) == "table" and saved.lowHealthFromTheme.values
		for _, key in ipairs({ "lowHealthReach", "lowHealthBloodReach", "lowHealthGameReach" }) do
			if saved[key] ~= nil and saved[key .. "Sides"] == nil then
				saved[key .. "Sides"] = saved[key]
				if fromTheme and fromTheme[key] ~= nil then fromTheme[key .. "Sides"] = fromTheme[key] end
			end
		end
	end
	MigrateReaches(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then MigrateReaches(saved) end
	end
	-- Heal Vision's row has a default rule now ("(dungeon or raid) and not
	-- dead"), and a rule decides instead of its ticks. Ticks of your own
	-- become your rule first, so they still act; just Dungeons and Raids
	-- (the old Heal Vision everywhere module's) take the new default.
	local function MigrateHealVisionTicks(saved)
		local rules = saved.frameRules
		if type(rules) == "table" and rules.healVision ~= nil then return end
		if saved.healVision == true then
			saved.frameRules = type(rules) == "table" and rules or {}
			saved.frameRules.healVision = "always"
			return
		end
		local words, seen, count = {}, {}, 0
		for _, pair in ipairs({ { "healVisionInCombat", "combat" }, { "healVisionCalm", "calm" },
			{ "healVisionTargetEnemy", "enemy" }, { "healVisionTargetFriendly", "friendly" },
			{ "healVisionInWorld", "world" }, { "healVisionInCities", "city" }, { "healVisionInBGs", "bg or arena" },
			{ "healVisionInDungeons", "dungeon" }, { "healVisionInRaids", "raid" }, { "healVisionInParty", "group" },
			{ "healVisionInRaid", "group" } }) do
			if saved[pair[1]] == true then
				count = count + 1
				if not seen[pair[2]] then
					seen[pair[2]] = true
					words[#words + 1] = pair[2]
				end
			end
		end
		if count == 0 or (count == 2 and saved.healVisionInDungeons == true and saved.healVisionInRaids == true) then
			return
		end
		saved.frameRules = type(rules) == "table" and rules or {}
		saved.frameRules.healVision = table.concat(words, " or ")
	end
	MigrateHealVisionTicks(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			MigrateHealVisionTicks(saved)
			if type(saved.settings) == "table" then MigrateHealVisionTicks(saved.settings) end
		end
	end
	-- Minimap nodes' old Ping where it is box, untick: now Mark where it
	-- is's Off (ticked takes the new default, our silent mark). Once: the
	-- box is back (the cursor sweep's ping), and unticking it now must not
	-- turn the mark off too.
	local markOnce = not ns.db.minimapNodeMarkV1
	ns.db.minimapNodeMarkV1 = true
	local function MigrateNodeMark(saved)
		if markOnce and saved.minimapNodePing == false and saved.minimapNodeMark == nil then saved.minimapNodeMark = "off" end
		-- (Ping, no sound went: it didn't mute the ping, tested.)
		if saved.minimapNodeMark == "quietping" then saved.minimapNodeMark = "mark" end
	end
	MigrateNodeMark(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then MigrateNodeMark(saved) end
	end
	-- Roll Vision's rules: once one "this quality and up" dropdown, Only items
	-- you can use, Only show the best pick and a party and a raid box; then
	-- (dev copy, never released) one grid of them per quality; now a grid
	-- per group. An old tick left on takes the grids' defaults (epics: every
	-- one, every pick).
	local function MigrateRollQuality(saved)
		local min = tonumber(saved.rollMinQuality)
		for i, row in ipairs({ "Uncommon", "Rare", "Epic", "Legendary" }) do
			for _, group in ipairs({ "Party", "Raid" }) do
				local function Put(rule, value)
					if value ~= nil and saved["roll" .. rule .. group .. row] == nil then
						saved["roll" .. rule .. group .. row] = value
					end
				end
				local show = saved["rollShow" .. row]
				if show == nil and min then show = i + 1 >= min end
				-- (a tick before Show's dropdown: ticked, every pick)
				local now = saved["rollShow" .. group .. row]
				if type(now) == "boolean" then saved["rollShow" .. group .. row] = now and "all" or "off" end
				if show ~= nil then Put("Show", show and "all" or "off") end
				local usable = saved["rollUsable" .. row]
				if usable == nil and saved.rollUsableOnly == false then usable = false end
				Put("Usable", usable)
				local best = saved["rollBest" .. row]
				if best == nil and saved.rollTopPick == false then best = false end
				Put("Best", best)
				Put("Max", tonumber(saved["roll" .. group .. row]) or tonumber(saved["roll" .. group .. "Rows"]))
			end
		end
		-- (Show the counts under each item, once one tick: on, in both.)
		if saved.rollFooter == true and saved.rollFooterParty == nil then
			saved.rollFooterParty, saved.rollFooterRaid = true, true
		end
		-- (Where's two ticks: now the Popup location dropdown.)
		if saved.rollPlace == nil and (saved.rollSeparate or saved.rollBeside) then
			saved.rollPlace = saved.rollSeparate and "separate" or "right"
		end
	end
	MigrateRollQuality(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			MigrateRollQuality(saved)
			if type(saved.settings) == "table" then MigrateRollQuality(saved.settings) end
		end
	end
	-- Older settings: one vertical range for up and down, and a separate
	-- narrow behind mode (now behind mode with a 45 degree swing).
	local function MigrateProfile(prefix)
		local pitch = ns.db[prefix .. "Pitch"]
		if pitch ~= nil and ns.db[prefix .. "PitchUp"] == nil then
			ns.db[prefix .. "PitchUp"], ns.db[prefix .. "PitchDown"] = pitch, pitch
		end
		if ns.db[prefix .. "Mode"] == "backnarrow" then
			ns.db[prefix .. "Mode"], ns.db[prefix .. "BackArc"] = "back", 45
		end
	end
	MigrateProfile("taxiOrbit")
	-- Rotation settings used to be shared; start the standing-still profile
	-- from the player's existing (flight) values.
	for _, key in ipairs(ORBIT_PROFILE_KEYS) do
		if ns.db["idleOrbit" .. key] == nil then
			ns.db["idleOrbit" .. key] = ns.db["taxiOrbit" .. key]
		end
	end
	MigrateProfile("idleOrbit")
	-- Zoom settings used to be shared; start the flight ones from the player's values.
	for _, key in ipairs(ZOOM_PROFILE_KEYS) do
		if ns.db["taxiZoom" .. key] == nil then
			ns.db["taxiZoom" .. key] = ns.db["idleZoom" .. key]
		end
	end
	-- The death banner was a tick box before it had styles.
	if ns.db.deathBanner ~= nil then
		if ns.db.deathBanner == false and ns.db.deathBannerStyle == nil then
			ns.db.deathBannerStyle = "none"
		end
		ns.db.deathBanner = nil
	end
	-- An early build had one "keep the other faction's names" option.
	if ns.db.plateEnemyNamesCinematic then
		ns.db.nameKeepOther = true
	end
	ns.db.plateEnemyNamesCinematic = nil
	ns.db.markOther = nil
	-- The main page's Enable Cinematic box is gone (off is the AddOns
	-- list): an off saved before, or left by a demo cut short by a
	-- reload, would have no box to undo it. Loaded means on.
	if ns.db.enabled == false then ns.db.enabled = true end
	-- The AFK camera's "Turn rotation off in" and "Turn zoom off in" (and
	-- before them "Turn camera effects off in") are now its row of the
	-- "Turn off in" grid: off there if either was.
	for _, suffix in ipairs({ "Cities", "Inns", "Dungeons", "Raids", "PvP" }) do
		if ns.db["idleOffIn" .. suffix] == nil then
			local old = ns.db["camOffIn" .. suffix] or ns.db["rotOffIn" .. suffix]
				or ns.db["zoomOffIn" .. suffix]
			if old ~= nil then ns.db["idleOffIn" .. suffix] = old and true or false end
		end
	end
	-- An early walk camera saved other values for these; start from the
	-- current defaults once.
	if not ns.db.walkSettingsV2 then
		for k in pairs(DEFAULTS) do
			if k:find("^walkOrbit.") or k:find("^walkZoom.") or k == "walkInstant" then
				ns.db[k] = nil
			end
		end
		ns.db.walkSettingsV2 = true
	end
	-- Dragging gear out of the bags opening the character window was on for
	-- everyone; where unit values are secret it's off by default now, so turn
	-- it off once there.
	if not ns.db.dragEquipV2 then
		if issecretvalue and ns.db.dragEquipCharacter then ns.db.dragEquipCharacter = nil end
		ns.db.dragEquipV2 = true
	end
	-- The auto-run camera first swung wider; narrow it once, unless changed.
	if not ns.db.runSettingsV2 then
		if ns.db.runOrbitBackArc == 35 then ns.db.runOrbitBackArc = nil end
		if ns.db.runOrbitMinChange == 15 then ns.db.runOrbitMinChange = nil end
		if ns.db.runOrbitPitchUp == 8 then ns.db.runOrbitPitchUp = nil end
		if ns.db.runOrbitPitchDown == 8 then ns.db.runOrbitPitchDown = nil end
		ns.db.runSettingsV2 = true
	end
	-- Standing still first waited 30 sec before the camera started; 60 now, unless changed.
	if not ns.db.stillDelayV2 then
		if ns.db.idleOrbitDelay == 30 then ns.db.idleOrbitDelay = nil end
		ns.db.stillDelayV2 = true
	end
	-- ...and 120 now (the slider up to 300), unless changed.
	if not ns.db.stillDelayV3 then
		if ns.db.idleOrbitDelay == 60 then ns.db.idleOrbitDelay = nil end
		ns.db.stillDelayV3 = true
	end
	-- (Profiles on the game's own look keep the game's names when a main
	-- theme comes: NameThemes.lua. Not a fresh install's, marked done: the
	-- flag below isn't set yet then.)
	if ns.MigrateNameTheme then ns.MigrateNameTheme(not ns.db.plateNameFriendsV2) end
	-- Friendly players' names on faded plates were first in class colours by
	-- default; blue now, as the game's names over heads, so switch them once.
	if not ns.db.plateNameFriendsV2 then
		if ns.db.plateNameFriends == "class" then ns.db.plateNameFriends = nil end
		ns.db.plateNameFriendsV2 = true
	end
	-- Name Style's settings still at their old defaults to "inherit" (the
	-- same look, from the game's), every profile. Once. NameRowLook.lua.
	if ns.MigrateNameInherit then ns.MigrateNameInherit() end
	-- Enemy nameplates were first hidden in fights by default; show them once.
	if not ns.db.plateCombatV2 then
		ns.db.plateCombatMobs = true
		ns.db.plateCombatOther = true
		ns.db.plateCombatV2 = true
	end
	-- "Turn music off on logout" (since removed) was first on by default,
	-- leaving game music switched off outside cinematic mode (and after
	-- removing the addon). Switch game music back on once at login if it did.
	if not ns.db.musicLogoutV1 then
		if ns.db.musicOffOnLogout then
			ns.musicBackOn = true
		end
		ns.db.musicLogoutV1 = true
	end
	ns.db.musicOffOnLogout = nil
	-- "No music while AFK" (Audio page) is now Go AFK's Music column on the
	-- Cameras page, the other way round.
	if ns.db.noMusicWhenAFK == false and ns.db.eventAFKMusic == nil then
		ns.db.eventAFKMusic = true
	end
	-- Stand still with the AFK camera first took Go AFK's music; it has its
	-- own now, so it starts out as Go AFK's was.
	if not ns.db.stillMusicV2 then
		if ns.db.eventStillCamera == "afk" and ns.db.eventAFKMusic == true and ns.db.eventStillMusic == nil then
			ns.db.eventStillMusic = true
		end
		ns.db.stillMusicV2 = true
	end
	-- (The migrations below up to the rows' renaming use the old rows.)
	local OLD_PLATE_KINDS = { "Mobs", "NPCs", "Own", "Other", "Pets", "Totems" }
	local OLD_NAME_KEYS = { "Mobs", "NPCs", "Own", "Other", "Pets", "Minions", "Totems", "Self" }
	-- An unticked Show (now "Out of combat") used to hide a kind in fights
	-- too; its In combat tick, greyed out then, would now show it in them.
	if not ns.db.plateOutOfCombatV1 then
		for _, kind in ipairs(OLD_PLATE_KINDS) do
			if ns.db["plateShow" .. kind] == false then
				ns.db["plateCombat" .. kind] = false
			end
		end
		ns.db.plateOutOfCombatV1 = true
	end
	-- The Nameplates page had an Out of combat column (plateShow<kind>) that
	-- also set the game's own nameplate options. It now only steers plates
	-- in cinematic mode, with a column per place: a kind kept up in
	-- cinematic mode stays kept everywhere, unless Out of combat was off.
	if ns.db.plateShowMobs ~= nil then
		for _, kind in ipairs(OLD_PLATE_KINDS) do
			local kept = (ns.db["plateCinematic" .. kind] and ns.db["plateShow" .. kind] ~= false) and true or false
			ns.db["plateCinematic" .. kind] = kept
			for _, suffix in ipairs({ "Cities", "Inns", "Dungeons", "Raids", "PvP" }) do
				ns.db["plateIn" .. suffix .. kind] = kept
			end
		end
	end
	-- "Hide nameplates in cinematic mode" was a switch of its own; with it
	-- off, every kind now stays up everywhere instead.
	if ns.db.hidePlates == false then
		for _, kind in ipairs(OLD_PLATE_KINDS) do
			ns.db["plateCombat" .. kind], ns.db["plateCinematic" .. kind] = true, true
			for _, suffix in ipairs({ "Cities", "Inns", "Dungeons", "Raids", "PvP" }) do
				ns.db["plateIn" .. suffix .. kind] = true
			end
		end
	end
	ns.db.hidePlates = nil
	-- "Hide names in cinematic mode" likewise: off, every name stays up.
	if ns.db.hideNames == false then
		for _, key in ipairs(OLD_NAME_KEYS) do
			ns.db["nameKeep" .. key] = true
		end
	end
	ns.db.hideNames = nil
	-- Names had one Keep column; a kept name stays kept in fights and everywhere.
	if not ns.db.nameGridV1 then
		for _, key in ipairs(OLD_NAME_KEYS) do
			if ns.db["nameKeep" .. key] then
				ns.db["nameCombat" .. key] = true
				for _, suffix in ipairs({ "Cities", "Inns", "Dungeons", "Raids", "PvP" }) do
					ns.db["nameIn" .. suffix .. key] = true
				end
			end
		end
		ns.db.nameGridV1 = true
	end
	-- The Nameplates page's rows now follow the game's own options. Each
	-- new row is ticked in a column wherever an old row it covers was.
	if not ns.db.plateRowsV1 then
		local function Regroup(prefixes, map, oldKeys)
			for _, prefix in ipairs(prefixes) do
				local new = {}
				for newKey, olds in pairs(map) do
					for _, old in ipairs(olds) do
						new[newKey] = new[newKey] or ns.db[prefix .. old] or nil
					end
				end
				for _, old in ipairs(oldKeys) do
					ns.db[prefix .. old] = nil
				end
				for newKey, value in pairs(new) do
					ns.db[prefix .. newKey] = value
				end
			end
		end
		local function Columns(head, open)
			local list = { head .. "Combat", open }
			for _, suffix in ipairs({ "Cities", "Inns", "Dungeons", "Raids", "PvP" }) do
				list[#list + 1] = head .. "In" .. suffix
			end
			return list
		end
		Regroup(Columns("plate", "plateCinematic"), {
			Enemies = { "Mobs", "Other" }, EnemyMinions = { "Pets", "Totems" }, EnemyMinor = { "Mobs" },
			Friends = { "Own" }, FriendlyMinions = { "Pets", "Totems" }, FriendlyNPCs = { "NPCs" },
		}, OLD_PLATE_KINDS)
		Regroup(Columns("name", "nameKeep"), {
			Self = { "Self" }, NPCs = { "Mobs", "NPCs" }, Critters = { "Mobs" }, Friends = { "Own" },
			FriendlyMinions = { "Pets", "Minions", "Totems" }, Enemies = { "Other" },
			EnemyMinions = { "Pets", "Minions", "Totems" },
		}, OLD_NAME_KEYS)
		ns.db.plateRowsV1 = true
	end
end

-- (Step 2.)
STEPS[#STEPS + 1] = function()
	-- Enemy Units split into Enemy players (still "Enemies") and Enemy NPCs:
	-- the new row starts out ticked wherever the old one was.
	if not ns.db.plateEnemyNPCsV1 then
		for _, prefix in ipairs({ "plateCombat", "plateCinematic", "plateInCities", "plateInInns",
			"plateInDungeons", "plateInRaids", "plateInPvP" }) do
			if ns.db[prefix .. "Enemies"] ~= nil then
				ns.db[prefix .. "EnemyNPCs"] = ns.db[prefix .. "Enemies"]
			end
		end
		ns.db.plateEnemyNPCsV1 = true
	end
	-- The grids' Inns column joined Open world: ticked there wherever either was.
	for _, kind in ipairs(ns.PLATE_KINDS) do
		if ns.db["plateInInns" .. kind] then ns.db["plateCinematic" .. kind] = true end
		ns.db["plateInInns" .. kind] = nil
	end
	for _, group in ipairs(ns.NAME_GROUPS) do
		if ns.db["nameInInns" .. group.key] then ns.db["nameKeep" .. group.key] = true end
		ns.db["nameInInns" .. group.key] = nil
	end
	ns.db.namePlateLinkV1 = nil
	-- The cozy, vista and fish cameras' "Play music" switches became a Music
	-- column per event: each starts from the switch for the camera it's set to.
	-- (Cameras left out, Modules.lua: waits for their events, kept till then.)
	if ns.EVENTS and (ns.db.musicCamCozy ~= nil or ns.db.musicCamVista ~= nil or ns.db.musicCamFish ~= nil) then
		local old = { cozy = ns.db.musicCamCozy, tele = ns.db.musicCamCozy, vista = ns.db.musicCamVista,
			fish = ns.db.musicCamFish }
		for _, event in ipairs(ns.EVENTS) do
			local camera = ns.db["event" .. event.key .. "Camera"] or event.camera
			if ns.EVENT_MUSIC_DEFAULT[event.camera] ~= nil and old[camera] ~= nil
				and ns.db["event" .. event.key .. "Music"] == nil then
				ns.db["event" .. event.key .. "Music"] = old[camera]
			end
		end
		ns.db.musicCamCozy, ns.db.musicCamVista, ns.db.musicCamFish = nil, nil, nil
	end
	-- The Calm Timer replaced the nameplates' linger and the letterbox's and
	-- tint's own waits after a fight; it starts from the linger.
	if ns.db.calmTime == nil then
		ns.db.calmTime = ns.db.plateCombatLinger or ns.db.letterboxCombatWait
	end
	ns.db.plateCombatLinger, ns.db.letterboxCombatWait, ns.db.tintCombatWait = nil, nil, nil
	-- And the buffs' window after a fight and each camera's own wait.
	ns.db.buffPeekCombatWindow, ns.db.musicCombatResume = nil, nil
	ns.db.fadeChat = nil -- (chat always fades in CineMode now; mouseover shows it)
	-- The Chat page's "Always show in" (Cities, Dungeons, Raids, PvP) became
	-- the Standard Frames page's Chat window row: its place columns.
	-- (Saved profiles too.)
	local function ChatPlaces(t)
		for old, list in pairs({ chatInCities = "cityShow", chatInDungeons = "instanceShow",
			chatInRaids = "instanceShow", chatInPvP = "bgShow" }) do
			if t[old] then
				t[list] = type(t[list]) == "table" and t[list] or {}
				if t[list].chat == nil then t[list].chat = true end
			end
			t[old] = nil
		end
	end
	ChatPlaces(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then ChatPlaces(saved) end
	end
	for _, mode in ipairs({ "taxi", "idle", "walk", "run", "cozy", "vista", "fish", "tele" }) do
		ns.db[mode .. "CombatWait"] = nil
	end
	-- The tele camera's tooltips followed the cozy camera's until it had its own row.
	if ns.db.tooltipOffTele == nil and ns.db.tooltipOffCozy ~= nil then
		ns.db.tooltipOffTele = ns.db.tooltipOffCozy
	end
	-- The tooltips' Never column (no showing again after hovering in a camera mode) is gone.
	for _, mode in ipairs({ "Flight", "Idle", "Cozy", "Tele", "Vista", "Fish", "Walk", "Run", "Death", "Quest" }) do
		ns.db["tooltipNever" .. mode] = nil
	end
	-- Inns had their own place in every "Turn off in" and "Keep ... in" list;
	-- they count as the open world now.
	ns.db.offInInns, ns.db.chatInInns, ns.db.musicOffInInns, ns.db.trackingOffInInns = nil, nil, nil, nil
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
		ns.db[cam[1] .. "OffInInns"] = nil
	end
	-- The "Turn off in" grid had Dungeons, Raids and PvP columns, and Party,
	-- Raid group and In group (gone): now In instance (battlegrounds and
	-- arenas too) and Open world. In instance is ticked if Dungeons or Raids
	-- was (not PvP: that would turn a camera off in dungeons and raids too).
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
		local prefix = cam[1] .. "OffIn"
		local function Merge(new, olds)
			local any, seen = false, false
			for _, old in ipairs(olds) do
				if ns.db[prefix .. old] ~= nil then
					seen = true
					any = any or ns.db[prefix .. old] == true
				end
				ns.db[prefix .. old] = nil
			end
			if seen and ns.db[prefix .. new] == nil then
				ns.db[prefix .. new] = any
			end
		end
		Merge("Instances", { "Dungeons", "Raids" })
		ns.db[prefix .. "PvP"], ns.db[prefix .. "Party"], ns.db[prefix .. "RaidGroup"] = nil, nil, nil
		ns.db[prefix .. "Group"] = nil
		-- It had an Always column too (off everywhere): every place now.
		if ns.db[cam[1] .. "OffAlways"] then
			for _, where in ipairs({ "Cities", "Instances", "World" }) do
				if not (ns.CAMERA_OFF_NEVER[cam[1]] or {})[where] then
					ns.db[prefix .. where] = true
				end
			end
		end
		ns.db[cam[1] .. "OffAlways"] = nil
	end
	-- The cozy zoom first pulled back further and came in less; update it
	-- once, unless changed.
	if not ns.db.cozySettingsV2 then
		if ns.db.cozyZoomDistance == 1 then ns.db.cozyZoomDistance = nil end
		if ns.db.cozyZoomIn == 2 then ns.db.cozyZoomIn = nil end
		ns.db.cozySettingsV2 = true
	end
	-- ...and its sway was wider and quicker, and its zoom worked from your
	-- own distance rather than a close-up.
	if ns.db.cozyLevel == 20 then ns.db.cozyLevel = nil end -- was tilting the wrong way
	-- The close-up was too tight (and a little too low); once, unless changed.
	if not ns.db.cozySettingsV4 then
		if ns.db.cozyZoomClose == 6 then ns.db.cozyZoomClose = nil end
		if ns.db.cozyLevel == 50 then ns.db.cozyLevel = nil end
		ns.db.cozySettingsV4 = true
	end
	-- The settle used to start this long before landing (default 8); now
	-- it's when the camera is locked behind you (default 5). Once, unless changed.
	if not ns.db.taxiSettleV2 then
		if ns.db.taxiSettleLead == 8 then ns.db.taxiSettleLead = nil end
		ns.db.taxiSettleV2 = true
	end
	-- Fly-bys turned to 150 degrees at first, now 160. Once, unless changed.
	if not ns.db.flyByAngleV2 then
		if ns.db.flyByAngle == 150 then ns.db.flyByAngle = nil end
		ns.db.flyByAngleV2 = true
	end
	-- The fly-by /look was on by default at first; now off by default (it may
	-- be what snaps the camera as a fly-by starts). Saved "on" goes once.
	if not ns.db.flyByLookOffV1 then
		if ns.db.flyByLook == true then ns.db.flyByLook = nil end
		ns.db.flyByLookOffV1 = true
	end
	-- Vitals' screen edges closed in evenly at first (Ramp up 0%); 50% now,
	-- saved profiles too. Once, unless changed.
	if not ns.db.lowHealthRampV2 then
		if ns.db.lowHealthRamp == 0 then ns.db.lowHealthRamp = nil end
		for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
			if type(saved) == "table" and saved.lowHealthRamp == 0 then saved.lowHealthRamp = nil end
		end
		ns.db.lowHealthRampV2 = true
	end
	-- Service NPCs' titles first kept their < > by default; off now, for
	-- everyone and every saved profile. Once.
	if not ns.db.serviceBracketsOffV1 then
		ns.db.nameServiceBrackets = nil
		for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
			if type(saved) == "table" then saved.nameServiceBrackets = nil end
		end
		ns.db.serviceBracketsOffV1 = true
	end
	-- Still too low (the ground pulled the camera in); once, unless changed.
	if not ns.db.cozySettingsV5 then
		if ns.db.cozyLevel == 40 then ns.db.cozyLevel = nil end
		ns.db.cozySettingsV5 = true
	end
	-- The cozy sway now reaches either side of your front (arriving at one
	-- side); its old narrow swing is updated once, unless changed.
	if not ns.db.cozySettingsV7 then
		if ns.db.cozyOrbitBackArc == 15 then ns.db.cozyOrbitBackArc = nil end
		ns.db.cozySettingsV7 = true
	end
	-- RP walking is deliberate: its camera now runs in cities and instances
	-- too. Once, unless changed.
	if not ns.db.walkSettingsV1 then
		if ns.db.walkOffInCities == true then ns.db.walkOffInCities = nil end
		if ns.db.walkOffInInstances == true then ns.db.walkOffInInstances = nil end
		ns.db.walkSettingsV1 = true
	end
	if not ns.db.runSettingsV6 then -- auto-run rises less (looks ahead more)
		if ns.db.runOrbitPitchUp == 10 then ns.db.runOrbitPitchUp = nil end
		ns.db.runSettingsV6 = true
	end
	if not ns.db.runSettingsV5 then -- auto-run zooms out further
		if ns.db.runZoomDistance == 5 or ns.db.runZoomDistance == 4 then ns.db.runZoomDistance = nil end
		ns.db.runSettingsV5 = true
	end
	if not ns.db.runSettingsV4 then -- livelier auto-run zoom and height changes
		for key, old in pairs({ runZoomPause = 4, runZoomTime = 10, runZoomDistance = 4, runZoomIn = 3,
			runOrbitPitchUp = 6, runOrbitPitchDown = 6, runOrbitMoveTime = 8, runOrbitPause = 4 }) do
			if ns.db[key] == old then ns.db[key] = nil end
		end
		ns.db.runSettingsV4 = true
	end
	if not ns.db.runSettingsV3 then -- auto-run's glide after a turn starts sooner
		if ns.db.runGlideDelay == 1.5 then ns.db.runGlideDelay = nil end
		ns.db.runSettingsV3 = true
	end
	if ns.db.deathSongFile then -- one song became a list to pick from
		if ns.db.deathSongFile ~= 53519 then ns.db.deathSongFiles = tostring(ns.db.deathSongFile) end
		ns.db.deathSongFile = nil
	end
	-- "Show buffs when you gain or refresh one" covered debuffs too; now they
	-- have their own switch, on if it was.
	if ns.db.debuffPeek == nil and ns.db.buffPeek ~= nil then
		ns.db.debuffPeek = ns.db.buffPeek
	end
	-- "Show buffs for" covered debuffs too; now they have their own time.
	if ns.db.debuffPeekTime == nil and ns.db.buffPeekTime ~= nil then
		ns.db.debuffPeekTime = ns.db.buffPeekTime
	end
	if not ns.db.buffPeekIgnoreV2 then -- Ghost joins the list, unless it was changed
		if ns.db.buffPeekIgnore == "2479, Plainsrunning" then ns.db.buffPeekIgnore = nil end
		ns.db.buffPeekIgnoreV2 = true
	end
	if not ns.db.deathSettingsV4 then -- starts as you fall
		if ns.db.deathOrbitDelay == 2 then ns.db.deathOrbitDelay = nil end
		ns.db.deathSettingsV4 = true
	end
	if not ns.db.deathSettingsV3 then -- a gentler rise
		if ns.db.deathLevel == 70 or ns.db.deathLevel == 60 then ns.db.deathLevel = nil end
		ns.db.deathSettingsV3 = true
	end
	if not ns.db.questCamSettingsV7 then -- the zooms in and back out go by speed, not time
		ns.db.questCamZoomTime, ns.db.questCamZoomOutTime = nil, nil
		ns.db.questCamSettingsV7 = true
	end
	if not ns.db.questCamSettingsV6 then -- a slower zoom back out (walking off, it's still quick)
		if ns.db.questCamZoomOutTime == 1.5 then ns.db.questCamZoomOutTime = nil end
		ns.db.questCamSettingsV6 = true
	end
	if not ns.db.questCamSettingsV5 then -- the side you clicked them on
		if ns.db.questCamSide == "random" then ns.db.questCamSide = nil end
		ns.db.questCamSettingsV5 = true
	end
	if not ns.db.questCamSettingsV4 then -- comes down less (lower, it met the scenery)
		if ns.db.questCamLower == 20 then ns.db.questCamLower = nil end
		ns.db.questCamSettingsV4 = true
	end
	if not ns.db.questCamSettingsV3 then -- a gentler swing
		if ns.db.questCamTime == 1.5 then ns.db.questCamTime = nil end
		ns.db.questCamSettingsV3 = true
	end
	if not ns.db.questCamSettingsV2 then -- a slower zoom
		if ns.db.questCamZoomTime == 4 then ns.db.questCamZoomTime = nil end
		ns.db.questCamSettingsV2 = true
	end
	if not ns.db.vistaSettingsV2 then -- doesn't drop down as much
		if ns.db.vistaLevel == 10 then ns.db.vistaLevel = nil end
		if ns.db.vistaOrbitPitchDown == 5 then ns.db.vistaOrbitPitchDown = nil end
		ns.db.vistaSettingsV2 = true
	end
end

-- (Step 3.)
STEPS[#STEPS + 1] = function()
	-- Auto-run's "Play music" was on by default; it's off now, unless changed.
	if not ns.db.runMusicV2 then
		if ns.db.musicCamRun == true then ns.db.musicCamRun = nil end
		ns.db.runMusicV2 = true
	end
	-- "Start a fresh song when" and "Start music anyway" became one "Play
	-- music" choice per camera: one switched off in both stays off.
	for new, old in pairs({ Flight = { "musicNewSongOnFlights", "fatigueIgnoreOnFlights" },
		Idle = { "musicNewSongWhenIdle", "fatigueIgnoreWhenIdle" },
		Cozy = { "musicNewSongWhenCozy", "fatigueIgnoreWhenCozy" },
		Walk = { "musicNewSongWhenWalking", "fatigueIgnoreWhenWalking" },
		Run = { "musicNewSongWhenAutoRun", "fatigueIgnoreWhenAutoRun" } }) do
		if ns.db[old[1]] == false and ns.db[old[2]] == false and ns.db["musicCam" .. new] == nil then
			ns.db["musicCam" .. new] = false
		end
		ns.db[old[1]], ns.db[old[2]] = nil, nil
	end
	-- Gone: "Start music anyway in a new zone" and "Ambience follows music".
	-- (A lowered ambience volume left over is put back with the other settings.)
	ns.db.fatigueIgnoreNewZone, ns.db.lastMusicZone = nil, nil
	ns.db.ambienceFollowsMusic, ns.db.ambienceScale = nil, nil
	if not ns.db.fishMissPauseV2 then -- 5 sec became 30 (moving to a new spot still ends it)
		if ns.db.fishMissPause == 5 then ns.db.fishMissPause = nil end
		ns.db.fishMissPauseV2 = true
	end
	-- The fishing event used the vista camera by default before the fish
	-- camera existed: that saved default moves over to it.
	if not ns.db.fishCamV1 then
		if ns.db.eventFishingCamera == "vista" then ns.db.eventFishingCamera = nil end
		ns.db.fishCamV1 = true
	end
	-- The Hearthstone and teleport events used the cozy camera before the tele
	-- camera existed: that saved choice moves over to it.
	if not ns.db.teleCamV1 then
		for _, key in ipairs({ "eventHearthCamera", "eventTeleportCamera" }) do
			if ns.db[key] == "cozy" then ns.db[key] = nil end
		end
		ns.db.teleCamV1 = true
	end
	if not ns.db.cozySettingsV8 then -- a slower sway
		if ns.db.cozyOrbitMoveTime == 12 then ns.db.cozyOrbitMoveTime = nil end
		ns.db.cozySettingsV8 = true
	end
	if not ns.db.cozySettingsV6 then -- a little higher again
		if ns.db.cozyLevel == 20 then ns.db.cozyLevel = nil end
		ns.db.cozySettingsV6 = true
	end
	if not ns.db.cozySettingsV3 then
		for key, old in pairs({ BackArc = 30, MinChange = 10, PitchUp = 8, PitchDown = 4,
			MoveTime = 9, DriftSpeed = 1 }) do
			if ns.db["cozyOrbit" .. key] == old then ns.db["cozyOrbit" .. key] = nil end
		end
		if ns.db.cozyZoomIn == 2 or ns.db.cozyZoomIn == 4 then ns.db.cozyZoomIn = nil end
		ns.db.cozySettingsV3 = true
	end
	-- The buff list used to start the standing-still camera; it's the cozy
	-- camera's now.
	if ns.db.idleBuffs ~= nil then
		ns.db.cozyBuffs = ns.db.idleBuffs
		if ns.db.idleAtCampfire ~= nil then ns.db.cozyBuffsOn = ns.db.idleAtCampfire end
		ns.db.idleBuffs, ns.db.idleAtCampfire = nil, nil
	end
	-- World tooltips used to be one switch for every camera mode.
	if ns.db.tooltipOffInCameraModes ~= nil then
		for _, key in ipairs({ "tooltipOffFlight", "tooltipOffIdle", "tooltipOffCozy",
			"tooltipOffWalk", "tooltipOffRun" }) do
			ns.db[key] = ns.db.tooltipOffInCameraModes
		end
		ns.db.tooltipOffInCameraModes = nil
	end
	-- They could also hide the whole time in CineMode (fadeTooltip); now
	-- it's only ever per camera mode.
	ns.db.fadeTooltip = nil
	-- Then tooltips were always hidden, with exceptions: each camera mode's
	-- Hide (tooltipOff*) became its Show anyway (tooltipShowIn*), and
	-- hiding in combat (tooltipCombat and its kinds) went.
	for _, mode in ipairs({ "Flight", "Idle", "Cozy", "Tele", "Vista", "Fish", "Walk", "Run", "Death", "Quest" }) do
		local old = ns.db["tooltipOff" .. mode]
		if old ~= nil and ns.db["tooltipShowIn" .. mode] == nil then
			ns.db["tooltipShowIn" .. mode] = not old
		end
		ns.db["tooltipOff" .. mode] = nil
	end
	ns.db.tooltipCombat, ns.db.tooltipCombatWorld = nil, nil
	ns.db.tooltipCombatUnits, ns.db.tooltipCombatUI = nil, nil
	-- Then Always hide tooltips, with each exception its own line: the
	-- kinds that showed at once after hovering show at once by themselves,
	-- and the camera modes went under one Except in these camera modes.
	ns.db.tooltipHideWorld, ns.db.tooltipHideUnits, ns.db.tooltipHideUI = nil, nil, nil
	for old, new in pairs({ tooltipQuestAtOnce = "tooltipShowQuest", tooltipGatherAtOnce = "tooltipShowGather",
		tooltipEnemyAtOnce = "tooltipShowEnemy", tooltipFriendlyAtOnce = "tooltipShowFriendly" }) do
		if ns.db[old] ~= nil and ns.db[new] == nil then
			ns.db[new] = ns.db[old]
		end
		ns.db[old] = nil
	end
	if ns.db.tooltipShowInModes == nil then
		for _, mode in ipairs({ "Flight", "Idle", "Cozy", "Tele", "Vista", "Fish", "Walk", "Run", "Death", "Quest" }) do
			if ns.db["tooltipShowIn" .. mode] then
				ns.db.tooltipShowInModes = true
			end
		end
	end
	-- Then the other way round: Hide tooltips in CineMode, in these camera
	-- modes or outside CineMode, but still show the kinds ticked. Always hide
	-- with Except outside CineMode is In CineMode; Except in these camera
	-- modes is In these camera modes with the others ticked (so plain
	-- CineMode, in no camera mode, no longer hides). Saved profiles too. Once,
	-- and only with the page's switch on: with it off, the page's never been
	-- used (or was left), so it starts over from the new defaults.
	local tooltipModes = { "Flight", "Idle", "Cozy", "Tele", "Vista", "Fish", "Walk", "Run", "Death", "Quest" }
	local function TooltipsTheOtherWay(t)
		if t.tooltipHide == nil and t.tooltipShowOutsideCine == nil and t.tooltipShowInModes == nil then
			return
		end
		local hide = t.tooltipHide ~= false
		local inModes = false
		if t.tooltipShowInModes then
			for _, mode in ipairs(tooltipModes) do
				if not t["tooltipShowIn" .. mode] then inModes = true end
			end
		end
		if t.tooltipHideInCine == nil then
			t.tooltipHideInCine = hide and not inModes
			t.tooltipHideInModes = hide and inModes
			t.tooltipHideOutsideCine = hide and t.tooltipShowOutsideCine == false
			for _, mode in ipairs(tooltipModes) do
				t["tooltipHideIn" .. mode] = inModes and not t["tooltipShowIn" .. mode]
			end
		end
		t.tooltipHide, t.tooltipShowOutsideCine, t.tooltipShowInModes = nil, nil, nil
		for _, mode in ipairs(tooltipModes) do
			t["tooltipShowIn" .. mode] = nil
		end
	end
	if not ns.db.tooltipsTheOtherWayV1 then
		if ns.db.handleTooltips then
			TooltipsTheOtherWay(ns.db)
		else
			for _, key in ipairs({ "tooltipHideInCine", "tooltipHideInModes", "tooltipHideOutsideCine",
				"tooltipShowEnemy", "tooltipShowFriendly", "tooltipShowGather", "tooltipShowQuest",
				"tooltipShowInCombat", "tooltipCombatShowEnemy", "tooltipCombatShowFriendly",
				"tooltipCombatShowElse", "tooltipReveal", "tooltipRevealDelay", "tooltipWarmTime",
				"tooltipFadeTime", "tooltipHide", "tooltipShowOutsideCine", "tooltipShowInModes" }) do
				ns.db[key] = nil
			end
			for _, mode in ipairs(tooltipModes) do
				ns.db["tooltipHideIn" .. mode], ns.db["tooltipShowIn" .. mode] = nil, nil
			end
		end
		for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
			if type(saved) == "table" then TooltipsTheOtherWay(saved) end
		end
		ns.db.tooltipsTheOtherWayV1 = true
	end
	-- The Tooltips page was Hide tooltips (in CineMode, in the camera modes
	-- ticked, outside CineMode), then But still show (kinds, a combat list,
	-- After hovering). Now it only hides in CineMode: the kinds ticked under
	-- Hide out of combat / Hide in combat, and everything in the camera modes
	-- ticked. Hiding in all of CineMode is every mode ticked and the kinds
	-- that didn't show anyway; with just the modes, plain CineMode hid
	-- nothing. Saved profiles too (missing settings were the old defaults).
	local OLD_TOOLTIP_DEFAULTS = {
		tooltipHideInCine = false, tooltipHideInModes = true, tooltipHideOutsideCine = false,
		tooltipShowEnemy = true, tooltipShowFriendly = false, tooltipShowGather = true,
		tooltipShowQuest = true, tooltipShowInCombat = true, tooltipCombatShowEnemy = true,
		tooltipCombatShowFriendly = false, tooltipCombatShowElse = false, tooltipReveal = true,
		tooltipRevealDelay = 1, tooltipWarmTime = 5,
		-- (Not tooltipFadeTime: a setting again, its being there ran all of
		-- this at every login and took it, 2026-11-18.)
	}
	local function TooltipKindsToHide(t)
		local any = false
		for key in pairs(OLD_TOOLTIP_DEFAULTS) do
			any = any or t[key] ~= nil
		end
		if not any then
			return
		end
		local function old(key)
			if t[key] == nil then return OLD_TOOLTIP_DEFAULTS[key] end
			return t[key]
		end
		-- (With the page's switch off, it starts over from the new defaults.)
		if t.handleTooltips then
			local all = old("tooltipHideInCine")
			if all or not old("tooltipHideInModes") then
				for _, mode in ipairs(tooltipModes) do
					t["tooltipHideIn" .. mode] = all
				end
			end
			local combatList = old("tooltipShowInCombat")
			t.tooltipHideEnemy = all and not old("tooltipShowEnemy")
			t.tooltipHideFriendly = all and not old("tooltipShowFriendly")
			t.tooltipHideGather = all and not old("tooltipShowGather")
			t.tooltipHideQuest = all and not old("tooltipShowQuest")
			t.tooltipHideCombatEnemy = all and not old(combatList and "tooltipCombatShowEnemy" or "tooltipShowEnemy")
			t.tooltipHideCombatElse = all and combatList and not old("tooltipCombatShowElse")
		else
			for _, mode in ipairs(tooltipModes) do
				t["tooltipHideIn" .. mode] = nil
			end
		end
		for key in pairs(OLD_TOOLTIP_DEFAULTS) do
			t[key] = nil
		end
	end
	TooltipKindsToHide(ns.db)
	for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
		if type(saved) == "table" then TooltipKindsToHide(saved) end
	end
	-- Friendlies in combat were part of Everything else; they're a line of
	-- their own now, starting as Everything else was. Saved profiles too.
	local function CombatFriendlyFromElse(t)
		if t.tooltipHideCombatFriendly == nil and t.tooltipHideCombatElse ~= nil then
			t.tooltipHideCombatFriendly = t.tooltipHideCombatElse
		end
	end
	-- Gatherables and quest objectives in combat were part of Everything
	-- else too, the same way.
	local function CombatKindsFromElse(t)
		for _, kind in ipairs({ "Gather", "Quest" }) do
			if t["tooltipHideCombat" .. kind] == nil and t.tooltipHideCombatElse ~= nil then
				t["tooltipHideCombat" .. kind] = t.tooltipHideCombatElse
			end
		end
	end
	-- At the mouse cursor was two ticks (always, in fights) before it was a choice.
	local function CursorModeFromTicks(t)
		if t.tooltipCursorMode == nil and (t.tooltipAtCursor or t.tooltipAtCursorCombat) then
			t.tooltipCursorMode = t.tooltipAtCursor and "cursor" or "combat"
		end
		t.tooltipAtCursor, t.tooltipAtCursorCombat = nil, nil
	end
	CursorModeFromTicks(ns.db)
	for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
		if type(saved) == "table" then CursorModeFromTicks(saved) end
	end
	CombatKindsFromElse(ns.db)
	for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
		if type(saved) == "table" then CombatKindsFromElse(saved) end
	end
	CombatFriendlyFromElse(ns.db)
	for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
		if type(saved) == "table" then CombatFriendlyFromElse(saved) end
	end
	-- The cozy and vista triggers used to be switches on those cameras' pages;
	-- they're events now, each picking its camera. A switched-off trigger
	-- becomes "no camera".
	local oldTriggers = { Campfire = "cozyBuffsOn", Sit = "cozySit", Sleep = "cozySleep",
		Dance = "cozyDance", Kneel = "cozyKneel", Chair = "cozyChair", Weapon = "cozyWeapon",
		Stare = "vistaStare" }
	for event, old in pairs(oldTriggers) do
		if ns.db[old] == false and ns.db["event" .. event .. "Camera"] == nil then
			ns.db["event" .. event .. "Camera"] = "none"
		end
	end
end

-- (Step 4.)
STEPS[#STEPS + 1] = function()
	-- Events had "Start right away", then a delay ("Wait") and a "Stop on
	-- move" switch each; they now start right away and always stop on moving.
	-- (Each load: none with Cameras left out, Modules.lua.)
	for _, event in ipairs(ns.EVENTS or {}) do
		local key = "event" .. event.key
		ns.db[key .. "Instant"], ns.db[key .. "Delay"], ns.db[key .. "StopOnMove"] = nil, nil, nil
	end
	-- One camera input pause used to cover the flight and AFK cameras; each
	-- has its own now. Only a changed one carries over.
	if ns.db.cameraInputPause and ns.db.cameraInputPause ~= 15 then
		ns.db.taxiInputPause = ns.db.taxiInputPause or ns.db.cameraInputPause
		ns.db.idleInputPause = ns.db.idleInputPause or ns.db.cameraInputPause
	end
	-- The quest cam's side used to be two switches (random, else left).
	if ns.db.questCamRandomSide == false and ns.db.questCamSide == nil then
		ns.db.questCamSide = ns.db.questCamLeft and "left" or "right"
	end
	-- When the tint shows used to be one choice: always, only on flights or
	-- only standing still (the last two never in combat).
	if ns.db.tintWhen == "flight" or ns.db.tintWhen == "idle" then
		ns.db.tintMoving, ns.db.tintInCombat = false, false
		ns.db.tintFlight = ns.db.tintWhen == "flight"
		ns.db.tintStill = ns.db.tintWhen == "idle"
	end
	-- The letterbox and tint first showed by situation (moving around,
	-- standing still, on flights, in combat): now by place, with fights
	-- their own column. In combat off is Combat ticked; the rest go.
	-- Battlegrounds and arenas were part of Instances on the Camera Modes
	-- grid: their own column now, starting as Instances was. (The live
	-- settings and each saved profile alike.)
	local function CarryOver(settings)
		for _, effect in ipairs(ns.EFFECT_GRID) do
			local inCombat = settings[effect .. "InCombat"]
			if inCombat ~= nil and settings[effect .. "OffInCombat"] == nil then
				settings[effect .. "OffInCombat"] = not inCombat
			end
			for _, old in ipairs({ "Moving", "Still", "Flight", "InCombat" }) do
				settings[effect .. old] = nil
			end
		end
		settings.visualEffectsAlways = nil -- (Fade the UI off shows them over the normal UI now)
		for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
			local instances = settings[cam[1] .. "OffInInstances"]
			if instances ~= nil and settings[cam[1] .. "OffInBGs"] == nil then
				settings[cam[1] .. "OffInBGs"] = instances
			end
		end
	end
	CarryOver(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then CarryOver(saved) end
	end
	-- The raid frames' threat highlight got a row: into saved Mouseover
	-- groups with the role icons, as the default groups have it. Once.
	if not ns.db.raidThreatHoverV1 then
		local function AddThreatRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.raidroles and not has.raidthreat then
					table.insert(group.members, "raidthreat")
				end
			end
		end
		AddThreatRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddThreatRow(saved.hoverGroups) end
		end
		ns.db.raidThreatHoverV1 = true
	end
	-- The raid frames' target highlight, an on/off switch (showRaidTargetOutline),
	-- got a full row: switched off, its Always tick starts off; and into saved
	-- Mouseover groups with the threat highlight, as the default groups have it.
	if not ns.db.raidTargetRowV1 then
		local function MoveTargetRow(saved)
			if saved.showRaidTargetOutline == false and type(saved.cineShow) == "table"
				and saved.cineShow.raidtarget == nil then
				saved.cineShow.raidtarget = false
			end
			saved.showRaidTargetOutline = nil
			for _, group in ipairs(saved.hoverGroups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.raidthreat and not has.raidtarget then
					table.insert(group.members, "raidtarget")
				end
			end
		end
		MoveTargetRow(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then MoveTargetRow(saved) end
		end
		ns.db.raidTargetRowV1 = true
	end
	-- The raid frames' ready check icon got a row: into saved Mouseover
	-- groups with the target highlight, as the default groups have it.
	if not ns.db.raidReadyRowV1 then
		local function AddReadyRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.raidtarget and not has.raidready then
					table.insert(group.members, "raidready")
				end
			end
		end
		AddReadyRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddReadyRow(saved.hoverGroups) end
		end
		ns.db.raidReadyRowV1 = true
	end
	-- The pet portrait got a row apart from yours: into saved Mouseover
	-- groups with your portrait, as the default groups have it. Once.
	if not ns.db.petFrameHoverV1 then
		local function AddPetRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.player and not has.petframe then
					table.insert(group.members, "petframe")
				end
			end
		end
		AddPetRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddPetRow(saved.hoverGroups) end
		end
		ns.db.petFrameHoverV1 = true
	end
	-- A Mouseover group's When button ("Any time", "Only out of combat", "Only
	-- in combat") became its own Show in row: a group that had one gets its rule
	-- ("not combat", "combat", ns.HoverWhenRule: exactly what the old words
	-- were, the fight alone) under its row's key, in the live settings, each
	-- saved profile and each reset point alike, and the when dropped once the
	-- rule's written. A copy of the groups' Raid Frame Manager that said Any
	-- time keeps saying it (an empty rule: Core.lua seeds its "not combat"
	-- default only where there's none). Once. (A group that still has a when
	-- later, an old shared string, is carried the first time it's asked.)
	if not ns.db.hoverWhenV1 and ns.CarryHoverWhen then
		local function CarryWhen(settings)
			for _, group in ipairs(type(settings.hoverGroups) == "table" and settings.hoverGroups or {}) do
				if type(group) == "table" then ns.CarryHoverWhen(settings, group) end
			end
		end
		CarryWhen(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CarryWhen(saved) end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then CarryWhen(point) end
		end
		ns.db.hoverWhenV1 = true
	end
	-- The bags got a row apart from the micro menu's: each mouseover group
	-- with the micro menu gets them too, and its role hides and rule (its
	-- ticks they follow until set). The live settings and each saved
	-- profile's alike. Once.
	if not ns.db.bagsHoverV1 then
		local function AddBagsRow(groups)
			for _, group in ipairs(groups or {}) do
				local has, at = {}, nil
				for i, key in ipairs(group.members or {}) do
					has[key] = true
					if key == "micro" then at = i end
				end
				if at and not has.bags then
					table.insert(group.members, at + 1, "bags")
				end
			end
		end
		local function CarryMicro(settings)
			AddBagsRow(settings.hoverGroups)
			for _, list in ipairs({ "tankHide", "healerHide", "damageHide", "frameRules" }) do
				local t = settings[list]
				if type(t) == "table" and t.micro ~= nil and t.bags == nil then t.bags = t.micro end
			end
		end
		CarryMicro(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CarryMicro(saved) end
		end
		ns.db.bagsHoverV1 = true
	end
	-- Your own frame's parts got settings apart from the target grid's You
	-- row (unitPartSelf<part>, which covered both): each starts as that row
	-- had it. The live settings and each saved profile alike. Once.
	if not ns.db.unitPartPlayerV1 then
		local function CarryPlayerParts(settings)
			for _, part in ipairs(ns.UNIT_PARTS) do
				if settings["unitPartPlayer" .. part] == nil and settings["unitPartSelf" .. part] ~= nil then
					settings["unitPartPlayer" .. part] = settings["unitPartSelf" .. part]
				end
			end
		end
		CarryPlayerParts(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CarryPlayerParts(saved) end
		end
		ns.db.unitPartPlayerV1 = true
	end
	-- The target, focus and target of target frames' parts went from a row
	-- per kind of unit (unitPart<prefix><kind><part>) to one setting each
	-- (unitPart<frame><part>): hidden where every kind had it hidden; on
	-- the target frame, shown for just some kinds, a rule naming those
	-- (the rules' words for your target); elsewhere, shown. The live
	-- settings and each saved profile alike. Once.
	if not ns.db.unitPartFramesV1 then
		local KIND_WORDS = { Self = "targetself", EnemyPlayer = "enemyplayer", EnemyNPC = "hostilenpc",
			NeutralPlayer = "neutralplayer", NeutralNPC = "neutralnpc", FriendlyPlayer = "friendlyplayer",
			FriendlyNPC = "friendlynpc" }
		local KINDS = { "Self", "EnemyPlayer", "EnemyNPC", "NeutralPlayer", "NeutralNPC", "FriendlyPlayer", "FriendlyNPC" }
		local function CarryFrameParts(settings)
			for _, frame in ipairs({ { "Target", "" }, { "ToT", "ToT" }, { "Focus", "Focus" }, { "FocusToT", "FocusToT" } }) do
				for _, part in ipairs(ns.UNIT_PARTS) do
					local key = "unitPart" .. frame[1] .. part
					if DEFAULTS[key] ~= nil and settings[key] == nil then
						-- (Threat was only ever on NPCs you can fight.)
						local kinds = part == "Threat" and { "EnemyNPC", "NeutralNPC" } or KINDS
						local shown = {}
						for _, kind in ipairs(kinds) do
							if settings["unitPart" .. frame[2] .. kind .. part] ~= false then
								shown[#shown + 1] = KIND_WORDS[kind]
							end
						end
						if #shown == 0 then
							settings[key] = false
						elseif #shown < #kinds and frame[1] == "Target" then
							settings.frameRules = settings.frameRules or {}
							if not settings.frameRules[key] then
								settings[key] = false
								settings.frameRules[key] = table.concat(shown, " or ")
							end
						end
					end
				end
			end
		end
		CarryFrameParts(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CarryFrameParts(saved) end
		end
		ns.db.unitPartFramesV1 = true
	end
	-- Friendly plates in dungeons and raids got a setting of their own
	-- (plateInstance<kind>): each starts as the grids left it there, grouped
	-- and out of fights (what kept that kind on before), else hidden. The
	-- live settings and each saved profile alike. Once.
	if not ns.db.plateInstanceModesV1 then
		local ROWS = {
			Friends = { "Friends", "GroupMembers" },
			FriendlyMinions = { "FriendlyMinions", "MyPet", "GroupMinions" },
			FriendlyNPCs = { "FriendlyNPCs" },
		}
		local function CarryInstanceModes(settings)
			local function On(key)
				local value = settings[key]
				if value == nil then value = DEFAULTS[key] end
				return value and true or false
			end
			for kind, rows in pairs(ROWS) do
				if settings["plateInstance" .. kind] == nil then
					local shown = false
					for _, row in ipairs(rows) do
						for _, prefix in ipairs({ "plateInInstances", "plateAlways", "plateGroup", "plateCombat" }) do
							shown = shown or On(prefix .. row)
						end
					end
					settings["plateInstance" .. kind] = shown and "show" or "hide"
				end
			end
		end
		if not ns.newInstall then
			CarryInstanceModes(ns.db)
		end
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CarryInstanceModes(saved) end
		end
		ns.db.plateInstanceModesV1 = true
	end
end

-- (Step 5.)
STEPS[#STEPS + 1] = function()
	-- The personal resource bars' power half got a row apart from the
	-- health bar: into saved Mouseover groups with it. Once.
	if not ns.db.prdPowerHoverV1 then
		local function AddPowerRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.prd and not has.prdpower then
					table.insert(group.members, "prdpower")
				end
			end
		end
		AddPowerRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddPowerRow(saved.hoverGroups) end
		end
		ns.db.prdPowerHoverV1 = true
	end
	-- And the mana bar's row (PersonalMana.lua), with the power half. Once.
	if not ns.db.prdManaHoverV1 then
		local function AddManaRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.prdpower and not has.prdmana then
					table.insert(group.members, "prdmana")
				end
			end
		end
		AddManaRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddManaRow(saved.hoverGroups) end
		end
		ns.db.prdManaHoverV1 = true
	end
	-- The mana bar's row followed the resource bar (the Cinema profile's):
	-- its own Always now, the bar's few seconds after you use mana. Once.
	if not ns.db.prdManaFollowV1 then
		local function Unfollow(follow)
			if type(follow) == "table" and follow.prdmana == "prdpower" then follow.prdmana = nil end
		end
		Unfollow(ns.db.rowFollow)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Unfollow(saved.rowFollow) end
		end
		ns.db.prdManaFollowV1 = true
	end
	-- The minimap header got a row apart from the minimap: into saved
	-- Mouseover groups with the minimap, as the default groups have it. Once.
	if not ns.db.minimapHeaderHoverV1 then
		local function AddHeaderRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.minimap and not has.minimapheader then
					table.insert(group.members, "minimapheader")
				end
			end
		end
		AddHeaderRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddHeaderRow(saved.hoverGroups) end
		end
		ns.db.minimapHeaderHoverV1 = true
	end
	-- What's on the header (its name, buttons and clock) got rows apart from
	-- the minimap too.
	if not ns.db.minimapHeaderPartsHoverV1 then
		local function AddButtonRows(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				for _, key in ipairs({ "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock" }) do
					if has.minimap and not has[key] then
						table.insert(group.members, key)
					end
				end
			end
		end
		AddButtonRows(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddButtonRows(saved.hoverGroups) end
		end
		ns.db.minimapHeaderPartsHoverV1 = true
	end
	-- And the day and night dial, later still.
	if not ns.db.minimapDialHoverV1 then
		local function AddDialRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.minimap and not has.minimapdial then
					table.insert(group.members, "minimapdial")
				end
			end
		end
		AddDialRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddDialRow(saved.hoverGroups) end
		end
		ns.db.minimapDialHoverV1 = true
	end
	-- And the addon buttons (ours was in the minimap's own row) and the coordinates.
	if not ns.db.minimapAddonsHoverV1 then
		local function AddEdgeRows(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				for _, key in ipairs({ "minimapaddons", "minimapcoords" }) do
					if has.minimap and not has[key] then
						table.insert(group.members, key)
					end
				end
			end
		end
		AddEdgeRows(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddEdgeRows(saved.hoverGroups) end
		end
		ns.db.minimapAddonsHoverV1 = true
	end
	-- And the game's addon compartment: into saved groups with the minimap,
	-- and into Reveal shows lists that have the addon buttons. Once.
	if not ns.db.minimapCompartmentV1 then
		local function AddCompartmentRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.minimap and not has.minimapcompartment then
					table.insert(group.members, "minimapcompartment")
				end
			end
		end
		local function AddCompartmentPart(db)
			local parts = db.minimapRevealParts
			if type(parts) == "string" and (parts .. ","):find("minimapaddons,", 1, true)
				and not (parts .. ","):find("minimapcompartment,", 1, true) then
				db.minimapRevealParts = parts .. ",minimapcompartment"
			end
		end
		AddCompartmentRow(ns.db.hoverGroups)
		AddCompartmentPart(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				AddCompartmentRow(saved.hoverGroups)
				AddCompartmentPart(saved)
			end
		end
		ns.db.minimapCompartmentV1 = true
	end
	-- The unread mail icon got a row of its own (it faded with the map):
	-- into saved groups with the minimap, and into Reveal shows lists that
	-- name any part, so it still comes up with the map. Once.
	if not ns.db.minimapMailV1 then
		local function AddMailRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.minimap and not has.minimapmail then
					table.insert(group.members, "minimapmail")
				end
			end
		end
		local function AddMailPart(db)
			local parts = db.minimapRevealParts
			if type(parts) == "string" and parts ~= ""
				and not (parts .. ","):find("minimapmail,", 1, true) then
				db.minimapRevealParts = parts .. ",minimapmail"
			end
		end
		AddMailRow(ns.db.hoverGroups)
		AddMailPart(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				AddMailRow(saved.hoverGroups)
				AddMailPart(saved)
			end
		end
		ns.db.minimapMailV1 = true
	end
	-- The objective boxes under the minimap went with the quest tracker
	-- (always up); now with the minimap: into saved groups with it. Once.
	if not ns.db.belowMinimapHoverV1 then
		local function AddBelowRow(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.minimap and not has.belowminimap then
					table.insert(group.members, "belowminimap")
				end
			end
		end
		AddBelowRow(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then AddBelowRow(saved.hoverGroups) end
		end
		ns.db.belowMinimapHoverV1 = true
	end
	-- The chat menu button got a Mouseover row of its own (it was the chat
	-- window's): into saved groups with chat, so nothing changes till it's
	-- taken out. Once.
	if not ns.db.chatMenuHoverV1 then
		local function AddChatMenuRow(groups)
			for _, group in ipairs(type(groups) == "table" and groups or {}) do
				local has = {}
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.chat and not has.chatmenu then
					table.insert(group.members, "chatmenu")
				end
			end
		end
		AddChatMenuRow(ns.db.hoverGroups)
		for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
			if type(saved) == "table" then AddChatMenuRow(saved.hoverGroups) end
		end
		ns.db.chatMenuHoverV1 = true
	end
	-- The chat's tabs and each button beside it got rows of their own (they
	-- were the chat window's): into saved groups with chat, so hovering it
	-- still brings them. (Not the chat menu: groups have had it since
	-- chatMenuHoverV1, and one taken out stays out. chatbuttons: one row for
	-- all the buttons for a while, uncommitted, dropped.) Once.
	if not ns.db.chatPartsHoverV2 then
		local function AddChatPartRows(groups)
			for _, group in ipairs(type(groups) == "table" and groups or {}) do
				local has = {}
				for i = #(group.members or {}), 1, -1 do
					if group.members[i] == "chatbuttons" then table.remove(group.members, i) end
				end
				for _, key in ipairs(group.members or {}) do has[key] = true end
				if has.chat then
					for _, key in ipairs({ "chattabs", "chatchannels", "chatquickjoin", "chatfriends", "chatdeafen",
						"chatmute" }) do
						if not has[key] then table.insert(group.members, key) end
					end
				end
			end
		end
		AddChatPartRows(ns.db.hoverGroups)
		for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
			if type(saved) == "table" then AddChatPartRows(saved.hoverGroups) end
		end
		ns.db.chatPartsHoverV1 = nil
		ns.db.chatPartsHoverV2 = true
	end
	-- Roll Vision was first off by default; on once. Saved profiles too.
	if not ns.db.rollWindowV1 then
		ns.db.rollWindow = true
		for _, saved in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
			if type(saved) == "table" then saved.rollWindow = true end
		end
		ns.db.rollWindowV1 = true
	end
	-- Roll Vision on again for Subtle, which turned it off (it stays away by
	-- itself now while another roll addon is in use). Live and saved; any
	-- other profile's off is yours and stays. Once.
	if not ns.db.rollWindowV2 then
		if (ns.db.liveProfile or ns.db.profile) == "Subtle" then ns.db.rollWindow = true end
		local subtle = type(ns.db.profiles) == "table" and ns.db.profiles.Subtle
		if type(subtle) == "table" then subtle.rollWindow = true end
		ns.db.rollWindowV2 = true
	end
	-- The vignette and weather went with the tint's row of the Visual
	-- Effects grid: rows of their own now, starting as the tint's was. Once.
	if not ns.db.effectGridV2 then
		local function SplitTintRow(settings)
			for _, effect in ipairs({ "vignette", "weather" }) do
				for _, column in ipairs({ "OffInCities", "OffInInstances", "OffInBGs", "OffInWorld",
					"OffInCombat", "OnlyInCameras" }) do
					if settings["tint" .. column] ~= nil and settings[effect .. column] == nil then
						settings[effect .. column] = settings["tint" .. column]
					end
				end
			end
		end
		SplitTintRow(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then SplitTintRow(saved) end
		end
		ns.db.effectGridV2 = true
	end
end

-- (Step 6.)
STEPS[#STEPS + 1] = function()
	-- The auto-run camera now waits 5 seconds by default: into every profile
	-- too, whatever it had. Once.
	if not ns.db.runCameraDelayV1 then
		ns.db.runCameraDelay = 5
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.runCameraDelay = 5 end
		end
		ns.db.runCameraDelayV1 = true
	end
	-- ...and now 10 seconds: into every profile too, whatever it had. Once.
	if not ns.db.runCameraDelayV2 then
		ns.db.runCameraDelay = 10
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.runCameraDelay = 10 end
		end
		ns.db.runCameraDelayV2 = true
	end
	-- Every camera mode is off in battlegrounds and arenas now: ticked in
	-- every profile too, whatever it had. Once.
	if not ns.db.camsOffInBGsV1 then
		local function OffInBGs(t)
			for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
				if not (ns.CAMERA_OFF_NEVER[cam[1]] or {}).BGs then
					t[cam[1] .. "OffInBGs"] = true
				end
			end
		end
		OffInBGs(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then OffInBGs(saved) end
		end
		ns.db.camsOffInBGsV1 = true
	end
	-- The game's damage meter no longer comes up in fights by default: its
	-- In combat box unticked in every profile too, whatever it had. Once.
	if not ns.db.metersCombatV1 then
		local function MetersOff(t)
			if type(t.combatShow) ~= "table" then t.combatShow = {} end
			t.combatShow.meters = false
		end
		MetersOff(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then MetersOff(saved) end
		end
		ns.db.metersCombatV1 = true
	end
	-- The party frames and raid frames' players show while you're grouped
	-- by default: their Grouped boxes ticked in every profile too. Once.
	if not ns.db.groupFramesV1 then
		local function GroupedOn(t)
			if type(t.groupShow) ~= "table" then t.groupShow = {} end
			t.groupShow.party = true
			t.groupShow.raidplayers = true
		end
		GroupedOn(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then GroupedOn(saved) end
		end
		ns.db.groupFramesV1 = true
	end
	-- No death camera in instances by default (but in Pure Cinema): its
	-- Instances box ticked in every profile too, whatever it had. Once.
	-- (Saved profiles drop theirs, to follow their base.)
	if not ns.db.deathInstancesV1 then
		if (ns.db.liveProfile or ns.db.profile) ~= "Pure Cinema" then
			ns.db.deathOffInInstances = true
		end
		for name, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" and name ~= "Pure Cinema" then saved.deathOffInInstances = nil end
		end
		ns.db.deathInstancesV1 = true
	end
	-- The weather tint now shows at full strength by default: into every
	-- profile too, whatever it had. Once.
	if not ns.db.weatherStrengthV1 then
		ns.db.weatherTintStrength = 1
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.weatherTintStrength = 1 end
		end
		ns.db.weatherStrengthV1 = true
	end
	-- The weather tint off to start with (2026-11-12): 0 here and in
	-- every saved profile, whatever it had. Once.
	if not ns.db.weatherStrengthV2 then
		ns.db.weatherTintStrength = 0
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.weatherTintStrength = 0 end
		end
		ns.db.weatherStrengthV2 = true
	end
	-- Cinema's Story cards now take in achievements' progress (Explore
	-- progress, Almost there, Achievement step: ProfileModules.lua): on for
	-- a player on Cinema and in their saved Cinema. Once.
	if not ns.db.cinemaProgressCardsV1 then
		local function On(t)
			if type(t) ~= "table" then return end
			t.cardExploreOn, t.cardAlmostOn, t.cardStepOn = true, true, true
		end
		if (ns.db.liveProfile or ns.db.profile) == "Cinema" then On(ns.db) end
		On(ns.db.profiles and ns.db.profiles.Cinema)
		ns.db.cinemaProgressCardsV1 = true
	end
	-- Pure Cinema shows the new target arrow on plates in CineMode (it has
	-- no target frame): into the live settings while it's the profile in
	-- use, once. (Saved copies follow their base.)
	if not ns.db.targetArrowV1 then
		if (ns.db.liveProfile or ns.db.profile) == "Pure Cinema" then
			for _, prefix in ipairs({ "plateCinematic", "plateCombat", "plateInPvP", "plateInBGs", "plateInInstances" }) do
				ns.db[prefix .. "PartTargetArrow"] = true
			end
		end
		ns.db.targetArrowV1 = true
	end
	-- Your target's Also color went to its aggro row too, while it was
	-- after you: that row has its own now, as your target's to start. Once.
	if not ns.db.aggroColorV1 then
		for _, part in ipairs({ "Name", "Bar", "Border" }) do
			if ns.db["targetColor" .. part] ~= nil then
				ns.db["aggroColor" .. part] = ns.db["targetColor" .. part]
			end
		end
		ns.db.aggroColorV1 = true
	end
	-- The unit under the mouse takes just the marks over its plate now (see
	-- PlateParts): one round or under it goes back to the default.
	local over = { arrow = true, chevron = true, diamond = true, none = true }
	if ns.db.mouseoverMarkStyle ~= nil and not over[ns.db.mouseoverMarkStyle] then
		ns.db.mouseoverMarkStyle = nil
	end
	-- The Buffs/debuffs page's peeks as their defaults in every profile
	-- (debuffs now held until gone, long auras skipped). Once. (Not the
	-- ignore list: that's the player's own. Saved profiles drop theirs, to
	-- follow their base.)
	if not ns.db.buffPeekDefaultsV1 then
		for _, key in ipairs({ "buffPeek", "buffPeekAfterCombat", "buffPeekIgnoreSelf", "debuffPeek",
			"debuffPeekAfterCombat", "debuffPeekUntilGone", "buffPeekIgnoreLong", "buffPeekLongMinutes",
			"buffPeekTime", "debuffPeekTime" }) do
			ns.db[key] = DEFAULTS[key]
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" then saved[key] = nil end
			end
		end
		ns.db.buffPeekDefaultsV1 = true
	end
	-- Buffs you cast on yourself peek now, showing just the new one
	-- (Buffs/debuffs page): those two as their defaults in every profile.
	-- Once.
	if not ns.db.buffPeekDefaultsV2 then
		for _, key in ipairs({ "buffPeekIgnoreSelf", "buffPeekOnlyNew" }) do
			ns.db[key] = DEFAULTS[key]
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" then saved[key] = nil end
			end
		end
		ns.db.buffPeekDefaultsV2 = true
	end
	-- The debuffs Heroism, Bloodlust and the like leave (Sated, Exhaustion,
	-- Temporal Displacement, Insanity, Fatigued, the Evoker's Exhaustion)
	-- added to the ignore list, where it's set, unless there already (by
	-- ID or name). Once.
	if not ns.db.buffPeekLustV1 then
		local list = ns.db.buffPeekIgnore
		if type(list) == "string" then
			local have = {}
			for entry in list:gmatch("[^,]+") do
				have[entry:match("^%s*(.-)%s*$"):lower()] = true
			end
			for _, id in ipairs(ns.LUST_DEBUFFS) do
				local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
					or GetSpellInfo and GetSpellInfo(id)
				if not have[tostring(id)] and not (name and have[name:lower()]) then
					list = (list:match("^%s*$") and "" or list .. ", ") .. id
				end
			end
			ns.db.buffPeekIgnore = list
		end
		ns.db.buffPeekLustV1 = true
	end
	-- Campfire Nearby (the smoke of a fire somewhere close) added to the
	-- ignore list, where it's set, unless there already. Once.
	if not ns.db.buffPeekCampfireV1 then
		local list = ns.db.buffPeekIgnore
		if type(list) == "string" and not (", " .. list:lower() .. ","):find(",%s*campfire nearby%s*,") then
			ns.db.buffPeekIgnore = (list:match("^%s*$") and "" or list .. ", ") .. "Campfire Nearby"
		end
		ns.db.buffPeekCampfireV1 = true
	end
	-- Violet Flames added to the ignore list the same way. Once.
	if not ns.db.buffPeekVioletV1 then
		local list = ns.db.buffPeekIgnore
		if type(list) == "string" and not (", " .. list:lower() .. ","):find(",%s*violet flames%s*,") then
			ns.db.buffPeekIgnore = (list:match("^%s*$") and "" or list .. ", ") .. "Violet Flames"
		end
		ns.db.buffPeekVioletV1 = true
	end
	-- Heal Vision (Vision page) as its defaults in every profile: its grid
	-- unticked, the options as the defaults say. Once. (Saved profiles drop
	-- theirs, to follow their base.)
	-- Speech from behind you as big and solid as the bubbles overhead now:
	-- its size and opacity still at their old defaults (smaller, fainter)
	-- take the new ones, here and in saved profiles. Ones you'd changed
	-- stay. Once.
	if not ns.db.speechBehindLookV2 then
		local was = { speechBehindScale = 0.9, speechBehindAlpha = 0.8 }
		for key, old in pairs(was) do
			if ns.db[key] == old then ns.db[key] = DEFAULTS[key] end
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" and saved[key] == old then saved[key] = DEFAULTS[key] end
			end
		end
		ns.db.speechBehindLookV2 = true
	end
	-- The Zone card (the lower third) without an outline now: its outline
	-- still following the Default style takes the new default, here and
	-- in saved profiles. Ones you'd set stay. Once.
	if not ns.db.cardZoneOutlineV1 then
		if ns.db.cardOutline_zone == "default" then ns.db.cardOutline_zone = DEFAULTS.cardOutline_zone end
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" and saved.cardOutline_zone == "default" then
				saved.cardOutline_zone = DEFAULTS.cardOutline_zone
			end
		end
		ns.db.cardZoneOutlineV1 = true
	end
	if not ns.db.healVisionDefaultsV1 then
		for key, value in pairs(DEFAULTS) do
			if key:find("^healVision") then
				ns.db[key] = value
				for _, saved in pairs(ns.db.profiles or {}) do
					if type(saved) == "table" then saved[key] = nil end
				end
			end
		end
		ns.db.healVisionDefaultsV1 = true
	end
	-- The Skyriding Cam, out of the dev copy, on to start with: every saved
	-- setting of its back to its default, in every profile. Once. (Nobody
	-- could have picked them: the release had no page, only old defaults
	-- saved, off among them.)
	-- The cursor sweep (Nearby ore, herbs and treasure on WoW Forever) off
	-- again and Keep open's gathering tracking on again, in every profile,
	-- once: v2.0.71 turned the sweep on for everyone, and on Forever it let a
	-- quest area's outline show over the screen.
	if not ns.db.minimapNodesOffV1 then
		for _, key in ipairs({ "minimapNodesByCursor", "minimapKeepOre", "minimapKeepHerbs", "minimapKeepTreasure" }) do
			ns.db[key] = DEFAULTS[key]
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" then
					saved[key] = nil
					if type(saved.settings) == "table" then saved.settings[key] = nil end
				end
			end
		end
		ns.db.minimapNodesOffV1 = true
	end
	-- Nearby Dots' In combat too and Except in boxes became its Show in row
	-- (2026-11-13): what you'd changed there moved onto the row's ticks,
	-- once. (Open world is ticked to start with; Instances covers both
	-- Dungeons and Raids.)
	if not ns.db.nodesShowInV1 then
		local key, db = "minimap:dots", ns.db
		local function Tick(list, on)
			if on and type(db[list]) == "table" and db[list][key] == nil then db[list][key] = true end
		end
		Tick("combatShow", db.minimapNodesInCombat == true)
		Tick("cityShow", db.nodesOffInCities == false)
		Tick("instanceShow", db.nodesOffInDungeons == false or db.nodesOffInRaids == false)
		Tick("bgShow", db.nodesOffInPvP == false)
		-- (Keep open's Tracking, its Except in likewise.)
		key = "minimap:tracking"
		Tick("cityShow", db.trackingOffInCities == false)
		Tick("instanceShow", db.trackingOffInDungeons == false or db.trackingOffInRaids == false)
		Tick("bgShow", db.trackingOffInPvP == false)
		db.nodesShowInV1 = true
	end
end

-- (Step 7.)
STEPS[#STEPS + 1] = function()
	if not ns.db.skyrideDefaultsV1 then
		for key, value in pairs(DEFAULTS) do
			if key:find("^skyride") then
				ns.db[key] = value
				for _, saved in pairs(ns.db.profiles or {}) do
					if type(saved) == "table" then
						saved[key] = nil
						if type(saved.settings) == "table" then saved.settings[key] = nil end
					end
				end
			end
		end
		ns.db.skyrideDefaultsV1 = true
	end
	-- Glow on quest objects off to start with now: it turned on the game's
	-- interact key, with an icon and plate over NPCs you face, and players
	-- couldn't find what did it. Off in every profile. Once: tick it again
	-- and it stays.
	if not ns.db.questGlowOffV1 then
		ns.db.questObjectGlow = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.questObjectGlow = nil
				if type(saved.settings) == "table" then saved.settings.questObjectGlow = nil end
			end
		end
		ns.db.questGlowOffV1 = true
	end
	-- Force reload on Settings exit and Hide the minimap button in gamepad
	-- mode (Gamepad Frames page), guards against the game's freeze closing
	-- Settings in gamepad mode: gone 2026-11-17, the freeze looks fixed
	-- (user). Their saved values cleared, in every profile too. (Off to
	-- start with from 2026-11-11: forceReloadOffV1, hideMinimapButtonGamepadOffV1.)
	if not ns.db.gamepadFreezeGuardsGoneV1 then
		for _, key in ipairs({ "forceReloadOnSettingsExit", "hideMinimapButtonGamepad",
			"forceReloadOffV1", "hideMinimapButtonGamepadOffV1" }) do
			ns.db[key] = nil
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" then
					saved[key] = nil
					if type(saved.settings) == "table" then saved.settings[key] = nil end
				end
			end
		end
		ns.db.gamepadFreezeGuardsGoneV1 = true
	end
	-- Nameplates: Friendly players' and Friendly minions' Grouped (in the
	-- Location dropdown) off to start with now (2026-11-12): it showed every
	-- friendly player's plate in a party, and Ctrl+V couldn't hide them
	-- (CurseForge report). Off in every profile. Once: tick it again and it
	-- stays.
	if not ns.db.plateGroupFriendsOffV1 then
		for _, key in ipairs({ "plateGroupFriends", "plateGroupFriendlyMinions" }) do
			ns.db[key] = false
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" then
					saved[key] = nil
					if type(saved.settings) == "table" then saved.settings[key] = nil end
				end
			end
		end
		ns.db.plateGroupFriendsOffV1 = true
	end
	-- Interface Recolor's raid Health bars on to start with now (2026-11-10):
	-- it began off, which saved off without anyone choosing it. Once: untick
	-- it again and it stays.
	if not ns.db.irRaidHealthOnV1 then
		ns.db.irRaidHealth = true
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.irRaidHealth = nil
				if type(saved.settings) == "table" then saved.settings.irRaidHealth = nil end
			end
		end
		ns.db.irRaidHealthOnV1 = true
	end
	-- Interface Recolor's XP bar color off to start with now (2026-11-10): it
	-- began on, which saved on without anyone choosing it. Once: tick it again
	-- and it stays.
	if not ns.db.xpBarsOffV1 then
		ns.db.xpBars = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.xpBars = nil
				if type(saved.settings) == "table" then saved.settings.xpBars = nil end
			end
		end
		ns.db.xpBarsOffV1 = true
	end
	-- Quest item button off to start with now (2026-11-09). Off in every
	-- profile. Once: tick it again and it stays.
	if not ns.db.questItemButtonOffV1 then
		ns.db.questItemButton = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.questItemButton = nil
				if type(saved.settings) == "table" then saved.settings.questItemButton = nil end
			end
		end
		ns.db.questItemButtonOffV1 = true
	end
	-- (campfireStandUpOffV1, 2026-11-09, turned the campfire stand-up off
	-- once for everyone after it stood a player up as they sat to eat. It's
	-- on to start with again since 2026-11-12, with eating, casting and
	-- crafting left alone; the old turn-off no longer runs, so new players
	-- keep it on.)
	-- (campfireStandUpOnV2, 2026-11-12, turned it back on once for everyone.
	-- Gone since 2026-11-17: the stand-up is Emote Vision's Camp Benefits
	-- card now, campfireStandUp cleared in step 29.)
	-- Boss defeated's card waits till after the fight now (it showed in the
	-- middle of it, with adds still up). Once: pick Show again and it stays.
	if not ns.db.bossDownWaitV1 then
		if ns.db.cardFight_bossDown == "show" then ns.db.cardFight_bossDown = "wait" end
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.cardFight_bossDown = nil
				if type(saved.settings) == "table" then saved.settings.cardFight_bossDown = nil end
			end
		end
		ns.db.bossDownWaitV1 = true
	end
	-- Your target's name (Nameplates page, Target: Names) up always in the
	-- Cinema profile now: it goes as your profile has it, and saved profiles
	-- drop theirs, to follow their base. Once.
	if not ns.db.targetNameCinemaV1 then
		-- (As the defaults were then, off: targetNameDefaultV1, below, turned them on.)
		local base = ns.RawProfileBase and ns.RawProfileBase(ns.ActiveProfile(), { nameAlwaysYourTarget = false }) or DEFAULTS
		ns.db.nameAlwaysYourTarget = base.nameAlwaysYourTarget and true or false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.nameAlwaysYourTarget = nil end
		end
		ns.db.targetNameCinemaV1 = true
	end
	-- The copy chat button off to start with now: other chat addons have
	-- their own. Off in every profile. Once: tick it again and it stays.
	if not ns.db.chatCopyOffV1 then
		ns.db.chatCopyButton = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.chatCopyButton = nil
				if type(saved.settings) == "table" then saved.settings.chatCopyButton = nil end
			end
		end
		ns.db.chatCopyOffV1 = true
	end
	-- Keep open while tracking herbs, minerals or treasure on to start with
	-- now: WoW Forever's November update stopped Reveal finding ore and herbs
	-- (NodeSweep.lua). On in every profile. Once: untick it and it stays.
	if not ns.db.keepGatheringOnV1 then
		ns.db.minimapKeepGathering = true
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.minimapKeepGathering = nil
				if type(saved.settings) == "table" then saved.settings.minimapKeepGathering = nil end
			end
		end
		ns.db.keepGatheringOnV1 = true
	end
	-- Keep open's two tracking boxes became one Tracking dropdown, a tick per
	-- kind: gathering's tick goes to ore, herbs and treasure, creatures or
	-- fish's to each creature kind and fish, here and in saved profiles. Once.
	if not ns.db.trackingKindsV1 then
		local GATHERING = { "Ore", "Herbs", "Treasure" }
		local CREATURES = { "Humanoids", "Fish", "Beasts", "Demons", "Undead", "Dragonkin", "Elementals",
			"Giants", "Hidden" }
		local function Split(t)
			if type(t) ~= "table" then return end
			for old, kinds in pairs({ minimapKeepGathering = GATHERING, minimapKeepCreatures = CREATURES }) do
				if t[old] ~= nil then
					for _, kind in ipairs(kinds) do t["minimapKeep" .. kind] = t[old] and true or false end
					t[old] = nil
				end
			end
		end
		Split(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Split(saved)
				Split(saved.settings)
			end
		end
		ns.db.trackingKindsV1 = true
	end
	-- The Tooltips page's Level row split in two, for friends and enemies:
	-- the enemies' row starts as the Level row was set, here and in saved
	-- profiles. Once.
	if not ns.db.tooltipLevelEnemyV1 then
		local function Copy(t)
			for _, column in ipairs({ "First", "Later" }) do
				if t["tooltipShowLevel" .. column] ~= nil then
					t["tooltipShowLevelEnemy" .. column] = t["tooltipShowLevel" .. column]
				end
			end
		end
		Copy(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Copy(saved)
				if type(saved.settings) == "table" then Copy(saved.settings) end
			end
		end
		ns.db.tooltipLevelEnemyV1 = true
	end
	-- The friends' Level row split in two, players and NPCs: the players' row
	-- starts as the Level row was set, here and in saved profiles. Once.
	if not ns.db.tooltipLevelPlayerV1 then
		local function Copy(t)
			for _, column in ipairs({ "First", "Later" }) do
				if t["tooltipShowLevel" .. column] ~= nil then
					t["tooltipShowLevelPlayer" .. column] = t["tooltipShowLevel" .. column]
				end
			end
		end
		Copy(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Copy(saved)
				if type(saved.settings) == "table" then Copy(saved.settings) end
			end
		end
		ns.db.tooltipLevelPlayerV1 = true
	end
	-- The dev copy starts with it on, now its tick shows there too. Once: untick
	-- it and it stays.
	if ns.isDev and not ns.db.chatCopyDevOnV1 then
		ns.db.chatCopyButton = true
		ns.db.chatCopyDevOnV1 = true
	end
	-- Open windows in the middle of the screen off to start with now: players
	-- want the game's own window spots, and couldn't find what moved them.
	-- Off in every profile. Once: tick it again and it stays.
	if not ns.db.centerPanelsOffV1 then
		ns.db.centerPanels = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.centerPanels = nil
				if type(saved.settings) == "table" then saved.settings.centerPanels = nil end
			end
		end
		ns.db.centerPanelsOffV1 = true
	end
	-- Bubble position's Opposite clicked was the default until v2.0.27, and
	-- it stayed saved: the game's quest window jumped across the screen, over
	-- the quest tracker, and players couldn't find what did it. Back to
	-- Default in every profile (Over the head is left alone). Once: pick it
	-- again and it stays.
	if not ns.db.questTalkPlaceFixedV1 then
		if ns.db.questTalkPlace == "opposite" then ns.db.questTalkPlace = "fixed" end
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				if saved.questTalkPlace == "opposite" then saved.questTalkPlace = nil end
				if type(saved.settings) == "table" and saved.settings.questTalkPlace == "opposite" then
					saved.settings.questTalkPlace = nil
				end
			end
		end
		ns.db.questTalkPlaceFixedV1 = true
	end
end

-- (Step 8.)
STEPS[#STEPS + 1] = function()
	-- Health & Resources' grid (2026-11-13): Not full by frame, health and
	-- power apart (nfHealth... and nfPower...), from the player frame's one
	-- tick (portraitWhenNotFull) and the personal resource display's
	-- (prdWhenNotFull; for a day, one per bar: prd...NotFull). ElvUI's power
	-- bar went by the player frame's; our mana bar's Wait at pull by the
	-- power bar's. Not full now counts any time: players from before keep
	-- "only after a fight". Every profile. Once.
	if not ns.db.notFullGridV2 then
		local existing = ns.db.notFullGridV1 or ns.db.petWhenNotFullOffV1 ~= nil or ns.db.profileChosen == true
		local CARRY = {
			{ "prdHealthNotFull", { "nfHealthPrd" } },
			{ "prdPowerNotFull", { "nfPowerPrdPower" } },
			{ "prdManaNotFull", { "nfPowerPrdMana" } },
			{ "powerNotFullElvUI", { "nfPowerElvUI" } },
			{ "prdWhenNotFull", { "nfHealthPrd", "nfPowerPrdPower", "nfPowerPrdMana" } },
			{ "portraitWhenNotFull", { "nfHealthPlayer", "nfPowerPlayer", "nfPowerElvUI" } },
		}
		local function Carry(t)
			if type(t) ~= "table" then return end
			for _, carry in ipairs(CARRY) do
				local value = t[carry[1]]
				if value ~= nil then
					for _, key in ipairs(carry[2]) do
						if t[key] == nil then t[key] = value end
					end
					t[carry[1]] = nil
				end
			end
			if t.fightWaitPower ~= nil and t.fightWaitMana == nil then t.fightWaitMana = t.fightWaitPower end
			if existing and t.notFullAfterFight == nil then t.notFullAfterFight = true end
		end
		Carry(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Carry(type(saved.settings) == "table" and saved.settings or saved)
			end
		end
		ns.db.notFullGridV2 = true
	end
	-- The pet frame kept up until its health is full (Personal Resources)
	-- off to start with now: off in every profile. Once.
	if not ns.db.petWhenNotFullOffV1 then
		ns.db.petWhenNotFull = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.petWhenNotFull = nil end
		end
		ns.db.petWhenNotFullOffV1 = true
	end
	-- Health & Resources as shares (2026-11-13): each row's Show below
	-- (pr...) from its Not full tick (on: the default, 95%) or, off, its Low mana tick
	-- (the Low mana share, 25% to start with; off: 0%). The pet frame's
	-- Not full: 99% or 0%. Every profile. Once.
	if not ns.db.prThresholdsV1 then
		local CARRY = {
			{ "prHealthPlayer", "nfHealthPlayer" },
			{ "prPowerPlayer", "nfPowerPlayer", "lowManaPortrait" },
			{ "prHealthPrd", "nfHealthPrd" },
			{ "prPowerPrd", "nfPowerPrdPower", "lowManaPower" },
			{ "prPowerMana", "nfPowerPrdMana", "lowManaMana" },
			{ "prPowerElvUI", "nfPowerElvUI", "lowManaElvUI" },
		}
		local function Carry(t)
			if type(t) ~= "table" then return end
			local share = t.lowManaShare
			if share == nil then share = 0.25 end
			for _, carry in ipairs(CARRY) do
				local notFull, low = t[carry[2]], carry[3] and t[carry[3]]
				-- (Only where something was changed: else the new default.)
				if t[carry[1]] == nil and (notFull ~= nil or low ~= nil or carry[3] and t.lowManaShare ~= nil) then
					if notFull ~= false then
						t[carry[1]] = DEFAULTS[carry[1]] or 0.95 -- (on, as most were: the start)
					else
						t[carry[1]] = carry[3] and low ~= false and share > 0 and share or 0
					end
				end
				t[carry[2]] = nil
				if carry[3] then t[carry[3]] = nil end
			end
			if t.petWhenNotFull ~= nil then
				if t.prPetHealth == nil then t.prPetHealth = t.petWhenNotFull and 0.99 or 0 end
				t.petWhenNotFull = nil
			end
			t.lowManaShare = nil
		end
		Carry(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Carry(type(saved.settings) == "table" and saved.settings or saved)
			end
		end
		ns.db.prThresholdsV1 = true
	end
	-- Show below's 95% (saved by the carry above in v2.0.97, the default
	-- then) to Not full (99%), the default since: every share of exactly
	-- 95% in every profile. Once.
	if not ns.db.prNotFullV1 then
		local function Lift(t)
			if type(t) ~= "table" then return end
			for key, value in pairs(t) do
				if type(key) == "string" and (key:find("^prHealth") or key:find("^prPower"))
					and type(value) == "number" and math.abs(value - 0.95) < 1e-6 then
					t[key] = 0.99
				end
			end
		end
		Lift(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Lift(type(saved.settings) == "table" and saved.settings or saved)
			end
		end
		ns.db.prNotFullV1 = true
	end
	-- Health & Resources' Keep up grid (2026-11-15): Not full: only during
	-- Calm Timer per row (Show below < 100% Calm, saved 0.995) instead of
	-- one tick for the page: ticked, every row at < 100% (99%, or the
	-- default) becomes < 100% Calm. Wait at pull one tick for every row
	-- (fightWaitPull): on if any row's was (a row left alone: its default,
	-- on for the power and mana bars). Mana text one tick for both bars
	-- (manaAfterCast): on if either was. Every profile. Once.
	-- (A Keep up row's own share, its In combat column's key: not one of its
	-- columns' or links' named after it, prHealthPlayerCalm... The two
	-- updates below would take those for rows of their own.)
	function ns.IsPrRowKey(key)
		return type(key) == "string" and (key:find("^prHealth") or key:find("^prPower") or key:find("^prPet"))
			and not (key:find("Calm$") or key:find("Always$") or key:find("Link")) and true or false
	end
	if not ns.db.prCalmRowsV1 then
		local WAITS = { fightWaitPower = true, fightWaitMana = true, fightWaitHealth = false, fightWaitPortrait = false }
		local function Shares(t, Each)
			local seen = {}
			for key, value in pairs(t) do
				if ns.IsPrRowKey(key) then
					seen[key] = true
					Each(key, value)
				end
			end
			for key in pairs(DEFAULTS) do
				if not seen[key] and ns.IsPrRowKey(key) then
					Each(key, nil)
				end
			end
		end
		local function Carry(t)
			if type(t) ~= "table" then return end
			if t.notFullAfterFight == true then
				Shares(t, function(key, value)
					local share = value
					if share == nil then share = DEFAULTS[key] end
					if type(share) == "number" and math.abs(share - 0.99) < 1e-6 then t[key] = 0.995 end
				end)
			end
			t.notFullAfterFight = nil
			local saved, on = false, false
			for key, default in pairs(WAITS) do
				if t[key] ~= nil then saved = true end
				local value = t[key]
				if value == nil then value = default end
				if value then on = true end
			end
			if saved then
				if t.fightWaitPull == nil then t.fightWaitPull = on end
				for key in pairs(WAITS) do t[key] = nil end
			end
			if t.manaAfterDisplay ~= nil or t.manaAfterPortrait ~= nil then
				if t.manaAfterCast == nil then t.manaAfterCast = t.manaAfterDisplay == true or t.manaAfterPortrait == true end
				t.manaAfterDisplay, t.manaAfterPortrait = nil, nil
			end
		end
		Carry(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Carry(type(saved.settings) == "table" and saved.settings or saved)
			end
		end
		ns.db.prCalmRowsV1 = true
	end
	-- Health & Resources' Keep up columns (2026-11-15): In combat, After
	-- combat and Always in place of one Show below. A saved share fills
	-- all three, linked (as it worked: any time); < 100% Calm (0.995)
	-- becomes After combat < 100%, the others Off, unlinked. Opacity while
	-- hidden (prAlpha...) and Fade range gone. Every profile. Once.
	if not ns.db.prColumnsV1 then
		local function Carry(t)
			if type(t) ~= "table" then return end
			local shares, gone = {}, {}
			for key, value in pairs(t) do
				if type(key) == "string" then
					if ns.IsPrRowKey(key) and type(value) == "number" and t[key .. "Calm"] == nil then
						shares[key] = value
					elseif key:find("^prAlpha") or key == "prFadeRange" then
						gone[#gone + 1] = key
					end
				end
			end
			for key, value in pairs(shares) do
				if math.abs(value - 0.995) < 1e-6 then
					t[key], t[key .. "Calm"], t[key .. "Always"] = 0, 0.99, 0
					t[key .. "LinkCalm"], t[key .. "LinkAlways"] = false, false
				else
					t[key .. "Calm"], t[key .. "Always"] = value, value
					t[key .. "LinkCalm"], t[key .. "LinkAlways"] = true, true
				end
			end
			for _, key in ipairs(gone) do t[key] = nil end
		end
		Carry(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Carry(type(saved.settings) == "table" and saved.settings or saved)
			end
		end
		ns.db.prColumnsV1 = true
	end
	-- Treat Player Frame and PRD the same gone (2026-11-15): each frame
	-- its own Keep up rows, profiles pick which is kept up. Where it was
	-- on (or never set: on), the PRD's rows take the player frame's, so
	-- nothing changes. Every profile. Once.
	if not ns.db.prUnlinkedV1 then
		local PAIRS = { { "prHealthPrd", "prHealthPlayer" }, { "prPowerPrd", "prPowerPlayer" } }
		local SUFFIXES = { "", "Calm", "Always", "LinkCalm", "LinkAlways" }
		local function Carry(t)
			if type(t) ~= "table" then return end
			if t.prLinked ~= false then
				for _, pair in ipairs(PAIRS) do
					for _, suffix in ipairs(SUFFIXES) do
						t[pair[1] .. suffix] = t[pair[2] .. suffix]
					end
				end
			end
			t.prLinked = nil
		end
		Carry(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Carry(type(saved.settings) == "table" and saved.settings or saved)
			end
		end
		ns.db.prUnlinkedV1 = true
	end
	-- Heal Vision's Show below health at 99% ("any damage") to 99.9%: its
	-- box shows that step as < 100% now, so 99.5% health counts too. Every
	-- role's and every profile's. Once.
	if not ns.db.healVisionNotFullV1 then
		local function Lift(t)
			if type(t) ~= "table" then return end
			for key, value in pairs(t) do
				if type(key) == "string" and key:find("^healVision%a*Below") and type(value) == "number"
					and math.abs(value - 0.99) < 1e-6 then
					t[key] = 0.999
				end
			end
		end
		Lift(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Lift(type(saved.settings) == "table" and saved.settings or saved)
			end
		end
		ns.db.healVisionNotFullV1 = true
	end
end

-- (Step 9.)
STEPS[#STEPS + 1] = function()
	-- Off-screen plates in CineMode off to start with now (the game's head
	-- names flashed at the screen's edge): off in every profile. Once.
	if not ns.db.plateOffscreenOffV1 then
		ns.db.plateShowOffscreen = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.plateShowOffscreen = nil
				if type(saved.settings) == "table" then saved.settings.plateShowOffscreen = nil end
			end
		end
		ns.db.plateOffscreenOffV1 = true
	end
	-- The letterbox's height and opacity moved to the Style hub's Letterbox
	-- page: a height or opacity of your own turns it on, to keep them. Once.
	if not ns.db.letterboxStyleV1 then
		if (ns.db.letterboxSize or DEFAULTS.letterboxSize) ~= DEFAULTS.letterboxSize
			or (ns.db.letterboxAlpha or 1) ~= DEFAULTS.letterboxAlpha then
			ns.db.letterboxStyle = true
		end
		ns.db.letterboxStyleV1 = true
	end
	-- The chat bubbles' look moved to the Style hub's Chat bubbles page:
	-- Text only or a text size of your own (with the UI Manager's page on,
	-- as they needed) carry over. Once.
	if not ns.db.bubblesStyleV1 then
		local db = ns.db
		if db.handleBubbles and (db.bubblesTextOnly or (db.bubblesTextScale or 1) ~= 1) then
			db.bubblesStyle = true
			if db.bubblesTextOnly then
				db.bubblesBack = "none"
				if db.bubblesTextOutline ~= false then db.bubblesOutline = db.bubblesTextOutlineSize or 2 end
			end
		end
		db.bubblesStyleV1 = true
	end
	-- Quest talk (Quest Vision's Custom dialogue frames) is off to start with
	-- now, on in the Cinema profile: it goes as your profile has it, and
	-- saved profiles drop theirs, to follow their base. Once.
	if not ns.db.questTalkProfileV1 then
		local base = ns.ProfileBase and ns.ProfileBase() or DEFAULTS
		ns.db.questTalk = base.questTalk and true or false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.questTalk = nil end
		end
		ns.db.questTalkProfileV1 = true
	end
	-- Quest talk is off in every profile for now (being fixed): turn it
	-- off once, saved profiles too.
	if not ns.db.questTalkOffV1 then
		ns.db.questTalk = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.questTalk = nil end
		end
		ns.db.questTalkOffV1 = true
	end
	-- Custom dialogue frames off in every profile, Cinema too (it no longer
	-- turns them on): off once, saved profiles too. Tick it again and it stays.
	if not ns.db.questTalkOffV2 then
		ns.db.questTalk = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.questTalk = false
				if type(saved.settings) == "table" then saved.settings.questTalk = false end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then point.questTalk = false end
		end
		ns.db.questTalkOffV2 = true
	end
	-- Combat Vision is off to start with, on in the Cinema profile: it goes
	-- as your profile has it, and saved profiles drop theirs. Once.
	if not ns.db.combatVisionProfileV1 then
		local base = ns.ProfileBase and ns.ProfileBase() or DEFAULTS
		ns.db.combatVision = base.combatVision and true or false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.combatVision = nil end
		end
		ns.db.combatVisionProfileV1 = true
	end
	-- Story Vision gathers the time of day, attack and death banner text. Its
	-- switch goes as your profile has it (off in Subtle), saved profiles drop
	-- theirs; the time of day's changes, ticked with its login title until
	-- now, get a tick of their own as that one is. Once.
	if not ns.db.storyVisionV1 then
		local base = ns.ProfileBase and ns.ProfileBase() or DEFAULTS
		ns.db.storyVision = base.storyVision ~= false
		ns.db.timeOfDayChange = ns.db.timeOfDayMessage ~= false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.storyVision = nil
				if saved.timeOfDayMessage ~= nil then saved.timeOfDayChange = saved.timeOfDayMessage end
			end
		end
		ns.db.storyVisionV1 = true
	end
	-- Story Vision's rows are all on in Balanced and Cinema now (Cinema's look
	-- no longer turns the time of day off), the death banner only in Cinema
	-- (YOU DIED): each row goes as your profile has it. Once.
	if not ns.db.storyVisionRowsV1 then
		local base = ns.ProfileBase and ns.ProfileBase() or DEFAULTS
		for _, key in ipairs({ "storyRecap", "timeOfDayMessage", "timeOfDayChange", "chatAttackAlert",
				"deathBannerStyle" }) do
			if base[key] ~= nil then ns.db[key] = base[key] end
		end
		ns.db.storyVisionRowsV1 = true
	end
	-- The Zone name card is a chapter line now (the zone under its line):
	-- the Title it started on goes over, saved profiles too. Once.
	if not ns.db.storyZoneStyleV1 then
		if ns.db.storyZoneStyle == "title" then ns.db.storyZoneStyle = "chapter" end
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" and saved.storyZoneStyle == "title" then saved.storyZoneStyle = "chapter" end
		end
		ns.db.storyZoneStyleV1 = true
	end
	-- The Style pages' shared settings (bar texture, font, outline) follow
	-- the Style hub's General page now: everyone's start on General, saved
	-- profiles dropping theirs. Once.
	if not ns.db.styleGeneralV1 then
		for key in pairs(ns.SHARED_STYLE or {}) do
			ns.db[key] = DEFAULTS[key]
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" then saved[key] = nil end
			end
		end
		ns.db.styleGeneralV1 = true
	end
	-- The Style hub's pages are on to start with now (their defaults look
	-- as the page off did: the switch is there to compare). Once.
	-- (Chat Bubbles' left out since its look went, 2026-12-27: unread, it stays as saved.)
	if not ns.db.stylePagesOnV1 then
		for _, key in ipairs({ "letterboxStyle", "questItemStyle", "rollStyle", "plateCastStyle" }) do
			ns.db[key] = true
		end
		ns.db.stylePagesOnV1 = true
	end
	-- Subtle's bars come with CineMode now: ns.SubtleCineBars. Once, live and saved.
	if not ns.db.subtleCineBarsV1 then
		if (ns.db.liveProfile or ns.db.profile) == "Subtle" then ns.SubtleCineBars(ns.db) end
		ns.SubtleCineBars(ns.db.profiles and ns.db.profiles.Subtle)
		ns.db.subtleCineBarsV1 = true
	end
	-- Subtle's tint comes with CineMode too, and the tint's strength is full. Once.
	if not ns.db.fullTintV1 then
		if (ns.db.liveProfile or ns.db.profile) == "Subtle" then ns.SubtleCineEffect(ns.db, "tint") end
		ns.SubtleCineEffect(ns.db.profiles and ns.db.profiles.Subtle, "tint")
		ns.FullTint(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do ns.FullTint(saved) end
		ns.db.fullTintV1 = true
	end
	-- And its vignette and weather. Once.
	if not ns.db.subtleCineEffectsV1 then
		for _, effect in ipairs({ "vignette", "weather" }) do
			if (ns.db.liveProfile or ns.db.profile) == "Subtle" then ns.SubtleCineEffect(ns.db, effect) end
			ns.SubtleCineEffect(ns.db.profiles and ns.db.profiles.Subtle, effect)
		end
		ns.db.subtleCineEffectsV1 = true
	end
	-- Subtle's flights, teleports and AFK come with CineMode: ns.SubtleCineTravel. Once.
	if not ns.db.subtleCineTravelV1 then
		if (ns.db.liveProfile or ns.db.profile) == "Subtle" then ns.SubtleCineTravel(ns.db) end
		ns.SubtleCineTravel(ns.db.profiles and ns.db.profiles.Subtle)
		ns.db.subtleCineTravelV1 = true
	end
	-- Scenes a profile had off keep their cameras, ticked off: ns.ScenesOffKeepCameras. Once.
	if not ns.db.scenesOffKeepCamerasV1 and ns.ModuleLoaded("cameras") then -- (waits for Cameras, Modules.lua)
		if not ns.newInstall then
			ns.ScenesOffKeepCameras(ns.db)
			for _, saved in pairs(ns.db.profiles or {}) do ns.ScenesOffKeepCameras(saved) end
			for _, saved in pairs(ns.db.profileResetPoints or {}) do ns.ScenesOffKeepCameras(saved) end
		end
		ns.db.scenesOffKeepCamerasV1 = true
	end
	-- Balanced's resting, logout and death cameras: ns.BalancedMoreScenes. Once.
	if not ns.db.balancedMoreScenesV1 then
		if (ns.db.liveProfile or ns.db.profile) == "Balanced" then ns.BalancedMoreScenes(ns.db) end
		ns.BalancedMoreScenes(ns.db.profiles and ns.db.profiles.Balanced)
		ns.db.balancedMoreScenesV1 = true
	end
	-- Always show tanks (healVisionTanks) is now the tank slider at 100%:
	-- unticked, tanks went by the members' health, so they still do. Once,
	-- in every profile.
	if not ns.db.healVisionTankBelowV1 then
		local function TanksSlider(t)
			if type(t) ~= "table" then return end
			if t.healVisionTanks == false then
				t.healVisionTankBelow = t.healVisionShowBelow or DEFAULTS.healVisionShowBelow
			end
			t.healVisionTanks = nil
		end
		TanksSlider(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do TanksSlider(saved) end
		ns.db.healVisionTankBelowV1 = true
	end
	-- Always show your target (healVisionTarget) is now the target opacity
	-- slider: unticked, your target faded as their kind does, which 0% does.
	-- Once, in every profile.
	if not ns.db.healVisionTargetAlphaV1 then
		local function TargetSlider(t)
			if type(t) ~= "table" then return end
			if t.healVisionTarget == false then t.healVisionTargetAlpha = 0 end
			t.healVisionTarget = nil
			t.healVisionTargetBelow = nil -- (an earlier try, never released)
		end
		TargetSlider(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do TargetSlider(saved) end
		ns.db.healVisionTargetBelowV1 = nil
		ns.db.healVisionTargetAlphaV1 = true
	end
	-- No CineMode column on the grids that only act in CineMode: its ticks
	-- go onto Always (ns.CineTicksToAlways). Once, in every profile.
	if not ns.db.cineTicksToAlwaysV1 then
		ns.CineTicksToAlways(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do ns.CineTicksToAlways(saved) end
		for _, saved in pairs(ns.db.profileResetPoints or {}) do ns.CineTicksToAlways(saved) end
		ns.db.cineTicksToAlwaysV1 = true
	end
	-- The effects' rows too (ns.EffectCineTicksToAlways). Once, in every profile.
	if not ns.db.effectCineTicksToAlwaysV1 then
		ns.EffectCineTicksToAlways(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do ns.EffectCineTicksToAlways(saved) end
		for _, saved in pairs(ns.db.profileResetPoints or {}) do ns.EffectCineTicksToAlways(saved) end
		ns.db.effectCineTicksToAlwaysV1 = true
	end
	-- Tanks and pets have an opacity of their own now: each starts as the
	-- one opacity was. Once, in every profile.
	if not ns.db.healVisionKindAlphaV1 then
		local function KindAlpha(t)
			if type(t) ~= "table" or t.healVisionMinAlpha == nil then return end
			t.healVisionTankAlpha = t.healVisionTankAlpha or t.healVisionMinAlpha
			t.healVisionPetAlpha = t.healVisionPetAlpha or t.healVisionMinAlpha
		end
		KindAlpha(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do KindAlpha(saved) end
		ns.db.healVisionKindAlphaV1 = true
	end
	-- Healers have settings of their own now, apart from damage: they
	-- start as those were. Once, in every profile.
	if not ns.db.healVisionHealersV1 then
		local function Healers(t)
			if type(t) ~= "table" then return end
			t.healVisionHealerBelow = t.healVisionHealerBelow or t.healVisionShowBelow
			t.healVisionHealerAlpha = t.healVisionHealerAlpha or t.healVisionMinAlpha
		end
		Healers(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do Healers(saved) end
		ns.db.healVisionHealersV1 = true
	end
	-- The Plate parts' Buffs/debuffs row (Part Auras) was split into Buffs
	-- and Debuffs rows: each takes its boxes, in every profile.
	local function SplitAuras(t)
		local keys = {}
		for key in pairs(t) do
			if type(key) == "string" and key:match("^plate.+PartAuras$") then
				keys[#keys + 1] = key
			end
		end
		for _, key in ipairs(keys) do
			local base = key:sub(1, -6)
			for _, part in ipairs({ "Buffs", "Debuffs" }) do
				if t[base .. part] == nil then
					t[base .. part] = t[key]
				end
			end
			t[key] = nil
		end
	end
	SplitAuras(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then SplitAuras(saved) end
	end
end

-- (Step 10.)
STEPS[#STEPS + 1] = function()
	-- "Always show your target's nameplate" (plateTarget) was split into a
	-- switch each for enemy and friendly targets, then into Enemy Target and
	-- Friendly Target rows in the Nameplates grid: one switch again, on if
	-- any of those was.
	local targetSeen, targetOn = false, false
	local oldTargetKeys = { "plateAlwaysTarget", "plateAlwaysTargetEnemy", "plateAlwaysTargetFriendly" }
	for _, row in ipairs({ "EnemyTarget", "FriendlyTarget" }) do
		for _, prefix in ipairs({ "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup", "plateAlways",
			"plateInCities", "plateInDungeons", "plateInRaids", "plateInPvP", "plateInBGs", "plateInInstances" }) do
			oldTargetKeys[#oldTargetKeys + 1] = prefix .. row
		end
	end
	for _, key in ipairs(oldTargetKeys) do
		if ns.db[key] ~= nil then
			targetSeen = true
			targetOn = targetOn or ns.db[key] and true
			ns.db[key] = nil
		end
	end
	if targetSeen and ns.db.plateTarget == nil then
		ns.db.plateTarget = targetOn
	end
	-- ...and that switch, "Always show group members' nameplates" (with
	-- "Their minions") and "Always show your pet's nameplate" became rows of
	-- the grid again: their Always boxes, as the switches were. In every
	-- profile too.
	local function UnitRowsFromSwitches(t)
		if t.plateTarget ~= nil then t.plateAlwaysMyTarget = t.plateTarget end
		if t.plateOwnPet ~= nil then t.plateAlwaysMyPet = t.plateOwnPet end
		if t.plateGroupMembers ~= nil then t.plateAlwaysGroupMembers = t.plateGroupMembers end
		if t.plateGroupMembers == false then
			t.plateAlwaysGroupMinions = false
		elseif t.plateGroupMemberMinions ~= nil then
			t.plateAlwaysGroupMinions = t.plateGroupMemberMinions
		end
		t.plateTarget, t.plateOwnPet, t.plateGroupMembers, t.plateGroupMemberMinions = nil, nil, nil, nil
	end
	UnitRowsFromSwitches(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then UnitRowsFromSwitches(saved) end
	end
	-- The Nameplates page's Cities column joined Open world (ticked there
	-- wherever either was), and Dungeons and Raids became one column
	-- (ticked wherever either was). Its BGs column came back from PvP:
	-- ticked where PvP is, to start with. (Its Always column, gone for a
	-- while, is back as its own setting.)
	local plateRows = {}
	for _, kind in ipairs(ns.PLATE_KINDS) do
		plateRows[#plateRows + 1] = { "plate", "plateCinematic", kind }
	end
	for _, group in ipairs(ns.NAME_GROUPS) do
		plateRows[#plateRows + 1] = { "name", "nameKeep", group.key }
	end
	for _, row in ipairs(plateRows) do
		local prefix, open, key = row[1], row[2], row[3]
		local head = prefix .. "In"
		-- (Only till Cities came back as its own column, below: after that
		-- it's a setting again, and this took it at every login, 2026-11-18.)
		if not ns.db.citiesApartPlatesV1 then
			if ns.db[head .. "Cities" .. key] then ns.db[open .. key] = true end
			ns.db[head .. "Cities" .. key] = nil
		end
		if ns.db[head .. "BGs" .. key] == nil and ns.db[head .. "PvP" .. key] ~= nil then
			ns.db[head .. "BGs" .. key] = ns.db[head .. "PvP" .. key]
		end
		local dungeons, raids = ns.db[head .. "Dungeons" .. key], ns.db[head .. "Raids" .. key]
		if dungeons ~= nil or raids ~= nil then
			ns.db[head .. "Instances" .. key] = (dungeons or raids) and true or false
		end
		ns.db[head .. "Dungeons" .. key], ns.db[head .. "Raids" .. key] = nil, nil
	end
	-- Enemy NPCs (with Minor) split into Hostile NPCs (still "EnemyNPCs"
	-- and "EnemyMinor") and Neutral NPCs (with a Minor of their own): the
	-- new rows start out ticked wherever the old ones were. In every
	-- profile too.
	local function NeutralFromHostile(t)
		t.plateNeutralNPCsV1 = nil
		if t.plateNeutralRowsV1 then
			return
		end
		for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup",
			"plateInPvP", "plateInBGs", "plateInInstances" }) do
			for old, new in pairs({ EnemyNPCs = "NeutralNPCs", EnemyMinor = "NeutralMinor" }) do
				if t[prefix .. old] ~= nil and t[prefix .. new] == nil then
					t[prefix .. new] = t[prefix .. old]
				end
			end
		end
		t.plateNeutralRowsV1 = true
	end
	-- ...and Your Target into the Target Nameplate grid's rows (enemy,
	-- neutral and friendly, players and NPCs apart): each starts out ticked
	-- wherever it was, and with Always ticked whatever it was.
	local OLD_TARGET_ROWS = {
		MyTarget = ns.PLATE_TARGET_ROWS,
		MyEnemyTarget = { "MyEnemyPlayerTarget", "MyEnemyNPCTarget" },
		MyNeutralTarget = { "MyNeutralPlayerTarget", "MyNeutralNPCTarget" },
		MyFriendlyTarget = { "MyFriendlyPlayerTarget", "MyFriendlyNPCTarget" },
	}
	local function TargetRowsFromMyTarget(t)
		for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup",
			"plateInPvP", "plateInBGs", "plateInInstances" }) do
			for old, rows in pairs(OLD_TARGET_ROWS) do
				if t[prefix .. old] ~= nil then
					for _, row in ipairs(rows) do
						if t[prefix .. row] == nil then t[prefix .. row] = t[prefix .. old] end
					end
					t[prefix .. old] = nil
				end
			end
		end
		if not t.plateTargetRowsV1 then
			for _, row in ipairs(ns.PLATE_TARGET_ROWS) do
				t["plateAlways" .. row] = true
			end
			t.plateTargetRowsV1 = true
		end
	end
	-- The Names grid's NPC Names row split into Hostile NPCs and Friendly
	-- NPCs, then Neutral NPCs apart from hostile ones: each starts out ticked
	-- wherever the row it came from was. In every profile too.
	local NAME_ROW_PREFIXES = { "nameAlways", "nameGroup", "nameCombat", "nameCombatPvP", "nameKeep",
		"nameInInstances", "nameInPvP", "nameInBGs" }
	local function NPCNamesSplit(t)
		if not t.nameNPCsSplitV1 then
			for _, prefix in ipairs(NAME_ROW_PREFIXES) do
				if t[prefix .. "NPCs"] ~= nil then
					for _, row in ipairs({ "HostileNPCs", "NeutralNPCs", "FriendlyNPCs" }) do
						if t[prefix .. row] == nil then t[prefix .. row] = t[prefix .. "NPCs"] end
					end
					t[prefix .. "NPCs"] = nil
				end
			end
			t.nameNPCsSplitV1, t.nameNeutralNPCsV1 = true, true
		end
		if not t.nameNeutralNPCsV1 then
			for _, prefix in ipairs(NAME_ROW_PREFIXES) do
				if t[prefix .. "HostileNPCs"] ~= nil and t[prefix .. "NeutralNPCs"] == nil then
					t[prefix .. "NeutralNPCs"] = t[prefix .. "HostileNPCs"]
				end
			end
			t.nameNeutralNPCsV1 = true
		end
		-- Its Target row became the Target Names grid (the Target Nameplate
		-- grid's kinds): each row starts out ticked wherever it was.
		for _, prefix in ipairs(NAME_ROW_PREFIXES) do
			if t[prefix .. "Target"] ~= nil then
				for _, row in ipairs(ns.NAME_TARGET_ROWS) do
					if t[prefix .. row] == nil then t[prefix .. row] = t[prefix .. "Target"] end
				end
				t[prefix .. "Target"] = nil
			end
		end
	end
	-- ...then those rows became one again, Your Target (YourTarget), for
	-- plates and names alike (the Target section's two rows now), whose rule can
	-- name the kinds (the rules' words for your target). Rows all alike:
	-- its ticks, rule and roles are theirs. Otherwise a rule saying what
	-- each kind's row did, its ticks as rule words. Once each.
	local TARGET_KIND_WORDS = { "enemyplayer", "hostilenpc", "neutralplayer", "neutralnpc", "friendlyplayer",
		"friendlynpc" }
	local TARGET_MERGES = {
		{ flag = "plateTargetMergedV1", prefix = "plate", world = "Cinematic", rows = ns.PLATE_TARGET_ROWS,
			always = true }, -- (the plate rows started with Always ticked)
		{ flag = "nameTargetMergedV1", prefix = "name", world = "Keep", rows = { "TargetEnemyPlayer", "TargetEnemyNPC",
			"TargetNeutralPlayer", "TargetNeutralNPC", "TargetFriendlyPlayer", "TargetFriendlyNPC" } },
	}
	local TARGET_ROLES = { { "tankHide", "tank" }, { "healerHide", "healer" }, { "damageHide", "damage" } }
	local function MergeTargetRows(t, merge)
		if t[merge.flag] then
			return
		end
		local prefix = merge.prefix
		local ticks = {
			{ prefix .. "Combat", "(combat or calm)" }, { prefix .. "CombatPvP", "((combat or calm) and flagged)" },
			{ prefix .. "Group", "group" }, { prefix .. merge.world, "(not combat and world)" },
			{ prefix .. "InCities", "(not combat and city)" }, { prefix .. "InPvP", "(not combat and flagged and not bg)" },
			{ prefix .. "InBGs", "(not combat and bg)" }, { prefix .. "InInstances", "(not combat and instance)" },
			{ prefix .. "TargetEnemy", "(not combat and enemy)" }, { prefix .. "TargetFriendly", "(not combat and friendly)" },
		}
		local always = prefix .. "Always"
		local rules = type(t.frameRules) == "table" and t.frameRules or nil
		local function Value(key, row)
			local value = t[key .. row]
			if value == nil then
				return key == always and merge.always or false -- (as the rows started)
			end
			return value and true or false
		end
		local function RoleHidden(list, row)
			return type(t[list]) == "table" and t[list][prefix .. ":" .. row] and true or false
		end
		-- (Nothing of the rows saved: the new row's defaults, or what an
		-- older upgrade gave it, stand.)
		local any = false
		for _, row in ipairs(merge.rows) do
			any = any or t[always .. row] ~= nil or (rules and rules[prefix .. ":" .. row]) ~= nil
			for _, tick in ipairs(ticks) do any = any or t[tick[1] .. row] ~= nil end
			for _, role in ipairs(TARGET_ROLES) do any = any or RoleHidden(role[1], row) end
		end
		if any then
			-- Each row as a rule (its own, or its ticks'), with its roles: what it shows.
			local texts, alike = {}, true
			for i, row in ipairs(merge.rows) do
				local rule = rules and rules[prefix .. ":" .. row]
				local text
				if type(rule) == "string" and rule:find("%S") then
					text = "(" .. rule .. ")"
				elseif Value(always, row) then
					text = "always"
				else
					local words = {}
					for _, tick in ipairs(ticks) do
						if Value(tick[1], row) then words[#words + 1] = tick[2] end
					end
					text = #words > 0 and "(" .. table.concat(words, " or ") .. ")" or "never"
				end
				if text ~= "never" then
					for _, role in ipairs(TARGET_ROLES) do
						if RoleHidden(role[1], row) then text = text .. " and not " .. role[2] end
					end
				end
				texts[i] = text
				alike = alike and text == texts[1]
			end
			local first = merge.rows[1]
			local ruleKey = prefix .. ":YourTarget"
			if alike then
				t[always .. "YourTarget"] = Value(always, first)
				for _, tick in ipairs(ticks) do
					t[tick[1] .. "YourTarget"] = Value(tick[1], first)
				end
				if rules and rules[prefix .. ":" .. first] then rules[ruleKey] = rules[prefix .. ":" .. first] end
				for _, role in ipairs(TARGET_ROLES) do
					if RoleHidden(role[1], first) then t[role[1]][ruleKey] = true end
				end
			else
				-- (Kinds whose rows said the same share a piece.)
				local pieces, kindsOf = {}, {}
				for i, text in ipairs(texts) do
					if text ~= "never" then
						if not kindsOf[text] then
							kindsOf[text] = {}
							pieces[#pieces + 1] = text
						end
						table.insert(kindsOf[text], TARGET_KIND_WORDS[i])
					end
				end
				for i, text in ipairs(pieces) do
					local kinds = kindsOf[text]
					local who = #kinds > 1 and "(" .. table.concat(kinds, " or ") .. ")" or kinds[1]
					pieces[i] = text:find("^always") and who .. text:sub(7) or who .. " and " .. text -- utf8: ascii (after the ASCII word always)
				end
				t[always .. "YourTarget"] = false
				for _, tick in ipairs(ticks) do
					t[tick[1] .. "YourTarget"] = false
				end
				if #pieces > 0 then
					t.frameRules = rules or {}
					t.frameRules[ruleKey] = table.concat(pieces, " or ")
				end
			end
			for _, row in ipairs(merge.rows) do
				t[always .. row] = nil
				for _, tick in ipairs(ticks) do
					t[tick[1] .. row] = nil
				end
				if type(t.frameRules) == "table" then t.frameRules[prefix .. ":" .. row] = nil end
				for _, role in ipairs(TARGET_ROLES) do
					if type(t[role[1]]) == "table" then t[role[1]][prefix .. ":" .. row] = nil end
				end
			end
		end
		t[merge.flag] = true
	end
	-- (Each grid's after the upgrades that made its rows: the old names
	-- Target row comes straight to the new one.)
	local function TargetUpgrades(t)
		NeutralFromHostile(t)
		TargetRowsFromMyTarget(t)
		MergeTargetRows(t, TARGET_MERGES[1])
		NPCNamesSplit(t)
		MergeTargetRows(t, TARGET_MERGES[2])
	end
	TargetUpgrades(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then TargetUpgrades(saved) end
	end
end

-- (Step 11.)
STEPS[#STEPS + 1] = function()
	-- LocalDefense attacks now show as a title on the screen (Show attacks
	-- on the screen), so the channel no longer brings up chat. Once, in
	-- every profile. (A profile without its own channel list uses the
	-- defaults, which have it off now.)
	if not ns.db.chatAttackAlertV1 then
		local function LocalDefenseOff(t)
			if type(t.chatPeekChannelList) == "table" then
				t.chatPeekChannelList.LocalDefense = false
			end
		end
		ns.db.chatAttackAlert = true
		LocalDefenseOff(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.chatAttackAlert = nil -- (on by default)
				LocalDefenseOff(saved)
			end
		end
		ns.db.chatAttackAlertV1 = true
	end
	-- Say no longer brings up chat (it's off by default now). Once, in
	-- every profile.
	if not ns.db.chatSayOffV1 then
		local function SayOff(t)
			if type(t.chatPeekTypes) == "table" then
				t.chatPeekTypes.say = nil -- (off by default)
			end
		end
		SayOff(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then SayOff(saved) end
		end
		ns.db.chatSayOffV1 = true
	end
	-- ...and back on, now that says you can see as a bubble on screen don't
	-- bring up chat (Hide speech you can see as a bubble, on too). Once, in
	-- every profile.
	if not ns.db.chatSayOnV1 then
		local function SayOn(t)
			if type(t.chatPeekTypes) == "table" then
				t.chatPeekTypes.say = nil -- (on by default)
			end
			t.chatHideBubbled = nil -- (on by default)
		end
		SayOn(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then SayOn(saved) end
		end
		ns.db.chatSayOnV1 = true
	end
	-- Loot rolls no longer bring up chat (off by default now). Once, in every
	-- profile.
	if not ns.db.chatRollsOffV1 then
		local function RollsOff(t)
			if type(t.chatPeekTypes) == "table" then
				t.chatPeekTypes.rolls = nil -- (off by default)
			end
		end
		RollsOff(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then RollsOff(saved) end
		end
		ns.db.chatRollsOffV1 = true
	end
	-- Skill ups no longer bring up chat (off by default now). Once, in every
	-- profile.
	if not ns.db.chatSkillOffV1 then
		local function SkillOff(t)
			if type(t.chatPeekTypes) == "table" then
				t.chatPeekTypes.skill = nil -- (off by default)
			end
		end
		SkillOff(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then SkillOff(saved) end
		end
		ns.db.chatSkillOffV1 = true
	end
	-- NPC speech brings up chat again: Balanced and Cinema had it off, so
	-- speech from behind you never showed NPCs (says and yells you can see
	-- as a bubble still don't bring up chat). Once, in every profile.
	if not ns.db.chatNpcOnV1 then
		local function NpcOn(t)
			if type(t.chatPeekTypes) == "table" then
				t.chatPeekTypes.npc = nil -- (on by default)
			end
		end
		NpcOn(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then NpcOn(saved) end
		end
		ns.db.chatNpcOnV1 = true
	end
	-- The grids' Open world no longer covers capital cities (they're Cities,
	-- their own list): every row ticked Open world gets Cities ticked, and
	-- rules' world (the same, now) is world or city. Once, in every profile.
	-- Nameplates page rows' Also color went with the mark's color; now the
	-- plate has its own (PlateColor). A row with any part ticked keeps its
	-- look on its mark's ("same"). Once, in every profile.
	if not ns.db.plateColorV1 then
		local function PlateColor(t)
			local ids = {}
			for kind in pairs(ns.MARK_ROW_KINDS) do ids[#ids + 1] = kind end
			for id in tostring(t.markOrder or ""):gmatch("[^,]+") do ids[#ids + 1] = id end
			for _, id in ipairs(ids) do
				local key = id == "target" and "targetArrowPlateColor" or id .. "MarkPlateColor"
				if t[key] == nil and (t[id .. "ColorName"] or t[id .. "ColorBar"] or t[id .. "ColorBorder"]) then
					t[key] = "same"
				end
			end
		end
		PlateColor(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then PlateColor(saved) end
		end
		ns.db.plateColorV1 = true
	end
	if not ns.db.citiesApartV1 then
		local function CitiesApart(t)
			if type(t.worldShow) == "table" then
				t.cityShow = type(t.cityShow) == "table" and t.cityShow or {}
				for key, value in pairs(t.worldShow) do
					if t.cityShow[key] == nil then t.cityShow[key] = value end
				end
			end
			if type(t.frameRules) == "table" then
				for key, text in pairs(t.frameRules) do
					if type(text) == "string" then
						t.frameRules[key] = (text:gsub("%f[%w_][Ww][Oo][Rr][Ll][Dd]%f[^%w_]", "(world or city)"))
					end
				end
			end
		end
		CitiesApart(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CitiesApart(saved) end
		end
		ns.db.citiesApartV1 = true
	end
	-- And the Nameplates page's and Heal Vision's: their own Cities as their
	-- open world was (set: copied; not: the default, the open world's too).
	-- Once, in every profile.
	if not ns.db.citiesApartPlatesV1 then
		local function CitiesApart(t)
			local copies = {}
			for key, value in pairs(t) do
				local plate, name = key:match("^plateCinematic(.+)"), key:match("^nameKeep(.+)")
				if plate then copies["plateInCities" .. plate] = value end
				if name then copies["nameInCities" .. name] = value end
			end
			if t.healVisionInWorld ~= nil then copies.healVisionInCities = t.healVisionInWorld end
			for key, value in pairs(copies) do
				if t[key] == nil then t[key] = value end
			end
		end
		CitiesApart(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CitiesApart(saved) end
		end
		ns.db.citiesApartPlatesV1 = true
	end
	-- The grids that turned things off are Show in rows now (see
	-- ns.ConvertOffGrids): the live settings' old ones go over whenever
	-- they're there; and once, every saved profile's, from its built-in's,
	-- each list it keeps whole given the new rows as its built-in has them.
	-- (Converted before the Calm Timer was a time of its own, when Out of
	-- combat waited for it with it ticked: the effects' and music's had both,
	-- now just Out of combat; the tooltips' just Out of combat, now with the
	-- Calm Timer, back as a fight ends as they were. Once, every profile.)
	if ns.db.offGridsV1 and not ns.db.offGridsCalmV2 then
		local function CalmApart(t)
			if type(t.quietShow) ~= "table" then return end
			t.calmShow = type(t.calmShow) == "table" and t.calmShow or {}
			for key, quiet in pairs(t.quietShow) do
				if quiet and (key:find("^effect:") or key == "music") then
					t.calmShow[key] = false
				elseif quiet and key:find("^tooltip:") then
					t.calmShow[key] = true
				end
			end
		end
		CalmApart(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CalmApart(saved) end
		end
	end
	ns.db.offGridsCalmV2 = true
	ns.ConvertOffGrids(ns.db, ns.OldGridDefault)
	if not ns.db.offGridsV1 then
		for name, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				local raw = ns.RawProfileBase(name)
				local base = ns.ProfileBase(name)
				ns.ConvertOffGrids(saved, function(key)
					if raw[key] ~= nil then return raw[key] end
					return ns.OldGridDefault(key)
				end, { listBase = base, compare = base, switches = true })
				for _, list in ipairs({ "worldShow", "cityShow", "instanceShow", "bgShow", "quietShow", "camShow",
					"calmShow" }) do
					if type(saved[list]) == "table" and type(base[list]) == "table" then
						for _, row in ipairs(ns.OFF_GRID_ROWS) do
							if saved[list][row.key] == nil then saved[list][row.key] = base[list][row.key] end
						end
					end
				end
			end
		end
		ns.db.offGridsV1 = true
	end
	-- The Tooltips page's five rows (tooltip:<kind>) became one, tooltip:All,
	-- whose rule can name the kinds (tipenemy and the rest). Rows all alike:
	-- its ticks, rule and roles are theirs. Otherwise a rule saying what each
	-- kind's row did, its ticks Everything else's. Once, in every profile.
	if not ns.db.tooltipOneRowV1 then
		local KINDS = { { "Enemy", "tipenemy" }, { "Friendly", "tipfriendly" }, { "Gather", "tipgather" },
			{ "Quest", "tipquest" }, { "Else", "tipother" } }
		local LISTS = { { "combatShow", "combat" }, { "calmShow", "calm" }, { "quietShow", "nocombat" },
			{ "camShow", "camera" }, { "worldShow", "world" }, { "cityShow", "city" }, { "bgShow", "bg" },
			{ "instanceShow", "instance" }, { "groupShow", "group" }, { "enemyShow", "enemy" },
			{ "friendlyShow", "friendly" } }
		local ROLES = { { "tankHide", "tank" }, { "healerHide", "healer" }, { "damageHide", "damage" } }
		-- (What the rows started as: Enemies always, Friendlies never, the rest out of combat.)
		local function Started(kind, list)
			if kind == "Enemy" or kind == "Friendly" then return false end
			return list == "quietShow" or list == "calmShow"
		end
		local function MergeTooltipRows(t)
			local rules = type(t.frameRules) == "table" and t.frameRules or nil
			local function Listed(list, kind)
				local value = type(t[list]) == "table" and t[list]["tooltip:" .. kind]
				if value == nil then return Started(kind, list) end
				return value and true or false
			end
			local any = false
			for _, kind in ipairs(KINDS) do
				local key = "tooltip:" .. kind[1]
				any = any or t["tooltipAlways" .. kind[1]] ~= nil or (rules and rules[key]) ~= nil
				for _, list in ipairs(LISTS) do any = any or (type(t[list[1]]) == "table" and t[list[1]][key]) ~= nil end
				for _, role in ipairs(ROLES) do any = any or (type(t[role[1]]) == "table" and t[role[1]][key]) ~= nil end
			end
			if any then
				-- Each row as a rule (its own, or its ticks'), with its roles.
				local texts, alike = {}, true
				for i, kind in ipairs(KINDS) do
					local key = "tooltip:" .. kind[1]
					local rule = rules and rules[key]
					local always = t["tooltipAlways" .. kind[1]]
					if always == nil then always = kind[1] == "Enemy" end
					local text
					if type(rule) == "string" and rule:find("%S") then
						text = "(" .. rule .. ")"
					elseif always then
						text = "always"
					else
						local words = {}
						for _, list in ipairs(LISTS) do
							if Listed(list[1], kind[1]) then words[#words + 1] = list[2] end
						end
						text = #words > 0 and "(" .. table.concat(words, " or ") .. ")" or "never"
					end
					if text ~= "never" then
						for _, role in ipairs(ROLES) do
							if type(t[role[1]]) == "table" and t[role[1]][key] then text = text .. " and not " .. role[2] end
						end
					end
					texts[i] = text
					alike = alike and text == texts[1]
				end
				-- (The ticks: the first row's when alike, else Everything else's, for Reset to grid.)
				local from = alike and KINDS[1][1] or "Else"
				local fromAlways = t["tooltipAlways" .. from]
				if fromAlways == nil then fromAlways = from == "Enemy" end
				t.tooltipAlways = alike and fromAlways or false
				-- (A list a profile hasn't of its own stays its built-in's.)
				for _, list in ipairs(LISTS) do
					if type(t[list[1]]) == "table" then t[list[1]]["tooltip:All"] = Listed(list[1], from) end
				end
				if alike then
					local rule = rules and rules["tooltip:" .. from]
					if rule then rules["tooltip:All"] = rule end
					for _, role in ipairs(ROLES) do
						if type(t[role[1]]) == "table" and t[role[1]]["tooltip:" .. from] then
							t[role[1]]["tooltip:All"] = true
						end
					end
				else
					-- (Kinds whose rows said the same share a piece.)
					local pieces, kindsOf = {}, {}
					for i, text in ipairs(texts) do
						if text ~= "never" then
							if not kindsOf[text] then
								kindsOf[text] = {}
								pieces[#pieces + 1] = text
							end
							table.insert(kindsOf[text], KINDS[i][2])
						end
					end
					for i, text in ipairs(pieces) do
						local kinds = kindsOf[text]
						local which = #kinds > 1 and "(" .. table.concat(kinds, " or ") .. ")" or kinds[1]
						pieces[i] = text:find("^always") and which .. text:sub(7) or which .. " and " .. text -- utf8: ascii (after the ASCII word always)
					end
					t.frameRules = rules or {}
					t.frameRules["tooltip:All"] = #pieces > 0 and table.concat(pieces, " or ") or "never"
				end
			end
			-- (The old rows' settings out, and the old kinds' hide settings.)
			for _, kind in ipairs(KINDS) do
				local key = "tooltip:" .. kind[1]
				t["tooltipAlways" .. kind[1]] = nil
				if type(t.frameRules) == "table" then t.frameRules[key] = nil end
				for _, list in ipairs(LISTS) do
					if type(t[list[1]]) == "table" then t[list[1]][key] = nil end
				end
				for _, role in ipairs(ROLES) do
					if type(t[role[1]]) == "table" then t[role[1]][key] = nil end
				end
				if kind[1] ~= "Else" then
					t["tooltipHide" .. kind[1]], t["tooltipHideCombat" .. kind[1]] = nil, nil
				end
			end
			-- (Hide in camera modes went too: the row's In a camera mode, or its rule's camera, says.)
			for _, mode in ipairs({ "Flight", "Idle", "Cozy", "Vista", "Fish", "Walk", "Run", "Tele", "Death", "Quest" }) do
				t["tooltipHideIn" .. mode] = nil
			end
		end
		MergeTooltipRows(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then MergeTooltipRows(saved) end
		end
		ns.db.tooltipOneRowV1 = true
	end
end

-- (Step 12.)
STEPS[#STEPS + 1] = function()
	-- The Chat bubbles page's Say & yell row became three, Say, Yell and NPCs:
	-- the new rows start as the Say row was (its Always, ticks, rule and
	-- roles). Once, in every profile.
	if not ns.db.bubbleRowsSplitV1 then
		local function Split(t)
			for _, kind in ipairs({ "Yell", "NPC" }) do
				local always = "bubbles" .. kind .. "Always"
				if t.bubblesSayAlways ~= nil and t[always] == nil then
					t[always] = t.bubblesSayAlways
				end
				for _, value in pairs(t) do
					if type(value) == "table" and value["bubble:Say"] ~= nil and value["bubble:" .. kind] == nil then
						value["bubble:" .. kind] = value["bubble:Say"]
					end
				end
			end
		end
		Split(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Split(saved) end
		end
		ns.db.bubbleRowsSplitV1 = true
	end
	-- Rules' "arena" is arenas only now (bg: battlegrounds and arenas both;
	-- battleground: battlegrounds only), so a rule written before says bg,
	-- meaning both as it did. Once, in every profile.
	if not ns.db.ruleArenaV1 then
		local function ArenaToBG(t)
			if type(t.frameRules) ~= "table" then return end
			for key, text in pairs(t.frameRules) do
				if type(text) == "string" then
					t.frameRules[key] = (text:gsub("%f[%w_][Aa][Rr][Ee][Nn][Aa]%f[^%w_]", "bg"))
				end
			end
		end
		ArenaToBG(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then ArenaToBG(saved) end
		end
		ns.db.ruleArenaV1 = true
	end
	-- The quest timer box shows while one is running in every profile (Pure
	-- Cinema had it off). Once, in every profile.
	if not ns.db.questTimerOnV1 then
		ns.db.questTimerShow = nil -- (on by default)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.questTimerShow = nil end
		end
		ns.db.questTimerOnV1 = true
	end
	-- Tooltips fade in and out over 0.2 seconds by default, not 0. Once, in
	-- every profile still at the old default.
	if not ns.db.tooltipFadeV1 then
		local function FadeOn(t)
			if t.tooltipFadeTime == 0 then t.tooltipFadeTime = nil end -- (0.2 by default)
		end
		FadeOn(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then FadeOn(saved) end
		end
		ns.db.tooltipFadeV1 = true
	end
	-- The time-of-day tint now shows at full strength by default, not half.
	-- Once, in every profile still at the old default.
	if not ns.db.timeTintFullV1 then
		local function TimeTintFull(t)
			if t.timeTintStrength == 0.5 then t.timeTintStrength = nil end -- (1 by default)
		end
		TimeTintFull(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then TimeTintFull(saved) end
		end
		ns.db.timeTintFullV1 = true
	end
	-- The quest cam now leaves you be while you're mounted by default. Once,
	-- in every profile.
	if not ns.db.questCamNotMountedV1 then
		ns.db.questCamNotMounted = nil -- (on by default)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then saved.questCamNotMounted = nil end
		end
		ns.db.questCamNotMountedV1 = true
	end
	-- The cozy camera by a tent: 8 yards, not 7. Once, in every profile still
	-- at the old default (there's no slider for it).
	if not ns.db.cozyTentCloseV1 then
		local function TentEight(t)
			if t.cozyTentClose == 7 then t.cozyTentClose = nil end -- (8 by default)
		end
		TentEight(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then TentEight(saved) end
		end
		ns.db.cozyTentCloseV1 = true
	end
	-- Enemy class icons and tank and healer role icons on nameplates are now
	-- on (Always) by default: into every profile too. Once.
	if not ns.db.plateIconsAlwaysV1 then
		for _, part in ipairs(ns.PLATE_ICONS_ALWAYS) do
			ns.db["plateAlwaysPart" .. part] = true
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" then saved["plateAlwaysPart" .. part] = true end
			end
		end
		ns.db.plateIconsAlwaysV1 = true
	end
	-- The class and role icons and the target marks left the Nameplates
	-- page's grid for a When of their own (PlateIcons.lua). Once, after
	-- the updates above that set their old ticks.
	if ns.MigratePlateIconWhen then ns.MigratePlateIconWhen(ns.db) end
	-- Immersive (CDM) now shows the Cooldown Manager in place of action
	-- bars 1 to 3 with an enemy targeted too. Once, in that profile (and the
	-- live settings when they're its), where its Tar enemy column is still as it was.
	if not ns.db.cdmEnemyV1 then
		local function CooldownsOn(t)
			local list = type(t) == "table" and t.enemyShow
			if type(list) == "table" and list.cooldowns == false and list.mainbar == false then
				list.cooldowns = true
			end
		end
		CooldownsOn((ns.db.profiles or {})["Immersive (CDM)"])
		if (ns.db.liveProfile or ns.db.profile) == "Immersive (CDM)" then CooldownsOn(ns.db) end
		ns.db.cdmEnemyV1 = true
	end
	-- ...and keeps the micro menu and bags and the XP bar hidden then. Once,
	-- in each of those columns still as it was.
	if not ns.db.cdmBarsV1 then
		local function BarsOff(t)
			for _, key in ipairs({ "combatShow", "enemyShow" }) do
				local list = type(t) == "table" and t[key]
				if type(list) == "table" and list.mainbar == false and list.micro == true and list.xp == true then
					list.micro, list.xp = false, false
				end
			end
		end
		BarsOff((ns.db.profiles or {})["Immersive (CDM)"])
		if (ns.db.liveProfile or ns.db.profile) == "Immersive (CDM)" then BarsOff(ns.db) end
		ns.db.cdmBarsV1 = true
	end
	-- Stay up while recharging is each bar's now: the Utility bar's starts
	-- as the one setting was (live and in every profile). Once.
	if not ns.db.cooldownUtilityRechargeV1 then
		local function Copy(t)
			if type(t) ~= "table" then return end
			if t.cooldownWhileRecharging ~= nil then t.cooldownUtilityWhileRecharging = t.cooldownWhileRecharging end
			if t.cooldownAfterCombat ~= nil then t.cooldownUtilityAfterCombat = t.cooldownAfterCombat end
		end
		Copy(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do Copy(saved) end
		ns.db.cooldownUtilityRechargeV1 = true
	end
	-- The Raid Frame Manager's default Mouseover group held the raid and
	-- party frames too, so hovering them brought it up: just the manager now. Once.
	if not ns.db.raidManagerAloneV1 then
		local OUT = { raidplayers = true, raidpets = true, party = true, rspartyplayers = true, rspartypets = true }
		local function ManagerAlone(groups)
			for _, group in ipairs(groups or {}) do
				local preset = ns.HoverGroupPreset(group)
				if preset and preset.preset == "raidmanager" and group.members then
					for i = #group.members, 1, -1 do
						if OUT[group.members[i]] then table.remove(group.members, i) end
					end
				end
			end
		end
		ManagerAlone(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then ManagerAlone(saved.hoverGroups) end
		end
		ns.db.raidManagerAloneV1 = true
	end
	-- The extra action and zone ability buttons were in the default Action
	-- bars Mouseover group, so hovering them brought the bars up: alone now. Once.
	if not ns.db.extraAloneV1 then
		local function ExtraAlone(groups)
			for _, group in ipairs(groups or {}) do
				local preset = ns.HoverGroupPreset(group)
				if preset and preset.preset == "bars" and group.members then
					for i = #group.members, 1, -1 do
						if group.members[i] == "extra" then table.remove(group.members, i) end
					end
				end
			end
		end
		ExtraAlone(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then ExtraAlone(saved.hoverGroups) end
		end
		ns.db.extraAloneV1 = true
	end
	-- Retail's collapse buffs button has a row now, hidden but for hovering
	-- the buffs: put it in the saved Buffs Mouseover groups. Once.
	if not ns.db.buffCollapseV1 then
		local function CollapseToo(groups)
			for _, group in ipairs(groups or {}) do
				local preset = ns.HoverGroupPreset(group)
				if preset and preset.preset == "buffs" and group.members then
					local has = false
					for _, member in ipairs(group.members) do
						if member == "buffcollapse" then has = true end
					end
					if not has then group.members[#group.members + 1] = "buffcollapse" end
				end
			end
		end
		CollapseToo(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then CollapseToo(saved.hoverGroups) end
		end
		ns.db.buffCollapseV1 = true
	end
	-- The Cooldown Manager's row is now its Essential bar's, with a row of its
	-- own for the Utility bar: put that in every saved group the old row was in. Once.
	if not ns.db.cooldownsUtilityV1 then
		local function UtilityToo(groups)
			for _, group in ipairs(groups or {}) do
				for i, member in ipairs(group.members or {}) do
					if member == "cooldowns" then
						table.insert(group.members, i + 1, "cooldownsutility")
						break
					end
				end
			end
		end
		UtilityToo(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then UtilityToo(saved.hoverGroups) end
		end
		ns.db.cooldownsUtilityV1 = true
	end
	-- The tracked buffs and bars are rows of their own now (they went with
	-- the Essential row), and Enhanced Cooldown Manager's buff bars too:
	-- put them in every saved group their old row was in. Once.
	if not ns.db.cooldownsBuffsV1 then
		local AFTER = { cooldowns = { "cooldownsbuffs", "cooldownsbars" }, ["addon:fecm"] = { "addon:fecmAuras" } }
		local function BuffsToo(groups)
			for _, group in ipairs(groups or {}) do
				local has = {}
				for _, member in ipairs(group.members or {}) do has[member] = true end
				for old, new in pairs(AFTER) do
					for i, member in ipairs(group.members or {}) do
						if member == old then
							for _, row in ipairs(new) do
								if not has[row] then
									i = i + 1
									table.insert(group.members, i, row)
								end
							end
							break
						end
					end
				end
			end
		end
		BuffsToo(ns.db.hoverGroups)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then BuffsToo(saved.hoverGroups) end
		end
		ns.db.cooldownsBuffsV1 = true
	end
end

-- (Step 13.)
STEPS[#STEPS + 1] = function()
	-- "Hide the circle under your target out of combat" (hideTargetCircle)
	-- is now the Standard Frames page's Target circle row: ticked, it
	-- was up in fights and for the Calm Timer after them.
	local function CircleRow(t)
		if type(t) ~= "table" then
			return
		end
		if t.hideTargetCircle then
			for _, list in ipairs({ "cineShow", "combatShow", "calmShow" }) do
				if type(t[list]) ~= "table" then t[list] = {} end
				t[list].targetcircle = list ~= "cineShow"
			end
		end
		t.hideTargetCircle = nil
	end
	CircleRow(ns.db)
	for _, profile in pairs(ns.db.profiles or {}) do
		CircleRow(profile)
	end
	-- "Keep raid markers up as nameplates fade" (keepRaidMarkers) is now the
	-- Raid Markers grid: unticked, neither side's markers are kept.
	local function MarkersOff(t)
		if type(t) == "table" and t.keepRaidMarkers == false then
			for _, part in ipairs(ns.PLATE_MARKER_PARTS) do
				t["plateAlwaysPart" .. part] = false
			end
		end
	end
	MarkersOff(ns.db)
	for _, profile in pairs(ns.db.profiles or {}) do
		MarkersOff(profile)
		if type(profile) == "table" then
			profile.keepRaidMarkers = nil
		end
	end
	-- The Raid Markers grid's Friendly and Enemy rows are now the Names
	-- grid's one Raid marker row: ticked in each column where either was.
	local function MarkersJoined(t)
		if type(t) ~= "table" then
			return
		end
		local prefixes = { "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup" }
		for _, suffix in ipairs(ns.PLATE_PLACES) do
			prefixes[#prefixes + 1] = "plateIn" .. suffix
		end
		for _, prefix in ipairs(prefixes) do
			local friendly, enemy = t[prefix .. "PartMarkerFriendly"], t[prefix .. "PartMarkerEnemy"]
			if friendly ~= nil or enemy ~= nil then
				local default = prefix == "plateAlways"
				local value = (friendly == nil and default or friendly) or (enemy == nil and default or enemy)
				t[prefix .. "PartMarker"] = value
			end
			t[prefix .. "PartMarkerFriendly"], t[prefix .. "PartMarkerEnemy"] = nil, nil
		end
	end
	MarkersJoined(ns.db)
	for _, profile in pairs(ns.db.profiles or {}) do
		MarkersJoined(profile)
	end
	-- Quest Vision's "Always show their nameplates" tick became a choice of
	-- Nameplate, Name, Quest mark or No action (questMobsShow), now ticks of
	-- their own (questMobsPlate, Name, Mark): unticked or No action is none.
	local function QuestMobsChoice(settings)
		local show = settings.questMobsShow
		if settings.plateQuestMobs == false and show == nil then
			show = "none"
		end
		if type(show) == "string" then
			settings.questMobsPlate = show == "plate"
			settings.questMobsName = show == "name"
			settings.questMobsMark = show == "mark"
		end
		settings.plateQuestMobs, settings.questMobsShow = nil, nil
	end
	QuestMobsChoice(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then QuestMobsChoice(saved) end
	end
	-- A row's plate Size (Scale, the whole plate) is now its health bar's
	-- Width and Height, both from it.
	local function PlateSizeSplit(saved)
		local sizes = {}
		for key, value in pairs(saved) do
			local prefix = type(key) == "string" and (key:match("^(.-Mark)Scale$") or key:match("^(targetArrow)Scale$"))
			if prefix then sizes[prefix] = value end
		end
		for prefix, value in pairs(sizes) do
			if type(value) == "number" then
				saved[prefix .. "PlateWidth"], saved[prefix .. "PlateHeight"] = value, value
			end
			saved[prefix .. "Scale"] = nil
		end
	end
	PlateSizeSplit(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then PlateSizeSplit(saved) end
	end
	-- Combat Vision's pulse (a tick and a strength) is a strength going in
	-- and one coming out, 0 for none; its icon's tick a tick for each.
	local function PulseSplit(saved)
		if saved.combatPulseIn == nil then
			local strength = saved.combatPulse == false and 0 or tonumber(saved.combatPulseStrength)
			if strength then saved.combatPulseIn, saved.combatPulseOut = strength, strength end
		end
		if saved.combatIconShowIn == nil and saved.combatIcon ~= nil then
			saved.combatIconShowIn, saved.combatIconShowOut = saved.combatIcon, saved.combatIcon
		end
		-- How long it stays: one for each (the old 0.5 default: the new).
		if saved.combatHoldIn == nil and tonumber(saved.combatHold) and saved.combatHold ~= 0.5 then
			saved.combatHoldIn, saved.combatHoldOut = saved.combatHold, saved.combatHold
		end
	end
	PulseSplit(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then PulseSplit(saved) end
	end
	-- Its words' "" (Combat and Respite) are those words now, "" none.
	-- Once. (Saved profiles drop theirs, to follow their base.)
	if not ns.db.combatWordsV1 then
		for _, key in ipairs({ "combatTextIn", "combatTextOut" }) do
			if (ns.db[key] or "") == "" then ns.db[key] = DEFAULTS[key] end
			for _, saved in pairs(ns.db.profiles or {}) do
				if type(saved) == "table" and saved[key] == "" then saved[key] = nil end
			end
		end
		ns.db.combatWordsV1 = true
	end
	-- Its pulse has colors of its own now, as the text's to start with.
	-- Once.
	if not ns.db.combatPulseColorV1 then
		local function PulseColor(saved)
			for _, side in ipairs({ "In", "Out" }) do
				for _, c in ipairs({ "R", "G", "B" }) do
					local key = "combatPulse" .. side .. c
					if saved[key] == nil then saved[key] = saved["combat" .. side .. c] end
				end
			end
		end
		PulseColor(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then PulseColor(saved) end
		end
		ns.db.combatPulseColorV1 = true
	end
	-- Its No text style is gone: no words going in or out in its place.
	local function NoText(saved)
		if saved.combatStyle ~= "none" then return end
		saved.combatStyle, saved.combatTextIn, saved.combatTextOut = DEFAULTS.combatStyle, "", ""
	end
	NoText(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then NoText(saved) end
	end
	-- Cinematic's Edit Mode layouts got new names (Layouts.lua): the
	-- profiles on one under its old name, on the new.
	local function LayoutRenamed(saved)
		saved.editModeLayout = ns.LAYOUT_RENAMED[saved.editModeLayout or ""] or saved.editModeLayout
	end
	LayoutRenamed(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then LayoutRenamed(saved) end
	end
	-- Last time's Page-turn sound tick is its sound rules now (the Cards
	-- page's Sounds tab): unticked, a rule with no sounds.
	local function PageTurnOff(saved)
		if rawget(saved, "storyRecapSound") == false and rawget(saved, "cardSounds_login") == nil then
			saved.cardSounds_login = "show##"
		end
	end
	PageTurnOff(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then PageTurnOff(saved) end
	end
	-- The Fade if another addon competes tick is the Questie's icons
	-- dropdown now: unticked (both showed) stays both; ticked takes the
	-- new default, Cinematic's mark winning.
	local function QuestieIconsFrom(saved)
		if rawget(saved, "questMarkFade") == false and rawget(saved, "questieIcons") == nil then
			saved.questieIcons = "both"
		end
	end
	QuestieIconsFrom(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then QuestieIconsFrom(saved) end
	end
	-- The Unit Frame Parts page's switch is gone (2026-11-11: the parts
	-- follow the HUD page's). Switched off, every part showed as
	-- the game has it: the parts' Always ticked, so they still do.
	local function PartsSwitchOff(saved)
		if rawget(saved, "handleUnitFrames") ~= false then return end
		local hidden = {}
		for key, value in pairs(saved) do
			if value == false and type(key) == "string" and key:find("^unitPart") and not key:find("Same$") then
				hidden[#hidden + 1] = key
			end
		end
		for _, key in ipairs(hidden) do saved[key] = true end
	end
	PartsSwitchOff(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then PartsSwitchOff(saved) end
	end
	-- The Shoulder Cam's "Not during Cinematic's cameras" unticked: every
	-- camera's tick on its Cameras tab instead (2026-11-13).
	local function MigrateShoulderPause(saved)
		if saved.shoulderCamPause ~= false then return end
		for _, cam in ipairs({ "Vista", "Fish", "Cozy", "AFK", "Tele", "Flight", "Death", "Yours", "Walk", "Run",
			"Quest", "Chat" }) do
			saved["shoulderCamAllow" .. cam] = true
		end
	end
	-- Turn to enemy's Always: on to start with till 2026-11-15, off since
	-- (its rule "not combat" instead). Left on, it kept turning in fights:
	-- off once for those who had the old default.
	local function MigrateTurnAlways(saved)
		if rawget(saved, "shoulderTurnAlwaysMoved") then return end
		saved.shoulderTurnAlwaysMoved = true
		if rawget(saved, "shoulderCamTargetTurnAlways") == true then saved.shoulderCamTargetTurnAlways = false end
	end
	-- Both turns' rules (Turn to enemy, Turn to NPCs): "not indoors and not
	-- combat" since 2026-11-16. Turn to enemy's was "not combat" to start with,
	-- Turn to NPCs' "not indoors" for a dev build that day: moved once for
	-- those who still had an old default (one of their own stays). (Its flag
	-- was shoulderTurnRuleMoved, the enemy's row alone, for that build.)
	local OLD_TURN_RULES = { ["shoulder:targetturn"] = "not combat", ["shoulder:talkturn"] = "not indoors" }
	local function MigrateTurnRule(saved)
		saved.shoulderTurnRuleMoved = nil
		if rawget(saved, "shoulderTurnRulesMoved") then return end
		saved.shoulderTurnRulesMoved = true
		local rules = rawget(saved, "frameRules")
		if type(rules) ~= "table" then return end
		for key, old in pairs(OLD_TURN_RULES) do
			if rules[key] == old then rules[key] = "not indoors and not combat" end
		end
	end
	MigrateShoulderPause(ns.db)
	MigrateTurnAlways(ns.db)
	MigrateTurnRule(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			MigrateShoulderPause(saved)
			MigrateTurnAlways(saved)
			MigrateTurnRule(saved)
			if type(saved.settings) == "table" then
				MigrateShoulderPause(saved.settings)
				MigrateTurnAlways(saved.settings)
				MigrateTurnRule(saved.settings)
			end
		end
	end
	-- Settings from removed or renamed features, now that the migrations
	-- above have read what they need.
	for _, key in ipairs({
		"keepRaidMarkers", -- (now the Raid Markers grid)
		"shoulderCamPause", -- (now shoulderCamAllow<Cam>)
		"shoulderCamTalkHold", -- (Look at them for, removed 2026-11-16: the turn stays till the window closes)
		"shoulderCamTester", -- (the Shoulder Cam's soft release, /cine testshoulder: everyone's since 2026-11-15)
		"movingKeepVFX", "damageVisionOnlyCine", -- (now Allow outside CineMode's ticks)
		"handleUnitFrames", -- (the parts follow the HUD page's switch)
		"rollMinQuality", "rollUsableOnly", "rollTopPick", -- (now roll<Rule><Group><Q>)
		"rollBeside", "rollSeparate", -- (now rollPlace)
		"rollFooter", -- (now rollFooterParty, rollFooterRaid)
		"rollPartyRows", "rollRaidRows", -- (now rollMax<Group><Q>)
		"rollShowUncommon", "rollShowRare", "rollShowEpic", "rollShowLegendary", "rollUsableUncommon", "rollUsableRare",
		"rollUsableEpic", "rollUsableLegendary", "rollBestUncommon", "rollBestRare", "rollBestEpic", "rollBestLegendary",
		"rollPartyUncommon", "rollPartyRare", "rollPartyEpic", "rollPartyLegendary", "rollRaidUncommon", "rollRaidRare", "rollRaidEpic", "rollRaidLegendary", -- (dev copy's one grid)
		"storyRecapSound", -- (now Last time's sound rules)
		"questMarkFade", -- (now questieIcons)
		"cozyInstant", "cozyBuffsOn", "cozySit", "cozySleep", "cozyDance", "cozyKneel", "cozyChair",
		"cozyWeapon", "vistaInstant", "vistaStare", "eventsV2", "eventDelay",
		"taxiShotHold", "taxiShotBlendTime",
		"taxiShots", "taxiShotInterval", "taxiShotLength", "taxiShotBlend", "taxiShotCuts",
		"questCam", -- (now the quest giver event's camera)
		"thirdsFraming", "thirdsStrength", "thirdsInterval", "thirdsHold",
		"taxiThirdsInterval", "taxiThirdsStrength", "taxiThirds", "walkThirds", "runThirds",
		"idleThirds", "cozyThirds", "vistaThirds", "deathThirds",
		-- (Not timeOfDayChange: the Time of day card's row since, taken at
		-- every login till 2026-11-18.)
		"delay", "startCinematic", "startCinematicOnReload", "startDelay", "timeOfDaySound",
		"revealOnTarget", "ignoreDeadTarget", "unitBarTexture",
		"plateHurtMobs", "plateHurtNPCs", "plateHurtOwn", "plateHurtOther", "plateHurtPets",
		"plateHurtTotems",
		"camOffInCities", "camOffInInns", "camOffInDungeons", "camOffInRaids", "camOffInPvP",
		"rotOffInCities", "rotOffInInns", "rotOffInDungeons", "rotOffInRaids", "rotOffInPvP",
		"zoomOffInCities", "zoomOffInInns", "zoomOffInDungeons", "zoomOffInRaids", "zoomOffInPvP",
		"hideCursor", "hideCursorDelay", "innZoom", "innZoomDistance",
		"viewShift", "viewShiftAmount", "viewShiftRight", "zoneTitle", "zoneTitleSubzones",
		"taxiOrbitPitch", "idleOrbitPitch", "turnLog", "cozyPray", "cozyAngle", "deathInputPause",
		"cozyCrackle", "cursorTuck", "cursorTuckFlight", "cursorTuckIdle", "cursorTuckCozy",
		"cursorTuckVista", "cursorTuckWalk", "cursorTuckRun", "cursorTuckOther", "cursorTuckDelay",
		"flyByDistance", "flyByMinDistance", "flyByMaxDistance", "flyByTrace", "flyByLower",
		"cameraInputPause", "questCamRandomSide", "questCamLeft", "lastMusicStartedAt",
		"musicCamIdle", "musicWhenAFK", "noMusicWhenAFK", -- (now eventAFKMusic)
		"musicPauseOnLanding", "musicPauseFadeTime", -- (leaving the flight camera; the music fade time)
		"musicOffOnFlights", -- (the flight camera's Music switch, Cameras page)
		"trackingHideWhenIdle", -- (Hide in camera modes, Minimap page; removed)
		"tintWhen", -- (now tintMoving, tintStill, tintFlight)
		"combatPulse", "combatPulseStrength", -- (now combatPulseIn, combatPulseOut)
		"combatIcon", -- (now combatIconShowIn, combatIconShowOut)
		"combatHold", -- (now combatHoldIn, combatHoldOut)
		"combatWordsIn", "combatWordsOut", -- (empty words now)
		"combatWiden", -- (now combatBarScale)
		"plateTargetEnemyFadeIn", "plateTargetEnemyFadeOut", "plateTargetFriendlyFadeIn",
		"plateTargetFriendlyFadeOut", -- (the target's plate fades at the UI's fade times now)
		"enemyFadeInTime", "enemyFadeOutTime",
		"friendlyFadeInTime", "friendlyFadeOutTime", -- (combat frames likewise)
		-- (combatFadeInTime was too: it's back, for fights.)
		"combatFadeOutTime", -- (fades after fights: the Calm Timer, then the Fade out time)
		"plateShowMobs", "plateShowNPCs", "plateShowOwn", "plateShowOther", "plateShowPets",
		"plateShowTotems", -- (nameplates outside cinematic mode are the game's own now)
		"nameIconMobs", "nameIconNPCs", "nameIconOwn", "nameIconOther", "nameIconPets", "nameIconTotems",
		"nameIconPvPMobs", "nameIconPvPNPCs", "nameIconPvPOwn", "nameIconPvPOther", "nameIconPvPPets",
		"nameIconPvPTotems", -- (custom icons in place of names, removed)
		"nameShowMobs", "nameShowNPCs", "nameShowOwn", "nameShowOther", "nameShowPets",
		"nameShowMinions", "nameShowTotems", "nameShowSelf", -- (names outside cinematic mode are the game's own)
		"cameraPauseAtNPCs", "cameraPauseCasting", "cameraPauseInMenus", -- (always on now)
		"cozyTentZoom", -- (now cozyTentClose)
	}) do
		ns.db[key] = nil
	end
end

-- (Step 14.)
STEPS[#STEPS + 1] = function()
	-- The Minimap page's Hide in camera modes (<cam>HideMinimap) went: the
	-- minimap's row (In a camera mode, or a rule's camera) says.
	for key in pairs(ns.db) do
		if type(key) == "string" and key:find("HideMinimap$") then ns.db[key] = nil end
	end
	-- Vision > General's switch turned off its page (the Vision Helper, and
	-- Duel Vision before it had a page); it's Enable Visions now, over every
	-- vision. Off, it's on again with those two off, as they were. Once.
	if not ns.db.visionsMasterV1 then
		local function Keep(saved)
			if saved.handleVision == false then
				saved.handleVision, saved.minimapVisions, saved.duelPlates = true, false, false
			end
		end
		Keep(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Keep(saved) end
		end
		ns.db.visionsMasterV1 = true
	end
	-- Enable Visions (Vision > General) went with its page: each vision has
	-- only its own switch. Off, every vision is turned off instead. Once.
	if not ns.db.visionsMasterV2 then
		local function Spread(saved)
			if saved.handleVision == false then
				for _, key in ipairs({ "handleHealVision", "questVision", "rollWindow", "duelPlates",
					"lowHealth", "combatVision", "storyVision" }) do
					saved[key] = false
				end
			end
			saved.handleVision = nil
		end
		Spread(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Spread(saved) end
		end
		ns.db.visionsMasterV2 = true
	end
	-- Battle Vision and Story Vision are one Cards page now: their switches
	-- into its rows' ticks, their Show in rows onto its rows', each look
	-- setting you'd changed onto its event (Cards.lua), saved profiles
	-- too (only what they have). Once.
	if not ns.db.cardsV1 and ns.ModuleLoaded("visions") then -- (waits for Visions, Modules.lua)
		ns.MigrateCards(ns.db, true)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then ns.MigrateCards(saved, false) end
		end
		ns.db.cardsV1 = true
	end
	-- Entering and Leaving combat, one Combat card in 1.9.12 (cardsV2), are
	-- two again (Cards.lua), saved profiles too. Once.
	if ns.db.cardsV2 and not ns.db.cardsV3 and ns.ModuleLoaded("visions") then -- (waits for Visions, Modules.lua)
		ns.SplitCombatCard(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then ns.SplitCombatCard(saved) end
		end
	end
	if ns.ModuleLoaded("visions") then ns.db.cardsV2, ns.db.cardsV3 = nil, true end
	-- The Default style went from the Cards page: what you'd changed on it
	-- onto each card that showed it (Cards.lua), saved profiles too. Once.
	if not ns.db.cardsV5 and ns.ModuleLoaded("visions") then -- (waits for Visions, Modules.lua)
		ns.SpreadCardBase(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then ns.SpreadCardBase(saved) end
		end
		ns.db.cardsV5 = true
	end
	-- The story cards' (CardMoments.lua) starting places and style changed
	-- after they first saved: theirs still as they first came, onto the
	-- new ones. Once.
	if not ns.db.cardsV6 then
		for key, old in pairs({ cardAlign_profession = "default", cardAlign_reputation = "default",
			cardAlign_collect = "default", cardAlign_rested = "default", cardBase_discover = "follow" }) do
			if ns.db[key] == old then ns.db[key] = DEFAULTS[key] end
		end
		ns.db.cardsV6 = true
	end
	-- The cards went into four families (Cards.lua's Milestone, Place,
	-- Ticker and Danger): each card still starting from the style it
	-- came with, onto its family's; the story cards' own alignments as
	-- they came, back to following it. Saved profiles too. Once.
	if not ns.db.cardsV7 and ns.ModuleLoaded("visions") then -- (waits for Visions, Modules.lua)
		local function Families(t)
			for id, old in pairs(ns.CARD_OLD_BASES) do
				if t["cardBase_" .. id] == old then t["cardBase_" .. id] = DEFAULTS["cardBase_" .. id] end
			end
			for _, id in ipairs({ "profession", "reputation", "collect" }) do
				if t["cardAlign_" .. id] == "left" then t["cardAlign_" .. id] = "default" end
			end
		end
		Families(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Families(saved) end
		end
		ns.db.cardsV7 = true
	end
	-- Rare spotted got a card of its own (Cards.lua's Rare style): onto
	-- it from the ones it had. Saved profiles too. Once.
	if not ns.db.cardsV8 then
		local OLD = { ticker = true, alert = true, film = true }
		local function Rare(t)
			if OLD[t.cardBase_rare] then t.cardBase_rare = "rare" end
		end
		Rare(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Rare(saved) end
		end
		ns.db.cardsV8 = true
	end
	-- Kill streak went to the top bar's middle (Cards.lua): yours still
	-- following its style, onto it. Saved profiles too. Once.
	if not ns.db.cardsV9 then
		local function Middle(t)
			if t.cardAlign_streak == "default" then t.cardAlign_streak = "center" end
		end
		Middle(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Middle(saved) end
		end
		ns.db.cardsV9 = true
	end
	-- Time of day went back to the middle of the screen (Cards.lua's
	-- Milestone): yours still in the Ticker, onto it. Saved profiles too.
	-- Once.
	if not ns.db.cardsV10 then
		local function Middle(t)
			if t.cardBase_time == "ticker" then t.cardBase_time = "milestone" end
		end
		Middle(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Middle(saved) end
		end
		ns.db.cardsV10 = true
	end
	-- Battleground went to the lower third (Cards.lua's Place): yours
	-- still a Milestone, onto it. Saved profiles too. Once.
	if not ns.db.cardsV11 then
		local function Third(t)
			if t.cardBase_battleground == "milestone" then t.cardBase_battleground = "place" end
		end
		Third(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Third(saved) end
		end
		ns.db.cardsV11 = true
	end
	-- No letterbox (a card in a bar with none up) went from a tick to a
	-- choice: ticked the lower third, unticked a bar of its own; Entering
	-- and Leaving combat still following their style, onto the middle of
	-- the screen (Cards.lua). Saved profiles too. Once.
	if not ns.db.cardsV12 then
		local function Choice(t)
			for key, value in pairs(t) do
				if type(key) == "string" and type(value) == "boolean"
					and (key:find("^cardBarFallback") or key:find("^cardLookBarFallback")) then
					t[key] = value and "third" or "bar"
				end
			end
			for _, id in ipairs({ "combatIn", "combatOut" }) do
				local key = "cardBarFallback_" .. id
				if t[key] == "default" then t[key] = DEFAULTS[key] end
			end
		end
		Choice(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then Choice(saved) end
		end
		ns.db.cardsV12 = true
	end
	-- Entering and Leaving combat: no edge pulse (Cards.lua), in every profile.
	-- Once: set it again and it stays.
	if not ns.db.cardsV13 then
		local function NoPulse(t)
			t.cardPulse_combatIn, t.cardPulse_combatOut = 0, 0
		end
		NoPulse(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then NoPulse(saved) end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then NoPulse(point) end
		end
		ns.db.cardsV13 = true
	end
	-- Boss defeated went to the top bar (Cards.lua's Triumph: its banner
	-- was in the way mid-dungeon), and Dungeon cleared became the big
	-- banner in the middle: yours still as they came, onto them. Saved
	-- profiles too. Once: pick the old ones again and they stay.
	if not ns.db.cardsV14 then
		local function Wins(t)
			if t.cardBase_bossDown == "victory" then t.cardBase_bossDown = "triumph" end
			if t.cardSouls_cleared == "usual" then t.cardSouls_cleared = "souls" end
		end
		Wins(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Wins(saved)
				if type(saved.settings) == "table" then Wins(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then Wins(point) end
		end
		ns.db.cardsV14 = true
	end
	-- Exit CineMode's In PvP box covered battlegrounds and arenas too; they
	-- have a box of their own now (2026-11-12), ticked wherever In PvP was.
	if not ns.db.offInBGsV1 then
		local function SplitBGs(t)
			if t.offInBGs == nil and t.offInPvP ~= nil then t.offInBGs = t.offInPvP end
		end
		SplitBGs(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				SplitBGs(saved)
				if type(saved.settings) == "table" then SplitBGs(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then SplitBGs(point) end
		end
		ns.db.offInBGsV1 = true
	end
	-- Off while moving's one Back after timed both standing still and a long
	-- move; standing still has its own slider now (2026-11-13), starting at
	-- the old one's time.
	if not ns.db.movingStillV1 then
		local function SplitStill(t)
			if t.movingStillAfter == nil and t.movingBackAfter ~= nil then t.movingStillAfter = t.movingBackAfter end
		end
		SplitStill(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				SplitStill(saved)
				if type(saved.settings) == "table" then SplitStill(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then SplitStill(point) end
		end
		ns.db.movingStillV1 = true
	end
	-- Allow outside CineMode (CineMode page, 2026-11-13) is the one place a
	-- vision is held to CineMode: Damage Vision's In CineMode tick, and the
	-- CineMode column on Damage Vision's and Vitals Vision's Show in rows,
	-- went. Either ticked: its row's Always ticked, and not outside CineMode.
	if not ns.db.outsideCineV1 then
		local function Move(t)
			local ticks = type(t.cineModeShow) == "table" and t.cineModeShow or nil
			-- (Already Always: the CineMode tick added nothing, it stays everywhere.)
			if ticks and ticks["damage:vision"] == true and t.damageVisionAlways ~= true then
				t.damageVisionAlways = true
				t.outsideCineDamage = false
			end
			if t.damageVisionOnlyCine == true then t.outsideCineDamage = false end
			if ticks and ticks["vision:lowHealth"] == true and t.lowHealthAlways == false then -- (nil: Always, its default)
				t.lowHealthAlways = true
				t.outsideCineVitals = false
			end
			t.damageVisionOnlyCine = nil
			if ticks then
				ticks["damage:vision"] = nil
				ticks["vision:lowHealth"] = nil
			end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				if type(saved.settings) == "table" then Move(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then Move(point) end
		end
		ns.db.outsideCineV1 = true
	end
end

-- (Step 15.)
STEPS[#STEPS + 1] = function()
	-- No CineMode column or CQL word now (ns.DropCineModeWord): last, after
	-- the updates above that read the column's ticks. Once, everywhere.
	if not ns.db.cineModeWordGoneV1 then
		ns.DropCineModeWord(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				ns.DropCineModeWord(saved)
				ns.DropCineModeWord(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do ns.DropCineModeWord(point) end
		ns.db.cineModeWordGoneV1 = true
	end
end

-- (Step 16.)
STEPS[#STEPS + 1] = function()
	-- No Timers master switch now (handleTimers, 2026-11-16: Cooldown Manager
	-- and Swing Timer are tabs of the Timers icon, each with its own switch).
	-- Off, it turned both off (WoW Forever only): they're off on their own now.
	if not ns.db.timersMasterGoneV1 then
		local function Move(saved)
			if not ns.isRetail and saved.handleTimers == false then
				saved.handleCooldowns = false
				saved.handleSwing = false
			end
			saved.handleTimers = nil
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				if type(saved.settings) == "table" then Move(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then Move(point) end
		end
		ns.db.timersMasterGoneV1 = true
	end
end

-- (Step 17.)
STEPS[#STEPS + 1] = function()
	-- Name Style's Default row has no One color now (2026-11-16: every kind of
	-- name in one color undid the rows' own): set there, back to the theme's.
	-- (A name theme's own one color, Silver Screen's white, still comes through.)
	if not ns.db.nameDefaultOneGoneV1 then
		local function Move(saved)
			if saved.plateNameColour == "one" then saved.plateNameColour = nil end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				if type(saved.settings) == "table" then Move(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then Move(point) end
		end
		ns.db.nameDefaultOneGoneV1 = true
	end
end

-- (Step 18.)
STEPS[#STEPS + 1] = function()
	-- Name Style's Default row has no glow or band color picker now
	-- (2026-11-16: one color for every name's): set there, back to the theme's.
	if not ns.db.nameDefaultColorsGoneV1 then
		local KEYS = { "plateNameGlowR", "plateNameGlowG", "plateNameGlowB", "plateNameBackR", "plateNameBackG",
			"plateNameBackB" }
		local function Move(saved)
			for _, key in ipairs(KEYS) do saved[key] = nil end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				if type(saved.settings) == "table" then Move(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then Move(point) end
		end
		ns.db.nameDefaultColorsGoneV1 = true
	end
end

-- (Step 19.)
STEPS[#STEPS + 1] = function()
	-- Name Style's Default row has Color by alone now (2026-11-16): each
	-- kind's color moved to the rows it colors (Your target takes them from
	-- its kind's row now), where those rows set none of their own.
	if not ns.db.nameKindColorsMovedV1 then
		local MOVES = {
			Friends = { "Friends" }, Enemies = { "Enemies" },
			Hostile = { "HostileNPCs", "Enemies", "EnemyMinions" }, Neutral = { "NeutralNPCs" },
			Friendly = { "FriendlyNPCs", "FriendlyMinions", "GroupMinions" },
		}
		local COLORED = { Hostile = true, Neutral = true, Friendly = true }
		local function Move(saved)
			for setting, rows in pairs(MOVES) do
				local value = saved["plateName" .. setting]
				if value ~= nil and value ~= "inherit" then
					for _, row in ipairs(rows) do
						local key = "nameLook" .. row .. setting
						if saved[key] == nil or saved[key] == "inherit" then
							saved[key] = value
							if COLORED[setting] then
								for _, part in ipairs({ "R", "G", "B" }) do
									if saved["plateName" .. setting .. part] ~= nil then
										saved["nameLook" .. row .. setting .. part] = saved["plateName" .. setting .. part]
									end
								end
							end
						end
					end
				end
				saved["plateName" .. setting] = nil
				if COLORED[setting] then
					for _, part in ipairs({ "R", "G", "B" }) do saved["plateName" .. setting .. part] = nil end
				end
			end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				if type(saved.settings) == "table" then Move(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then Move(point) end
		end
		ns.db.nameKindColorsMovedV1 = true
	end
end

-- (Step 20.)
STEPS[#STEPS + 1] = function()
	-- Name Style's NPC rows have no One color now (2026-11-16): their
	-- reaction's Custom is the same. One set there becomes that Custom.
	if not ns.db.nameNpcOneColorV1 then
		local ROWS = { HostileNPCs = "Hostile", NeutralNPCs = "Neutral", FriendlyNPCs = "Friendly",
			ServiceNPCs = "Friendly", FriendlyMinions = "Friendly", GroupMinions = "Friendly", EnemyMinions = "Hostile" }
		local function Move(saved)
			for row, reaction in pairs(ROWS) do
				local prefix = "nameLook" .. row
				if saved[prefix .. "Colour"] == "one" then
					saved[prefix .. "Colour"] = nil
					if saved[prefix .. reaction] == nil or saved[prefix .. reaction] == "inherit" then
						saved[prefix .. reaction] = "custom"
						for _, part in ipairs({ "R", "G", "B" }) do
							if saved[prefix .. "Colour" .. part] ~= nil then
								saved[prefix .. reaction .. part] = saved[prefix .. "Colour" .. part]
							end
						end
					end
				end
			end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				if type(saved.settings) == "table" then Move(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then Move(point) end
		end
		ns.db.nameNpcOneColorV1 = true
	end
end

-- (Step 21.)
STEPS[#STEPS + 1] = function()
	-- Vitals Vision's Health bars gone (2026-11-17): Keep up's Fade to on the
	-- player frame's and PRD's health rows instead (Keep up always won over
	-- them). A bar ticked with the page on: each Keep up column Off or under
	-- its Starts goes to Starts, and Fade to takes its Full. Every profile's.
	-- Once.
	if not ns.db.vitalsBarsToKeepUpV1 then
		local BARS = { { "lowHealthPortrait", "prHealthPlayer" }, { "lowHealthPrd", "prHealthPrd" } }
		local D = ns.DEFAULTS
		local function Get(t, key)
			if t[key] ~= nil then return t[key] end
			return D[key]
		end
		-- (A column's share, through its links: PersonalResources.lua's ColumnShare.)
		local function Column(t, key, col)
			if col == 3 and Get(t, key .. "LinkAlways") ~= false then col = 2 end
			if col == 2 and Get(t, key .. "LinkCalm") ~= false then col = 1 end
			return tonumber(Get(t, key .. ({ "", "Calm", "Always" })[col])) or 0
		end
		local function Move(t)
			if type(t) ~= "table" then return end
			for _, bar in ipairs(BARS) do
				local old, key = bar[1], bar[2]
				if t[old] == true and t.lowHealth == true then
					local start = tonumber(t[old .. "Start"]) or 0.95
					local full = math.min(tonumber(t[old .. "Full"]) or 0.25, start - 0.01)
					local shares = {}
					for col = 1, 3 do
						local share = Column(t, key, col)
						if share <= 0 or (share < 0.99 - 1e-6 and share < start) then share = start end
						shares[col] = share
					end
					t[key], t[key .. "Calm"], t[key .. "Always"] = shares[1], shares[2], shares[3]
					t[key .. "LinkCalm"], t[key .. "LinkAlways"] = shares[2] == shares[1], shares[3] == shares[2]
					t[key .. "Fade"] = full > 0 and full or 0
				end
				t[old], t[old .. "Start"], t[old .. "Full"] = nil, nil, nil
			end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				if type(saved.settings) == "table" then Move(saved.settings) end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Move(point) end
		ns.db.vitalsBarsToKeepUpV1 = true
	end
	-- Shoulder Cam's row rule: on in instances too since 2026-11-17 ("(not
	-- indoors and not mounted) or instance"). The old default was saved into
	-- every account that loaded it (Core.lua fills a row's default rule in),
	-- so it's swapped once where it's still exactly the old text; a rule of
	-- the player's own stays. Every profile's.
	if not ns.db.shoulderRuleInstanceV1 then
		local OLD = "not indoors and not instance and not mounted"
		local NEW = "(not indoors and not mounted) or instance"
		local function Swap(t)
			local rules = type(t) == "table" and rawget(t, "frameRules")
			if type(rules) == "table" and rules["shoulder:cam"] == OLD then rules["shoulder:cam"] = NEW end
		end
		Swap(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Swap(saved)
				Swap(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Swap(point) end
		ns.db.shoulderRuleInstanceV1 = true
	end
end

-- (Step 22.)
STEPS[#STEPS + 1] = function()
	-- The Cooldown Manager's and swing timer's Show in rows: sections of their
	-- own (2026-11-17), each with its switch (showInCooldowns, showInSwing),
	-- out of the Trackers' (showInTimers). Trackers off: those off too. Once.
	if not ns.db.timersSectionSplitV1 then
		local function Move(t)
			if type(t) == "table" and t.showInTimers == false then
				t.showInCooldowns, t.showInSwing = false, false
			end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				Move(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Move(point) end
		ns.db.timersSectionSplitV1 = true
	end
end

-- (Step 23.)
STEPS[#STEPS + 1] = function()
	-- The Scripts page's switch: its own key, cameraScriptsPage (2026-11-17).
	-- It was cameraScripts, the store your scripts are kept in, so switching
	-- the page off wrote false over them (and on, true): the store's a table
	-- again, the page's off or on kept on the new key. Once.
	if not ns.db.scriptsPageKeyV1 then
		if type(ns.db.cameraScripts) == "boolean" then
			if ns.db.cameraScripts == false then ns.db.cameraScriptsPage = false end
			ns.db.cameraScripts = nil -- (made again, empty, as the Scripts page or a script needs it)
		end
		ns.db.scriptsPageKeyV1 = true
	end
end

-- (Step 24.)
STEPS[#STEPS + 1] = function()
	-- The remembered music volume (put back at every login) could go stale at
	-- 0 while the music code stood aside, setting music to 0 at every /reload
	-- (2026-11-17, a player's report). A 0 is dropped: the game's own volume
	-- stands, and it's kept again from the slider. Once.
	if not ns.db.musicVolumeZeroV1 then
		if ns.db.musicVolume == 0 then ns.db.musicVolume = nil end
		ns.db.musicVolumeZeroV1 = true
	end
end

-- (Step 25.)
STEPS[#STEPS + 1] = function()
	-- Silver Screen's panels: slightly rounded (frame) in place of the stepped
	-- corners (deco) (2026-11-17). Where the theme's own deco stands, the new
	-- one: a deco picked over another theme stays. Once.
	if not ns.db.reelPanelFrameV1 then
		local function Move(t)
			if type(t) == "table" and t.styleTheme == "reel" and t.stylePanel == "deco" then t.stylePanel = "frame" end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				Move(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Move(point) end
		ns.db.reelPanelFrameV1 = true
	end
end

-- (Step 26.)
STEPS[#STEPS + 1] = function()
	-- Two switches split in two (2026-11-17): Health & Resources' (its PRD
	-- rows and Cine Mana Bar now prdKeepUp) and the Minimap's (its Keep Open
	-- tab now minimapKeepOpen). One off before: both its parts off. Once.
	if not ns.db.switchSplitV1 then
		local function Split(t)
			if type(t) ~= "table" then return end
			if t.personalResources == false and t.prdKeepUp == nil then t.prdKeepUp = false end
			if t.handleMinimap == false and t.minimapKeepOpen == nil then t.minimapKeepOpen = false end
		end
		Split(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Split(saved)
				Split(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Split(point) end
		ns.db.switchSplitV1 = true
	end
end

-- (Step 27.)
STEPS[#STEPS + 1] = function()
	-- The tree read off the layout (2026-11-17): three switches each made two.
	-- Names its own (handleNames, was the Nameplates page's handlePlates);
	-- Smart its own (plateMarks): handlePlateStyle meant Smart's marks only,
	-- and is now its icon's, the plates' look too, so one off before is
	-- Smart off and the look as it was; the unit frames' cast bars their own
	-- (unitCastStyle, was plateCastStyle). Once.
	if not ns.db.layoutTreeV1 then
		local function Split(t)
			if type(t) ~= "table" then return end
			if t.handlePlates == false and t.handleNames == nil then t.handleNames = false end
			if t.handlePlateStyle == false and t.plateMarks == nil then
				t.plateMarks, t.handlePlateStyle = false, true
			end
			if t.plateCastStyle == false and t.unitCastStyle == nil then t.unitCastStyle = false end
		end
		Split(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Split(saved)
				Split(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Split(point) end
		ns.db.layoutTreeV1 = true
	end
end

-- (Step 29.)
STEPS[#STEPS + 1] = function()
	-- The Campfire button (Quality of Life page) is part of Emote Vision's
	-- campfire card now (2026-11-17): the card's Fire button at the cursor
	-- (off if the button was), its reach and names the card's (same keys), its
	-- emotes the card's list; the stand-up once Camp Benefits arrives is a card
	-- with a Stand button. Once.
	if not ns.db.campfireCardV1 then
		local function Clear(t)
			if type(t) ~= "table" then return end
			if t.campfireSitButton == false and t.emoteVisionCampfireButton == nil then
				t.emoteVisionCampfireButton = false
			end
			t.campfireSitButton, t.campfireSit, t.campfireKneel, t.campfireLie, t.campfireStandUp =
				nil, nil, nil, nil, nil
		end
		Clear(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Clear(saved)
				Clear(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Clear(point) end
		ns.db.campfireCardV1 = true
	end
end

-- (Step 30.)
STEPS[#STEPS + 1] = function()
	-- The Stepped panel shape (deco) is gone (2026-11-18): its jagged corners read
	-- cheap. A panel on it takes Soft, rounded and plain. Once.
	if not ns.db.decoPanelGoneV1 then
		local function Move(t)
			if type(t) == "table" and t.stylePanel == "deco" then t.stylePanel = "soft" end
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				Move(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Move(point) end
		-- (And what a theme's Undo or themeshots would put back.)
		Move(ns.db.styleThemeKept)
		Move(ns.db.themeShotsKept)
		ns.db.decoPanelGoneV1 = true
	end
	-- Card size, every card bigger or smaller at once, is gone (2026-11-18):
	-- each card type has its own Size on the Events tab. Yours folded into
	-- each type's size and each card's own, so they show as big as before.
	-- Saved profiles too. Once.
	if not ns.db.cardScaleV1 and ns.ModuleLoaded("visions") then -- (waits for Visions, Modules.lua)
		local function Fold(t)
			if type(t) ~= "table" then return end
			local scale = tonumber(t.cardScale)
			t.cardScale = nil
			if not scale or scale <= 0 or math.abs(scale - 1) < 0.001 then return end
			local function Sized(size)
				return math.max(14, math.min(140, math.floor((tonumber(size) or 36) * scale + 0.5)))
			end
			local base = tonumber(t.cardSize) or DEFAULTS.cardSize or 36
			for _, style in ipairs(ns.CARD_STYLES or {}) do
				local key = ns.CardStyleKey("Size", style.id)
				local own = t[key]
				local size = (own ~= nil and own ~= "default") and own or style.look.Size or base
				t[key] = Sized(size)
			end
			for _, event in ipairs(ns.CARD_EVENTS or {}) do
				local key = ns.CardKey("Size", event.id)
				if tonumber(t[key]) then t[key] = Sized(t[key]) end
			end
		end
		Fold(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Fold(saved)
				Fold(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Fold(point) end
		ns.db.cardScaleV1 = true
	end
	-- Combat Text Style's Kill word is off by default now (2026-11-18): off
	-- for everyone once, saved profiles too; its tab turns it back on.
	if not ns.db.combatTextKillOffV1 then
		local function Off(t)
			if type(t) == "table" and t.combatTextKill ~= nil then t.combatTextKill = false end
		end
		ns.db.combatTextKill = false
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Off(saved)
				Off(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Off(point) end
		ns.db.combatTextKillOffV1 = true
	end
	-- Combat Text Style's texts are one tree now (2026-11-18,
	-- CombatTextTexts.lua): every kind of text its own settings, each its
	-- group's until changed. From the older ones: the height above the plate,
	-- school colors, which texts were off, colors of their own, crits' pop,
	-- misses in the hit's color and what a kill shows; the rest start at the
	-- tree's (the older per-tab sizes and places were days old, at their
	-- defaults). Its tabs' on/off ticks start over (there are three now).
	-- Saved profiles too. Once.
	if not ns.db.combatTextTreeV1 then
		local function Tree(t)
			if type(t) ~= "table" then return end
			local function Put(id, setting, value)
				if value ~= nil and t["ct_" .. id .. "_" .. setting] == nil then t["ct_" .. id .. "_" .. setting] = value end
			end
			local function Color(from, ids)
				if t[from .. "Own"] ~= true then return end
				for _, id in ipairs(ids) do
					Put(id, "R", t[from .. "R"])
					Put(id, "G", t[from .. "G"])
					Put(id, "B", t[from .. "B"])
				end
			end
			local height = tonumber(t.combatTextHeight)
			if height and height ~= 0 then Put("all", "Y", 10 + height) end
			if t.combatTextSchoolColors then
				local SCHOOLS = { spellHoly = { 1, 0.9, 0.5 }, spellFire = { 1, 0.5, 0.1 }, spellNature = { 0.3, 1, 0.3 },
					spellFrost = { 0.45, 0.85, 1 }, spellShadow = { 0.65, 0.4, 1 }, spellArcane = { 1, 0.5, 0.95 } }
				for id, color in pairs(SCHOOLS) do
					Put(id, "R", color[1])
					Put(id, "G", color[2])
					Put(id, "B", color[3])
				end
			end
			if t.combatTextHeals == false then Put("heal", "Show", false) end
			if t.combatTextMisses == false then Put("miss", "Show", false) end
			if t.combatTextSwings == false then Put("swing", "Show", false) end
			if t.combatTextSpells == false then
				Put("spell", "Show", false)
				Put("ability", "Show", false)
			end
			if t.combatTextKill ~= nil then Put("kill", "Show", t.combatTextKill and true or false) end
			if t.combatTextCritPop == false or t.combatTextSwingCritPop == false then
				for _, id in ipairs({ "swingCrit", "abilityCrit", "spellCrit", "healCrit" }) do Put(id, "Pop", false) end
			end
			Color("combatTextSwing", { "swing" })
			Color("combatTextSpell", { "spell", "ability" })
			Color("combatTextHeal", { "heal" })
			Color("combatTextMiss", { "miss" })
			Color("combatTextKill", { "kill" })
			Color("combatTextCrit", { "swingCrit", "abilityCrit", "spellCrit" })
			Color("combatTextSwingCrit", { "swingCrit" })
			Color("combatTextSpellCrit", { "spellCrit", "abilityCrit" })
			Color("combatTextHealCrit", { "healCrit" })
			if t.combatTextMissMatch == false then Put("miss", "Match", false) end
			Put("kill", "Shows", t.combatTextKillShows)
			-- (The older ones gone; their done-flags and the page's own kept.)
			local gone = { combatTextHeight = true, combatTextSchoolColors = true, combatTextCritPop = true,
				combatTextCritSpot = true, combatTextMissMatch = true, combatTextKillShows = true, combatTextHeals = true,
				combatTextMisses = true, combatTextSpells = true, combatTextSwings = true, combatTextCrits = true }
			-- (And every combatTextSwing..., combatTextKill... of the older tabs: Kill's switch too.)
			local OLD = { Swing = true, Spell = true, Crit = true, Heal = true, Miss = true, Kill = true }
			for key in pairs(t) do
				if type(key) == "string" and not key:find("V%d+$") then
					-- (And the first tree's part flags and the defaults it wrote out, the
					-- same day, before it had its own done-flag: a text's look is
					-- nothing saved now, unless the player set it.)
					if key:find("^ct_%a+_%a+Own$") then t[key] = nil end
					local name = key:match("^combatText(%u%l+)")
					if gone[key] or (name and OLD[name]) or key:find("^tabOn:Combat Text Style/page:") then t[key] = nil end
				end
			end
		end
		Tree(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Tree(saved)
				Tree(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Tree(point) end
		ns.db.combatTextTreeV1 = true
	end
	-- The tree's first build (2026-11-18, one day) wrote every text's look
	-- out in full, a part flag each; a text's look is nothing saved now,
	-- unless set (as the Names rows). Each value that's only what it was
	-- built with (its own built-in, else up its groups to All texts') goes,
	-- and the flags and empty words with it; one the player set stays.
	-- Saved profiles too. Once.
	if not ns.db.combatTextTreeV2 and ns.CombatTexts then
		local CT = ns.CombatTexts
		local function Pure(id, setting)
			local step = id
			for _ = 1, 12 do
				if not step or step == "all" then break end
				local built = CT.BUILTIN[step] and CT.BUILTIN[step][setting]
				if built ~= nil then return built end
				step = CT.NODE[step].parent
			end
			return DEFAULTS[CT.Key("all", setting)]
		end
		local function Clean(t)
			if type(t) ~= "table" then return end
			for _, node in ipairs(CT.NODES) do
				if node.id ~= "all" then
					-- (A part whose flag was off: only copies of its group's, then.)
					for part, list in pairs(CT.PARTS) do
						local flag = CT.Key(node.id, part .. "Own")
						for _, setting in ipairs(list) do
							local key = CT.Key(node.id, setting)
							if t[key] ~= nil and (t[flag] == false or t[key] == Pure(node.id, setting)) then t[key] = nil end
						end
						t[flag] = nil
					end
				end
				if t[CT.Key(node.id, "Word")] == "" then t[CT.Key(node.id, "Word")] = nil end
			end
		end
		Clean(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Clean(saved)
				Clean(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Clean(point) end
		ns.db.combatTextTreeV2 = true
	end
	-- Combat Text Style's Kill text is gone (2026-11-18, the player's call):
	-- its settings with it. Saved profiles too. Once.
	if not ns.db.combatTextKillGoneV1 then
		local function Clear(t)
			if type(t) ~= "table" then return end
			for key in pairs(t) do
				if type(key) == "string" and key:find("^ct_kill_") then t[key] = nil end
			end
			t.combatTextKill, t.combatTextKillShows = nil, nil
		end
		Clear(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Clear(saved)
				Clear(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Clear(point) end
		ns.db.combatTextKillGoneV1 = true
	end
	-- Misses' In the color of the hit is gone (2026-11-18): a miss with no
	-- color set takes its hit's, always. Saved profiles too. Once.
	if not ns.db.combatTextMatchGoneV1 then
		ns.db.ct_miss_Match = nil
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				saved.ct_miss_Match = nil
				if type(saved.settings) == "table" then saved.settings.ct_miss_Match = nil end
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do
			if type(point) == "table" then point.ct_miss_Match = nil end
		end
		ns.db.combatTextMatchGoneV1 = true
	end
	-- Combat Text Style's Crits bigger by is each text's Crit size now
	-- (2026-11-18), on its Look panel's Text tab: All texts' takes the old
	-- one. Saved profiles too. Once.
	if not ns.db.combatTextCritScaleV1 then
		local function Move(t)
			if type(t) ~= "table" then return end
			local old = tonumber(t.ct_all_CritBig)
			if old and t.ct_all_CritScale == nil then t.ct_all_CritScale = old end
			t.ct_all_CritBig = nil
		end
		Move(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Move(saved)
				Move(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Move(point) end
		ns.db.combatTextCritScaleV1 = true
	end
	-- Combat Text Style's Misses split in two (2026-11-18): Swings' and Spells
	-- and abilities' (abilities under spells now, their crits Spells and
	-- abilities' Crits). Resist and Reflect go to the spells' misses; every
	-- other miss setting is copied to both; Ability crits' settings go to
	-- Crits where it has none of its own. Saved profiles too. Once.
	if not ns.db.combatTextMissSplitV1 then
		local SPELL_ONLY = { Resist = true, Reflect = true }
		local function Split(t)
			if type(t) ~= "table" then return end
			local moves = {}
			for key, value in pairs(t) do
				local id, setting
				if type(key) == "string" then id, setting = key:match("^ct_(%a+)_(%a+)$") end
				if id == "abilityCrit" then
					moves[#moves + 1] = { key, setting ~= "Show" and "ct_spellCrit_" .. setting or nil, value, true }
				elseif id == "miss" then
					moves[#moves + 1] = { key, "ct_spellMiss_" .. setting, value, false }
				elseif id and id:match("^miss%u") then
					local word = id:sub(5)
					moves[#moves + 1] = { key, "ct_spellMiss" .. word .. "_" .. setting, value, SPELL_ONLY[word] }
				end
			end
			for _, move in ipairs(moves) do
				local from, to, value, gone = move[1], move[2], move[3], move[4]
				if to and t[to] == nil then t[to] = value end
				if gone then t[from] = nil end
			end
		end
		Split(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Split(saved)
				Split(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Split(point) end
		ns.db.combatTextMissSplitV1 = true
	end
	-- By school's Nature is brown now (2026-11-19: green read as a heal): one
	-- still the old green, as By school set it, goes brown; a color the
	-- player picked stays. Saved profiles too. Once.
	if not ns.db.combatTextNatureBrownV1 then
		local function Brown(t)
			if type(t) ~= "table" then return end
			if t.ct_spellNature_R == 0.3 and t.ct_spellNature_G == 1 and t.ct_spellNature_B == 0.3 then
				t.ct_spellNature_R, t.ct_spellNature_G, t.ct_spellNature_B = 0.72, 0.58, 0.36
			end
		end
		Brown(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Brown(saved)
				Brown(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Brown(point) end
		ns.db.combatTextNatureBrownV1 = true
	end
	-- Combat Text Style's General tab is one table now (2026-11-19): who draws
	-- your damage, your heals and your pet's, ours, the game's or none. Our
	-- numbers off went to the game's (none where the game's were hidden, or
	-- XP hidden with them); both drawn went to ours. Your pet's switched off
	-- went to none. Saved profiles too. Once.
	if not ns.db.combatTextWhoDrawsV1 then
		local function Who(t)
			if type(t) ~= "table" then return end
			if t.combatTextNumbers == false then
				local by = (t.combatTextHideGame == false and not t.hideWorldText) and "game" or "none"
				t.combatTextDamageBy, t.combatTextHealBy, t.combatTextPetBy = by, by, by
			end
			if t.combatTextPetGame == true then t.combatTextPetBy = "game" end
			if t.ct_pet_Show == false then
				t.combatTextPetBy, t.ct_pet_Show = "none", nil
			end
			t.combatTextNumbers, t.combatTextHideGame, t.combatTextPetGame = nil, nil, nil
		end
		Who(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Who(saved)
				Who(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Who(point) end
		ns.db.combatTextWhoDrawsV1 = true
	end
	-- The PRD's Keep up rows are off out of combat now (2026-11-19): shifting
	-- into Cat Form brought the PRD up outside fights. A profile picked before
	-- saved the old Out of combat share (95% health, 50% power): that one goes
	-- to 0; one the player set to anything else stays. Saved profiles too. Once.
	if not ns.db.prdKeepUpOffV1 then
		local OLD = { prHealthPrd = 0.95, prPowerPrd = 0.5, prPowerMana = 0.5 }
		local function Off(t)
			if type(t) ~= "table" then return end
			for key, was in pairs(OLD) do
				if t[key .. "Always"] == was and t[key .. "LinkAlways"] ~= true then
					t[key .. "Always"] = 0
				end
			end
		end
		Off(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Off(saved)
				Off(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Off(point) end
		ns.db.prdKeepUpOffV1 = true
	end
	-- Combat text's Nature is yellow-green now (2026-11-19): its brown read as
	-- Holy's gold. One still brown (or the old green), as we set it, goes
	-- yellow-green; a color the player picked stays. Saved profiles too. Once.
	if not ns.db.combatTextNatureLimeV1 then
		local function Lime(t)
			if type(t) ~= "table" then return end
			local r, g, b = t.ct_spellNature_R, t.ct_spellNature_G, t.ct_spellNature_B
			if (r == 0.72 and g == 0.58 and b == 0.36) or (r == 0.3 and g == 1 and b == 0.3) then
				t.ct_spellNature_R, t.ct_spellNature_G, t.ct_spellNature_B = 0.6, 0.9, 0.2
			end
		end
		Lime(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Lime(saved)
				Lime(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Lime(point) end
		ns.db.combatTextNatureLimeV1 = true
	end
	-- Entering and Leaving combat's cards show only with a letterbox up now
	-- (2026-11-19, Cards.lua: No letterbox Don't show). Theirs still on the
	-- old Screen center (cardsV12 wrote it in), or following, goes to Don't
	-- show; another pick stays. Saved profiles too. Once.
	if not ns.db.combatCardsBarOnlyV1 then
		local function BarOnly(t)
			if type(t) ~= "table" then return end
			for _, id in ipairs({ "combatIn", "combatOut" }) do
				local key = "cardBarFallback_" .. id
				if t[key] == "screen" or t[key] == "default" then t[key] = "none" end
			end
		end
		BarOnly(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				BarOnly(saved)
				BarOnly(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do BarOnly(point) end
		ns.db.combatCardsBarOnlyV1 = true
	end
end

-- (Step for Cursor Hide, 2026-11-19.)
STEPS[#STEPS + 1] = function()
	-- Cursor Hide's three ways (Tiny, Hide completely, Tiny then gone) are
	-- one now: it hides once the mouse is still, and Replace cursor icon
	-- swaps in a cursor of your pick till then. Tiny or Tiny, then gone
	-- becomes Replace cursor icon on (the tiny corner, as before). Saved
	-- profiles too. Once.
	if not ns.db.cursorReplaceIconV1 then
		local function Replace(t)
			if type(t) ~= "table" then return end
			if t.cursorHideMethod == "tiny" or t.cursorHideMethod == "both" then t.cursorReplaceIcon = true end
			t.cursorHideMethod = nil
		end
		Replace(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Replace(saved)
				Replace(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Replace(point) end
		ns.db.cursorReplaceIconV1 = true
	end
end

-- (Step for Heal Vision, 2026-11-19.)
STEPS[#STEPS + 1] = function()
	-- Heal Vision's rule to start from was "(dungeon or raid) and not dead":
	-- out in the world it never came on (its Nameplates tick follows the rule
	-- now too). It's "not city and not dead": everywhere but cities. A rule
	-- the player wrote stays. Saved profiles too. Once.
	if not ns.db.healVisionWorldRuleV1 then
		local function Widen(t)
			local rules = type(t) == "table" and t.frameRules
			if type(rules) == "table" and rules.healVision == "(dungeon or raid) and not dead" then
				rules.healVision = "not city and not dead"
			end
		end
		Widen(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Widen(saved)
				Widen(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Widen(point) end
		ns.db.healVisionWorldRuleV1 = true
	end
	-- Emote Vision's cards that need plates (Achievement, Guild member, Recent
	-- ally) started with Always ticked: in cities too, where they held every
	-- friendly plate on (and offscreen plates now) in a crowd. They start with
	-- World, Dungeons/raids and Battlegrounds instead (Buff: World, its City
	-- tick gone from its start; one ticked by the player stays). Always was
	-- their start, so it goes off. Saved profiles too. Once.
	if not ns.db.emotePlateCardsCitiesV1 then
		local function NotAlways(t)
			if type(t) ~= "table" then return end
			for _, id in ipairs({ "Achievement", "Guild", "Ally" }) do
				if t["emoteVisionAlways" .. id] == true then t["emoteVisionAlways" .. id] = false end
			end
		end
		NotAlways(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				NotAlways(saved)
				NotAlways(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do NotAlways(point) end
		ns.db.emotePlateCardsCitiesV1 = true
	end
	-- Heal Vision's Nameplates tick is a picker now, Show only while hurt
	-- (healVisionPlatesShow: Off, Names or Nameplates). Ticked: Nameplates,
	-- which goes by Don't fade's ticks as the tick did; unticked stays Off.
	-- Saved profiles too. Once.
	if not ns.db.healVisionPlatesShowV1 then
		local function Pick(t)
			if type(t) == "table" and t.healVisionPlates and t.healVisionPlatesShow == nil then
				t.healVisionPlatesShow = "plates"
			end
		end
		Pick(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Pick(saved)
				Pick(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Pick(point) end
		ns.db.healVisionPlatesShowV1 = true
	end
end

-- (Your cast bar its own tab, 2026-11-20.)
STEPS[#STEPS + 1] = function()
	-- Your cast bar's look moved off the unit frames' Cast Bars tab onto its
	-- own, Your Cast Bar (playerCastStyle). The Cast Bars tab turned off
	-- before turned your bar's look off too: so it stays. Saved profiles too.
	-- Once.
	if not ns.db.playerCastTabV1 then
		local function Split(t)
			if type(t) == "table" and t.unitCastStyle == false and t.playerCastStyle == nil then
				t.playerCastStyle = false
			end
		end
		Split(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Split(saved)
				Split(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Split(point) end
		ns.db.playerCastTabV1 = true
	end
	-- The Tooltips page's zone line (a party member's out of sight) moved
	-- off the Spec and class row onto its own, Location: it starts as the
	-- Spec row was set, here and in saved profiles. Once.
	if not ns.db.tooltipLocationV1 then
		local function Copy(t)
			if type(t) ~= "table" then return end
			for _, column in ipairs({ "First", "Later" }) do
				if t["tooltipShowSpec" .. column] ~= nil and t["tooltipShowLocation" .. column] == nil then
					t["tooltipShowLocation" .. column] = t["tooltipShowSpec" .. column]
				end
			end
		end
		Copy(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Copy(saved)
				Copy(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Copy(point) end
		ns.db.tooltipLocationV1 = true
	end
	-- The Tooltips page's Faction and PvP row split in two, your faction's and
	-- the other's (a player asked to see it only on the other faction): the
	-- other faction's row starts as the old row was set, here and in saved
	-- profiles. Once.
	if not ns.db.tooltipFactionEnemyV1 then
		local function Copy(t)
			if type(t) ~= "table" then return end
			for _, column in ipairs({ "First", "Later" }) do
				if t["tooltipShowFaction" .. column] ~= nil and t["tooltipShowFactionEnemy" .. column] == nil then
					t["tooltipShowFactionEnemy" .. column] = t["tooltipShowFaction" .. column]
				end
			end
		end
		Copy(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Copy(saved)
				Copy(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Copy(point) end
		ns.db.tooltipFactionEnemyV1 = true
	end
	-- Emote Vision's You level up card started with Cheer, Dance, Flex; now
	-- Cheer, Congratulate, Commend. A list still as it started takes the new
	-- one (here and in saved profiles); one you changed stays. Once.
	if not ns.db.youLevelEmotesV1 then
		local function Update(t)
			if type(t) == "table" and t.emoteVisionYouLevelEmotes == "CHEER,DANCE,FLEX" then
				t.emoteVisionYouLevelEmotes = "CHEER,CONGRATULATE,COMMEND"
			end
		end
		Update(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Update(saved)
				Update(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Update(point) end
		ns.db.youLevelEmotesV1 = true
	end
	-- Then Cheer, Victory, Flex (2026-11-21): Congratulate and Commend said
	-- "everyone around you", and no emote can go to yourself (rule
	-- forever.emote.doemote-player-unit). Same: a list still at either old
	-- default moves, one you changed stays. Once.
	if not ns.db.youLevelEmotesV2 then
		local OLD = { ["CHEER,DANCE,FLEX"] = true, ["CHEER,CONGRATULATE,COMMEND"] = true }
		local function Update(t)
			if type(t) == "table" and OLD[t.emoteVisionYouLevelEmotes] then
				t.emoteVisionYouLevelEmotes = "CHEER,VICTORY,FLEX"
			end
		end
		Update(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Update(saved)
				Update(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Update(point) end
		ns.db.youLevelEmotesV2 = true
	end
end

-- (Step: Cooldown Manager situations to lines, 2026-11-20.)
STEPS[#STEPS + 1] = function()
	-- The Cooldown Manager page's situations are gone: each row has numbered
	-- lines of its own now (CooldownRules.lua). Each situation's own spell,
	-- buff and bar modes become a line on that row, in the situations' order,
	-- where the situation was used: one place as the dropdowns, more as a
	-- rule ("(dungeon or raid) and (combat or calm)"). A situation with no
	-- places was never used and adds nothing. Its When ready parts and Flash
	-- go (a line's When ready uses the row's own). Here, in saved profiles and
	-- reset points. Once.
	if ns.db.cooldownLinesV1 then return end
	local PLACE_ORDER = { "world", "city", "inn", "dungeon", "raid", "bg" }
	local OWN = { { "cooldownReadyOnly", "ready" }, { "cooldownRechargeOnly", "recharge" },
		{ "cooldownProcOnly", "proc" }, { "cooldownAlwaysShow", "always" }, { "cooldownNeverShow", "never" } }
	local function Convert(t)
		if type(t) ~= "table" then return end
		local list = t.cooldownSituations
		t.cooldownSituations = nil
		if type(list) ~= "table" then return end
		local function Add(name, key, show, where)
			if key == nil or type(show) ~= "string" then return end
			if type(t[name]) ~= "table" then t[name] = {} end
			if type(t[name][key]) ~= "table" then t[name][key] = {} end
			local line = { show = show }
			for k, v in pairs(where) do line[k] = v end
			table.insert(t[name][key], line)
		end
		for _, sit in ipairs(list) do
			if type(sit) == "table" then
				-- (A test build's situations kept their places in when.)
				local places = type(sit.places) == "table" and sit.places or type(sit.when) == "table" and sit.when or {}
				local combat = sit.combat
				if combat ~= "in" and combat ~= "out" then
					local when = type(sit.when) == "table" and sit.when or {}
					combat = when.combat and not when.nocombat and "in" or when.nocombat and not when.combat and "out"
						or "any"
				end
				local picked = {}
				for _, place in ipairs(PLACE_ORDER) do
					if places[place] then picked[#picked + 1] = place end
				end
				local where
				if #picked == 1 then
					where = { place = picked[1], combat = combat }
				elseif #picked > 1 then
					local text = "(" .. table.concat(picked, " or ") .. ")"
					if combat == "in" then text = text .. " and (combat or calm)"
					elseif combat == "out" then text = text .. " and nocombat" end
					where = { cql = text }
				end
				local set = type(sit.set) == "table" and sit.set or {}
				if where then
					for _, own in ipairs(OWN) do
						for id, on in pairs(type(set[own[1]]) == "table" and set[own[1]] or {}) do
							if on then Add("cooldownSpellRules", id, own[2], where) end
						end
					end
					for id, mode in pairs(type(set.cooldownBuffMode) == "table" and set.cooldownBuffMode or {}) do
						Add("cooldownBuffRules", id, mode, where)
					end
					for group, own in pairs(type(set.cooldownGroupDefaults) == "table" and set.cooldownGroupDefaults or {}) do
						if type(own) == "table" then Add("cooldownGroupRules", group, own.mode, where) end
					end
				end
			end
		end
	end
	Convert(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			Convert(saved)
			Convert(saved.settings)
		end
	end
	for _, point in pairs(ns.db.profileResetPoints or {}) do Convert(point) end
	ns.db.cooldownLinesV1 = true
end

-- (Step: offscreen plates a choice, 2026-11-20.)
STEPS[#STEPS + 1] = function()
	-- The Nameplates page's Off-screen plates in CineMode tick became Settings
	-- > General's Allow offscreen nameplates in CineMode (Auto / Always /
	-- Never, plateOffscreen). Ticked: Always, as it was. Here, in saved
	-- profiles and reset points. Once.
	if ns.db.plateOffscreenV1 then return end
	local function Move(t)
		if type(t) ~= "table" then return end
		if t.plateShowOffscreen == true and t.plateOffscreen == nil then t.plateOffscreen = "always" end
		t.plateShowOffscreen = nil
	end
	Move(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			Move(saved)
			Move(saved.settings)
		end
	end
	for _, point in pairs(ns.db.profileResetPoints or {}) do Move(point) end
	ns.db.plateOffscreenV1 = true
end

-- (Step: Heal Vision's two Show in rows, 2026-11-20.)
STEPS[#STEPS + 1] = function()
	-- Heal Vision had one rule for its frames and its plates; now each tab
	-- has its own (Core.lua's ns.HEAL_VISION_PLATE_ROW). The frames' start
	-- is "(dungeon or raid) and not dead" again: "not city and not dead"
	-- (v2.1.17's start, healVisionWorldRuleV1) faded healthy party members
	-- out in the world, which players took for a bug. Untouched, it goes
	-- back; a rule the player wrote stays, and the plates keep it too (they
	-- went by it). Saved profiles and reset points too. Once.
	if ns.db.healVisionTwoRulesV1 then return end
	local WIDE, PLATES = "not city and not dead", ns.HEAL_VISION_PLATE_ROW
	local function Split(t)
		local rules = type(t) == "table" and t.frameRules
		if type(rules) ~= "table" then return end
		local old = rules.healVision
		if old == WIDE then
			rules.healVision = "(dungeon or raid) and not dead"
		elseif type(old) == "string" and rules[PLATES] == nil then
			rules[PLATES] = old
		end
	end
	Split(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			Split(saved)
			Split(saved.settings)
		end
	end
	for _, point in pairs(ns.db.profileResetPoints or {}) do Split(point) end
	ns.db.healVisionTwoRulesV1 = true
end

-- (Heal Vision's Nameplates tab its own on switch, 2026-11-20.)
-- Heal Vision's Nameplates went on by its picker's Off/Names/Nameplates
-- (healVisionPlates the on switch, written with it). Now the tab's own
-- switch is (right-click, ns.HEAL_VISION_TABS.PLATES), the picker only Names
-- or Nameplates. Off before: the tab off now; on: the tab on, the pick kept;
-- a tab the player had switched off stays off. On one settings table: the
-- live one (every key), or a saved profile's, a reset point's, a backup's or
-- a share string's (only what differs from the defaults: there a tab with no
-- value was on, the old default, and is off now, the new one, so a profile
-- with Nameplates on gets the tab on written in; the 2026-11-21 audit, it
-- came back off). Safe on new settings: with no old switch, nothing moves.
-- (A field, for Share.lua's import and Backups.lua's restore too.)
function ns.MoveHealVisionPlates(t)
	if type(t) ~= "table" then return end
	local TAB, old = ns.HEAL_VISION_TABS.PLATES, t.healVisionPlates
	if t.healVisionPlatesShow == "off" then t.healVisionPlatesShow = "plates" end -- (the pick's start)
	if old == nil then return end -- (none: it was off, as the tab's start is now)
	if not old then
		t[TAB] = false
	elseif t[TAB] == nil then
		t[TAB] = true
	end
	t.healVisionPlates = nil
end

STEPS[#STEPS + 1] = function()
	-- (Once: the live settings, saved profiles and reset points.)
	if ns.db.healVisionPlatesTabV1 then return end
	local Move = ns.MoveHealVisionPlates
	Move(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			Move(saved)
			Move(saved.settings)
		end
	end
	for _, point in pairs(ns.db.profileResetPoints or {}) do Move(point) end
	ns.db.healVisionPlatesTabV1 = true
end

-- (The same move on profile backups, kept and deleted ones: a step of its
-- own, for saves the first one ran on before it covered them, 2026-11-21.)
STEPS[#STEPS + 1] = function()
	if ns.db.healVisionPlatesBackupsV1 then return end
	local Move = ns.MoveHealVisionPlates
	for _, list in pairs(ns.db.profileBackups or {}) do
		if type(list) == "table" then
			for _, backup in ipairs(list) do
				if type(backup) == "table" then Move(backup.settings) end
			end
		end
	end
	for _, deleted in ipairs(ns.db.deletedProfiles or {}) do
		if type(deleted) == "table" and type(deleted.backups) == "table" then
			for _, backup in ipairs(deleted.backups) do
				if type(backup) == "table" then Move(backup.settings) end
			end
		end
	end
	ns.db.healVisionPlatesBackupsV1 = true
end

-- Auto-Hide UI had Mouseover groups off from 2026-11-20 to 2026-11-22: on
-- it, the live switch goes back on, the profile's base having it on now.
-- Unless you turned it off yourself: then the profile's saved copy says
-- false (its base said false too until now, so it saved nothing). Once.
STEPS[#STEPS + 1] = function()
	if ns.db.autoHideMouseoverV1 then return end
	local name = "Auto-Hide UI"
	local saved = ns.db.profiles and ns.db.profiles[name]
	local own = type(saved) == "table" and (saved.mouseover == false
		or type(saved.settings) == "table" and saved.settings.mouseover == false)
	if ns.db.liveProfile == name and not ns.db.offUntilPicked and ns.db.mouseover == false and not own then
		ns.db.mouseover = true
	end
	ns.db.autoHideMouseoverV1 = true
end

-- Auto-Hide UI turns the Cooldown Manager page off from 2026-11-22. A saved
-- profile keeps only what differs from its base, and the base had it on, so
-- a player who'd used the profile saved nothing for it: loaded again, its
-- Cooldown Manager would go off. Theirs kept on, in the saved copy and its
-- reset point (the user, 2026-11-22: "keep it on for them"); the live switch
-- is theirs already (saved as the profile at logout). A fresh pick gets it
-- off. Once.
STEPS[#STEPS + 1] = function()
	if ns.db.autoHideCooldownsV1 then return end
	local name = "Auto-Hide UI"
	for _, store in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		local saved = store and store[name]
		if type(saved) == "table" and saved.handleCooldowns == nil then saved.handleCooldowns = true end
	end
	ns.db.autoHideCooldownsV1 = true
end

-- The same for the wheels and the Keyboard Map, which Auto-Hide UI and
-- Blank Slate turn off from 2026-11-22 (ProfileModules.lua's KEYS_OFF): a
-- saved copy of either from before held nothing for them (they were on in
-- its base), so switching back to it turned them off. Theirs kept as they
-- were, in each saved copy and reset point; a fresh pick gets them off. Once.
-- (Release review, 2026-11-22.)
STEPS[#STEPS + 1] = function()
	if ns.db.profileKeysOffV1 then return end
	local keys = ns.PROFILE_KEYS_OFF or { "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn",
		"wheelMarkerOn", "wheelWorldOn", "wheelVisionOn", "keyboardMap" }
	for _, name in ipairs({ "Auto-Hide UI", "Blank Slate" }) do
		for _, store in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
			local saved = store and store[name]
			if type(saved) == "table" then
				for _, key in ipairs(keys) do
					-- (On, as every one of them was in v2.1.23's base: not today's
					-- default, off since 2026-12-04, Quality of life off.)
					if saved[key] == nil and ns.DEFAULTS[key] ~= nil then saved[key] = true end
				end
			end
		end
	end
	ns.db.profileKeysOffV1 = true
end

-- Auto-Hide UI's and Blank Slate's Reset with no reset point went back to
-- today's base: the Cooldown Manager page (Auto-Hide UI), every wheel key and
-- the Keyboard Map off, though a player who'd had the profile since v2.1.23
-- had them on (their base then; the steps above keep only saved copies and
-- reset points). A reset point that keeps each of them you have on now: your
-- live switches if you're on the profile, else its saved copy. A fresh pick
-- has them off, so nothing's written for it. Once. (Card audit 2026-11-23,
-- finding 3, the user's "Fix 1, 2, 3"; fix card 2026-11-23-profiles-reset-keep.md.)
STEPS[#STEPS + 1] = function()
	if ns.db.profileResetKeepV1 then return end
	local wheels = ns.PROFILE_KEYS_OFF or { "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn",
		"wheelMarkerOn", "wheelWorldOn", "wheelVisionOn", "keyboardMap" }
	ns.db.profileResetPoints = ns.db.profileResetPoints or {}
	local points = ns.db.profileResetPoints
	for _, name in ipairs({ "Auto-Hide UI", "Blank Slate" }) do
		if points[name] == nil then
			local keys = {}
			for _, key in ipairs(wheels) do keys[#keys + 1] = key end
			if name == "Auto-Hide UI" then keys[#keys + 1] = "handleCooldowns" end
			local live = ns.db.liveProfile == name and not ns.db.offUntilPicked
			local saved = ns.db.profiles and ns.db.profiles[name]
			local keep = {}
			for _, key in ipairs(keys) do
				local value
				if live then
					value = ns.db[key]
				elseif type(saved) == "table" then
					value = saved[key]
					if value == nil and type(saved.settings) == "table" then value = saved.settings[key] end
				end
				if value == true then keep[key] = true end
			end
			if next(keep) then points[name] = keep end
		end
	end
	ns.db.profileResetKeepV1 = true
end

-- (Step: Cooldown Manager lines to place groups, 2026-11-22.)
-- The Cooldown Manager page's numbered lines are gone: the page is a grid of
-- place groups ("scenes") across and rows down (CooldownRules.lua). One
-- table's lines (a profile, a reset point, a backup, a shared string) to
-- scenes and cells, exactly as the lines decided (release review,
-- 2026-11-22: a line per scene broke a row's own order; a spell's own
-- setting lost to its bar's rule; one row's rule took over every row):
--   * the rules the 2026-11-20 step wrote for a situation with more places
--     ("(dungeon or raid) and (combat or calm)") are places again first;
--   * each place and combat (6 places x in/out of a fight) worked out for
--     each row as its lines decided it, its first line that fits, then a
--     spell's or buff's own setting where a bar has an answer (it beat a
--     bar's lines before);
--   * the places with the same answers on every row become one scene;
--   * a real rule: scenes of its own before them, only where it changes an
--     answer, each row's lines read in order with the rule true (split by
--     place and combat where the answers differ).
-- A line with no place, or one not known, is Anywhere (the old Mend's).
-- Gives how many scenes were left out past the grid's most (9).
do
	local LIMIT = 9
	local PLACES = { "world", "city", "inn", "dungeon", "raid", "bg" }
	local KNOWN = { any = true, world = true, city = true, inn = true, dungeon = true, raid = true, bg = true }
	local COMBATS = { "in", "out" }
	local KINDS = { { "cooldownGroupRules", "cooldownGroupCells", "group" },
		{ "cooldownSpellRules", "cooldownSpellCells", "spell" }, { "cooldownBuffRules", "cooldownBuffCells", "buff" } }
	local OWN = { { "cooldownReadyOnly", "ready" }, { "cooldownRechargeOnly", "recharge" },
		{ "cooldownProcOnly", "proc" }, { "cooldownAlwaysShow", "always" }, { "cooldownNeverShow", "never" } }
	-- A place and combat in CQL words, as the page's Spot works them out (a
	-- moment is in one place: a battleground first, then dungeon...).
	local ORDER = { "bg", "dungeon", "raid", "city", "inn" }
	local function PlaceWords(place)
		local out = {}
		for _, each in ipairs(ORDER) do
			if each == place then
				out[#out + 1] = each
				break
			end
			out[#out + 1] = "not " .. each
		end
		return table.concat(out, " and ")
	end
	-- One of the rules the situations step wrote: its places and combat, or nil.
	local function Generated(cql)
		local text = cql:gsub("^%s+", ""):gsub("%s+$", "")
		local inner, rest = text:match("^%(([%a ]+)%)(.*)$")
		if not inner then return nil end
		local combat = rest == "" and "any" or rest == " and (combat or calm)" and "in"
			or rest == " and nocombat" and "out" or nil
		if not combat then return nil end
		local places = {}
		for word in (inner .. " or "):gmatch("(.-) or ") do
			if not KNOWN[word] or word == "any" then return nil end
			places[#places + 1] = word
		end
		if not places[1] then return nil end
		return places, combat
	end
	function ns.MigrateCooldownLines(t)
		if type(t) ~= "table" then return 0 end
		local rows = {} -- { kind, key, cells, lines }
		for _, kind in ipairs(KINDS) do
			local all = t[kind[1]]
			t[kind[1]] = nil
			local keys = {}
			for key in pairs(type(all) == "table" and all or {}) do keys[#keys + 1] = key end
			table.sort(keys, function(a, c) return tostring(a) < tostring(c) end)
			for _, key in ipairs(keys) do
				local lines = {}
				for _, line in ipairs(type(all[key]) == "table" and all[key] or {}) do
					if type(line) == "table" and type(line.show) == "string" and line.show ~= "" then
						local combat = (line.combat == "in" or line.combat == "out") and line.combat or "any"
						local places, ruleCombat
						if type(line.cql) == "string" and line.cql:find("%S") then
							places, ruleCombat = Generated(line.cql)
							if not places then lines[#lines + 1] = { show = line.show, cql = line.cql } end
						elseif line.place ~= "none" then
							places = { KNOWN[line.place] and line.place or "any" }
						end
						for _, place in ipairs(places or {}) do
							lines[#lines + 1] = { show = line.show, place = place, combat = ruleCombat or combat }
						end
					end
				end
				if lines[1] then rows[#rows + 1] = { kind = kind[3], key = key, cells = kind[2], lines = lines } end
			end
		end
		if not rows[1] then return 0 end
		-- A row's own setting (its Otherwise): a spell's mode, a buff's.
		local function OwnOf(row)
			if row.kind == "spell" then
				for _, own in ipairs(OWN) do
					if type(t[own[1]]) == "table" and t[own[1]][row.key] then return own[2] end
				end
			elseif row.kind == "buff" then
				local mode = type(t.cooldownBuffMode) == "table" and t.cooldownBuffMode[row.key]
				return type(mode) == "string" and mode or nil
			end
		end
		-- (Spells and buffs with a setting of their own and no lines: rows too,
		-- when a bar has lines, so they keep beating them.)
		local hasBar, isRow = false, { spell = {}, buff = {} }
		for _, row in ipairs(rows) do
			hasBar = hasBar or row.kind == "group"
			if isRow[row.kind] then isRow[row.kind][row.key] = true end
		end
		if hasBar then
			local extra = {}
			for _, own in ipairs(OWN) do
				for key, on in pairs(type(t[own[1]]) == "table" and t[own[1]] or {}) do
					if on and not isRow.spell[key] then
						isRow.spell[key] = true
						extra[#extra + 1] = { kind = "spell", key = key, cells = "cooldownSpellCells", lines = {} }
					end
				end
			end
			for key, mode in pairs(type(t.cooldownBuffMode) == "table" and t.cooldownBuffMode or {}) do
				if mode and not isRow.buff[key] then
					isRow.buff[key] = true
					extra[#extra + 1] = { kind = "buff", key = key, cells = "cooldownBuffCells", lines = {} }
				end
			end
			table.sort(extra, function(a, c) return tostring(a.key) < tostring(c.key) end)
			for _, row in ipairs(extra) do rows[#rows + 1] = row end
		end
		local atoms = {}
		for _, place in ipairs(PLACES) do
			for _, combat in ipairs(COMBATS) do atoms[#atoms + 1] = { place = place, combat = combat } end
		end
		-- Every row's answer at one place and combat, with the rules in trueRules
		-- (a set, or nil: none) true.
		local function Answers(atom, trueRules)
			local values, bar = {}, false
			for r, row in ipairs(rows) do
				for _, line in ipairs(row.lines) do
					local fits
					if line.cql then
						fits = trueRules ~= nil and trueRules[line.cql] == true
					else
						fits = (line.place == "any" or line.place == atom.place)
							and (line.combat == "any" or line.combat == atom.combat)
					end
					if fits then
						values[r] = line.show
						break
					end
				end
				if row.kind == "group" and values[r] then bar = true end
			end
			if bar then
				for r, row in ipairs(rows) do
					if row.kind ~= "group" and values[r] == nil then values[r] = OwnOf(row) end
				end
			end
			return values
		end
		local function Sig(values)
			local parts, has = {}, false
			for r = 1, #rows do
				parts[r] = values[r] or "-"
				has = has or values[r] ~= nil
			end
			return table.concat(parts, "\1"), has
		end
		local groups, cells, dropped = {}, {}, 0
		local function Add(group, values)
			if #groups >= LIMIT then
				dropped = dropped + 1
				return
			end
			group.id, group.name = #groups + 1, ""
			groups[#groups + 1] = group
			for r, row in ipairs(rows) do
				local value = values[r]
				if value then
					cells[row.cells] = cells[row.cells] or {}
					cells[row.cells][row.key] = cells[row.cells][row.key] or {}
					cells[row.cells][row.key][group.id] = value
				end
			end
		end
		-- Atoms with the same answers together, in first-met order.
		local function Grouped(list)
			local bySig, order = {}, {}
			for _, each in ipairs(list) do
				local sig = Sig(each.values)
				if not bySig[sig] then
					bySig[sig] = { values = each.values, places = {}, count = 0 }
					order[#order + 1] = bySig[sig]
				end
				local entry = bySig[sig]
				entry.places[each.atom.place] = entry.places[each.atom.place] or {}
				entry.places[each.atom.place][each.atom.combat] = true
				entry.count = entry.count + 1
			end
			return order
		end
		local plain = {}
		for _, atom in ipairs(atoms) do
			local values = Answers(atom, nil)
			local sig, has = Sig(values)
			plain[#plain + 1] = { atom = atom, values = values, sig = sig, has = has }
		end
		-- The real rules, in first-met order: scenes where a rule changes an
		-- answer, each its rule and the places and combats it covers.
		local rules, seen = {}, {}
		for _, row in ipairs(rows) do
			for _, line in ipairs(row.lines) do
				if line.cql and not seen[line.cql] then
					seen[line.cql] = true
					rules[#rules + 1] = line.cql
				end
			end
		end
		-- (Exact takes a scene per set of answers: only one scene is in use at a
		-- time, so a rule's has every row's answer for that moment. While they
		-- all fit the grid; past that a rule gets one scene of its own, each
		-- row's answer there the one it has in most of the places it changes.)
		local plainScenes = 0
		do
			local list = {}
			for _, each in ipairs(plain) do
				if each.has then list[#list + 1] = each end
			end
			for _, entry in ipairs(Grouped(list)) do
				local both, onlyIn, onlyOut = false, false, false
				for _, combats in pairs(entry.places) do
					if combats["in"] and combats.out then both = true
					elseif combats["in"] then onlyIn = true
					else onlyOut = true end
				end
				plainScenes = plainScenes + (both and 1 or 0) + (onlyIn and 1 or 0) + (onlyOut and 1 or 0)
			end
		end
		-- Scenes for the rules, built as specs first (rule set, the atoms each
		-- covers, its answers) and added in the order the grid reads them.
		local specs = {}
		local function Covers(entry, atom)
			return entry.count >= #atoms or (entry.places[atom.place] and entry.places[atom.place][atom.combat]) or false
		end
		local function RuleText(text, entry)
			if entry.count >= #atoms then return text end
			local parts = {}
			for _, place in ipairs(PLACES) do
				local combats = entry.places[place]
				if combats and combats["in"] and combats.out then
					parts[#parts + 1] = "(" .. PlaceWords(place) .. ")"
				elseif combats then
					parts[#parts + 1] = "(" .. PlaceWords(place) .. " and "
						.. (combats["in"] and "not nocombat" or "nocombat") .. ")"
				end
			end
			return "(" .. text .. ") and (" .. table.concat(parts, " or ") .. ")"
		end
		local used = 0
		for index, rule in ipairs(rules) do
			local changed = {}
			for a, atom in ipairs(atoms) do
				local values = Answers(atom, { [rule] = true })
				if Sig(values) ~= plain[a].sig then changed[#changed + 1] = { atom = atom, values = values } end
			end
			local exact = Grouped(changed)
			if #exact > 1 and used + #exact + (#rules - index) + plainScenes > LIMIT then
				local values = {}
				for r = 1, #rows do
					local counts, best, most = {}, nil, 0
					for _, each in ipairs(changed) do
						local value = each.values[r]
						if value then
							counts[value] = (counts[value] or 0) + 1
							if counts[value] > most then best, most = value, counts[value] end
						end
					end
					if most * 2 >= #changed then values[r] = best end
				end
				exact = { { values = values, places = {}, count = #atoms } }
			end
			used = used + #exact
			for _, entry in ipairs(exact) do
				specs[#specs + 1] = { rules = { [rule] = true }, entry = entry, cql = RuleText(rule, entry) }
			end
		end
		-- Two or more rules true at once (a boss fight is a fight too): v2.1.23
		-- read each row's own first line that fits, but the grid uses only its
		-- first scene that fits, so a scene per set of rules goes first, with
		-- each row's answer for them all. Only where that set changes what the
		-- scenes after it would give; the smallest sets first while the grid
		-- has room. (Card audit 2026-11-23: one spell's "boss" rule lost to
		-- another's "combat", fix card 2026-11-23-cooldown-rules-overlap.md.)
		local combos = {}
		if #rules >= 2 and #rules <= 4 then
			for mask = 1, 2 ^ #rules - 1 do
				local list, set = {}, {}
				for i = 1, #rules do
					if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then
						list[#list + 1] = i
						set[rules[i]] = true
					end
				end
				if #list >= 2 then combos[#combos + 1] = { list = list, set = set } end
			end
			table.sort(combos, function(a, c)
				if #a.list ~= #c.list then return #a.list < #c.list end
				for i = 1, #a.list do
					if a.list[i] ~= c.list[i] then return a.list[i] < c.list[i] end
				end
				return false
			end)
		end
		-- What the scenes in `order` give at an atom with the rules in set true.
		local function FirstFit(order, a, set)
			for _, spec in ipairs(order) do
				local fits = true
				for rule in pairs(spec.rules) do fits = fits and set[rule] == true end
				if fits and Covers(spec.entry, atoms[a]) then return spec.entry.values end
			end
			return plain[a].values
		end
		local comboSpecs = {} -- (each set's, smallest first; added largest first)
		for _, combo in ipairs(combos) do
			-- (After it in the grid: the larger sets' (never all true here), the
			-- smaller ones' and the single rules'.)
			local after = {}
			for i = #comboSpecs, 1, -1 do after[#after + 1] = comboSpecs[i] end
			for _, spec in ipairs(specs) do after[#after + 1] = spec end
			local changed = {}
			for a, atom in ipairs(atoms) do
				local values = Answers(atom, combo.set)
				if Sig(values) ~= Sig(FirstFit(after, a, combo.set)) then
					changed[#changed + 1] = { atom = atom, values = values }
				end
			end
			local exact = Grouped(changed)
			if exact[1] and used + #exact + plainScenes <= LIMIT then
				used = used + #exact
				local words = {}
				for _, i in ipairs(combo.list) do words[#words + 1] = "(" .. rules[i] .. ")" end
				for _, entry in ipairs(exact) do
					comboSpecs[#comboSpecs + 1] = { rules = combo.set, entry = entry,
						cql = RuleText(table.concat(words, " and "), entry) }
				end
			elseif exact[1] then
				dropped = dropped + #exact
			end
		end
		for i = #comboSpecs, 1, -1 do Add({ cql = comboSpecs[i].cql }, comboSpecs[i].entry.values) end
		for _, spec in ipairs(specs) do Add({ cql = spec.cql }, spec.entry.values) end
		local withAnswers = {}
		for _, each in ipairs(plain) do
			if each.has then withAnswers[#withAnswers + 1] = each end
		end
		for _, entry in ipairs(Grouped(withAnswers)) do
			local both, onlyIn, onlyOut = {}, {}, {}
			for place, combats in pairs(entry.places) do
				if combats["in"] and combats.out then both[place] = true
				elseif combats["in"] then onlyIn[place] = true
				else onlyOut[place] = true end
			end
			local function Places(set)
				local all = true
				for _, place in ipairs(PLACES) do all = all and set[place] end
				if all then return { any = true } end
				return set
			end
			if next(both) then Add({ places = Places(both), combat = "any" }, entry.values) end
			if next(onlyIn) then Add({ places = Places(onlyIn), combat = "in" }, entry.values) end
			if next(onlyOut) then Add({ places = Places(onlyOut), combat = "out" }, entry.values) end
		end
		t.cooldownPlaceGroups = groups
		for name, rowCells in pairs(cells) do t[name] = rowCells end
		return dropped
	end
	-- (Shared strings and backups from before: Share.lua and Backups.lua call it too.)
end
STEPS[#STEPS + 1] = function()
	if ns.db.cooldownGridV1 then return end
	local dropped = ns.MigrateCooldownLines(ns.db)
	for _, saved in pairs(ns.db.profiles or {}) do
		if type(saved) == "table" then
			dropped = dropped + ns.MigrateCooldownLines(saved) + ns.MigrateCooldownLines(saved.settings)
		end
	end
	for _, point in pairs(ns.db.profileResetPoints or {}) do dropped = dropped + ns.MigrateCooldownLines(point) end
	-- (And the backups, a deleted profile's too: restored later, their lines
	-- were dropped as unknown.)
	for _, list in pairs(type(ns.db.profileBackups) == "table" and ns.db.profileBackups or {}) do
		for _, backup in pairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then dropped = dropped + ns.MigrateCooldownLines(backup.settings) end
		end
	end
	for _, gone in pairs(type(ns.db.deletedProfiles) == "table" and ns.db.deletedProfiles or {}) do
		for _, backup in pairs(type(gone) == "table" and type(gone.backups) == "table" and gone.backups or {}) do
			if type(backup) == "table" then dropped = dropped + ns.MigrateCooldownLines(backup.settings) end
		end
	end
	if dropped > 0 and ns.Print then
		ns.Print(("Cooldown Manager: your old lines needed more scenes than the page shows (%d); %d were left out."):format(
			9, dropped))
	end
	ns.db.cooldownGridV1 = true
end

-- Names over heads (Forever) sized on a new curve, measured off the game's
-- own names (2026-11-23, PlateParts' Look): a close and far size and
-- height saved for the old one goes, everywhere, so the new defaults hold.
-- (The boxes for them have been hidden since 2026-11-16. V2: the heights
-- too, measured in a second run; V3: the heights measured again, by the gap
-- over the unit's head.) Once.
STEPS[#STEPS + 1] = function()
	if ns.db.nameScaleV3 then return end
	local function Clear(store)
		if type(store) == "table" then
			store.plateNameCloseSize, store.plateNameFarSize = nil, nil
			store.plateNameCloseY, store.plateNameFarY = nil, nil
		end
	end
	Clear(ns.db)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do Clear(saved) end
	end
	ns.db.nameScaleV1, ns.db.nameScaleV2, ns.db.nameScaleV3 = nil, nil, true
end

-- Entering a PvP fight's card (Cards.lua, 2026-11-23) is on for a new
-- install, off for one that had Cinematic before: it'd change what their
-- fights show unasked. Their settings, saved profile copies and reset
-- points without it get it off. Once.
-- (db: the saved settings; the in-game test hands in pretend ones,
-- Dev/PvpCardTest.lua.)
function ns.PvpCardOffForOld(db)
	local function Off(store)
		if type(store) == "table" and store.cardCombatPvpOn == nil then store.cardCombatPvpOn = false end
	end
	Off(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do Off(saved) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.pvpCardOffV1 then return end
	if not ns.newInstall then ns.PvpCardOffForOld(ns.db) end
	ns.db.pvpCardOffV1 = true
end

-- The Quest progress card (CardMoments.lua, 2026-12-01) is on for a new
-- install and off for a player who had Cinematic before it: their settings
-- and their saved profile copies. Not their reset points (unlike the PvP
-- card's): a profile's Reset brings it on, as a new install has it (the
-- user, 2026-12-01). Once.
-- (db: the saved settings; Tools/offline/questprogress.lua hands in pretend ones.)
function ns.QuestProgressOffForOld(db)
	local function Off(store)
		if type(store) == "table" and store.cardQuestProgressOn == nil then store.cardQuestProgressOn = false end
	end
	Off(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do Off(saved) end
end
STEPS[#STEPS + 1] = function()
	if ns.db.questProgressOffV1 then return end
	if not ns.newInstall then ns.QuestProgressOffForOld(ns.db) end
	ns.db.questProgressOffV1 = true
end

-- The Error messages card (CardMoments.lua, 2026-12-07) the same way: on for a
-- new install, off for a player who had Cinematic before it (their settings
-- and saved profile copies), not their reset points, so a profile's Reset
-- brings it on (the user, 2026-12-07). Once.
-- (db: the saved settings; Tools/offline/errorcard.lua hands in pretend ones.)
function ns.ErrorCardOffForOld(db)
	local function Off(store)
		if type(store) == "table" and store.cardErrorOn == nil then store.cardErrorOn = false end
	end
	Off(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do Off(saved) end
end
STEPS[#STEPS + 1] = function()
	if ns.db.errorCardOffV1 then return end
	if not ns.newInstall then ns.ErrorCardOffForOld(ns.db) end
	ns.db.errorCardOffV1 = true
end

-- An objective done on the Quest progress card in the top bar's middle,
-- bigger (CardMoments.lua's cardQuestDoneCenter, 2026-12-09) the same way: a
-- new install and a profile's Reset get it, a player from before it keeps
-- the card where it was (their settings and saved profile copies, not their
-- reset points; the user, 2026-12-09). Once.
-- (db: the saved settings; Tools/offline/questprogress.lua hands in pretend ones.)
function ns.QuestDoneCenterOffForOld(db)
	local function Off(store)
		if type(store) == "table" and store.cardQuestDoneCenter == nil then store.cardQuestDoneCenter = false end
	end
	Off(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do Off(saved) end
end
STEPS[#STEPS + 1] = function()
	if ns.db.questDoneCenterOffV1 then return end
	if not ns.newInstall then ns.QuestDoneCenterOffForOld(ns.db) end
	ns.db.questDoneCenterOffV1 = true
end

-- The minimap's look moved off Interface Recolor onto a Minimap page of its
-- own (Style/MinimapStyle.lua, 2026-11-23), its switch minimapStyle: off for
-- anyone whose Interface Recolor was off, so their minimap stays the game's.
-- Their settings, saved profile copies and reset points. Once.
-- (db: the saved settings; Tools/offline/squaremap.lua hands in pretend ones.)
function ns.MinimapPageFromRecolor(db)
	local function Follow(store)
		if type(store) == "table" and store.minimapStyle == nil and store.irStyle == false then
			store.minimapStyle = false
		end
	end
	Follow(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do Follow(saved) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.minimapPageV1 then return end
	ns.MinimapPageFromRecolor(ns.db)
	ns.db.minimapPageV1 = true
end
-- The haze: one strength for every camera, 0-100% (2026-11-23, the user:
-- "haze seems to be doing nothing", "a scale from 0-100"). Haze strength was
-- a 0-200% scale on each camera mode's own Edge haze (2.5% by default, the
-- haze hardly seen at any setting). Here and in every saved profile and
-- reset point the modes' own strengths go, and Haze strength becomes:
-- - at the old defaults (Haze strength 100%, each mode's 2.5%, Walk and Run
--   0): the new default, 0 (no haze);
-- - a haze you'd picked yourself kept (the user, 2026-11-23: "keep
--   hand-picked haze"): the strongest haze you saw, old mode strength times
--   old scale (each mode's, a Haze strength of your own times every mode's;
--   at most 100%). A strength you'd lowered to Off stays Off. Once.
-- (Before it, the dev copy's dofStrengthV1 raised the modes' 2.5% to 15%,
-- never in a release: 15% there is that default too, devRaised.)
ns.OLD_DOF_MODE_KEYS = { "dofIdle", "dofCozy", "dofVista", "dofFish", "dofFlight", "dofWalk", "dofRun" }
-- (v2.1.27's defaults: Core.lua then.)
local OLD_DOF_MODE_DEFAULT = { dofIdle = 0.025, dofCozy = 0.025, dofVista = 0.025, dofFish = 0.025,
	dofFlight = 0.025, dofWalk = 0, dofRun = 0 }
local function Same(a, b) return math.abs(a - b) < 1e-6 end
function ns.HazeToOneStrength(t, devRaised)
	if type(t) ~= "table" then return end
	local scale = tonumber(t.dofScale)
	local scalePicked = scale ~= nil and not Same(scale, 1)
	local strongest
	for _, key in ipairs(ns.OLD_DOF_MODE_KEYS) do
		local old, value = OLD_DOF_MODE_DEFAULT[key], tonumber(t[key])
		local picked = value ~= nil and not Same(value, old)
			and not (devRaised and old > 0 and Same(value, 0.15))
		if picked or scalePicked then
			local seen = (value or old) * (scale or 1)
			if not strongest or seen > strongest then strongest = seen end
		end
		t[key] = nil
	end
	-- (Set, not nil, as the live settings aren't filled again.)
	t.dofScale = strongest and math.max(0, math.min(1, strongest)) or ns.DEFAULTS.dofScale
end
STEPS[#STEPS + 1] = function()
	if ns.db.dofScaleV2 then return end
	local devRaised = ns.db.dofStrengthV1 and true or false
	ns.HazeToOneStrength(ns.db, devRaised)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do ns.HazeToOneStrength(saved, devRaised) end
	end
	ns.db.dofScaleV2 = true
end
-- The vignette off everywhere, once (2026-11-23): Core's Step dropped its
-- wanted from 2026-10-13, so it never showed whatever was set; with that
-- fixed it would have come in for every profile with Visual Effects on (and
-- outside CineMode on Balanced, Cinema and Shoulder Cam). Off here and in
-- every saved profile and reset point: its switch, its row's Always and any
-- other column's tick or rule. Its strength is kept for when you turn it on.
function ns.VignetteOff(t)
	if type(t) ~= "table" then return end
	t.vignette, t.vignetteAlways = false, false
	for list in pairs(ns.LIST_DEFAULTS or {}) do
		if type(t[list]) == "table" then t[list]["effect:vignette"] = nil end
	end
	if type(t.frameRules) == "table" then t.frameRules["effect:vignette"] = nil end
end
STEPS[#STEPS + 1] = function()
	if ns.db.vignetteOffV1 then return end
	ns.VignetteOff(ns.db)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do ns.VignetteOff(saved) end
	end
	ns.db.vignetteOffV1 = true
end
-- The Color tint (2026-12-18): a fixed look saved as the tint's main look
-- (Warm, Cool, Night, Dusk, Sepia, Dreamy, Custom, a tint of yours) moves to
-- the Color tint (Screen Effects) and the main look is None, so the picture
-- is the one it was: that look alone, at the same strength. tintStyle off
-- showed the default look whatever was saved (Tint.lua's Look), so there the
-- look is only kept, switched off, not laid over it; the main look is the
-- time of day alone (the Zones switch is only the zone moods now). Here, in every saved
-- profile and reset point.
local LIVING_TINT_LOOKS = { zonetime = true, timeofday = true, zone = true, none = true }
function ns.TintColorFromPreset(t)
	if type(t) ~= "table" then return end
	local look = t.tintPreset
	if type(look) ~= "string" or LIVING_TINT_LOOKS[look] then return end
	t.tintColor = look
	t.tintColorOn = t.tintStyle ~= false
	t.tintColorStrength = t.tintStrength or 1
	-- (Zones off: the time of day stays, as the Zones switch is only the zone moods now, 2026-12-18.)
	t.tintPreset = t.tintStyle == false and "timeofday" or "none"
end
STEPS[#STEPS + 1] = function()
	if ns.db.tintColorMovedV1 then return end
	ns.TintColorFromPreset(ns.db)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do ns.TintColorFromPreset(saved) end
	end
	ns.db.tintColorMovedV1 = true
end
-- The Night phase's strength starts at 40% now (the user 2026-12-18), was 65% built in (nothing saved). An existing
-- player's live settings, saved profiles and reset points with no Night strength of their own get 0.65 written, so
-- the screen is drawn the same; a new install, and a reset, get the new 40%. Once.
function ns.NightKeepForOld(t)
	if type(t) ~= "table" then return end
	if type(t.timePhaseStrength) ~= "table" then t.timePhaseStrength = {} end
	if t.timePhaseStrength.Night == nil then t.timePhaseStrength.Night = 0.65 end
end
STEPS[#STEPS + 1] = function()
	if ns.db.nightStrengthKeepV1 then return end
	if not ns.newInstall then
		ns.NightKeepForOld(ns.db)
		for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
			for _, saved in pairs(type(list) == "table" and list or {}) do ns.NightKeepForOld(saved) end
		end
	end
	ns.db.nightStrengthKeepV1 = true
end
-- The Glow's and Haze's Show in rows (2026-11-23): their rules to start with
-- (Core.lua's RULE_DEFAULTS: in an inn, the camera modes), but nowhere where
-- the glow or haze was off (their sliders' Off then): the rule cleared ("",
-- so the default isn't put back) and Always off, here and in every saved
-- profile and reset point. Once.
function ns.EffectRowsFromSwitches(t)
	if type(t) ~= "table" then return end
	for switch, row in pairs({ innGlow = "inn", depthOfField = "haze" }) do
		if t[switch] == false then
			t[row .. "Always"] = false
			if type(t.frameRules) ~= "table" then t.frameRules = {} end
			t.frameRules["effect:" .. row] = ""
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.effectRowsV1 then return end
	ns.EffectRowsFromSwitches(ns.db)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do ns.EffectRowsFromSwitches(saved) end
	end
	ns.db.effectRowsV1 = true
end
-- View distance in bad weather off, once (2026-11-23, the user: "I don't want
-- to mess with anyone's graphics settings by default"): Cinema and Shoulder
-- Cam set it to 100%, and no profile does now. Where it's still the 100% they
-- gave it, here and in every saved profile and reset point, it goes to 0;
-- another value (picked by hand) stays. (Graphics.lua puts the view
-- distance back on its next look.)
function ns.RainViewOff(t)
	if type(t) == "table" and tonumber(t.rainViewScale) == 1 then t.rainViewScale = 0 end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rainViewOffV1 then return end
	ns.RainViewOff(ns.db)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do ns.RainViewOff(saved) end
	end
	ns.db.rainViewOffV1 = true
end
-- The New zone card off, once (2026-11-23): it was on to start with, so a
-- whole new zone (Dun Morogh) got the big headline card where the user
-- wanted Discovered's small one. Off here and in every saved profile and
-- reset point; tick it again and it stays (a plain key: no Visions code).
function ns.NewZoneCardOff(t)
	if type(t) == "table" and t.cardNewZoneOn ~= nil then t.cardNewZoneOn = false end
end
STEPS[#STEPS + 1] = function()
	if ns.db.newZoneOffV1 then return end
	-- (A new install starts with New zone on since 2026-12-10: nothing to turn off.)
	if ns.newInstall then ns.db.newZoneOffV1 = true return end
	ns.NewZoneCardOff(ns.db)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do ns.NewZoneCardOff(saved) end
	end
	ns.db.newZoneOffV1 = true
end
-- Rules' "npc" means any NPC targeted now (2026-11-24); what it meant before,
-- an NPC's or a service window open, is "interacting". So a rule written
-- before says interacting, doing what it did. Every place a rule is kept:
-- the rows' (frameRules), the triggers' conditions (cameraRows <id>.cond),
-- the Cooldown Manager's groups (cql) and the combat sound lists
-- ("edge#rule#sounds;..."). Once, in every profile and reset point.
local NPC_WORD = "%f[%w_][Nn][Pp][Cc]%f[^%w_]"
local function NpcToInteracting(text)
	return (text:gsub(NPC_WORD, "interacting"))
end
-- (One rule's text: a shared camera trigger's condition, Camera/Shots.lua.)
function ns.NpcWordToInteracting(text)
	return type(text) == "string" and NpcToInteracting(text) or text
end
function ns.NpcRuleToInteracting(t)
	if type(t) ~= "table" then return end
	if type(t.frameRules) == "table" then
		for key, text in pairs(t.frameRules) do
			if type(text) == "string" then t.frameRules[key] = NpcToInteracting(text) end
		end
	end
	if type(t.cameraRows) == "table" then
		for key, text in pairs(t.cameraRows) do
			if type(key) == "string" and key:find("%.cond$") and type(text) == "string" then
				t.cameraRows[key] = NpcToInteracting(text)
			end
		end
	end
	if type(t.cooldownPlaceGroups) == "table" then
		for _, group in pairs(t.cooldownPlaceGroups) do
			if type(group) == "table" and type(group.cql) == "string" then group.cql = NpcToInteracting(group.cql) end
		end
	end
	for key, text in pairs(t) do
		if type(text) == "string" and text:find("^%a+#[^#]*#") then t[key] = NpcToInteracting(text) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.ruleNpcInteractingV1 then return end
	ns.NpcRuleToInteracting(ns.db)
	for _, list in ipairs({ ns.db.profiles or false, ns.db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			ns.NpcRuleToInteracting(saved)
			if type(saved) == "table" then ns.NpcRuleToInteracting(saved.settings) end
		end
	end
	-- (And the backups, a deleted profile's too: all from before, restored
	-- later their npc would mean a targeted NPC. Release review, 2026-11-24.
	-- Shared strings from before: Share.lua and Camera/Shots.lua.)
	for _, list in pairs(type(ns.db.profileBackups) == "table" and ns.db.profileBackups or {}) do
		for _, backup in pairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.NpcRuleToInteracting(backup.settings) end
		end
	end
	for _, gone in pairs(type(ns.db.deletedProfiles) == "table" and ns.db.deletedProfiles or {}) do
		for _, backup in pairs(type(gone) == "table" and type(gone.backups) == "table" and gone.backups or {}) do
			if type(backup) == "table" then ns.NpcRuleToInteracting(backup.settings) end
		end
	end
	ns.db.ruleNpcInteractingV1 = true
end

-- The Nameplates page's Enemies within (NearbyEnemies, 2026-11-25): Always
-- to start for fresh installs and Reset, so enemy plates near you show in
-- CineMode. Setups from before keep plates as they had them: its Always off,
-- in the settings, saved profiles and reset points. Once.
-- (db: the saved settings; Tools/offline/migrate-test.lua hands in old ones.)
function ns.NearbyEnemiesOffForOld(db)
	local function Off(store)
		if type(store) == "table" and store.plateAlwaysNearbyEnemies == nil then store.plateAlwaysNearbyEnemies = false end
	end
	Off(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Off(saved)
			if type(saved) == "table" then Off(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.nearbyEnemiesOffV1 then return end
	if not ns.newInstall then ns.NearbyEnemiesOffForOld(ns.db) end
	ns.db.nearbyEnemiesOffV1 = true
end

-- Heal Vision's Debuffs: Show while hidden (healVisionKeepAuras,
-- HealVisionFrames.lua's KeepAuras, 2026-11-25): on to start for fresh
-- installs and Reset. Setups from before keep their frames fading as they
-- did: off, in the settings, saved profiles and reset points, and each role
-- tab's own copy (healVisionKeepAuras_<ROLE>: its default is on too). Once.
-- (db: the saved settings; Tools/offline/keepaurasupdate.lua hands in old ones.)
function ns.KeepAurasOffForOld(db)
	local function Off(store)
		if type(store) ~= "table" then return end
		for _, key in ipairs({ "healVisionKeepAuras", "healVisionKeepAuras_TANK", "healVisionKeepAuras_HEALER",
			"healVisionKeepAuras_DAMAGER" }) do
			if store[key] == nil then store[key] = false end
		end
	end
	Off(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Off(saved)
			if type(saved) == "table" then Off(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.keepAurasOffV1 then return end
	if not ns.newInstall then ns.KeepAurasOffForOld(ns.db) end
	ns.db.keepAurasOffV1 = true
end
-- Enable Visions a master (2026-11-25, the user: "Make Visions a master"): it
-- was a cascade that switched every Vision page off as it went off, noting
-- the ones that were on (hubKept.Visions) to switch back on with it. Those
-- page switches back on now, once: Enable Visions, still off, keeps them from
-- running, and turning it on brings back the same Visions it did. (Data only:
-- runs with Visions left out too.) Audit 2026-11-25.
STEPS[#STEPS + 1] = function()
	local db = ns.db
	-- (V3: V1 and V2 are step 14's, from Enable Visions' first two shapes.)
	if db.visionsMasterV3 then return end
	db.visionsMasterV3 = true
	local kept = type(db.hubKept) == "table" and db.hubKept.Visions
	if type(kept) == "table" then
		for key, on in pairs(kept) do
			if on and type(key) == "string" then db[key] = true end
		end
		db.hubKept.Visions = nil
		if next(db.hubKept) == nil then db.hubKept = nil end
	end
end

-- Smart rows' looks follow Default setting by setting (the mock, 2026-11-25: "can i
-- change just the name's color?"): a row's own Look settings count whatever its Plate
-- color, not only while it's Custom (PlateRowLook.lua's Own). A row that wasn't Custom
-- had its Look settings unused: cleared now, so no plate changes. Audit 2026-11-25.
-- (2026-11-26: a row's settings, its Plate color too, come from its parent where it has
-- none (npcEnemy2 -> npcEnemy -> npc: PlateParts' OwnSetting), so each row's look is
-- worked out through that chain, as it showed, before anything is cleared; then a row
-- whose look would now come from its parent's (a copy not Custom under a Custom row, a
-- Custom row under one cleared) gets the values that keep it as it was: the default's
-- for one that wasn't Custom. Fix card Tools/audits/2026-11-26-row-look-follows.md.)
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.rowLookFollowsV1 then return end
	db.rowLookFollowsV1 = true
	local keys = ns.PLATE_LOOK_KEYS or { "LookTexture", "LookBorder", "LookBorderSize", "LookBorderR", "LookBorderG",
		"LookBorderB", "LookFont", "LookTextSize", "LookOutline", "LookShadow", "LookLevel", "LookGradient", "LookGradR",
		"LookGradG", "LookGradB" }
	-- (Each key's "the Default row's" value: PlateRowLook.lua's DEFAULT_VALUE.)
	local plain = ns.PLATE_LOOK_DEFAULTS or { LookTexture = "default", LookBorder = "default", LookFont = "default",
		LookTextSize = 1, LookOutline = -1, LookShadow = "default", LookLevel = "default", LookBorderSize = 1,
		LookBorderR = 0, LookBorderG = 0, LookBorderB = 0, LookGradient = "default", LookGradR = 0.1, LookGradG = 0.1,
		LookGradB = 0.1 }
	local function MarkKey(kind, key) return kind == "target" and "targetArrow" .. key or kind .. "Mark" .. key end
	-- (PlateParts' MarkParent: without its number, then its Distance, then its Who.)
	local function Parent(kind)
		local base, reaction, copy, distance = ns.MarkRowBase(kind)
		if copy then return base .. (reaction or "") .. (distance or "") end
		if distance then return base .. (reaction or "") end
		return reaction and base or nil
	end
	-- (PlateParts' OwnSetting, on a store: the row's, else its parent's, up the chain.)
	local function Chain(store, kind, key)
		for _ = 1, 8 do
			if not kind then return nil end
			local value = store[MarkKey(kind, key)]
			if value == nil then value = DEFAULTS[MarkKey(kind, key)] end
			if value ~= nil then return value end
			kind = Parent(kind)
		end
	end
	-- (PlateRowLook.lua's Own: nil = the Default row's. custom: as it was till now, only
	-- while the row's Plate color is Custom.)
	local function Shown(store, kind, key, onlyCustom)
		if ns.MarkRowBase(kind) == "aggro" and Chain(store, kind, "AlsoSame") then return nil end
		if onlyCustom and Chain(store, kind, "PlateColor") ~= "custom" then return nil end
		local value = Chain(store, kind, key)
		if value == nil or value == plain[key] then return nil end
		return value
	end
	local function Depth(kind)
		local n = 0
		kind = Parent(kind)
		while kind and n < 8 do n, kind = n + 1, Parent(kind) end
		return n
	end
	local function Clear(store)
		if type(store) ~= "table" then return end
		local order = type(store.markOrder) == "string" and store.markOrder or DEFAULTS.markOrder or ""
		local ids, seen, was, custom = {}, {}, {}, {}
		for id in order:gmatch("[^,]+") do
			if id ~= "others" and not seen[id] then
				seen[id] = true
				ids[#ids + 1] = id
				custom[id] = Chain(store, id, "PlateColor") == "custom"
				was[id] = {}
				for _, key in ipairs(keys) do was[id][key] = Shown(store, id, key, true) end
			end
		end
		-- (Not Custom: its own were unused.)
		for _, id in ipairs(ids) do
			if not custom[id] then
				for _, key in ipairs(keys) do store[MarkKey(id, key)] = nil end
			end
		end
		-- (Parents first: a row's chain then reads its parent as it ends up.)
		table.sort(ids, function(a, b)
			local da, dbb = Depth(a), Depth(b)
			if da ~= dbb then return da < dbb end
			return a < b
		end)
		for _, id in ipairs(ids) do
			for _, key in ipairs(keys) do
				local want = was[id][key]
				if Shown(store, id, key) ~= want then
					if want == nil then want = plain[key] end
					store[MarkKey(id, key)] = want
				end
			end
		end
	end
	Clear(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Clear(saved)
		if type(saved) == "table" then Clear(saved.settings) end
	end
end

-- The nameplates' cast bars follow Default setting by setting (the user 2026-11-26: Look from
-- "locks everything"): a setting of theirs counts only where it's set (PlateCastStyle.lua's
-- View), so their copies, filled at every login with Default's defaults, are cleared where they
-- weren't their own (plateCastOwn_PLATE off: they looked as Default anyway, so no plate changes).
-- The Unit frames' game look (plateCastGameAs_PLATE) has no place now: off, Default's look.
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.castPlateFollowsV1 then return end
	db.castPlateFollowsV1 = true
	local function Clear(store)
		if type(store) ~= "table" then return end
		if not store.plateCastOwn_PLATE then
			local drop = {}
			for key in pairs(store) do
				if type(key) == "string" and key:match("^plateCast.+_PLATE$") and key ~= "plateCastOwn_PLATE"
					and key ~= "plateCastGameAs_PLATE" then
					drop[#drop + 1] = key
				end
			end
			for _, key in ipairs(drop) do store[key] = nil end
		end
		store.plateCastGameAs_PLATE = nil
	end
	Clear(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Clear(saved)
		if type(saved) == "table" then Clear(saved.settings) end
	end
end

-- DaylightUI's Loot roll window row on Addon Conflicts (Support/DaylightUI.lua, 3da7a12):
-- unpicked, its window plays and Roll Vision's stands aside at rolls. Setups from before
-- keep Roll Vision's window: the row starts at Ours (db.conflictPicks, the account's),
-- unless a pick is there already. Fresh installs and Reset get the row's default. Once.
-- (2026-11-26: Tools/offline/dlrollsmatrix.lua, fix card 2026-11-26-daylight-rolls-update.md.)
function ns.DaylightRollsOursForOld(db)
	if type(db.conflictPicks) ~= "table" then db.conflictPicks = {} end
	if db.conflictPicks["DaylightUI:rolls"] == nil then db.conflictPicks["DaylightUI:rolls"] = "ours" end
end
-- (2026-11-29: the row shipped in v2.1.35 and v2.1.36 with Theirs as its default, so
-- setups that ran either already have DaylightUI's window: kept. Told apart by
-- nearbyEnemiesOffV1, a mark v2.1.35 first saved, as read before this load's steps
-- (ranSinceRollsRow, ns.RunMigrations). Fix card 2026-11-29-daylight-rolls-since.md.)
local ranSinceRollsRow
STEPS[#STEPS + 1] = function()
	if ns.db.daylightRollsOursV1 then return end
	if not ns.newInstall and not ranSinceRollsRow then ns.DaylightRollsOursForOld(ns.db) end
	ns.db.daylightRollsOursV1 = true
end

-- Chat's Hide your messages (chatHideOwn, 2026-11-30, the user: "disable this
-- by default for chat, existing users dont get changed"): off to start for
-- fresh installs and Reset. Setups from before keep it as they had it: on,
-- in the settings, saved profiles and reset points, unless set already. Once.
-- (db: the saved settings; Tools/offline/hideownupdate.lua hands in old ones.)
function ns.HideOwnOnForOld(db)
	local function On(store)
		if type(store) == "table" and store.chatHideOwn == nil then store.chatHideOwn = true end
	end
	On(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			On(saved)
			if type(saved) == "table" then On(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.hideOwnOnV1 then return end
	if not ns.newInstall then ns.HideOwnOnForOld(ns.db) end
	ns.db.hideOwnOnV1 = true
end

-- Nearby Dots' Only nodes you can gather (minimapDotGatherOnly, 2026-11-30):
-- on to start for fresh installs; off for setups from before, so a dot that
-- brought their minimap up still does (the release review, the user: "Off for
-- existing players"). Its skill numbers aren't checked in game yet. In the
-- settings, saved profiles and reset points, unless set already. Once.
function ns.DotGatherOffForOld(db)
	local function Off(store)
		if type(store) == "table" and store.minimapDotGatherOnly == nil then store.minimapDotGatherOnly = false end
	end
	Off(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Off(saved)
			if type(saved) == "table" then Off(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.dotGatherOffV1 then return end
	if not ns.newInstall then ns.DotGatherOffForOld(ns.db) end
	ns.db.dotGatherOffV1 = true
end

-- Ping the dot it finds: once a box (minimapNodePing), now which kinds of dot
-- get the ping (minimapDotPing, 2026-12-01). Unticked: none ticked. In the
-- settings, saved profiles and reset points, unless set already. Once. (The
-- Mark where it is step at the top still reads minimapNodePing: it's left.)
function ns.DotPingFromBox(db)
	local function Move(store)
		if type(store) == "table" and store.minimapNodePing == false and store.minimapDotPing == nil then
			store.minimapDotPing = ""
		end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.dotPingKindsV1 then return end
	if not ns.newInstall then ns.DotPingFromBox(ns.db) end
	ns.db.dotPingKindsV1 = true
end

-- Not on flight paths (minimapHideOnTaxi) went, 2026-12-01: the Reveal tab's
-- Reveal row ("not taxi" to start, Core.lua's RULE_DEFAULTS) and Keep open's
-- Tracking row (its rule, "... and not taxi") do it now. Unticked before:
-- the Reveal row's rule cleared (its ticks: everywhere) and the Tracking
-- row's ticks kept. Ticked or never set (it was on): the Tracking row's
-- ticks made a rule with "and not taxi", unless it had a rule already (its
-- ticks as the Edit button words them, GridRows.lua). Runs before the rows'
-- default rules are filled in (Core.lua: EnsureTables after the migrations).
-- In the settings, saved profiles and reset points. Once.
local TRACK_WORDS = { { "combatShow", "combat" }, { "enemyShow", "enemy" }, { "friendlyShow", "friendly" },
	{ "bgShow", "bg" }, { "worldShow", "world" }, { "cityShow", "city" }, { "groupShow", "group" },
	{ "instanceShow", "instance" } }
function ns.RevealRowFromTaxiBox(db)
	local track, reveal = ns.MINIMAP_TRACKING_ROW, ns.MINIMAP_REVEAL_ROW
	local function Rules(store)
		if type(store.frameRules) ~= "table" then store.frameRules = {} end
		return store.frameRules
	end
	local function Move(store)
		if type(store) ~= "table" then return end
		local had = type(store.frameRules) == "table" and store.frameRules[track] ~= nil
		if store.minimapHideOnTaxi == false then
			local rules = Rules(store)
			if rules[reveal] == nil then rules[reveal] = "" end
			if rules[track] == nil then rules[track] = "" end
		elseif not had then
			local words = {}
			for _, each in ipairs(TRACK_WORDS) do
				local list = type(store[each[1]]) == "table" and store[each[1]] or nil
				local on = list and list[track]
				if on == nil then on = ns.LIST_DEFAULTS[each[1]][track] end
				if on then words[#words + 1] = each[2] end
			end
			-- (A sparse copy, nothing of its own: the default rule is the same.)
			local ownTicks = false
			for _, each in ipairs(TRACK_WORDS) do
				if type(store[each[1]]) == "table" and store[each[1]][track] ~= nil then ownTicks = true end
			end
			if ownTicks or store == db then
				Rules(store)[track] = #words > 0 and ("(" .. table.concat(words, " or ") .. ") and not taxi") or ""
			end
		end
		store.minimapHideOnTaxi = nil
		store.minimapPingTime = nil -- (its slider went too: 30 s now)
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.minimapRevealRowV1 then return end
	if not ns.newInstall then ns.RevealRowFromTaxiBox(ns.db) end
	ns.db.minimapRevealRowV1 = true
end

-- Range Vision's Under you spot (rangeHintX/Y) starts where you stand since
-- 2026-12-02 (0.5, 0.40, over the cast bar; Visions/RangeHint.lua). A spot
-- saved at an old first one (0.5, 0.19, or 0.33 for a day, on the cast bar:
-- Edit Mode's right-click saved it, and V1 of this step moved 0.19 to 0.33)
-- moves there too: in the settings and the saved profile copies. A spot of
-- your own stays. Once.
-- (db: the saved settings; Tools/offline/rangehint.lua hands in pretend ones.)
function ns.RangeHintSpotToYou(db)
	local function Move(store)
		if type(store) == "table" and store.rangeHintX == 0.5
			and (store.rangeHintY == 0.19 or store.rangeHintY == 0.33) then
			store.rangeHintY = 0.40
		end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeHintSpotYouV2 then return end
	if not ns.newInstall then ns.RangeHintSpotToYou(ns.db) end
	ns.db.rangeHintSpotYouV1 = nil
	ns.db.rangeHintSpotYouV2 = true
end

-- Range Vision's chevron has no words by default since 2026-12-03 (the user:
-- "make the default chevron not have the text"; Shows: None, Visions/
-- RangeHint.lua). Shows saved on the old default (Spell name) goes back to
-- the default: in the settings and the saved profile copies. Once.
-- (From before its first release, v2.1.56: no player had picked Spell name.)
-- (db: the saved settings; Tools/offline/rangehint.lua hands in pretend ones.)
function ns.RangeHintTextToNone(db)
	local function Clear(store)
		if type(store) == "table" and store.rangeHintText == "spell" then store.rangeHintText = nil end
	end
	Clear(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Clear(saved)
			if type(saved) == "table" then Clear(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeHintTextNoneV1 then return end
	if not ns.newInstall then ns.RangeHintTextToNone(ns.db) end
	ns.db.rangeHintTextNoneV1 = true
end

-- Range Vision's click look is two ticks since 2026-12-03, Click ring and
-- Line (the user: "some people just wanting a click but not maybe a line").
-- Click line on before (the ring and the line): the ring on too, so nobody's
-- screen changes. In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangelooks.lua hands in pretend ones.)
function ns.RangeClickRingFromLine(db)
	local function Copy(store)
		if type(store) == "table" and store.rangeLookClickLine == true and store.rangeLookClickRing == nil then
			store.rangeLookClickRing = true
		end
	end
	Copy(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Copy(saved)
			if type(saved) == "table" then Copy(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeClickRingV1 then return end
	if not ns.newInstall then ns.RangeClickRingFromLine(ns.db) end
	ns.db.rangeClickRingV1 = true
end

-- Range Vision's mark is 150% by default since 2026-12-03 (its two-layer art
-- was lost at 24 px, run q57bb). A saved 100%, the old default, goes to 150%
-- (the user: "Yes, add it"); any other size saved stays. In the settings and
-- the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangehintstyle.lua hands in pretend ones.)
function ns.RangeMarkScaleUp(db)
	local function Up(store)
		if type(store) == "table" and tonumber(store.rangeHintScale) == 1 then store.rangeHintScale = 1.5 end
	end
	Up(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Up(saved)
			if type(saved) == "table" then Up(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeMarkScaleV1 then return end
	if not ns.newInstall then ns.RangeMarkScaleUp(ns.db) end
	ns.db.rangeMarkScaleV1 = true
end

-- Range Vision's spell icon is its own Under you choice since 2026-12-03
-- (the user: "split mark and spell into 2 different options"); it was the
-- mark's Shape. A saved Spell icon shape: the mark's shape back to its
-- default, and Under you on Spell icon where it showed the mark (a trail or
-- None picked stays). In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangelooks.lua hands in pretend ones.)
function ns.RangeSpellIconSplit(db)
	local function Split(store)
		if type(store) ~= "table" or store.rangeHintShape ~= "icon" then return end
		store.rangeHintShape = nil
		if store.rangeLookYou == nil or store.rangeLookYou == "chevron" then store.rangeLookYou = "spell" end
	end
	Split(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Split(saved)
			if type(saved) == "table" then Split(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeSpellIconV1 then return end
	if not ns.newInstall then ns.RangeSpellIconSplit(ns.db) end
	ns.db.rangeSpellIconV1 = true
end

-- Range Vision's Click ring has its own style since 2026-12-03 (the user:
-- "didnt we separate?"); it took the line's (rangeLookClick*). A line style
-- saved before: the ring's the same, so nobody's ring changes. Its time,
-- half the line's Speed, is its Length now. A ring style already saved
-- stays. In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangelooks.lua hands in pretend ones.)
function ns.RangeClickRingStyle(db)
	local RING_FROM_LINE = { "Own", "R", "G", "B", "Alpha", "Size", "InR", "InG", "InB" }
	local function Copy(store)
		if type(store) ~= "table" then return end
		for _, field in ipairs(RING_FROM_LINE) do
			local line, ring = "rangeLookClick" .. field, "rangeLookClickRing" .. field
			if store[line] ~= nil and store[ring] == nil then store[ring] = store[line] end
		end
		local speed = tonumber(store.rangeLookClickSpeed)
		if speed and store.rangeLookClickRingLength == nil then store.rangeLookClickRingLength = speed * 0.5 end
	end
	Copy(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Copy(saved)
			if type(saved) == "table" then Copy(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeClickRingStyleV1 then return end
	if not ns.newInstall then ns.RangeClickRingStyle(ns.db) end
	ns.db.rangeClickRingStyleV1 = true
end

-- Range Vision's Nameplate tab keeps only Lock-on brackets since 2026-12-03
-- (the user: "D is the only nameplate feature I like ... keep the corner
-- option and remove the rest"): hanging dots, dotted underline, name warms
-- up, dim the nameplate and the nameplate's ripple are gone. A saved pick of
-- one of the four: brackets (a nameplate look stays on); the ripple's tick:
-- cleared. In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangelooks.lua hands in pretend ones.)
local GONE_PLATE_LOOKS = { dots = true, underline = true, name = true, dim = true }
function ns.RangePlateLooksTrim(db)
	local function Trim(store)
		if type(store) ~= "table" then return end
		if GONE_PLATE_LOOKS[store.rangeLookPlate] then store.rangeLookPlate = "brackets" end
		store.rangeLookRippleMob = nil
	end
	Trim(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Trim(saved)
			if type(saved) == "table" then Trim(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangePlateLooksTrimV1 then return end
	if not ns.newInstall then ns.RangePlateLooksTrim(ns.db) end
	ns.db.rangePlateLooksTrimV1 = true
end

-- Range Vision's looks trimmed 2026-12-05 (the user's notes): Under you loses
-- Mark ("if a player wants they can use trail of chevron and style it to have
-- 1") and Arc of dots, and Ripple is one of its choices (it was a tick of its
-- own); Screen edge keeps Letterbox squeeze and one new look, Vignette (Warm
-- edge, Focus pull, Top edge and One edge flash gone); Click's line is a list
-- (None, Tracer, Bolt, Lightning) in place of its tick and its Shape. Saved:
-- Mark is Trail of chevrons (its Most marks started at 1 then, 3 since 2026-12-12), Arc of dots Trail of
-- dots, the ripple's tick on with None or the Mark under you Ripple, a gone edge
-- look Vignette, the line's tick on its shape (Streak and Comet: Tracer). The
-- gone looks' own style keys: cleared. In the settings and the saved profile
-- copies. Once.
-- (db: the saved settings; Tools/offline/rangelooks.lua hands in pretend ones.)
local GONE_EDGE_LOOKS = { warm = true, haze = true, top = true }
local GONE_STYLE_PREFIXES = { "rangeLookWarm", "rangeLookHaze", "rangeLookTop", "rangeLookFlash" }
local LINE_SHAPES = { tracer = "tracer", bolt = "bolt", lightning = "lightning" }
function ns.RangeLooksTrim(db)
	local function Trim(store)
		if type(store) ~= "table" then return end
		-- (The ripple ticked with None or the Mark under you (picked, or as it
		-- started: nil): Ripple, what was ticked on purpose; a trail, the
		-- spell icon or the reticle picked stays.)
		local you = store.rangeLookYou
		if store.rangeLookRippleYou == true and (you == nil or you == "none" or you == "chevron") then
			store.rangeLookYou = "ripple"
		end
		if store.rangeLookYou == "chevron" then store.rangeLookYou = "trail:chevrons" end
		if store.rangeLookYou == "trail:arc" then store.rangeLookYou = "trail:dots" end
		store.rangeLookRippleYou = nil
		if GONE_EDGE_LOOKS[store.rangeLookEdge] then store.rangeLookEdge = "vignette" end
		store.rangeLookEdgeFlash = nil
		if store.rangeLookClickLine == true and store.rangeLookClick == nil then
			store.rangeLookClick = LINE_SHAPES[store.rangeLookClickShape] or "tracer"
		end
		store.rangeLookClickLine, store.rangeLookClickShape, store.rangeLookTrailArcWidth = nil, nil, nil
		local gone
		for key in pairs(store) do
			if type(key) == "string" and key:sub(1, 9) == "rangeLook" then
				for _, prefix in ipairs(GONE_STYLE_PREFIXES) do
					if key:sub(1, #prefix) == prefix then
						gone = gone or {}
						gone[#gone + 1] = key
					end
				end
			end
		end
		for _, key in ipairs(gone or {}) do store[key] = nil end
	end
	Trim(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Trim(saved)
			if type(saved) == "table" then Trim(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeLooksTrimV1 then return end
	if not ns.newInstall then ns.RangeLooksTrim(ns.db) end
	ns.db.rangeLooksTrimV1 = true
end

-- Range Vision's places (2026-12-11, Tools/range-vision-alerts-plan.md): a row
-- per place, each its own spell, When and Show in row, the folder tabs gone.
-- Saved: the one spell (rangeHintSpell<CLASS>) each place's; a tab left off:
-- its looks None. The spell only where Range Vision was ever turned on. Each
-- place's Show in row starts on Always (ns.RangeRowsAlways). In the settings
-- and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
local RANGE_PLACES = { "You", "Plate", "Edge", "Camera", "Click" }
local RANGE_TAB_LOOKS = { -- [tab] = its choice key, its ticks
	{ "rangeLookYou", "rangeLookSelfHighlight" }, { "rangeLookPlate" }, { "rangeLookEdge" },
	{ "rangeLookCamera" }, { "rangeLookClick", "rangeLookClickRing" },
}
function ns.RangePlacesMove(db)
	local function Move(store)
		if type(store) ~= "table" then return end
		-- (A tab left off: its looks None. Whether or not it was ever on.)
		for tab, keys in ipairs(RANGE_TAB_LOOKS) do
			local tabKey = "tabOn:Range Hint/looks:" .. tab
			if store[tabKey] == false then
				store[keys[1]] = "none"
				if keys[2] then store[keys[2]] = false end
			end
			store[tabKey] = nil
		end
		if store.handleRangeHint ~= true then return end
		-- The spell: each class's, every ranged place's (Click asks none).
		local spells
		for key, value in pairs(store) do
			local class = type(key) == "string" and key:match("^rangeHintSpell(%u+)$")
			if class then
				spells = spells or {}
				spells[class] = value
			end
		end
		for class, value in pairs(spells or {}) do
			for i = 1, 4 do
				local key = "rangePlaceSpell" .. RANGE_PLACES[i] .. class
				if store[key] == nil then store[key] = value end
			end
		end
		-- (The one row's Always and ticks: no longer copied to each place's,
		-- the user 2026-12-11: "they should all have the same defaults of
		-- always". ns.RangeRowsAlways, below, clears what an earlier copy wrote.)
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangePlacesV1 then return end
	if not ns.newInstall then ns.RangePlacesMove(ns.db) end
	ns.db.rangePlacesV1 = true
end

-- Self highlight's own row (2026-12-11, the user: "why isnt self highlight its
-- own row?"): before, a tick on Under you, Under you's spell, When and Show in
-- its own. Its row starts as Under you's (each class's spell, When, Always,
-- every list its row's ticked in), so nothing a player sees changes; one
-- already set stays. On or off: off, its row still reads as its neighbors' when
-- it's picked (run qe9b1: In combat on every row but its). After RangePlacesMove (Under you's filled
-- from the one row). In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
function ns.RangeSelfRowMove(db)
	local function Move(store)
		if type(store) ~= "table" then return end
		local copies = {}
		for key, value in pairs(store) do
			local class = type(key) == "string" and key:match("^rangePlaceSpellYou(%u+)$")
			if class then copies["rangePlaceSpellSelf" .. class] = value end
			if type(value) == "table" and value["range:you"] ~= nil and value["range:self"] == nil then
				value["range:self"] = value["range:you"]
			end
		end
		copies.rangePlaceWhenSelf, copies.rangePlaceAlwaysSelf = store.rangePlaceWhenYou, store.rangePlaceAlwaysYou
		for key, value in pairs(copies) do
			if store[key] == nil then store[key] = value end
		end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	-- (V2: V1 copied only with the tick on, run qe9b1. Unreleased; V1's flag cleared.)
	ns.db.rangeSelfRowV1 = nil
	if ns.db.rangeSelfRowV2 then return end
	if not ns.newInstall then ns.RangeSelfRowMove(ns.db) end
	ns.db.rangeSelfRowV2 = true
end

-- Every place's Show in row on Always (the user, 2026-12-11: "they should all
-- have the same defaults of always"): RangePlacesMove used to copy the one old
-- row's Always (off) and its ticks (In combat) onto each place's, and
-- RangeSelfRowMove Under you's onto Self highlight's. Each row's Always and its
-- ticks in every list cleared, so it reads its default, Always. The rows aren't
-- released (not in v2.1.51): only testers' settings had the copies. In the
-- settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
function ns.RangeRowsAlways(db)
	local ROWS = {}
	for _, place in ipairs({ "You", "Self", "Plate", "Edge", "Camera", "Click" }) do
		ROWS[#ROWS + 1] = { "rangePlaceAlways" .. place, "range:" .. place:lower() }
	end
	local function Move(store)
		if type(store) ~= "table" then return end
		for _, row in ipairs(ROWS) do store[row[1]] = nil end
		for _, list in pairs(store) do
			if type(list) == "table" then
				for _, row in ipairs(ROWS) do
					if list[row[2]] ~= nil then list[row[2]] = nil end
				end
			end
		end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeRowsAlwaysV1 then return end
	if not ns.newInstall then ns.RangeRowsAlways(ns.db) end
	ns.db.rangeRowsAlwaysV1 = true
end

-- Click's row (2026-12-12, the user: "range vision Click needs an option for
-- when. also i dont like the click ring being in the row there. it should just
-- be on and they can turn it off in style"). The ring was a tick, off to start
-- with: ticked with no line, the Look is Ring now; off with no line, forgotten
-- (so it's on once a line's picked); off with a line picked, still off (its
-- Show on Click's style). Click's own spell starts as Under you's, whose range
-- its color read. In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
function ns.RangeClickRowMove(db)
	local function Move(store)
		if type(store) ~= "table" then return end
		local line = store.rangeLookClick
		if line == nil or line == "none" then
			if store.rangeLookClickRing == true then store.rangeLookClick = "ring" end
			store.rangeLookClickRing = nil
		end
		local copies = {}
		for key, value in pairs(store) do
			local class = type(key) == "string" and key:match("^rangePlaceSpellYou(%u+)$")
			if class then copies["rangePlaceSpellClick" .. class] = value end
		end
		for key, value in pairs(copies) do
			if store[key] == nil then store[key] = value end
		end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeClickRowV1 then return end
	if not ns.newInstall then ns.RangeClickRowMove(ns.db) end
	ns.db.rangeClickRowV1 = true
end

-- The trail's Most marks starts at 3 since 2026-12-12 (the user: "the default
-- for trail of dots and trail of chevrons is like 1 each. should be 3"), 1
-- before. Every default is written at login, so the old 1 sits in the saved
-- settings: cleared, the new default fills it. (Dev only so far: a 1 picked on
-- purpose can't be told apart, and no player has one.) Another number stays.
-- In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
function ns.RangeTrailMostThree(db)
	local function Move(store)
		if type(store) == "table" and store.rangeLookTrailMost == 1 then store.rangeLookTrailMost = nil end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeTrailMostV1 then return end
	if not ns.newInstall then
		-- (Visions left out: once it's back. Its defaults are the kept copy's
		-- till then, Modules.lua: the old 1.)
		if not ns.ModuleLoaded("visions") then return end
		ns.RangeTrailMostThree(ns.db)
	end
	ns.db.rangeTrailMostV1 = true
end

-- Click's In range color, the line's and the ring's, starts as a cool blue
-- since 2026-12-12 (the user: "more like a cool blue"), a green before. As the
-- trail's 1 above: the old default sits in the saved settings, so that exact
-- green is cleared and the new default fills it; a color picked stays. In the
-- settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
function ns.RangeClickInBlue(db)
	local function Was(value, old) return type(value) == "number" and math.abs(value - old) < 0.001 end
	local function Move(store)
		if type(store) ~= "table" then return end
		for _, id in ipairs({ "rangeLookClick", "rangeLookClickRing" }) do
			if Was(store[id .. "InR"], 0.43) and Was(store[id .. "InG"], 0.82) and Was(store[id .. "InB"], 0.47) then
				store[id .. "InR"], store[id .. "InG"], store[id .. "InB"] = nil, nil, nil
			end
		end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeClickInBlueV1 then return end
	if not ns.newInstall then
		if not ns.ModuleLoaded("visions") then return end -- (as the trail's above)
		ns.RangeClickInBlue(ns.db)
	end
	ns.db.rangeClickInBlueV1 = true
end

-- Range Vision's color starts as the gold of its Look picker's pictures since
-- 2026-12-13 (the user: "look like the gold color in the preview"), a soft
-- orange before: the mark's, its words' and each look's own. As Click's green
-- above: the exact old default is cleared and the new one fills it; a color
-- picked stays, and so does a look's own color that's switched on. In the
-- settings and the saved profile copies. Once (no player has had the orange:
-- Range Vision isn't in a release yet).
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
function ns.RangeMarkGold(db)
	local function Clear(store, id, r, g, b)
		local function Was(part, old)
			local value = store[id .. part]
			return type(value) == "number" and math.abs(value - old) < 0.001
		end
		if Was("R", r) and Was("G", g) and Was("B", b) then
			store[id .. "R"], store[id .. "G"], store[id .. "B"] = nil, nil, nil
		end
	end
	local function Move(store)
		if type(store) ~= "table" then return end
		Clear(store, "rangeHint", 0.94, 0.54, 0.31)
		Clear(store, "rangeHintText", 0.95, 0.72, 0.56)
		for _, look in ipairs({ "Trail", "Reticle", "RippleYou", "March", "Halo", "Brackets", "Arrows", "Beacon",
			"Click", "ClickRing" }) do
			local id = "rangeLook" .. look
			if store[id .. "Own"] ~= true then Clear(store, id, 0.94, 0.54, 0.31) end
		end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeMarkGoldV1 then return end
	if not ns.newInstall then
		if not ns.ModuleLoaded("visions") then return end -- (as the trail's above)
		ns.RangeMarkGold(ns.db)
	end
	ns.db.rangeMarkGoldV1 = true
end

-- The Spell icon keeps its own colors since 2026-12-13 (the user: as its
-- picture in the Look picker), grayed and tinted before. The old default, on,
-- sits in the saved settings: cleared, the new one fills it. (Dev only so far:
-- an on picked on purpose can't be told apart, and no player has one.) In the
-- settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangeplaces.lua hands in pretend ones.)
function ns.RangeIconOwnColors(db)
	local function Move(store)
		if type(store) == "table" and store.rangeHintIconTint == true then store.rangeHintIconTint = nil end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Move(saved)
			if type(saved) == "table" then Move(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeIconOwnColorsV1 then return end
	if not ns.newInstall then
		if not ns.ModuleLoaded("visions") then return end -- (as the trail's above)
		ns.RangeIconOwnColors(ns.db)
	end
	ns.db.rangeIconOwnColorsV1 = true
end

-- Range Hint Style's Shape and Line gone (2026-12-05, the user: the mark is
-- the spell's icon now, Under you's Mark gone): a Shape of None ("Just the
-- words") switches the Mark part off, so it stays words only; both keys
-- cleared. In the settings and the saved profile copies. Once.
-- (db: the saved settings; Tools/offline/rangehintstyle.lua hands in pretend ones.)
local MARK_PART = "tabOn:Range Hint Style/look:1"
function ns.RangeMarkShapeGone(db)
	local function Gone(store)
		if type(store) ~= "table" then return end
		if store.rangeHintShape == "none" and store[MARK_PART] == nil then store[MARK_PART] = false end
		store.rangeHintShape, store.rangeHintWeight = nil, nil
	end
	Gone(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Gone(saved)
			if type(saved) == "table" then Gone(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeMarkShapeV1 then return end
	if not ns.newInstall then ns.RangeMarkShapeGone(ns.db) end
	ns.db.rangeMarkShapeV1 = true
end

-- Shoulder Cam's row with Always ticked: since 97b2356e (2026-12-01) a row's
-- rule replaces its Always tick, as on every row. Every account has a rule
-- on that row (Core.lua saves the default into the settings as they load),
-- so a player who ticked Always would see the Shoulder Cam pause indoors and
-- on mounts with nothing changed. Their Always kept as it was (the user,
-- 2026-12-03, release review): where it's ticked and the rule is still one
-- of the row's defaults, the rule is cleared ("", stays so). A rule of the
-- player's own stays. Every profile's, and the reset points. Once.
-- (db: the saved settings; Tools/offline/shoulderalwaysmatrix.lua hands in pretend ones.)
local SHOULDER_DEFAULT_RULES = {
	["not indoors and not instance and not mounted"] = true,
	["(not indoors and not mounted) or instance"] = true,
	["not indoors or instance"] = true,
}
function ns.ShoulderAlwaysKeep(db)
	local function Keep(store)
		if type(store) ~= "table" or store.shoulderCamAlways ~= true then return end
		local rules = rawget(store, "frameRules")
		if type(rules) == "table" and SHOULDER_DEFAULT_RULES[rules["shoulder:cam"]] then rules["shoulder:cam"] = "" end
	end
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Keep(saved)
			if type(saved) == "table" then Keep(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.shoulderAlwaysKeepV1 then return end
	if not ns.newInstall then ns.ShoulderAlwaysKeep(ns.db) end
	ns.db.shoulderAlwaysKeepV1 = true
end

-- The Calm Timer starts at 30 seconds for a new install from 2026-12-17 (the
-- user; it was 60). A player from before who never moved it keeps 60: their
-- settings, saved profile copies and reset points without it get 60. Once.
-- (db: the saved settings; Tools/offline/calmtimedefault.lua hands in pretend ones.)
function ns.CalmTimeKeepForOld(db)
	local function Keep(store)
		if type(store) == "table" and rawget(store, "calmTime") == nil then store.calmTime = 60 end
	end
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Keep(saved)
			if type(saved) == "table" and type(saved.settings) == "table" then Keep(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.calmTimeKeepV1 then return end
	if not ns.newInstall then ns.CalmTimeKeepForOld(ns.db) end
	ns.db.calmTimeKeepV1 = true
end

-- Keep open's Tracking: Humanoids starts ticked for a new install and a Reset from
-- 2026-12-22 (the user; it was off). A player from before who never touched it keeps
-- it off: their settings, saved profile copies and reset points without it get false. Once.
-- (db: the saved settings; Tools/offline/humanoidsdefault.lua hands in pretend ones.)
function ns.HumanoidsKeepForOld(db)
	local function Keep(store)
		if type(store) == "table" and rawget(store, "minimapKeepHumanoids") == nil then store.minimapKeepHumanoids = false end
	end
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Keep(saved)
			if type(saved) == "table" and type(saved.settings) == "table" then Keep(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.humanoidsKeepV1 then return end
	if not ns.newInstall then ns.HumanoidsKeepForOld(ns.db) end
	ns.db.humanoidsKeepV1 = true
end

-- Hide the game's breath bar starts off for a new install from 2026-12-18 (the
-- user; it was on). A player from before who never touched it keeps it on:
-- their settings, saved profile copies and reset points without it get true. Once.
-- (db: the saved settings; Tools/offline/breathbardefault.lua hands in pretend ones.)
function ns.BreathBarKeepForOld(db)
	local function Keep(store)
		if type(store) == "table" and rawget(store, "lowBreathHideBar") == nil then store.lowBreathHideBar = true end
	end
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Keep(saved)
			if type(saved) == "table" and type(saved.settings) == "table" then Keep(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.breathBarKeepV1 then return end
	if not ns.newInstall then ns.BreathBarKeepForOld(ns.db) end
	ns.db.breathBarKeepV1 = true
end

-- Then, the same day (the user 2026-12-18): hide the game's breath bar goes OFF for
-- every player, existing ones too (a player could not see their breath under water and
-- the setting was hard to find). Every saved true (live settings, profile copies, reset
-- points) becomes false. Once; a player who wants it hidden ticks it again.
-- (db: the saved settings; Tools/offline/breathbardefault.lua hands in pretend ones.)
function ns.BreathBarOffForAll(db)
	local function Off(store)
		if type(store) == "table" and rawget(store, "lowBreathHideBar") == true then store.lowBreathHideBar = false end
	end
	Off(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Off(saved)
			if type(saved) == "table" and type(saved.settings) == "table" then Off(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.breathBarOffV1 then return end
	ns.BreathBarOffForAll(ns.db)
	ns.db.breathBarOffV1 = true
end

-- Quality of life's pages start off in every profile from 2026-12-04 (the
-- user): its General page, the wheels and the Keyboard Map (their defaults
-- false now) and Fishing (no longer in every built-in's modules). A saved
-- copy or reset point holds only its changes from the base, so one from
-- before held nothing for them (on in its base, but Auto-Hide UI's and Blank
-- Slate's, and Fishing in your own profiles) and switching back to it, or a
-- Reset to it, would turn them off. Theirs kept as they were, and the live
-- profile's as you have them now (a copy made for it if it had none, so it
-- doesn't show as changed). A fresh pick gets them off. Once.
ns.QOL_OFF_KEYS = { "handleQuality", "handleFishing", "wheelMasterOn", "wheelYoursOn", "wheelCameraOn",
	"wheelMenuOn", "wheelMarkerOn", "wheelWorldOn", "wheelVisionOn", "keyboardMap" }
function ns.QolOffKeep(db)
	local builtin = {}
	for _, profile in ipairs(ns.BUILTIN_PROFILES or {}) do builtin[profile.name] = true end
	-- (What each was in a profile's base before: on, but none in Auto-Hide UI
	-- or Blank Slate, and Fishing only in the other built-ins.)
	local function WasOn(name, key)
		if name == "Auto-Hide UI" or name == "Blank Slate" then return false end
		if key == "handleFishing" then return builtin[name] == true end
		return true
	end
	local function Held(saved, key)
		return saved[key] ~= nil or (type(saved.settings) == "table" and saved.settings[key] ~= nil)
	end
	local live = not db.offUntilPicked and db.liveProfile or nil
	local made = false
	if live then
		db.profiles = db.profiles or {}
		if db.profiles[live] == nil then db.profiles[live], made = {}, true end
	end
	for _, store in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, saved in pairs(store or {}) do
			if type(saved) == "table" then
				for _, key in ipairs(ns.QOL_OFF_KEYS) do
					if not Held(saved, key) then
						local value
						if store == db.profiles and name == live then value = db[key] else value = WasOn(name, key) end
						-- (handleQuality has no default any more: qolPageV1, below, takes it from here.)
						if value == true and (ns.DEFAULTS[key] == false or key == "handleQuality") then saved[key] = true end
					end
				end
			end
		end
	end
	-- (An empty copy made for the live profile and nothing put in: gone again.)
	if made and next(db.profiles[live]) == nil then db.profiles[live] = nil end
end
STEPS[#STEPS + 1] = function()
	if ns.db.qolOffKeepV1 then return end
	-- (A fresh install too: it has no saved copies, and its live switches are
	-- nil here, so nothing's written; Reset addon keeps your profiles.)
	ns.QolOffKeep(ns.db)
	ns.db.qolOffKeepV1 = true
end

-- Menus & Info's "Experience and reputation bars" row split in two on
-- 2026-12-06 (the user): Experience bar (still "xp") and Reputation bar
-- ("rep"); the Gamepad page's gamepadxp likewise (gamepadrep). The new rows
-- start as the old one was: its tick in every column, its rule, the row it
-- follows, its place in mouseover groups. Only where the old row has one and
-- the new row none (a saved copy holds only its changes from the base).
-- An explicit list: "xp" is a chat message type too (chatPeekTypes.xp).
-- (t: one settings table; Profiles/Share.lua runs it on an import string's.)
ns.XP_REP_ROW_LISTS = { "cineShow", "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"targetShow", "bgShow", "worldShow", "cityShow", "groupShow", "instanceShow", "frameRules", "rowFollow" }
ns.XP_REP_SPLIT = { xp = "rep", gamepadxp = "gamepadrep" }
function ns.XpRepSplit(t)
	if type(t) ~= "table" then return end
	for _, name in ipairs(ns.XP_REP_ROW_LISTS) do
		local list = rawget(t, name)
		if type(list) == "table" then
			for old, new in pairs(ns.XP_REP_SPLIT) do
				if list[old] ~= nil and list[new] == nil then list[new] = list[old] end
			end
		end
	end
	-- (Mouseover groups: the new row right after the old one.)
	local groups = rawget(t, "hoverGroups")
	for _, group in ipairs(type(groups) == "table" and groups or {}) do
		local members = type(group) == "table" and group.members
		if type(members) == "table" then
			for old, new in pairs(ns.XP_REP_SPLIT) do
				local at, has = nil, false
				for i, key in ipairs(members) do
					if key == old then at = i end
					if key == new then has = true end
				end
				if at and not has then table.insert(members, at + 1, new) end
			end
		end
	end
end
function ns.XpRepSplitAll(db)
	ns.XpRepSplit(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			ns.XpRepSplit(saved)
			if type(saved) == "table" then ns.XpRepSplit(saved.settings) end
		end
	end
	for _, backups in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do
		for _, backup in ipairs(type(backups) == "table" and backups or {}) do
			if type(backup) == "table" then ns.XpRepSplit(backup.settings) end
		end
	end
	-- (Account-wide: the Keybinds page's forced rows and key groups.)
	for _, name in ipairs({ "frameForce", "frameForceAt" }) do
		local list = db[name]
		if type(list) == "table" then
			for old, new in pairs(ns.XP_REP_SPLIT) do
				if list[old] ~= nil and list[new] == nil then list[new] = list[old] end
			end
		end
	end
	for _, group in ipairs(type(db.keyGroups) == "table" and db.keyGroups or {}) do
		local members = type(group) == "table" and group.members
		if type(members) == "table" then
			for old, new in pairs(ns.XP_REP_SPLIT) do
				local at, has = nil, false
				for i, key in ipairs(members) do
					if key == old then at = i end
					if key == new then has = true end
				end
				if at and not has then table.insert(members, at + 1, new) end
			end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.xpRepSplitV1 then return end
	if not ns.newInstall then ns.XpRepSplitAll(ns.db) end
	ns.db.xpRepSplitV1 = true
end

-- Name Style became its own feature on 2026-12-06 (14157717): before, with
-- Load Style or Enable Style off, CineMode's names over heads were the game's
-- (white over friendly NPCs) whatever Name Style said; now Name Style draws
-- them by its own switch. Where Style was off, Name Style off too, so the
-- names stay as the player had them (the user, 2026-12-06: someone who turned
-- Style off to get the game's names back shouldn't see ours come back). Its
-- switch, under the Names icon, turns them on. Every settings table: the live
-- one, each saved profile and reset point (with its base: a built-in, such
-- as Auto-Hide UI's "Only the UI pages", turns Enable Style off), each backup.
-- (Load Style is account-wide: CinematicDB.loadStyle.)
function ns.NameStyleKeepOff(db)
	local unloaded = db.loadStyle == false
	local function Fix(t, base)
		if type(t) ~= "table" then return end
		local styleOn = t.styleGeneral
		if styleOn == nil and base then styleOn = base.styleGeneral end
		if (unloaded or styleOn == false) and t.plateNameStyle ~= false then t.plateNameStyle = false end
	end
	local function Base(name)
		if not ns.ProfileBase then return nil end
		local ok, base = pcall(ns.ProfileBase, name)
		return ok and type(base) == "table" and base or nil
	end
	Fix(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, saved in pairs(type(list) == "table" and list or {}) do Fix(saved, Base(name)) end
	end
	for _, backups in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do
		for _, backup in ipairs(type(backups) == "table" and backups or {}) do
			if type(backup) == "table" then Fix(backup.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.nameStyleKeepOffV1 then return end
	if not ns.newInstall then ns.NameStyleKeepOff(ns.db) end
	ns.db.nameStyleKeepOffV1 = true
end

-- The Discovered and Zone cards (CardMoments.lua, ZoneCard.lua) on to start
-- with since 2026-12-09: Card Vision on stands in for the game's "Discovered:"
-- line and zone text. A new install and a Reset get them; a player from
-- before keeps them as they were (the user, 2026-12-09): off in their
-- settings and in their own profiles' saved copies where unset there. Not
-- the built-ins' copies (their modules already turn both on) nor reset
-- points (a Reset brings them on). Once.
-- (db: the saved settings; Tools/offline/discoverdefault.lua hands in pretend ones.)
local DISCOVER_ON_NEW = { "cardDiscoverOn", "storyZoneCard" }
function ns.DiscoverOnForNewOnly(db)
	local function Off(store)
		if type(store) ~= "table" then return end
		for _, key in ipairs(DISCOVER_ON_NEW) do
			if store[key] == nil then store[key] = false end
		end
	end
	local function Builtin(name) return name ~= nil and ns.IsBuiltinProfile and ns.IsBuiltinProfile(name) end
	-- (The live settings unset only with Visions left out: on a built-in, its
	-- modules' on is what they'd fill in once Visions is back.)
	if not Builtin(db.liveProfile or db.profile) then Off(db) end
	for name, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		if not Builtin(name) then Off(saved) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.discoverOnNewV1 then return end
	if not ns.newInstall then ns.DiscoverOnForNewOnly(ns.db) end
	ns.db.discoverOnNewV1 = true
end

-- Smart Style's rows to start with (2026-12-09): the Ultra responsive
-- nameplates rows, every one unticked but Default's, for new installs and
-- Reset only (the user: "only new installs or reset get this"). Setups from
-- before keep theirs: the saved settings (every setting's written there
-- already) keep their names and rules, a Normal NPC or distance row of
-- theirs not renamed (markNames "") nor given Fade non elite's rule
-- (frameRules.npcWhen ""); saved profiles and reset points from the old
-- defaults (not a built-in with Ultra responsive nameplates, which has them
-- all) get the old values where unset (Core's SMART_OLD). Once.
-- (Tools/offline/smartdefaults.lua hands in old ones.)
-- (One store's: the old values where unset (scalars), its rows' names and
-- Fade non elite's rule kept off. Also a shared code's from before:
-- ns.OldDefaultsForImport, below.)
local function SmartRowsPin(store, scalars)
	if type(store) ~= "table" then return end
	if scalars then
		for key, old in pairs(ns.SMART_OLD) do
			if store[key] == nil then store[key] = old end
		end
	end
	store.markNames = type(store.markNames) == "table" and store.markNames or {}
	for id in pairs(ns.SMART_ROW_NAMES) do
		if store.markNames[id] == nil then store.markNames[id] = "" end
	end
	store.frameRules = type(store.frameRules) == "table" and store.frameRules or {}
	if store.frameRules.npcWhen == nil then store.frameRules.npcWhen = "" end
end
function ns.SmartRowsOldForOld(db)
	local Pin = SmartRowsPin
	Pin(db, false)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, saved in pairs(type(list) == "table" and list or {}) do
			local base = ns.ProfileBase and ns.ProfileBase(name)
			-- (A built-in with Ultra responsive nameplates: its own rows, names and rule.)
			if not (base and base.npcMarkShow == true) then
				local inner = type(saved) == "table" and type(saved.settings) == "table" and saved.settings
				Pin(inner or saved, true)
			end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.smartRowsOldV1 then return end
	if not ns.newInstall then ns.SmartRowsOldForOld(ns.db) end
	ns.db.smartRowsOldV1 = true
end

-- The Revived card's Show in row starts as "nocombat and not bg" since
-- 2026-12-16 (Core.lua's RULE_DEFAULTS), for new installs and a Reset only: a
-- player from before keeps it as it was, unset, so their card shows
-- everywhere still. Their settings, saved profiles and reset points get ""
-- where unset (a rule they cleared stays ""). Once.
-- Cost: once ever, one table read per saved profile.
-- (db: the saved settings; Tools/offline/revivedruledefault.lua hands in pretend ones.)
function ns.RevivedRuleOldForOld(db)
	local function Pin(store)
		if type(store) ~= "table" then return end
		store.frameRules = type(store.frameRules) == "table" and store.frameRules or {}
		if store.frameRules["card:revived"] == nil then store.frameRules["card:revived"] = "" end
	end
	Pin(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			if type(saved) == "table" then Pin(type(saved.settings) == "table" and saved.settings or saved) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.revivedRuleOldV1 then return end
	if not ns.newInstall then ns.RevivedRuleOldForOld(ns.db) end
	ns.db.revivedRuleOldV1 = true
end

-- Emote Vision's one Show in row over every moment ("emote:all") starts as
-- "not bg" since 2026-12-16 (Visions/EmoteVision.lua's RULE_DEFAULTS), for new
-- installs and a Reset only: a player from before keeps it unset, so their
-- cards show everywhere as they did (its Always starts ticked). Their
-- settings, saved profiles and reset points get "" where unset (a rule they
-- cleared stays ""). Once.
-- Cost: once ever, one table read per saved profile.
-- (db: the saved settings; Tools/offline/emoteallrule.lua hands in pretend ones.)
function ns.EmoteAllRuleOldForOld(db)
	local function Pin(store)
		if type(store) ~= "table" then return end
		store.frameRules = type(store.frameRules) == "table" and store.frameRules or {}
		if store.frameRules["emote:all"] == nil then store.frameRules["emote:all"] = "" end
	end
	Pin(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			if type(saved) == "table" then Pin(type(saved.settings) == "table" and saved.settings or saved) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.emoteAllRuleOldV1 then return end
	if not ns.newInstall then ns.EmoteAllRuleOldForOld(ns.db) end
	ns.db.emoteAllRuleOldV1 = true
end

-- The Icons tab's rows (PlateIcons.lua) all off to start with since
-- 2026-12-09 (the user: the welcome window's setups, Cinematic layout or
-- not). A new install and a Reset get them off; a player from before keeps
-- enemy class, tank and healer icons where they had them by the old
-- defaults: their settings and every saved copy (a built-in's too) where
-- unset there and its base had them on (not a built-in whose modules turn
-- them off, Cinema's nameplates). Not reset points: a Reset brings the new
-- defaults. Once.
-- Cost: once ever, one base worked out per saved profile.
-- (db: the saved settings; Tools/offline/plateiconsdefault.lua hands in pretend ones.)
function ns.PlateIconsOnForOld(db)
	-- (Its own list, not PlateIcons.lua's: here whether or not that's loaded.)
	local keys = { "plateIconAlwaysClassEnemy", "plateIconAlwaysRoleTank", "plateIconAlwaysRoleHealer" }
	-- (A profile's base by the old defaults: those on, its modules over them.
	-- Handed to RawProfileBase; ns.DEFAULTS is never changed. Checkup 2026-12-09.)
	local old = {}
	for _, key in ipairs(keys) do old[key] = true end
	local function Pin(store, name)
		if type(store) ~= "table" then return end
		local ok, base = pcall(ns.RawProfileBase, name, old)
		if not (ok and type(base) == "table") then base = old end
		for _, key in ipairs(keys) do
			if store[key] == nil and base[key] == true then store[key] = true end
		end
	end
	Pin(db, db.liveProfile or db.profile)
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Pin(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.plateIconsOldOnV1 then return end
	if not ns.newInstall then ns.PlateIconsOnForOld(ns.db) end
	ns.db.plateIconsOldOnV1 = true
end

-- Text on You's Side, Motion and Merge repeats (SelfTextStyle.lua) start as
-- Over you, The game's and off since 2026-12-09 (53e3ccfd): the game's own
-- text, only moved with the Shoulder Cam. Before: Free side, Up, Merge on. A
-- player from before keeps theirs (the user, 2026-12-09: "Keep old for
-- existing"): their settings hold them already (every default is written at
-- login), and a saved copy only what differed from its base, so each copy (a
-- built-in's too) gets the old value where unset and its base by the old
-- defaults has it (none of the built-ins' modules sets these today). Not reset
-- points nor backups, as the Discovered and Zone cards and the Icons tab's
-- rows: a Reset or a restore brings the new defaults where it's silent. Only
-- with Style loaded (these settings are its): left out, done once it's back;
-- a new install's never. Once.
-- Cost: once ever, one base worked out per saved profile.
-- (db: the saved settings; Tools/offline/selftextolddefault.lua hands in pretend ones.)
local SELF_TEXT_OLD = { selfTextSide = "free", selfTextMotion = "up", selfTextMerge = true }
function ns.SelfTextOldForOld(db)
	local function Pin(store, name)
		if type(store) ~= "table" then return end
		local ok, base = pcall(ns.RawProfileBase, name, SELF_TEXT_OLD)
		if not (ok and type(base) == "table") then base = SELF_TEXT_OLD end
		for key, old in pairs(SELF_TEXT_OLD) do
			if store[key] == nil and ns.DEFAULTS[key] ~= nil and base[key] == old then store[key] = old end
		end
	end
	Pin(db, db.liveProfile or db.profile)
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Pin(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.selfTextOldV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.selfTextSide == nil then return end -- (Style left out: once it's back)
		ns.SelfTextOldForOld(ns.db)
	end
	ns.db.selfTextOldV1 = true
end

-- A shared profile code from before these three (Share.lua's ReadSharedProfile:
-- a code without defaultsSince) left out what equalled the old defaults: those
-- old values where it has none, as a saved profile of a custom name got them
-- above (its base the defaults): Smart Style's old rows, names and rule, the
-- enemy class, tank and healer icons on, the Discovered and Zone cards off.
-- The checkup 2026-12-09. Cost: once per import, a few dozen keys.
-- Only settings this copy has (ns.DEFAULTS): with a part left out (Visions:
-- no Discovered or Zone card setting), one filled in here would be skipped
-- as unknown and the import would say "2 settings from a newer Cinematic
-- will be skipped" (Share.lua). Audit 2026-12-09.
-- (Tools/offline/shareolddefaultsmatrix.lua.)
function ns.OldDefaultsForImport(settings)
	if type(settings) ~= "table" then return end
	SmartRowsPin(settings, true)
	local function Fill(key, old)
		if settings[key] == nil and ns.DEFAULTS[key] ~= nil then settings[key] = old end
	end
	for _, key in ipairs({ "plateIconAlwaysClassEnemy", "plateIconAlwaysRoleTank", "plateIconAlwaysRoleHealer" }) do
		Fill(key, true)
	end
	for _, key in ipairs(DISCOVER_ON_NEW) do Fill(key, false) end
	-- (Text on You's Side, Motion and Merge repeats, above: Free, Up, on.)
	for key, old in pairs(SELF_TEXT_OLD) do Fill(key, old) end
end

-- Shoulder Cam's turning (to NPCs, to your enemy) moved off its first tab onto
-- a Turning tab of its own, inserted second, with its own switch (20c59257).
-- A player whose first tab was off had turning off with it: the Turning tab
-- starts off for them too, and a saved open tab past the first moves one on
-- (the tabs after it moved). Only where the Turning switch was never saved
-- (the dev copy's own page made it already). Their settings and saved profile
-- copies. The checkup 2026-12-10, card 2026-12-10-shoulder-turning-tab.md.
-- Cost: once, a few keys per profile.
-- (db: the saved settings; Tools/offline/shoulderturningmatrix.lua.)
function ns.ShoulderTurningFromFirstTab(db)
	local function Follow(store)
		if type(store) ~= "table" or store["tabOn:Shoulder Cam/page:turning"] ~= nil then return end
		if store["tabOn:Shoulder Cam/page:1"] == false then store["tabOn:Shoulder Cam/page:turning"] = false end
		local open = type(store.sectionsOpen) == "table" and store.sectionsOpen["Shoulder Cam/page"]
		if type(open) == "number" and open >= 2 then store.sectionsOpen["Shoulder Cam/page"] = open + 1 end
	end
	Follow(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Follow(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.shoulderTurningTabV1 then return end
	if not ns.newInstall then ns.ShoulderTurningFromFirstTab(ns.db) end
	ns.db.shoulderTurningTabV1 = true
end

-- Shoulder Cam's Vertical offset (shoulderCamHeight) starts at 25% since
-- 2026-12-10, 0 before (the user: "only new installs/resets get this"). A
-- player from before keeps 0: their settings where they have none (a release
-- before 2026-12-09 had no such setting, so none was written; this runs
-- before the defaults are filled in, Core.lua), and each saved profile copy
-- where unset and its base by the old default has 0 (no built-in sets it
-- today). Not reset points nor backups: a Reset brings 25%. A new install's
-- never. Once.
-- Cost: once ever, one base worked out per saved profile.
-- (db: the saved settings; Tools/offline/shoulderheightdefault.lua hands in pretend ones.)
local SHOULDER_HEIGHT_OLD = { shoulderCamHeight = 0 }
function ns.ShoulderHeightOldForOld(db)
	local function Pin(store, name)
		if type(store) ~= "table" or store.shoulderCamHeight ~= nil then return end
		local ok, base = pcall(ns.RawProfileBase, name, SHOULDER_HEIGHT_OLD)
		if not (ok and type(base) == "table") then base = SHOULDER_HEIGHT_OLD end
		if base.shoulderCamHeight == 0 then store.shoulderCamHeight = 0 end
	end
	Pin(db, db.liveProfile or db.profile)
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Pin(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.shoulderHeightOldV1 then return end
	if not ns.newInstall then ns.ShoulderHeightOldForOld(ns.db) end
	ns.db.shoulderHeightOldV1 = true
end
-- A shared profile code from before (Share.lua's defaultsSince under
-- 20261210) left Vertical offset out at 0: 0 where it has none. Cost: once per import.
function ns.ShoulderHeightOldForImport(settings)
	if type(settings) == "table" and settings.shoulderCamHeight == nil then settings.shoulderCamHeight = 0 end
end

-- Roll Vision's Popup location (rollPlace) starts at Right since 2026-12-11,
-- Under the rolls ("down") before. The live settings hold theirs already
-- (every default is written at login); a saved profile, reset point, backup
-- or deleted profile holds only what differed from its base, so one from
-- before with none meant Under: written there, so switching, a Reset to your
-- reset point or a restore keeps it. No built-in has ever set it, so no base
-- is worked out. The live settings too where they have none: from before the
-- setting (v2.0.87). One with the two older ticks it came from (rollSeparate,
-- rollBeside; saved profiles' are turned over above, reset points', backups'
-- and codes' weren't) gets what they said. A new install's never, nor a
-- profile picked fresh. Once.
-- Cost: once ever, one key looked at per saved copy; once per older import.
-- Card Tools/audits/2026-12-11-roll-place-default.md.
-- (t: one settings table; Share.lua runs it on a code from before 20261212.)
function ns.RollPlaceOld(t)
	if type(t) ~= "table" or t.rollPlace ~= nil then return end
	t.rollPlace = t.rollSeparate and "separate" or t.rollBeside and "right" or "down"
end
function ns.RollPlaceOldForOld(db)
	local function Pin(copy)
		ns.RollPlaceOld(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
	end
	Pin(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do Pin(copy) end
	end
	local function PinBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.RollPlaceOld(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do PinBackups(list) end
	for _, entry in ipairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then PinBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rollPlaceOldV1 then return end
	if not ns.newInstall then ns.RollPlaceOldForOld(ns.db) end
	ns.db.rollPlaceOldV1 = true
end

-- The Style hub's Interface pages (Unit Frames, Personal Resources, Raid
-- Frames, Action Bars, Cooldown Manager, Nameplates, Chat Bubbles, Tooltips,
-- Minimap) Off to start since 2026-12-10 (StylePages.lua's STYLE_GAME_OFF,
-- the user: "if a style section is just defaulting to the games we turn it
-- off"): each on before. A saved profile copy holds only what differed from
-- its base, so one unset there meant on: on, written there, so a page you
-- dressed keeps its look (loading the profile then turns those still at the
-- game's look off: Profiles.lua). Its base by the old defaults, as Text on
-- You's step: a built-in's own off stays. The live settings hold every switch
-- already (every default is written at login): their pages at the game's look
-- go off once, at login, after the profile's loaded (ns.StyleGameOffOnce,
-- Core.lua). Reset points and backups too (unlike the other default steps):
-- a Reset or a restore loads them, and a page dressed there would come back
-- Off, its look gone (the load's settle still turns off those at the game's
-- look). A reset point is stored as the copy is (against its base); a backup,
-- a deleted profile's too, against the defaults (Backups.lua), so by the old
-- defaults alone. Only with Style loaded (ufStyle is its): left out, done once
-- it's back; a new install's never.
-- Cost: once ever, one base worked out per saved profile and reset point, and
-- nine keys looked at per backup.
-- Cards Tools/audits/2026-12-10-interface-style-game-off.md, 2026-12-10-style-game-off-points.md.
-- (db: the saved settings; Tools/offline/stylegameoffmatrix.lua hands in pretend ones.)
function ns.StyleGameOffForOld(db)
	local old = {}
	for _, key in ipairs(ns.STYLE_GAME_OFF or {}) do
		-- (Combat Text Style: off to start before too.)
		if key ~= "combatTextStyle" and ns.DEFAULTS[key] ~= nil then old[key] = true end
	end
	-- (flat: against the defaults, not a profile's base.)
	local function Pin(store, name, flat)
		if type(store) ~= "table" then return end
		local base = old
		if not flat then
			local ok, raw = pcall(ns.RawProfileBase, name, old)
			if ok and type(raw) == "table" then base = raw end
		end
		for key in pairs(old) do
			if store[key] == nil and base[key] == true then store[key] = true end
		end
	end
	local function Settings(copy)
		return type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy
	end
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do Pin(Settings(copy), name) end
	for name, point in pairs(type(db.profileResetPoints) == "table" and db.profileResetPoints or {}) do
		Pin(Settings(point), name)
	end
	local function PinBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Pin(backup.settings, nil, true) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do PinBackups(list) end
	for _, entry in ipairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then PinBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.styleGameOffCopiesV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.ufStyle == nil then return end -- (Style left out: once it's back)
		ns.StyleGameOffForOld(ns.db)
	end
	ns.db.styleGameOffCopiesV1 = true
end
-- A shared profile code from before (Share.lua's defaultsSince under
-- 20261210) left those switches out while on: on where it has none, as a
-- saved copy above (the profile's load then turns the ones at the game's look
-- off). Only switches this copy has (ns.DEFAULTS). Cost: once per import.
function ns.StyleGameOffForImport(settings)
	if type(settings) ~= "table" then return end
	for _, key in ipairs(ns.STYLE_GAME_OFF or {}) do
		if key ~= "combatTextStyle" and settings[key] == nil and ns.DEFAULTS[key] ~= nil then settings[key] = true end
	end
end
-- The live settings' half, at login (Core.lua's PLAYER_LOGIN), once the
-- character's profile is in: each of those pages on and at the game's look,
-- off. Not in a fight, nor with Enable Style off (the settle can't look
-- then: asked again at the next login, so it's done once Style is on; card
-- Tools/audits/2026-12-10-style-game-off-style-off.md), nor before the step
-- above ran (Style left out). Cost: a login, one check while Style is off.
-- And every login that loaded another profile (a character's own, over the
-- last character's: Profiles.lua's ns.InitProfiles, before the pages'
-- checks can run): its pages at the game's look off, as a profile picked
-- (card Tools/audits/2026-12-10-style-game-off-character.md). Cost: such a
-- login, the pages' own checks.
function ns.StyleGameOffOnce()
	local db = ns.db
	if not db then return end
	if InCombatLockdown and InCombatLockdown() then return end
	if ns.settleStyleAtLogin then
		ns.settleStyleAtLogin = nil
		if ns.SettleProfileStyle then ns.SettleProfileStyle("profile") end
	end
	if db.styleGameOffV1 or not db.styleGameOffCopiesV1 then return end
	if not ns.newInstall then
		if not (ns.SettleStyleToGame and ns.StyleOn and ns.StyleOn(nil, db)) then return end
		ns.SettleStyleToGame("update")
	end
	db.styleGameOffV1 = true
end

-- Every Cards page row on to start with since 2026-12-10 (the user: the Card
-- Vision switch starts off, so turning it on should show every card; the new
-- Welcome left them all unticked). New zone too, by its own step below
-- (newZoneOnNewV1): it was left out of this one in v2.1.50. New installs and a Reset only, as discoverOnNewV1: a player from before
-- keeps each row as it was. The live settings hold every key already (every
-- default is written at login); a saved profile copy holds only what differed
-- from its base, so one unset there followed its base: off where that base by
-- the old defaults was off (a built-in's modules' on stays on). Backups (by
-- the defaults alone) too, so a restore doesn't tick them; not reset points
-- (a Reset brings them on). Cost: once ever, one base per saved profile.
-- (db: the saved settings; Tools/offline/cardsondefault.lua hands in pretend ones.)
ns.CARDS_ON_NEW = { "cardLevelUpOn", "cardDepartureOn", "cardArrivalOn", "cardRestedOn", "cardAchievementOn",
	"cardExploreOn", "cardAlmostOn", "cardStepOn", "cardReputationOn", "cardCollectOn", "cardProfessionOn",
	"cardQuestOn", "cardClearedOn", "cardRareOn", "cardBattlegroundOn", "cardStreakOn", "cardBossDownOn",
	"cardFelledOn", "cardRevivedOn", "combatOnEnter", "combatOnLeave", "cardBossOn", "cardDeathOn", "cardDuelOn" }
function ns.CardsOnForNewOnly(db, keys)
	local old = {}
	for _, key in ipairs(keys or ns.CARDS_ON_NEW) do
		if ns.DEFAULTS[key] ~= nil then old[key] = false end
	end
	local function Pin(store, name, flat)
		if type(store) ~= "table" then return end
		local base = old
		if not flat then
			local ok, raw = pcall(ns.RawProfileBase, name, old)
			if ok and type(raw) == "table" then base = raw end
		end
		for key in pairs(old) do
			if store[key] == nil and base[key] == false then store[key] = false end
		end
	end
	local function Settings(copy)
		return type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy
	end
	Pin(db, db.liveProfile or db.profile)
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do Pin(Settings(copy), name) end
	local function PinBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Pin(backup.settings, nil, true) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do PinBackups(list) end
	for _, entry in ipairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then PinBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.cardsOnNewV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.cardLevelUpOn == nil then return end -- (Visions left out: once it's back)
		ns.CardsOnForNewOnly(ns.db)
	end
	ns.db.cardsOnNewV1 = true
end
-- New zone on to start with too (2026-12-10, the user: "turn them all on"):
-- left out of cardsOnNewV1, which shipped in v2.1.50. The same way: new
-- installs and a Reset get it, a player from before keeps theirs (their
-- live setting already holds New zone off; a profile copy without it is
-- pinned off where its base had it off). Cost: once ever.
ns.NEW_ZONE_ON_NEW = { "cardNewZoneOn" }
STEPS[#STEPS + 1] = function()
	if ns.db.newZoneOnNewV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.cardNewZoneOn == nil then return end -- (Visions left out: once it's back)
		ns.CardsOnForNewOnly(ns.db, ns.NEW_ZONE_ON_NEW)
	end
	ns.db.newZoneOnNewV1 = true
end
-- The Boat dock, departure and arrival cards (WoW Forever, BoatRide.lua) the
-- same way: on for a new install and a Reset, off for a player from before
-- (the user, 2026-12-20). Cost: once ever.
ns.BOAT_CARDS_ON_NEW = { "cardBoatDockOn", "cardBoatDepartureOn", "cardBoatArrivalOn" }
STEPS[#STEPS + 1] = function()
	if ns.db.boatCardsOnNewV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.cardBoatDockOn == nil then return end -- (Visions left out, or not Forever)
		ns.CardsOnForNewOnly(ns.db, ns.BOAT_CARDS_ON_NEW)
	end
	ns.db.boatCardsOnNewV1 = true
end
-- The Gains card (Visions/GainsCard.lua) is on for a new install and a Reset,
-- off for a player from before (the user, 2026-12-21). Cost: once ever.
ns.GAINS_CARD_ON_NEW = { "gainsCard" }
STEPS[#STEPS + 1] = function()
	if ns.db.gainsCardOnNewV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.gainsCard == nil then return end -- (Visions left out: once it's back)
		ns.CardsOnForNewOnly(ns.db, ns.GAINS_CARD_ON_NEW)
	end
	ns.db.gainsCardOnNewV1 = true
end
-- A shared profile code from before (Share.lua's defaultsSince under
-- 20261210, or 20261211 for New zone) left those rows out while off: off
-- where it has none (its settings are against the defaults). Cost: once per
-- import, two dozen keys.
function ns.CardsOnForImport(settings, keys)
	if type(settings) ~= "table" then return end
	for _, key in ipairs(keys or ns.CARDS_ON_NEW) do
		if settings[key] == nil and ns.DEFAULTS[key] ~= nil then settings[key] = false end
	end
end

-- The damaged gear figure's two switches (Damaged gear, durabilityShow; Hide
-- in camera modes, durabilityHideInCam; on the Quest tracker page, under its
-- switches) became its own Show in row on 2026-12-10 (Frames.lua's
-- durability), its rule to start from "not camera", what they did with both
-- on. Damaged gear off, or the Quest tracker page off: the rule cleared
-- ("", nothing ticked: it fades as it did); Hide in camera modes off:
-- "always". A rule there already stays. The old keys go. On one settings
-- table: the live one, a saved profile's, a reset point's or a backup's.
-- (A field: the offline check calls it.)
function ns.DurabilityRowRule(t)
	if type(t) ~= "table" then return end
	local show, cam = t.durabilityShow, t.durabilityHideInCam
	local rule
	if show == false or t.handleQuests == false or t.showInQuests == false then
		rule = ""
	elseif cam == false then
		rule = "always"
	end
	if rule then
		if type(t.frameRules) ~= "table" then t.frameRules = {} end
		if t.frameRules.durability == nil then t.frameRules.durability = rule end
	end
	t.durabilityShow, t.durabilityHideInCam = nil, nil
end
STEPS[#STEPS + 1] = function()
	if ns.db.durabilityRowV1 then return end
	if not ns.newInstall then
		local db = ns.db
		ns.DurabilityRowRule(db)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for _, saved in pairs(type(list) == "table" and list or {}) do
				ns.DurabilityRowRule(saved)
				if type(saved) == "table" then ns.DurabilityRowRule(saved.settings) end
			end
		end
		for _, backups in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do
			for _, backup in ipairs(type(backups) == "table" and backups or {}) do
				if type(backup) == "table" then ns.DurabilityRowRule(backup.settings) end
			end
		end
	end
	ns.db.durabilityRowV1 = true
end

-- Card Vision's Events tab lost its situation tabs (Combat, Bosses and rares,
-- Places and travel, Your story, Progress, Player vs. player) on 2026-12-11:
-- one list of the picked card type's or spot's cards in their place, the
-- user's pick of the mockups, "Drop them". Each tab was also a switch, its
-- cards off while it was. A player with one switched off gets its cards
-- unticked instead, so nothing they turned off comes back; the switch is
-- gone. Their settings and saved profile copies. Each card's tick, as the
-- tabs held them (LazyPageDefaults.lua's links, written out: no Visions code
-- needed, so it runs with Visions left out too).
-- Cost: once, 40 keys at most per profile.
-- (db: the saved settings; Tools/offline/cardtabsgone.lua hands in pretend ones.)
local CARD_TAB_TICKS = {
	["tabOn:Card Vision/events:1"] = { "combatOnEnter", "cardCombatPvpOn", "combatOnLeave", "cardErrorOn", "chatAttackAlert",
		"cardStreakOn", "cardDeathOn", "cardRevivedOn" },
	["tabOn:Card Vision/events:2"] = { "cardBossOn", "cardBossDownOn", "cardClearedOn", "cardRareOn", "cardFelledOn" },
	["tabOn:Card Vision/events:3"] = { "storyZoneCard", "storyZoneSubzones", "cardDiscoverOn", "cardNewZoneOn",
		"cardDepartureOn", "cardArrivalOn", "cardRestedOn", "cardSleepBagOn" },
	["tabOn:Card Vision/events:4"] = { "storyRecap", "timeOfDayChange", "cardQuestOn", "cardQuestProgressOn" },
	["tabOn:Card Vision/events:5"] = { "cardLevelUpOn", "cardAchievementOn", "cardExploreOn", "cardAlmostOn", "cardStepOn",
		"cardReputationOn", "cardCollectOn", "cardProfessionOn" },
	["tabOn:Card Vision/events:6"] = { "cardDuelOn", "cardBattlegroundOn" },
}
function ns.CardTabsToTicks(db)
	local function Follow(store)
		if type(store) ~= "table" then return end
		for tab, ticks in pairs(CARD_TAB_TICKS) do
			if store[tab] == false then
				for _, key in ipairs(ticks) do store[key] = false end
			end
			store[tab] = nil
		end
		if type(store.sectionsOpen) == "table" then store.sectionsOpen["Card Vision/events"] = nil end
	end
	Follow(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Follow(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.cardTabsGoneV1 then return end
	if not ns.newInstall then ns.CardTabsToTicks(ns.db) end
	ns.db.cardTabsGoneV1 = true
end

-- Vitals Vision's Breath tab (BreathVision.lua, 2026-12-11): on to start for
-- fresh installs and Reset; off for setups from before (the user: "existing
-- players should not get this"). In the settings, saved profiles and reset
-- points, unless set already. (The key as a string: data only, runs with
-- Visions left out too.) Once.
function ns.BreathOffForOld(db)
	local TAB = "tabOn:VitalsVision:breath"
	local function Off(store)
		if type(store) == "table" and store[TAB] == nil then store[TAB] = false end
	end
	Off(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Off(saved)
			if type(saved) == "table" then Off(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.breathOffV1 then return end
	if not ns.newInstall then ns.BreathOffForOld(ns.db) end
	ns.db.breathOffV1 = true
end

-- Quality of Life's Hide error messages (In combat, Out of combat) became the
-- Error messages row (Menus & Info, CineMode) and the Error Messages page's
-- Hide all error text outside CineMode on 2026-12-11 (UI/ErrorText.lua). The
-- boxes worked in CineMode and out of it, so both are set to do what they
-- did: outside, the switch with its two ticks as the boxes; in CineMode, the
-- row's Always off, and In combat ticked where only Out of combat was (only In
-- combat: the rule "not combat"). A saved copy with no tick lists of its own
-- gets a rule instead: lists made here would stand in for its base profile's
-- whole ones. With the HUD or Menus & Info off both are off with it, so the
-- errors show till it's on (the user's OK, 2026-12-11). Boxes that did nothing (Quality of Life's page off, or left
-- out: qolOut) aren't carried. The old keys go. On one settings table.
-- (Fields: the offline check calls them.)
function ns.ErrorBoxesToRow(t, qolOut)
	if type(t) ~= "table" then return end
	local inFight, outOfFight = t.hideErrorsInCombat == true, t.hideErrorsOutOfCombat == true
	t.hideErrorsInCombat, t.hideErrorsOutOfCombat = nil, nil
	local page = t.handleQuality
	if type(t.offUntilPicked) == "table" then page = t.offUntilPicked.handleQuality end
	if qolOut or not page or not (inFight or outOfFight) then return end
	t.errorsHideOutside, t.errorsOutsideInCombat, t.errorsOutsideOutOfCombat = true, inFight, outOfFight
	if outOfFight and type(t.cineShow) == "table" and type(t.combatShow) == "table" then
		t.cineShow.errors, t.combatShow.errors = false, not inFight
		return
	end
	if type(t.frameRules) ~= "table" then t.frameRules = {} end
	t.frameRules.errors = not outOfFight and "not combat" or inFight and "never" or "combat"
end
function ns.ErrorBoxesToRowAll(db)
	local qolOut = db.loadQoL == false
	ns.ErrorBoxesToRow(db, qolOut)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			ns.ErrorBoxesToRow(saved, qolOut)
			if type(saved) == "table" then ns.ErrorBoxesToRow(saved.settings, qolOut) end
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.ErrorBoxesToRow(backup.settings, qolOut) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	-- (A deleted profile's too, for when it's restored.)
	for _, gone in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(gone) == "table" then Backups(gone.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.errorsRowV1 then return end
	if not ns.newInstall then ns.ErrorBoxesToRowAll(ns.db) end
	ns.db.errorsRowV1 = true
end

-- The Sleeping bag line takes its Align (Visions/SleepingBag.lua, 2026-12-11;
-- before, always the middle): one still following its card type goes on
-- starting in the middle, as it was. An Align you'd picked for it counts now.
-- Yours and saved profiles. Once.
-- (db: the saved settings; Tools/offline/sleepbagalignmatrix.lua hands in pretend ones.)
function ns.SleepBagAlignKeep(db)
	local function Keep(store)
		if type(store) == "table" and store.cardAlign_sleepBag == "default" then store.cardAlign_sleepBag = "center" end
	end
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Keep(saved)
			if type(saved) == "table" then Keep(saved.settings) end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.sleepBagAlignV1 then return end
	ns.SleepBagAlignKeep(ns.db)
	ns.db.sleepBagAlignV1 = true
end

-- The chat camera's two scenes (NPCs you talk to, NPCs chatting nearby) on to
-- start with since 2026-12-12 (the user: "this should be for new installs or
-- resets only"), off before. The live settings hold theirs already (every
-- default is written at login); a saved profile holds only what differed from
-- its base, so one unset there whose base by the old default had it off gets
-- off written (Cinema's base has them on: left). Backups too, a deleted
-- profile's as well: a restore isn't a reset (stored against the defaults,
-- Backups.lua). Not reset points: a Reset brings the new default. Only with
-- Cameras loaded (the settings are its): left out, done once it's back; a new
-- install's never. Once.
-- Cost: once ever, one base worked out per saved profile.
-- (db: the saved settings; Tools/offline/chatscenesdefault.lua hands in pretend ones.)
local CHAT_SCENES_OLD = { sceneOffChat = true, sceneOffChatNearby = true }
function ns.ChatScenesOffForImport(settings, base)
	if type(settings) ~= "table" then return end
	for key in pairs(CHAT_SCENES_OLD) do
		if settings[key] == nil and ns.DEFAULTS[key] ~= nil and (base or CHAT_SCENES_OLD)[key] == true then
			settings[key] = true
		end
	end
end
function ns.ChatScenesOffForOld(db)
	local function Pin(store, name)
		local ok, base = pcall(ns.RawProfileBase, name, CHAT_SCENES_OLD)
		ns.ChatScenesOffForImport(store, ok and type(base) == "table" and base or nil)
	end
	Pin(db, db.liveProfile or db.profile)
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Pin(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
	end
	local function PinBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.ChatScenesOffForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do PinBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then PinBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.chatScenesOffV1 then return end
	if not ns.newInstall then
		-- (Cameras left out: once it's back. Its defaults are the kept copy's
		-- till then, Modules.lua: the old ones.)
		if not ns.ModuleLoaded("cameras") then return end
		ns.ChatScenesOffForOld(ns.db)
	end
	ns.db.chatScenesOffV1 = true
end

-- Wheel Zoom's Action stops start at 5 / 10 / 15 yards since 2026-12-23 (the
-- user), 5 / 12 / 22 before: Medium and Far. New installs and Resets only. The
-- live settings hold theirs already (every default is written at login); a
-- saved profile holds only what differed from its base, so one with Medium or
-- Far unset gets the old yards written (where its base had them: Cinema's and
-- the others' bases are the defaults). Backups and deleted profiles' too, not
-- reset points. Only with Cameras loaded (the settings are its): left out,
-- done once it's back; a new install's never. Once.
-- Cost: once ever, one base worked out per saved profile.
-- (db: the saved settings; Tools/offline/wheelstopsdefault.lua hands in pretend ones.)
local WHEEL_STOPS_OLD = { wheelZoomMedium = 12, wheelZoomFar = 22 }
function ns.WheelStopsOldForImport(settings, base)
	if type(settings) ~= "table" then return end
	for key, old in pairs(WHEEL_STOPS_OLD) do
		if settings[key] == nil and ns.DEFAULTS[key] ~= nil and (base or WHEEL_STOPS_OLD)[key] == old then
			settings[key] = old
		end
	end
end
function ns.WheelStopsOldForOld(db)
	local function Pin(store, name)
		local ok, base = pcall(ns.RawProfileBase, name, WHEEL_STOPS_OLD)
		ns.WheelStopsOldForImport(store, ok and type(base) == "table" and base or nil)
	end
	Pin(db, db.liveProfile or db.profile)
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Pin(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
	end
	local function PinBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.WheelStopsOldForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do PinBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then PinBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.wheelStopsOldV1 then return end
	if not ns.newInstall then
		if not ns.ModuleLoaded("cameras") then return end
		ns.WheelStopsOldForOld(ns.db)
	end
	ns.db.wheelStopsOldV1 = true
end

-- Range Vision's colors and font are a theme's too: one who picked a theme
-- before Range Vision came has none of them, so they started on the defaults
-- and the theme read "(changed)" with nothing of yours changed (audit
-- 2026-12-12). The theme's own, where unset: yours and the saved profiles'
-- (a profile holds only what differs from its base, its theme with it). Not
-- marked done with Style or Visions left out.
-- Once. Cost: once ever, a dozen settings a profile.
-- (db: the saved settings; Tools/offline/rangethemematrix.lua hands in pretend ones.)
function ns.RangeThemeFill(db)
	ns.ThemeFillNew(db, "rangeHint")
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do
			ns.ThemeFillNew(saved, "rangeHint")
			if type(saved) == "table" then ns.ThemeFillNew(saved.settings, "rangeHint") end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeThemeFillV1 then return end
	if not (ns.ModuleLoaded("style") and ns.ThemeFillNew and ns.DEFAULTS.rangeHintColorBy ~= nil) then return end
	if not ns.newInstall then ns.RangeThemeFill(ns.db) end
	ns.db.rangeThemeFillV1 = true
end

-- Whisper Messenger's icon joined the Chat hover group (Support/
-- WhisperMessenger.lua, 2026-12-12): into saved groups with chat, so
-- hovering chat brings it up for those who changed their groups too (the
-- others go by the defaults, which have it). It had no row before, so no one
-- had left it out. Saved profiles, their reset points and backups too. Once.
-- Cost: once ever, one look at each saved group.
-- (db: the saved settings; Tools/offline/whispermessenger.lua hands in pretend ones.)
function ns.AddWhisperIconRow(db)
	local ROW = "addon:wmIcon"
	local function Add(settings)
		local groups = type(settings) == "table" and settings.hoverGroups
		for _, group in ipairs(type(groups) == "table" and groups or {}) do
			local members = type(group) == "table" and group.members
			if type(members) == "table" then
				local has = {}
				for _, key in ipairs(members) do has[key] = true end
				if has.chat and not has[ROW] then members[#members + 1] = ROW end
			end
		end
	end
	local function AddEach(list)
		for _, saved in pairs(type(list) == "table" and list or {}) do
			Add(saved)
			if type(saved) == "table" then Add(saved.settings) end
		end
	end
	Add(db)
	AddEach(db.profiles)
	AddEach(db.profileResetPoints)
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do AddEach(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then AddEach(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.whisperIconHoverV1 then return end
	if not ns.newInstall then ns.AddWhisperIconRow(ns.db) end
	ns.db.whisperIconHoverV1 = true
end

-- Names show with the Nameplates page off since 2026-12-12 (Effects.lua's
-- ns.NamesAlone). Before, they didn't: those set up that way (Nameplates off,
-- Names on) keep it as it was (namesAlone false: the Names page still hides
-- the game's names, Name Style stays) till they turn the Names page on (the
-- user, 2026-12-12: "Change nothing"). The live settings, saved profiles and
-- their reset points (they hold only what differs from their base, so each
-- by its base: a copy of Subtle has both off in it), and backups, a deleted
-- profile's too (stored against the defaults, Backups.lua). Once.
-- Cost: once ever, one base worked out per saved profile.
function ns.NamesAloneOffForImport(settings, base)
	if type(settings) ~= "table" then return end
	base = base or ns.DEFAULTS
	local plates, names = settings.handlePlates, settings.handleNames
	if plates == nil then plates = base.handlePlates end
	if names == nil then names = base.handleNames end
	if plates == false and names ~= false then settings.namesAlone = false end
end
-- (db: the saved settings; Tools/offline/namesalonematrix.lua hands in pretend ones.)
function ns.NamesAloneKeep(db)
	local function Keep(store, name)
		local ok, base = pcall(ns.RawProfileBase, name)
		ns.NamesAloneOffForImport(store, ok and type(base) == "table" and base or nil)
	end
	Keep(db, db.liveProfile or db.profile)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
	local function KeepBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.NamesAloneOffForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do KeepBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then KeepBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.namesAloneKeepV1 then return end
	if not ns.newInstall then ns.NamesAloneKeep(ns.db) end
	ns.db.namesAloneKeepV1 = true
end

-- The Follow HUD (the Shoulder Cam's Frames follow you) off to start with
-- in v2.1.56 (on again since: followHudOffV1, below), and the built-ins'
-- picks changed with it (the user, 2026-12-13): the Shoulder Cam profile is Cinema with the camera moved, and retail's Cinema
-- leaves your Edit Mode layout alone. Everyone here already keeps what they
-- had, the Shoulder Cam on or off (the user, the same day: "make sure no
-- existing users settings are changed"; with it off they got the new default
-- till then): true written where a copy left it out.
-- The live settings hold it already, the other input's kept copy (padStash)
-- too; one last here before the setting came has none (the defaults fill in
-- after this): true, as they'd have had. A saved profile and a reset
-- point hold what differs from their base: each setting the old base had
-- another value for, and the copy has none, gets the old one (a list whole).
-- Backups, a deleted profile's too, and older shared codes are stored against
-- the defaults: only the true. Once.
-- Cost: once ever, two bases worked out per saved profile and reset point.
-- (db: the saved settings; Tools/offline/followhudkeep.lua hands in pretend ones.)
local FOLLOW_OLD = { shoulderCamFrames = true }
local FOLLOW_OLD_PICKS = {
	Cinema = { layout = { forever = "retail", retail = "pure" } },
	["Shoulder Cam"] = { layout = { forever = "shoulder", retail = "ownprd" }, frames = "prd" },
}
function ns.FollowHudKeepForImport(settings)
	if type(settings) == "table" and settings.shoulderCamFrames == nil then
		settings.shoulderCamFrames = true
	end
end
function ns.FollowHudKeep(db)
	local function Same(a, b)
		if a == b then return true end
		if type(a) ~= "table" or type(b) ~= "table" then return false end
		for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
		for k in pairs(b) do if a[k] == nil then return false end end
		return true
	end
	local function Copy(value)
		if type(value) ~= "table" then return value end
		local out = {}
		for k, v in pairs(value) do out[k] = Copy(v) end
		return out
	end
	if db.shoulderCamFrames == nil then db.shoulderCamFrames = true end
	local function Keep(store, name)
		if type(store) ~= "table" then return end
		local okOld, old = pcall(ns.RawProfileBase, name, FOLLOW_OLD, FOLLOW_OLD_PICKS)
		local okNew, new = pcall(ns.RawProfileBase, name)
		if not (okOld and okNew) then return end
		for key, value in pairs(old) do
			if store[key] == nil and not Same(value, new[key]) then
				store[key] = Copy(value)
			end
		end
	end
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
	local function KeepBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.FollowHudKeepForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do KeepBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then KeepBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.followHudKeepV1 then return end
	if not ns.newInstall then ns.FollowHudKeep(ns.db) end
	ns.db.followHudKeepV1 = true
	ns.db.followHudOffV1 = true -- (from before v2.1.56: a copy without it had it on, as it is again. Not the step below.)
end

-- The Follow HUD on to start with again (the user, 2026-12-13): off by default
-- in v2.1.56 only. Whoever ran that version keeps theirs: a saved profile,
-- reset point, backup (a deleted profile's too) or shared code it made left
-- it out as off, so false is written there. The live settings and the other
-- input's copy hold their own value already. Once; a new install gets it on.
-- Cost: once ever, a field per saved copy.
-- (db: the saved settings; Tools/offline/followhudkeep.lua hands in pretend ones.)
function ns.FollowHudOffForImport(settings)
	if type(settings) == "table" and settings.shoulderCamFrames == nil then
		settings.shoulderCamFrames = false
	end
end
function ns.FollowHudOffKeep(db)
	local Off = ns.FollowHudOffForImport
	Off(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			Off(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function OffBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Off(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do OffBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then OffBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.followHudOffV1 then return end
	if not ns.newInstall then ns.FollowHudOffKeep(ns.db) end
	ns.db.followHudOffV1 = true
end

-- The Follow HUD tab's Your health and power menu, gone before its release
-- (the user, 2026-12-13): what a pick changed on other pages goes back, where
-- it's still as the pick left it, and its record (followHud; padStash's hud,
-- the other input's) goes. The frames keep sliding, and an older dev record's
-- Edit Mode layout stays. The live settings, saved profiles and their reset
-- points (by their base, a list whole). Once.
-- Cost: once ever; a base only for a copy with a record.
-- (db: the saved settings; Tools/offline/followhud.lua hands in pretend ones.)
function ns.FollowHudPicksBack(db)
	local function Copy(value)
		if type(value) ~= "table" then return value end
		local out = {}
		for k, v in pairs(value) do out[k] = Copy(v) end
		return out
	end
	local function Same(a, b) return a == b or ns.SerialValue(a) == ns.SerialValue(b) end
	-- Find(key): the setting as it is, and what writes it.
	local function Back(record, Find)
		local undo = type(record) == "table" and type(record.undo) == "table" and record.undo or {}
		for i = #undo, 1, -1 do
			local entry = undo[i]
			if ns.FollowHudEntryOk(entry) and entry.key ~= "editModeLayout" and not entry.key:find("^shoulderCam") then
				local value, Write = Find(entry.key)
				local list = type(value) == "table" and value or {}
				if entry.row == nil then
					if Same(value, entry.new) then Write(Copy(entry.old)) end
				elseif Same(list[entry.row], entry.new) then
					list = Copy(list)
					list[entry.row] = Copy(entry.old)
					Write(list)
				end
			end
		end
	end
	local function Settle(store, name)
		if type(store) ~= "table" then return end
		local record = store.followHud
		store.followHud = nil
		if type(record) == "table" and next(record) ~= nil then
			local base = {}
			if name then
				local ok, its = pcall(ns.RawProfileBase, name)
				if not ok then return end
				base = its
			end
			Back(record, function(key)
				local value = store[key]
				if value == nil then value = base[key] end
				return value, function(new) store[key] = new end
			end)
		end
		for _, side in pairs(type(store.padStash) == "table" and store.padStash or {}) do
			if type(side) == "table" and side.hud ~= nil then
				local hud = side.hud
				side.hud = nil
				Back(hud, function(key)
					local rows = type(side.rows) == "table" and side.rows[key] and side.rows
					local from = rows or (type(side.keys) == "table" and side.keys) or {}
					return from[key], function(new) from[key] = new end
				end)
			end
		end
	end
	Settle(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Settle(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.followHudPicksV1 then return end
	if not ns.newInstall then ns.FollowHudPicksBack(ns.db) end
	ns.db.followHudPicksV1 = true
end

-- The Follow HUD's Text on You row (WoW Forever), ticked to start with (the
-- user, 2026-12-13): whoever had Frames follow you on before it came keeps
-- their combat text where the game puts it, the row written unticked: the
-- live settings (on for either input), saved profiles and reset points (by
-- their base), backups and older shared codes (ns.FollowTextKeepForImport,
-- after ns.FollowHudKeepForImport). Off there: the default, for when they
-- turn it on. A tick of their own stays. Once, after followHudKeepV1.
-- Cost: once ever, a base per saved profile and reset point.
function ns.FollowTextKeepForImport(settings)
	if type(settings) == "table" and settings.shoulderCamFrames == true and settings.shoulderCamFollowSelfText == nil then
		settings.shoulderCamFollowSelfText = false
	end
end
function ns.FollowTextKeep(db)
	local function Keep(store, on)
		for _, side in pairs(type(store.padStash) == "table" and store.padStash or {}) do
			if type(side) == "table" and type(side.keys) == "table" and side.keys.shoulderCamFrames then on = true end
		end
		if on and store.shoulderCamFollowSelfText == nil then store.shoulderCamFollowSelfText = false end
	end
	Keep(db, db.shoulderCamFrames)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			local store = type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy
			if type(store) == "table" then
				local on = store.shoulderCamFrames
				if on == nil then
					local ok, base = pcall(ns.RawProfileBase, name)
					on = ok and type(base) == "table" and base.shoulderCamFrames
				end
				Keep(store, on)
			end
		end
	end
	local function KeepBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.FollowTextKeepForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do KeepBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then KeepBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.followTextKeepV1 then return end
	if not ns.newInstall and not ns.isRetail then ns.FollowTextKeep(ns.db) end
	ns.db.followTextKeepV1 = true
end

-- Your target's name (Nameplates page, Target: Names) is up always to start
-- with now (2026-12-15): it was on only in the Cinema and Shoulder Cam
-- profiles, so a Reset or a new profile had it off. Players from before keep
-- what they had: false written where a setup left it out and its profile's
-- old base had it off (Cinema's and Shoulder Cam's had it on, they follow
-- the default as before). The live settings (by the active profile's base),
-- saved profiles and reset points (by their base), backups and older shared
-- codes (stored against the defaults, where a missing one meant off). Once.
-- Cost: once ever, a base per saved profile and reset point.
-- (db: the saved settings; Tools/offline/targetnamedefault.lua hands in old ones.)
local TARGET_NAME_OLD = { nameAlwaysYourTarget = false }
function ns.TargetNameOffForImport(settings)
	if type(settings) == "table" and settings.nameAlwaysYourTarget == nil then settings.nameAlwaysYourTarget = false end
end
function ns.TargetNameKeep(db)
	local function Keep(store, name)
		if type(store) ~= "table" or store.nameAlwaysYourTarget ~= nil then return end
		local ok, old = pcall(ns.RawProfileBase, name, TARGET_NAME_OLD)
		if ok and type(old) == "table" then
			if old.nameAlwaysYourTarget ~= true then store.nameAlwaysYourTarget = false end
		else
			store.nameAlwaysYourTarget = false
		end
	end
	Keep(db, db.liveProfile or db.profile)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
	local function KeepBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.TargetNameOffForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do KeepBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then KeepBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.targetNameDefaultV1 then return end
	if not ns.newInstall then ns.TargetNameKeep(ns.db) end
	ns.db.targetNameDefaultV1 = true
end

-- Friendly NPCs got a tab of its own (2026-12-15), its switch
-- tabOn:Nameplates:FriendlyNPCs: a player who had the Friendly tab switched
-- off had its NPC rows off with it, so the new tab starts off too, in the
-- account and in each saved profile.
STEPS[#STEPS + 1] = function()
	if ns.db.friendlyNPCsTabV1 then return end
	local OLD, NEW = "tabOn:Nameplates:Friendly", "tabOn:Nameplates:FriendlyNPCs"
	local function Keep(settings)
		if type(settings) == "table" and settings[OLD] == false and settings[NEW] == nil then settings[NEW] = false end
	end
	Keep(ns.db)
	for _, profile in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do Keep(profile) end
	ns.db.friendlyNPCsTabV1 = true
end

-- Friendly plates in dungeons and raids start all Hidden (2026-12-15; they
-- were "target" for players and NPCs). Players from before keep what they
-- had: "target" written where a setup left the row out and its profile's
-- old base had "target" (Cinema's and Shoulder Cam's always had "hide":
-- they follow it as before; 2026-12-16, the first build wrote "target" into
-- every saved profile, those two included, and Tools/upgrade-check.py caught
-- it). The live settings (by the active profile's base), saved profiles and
-- reset points (by their base), backups and older shared codes (stored
-- against the defaults, where a missing one meant "target"). Once.
-- Cost: once ever, a base per saved profile and reset point.
-- (db: the saved settings; Tools/offline/plateinstancekeep.lua hands in old ones.)
local PLATE_INSTANCE_KEYS = { "plateInstanceFriends", "plateInstanceFriendlyNPCs" }
local PLATE_INSTANCE_OLD = { plateInstanceFriends = "target", plateInstanceFriendlyNPCs = "target" }
function ns.PlateInstanceTargetForImport(settings)
	if type(settings) ~= "table" then return end
	for _, key in ipairs(PLATE_INSTANCE_KEYS) do
		if settings[key] == nil then settings[key] = "target" end
	end
end
function ns.PlateInstanceKeep(db)
	local function Keep(store, name)
		if type(store) ~= "table" then return end
		local ok, old = pcall(ns.RawProfileBase, name, PLATE_INSTANCE_OLD)
		for _, key in ipairs(PLATE_INSTANCE_KEYS) do
			if store[key] == nil and (not ok or type(old) ~= "table" or old[key] == "target") then store[key] = "target" end
		end
	end
	Keep(db, db.liveProfile or db.profile)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
	local function KeepBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.PlateInstanceTargetForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do KeepBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then KeepBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.plateInstanceHiddenV1 then return end
	if not ns.newInstall then ns.PlateInstanceKeep(ns.db) end
	ns.db.plateInstanceHiddenV1 = true
end

-- The Letterbox starts Off since 2026-12-18 (the user: "turn off letterbox by
-- default. new installs/resets only"), on before. Players from before keep it
-- on: true written where a setup left it out and its profile's old base had it
-- on (a built-in whose modules turn it off, No letterbox, stays off). The live
-- settings (by the active profile's base), saved profiles and reset points (by
-- their base), backups and older shared codes (stored against the defaults,
-- where a missing one meant on). Once.
-- Cost: once ever, a base per saved profile and reset point.
-- (db: the saved settings; Tools/offline/letterboxoffdefault.lua hands in old ones.)
local LETTERBOX_OLD = { letterbox = true }
function ns.LetterboxOnForImport(settings)
	if type(settings) == "table" and settings.letterbox == nil then settings.letterbox = true end
end
function ns.LetterboxOnKeep(db)
	local function Keep(store, name)
		if type(store) ~= "table" or store.letterbox ~= nil then return end
		local ok, old = pcall(ns.RawProfileBase, name, LETTERBOX_OLD)
		if not ok or type(old) ~= "table" or old.letterbox == true then store.letterbox = true end
	end
	Keep(db, db.liveProfile or db.profile)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
	local function KeepBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.LetterboxOnForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do KeepBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then KeepBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.letterboxOffV1 then return end
	if not ns.newInstall then ns.LetterboxOnKeep(ns.db) end
	ns.db.letterboxOffV1 = true
end

-- The Cameras and Visions headings start on CineMode since 2026-12-18 (the user: "the 4 main triple
-- options should be CineMode, new installs/resets only"): their ticks (ns.HEADER_TICKS) were on before.
-- Players from before keep them on: true written where a setup left one out and its profile's old base
-- had it on, in live settings, saved profiles, reset points, backups and deleted profiles' backups;
-- older shared codes read as on. Once.
-- Cost: once ever, a base per saved profile and reset point.
-- (Tools/offline/headerscinedefault.lua hands in old ones.)
local function HeadersOld()
	local old = {}
	for _, tick in ipairs(ns.HEADER_TICKS) do old[tick] = true end
	return old
end
function ns.HeadersOnForImport(settings)
	if type(settings) ~= "table" then return end
	for _, tick in ipairs(ns.HEADER_TICKS) do
		if settings[tick] == nil then settings[tick] = true end
	end
end
function ns.HeadersOnKeep(db)
	local old = HeadersOld()
	local function Keep(store, name)
		if type(store) ~= "table" then return end
		local ok, base = pcall(ns.RawProfileBase, name, old)
		for _, tick in ipairs(ns.HEADER_TICKS) do
			if store[tick] == nil and (not ok or type(base) ~= "table" or base[tick] == true) then store[tick] = true end
		end
	end
	Keep(db, db.liveProfile or db.profile)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
	local function KeepBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.HeadersOnForImport(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do KeepBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then KeepBackups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.headersCineV1 then return end
	if not ns.newInstall then ns.HeadersOnKeep(ns.db) end
	ns.db.headersCineV1 = true
end

-- Respect Blizzard setting (Plates/FollowGame.lua): on for everyone, players
-- from before too (the user, 2026-12-15: it is a bug fix when on). No step:
-- the three keys are new, so every account, saved profile, built-in and older
-- shared code reads the default, on. (An earlier build of this branch kept it
-- off for old accounts: ns.FollowGameForOld, removed.)

-- The Nameplates rows' Looks (targetArrowLook..., <row>MarkLook...) are part of
-- a profile since 2026-12-13 (Core.lua's MarkRowDefault). Before, the ones in
-- use stayed on whatever was loaded, so that's what each place a profile can
-- come from gets now: the saved profiles, the built-ins not used yet, the
-- reset points, the backups and the deleted profiles' backups. Whatever a
-- player loads next looks as it did. A look already in one was never loaded:
-- dropped. A new install's never. Once.
-- (A built-in still saved under its old name gets no copy of its own: the old
-- one moves over only where there's none, Profiles.lua's ns.InitProfiles, so
-- its settings would be lost. The old one gets the looks, and moves with them.)
-- Cost: once ever, a pass over the keys of each copy.
-- (db: the saved settings; Tools/offline/rowlookupdatematrix.lua hands in pretend ones.)
-- (IsLook(key): which settings. Combat Text Style's texts' own looks too, below.)
local function LiveIntoProfiles(db, IsLook)
	local function Looks(store)
		local found = {}
		for key, value in pairs(store) do
			if IsLook(key) then found[key] = value end
		end
		return found
	end
	local live = Looks(db)
	local function Put(store)
		if type(store) ~= "table" then return end
		for key in pairs(Looks(store)) do store[key] = nil end
		for key, value in pairs(live) do store[key] = value end
	end
	local profiles = type(db.profiles) == "table" and db.profiles or {}
	if next(live) then
		db.profiles = profiles
		for _, profile in ipairs(ns.BUILTIN_PROFILES) do
			local saved = profiles[profile.name] ~= nil
			for _, old in ipairs(profile.oldNames or {}) do saved = saved or profiles[old] ~= nil end
			if not saved then profiles[profile.name] = {} end
		end
	end
	for _, list in ipairs({ profiles, type(db.profileResetPoints) == "table" and db.profileResetPoints or {} }) do
		for _, copy in pairs(list) do
			Put(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function PutBackups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Put(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do PutBackups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then PutBackups(entry.backups) end
	end
end
function ns.RowLooksIntoProfiles(db) LiveIntoProfiles(db, ns.MarkLookKey) end
STEPS[#STEPS + 1] = function()
	if ns.db.rowLooksInProfilesV1 then return end
	if not ns.newInstall then ns.RowLooksIntoProfiles(ns.db) end
	ns.db.rowLooksInProfilesV1 = true
end

-- Combat Text Style's texts' own looks (ct_<text>_<setting>: a school's color, a miss's word...)
-- are part of a profile since 2026-12-16 (CombatTextTexts.lua's CombatTextOwnDefault), as the
-- rows' Looks above, and for the same reason: the ones in use go into every place a profile
-- can come from. Not spells' (ct_sp:...): those were in profiles already, each its own.
-- With Style left out and no copy of its defaults (Modules.lua), a text can't be told from
-- another key: not marked done, so it runs once they're known. Once.
-- Cost: once ever, a pass over the keys of each copy.
-- (Card Tools/audits/2026-12-16-ct-cast-profiles.md; Tools/offline/ctupdatematrix.lua.)
local function TextLook(key)
	return type(key) == "string" and key:sub(1, 3) == "ct_" and key:sub(1, 6) ~= "ct_sp:"
		and ns.DEFAULTS[key] == nil and ns.CombatTextOwnDefault ~= nil and ns.CombatTextOwnDefault(key) ~= nil
end
function ns.TextLooksIntoProfiles(db) LiveIntoProfiles(db, TextLook) end
STEPS[#STEPS + 1] = function()
	if ns.db.textLooksInProfilesV1 then return end
	if ns.DEFAULTS["ct_miss_Show"] == nil then return end
	if not ns.newInstall then ns.TextLooksIntoProfiles(ns.db) end
	ns.db.textLooksInProfilesV1 = true
end

-- The Ticker, Danger and Triumph card types and a battleground's Victory or Defeat card
-- no longer bring in a letterbox bar of their own with none up: they fall to the lower
-- third (2026-12-16, Cards.lua, CardMoments.lua). A player already here keeps the bar they
-- had: the type's No letterbox goes to "bar" where it still followed the shipped look
-- (nil or "default"; a pick of theirs stays), in the saved settings, saved profiles and
-- reset points, and the result card's own-bar flag (cardResultOwnBar, read by
-- CardMoments.lua) goes on. A new install gets none. Once.
-- Cost: once ever, a few keys in each copy.
-- (Card Tools/audits/2026-12-16-card-own-bar-default.md; Tools/offline/cardsondefault.lua.)
STEPS[#STEPS + 1] = function()
	if ns.db.cardOwnBarKeptV1 then return end
	if not ns.newInstall then
		local function Keep(t)
			if type(t) ~= "table" then return end
			for _, style in ipairs({ "ticker", "danger", "triumph" }) do
				local key = "cardLookBarFallback_" .. style
				if t[key] == nil or t[key] == "default" then t[key] = "bar" end
			end
		end
		Keep(ns.db)
		for _, saved in pairs(ns.db.profiles or {}) do
			if type(saved) == "table" then
				Keep(saved)
				Keep(saved.settings)
			end
		end
		for _, point in pairs(ns.db.profileResetPoints or {}) do Keep(point) end
		ns.db.cardResultOwnBar = true
	end
	ns.db.cardOwnBarKeptV1 = true
end

-- The Error messages card shows with no letterbox up too: its words alone at
-- the top (2026-12-20, Cards.lua). A player already here keeps the game's red
-- line: No letterbox saved as "none" where it isn't saved, in the saved
-- settings and saved profiles; not their reset points, so a profile's Reset
-- brings the new one. A new install gets none. Once.
-- Cost: once ever, a key in each copy.
-- (db: the saved settings; Tools/offline/errorcard.lua hands in pretend ones.)
function ns.ErrorCardNoBarOffForOld(db)
	local function Keep(t)
		if type(t) == "table" and t.cardBarFallback_error == nil then t.cardBarFallback_error = "none" end
	end
	Keep(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Keep(saved)
		if type(saved) == "table" then Keep(saved.settings) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.errorCardNoBarKeptV1 then return end
	if not ns.newInstall then ns.ErrorCardNoBarOffForOld(ns.db) end
	ns.db.errorCardNoBarKeptV1 = true
end

-- The Vitality restored card starts higher on the screen (2026-12-23, Cards.lua: Move up 15%).
-- A player already here keeps what they had: Move up saved as "default" (its old start: follows
-- its card type's Move up, then every card's: the middle, unless they moved those) where it isn't
-- set, in the saved settings and saved profiles; not their reset points, so a profile's Reset
-- brings the new one. A new install gets the higher one. Once.
-- Cost: once ever, a key in each copy.
-- (db: the saved settings; Tools/offline/revivedhigher.lua hands in pretend ones.)
function ns.RevivedHigherKeepForOld(db)
	local function Keep(t)
		if type(t) == "table" and t.cardOffsetY_revived == nil then t.cardOffsetY_revived = "default" end
	end
	Keep(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Keep(saved)
		if type(saved) == "table" then Keep(saved.settings) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.revivedHigherKeptV1 then return end
	if not ns.newInstall then ns.RevivedHigherKeepForOld(ns.db) end
	ns.db.revivedHigherKeptV1 = true
end

-- Names' sizes in whole pixels (the Name Style page, 2026-12-18): saved Size and Line2Size shares
-- become SizePx and Line2Px, once, every profile. NameRowLook.lua.
STEPS[#STEPS + 1] = function()
	if ns.MigrateNamePixels then ns.MigrateNamePixels() end
end

-- Size by Flat pixels became Exact pixels (the Size tab, 2026-12-18): a name is its row's Size in pixels;
-- Letter height, Min and Max no longer take part. Every table with Size by Flat has its rows' pixels
-- rewritten to what they drew, so names keep their size. After the step above (it needs SizePx).
STEPS[#STEPS + 1] = function()
	if ns.MigrateNameExactPx then ns.MigrateNameExactPx() end
end

-- Emote Vision's Classic card is the rounded one ("classic2") since 2026-12-18; the first
-- Classic stays as "classic". The default is the new one, so anyone who has Cinematic and
-- never picked a look would see it change: "classic" is written where none is saved (the
-- live settings, every saved profile, backups, a deleted profile's backups). A new
-- install's never, and not a reset point: a Reset brings the new default. Once.
-- Cost: once ever, a table read per saved profile and backup.
-- (db: the saved settings; Tools/offline/emotelooks.lua hands in pretend ones.)
function ns.EmoteLookOldForOld(db)
	local function Keep(saved)
		if type(saved) == "table" and saved.emoteVisionLook == nil then saved.emoteVisionLook = "classic" end
	end
	Keep(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		if type(copy) == "table" then Keep(type(copy.settings) == "table" and copy.settings or copy) end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.emoteLookKeptV1 then return end
	if not ns.newInstall then
		ns.EmoteLookOldForOld(ns.db)
		-- (With the Style page off the game goes by the default, not the saved look:
		-- EmoteVision.lua's ns.EmoteOpt keeps the old one for them.)
		ns.db.emoteLookOldDefault = true
	end
	ns.db.emoteLookKeptV1 = true
end

-- Roll Vision's card is Classic since 2026-12-21 (RollWindow.lua); the card
-- before is "plain". The default is the new one, so anyone who has Cinematic
-- keeps theirs: "plain" is written where no look is saved, as the Emote card's
-- above. Popup location with it: "down" (under the game's roll frames) since
-- the same day, "right" before, so "right" is written where none is saved (a
-- copy from before "right" was the default got its "down" earlier, RollPlaceOld).
-- A new install's never, and a Reset brings Classic. Once. Cost: once ever, a
-- table read per saved profile and backup.
function ns.RollLookPlainForOld(db)
	local function Keep(saved)
		if type(saved) ~= "table" then return end
		if saved.rollLook == nil then saved.rollLook = "plain" end
		if saved.rollPlace == nil then saved.rollPlace = "right" end
	end
	Keep(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		if type(copy) == "table" then Keep(type(copy.settings) == "table" and copy.settings or copy) end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rollLookKeptV1 then return end
	if not ns.newInstall then
		ns.RollLookPlainForOld(ns.db)
		-- (The Style page off goes by the default: RollWindow.lua keeps plain.)
		ns.db.rollLookOldDefault = true
	end
	ns.db.rollLookKeptV1 = true
end

-- Roll Vision's Party and Raid tabs lost their switches (2026-12-21): a group
-- that was switched off has its four qualities set to Off instead, and the
-- switch put back on, so the same rolls show. The settings, saved profiles and
-- backups. Once. Cost: once ever, a few reads per saved profile.
-- (settings: a saved settings table; Tools/offline/rolllooks.lua hands in one.)
function ns.RollGroupSwitchesToOff(settings)
	if type(settings) ~= "table" then return end
	for number, group in ipairs({ "Party", "Raid" }) do
		local key = "tabOn:Roll Vision:" .. number
		if settings[key] == false then
			for _, quality in ipairs({ "Uncommon", "Rare", "Epic", "Legendary" }) do
				settings["rollShow" .. group .. quality] = "off"
			end
			settings[key] = true
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rollGroupSwitchesV1 then return end
	local db = ns.db
	ns.RollGroupSwitchesToOff(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		if type(copy) == "table" then ns.RollGroupSwitchesToOff(type(copy.settings) == "table" and copy.settings or copy) end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.RollGroupSwitchesToOff(backup.settings) end
		end
	end
	db.rollGroupSwitchesV1 = true
end

-- Auto picks French (AZERTY) on a French game from 2026-12-20; before, US. Whoever has the Keyboard
-- Map on keeps US (the settings and saved profiles with it on and no layout picked); they can pick
-- French on its page. A new install, and a map never turned on, get French. Once.
-- Cost: once ever, a table read per saved profile.
-- (db: the saved settings; Tools/offline/keyboardazerty.lua hands in pretend ones.)
function ns.KeyboardLayoutKeptForOld(db)
	local function Keep(t)
		if type(t) == "table" and t.keyboardMap == true and (t.kbLayout == nil or t.kbLayout == "auto") then
			t.kbLayout = "us"
		end
	end
	Keep(db)
	for _, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Keep(saved)
		if type(saved) == "table" then Keep(saved.settings) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.kbLayoutKeptV1 then return end
	if not ns.newInstall and GetLocale() == "frFR" then ns.KeyboardLayoutKeptForOld(ns.db) end
	ns.db.kbLayoutKeptV1 = true
end

-- Smart's marks showed only by Nameplate Style's Show in row until v2.1.67
-- took it away, and nothing in it was ticked to start with: players who had
-- never seen a mark got them over their NPCs. Smart goes off, once, where
-- that row could show nothing (or its Style tab was off), so it looks as it
-- did. A row with Always, a tick or a rule of its own keeps Smart. Live
-- settings, saved profiles, reset points and backups.
-- (The "Cinema: nameplates" module gave the row its Always, and a saved copy
-- holds only what differed from that. v2.1.67 and .68 stopped writing it, so a
-- live false there may be theirs: left alone.)
-- Cost: once ever, a few table reads per saved copy.
-- (db: the saved settings; Tools/offline/smartrowoffmatrix.lua hands in pretend ones.)
local MARK_ROW = "platemark:show"
local MARK_LISTS = { "cineShow", "cineModeShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow", "rowFollow" }
function ns.SmartOffWhereNeverShown(db)
	local function Ticked(store)
		local rule = type(store.frameRules) == "table" and store.frameRules[MARK_ROW]
		if rule and rule ~= "" then return true end
		for _, key in ipairs(MARK_LISTS) do
			if type(store[key]) == "table" and store[key][MARK_ROW] then return true end
		end
		return false
	end
	-- (name: the profile it's a copy of, nil for a backup, stored whole.)
	local function Off(store, name, live)
		if type(store) ~= "table" or store.plateMarks == false then return end
		if store["tabOn:Nameplates:PlateStyleShow"] ~= false then
			if store.targetArrowAlways == true or Ticked(store) then return end
			if (live or store.targetArrowAlways == nil) and name and ns.ProfileHasModule
				and ns.ProfileHasModule(name, "pure-plates") then return end
		end
		store.plateMarks = false
	end
	local function Settings(copy)
		return type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy
	end
	Off(db, db.liveProfile or db.profile, true)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do Off(Settings(copy), name) end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Off(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in ipairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.smartRowOffV1 then return end
	if not ns.newInstall then ns.SmartOffWhereNeverShown(ns.db) end
	ns.db.smartRowOffV1 = true
end

-- Turning, Sway, Mouse and Wheel moved off the Shoulder Cam page onto a Controls page of their own,
-- and run with the Shoulder Cam on or off (the user, 2026-12-22). Until then each was off with the
-- Shoulder Cam: a profile with it off has its four tab switches saved off, so the update turns
-- nothing on for them (the Shoulder Cam on: nothing changes). The tab switches keep their names.
-- The Shoulder Cam page's saved open tab (an index: Shoulder, Turning, Sway, Mouse, Wheel, Follow
-- HUD, Cameras, Calibrate) follows the move: one of the four moves to the Controls page's own
-- (its place minus one), the three after them four back. Their settings and saved profile copies.
-- Cost: once, a few keys per profile.
-- (db: the saved settings; Tools/offline/controlsmove.lua.)
function ns.ControlsFromShoulderCam(db)
	local KEYS = { "tabOn:Shoulder Cam/page:turning", "tabOn:Shoulder Cam/page:headsway",
		"tabOn:Shoulder Cam/page:mouselook", "tabOn:Shoulder Cam/page:wheelzoom" }
	local function Follow(store)
		if type(store) ~= "table" then return end
		local on = store.shoulderCam
		if on == nil then on = ns.DEFAULTS.shoulderCam end
		if not on then
			for _, key in ipairs(KEYS) do store[key] = false end
		end
		local open = type(store.sectionsOpen) == "table" and store.sectionsOpen["Shoulder Cam/page"]
		if type(open) == "number" then
			if open >= 2 and open <= 5 then
				store.sectionsOpen["Controls/page"] = open - 1
				store.sectionsOpen["Shoulder Cam/page"] = 1
			elseif open >= 6 then
				store.sectionsOpen["Shoulder Cam/page"] = open - 4
			end
		end
	end
	Follow(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Follow(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
	end
	-- (The reset points too: restoring an old one with the Shoulder Cam off must not turn the four on.)
	for _, point in pairs(type(db.profileResetPoints) == "table" and db.profileResetPoints or {}) do
		Follow(type(point) == "table" and type(point.settings) == "table" and point.settings or point)
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.controlsPageV1 then return end
	if not ns.newInstall then ns.ControlsFromShoulderCam(ns.db) end
	ns.db.controlsPageV1 = true
end
-- v2.1.71 ran the step above without the reset points (this one's loop was added after it shipped):
-- a profile's reset point with the Shoulder Cam off gets the four switches saved off here too, so
-- restoring it turns nothing on. Only the switches: the open tab was moved once, a reset point saved
-- since then already follows the new layout. Cost: once, a few keys per reset point.
-- (A reset point saved after the move has Turning or Mouse Look on as no key at all, on being
-- their start, so it looks like an old one: left alone when the profile it belongs to has either
-- on now. The first step saved both off there, so only the player can have turned one on.)
-- (Tools/offline/controlsmove.lua.)
function ns.ControlsResetPointsFromShoulderCam(db)
	local KEYS = { "tabOn:Shoulder Cam/page:turning", "tabOn:Shoulder Cam/page:headsway",
		"tabOn:Shoulder Cam/page:mouselook", "tabOn:Shoulder Cam/page:wheelzoom" }
	local function TurnedOnSince(name)
		local own = type(db.profiles) == "table" and db.profiles[name]
		if type(own) == "table" and type(own.settings) == "table" then own = own.settings end
		if name == db.liveProfile then own = db end -- (the one in use: its settings are the live ones)
		-- (Its Shoulder Cam on: the first step wrote nothing there, so its tabs say nothing about the point.)
		if type(own) ~= "table" then return false end
		local cam = own.shoulderCam
		if cam == nil then cam = ns.DEFAULTS.shoulderCam end
		return not cam and (own[KEYS[1]] ~= false or own[KEYS[3]] ~= false)
	end
	for name, point in pairs(type(db.profileResetPoints) == "table" and db.profileResetPoints or {}) do
		local store = type(point) == "table" and type(point.settings) == "table" and point.settings or point
		if type(store) == "table" and not TurnedOnSince(name) then
			local on = store.shoulderCam
			if on == nil then on = ns.DEFAULTS.shoulderCam end
			if not on then
				for _, key in ipairs(KEYS) do
					if store[key] == nil then store[key] = false end
				end
			end
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.controlsPageV2 then return end
	if not ns.newInstall then ns.ControlsResetPointsFromShoulderCam(ns.db) end
	ns.db.controlsPageV2 = true
end

-- Overlapping Smart rules combine since 2026-12-24 (Core's plateSmartCombine), for new installs and a
-- Reset only: combining changes what an existing setup's plates look like, so a player from before
-- stays on First one wins, in the live settings, every saved profile, reset point, backup and deleted
-- profile (a built-in that says it itself: its own). Cost: once ever, one key per saved profile.
-- (db: the saved settings; Tools/offline/platetypes.lua hands in pretend ones.)
function ns.PlateCombineOffForOld(db)
	db.plateSmartCombine = false
	local function Keep(saved)
		if type(saved) ~= "table" then return end
		local store = type(saved.settings) == "table" and saved.settings or saved
		if store.plateSmartCombine == nil then store.plateSmartCombine = false end
	end
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, saved in pairs(type(list) == "table" and list or {}) do Keep(saved) end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in ipairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.plateSmartCombineV1 then return end
	if not ns.newInstall then ns.PlateCombineOffForOld(ns.db) end
	ns.db.plateSmartCombineV1 = true
end

-- Teleport Vision has the camera since 2026-12-24 (CameraRows.lua's PageCast): the Departing scene's row
-- is off the Scenes page, the page's Camera switch plays it, and the portal no longer waits for it.
-- What a player sees stays: a profile playing the camera without the vision gets the page on with only
-- its camera; one with the scene off gets Camera off (the portal its switch says is on plays now: the
-- user, 2026-12-24); one that made the scene its own (a script or a copy, a When, its triggers), or with
-- Visions off or not loaded, keeps it on the Scenes page. With Auto Cams off no scene played: Camera off
-- too. With Enable Cameras off nothing played: only the scene's own off is read. Every saved profile, reset point and backup too. Its old settings are left
-- as they were, unread. Cost: once ever, a profile's base each (a few ms).
-- (t: a profile's settings, live or saved; base: what it saves against. Tools/offline/teleportpagematrix.lua.)
function ns.TeleportPageFromScene(t, base, visionsLoaded)
	if type(t) ~= "table" then return end
	base = base or ns.DEFAULTS
	local function V(key)
		if t[key] ~= nil then return t[key] end
		return base[key]
	end
	local rows = type(t.cameraRows) == "table" and t.cameraRows or {}
	local function Listed(name, key) return ("," .. tostring(rows[name] or "") .. ","):find("," .. key .. ",", 1, true) ~= nil end
	local function Off(key)
		return V("sceneOff" .. key) == true or V("event" .. key .. "Camera") == "none" or rows[key .. ".off"] == true
			or Listed("deleted", key) or Listed("dropped", key)
	end
	-- Its own: a copy, a scene or a When of its own, its triggers, or the two casts set apart.
	local own = Off("Hearth") ~= Off("Teleport") or V("eventHearthMusic") ~= V("eventTeleportMusic")
		or V("eventHearthCine") ~= V("eventTeleportCine")
	for _, key in ipairs({ "Hearth", "Teleport" }) do
		if rows["scene:" .. key] ~= nil then own = true end
		if ("," .. tostring(rows.order or "") .. ","):find("," .. key .. "[2-5],") then own = true end
		for name, value in pairs(rows) do
			if type(name) == "string" and name:find("^" .. key .. "%.") and name ~= key .. ".off" and value ~= nil then own = true end
		end
		for _, list in ipairs({ "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow",
			"worldShow", "cityShow", "groupShow", "instanceShow", "frameRules", "rowFollow" }) do
			if type(t[list]) == "table" and t[list]["trig:" .. key] ~= nil then own = true end
		end
	end
	local plays = not Off("Hearth") and V("cameraScenes") ~= false and V("cameraAuto") ~= false
	if own or plays and (visionsLoaded == false or V("visionsAll") == false) then
		t.teleportVisionScene, t.teleportVisionCamera = true, false
	elseif not plays then
		t.teleportVisionCamera = false
	elseif not V("teleportVision") and V("cameraModes") ~= false then
		t.teleportVision, t.teleportVisionCamera = true, true
		t.teleportVisionPortal, t.teleportVisionEdges = false, false
		t.teleportVisionHideCast, t.teleportVisionFadeTooltip = false, false
	else
		t.teleportVisionCamera = true
	end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.teleportPageV1 then return end
	if not ns.newInstall then
		local loaded = ns.ModuleWanted("visions")
		-- (Its base for a scene off there, Auto-Hide UI's: ns.RawProfileBase.)
		local bases = {}
		local function Base(name)
			bases[name] = bases[name] or ns.RawProfileBase(name)
			return bases[name]
		end
		local function Settings(copy)
			return type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy
		end
		ns.TeleportPageFromScene(db, ns.DEFAULTS, loaded)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for name, copy in pairs(type(list) == "table" and list or {}) do
				ns.TeleportPageFromScene(Settings(copy), Base(name), loaded)
			end
		end
		local function Backups(list) -- (saved against the defaults, whatever the profile: ns.BackupProfile)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then ns.TeleportPageFromScene(backup.settings, ns.DEFAULTS, loaded) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in ipairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.teleportPageV1 = true
end

-- Ten themes' portals have colors of their own since 2026-12-24 (TeleportVision.lua's PORTAL_COLORS): a
-- profile whose portal is on keeps the ones it had (the user), till a color is picked on its page, Auto
-- too. After the step above, which can turn the page on for its camera alone (its portal off: not kept).
-- Every saved profile, reset point and backup too. Cost: once ever, one key per profile.
-- (t, base: as ns.TeleportPageFromScene's. Tools/offline/teleportcolors.lua.)
function ns.TeleportKeepColors(t, base)
	if type(t) ~= "table" then return end
	base = base or ns.DEFAULTS
	local function V(key)
		if t[key] ~= nil then return t[key] end
		return base[key]
	end
	if V("teleportVision") and V("teleportVisionPortal") ~= false and t.teleportVisionOldColors == nil then
		t.teleportVisionOldColors = true
	end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.teleportColorsV1 then return end
	if not ns.newInstall then
		-- (Live settings already have the new key's default filled in.)
		db.teleportVisionOldColors = nil
		ns.TeleportKeepColors(db, ns.DEFAULTS)
		if db.teleportVisionOldColors == nil then db.teleportVisionOldColors = false end
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for name, copy in pairs(type(list) == "table" and list or {}) do
				if type(copy) == "table" then
					ns.TeleportKeepColors(type(copy.settings) == "table" and copy.settings or copy, ns.RawProfileBase(name))
				end
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then ns.TeleportKeepColors(backup.settings, ns.DEFAULTS) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in ipairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.teleportColorsV1 = true
end

-- Names start on the Game theme since 2026-12-25 (NameThemes.lua; before, "main": the main theme's own
-- names). Whoever is here already keeps following it: "main" written where a saved copy left it out as the
-- default: the live settings (they hold it already), saved profiles, reset points, backups, a deleted
-- profile's too, and older shared codes (Profiles/Share.lua). Their names look as they did.
-- Cost: once ever, one key per saved copy.
-- (db: the saved settings; Tools/offline/namethemepick.lua hands in pretend ones.)
function ns.NameThemeMainForImport(settings)
	if type(settings) == "table" and settings.nameTheme == nil then settings.nameTheme = "main" end
end
function ns.NameThemeKeepMain(db)
	local Keep = ns.NameThemeMainForImport
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.nameThemeKeepV1 then return end
	if not ns.newInstall then ns.NameThemeKeepMain(ns.db) end
	ns.db.nameThemeKeepV1 = true
end

-- The flight's progress line stays up the whole way to start with since 2026-12-25 (CardMoments.lua's
-- cardDepartureLineEdges 0; before, 8: only its first and last 8 seconds). New installs and Resets only:
-- 8 written where a saved copy left it out as the default: the live settings (they hold it already), saved
-- profiles, reset points, backups, a deleted profile's too, and older shared codes (Profiles/Share.lua).
-- Cost: once ever, one key per saved copy.
-- (db: the saved settings; Tools/offline/flightlinedefault.lua hands in pretend ones.)
function ns.FlightLineEdgesOldForImport(settings)
	if type(settings) == "table" and settings.cardDepartureLineEdges == nil then settings.cardDepartureLineEdges = 8 end
end
function ns.FlightLineEdgesKeepOld(db)
	local Keep = ns.FlightLineEdgesOldForImport
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.flightLineEdgesOldV1 then return end
	if not ns.newInstall then ns.FlightLineEdgesKeepOld(ns.db) end
	ns.db.flightLineEdgesOldV1 = true
end

-- Names' Service NPCs row starts with Flight masters, Innkeepers, Bankers and Stable masters ticked since
-- 2026-12-25 (Core.lua; before, unticked). New installs and Resets only: off written where a saved copy
-- left them out as the default: the live settings (they hold it already), saved profiles, reset points,
-- backups, a deleted profile's too, and older shared codes (Profiles/Share.lua).
-- Cost: once ever, four keys per saved copy.
-- (db: the saved settings; Tools/offline/servicekindsdefault.lua hands in pretend ones.)
function ns.ServiceKindsOldForImport(settings)
	if type(settings) ~= "table" then return end
	for _, key in ipairs({ "nameServiceFlight", "nameServiceInn", "nameServiceBank", "nameServiceStable" }) do
		if settings[key] == nil then settings[key] = false end
	end
end
function ns.ServiceKindsKeepOld(db)
	local Keep = ns.ServiceKindsOldForImport
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.serviceKindsOldV1 then return end
	if not ns.newInstall then ns.ServiceKindsKeepOld(ns.db) end
	ns.db.serviceKindsOldV1 = true
end

-- Far names two thirds of the near size on both clients (the user, 2026-12-25: "Both clients, far names
-- at two thirds"). Saves hold the old start, 0.8, whether picked or not, so everyone on it moves along;
-- 0.9, 0.65 and 1 were only ever picked, and stay. On retail it was saved but never used. The live
-- settings, saved profiles, reset points and backups; a shared code that names 0.8 is a pick.
-- Cost: once ever, one key per saved copy.
-- (db: the saved settings; Tools/offline/farnamesmove.lua hands in pretend ones.)
function ns.FarNamesMove(db)
	local function Move(settings)
		if type(settings) == "table" and settings.plateNameFarStep == 0.8 then settings.plateNameFarStep = 0.67 end
	end
	Move(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			Move(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Move(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.farNamesTwoThirdsV1 then return end
	if not ns.newInstall then ns.FarNamesMove(ns.db) end
	ns.db.farNamesTwoThirdsV1 = true
end

-- Unit Frames' Style is one page since 2026-12-26 (Tools/unit-frames-one-page-plan.md): a unit frame's or a
-- cast bar's own look is only what was changed on it, the rest goes by All frames' or All cast bars'. Before,
-- it was a whole copy of Default's, filled in for everyone. So: with a look of its own (its gate on), what's
-- the same as Default's now goes, and the rest stays; without one, the copy nothing read goes. Colors go or
-- stay by threes, a border with its size and color. Also: cast bars start on All cast bars' look (the game's
-- before: written where left out); your cast bar's width counts whatever its look (back to the game's where it
-- didn't); your bar's page is on the Cast Bars tab, under its switch (that one off with yours on: on, with
-- the others left to the game). Nothing looks different: Tools/offline/ownlooksmatrix.lua.
-- The live settings, saved profiles, reset points, backups and older shared codes.
-- Cost: once ever, ~300 keys per saved copy.
local OWN_LOOKS = { { kind = "uf", gate = "ufOwn_", ids = { "PLAYER", "TARGET", "FOCUS", "PET", "TOT", "PARTY" } },
	{ kind = "plateCast", gate = "plateCastOwn_", ids = { "PLAYER", "TARGET", "BOSS" } } }
local function OwnLookGroups(kind)
	local groups, byStem = {}, {}
	ns.EachOwnLookKey(kind, function(key)
		local stem = ns.OwnLookBorder(key)
		if not stem and key:find("[RGB]$") then
			stem = key:sub(1, -2)
			for _, part in ipairs({ "R", "G", "B" }) do if ns.DEFAULTS[stem .. part] == nil then stem = nil break end end
			-- (rfGround, its opacity, isn't rfGroundR's color.)
			if stem and type(ns.DEFAULTS[stem]) == "number" then stem = stem .. " color" end
		end
		stem = stem or key
		if not byStem[stem] then
			byStem[stem] = {}
			groups[#groups + 1] = byStem[stem]
		end
		table.insert(byStem[stem], key)
	end)
	return groups
end
-- One saved copy's own looks, of these kinds (base: what it leaves out is as there; nil: the defaults).
local function OwnLooksLess(store, base, looks)
	local kept = type(store.styleThemeKept) == "table" and store.styleThemeKept or nil -- (before the last theme pick, for its Undo)
	local function Live(key, default)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = default end
		return value
	end
	local function Before(key, default)
		local value = kept[key]
		if value == nil or value == "default" then return Live(key, default) end
		return value
	end
	for _, look in ipairs(looks) do
		local groups = OwnLookGroups(look.kind)
		for _, id in ipairs(look.ids) do
			local gate = look.gate .. id
			local views = {}
			if Live(gate, false) then views[1] = Live end
			if kept and Before(gate, false) then views[#views + 1] = Before end
			local any = false
			for _, group in ipairs(groups) do
				local same = true
				for _, Get in ipairs(views) do
					for _, key in ipairs(group) do
						local default = ns.DEFAULTS[key]
						if Get(ns.OwnLookKey(key, id), default) ~= Get(key, default) then same = false end
					end
					-- (A border's size and color only count with one of your own, or General's.)
					local border = ns.OwnLookBorder(group[1])
					if border and not same then
						local kind, all = Get(ns.OwnLookKey(border, id), "general"), Get(border, "general")
						if kind == all and kind ~= "custom" then same = true end
					end
				end
				for _, key in ipairs(group) do
					local own = ns.OwnLookKey(key, id)
					if same then
						store[own] = nil
						if kept then kept[own] = nil end
					else
						any = true
						store[own] = Live(own, ns.DEFAULTS[key])
						if kept and kept[own] == "default" then kept[own] = nil end
					end
				end
			end
			if not any and Live(gate, false) then store[gate] = false end
			if kept and look.kind == "plateCast" then kept[gate] = Live(gate, false) end
			store[look.kind .. "Started_" .. id] = nil
			for _, part in ipairs({ "Size", "R", "G", "B" }) do
				if look.kind ~= "plateCast" then store[look.kind .. "Border" .. part .. "_" .. id] = nil end
			end
		end
	end
end
function ns.OwnLooksForImport(store, base)
	if type(store) ~= "table" then return end
	local function Live(key, default)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = default end
		return value
	end
	-- (Your bar's width first: it asks the gate as it was.)
	-- (Never saved: it was the game's. What it's left out against already starts on.)
	if not (store.plateCastOn_PLAYER and Live("plateCastOwn_PLAYER", false)) then
		if Live("plateCastPlayerWidth", 1) ~= 1 then store.plateCastPlayerWidth = 1 end
		if Live("plateCastPlayerWidthUnit", "pct") ~= "pct" then store.plateCastPlayerWidthUnit = "pct" end
	end
	OwnLooksLess(store, base, OWN_LOOKS)
	for _, id in ipairs({ "PLAYER", "TARGET", "BOSS" }) do
		if store["plateCastOn_" .. id] == nil then store["plateCastOn_" .. id] = false end
	end
	if Live("unitCastStyle", true) == false and Live("playerCastStyle", true) ~= false then
		local yours = store.plateCastOn_PLAYER or Live("playerCastName", "game") ~= "game" or Live("playerCastTimer", false)
		if yours then
			store.unitCastStyle, store.plateCastOn_TARGET, store.plateCastOn_BOSS = true, false, false
		end
	end
end
-- Raid Frames' Style is one page too since 2026-12-26 (Tools/raid-frames-one-page-plan.md): the raid's, the party's
-- and the arena's own looks the same way, once, in the same saves. Nothing looks different:
-- Tools/offline/raidlooksmatrix.lua. Cost: once ever, ~90 keys per saved copy.
local RAID_LOOKS = { { kind = "rf", gate = "rfOwn_", ids = { "RAID", "PARTY", "ARENA" } } }
function ns.RaidLooksForImport(store, base)
	if type(store) == "table" then OwnLooksLess(store, base, RAID_LOOKS) end
end
-- (convert: which of the two; the unit frames' and cast bars' left out.)
function ns.OwnLooksForOld(db, convert)
	local Convert = convert or ns.OwnLooksForImport
	local function Base(name)
		local ok, base = pcall(ns.RawProfileBase, name)
		return ok and type(base) == "table" and base or nil
	end
	Convert(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, Base(name))
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Convert(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.ownLooksV1 then return end
	if not ns.newInstall then
		-- (Style left out: once it's back, its defaults are what's compared.)
		if not ns.ModuleLoaded("style") then return end
		ns.OwnLooksForOld(ns.db)
	end
	ns.db.ownLooksV1 = true
end

-- The Letterbox, Weather and Graphics Boost pages are one page each since 2026-12-26 (Atmosphere/VisualsPages.lua),
-- with no Style tabs: what each player sees stays as it was.
-- 1. The Style tab off, or Enable Style: they saw the plain look. Its settings go to the defaults, its switch on: from
--    then on the look is the page's. (Style left out: Enable Style already didn't count.)
-- 2. The Letterbox page on with its row's hidden switch off: no bars. The page off, the row's switch on. (Left as it
--    is with bars for new places, or Chat Cam's Ultra immersive: they need the page on.) Both written: the
--    defaults swapped (page on and row off before, Core.lua).
-- 3. A Graphics Boost tab off: its settings unticked. The tab's per profile, the settings the computer's: only
--    the live profile's counts.
-- Live settings, saved profiles, reset points, backups, deleted profiles' backups, older shared codes. Once.
-- Cost: once ever, a base per saved profile and reset point. (Tools/offline/effectpagesmatrix.lua.)
local EFFECT_PAGES_OLD = { letterboxPage = true, letterbox = false }
local LETTERBOX_LOOK = { "letterboxSizeBy", "letterboxAspect", "letterboxSize", "letterboxSizeBottom", "letterboxLinked",
	"letterboxColor", "letterboxR", "letterboxG", "letterboxB", "letterboxAlpha", "letterboxEdge", "letterboxFeather",
	"letterboxLine", "letterboxLineR", "letterboxLineG", "letterboxLineB", "letterboxMotion", "letterboxTime" }
local WEATHER_LOOK = { "weatherBlendTime" }
for _, kind in ipairs({ "Rain", "Snow", "Sandstorm" }) do
	for _, part in ipairs({ "R", "G", "B" }) do WEATHER_LOOK[#WEATHER_LOOK + 1] = "weather" .. kind .. part end
end
function ns.EffectPagesForImport(store, base)
	if type(store) ~= "table" then return end
	local function Live(key)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = EFFECT_PAGES_OLD[key] end
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	local styleOff = ns.ModuleLoaded("style") and Live("styleGeneral") == false
	for switch, look in pairs({ letterboxStyle = LETTERBOX_LOOK, weatherStyle = WEATHER_LOOK }) do
		if styleOff or Live(switch) == false then
			for _, key in ipairs(look) do
				if Live(key) ~= ns.DEFAULTS[key] then store[key] = ns.DEFAULTS[key] end
			end
			if Live(switch) == false then store[switch] = true end
		end
	end
	local page, row = Live("letterboxPage"), Live("letterbox")
	if page and not row and not Live("letterboxOnDiscover") and not Live("chatCamImmersive") then
		page, row = false, true
		store.letterboxKeyAlone = true -- (the letterbox key brought bars in with just the page on: still does)
	end
	store.letterboxPage, store.letterbox = page and true or false, row and true or false
end
local GRAPHICS_TAB = { ["Ground clutter"] = 1, ["Land and buildings"] = 1, ["Objects and creatures"] = 1, ["Shadows"] = 1,
	["Sky and weather"] = 2, ["Water"] = 2, ["Effects"] = 3, ["HDR"] = 4, ["Camera and nameplates"] = 5 }
function ns.EffectPagesForOld(db)
	local Convert = ns.EffectPagesForImport
	-- (The old defaults in place while it's worked out: a built-in's "every page off" passes over a page that's
	-- off by default, so Blank Slate and Auto-Hide UI read as having had the Letterbox page on.)
	local function Base(name)
		local defaults, now = ns.DEFAULTS, {}
		for key, value in pairs(EFFECT_PAGES_OLD) do now[key], defaults[key] = defaults[key], value end
		local ok, base = pcall(ns.RawProfileBase, name)
		for key, value in pairs(now) do defaults[key] = value end
		return ok and type(base) == "table" and base or nil
	end
	Convert(db, Base(db.liveProfile or db.profile))
	for _, setting in ipairs(ns.GRAPHICS_PLUS) do
		if db["tabOn:Graphics+/tab:" .. (GRAPHICS_TAB[setting.group] or 0)] == false and db[setting.key] ~= nil then
			db[setting.key .. "On"] = false
		end
	end
	for tab = 1, 5 do db["tabOn:Graphics+/tab:" .. tab] = nil end
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, Base(name))
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Convert(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.effectPagesV1 then return end
	if not ns.newInstall then ns.EffectPagesForOld(ns.db) end
	ns.db.effectPagesV1 = true
end

-- Personal Resources' Style dresses a WoW Forever druid's second mana bar too since 2026-12-26 (prdFormMana). With the
-- page on already it stays the game's, as they had it, till they change something on the page (Style/PersonalPage.lua).
-- The live settings, saved profiles, reset points, backups and older shared codes. Off: nothing written, there's no
-- look of theirs to keep. Tools/offline/prdformmatrix.lua. Cost: once ever, a base per saved profile and reset point.
function ns.PersonalFormForImport(store, base)
	if type(store) ~= "table" or store.prdFormMana ~= nil then return end
	local on = store.prdStyle
	if on == nil and base then on = base.prdStyle end
	if on == nil then on = ns.DEFAULTS.prdStyle end
	if on then store.prdFormMana = false end
end
function ns.PersonalFormForOld(db, convert)
	local Convert = convert or ns.PersonalFormForImport
	local function Base(name)
		local ok, base = pcall(ns.RawProfileBase, name)
		return ok and type(base) == "table" and base or nil
	end
	Convert(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, Base(name))
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Convert(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.personalFormV1 then return end
	if not ns.newInstall then
		-- (Style left out: its defaults aren't there to go by till it's back.)
		if not ns.ModuleLoaded("style") then return end
		ns.PersonalFormForOld(ns.db)
	end
	ns.db.personalFormV1 = true
end

-- Personal Resources' mana bar and power bar each have a gradient and a direction of their own since 2026-12-25: the mana
-- bar went by the power bar's, and both by the health bar's direction. Theirs start as what they went by, wherever that's
-- said. Same places as the step above. Tools/offline/prdgradkeep.lua. Cost: once ever.
local MANA_GRAD = { prdManaGradient = "prdPowerGradient", prdManaGradR = "prdPowerGradR", prdManaGradG = "prdPowerGradG",
	prdManaGradB = "prdPowerGradB", prdManaGradDir = "prdGradDir", prdPowerGradDir = "prdGradDir" }
function ns.PersonalGradForImport(store)
	if type(store) ~= "table" then return end
	for key, from in pairs(MANA_GRAD) do
		if store[key] == nil then store[key] = store[from] end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.personalManaGradV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, ns.PersonalGradForImport) end
	ns.db.personalManaGradV1 = true
end

-- Combat Text's and Text on You's Style pages, one page each since 2026-12-25: their tabs' switches ("tabOn:...") and the
-- switches over every text (All texts, all damage) are gone from them. A save with one off keeps what it showed: General off
-- is the page off; Look off, or All texts, is no numbers of ours (Who draws it None; a pet's "The game's in groups" stays,
-- its own numbers off); Damage's off takes the pet's under it too. On Text on You: Look or Kinds off drew those as they
-- start, so they do. The Spells tab's switch stays (Your spells' own). The live settings, saved profiles, reset points,
-- backups and older shared codes. Tools/offline/combattextpagesmatrix.lua. Cost: once ever, a base per profile.
function ns.CombatTextPagesForImport(store, base)
	if type(store) ~= "table" then return end
	local CT, YOU = "tabOn:Combat Text Style/page:", "tabOn:Self Text Style/page:"
	local function Now(key)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	-- (Back as it starts: gone from the save, or said where its built-in says otherwise.)
	local function Start(key)
		store[key] = nil
		local start = ns.DEFAULTS[key]
		if base and base[key] ~= nil and base[key] ~= start then store[key] = start == nil and true or start end
	end
	local function None(kind, key)
		local by = Now(key)
		if by == "group" then store["ct_" .. kind .. "_Show"] = false
		elseif by ~= "game" and by ~= "none" then store[key] = "none" end
	end
	if Now(CT .. 1) == false then store.combatTextStyle = false end
	if Now(CT .. 2) == false or Now("ct_all_Show") == false or Now("combatTextNumbers") == false then
		None("damage", "combatTextDamageBy")
		None("heal", "combatTextHealBy")
		None("pet", "combatTextPetBy")
	elseif Now("ct_damage_Show") == false then
		None("damage", "combatTextDamageBy")
		None("pet", "combatTextPetBy")
	end
	for _, key in ipairs({ CT .. 1, CT .. 2, "ct_all_Show", "combatTextNumbers", "ct_damage_Show" }) do
		if Now(key) == false then Start(key) end
	end
	if Now(YOU .. 1) == false then store.selfTextStyle = false end
	if Now(YOU .. 2) == false then
		for _, key in ipairs({ "selfTextFont", "selfTextEdge", "selfTextSize", "selfTextCrit", "selfTextShadow", "selfTextFade" }) do Start(key) end
	end
	if Now(YOU .. 3) == false then
		for key in pairs(ns.DEFAULTS) do if type(key) == "string" and key:find("^selfText_") then Start(key) end end
	end
	for i = 1, 3 do if Now(YOU .. i) == false then Start(YOU .. i) end end
end
function ns.CombatTextPagesForOld(db)
	local Convert = ns.CombatTextPagesForImport
	local function Base(name)
		local ok, base = pcall(ns.RawProfileBase, name)
		return ok and type(base) == "table" and base or nil
	end
	Convert(db)
	-- (The live settings hold every setting: what's back as it starts is said.)
	for _, key in ipairs({ "ct_all_Show", "combatTextNumbers" }) do if db[key] == nil then db[key] = ns.DEFAULTS[key] end end
	for key, value in pairs(ns.DEFAULTS) do
		if type(key) == "string" and key:find("^selfText") and db[key] == nil then db[key] = value end
	end
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, Base(name))
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Convert(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.combatTextPagesV1 then return end
	if not ns.newInstall then
		-- (Style left out: its defaults aren't there to go by till it's back.)
		if not ns.ModuleLoaded("style") then return end
		ns.CombatTextPagesForOld(ns.db)
	end
	ns.db.combatTextPagesV1 = true
end

-- Range Vision is one page since 2026-12-25 (Visions/RangePage.lua): one spell for the page, its rows following it, and its
-- looks' settings beside them, no Look page with a switch of its own. An existing player sees what they saw:
-- * Spells: every row asked your longest attack ("auto") till one was picked. The page's is what the first row in use asked,
--   the rows asking the same follow it, another's pick stays its own. (Never the new Auto, by your talents: that can be
--   another spell.) rangeHintSpell<CLASS>, the page's now, held the one spell from before the places (2026-12-11): unread since.
-- * The Look page off, or Enable Style, which it isn't under now: every look drew as it starts, so it does. One of its four
--   parts off: that part as it was off. (Mark off with words still showing stays its switch: no setting says that.)
-- The live settings, saved profiles, reset points, backups and older shared codes. Tools/offline/rangekeepmatrix.lua, and
-- rangepagekeep.lua. Cost: once ever, a base per saved profile and reset point.
function ns.RangePageForImport(store, base)
	if type(store) ~= "table" then return end
	local DEFAULTS, slots = ns.DEFAULTS, ns.RANGE_SLOTS_OF
	local function Now(key)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = DEFAULTS[key] end
		return value
	end
	local function Put(key, value)
		if Now(key) ~= value then store[key] = value end
	end
	-- The rows in use, in the page's order.
	local used, all = {}, {}
	for _, type_ in ipairs(ns.RANGE_TYPES) do
		for i, slot in ipairs(slots[type_]) do
			all[#all + 1] = slot
			if i == 1 or Now("rangeCopy" .. slot) == true then
				local on
				if type_ == "Self" then on = Now("rangeLookSelfHighlight") == true
				elseif type_ == "Sound" then
					on = (tonumber(Now(ns.RANGE_SOUND_KEYS.into[slot])) or 0) ~= 0 or (tonumber(Now(ns.RANGE_SOUND_KEYS.out[slot])) or 0) ~= 0
				else on = Now(ns.RANGE_ROW_CHOICE[slot]) ~= "none" end
				if on then used[#used + 1] = slot end
			end
		end
	end
	for key in pairs(DEFAULTS) do
		local class = type(key) == "string" and key:match("^rangeHintSpell(%u+)$")
		if class then
			local function Asked(slot)
				local value = Now("rangePlaceSpell" .. slot .. class)
				if value == nil or value == "page" or value == "talents" then return "auto" end
				return value
			end
			local isUsed, page = {}, Asked(used[1] or "You")
			for _, slot in ipairs(used) do isUsed[slot] = true end
			for _, slot in ipairs(all) do
				local value = Asked(slot)
				-- (A place not in use, no spell picked: the page's, once it is.)
				if value == page or value == "auto" and not isUsed[slot] then value = "page" end
				Put("rangePlaceSpell" .. slot .. class, value)
			end
			store[key] = page
		end
	end
	-- (Its old Alerts tab off, a switch the page hasn't any more: the page's own off instead. The user, 2026-12-26.)
	local ALERTS = "tabOn:" .. ns.RANGE_ALERTS_TABS .. ":1"
	if Now(ALERTS) == false then
		Put("handleRangeHint", false)
		Put(ALERTS, true)
	end
	-- Its looks.
	local PART = "tabOn:" .. ns.RANGE_STYLE_TABS .. ":"
	local styleOff = ns.ModuleLoaded("style") and Now("styleGeneral") == false
	if styleOff or Now("rangeHintStyle") == false then
		local apart = {} -- (the rows' own choices and ticks: no look's settings)
		for _, tick in ipairs(ns.RANGE_LOOK_TICKS or {}) do apart[tick.key] = true end
		for _, choice in ipairs(ns.RANGE_LOOK_CHOICES or {}) do apart[choice.key] = true end
		for _, key in pairs(ns.RANGE_ROW_CHOICE) do apart[key] = true end -- (every further row's too: rangeLookClick2 to 4)
		for key in pairs(ns.RANGE_STYLE_TAB_OF) do Put(key, DEFAULTS[key]) end
		for id in pairs(ns.RANGE_LOOK_STYLE) do
			local prefix = "rangeLook" .. id
			for key, start in pairs(DEFAULTS) do
				if type(key) == "string" and #key > #prefix and key:sub(1, #prefix) == prefix and not apart[key] then Put(key, start) end
			end
		end
		for n = 1, 4 do Put(PART .. n, true) end
		Put("rangeHintStyle", true)
	else
		for n = 2, 4 do
			if Now(PART .. n) == false then
				for key, tab in pairs(ns.RANGE_STYLE_TAB_OF) do
					if tab == n then
						local off = ns.RANGE_STYLE_OFF[key]
						if off == nil then off = DEFAULTS[key] end
						Put(key, off)
					end
				end
				Put(PART .. n, true)
			end
		end
	end
end
function ns.RangePageForOld(db)
	local Convert = ns.RangePageForImport
	local function Base(name)
		local ok, base = pcall(ns.RawProfileBase, name)
		return ok and type(base) == "table" and base or nil
	end
	Convert(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, Base(name))
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Convert(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangePageV1 then return end
	if not ns.newInstall then
		if not ns.ModuleLoaded("visions") then return end -- (its settings aren't there to go by till it's back)
		ns.RangePageForOld(ns.db)
	end
	ns.db.rangePageV1 = true
end

-- Damage Vision's new types and its one page (2026-12-26): new installs start on the Medal, with the game's frames, the
-- whole group on the race and medals on the ladder. Who had Cinematic before sees what they saw: the type they have
-- (the gap bar, if never picked), each type as it looked, and the plain look if Enable Style was off (its look is on
-- its own page now, not Style's: its own switch off instead; Style left out, that didn't count). Live settings, saved
-- profiles, reset points, backups, older shared codes. store: such settings; base: what a profile's unsaved ones come
-- to; live: the new settings are already filled in by the defaults, so written over.
-- (Plain values, no Visions code read: right with Visions left out too.)
local DAMAGE_BEFORE = { damageVisionFrame = "none", damageVisionRunners = "pair", damageVisionLadderMedals = false }
function ns.DamageTypesForImport(store, base, live)
	if type(store) ~= "table" then return end
	if store.damageVisionStyle == nil then store.damageVisionStyle = "gap" end
	for key, value in pairs(DAMAGE_BEFORE) do
		if live or store[key] == nil then store[key] = value end
	end
	local style = store.styleGeneral
	if style == nil and base then style = base.styleGeneral end
	if style == nil then style = ns.DEFAULTS.styleGeneral end
	if style == false and ns.ModuleLoaded("style") then store.damageVisionLook = false end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.damageTypesV1 then return end
	if not ns.newInstall then
		local Convert = ns.DamageTypesForImport
		Convert(db, nil, true)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for name, copy in pairs(type(list) == "table" and list or {}) do
				local ok, base = pcall(ns.RawProfileBase, name)
				Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy,
					ok and type(base) == "table" and base or nil)
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then Convert(backup.settings) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.damageTypesV1 = true
end

-- Death Vision's page has the death camera and the banner since 2026-12-25, and its switch is over all three
-- (CameraRows.lua's ns.DeathPageHolds). A profile playing the death camera with the page off gets the page on
-- without its dark, so it looks as it did. (With the page on and the camera off, the dark and the banner now show:
-- the user, 2026-12-25.) Nothing played with Cameras, Auto Cams or Scenes off: left as it is.
-- Every saved profile, reset point, backup and older shared code too. Cost: once ever, a few reads a profile.
-- (t: a profile's settings, live or saved; base: what it saves against. Tools/offline/deathpagematrix.lua.)
function ns.DeathPageFromScene(t, base)
	if type(t) ~= "table" then return end
	base = base or ns.DEFAULTS
	local function V(key)
		if t[key] ~= nil then return t[key] end
		return base[key]
	end
	if V("deathScreen") ~= false or V("cameraModes") == false or V("cameraAuto") == false or V("cameraScenes") == false then return end
	local rows = type(t.cameraRows) == "table" and t.cameraRows or type(base.cameraRows) == "table" and base.cameraRows or {}
	local function Listed(name) return ("," .. tostring(rows[name] or "") .. ","):find(",Death,", 1, true) ~= nil end
	if Listed("deleted") or Listed("dropped") then return end
	local camera = V("deathOrbit")
	local plays = V("sceneOffDeath") ~= true and rows["Death.off"] ~= true and camera ~= false and camera ~= "none"
	for copy in ("," .. tostring(rows.order or "")):gmatch(",(Death%d)") do
		local own = rows[copy .. ".camera"]
		if own == nil then own = camera end
		if not rows[copy .. ".off"] and own ~= false and own ~= "none" then plays = true end
	end
	if plays then t.deathScreen, t.deathVisionDark = true, false end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.deathPageV1 then return end
	if not ns.newInstall then
		local Convert = ns.DeathPageFromScene
		Convert(db)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for name, copy in pairs(type(list) == "table" and list or {}) do
				local ok, base = pcall(ns.RawProfileBase, name)
				Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy,
					ok and type(base) == "table" and base or nil)
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then Convert(backup.settings) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.deathPageV1 = true
end

-- The raid frame groups' own looks (ns.RaidLooksForImport, by the unit frames' above).
STEPS[#STEPS + 1] = function()
	if ns.db.raidLooksV1 then return end
	if not ns.newInstall then
		-- (Style left out: once it's back, its defaults are what's compared.)
		if not ns.ModuleLoaded("style") then return end
		ns.OwnLooksForOld(ns.db, ns.RaidLooksForImport)
	end
	ns.db.raidLooksV1 = true
end

-- Emote Vision is one page since 2026-12-25 (Visions/EmotePage.lua): its Nameplates, Settings and Look tabs' switches
-- are gone. One that was off keeps what it did: the cards needing a nameplate off, the settings and the look as they
-- start written over the ones it held back (the look's own font, outline and border: not General's, as with the tab
-- off). Live settings, saved profiles, reset points, backups, older shared codes. (Plain values, no Visions code read:
-- right with Visions left out too.) Cost: once ever, a few reads a profile. Tools/offline/emotepagekeep.lua.
local EMOTE_TAB_OFF = {
	{ "emoteVisionPlates", { emoteVisionBuffs = false, emoteVisionGuild = false, emoteVisionAlly = false,
		emoteVisionAchievement = false } },
	{ "emoteSettings", { emoteVisionStill = false, emoteVisionRepeats = true, emoteVisionRepeatMins = 1,
		emoteVisionGroupBuffs = false, emoteVisionHold = 10, emoteVisionPadGrab = "PADRSTICK" } },
	{ "emoteStyle", { emoteVisionLook = "quest", emoteVisionPortrait = true, emoteVisionScale = 1, emoteFont = "game",
		emoteTextSize = 1, emoteOutline = 0, emoteShadow = "game", emoteBorder = "thin" } },
}
function ns.EmotePageForImport(store)
	if type(store) ~= "table" then return end
	for _, tab in ipairs(EMOTE_TAB_OFF) do
		if store[tab[1]] == false then
			for key, value in pairs(tab[2]) do store[key] = value end
			-- (Who had Cinematic before the Quest window look saw the old one with the tab off.)
			if tab[1] == "emoteStyle" and ns.db and ns.db.emoteLookOldDefault then store.emoteVisionLook = "classic" end
		end
	end
	store.emoteVisionPlates, store.emoteSettings = nil, nil
	if store.emoteStyle == false then store.emoteStyle = true end -- (still there: what Enable Style turns off)
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.emotePageV1 then return end
	if not ns.newInstall then
		local Convert = ns.EmotePageForImport
		Convert(db)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for _, copy in pairs(type(list) == "table" and list or {}) do
				Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then Convert(backup.settings) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.emotePageV1 = true
end

-- Combat Text has no "Your damage" of its own since 2026-12-25 (Style/CombatTextMenu.lua): what was set on it goes to
-- Swings and Spells and abilities, each where it had none of its own, so every number looks as it did. (Its color never
-- showed: both have their own from the start. Your pet's hits take theirs from one of the two.) Live settings, saved
-- profiles, reset points, backups, older shared codes. Plain values, no Style code read: right with Style left out too.
-- Tools/offline/combattextdamagematrix.lua. Cost: once ever, a few reads a profile.
local DAMAGE_LOOK = { "Font", "Size", "CritScale", "CastSize", "Edge", "Y", "X", "Start", "Move", "Climb", "Time", "CastTime", "Fade", "Pop" }
function ns.CombatTextDamageForImport(store, base)
	if type(store) ~= "table" then return end
	local function Now(key)
		local value = store[key]
		if value == nil and base then value = base[key] end
		return value
	end
	for _, setting in ipairs(DAMAGE_LOOK) do
		local value = Now("ct_damage_" .. setting)
		if value ~= nil then
			for _, id in ipairs({ "swing", "spell" }) do
				local key = "ct_" .. id .. "_" .. setting
				if Now(key) == nil then store[key] = value end
			end
		end
		store["ct_damage_" .. setting] = nil
	end
	for _, c in ipairs({ "R", "G", "B" }) do store["ct_damage_" .. c] = nil end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.combatTextDamageV1 then return end
	if not ns.newInstall then
		local Convert = ns.CombatTextDamageForImport
		Convert(db)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for name, copy in pairs(type(list) == "table" and list or {}) do
				local ok, base = pcall(ns.RawProfileBase, name)
				Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy,
					ok and type(base) == "table" and base or nil)
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then Convert(backup.settings) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.combatTextDamageV1 = true
end

-- Quest Vision is one page since 2026-12-25 (Visions/QuestPage.lua): it starts off, and turned on, its marks are on, their look
-- the Medal (the user). Who had it on sees what they saw: the diamond or the icons they picked, the rows they
-- had off still off, no Quest Sense. Who had it off starts as a new player does, their own icons and looks kept, and any
-- of its three features they had on (each off to start with now, and its row hidden: ns.QuestRowShown): a row
-- saved off then isn't a choice (past updates wrote it for everyone). Its two tabs' switches are gone: with the
-- page on, one off, or Enable Style, writes that look as it showed. Live settings (before the new defaults fill in), saved profiles, reset
-- points, backups, older shared codes. store: such settings; base: what a profile's unsaved ones come to.
-- (Plain values, no Visions code read: right with Visions left out too.) Cost: once ever, a few reads a profile.
-- Tools/offline/questpagematrix.lua.
local QUEST_ROWS = { "questItemButton", "questObjectGlow", "questTalk", "targetQuestIcon" } -- (these started off before)
local ICON_ROW_WHENS = { "plateAlways", "plateCombat", "plateCombatPvP", "plateCinematic", "plateGroup", "plateInInstances",
	"plateInPvP", "plateInBGs", "plateInCities", "plateTargetEnemy", "plateTargetFriendly" }
local QUEST_LOOK_OFF = {
	questItemStyle = { questItemSize = 52, questItemShape = "square", questItemFrame = "game", questItemZoom = false,
		questItemGlow = "none", questItemCooldown = "sweep", questItemNumbers = true, questItemKey = true, questItemFont = "game",
		questItemOutline = 1, questItemOutlineR = 0, questItemOutlineG = 0, questItemOutlineB = 0, questItemShadow = "game",
		questItemTextColor = "game" },
	questTalkStyled = { questTalkStyle = "parchment", questTalkAlpha = 1, questTalkCardSame = true, questTalkPortrait = true,
		questTalkScale = 1, questTalkLines = 7, questTalkFont = "game", questTalkTextSize = 1, questTalkNumberAlpha = 0.5,
		questTalkOutline = 0, questTalkShadow = "game", questTalkTextColor = "game" },
}
local QUEST_LOOK_ROWS = { questItemStyle = "questItemButton", questTalkStyled = "questTalk" }
function ns.QuestPageForImport(store, base)
	if type(store) ~= "table" then return end
	local function Now(key)
		if store[key] ~= nil then return store[key] end
		if base and base[key] ~= nil then return base[key] end
		return ns.DEFAULTS[key]
	end
	-- (Style left out, only their own switch held them.)
	-- (One on General, Enable Style off: left on it, it reads the same.)
	local styleOff = ns.ModuleLoaded("style") and Now("styleGeneral") == false
	for switch, look in pairs(QUEST_LOOK_OFF) do
		local off = Now(switch) == false
		if (Now("questVision") == true or Now(QUEST_LOOK_ROWS[switch]) == true) and (styleOff or off) then
			for key, value in pairs(look) do -- (only what differs is written)
				local now = Now(key)
				if now ~= value and (off or now ~= "general" and now ~= -1) then store[key] = value end
			end
		end
		if store[switch] == false then store[switch] = true end
	end
	local own = Now("questMarkStyle") ~= ns.DEFAULTS.questMarkStyle or Now("questMarkStyleEnemy") ~= ns.DEFAULTS.questMarkStyleEnemy
	if Now("questVision") ~= true then
		for _, key in ipairs(QUEST_ROWS) do if store[key] ~= true then store[key] = nil end end
		if store.questObjectGlow then store.questObjectLook = "flare" end
		store.questMobsMark = nil
		if own then store.questMarkLook, store.questMarkFills, store.questMarkBurst = "own", false, false end
		return
	end
	store.questMarkLook = own and "own" or "diamond"
	-- (The plates' Quest Icon row showed with the mark off, and starts ticked: it's under the Marks switch now.)
	local iconRow = false
	for _, prefix in ipairs(ICON_ROW_WHENS) do iconRow = iconRow or Now(prefix .. "PartQuestIcon") == true end
	if Now("questMobsMark") == false and (iconRow or Now("questMobsPlate") or Now("questMobsName") or store.targetQuestIcon) then
		store.questMarkLook, store.questMobsMark = "none", true
	end
	for _, key in ipairs(QUEST_ROWS) do
		if store[key] == nil then store[key] = false end
	end
	store.questMarkFills, store.questMarkBurst, store.questObjectLook, store.questSense = false, false, "flare", false
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.questPageV1 then return end
	if not ns.newInstall then
		local Convert = ns.QuestPageForImport
		Convert(db)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for name, copy in pairs(type(list) == "table" and list or {}) do
				local ok, base = pcall(ns.RawProfileBase, name)
				Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy,
					ok and type(base) == "table" and base or nil)
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then Convert(backup.settings) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.questPageV1 = true
end

-- Quest objects' glow is only for who had it on before Quest Vision's one page (questPageV1 gave them its Flare look):
-- one the page itself turned on (its new Light look, or Ring) goes off again, as in a new install. That page was never
-- released with it on: for our own copies. Live settings, saved profiles, reset points. Cost: once ever, two reads each.
function ns.QuestObjectsOff(store)
	if type(store) == "table" and store.questObjectGlow == true and store.questObjectLook ~= "flare" then
		store.questObjectGlow = false
	end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.questObjectsOffV1 then return end
	ns.QuestObjectsOff(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			if type(copy) == "table" then ns.QuestObjectsOff(type(copy.settings) == "table" and copy.settings or copy) end
		end
	end
	db.questObjectsOffV1 = true
end

-- Roll Vision is one page since 2026-12-25 (Visions/RollPage.lua): its Party and Raid tabs, which a right-click could
-- turn off, are a picker now. A group turned off has its four qualities Off, so the same rolls show. Live settings,
-- saved profiles, reset points, backups, older shared codes. Cost: once ever, two reads a profile.
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.rollPageV1 then return end
	local Convert = ns.RollGroupSwitchesToOff
	Convert(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			if type(copy) == "table" then Convert(type(copy.settings) == "table" and copy.settings or copy) end
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Convert(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
	db.rollPageV1 = true
end

-- Range Vision and Craft Vision have an Allow outside CineMode tick since 2026-12-25 (B172), off for new
-- installs as the other Visions' (ns.HEADER_TICKS). They ran whatever CineMode did, so a player from
-- before keeps that: on where the Vision is on, or where another Vision is on Always. Where it's off and
-- every other Vision is held to CineMode, there's nothing to keep: it follows them, and the Visions
-- heading reads CineMode still, not Mixed. Live settings, saved profiles, reset points, backups, deleted
-- profiles' backups and older shared codes. Once. Cost: once ever, a base per saved profile and reset point.
-- (Tools/offline/rangecraftcine.lua hands in old ones.)
local RANGE_CRAFT = { outsideCineRange = "handleRangeHint", outsideCineCraft = "craftVision" }
function ns.RangeCraftCineForImport(settings, base)
	if type(settings) ~= "table" then return end
	base = type(base) == "table" and base or ns.DEFAULTS
	local function Now(key)
		local value = settings[key]
		if value == nil then value = base[key] end
		return value
	end
	local always = false
	for _, tick in ipairs(ns.HEADER_TICKS) do
		if tick ~= "outsideCineCameras" and not RANGE_CRAFT[tick] and Now(tick) == true then always = true break end
	end
	for tick, switch in pairs(RANGE_CRAFT) do
		if settings[tick] == nil and (always or Now(switch) == true) then settings[tick] = true end
	end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.rangeCraftCineV1 then return end
	if not ns.newInstall then
		local function Keep(store, name)
			local ok, base = pcall(ns.RawProfileBase, name)
			ns.RangeCraftCineForImport(store, ok and base or nil)
		end
		Keep(db, db.liveProfile or db.profile)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for name, copy in pairs(type(list) == "table" and list or {}) do
				Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then ns.RangeCraftCineForImport(backup.settings) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.rangeCraftCineV1 = true
end

-- The Shoulder Cam is one page since 2026-12-25 (Camera/ShoulderPage.lua): its tabs' switches ("tabOn:...", a right-click
-- on a tab) are gone. Only Cameras' did anything: off, the camera stayed on through none of ours, so none is ticked now.
-- Shoulder's and Calibrate's only greyed their settings, which kept working. (Follow HUD's is a setting of its own, and
-- the Controls page's tabs keep theirs.) The live settings, saved profiles, reset points, backups and older shared codes.
-- Tools/offline/shoulderpagekeep.lua. Cost: once ever, a few reads a profile.
local SHOULDER_ALLOWS = { "Vista", "Fish", "Cozy", "AFK", "Tele", "Flight", "Death", "Walk", "Run", "Quest", "Chat", "Yours" }
function ns.ShoulderPageForImport(store)
	if type(store) ~= "table" then return end
	local TAB = "tabOn:Shoulder Cam/page:"
	if store[TAB .. 3] == false then
		for _, cam in ipairs(SHOULDER_ALLOWS) do store["shoulderCamAllow" .. cam] = false end
	end
	for _, tab in ipairs({ 1, 3, 4, 5 }) do store[TAB .. tab] = nil end -- (4: retail's Calibrate; Forever's Gamepad tab, long gone)
	if type(store.sectionsOpen) == "table" then store.sectionsOpen["Shoulder Cam/page"] = nil end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.shoulderPageV1 then return end
	if not ns.newInstall then
		local Convert = ns.ShoulderPageForImport
		Convert(db)
		for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
			for _, copy in pairs(type(list) == "table" and list or {}) do
				Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
			end
		end
		local function Backups(list)
			for _, backup in ipairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then Convert(backup.settings) end
			end
		end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
		for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			if type(entry) == "table" then Backups(entry.backups) end
		end
	end
	db.shoulderPageV1 = true
end

-- Enable Style is only over the game's own frames since 2026-12-25 (Core.lua's OWN_LOOKS, ns.NameStyleOn): names, Zones
-- and the Visions keep their look with it off. Who has it off already sees no change: Name Style's own switch off
-- (names stay the game's, till they turn it on), and for the rest styleOffOld keeps it over them till they turn Style
-- on. No look of theirs is written over. (Style left out: names were off with it; the others weren't, and
-- styleOffOld doesn't count then either.) The live settings, saved profiles, reset points, backups and older shared
-- codes. Tools/offline/styleownlooks.lua. Cost: once ever, a base per saved profile and reset point.
function ns.StyleOwnLooksForImport(store, base)
	if type(store) ~= "table" then return end
	-- (Before a profile's picked every switch is off, its own value kept there: Profiles.lua.)
	local kept = type(store.offUntilPicked) == "table" and store.offUntilPicked or nil
	local style = kept and kept.styleGeneral
	if style == nil then style = store.styleGeneral end
	if style == nil and base then style = base.styleGeneral end
	if style ~= false then return end
	store.styleOffOld = true
	store.plateNameStyle = false
	if kept then kept.plateNameStyle = false end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if not db.styleOwnLooksV1 then
		if not ns.newInstall then ns.PersonalFormForOld(db, ns.StyleOwnLooksForImport) end
		db.styleOwnLooksV1 = true
	end
	ns.StyleTurnedOn() -- (turned on some way that didn't say)
end

-- Cinematic > Settings is one page since 2026-12-26 (UI/SettingsPage.lua), its tabs and their switches gone, and your own
-- rule takes you out of CineMode beside the switches, not in their place (Core.lua's exitByRow). What each player sees
-- stays: 1. The rule in use: the switches, which counted for nothing, are written off. 2. The CineMode tab off, or the
-- whole Settings tab: Opacity while hidden read 0 (Frames.lua's ns.TabHiddenAlpha), and is written so. 3. The General
-- tab off, or the Settings tab: the minimap button's glow was off with it, and is written so (nothing else of theirs
-- asked their tabs' switches). The live settings, saved profiles, reset points, backups and older shared codes.
-- Tools/offline/cinepagematrix.lua. Cost: once ever, a base per saved profile and reset point.
local EXIT_OFF = { stayInCombat = true, stayWithWindows = true, revealAtNPCs = false, offInWorld = false, offInCities = false,
	offInDungeons = false, offInRaids = false, offInPvP = false, offInBGs = false, offInParty = false, offInRaidGroup = false,
	offWhileMoving = false }
function ns.CinePageForImport(store, base)
	if type(store) ~= "table" then return end
	local function Live(key)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	if Live("exitByRow") then
		for key, off in pairs(EXIT_OFF) do
			if Live(key) ~= off then store[key] = off end
		end
	end
	local all, SUB = Live("tabOn:CineMode:settings") == false, "tabOn:CineMode/settings:"
	if (all or Live(SUB .. 1) == false) and Live("hiddenAlpha") ~= 0 then store.hiddenAlpha = 0 end
	if (all or Live(SUB .. 3) == false) and Live("minimapHelper") then store.minimapHelper = false end
	store["tabOn:CineMode:settings"] = nil
	for tab = 1, 3 do store[SUB .. tab] = nil end
	if type(store.sectionsOpen) == "table" then store.sectionsOpen["CineMode/settings"] = nil end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.cinePageV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(db, ns.CinePageForImport) end
	db.cinePageV1 = true
end

-- A theme reaches each part by a setting of its own since 2026-12-26 (Style/StylePage.lua): unit frames, personal
-- resources and raid frames were one, tooltips and chat bubbles one, every Vision one. A part the theme was kept off
-- stays kept off; nothing drawn changes. The live settings, saved profiles, reset points, backups and older shared codes,
-- and a welcome window demo's cut short by a reload (StyleDemos.lua: its own are up till login puts yours back).
-- Tools/offline/stylepage.lua. Cost: once ever, three reads a profile.
local STYLE_PARTS = { Frames = { "Unit", "Personal", "Raid" }, Panels = { "Tooltips", "Bubbles" },
	Visions = { "AllVisions", "Damage", "Range", "Quest", "Roll", "Emote", "Cards" } }
function ns.StylePartsForImport(store)
	if type(store) ~= "table" then return end
	local demo = type(store.styleDemoRestore) == "table" and store.styleDemoRestore.__reach
	demo = type(demo) == "table" and demo or nil
	for old, parts in pairs(STYLE_PARTS) do
		local key = "styleThemeReach" .. old
		for _, part in ipairs(parts) do
			if store[key] == false then store["styleThemeReach" .. part] = false end
			if demo and demo[old] ~= nil then demo[part] = demo[old] end
		end
		store[key] = nil
		if demo then demo[old] = nil end
	end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.stylePartsV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(db, ns.StylePartsForImport) end
	db.stylePartsV1 = true
end

-- The Controls page's Turning and Mouse tabs start off since 2026-12-25, and Turning's two lines (NPCs you talk to,
-- Enemies you target) on, so the tab's switch is all it takes (the user: new installs and Resets only). A player from
-- before keeps the old start wherever nothing's said: both tabs on, both lines off. The live settings, saved profiles,
-- reset points (what they saved), backups and older shared codes; no built-in sets any of the four.
-- Tools/offline/controlsstart.lua. Cost: once ever, four reads a profile.
local CONTROLS_OLD = { ["tabOn:Shoulder Cam/page:turning"] = true, ["tabOn:Shoulder Cam/page:mouselook"] = true,
	shoulderCamTalkTurn = false, shoulderCamTargetTurn = false }
function ns.ControlsStartForImport(store)
	if type(store) ~= "table" then return end
	for key, old in pairs(CONTROLS_OLD) do
		if store[key] == nil then store[key] = old end
	end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.controlsStartV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(db, ns.ControlsStartForImport) end
	db.controlsStartV1 = true
end

-- The tint's three parts are equal since 2026-12-26: Time of day's switch (tintPage) turned Zones and the Color tint off
-- with it, and its Allow outside CineMode tick was all three's. So nothing drawn changes: with it off, the other two are
-- off too, and each has the tick it had. base: the profile a store sits on (Blank Slate's and Auto-Hide UI's now say
-- Zones off beside it: who had turned Time of day on there keeps the zone moods it brought). The live settings, saved
-- profiles, reset points, backups and older shared codes. Tools/offline/tintparts.lua. Cost: once ever, five reads a profile.
function ns.TintPartsForImport(store, base)
	if type(store) ~= "table" then return end
	base = type(base) == "table" and base or nil
	local page = store.tintPage
	-- (Before a first profile is picked every page is held off, the player's own kept beside: Profiles.lua.)
	if type(store.offUntilPicked) == "table" then page = store.offUntilPicked.tintPage end
	if page == nil and base then page = base.tintPage end
	if page == false then
		if store.tintPage == false or store.tintStyle ~= nil then store.tintStyle = false end
		if store.tintColorOn then store.tintColorOn = false end
	elseif store.tintStyle == nil and base and base.tintStyle == false then
		store.tintStyle = true
	end
	for _, tick in ipairs({ "outsideCineZones", "outsideCineTintColor" }) do
		if store[tick] == nil then store[tick] = store.outsideCineTint end
	end
end
STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.tintPartsV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(db, ns.TintPartsForImport) end
	db.tintPartsV1 = true
end

-- The Pet ability card (Forever, CardMoments.lua) is on for a new install and
-- a Reset, off for a player from before, as the boat cards (the user,
-- 2026-12-26). Cost: once ever.
ns.PET_CARD_ON_NEW = { "cardPetAbilityOn" }
STEPS[#STEPS + 1] = function()
	if ns.db.petCardOnNewV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.cardPetAbilityOn == nil then return end -- (Visions left out, or not Forever)
		ns.CardsOnForNewOnly(ns.db, ns.PET_CARD_ON_NEW)
	end
	ns.db.petCardOnNewV1 = true
end

-- Two cards start where they were again (the user, 2026-12-26): a finished objective top left, at the counts' size (its
-- middle and bigger came with v2.1.50), and Vitality restored in the middle (15% higher came with v2.1.73). New installs
-- and Resets only: a player who had those as the start keeps them, written where a saved copy left them out. Players from
-- before each have their old spot saved already (questDoneCenterOffV1 and revivedHigherKeptV1, above). Not the reset
-- points: a Reset brings the start. Before the Card Vision step below, which reads the 15% as Vitality's start.
-- The live settings, saved profiles, backups and older shared codes. Tools/offline/revivedhigher.lua and
-- questprogress.lua. Cost: once ever, two reads a copy.
function ns.CardSpotsKeepForImport(store)
	if type(store) ~= "table" then return end
	if store.cardQuestDoneCenter == nil then store.cardQuestDoneCenter = true end
	if store.cardOffsetY_revived == nil then store.cardOffsetY_revived = 0.15 end
end
function ns.CardSpotsKeepForOld(db)
	local Keep = ns.CardSpotsKeepForImport
	Keep(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.cardSpotsKeptV1 then return end
	if not ns.newInstall then ns.CardSpotsKeepForOld(ns.db) end
	ns.db.cardSpotsKeptV1 = true
end

-- Card Vision is one page (Visions/CardsPage.lua), and two of a card's four switches are gone. Every card looks and shows as
-- it did (Tools/card-vision-one-page-plan.md):
-- 1. Options off showed no card: its own switch is off. The login's time of day asked for Zone's Options too.
-- 2. Settings of its own off: the card's own look is emptied. Not back to its defaults: some cards ship with a look of
--    their own, and others follow it (Subzone follows Zone), so what then reads another way than before is written on
--    that card, parents first.
-- Sounds off keeps its key: it's the Sound row's None. The live settings, saved profiles, reset points, backups and older
-- shared codes. Tools/offline/cardpagekeep.lua (it fails too if the copy below stops matching Cards.lua). Cost: once
-- ever, two reads a card and profile; with a look off, each card's 33 settings read twice.
-- (A copy of Cards.lua's tables, the cards of both clients: that file isn't there with Visions left out.)
local CARDS = { -- { id, its switch, the look it starts from, the card it follows }: parents first
	{ "combatIn", "combatOnEnter", "danger" }, { "combatPvp", "cardCombatPvpOn", "follow", "combatIn" },
	{ "combatOut", "combatOnLeave", "respite" }, { "error", "cardErrorOn", "danger" }, { "boss", "cardBossOn", "place" },
	{ "bossDown", "cardBossDownOn", "triumph" }, { "cleared", "cardClearedOn", "milestone" },
	{ "zone", "storyZoneCard", "place" }, { "subzone", "storyZoneSubzones", "follow", "zone" },
	{ "discover", "cardDiscoverOn", "milestone", "zone" }, { "newZone", "cardNewZoneOn", "headline", "discover" },
	{ "departure", "cardDepartureOn", "follow", "zone" }, { "arrival", "cardArrivalOn", "follow", "zone" },
	{ "boatDock", "cardBoatDockOn", "follow", "zone" }, { "boatDeparture", "cardBoatDepartureOn", "follow", "zone" },
	{ "boatArrival", "cardBoatArrivalOn", "follow", "zone" }, { "rested", "cardRestedOn", "ticker" },
	{ "sleepBag", "cardSleepBagOn", "ticker" }, { "login", "storyRecap", "place" }, { "time", "timeOfDayChange", "milestone" },
	{ "levelUp", "cardLevelUpOn", "milestone" }, { "achievement", "cardAchievementOn", "milestone" },
	{ "explore", "cardExploreOn", "ticker" }, { "almost", "cardAlmostOn", "ticker" }, { "step", "cardStepOn", "ticker" },
	{ "reputation", "cardReputationOn", "ticker" }, { "collect", "cardCollectOn", "ticker" },
	{ "profession", "cardProfessionOn", "ticker" }, { "petAbility", "cardPetAbilityOn", "ticker" },
	{ "quest", "cardQuestOn", "milestone" }, { "questProgress", "cardQuestProgressOn", "ticker" }, { "rare", "cardRareOn", "rare" },
	{ "felled", "cardFelledOn", "victory" }, { "attack", "chatAttackAlert", "danger" }, { "duel", "cardDuelOn", "place" },
	{ "battleground", "cardBattlegroundOn", "place" }, { "streak", "cardStreakOn", "ticker" }, { "death", "cardDeathOn", "death" },
	{ "revived", "cardRevivedOn", "victory" },
}
local CARD_ROOT = { Place = "third", Align = "center", OffsetX = 0, OffsetY = 0, BarScale = 0.5, BarFallback = "third",
	Style = "chapter", Anim = "track", Font = "general", Size = 36, Caps = false, Stack = false, Outline = -1, OutlineR = 0,
	OutlineG = 0, OutlineB = 0, Shadow = "general", R = 1, G = 0.82, B = 0, Hold = 3, Pulse = 0, PulseR = 0.89, PulseG = 0.79,
	PulseB = 0.34, SmallFont = "same", SmallSize = 1, SmallColor = "auto", SmallR = 0.8, SmallG = 0.78, SmallB = 0.72,
	IconShow = false, Icon = "event" }
local CARD_LOOKS = {
	milestone = { Place = "screen", Style = "title", Anim = "fade", Size = 44, Outline = 1, R = 1, G = 0.82, B = 0.35,
		Hold = 3.5, PulseR = 1, PulseG = 0.82, PulseB = 0.35, SmallSize = 1.4 },
	rare = { Place = "screen", Style = "title", Anim = "track", Size = 60, Outline = 1, R = 0.35, G = 0.65, B = 1, Hold = 4.5,
		Pulse = 0.35, PulseR = 0, PulseG = 0.44, PulseB = 0.87, SmallSize = 1.3, IconShow = true },
	place = { Size = 52, Outline = 1, R = 0.95, G = 0.88, B = 0.65, PulseR = 0.95, PulseG = 0.88, PulseB = 0.65,
		SmallSize = 1.3 },
	ticker = { Place = "top", Align = "left", BarScale = 0.55, BarFallback = "words", Style = "title", Anim = "fade",
		Outline = 1, R = 0.95, G = 0.88, B = 0.65, Hold = 2.5, SmallColor = "custom", SmallR = 1, SmallG = 0.82, SmallB = 0.35 },
	danger = { Place = "top", BarScale = 0.62, BarFallback = "words", Style = "title", Anim = "fade", Size = 34, Outline = 1,
		R = 0.89, G = 0.13, B = 0.22, Hold = 1.5, Pulse = 0.03 },
	third = { Outline = 0 },
	combat = { Place = "top", BarScale = 0.62, BarFallback = "bar", Style = "title", Anim = "fade", Size = 34, R = 0.89,
		G = 0.13, B = 0.22, Hold = 1, Pulse = 0.03 },
	respite = { Place = "top", BarScale = 0.62, BarFallback = "bar", Style = "title", Anim = "fade", Size = 34, Outline = 1,
		R = 0.71, G = 0.73, B = 0.51, Hold = 1, Pulse = 0.01, PulseR = 0.71, PulseG = 0.73, PulseB = 0.51 },
	boss = { BarScale = 0.62, Size = 44, Outline = 0, R = 0.85, G = 0.71, B = 0.35, Hold = 2.5, PulseR = 0.85, PulseG = 0.71,
		PulseB = 0.35 },
	journal = { Anim = "type", Size = 30, Outline = 0, R = 0.85, G = 0.78, B = 0.6, Hold = 10 },
	title = { Place = "screen", Style = "title", Anim = "fade", Size = 32, R = 1, G = 0.86, B = 0.6, Hold = 4 },
	alert = { Place = "screen", Style = "title", Anim = "fade", Size = 32, R = 1, G = 0.3, B = 0.2, Hold = 4 },
	death = { Style = "banner", Anim = "fade", Size = 60, R = 0.72, G = 0.11, B = 0.14, Hold = 4 },
	victory = { Style = "banner", Anim = "fade", Size = 60, R = 0.93, G = 0.76, B = 0.3, Hold = 4 },
	triumph = { Place = "top", BarScale = 0.62, BarFallback = "words", Style = "title", Anim = "fade", Size = 34, Outline = 1,
		R = 0.93, G = 0.76, B = 0.3, Hold = 2.5, PulseR = 0.93, PulseG = 0.76, PulseB = 0.3 },
	film = { Place = "screen", Style = "title", Anim = "fade", Font = "morpheus", Size = 40 },
	reel = { Place = "bottom", Style = "title", Anim = "reveal" },
	storybook = { Place = "screen", Anim = "type", Font = "morpheus", Size = 40, Outline = 1, Shadow = "on", R = 0.96,
		G = 0.88, B = 0.7, SmallSize = 1.4 },
	minimal = { Place = "screen", Style = "subtitle", Anim = "fade", Font = "friz" },
	arcade = { Place = "screen", Style = "title", Font = "skurri", Size = 46, Outline = 2, R = 0.94, G = 0.62, B = 0.15,
		Pulse = 0.9, PulseR = 0.94, PulseG = 0.62, PulseB = 0.15, IconShow = true },
	headline = { Place = "screen", Style = "title", Anim = "slam", Size = 96, Caps = true, Stack = true, Outline = 1, R = 1,
		G = 0.82, B = 0.35, Hold = 3.5, PulseR = 1, PulseG = 0.82, PulseB = 0.35, SmallSize = 1.2 },
	quiet = { Place = "top", Align = "right", BarScale = 0.45, Style = "chapter", Hold = 2 },
}
local CARD_OWN = { cardBarFallback_combatIn = "none", cardPulse_combatIn = 0, cardBarFallback_combatOut = "none",
	cardPulse_combatOut = 0, cardBarFallback_error = "words", cardPulse_error = 0, cardAlign_rested = "center",
	cardAlign_sleepBag = "center", cardIconShow_petAbility = true, cardAlign_streak = "center", cardOffsetY_revived = 0.15 }
ns.CARD_PAGE_COPY = { cards = CARDS, root = CARD_ROOT, looks = CARD_LOOKS, own = CARD_OWN } -- (for its check)
function ns.CardPageForImport(store, base)
	if type(store) ~= "table" then return end
	base = type(base) == "table" and base or nil
	local function Live(key, shipped)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = shipped end
		return value
	end
	local function Part(id, part) return ("tabOn:Card:%s:%s"):format(id, part) end
	local off, any = {}, false
	for _, card in ipairs(CARDS) do
		local id, on = card[1], card[2]
		if Live(Part(id, "settings")) == false then
			if Live(on) ~= false then store[on] = false end
			if id == "zone" and Live("timeOfDayMessage") ~= false then store.timeOfDayMessage = false end
		end
		if Live(Part(id, "style")) == false then off[id], any = true, true end
	end
	if any then
		local byId, shows = {}, {}
		for _, card in ipairs(CARDS) do byId[card[1]] = card end
		-- (As Cards.lua's Resolve. skip: the cards whose switch is off, theirs and their parents' own left out.)
		local function Read(id, field, skip)
			local card = not (skip and skip[id]) and byId[id] or nil
			while card do
				local key = "card" .. field .. "_" .. card[1]
				local value = Live(key, CARD_OWN[key])
				if value ~= nil and value ~= "default" then return value end
				card = byId[card[4]]
			end
			card = byId[id]
			local look = "third"
			while card do
				local from = Live("cardBase_" .. card[1], card[3])
				if from ~= "follow" then
					look = CARD_LOOKS[from] and from or "third"
					break
				end
				card = byId[card[4]]
			end
			local value = Live("cardLook" .. field .. "_" .. look)
			if value ~= nil and value ~= "default" then return value end
			if CARD_LOOKS[look][field] ~= nil then return CARD_LOOKS[look][field] end
			return Live("card" .. field, CARD_ROOT[field])
		end
		for _, card in ipairs(CARDS) do
			local id = card[1]
			shows[id] = {}
			for field in pairs(CARD_ROOT) do shows[id][field] = Read(id, field, off) end
		end
		for id in pairs(off) do
			for field in pairs(CARD_ROOT) do
				local key = "card" .. field .. "_" .. id
				if Live(key, CARD_OWN[key] or "default") ~= "default" then store[key] = "default" end
			end
		end
		for _, card in ipairs(CARDS) do
			local id = card[1]
			for field in pairs(CARD_ROOT) do
				local was = shows[id][field]
				if Read(id, field) ~= was then store["card" .. field .. "_" .. id] = was end
			end
		end
	end
	for _, card in ipairs(CARDS) do
		store[Part(card[1], "settings")], store[Part(card[1], "style")] = nil, nil
	end
end

STEPS[#STEPS + 1] = function()
	local db = ns.db
	if db.cardPageV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(db, ns.CardPageForImport) end
	db.cardPageV1 = true
end

-- Your mana counts beside another resource (UI/PersonalResources.lua, an Elemental shaman's, a druid's in forms) for a new
-- install and a Reset; off for a player from before (2026-12-26). Cost: once ever.
ns.POWER_LINES_ON_NEW = { "prPowerLines" }
STEPS[#STEPS + 1] = function()
	if ns.db.powerLinesOnNewV1 then return end
	if not ns.newInstall then ns.CardsOnForNewOnly(ns.db, ns.POWER_LINES_ON_NEW) end
	ns.db.powerLinesOnNewV1 = true
end

-- Retail's Retail group choice hides the micro menu, bags and XP bars in fights and with an enemy targeted again
-- (ProfileChoices.lua, 2026-12-26): new installs, a built-in picked for the first time and a Reset. A player from before
-- keeps theirs: a list never touched was left out of what's saved, so it would take the built-in's new one. It's written
-- as the built-in had it, without those four rows (none left: empty, which a save keeps now, Profiles.lua's Snapshot).
-- Saved profiles and reset points of the built-ins with that choice; the live settings hold their lists already, and your
-- own profiles, backups and shared codes are stored against the defaults, which didn't change.
-- Tools/offline/barmenuskeep.lua. Cost: once ever, a base per copy.
function ns.BarMenusKeep(db)
	local function Keep(store, name)
		if type(store) ~= "table" or not ns.ProfileHasModule(name, "micro-off-in-fights") then return end
		local ok, base = pcall(ns.RawProfileBase, name)
		for _, list in ipairs({ "combatShow", "enemyShow" }) do
			if store[list] == nil then
				local rows = {}
				for row, on in pairs(ok and type(base[list]) == "table" and base[list] or {}) do rows[row] = on end
				rows.micro, rows.bags, rows.xp, rows.rep = nil, nil, nil, nil
				store[list] = rows
			end
		end
	end
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
		end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.barMenusKeepV1 then return end
	-- (Retail's only: on Forever that choice, split, always hid them.)
	if ns.isRetail and not ns.newInstall then ns.BarMenusKeep(ns.db) end
	ns.db.barMenusKeepV1 = true
end

-- The Weather page has a row per weather (2026-12-26): the color, Heavier weather and Shorter view, one setting each for
-- every weather, go onto each of the three as they were, and a weather's on if anything of it was. Frost, Rain on the
-- lens and Lightning in use stay at their full strength in light weather (the ...Flat settings), and with Shorter view's
-- the old fades (weatherOldFades, till Fade in is moved). Their Show in rows aren't touched. Old settings out.
-- Live settings, saved profiles, reset points, backups, older shared codes. Cost: once ever, a base per copy.
-- Tools/offline/weatherrows.lua.
local WEATHER_OLD = { weatherTint = true, weatherTintStrength = 0, weatherDensityOn = true, weatherDensityLevel = 0,
	rainViewOn = true, rainViewScale = 0 }
function ns.WeatherRowsForImport(store, base)
	if type(store) ~= "table" then return end
	local function Live(key)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = WEATHER_OLD[key] end
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	local function Put(key, value)
		if Live(key) ~= value then store[key] = value end
	end
	local function Used(switch, strength)
		return Live(switch) and (tonumber(Live(strength)) or 0) > 0 or false
	end
	local shared = {
		color = { Used("weatherTint", "weatherTintStrength"), Live("weatherTintStrength") },
		density = { Used("weatherDensityOn", "weatherDensityLevel"), Live("weatherDensityLevel") },
		view = { Used("rainViewOn", "rainViewScale"), Live("rainViewScale") },
	}
	local oldFades = shared.view[1]
	for _, parts in pairs(ns.WEATHER_PARTS) do
		local on = false
		for id, part in pairs(parts) do
			local was = shared[id]
			if was then
				Put(part.switch, was[1])
				Put(part.strength, tonumber(was[2]) or 0)
				on = on or was[1]
			elseif id ~= "on" and Used(part.switch, part.strength) then
				on = true
				Put(part.switch .. "Flat", true)
				if id ~= "lightning" then oldFades = true end
			end
		end
		Put(parts.on, on)
	end
	Put("weatherOldFades", oldFades)
	for key in pairs(WEATHER_OLD) do store[key] = nil end
end
STEPS[#STEPS + 1] = function()
	if ns.db.weatherRowsV1 then return end
	ns.PersonalFormForOld(ns.db, ns.WeatherRowsForImport) -- (a new install too: an older step left it a strength)
	ns.db.weatherRowsV1 = true
end

-- Atmosphere's start since 2026-12-26 (the user: new installs and Resets only): Weather off, Audio on CineMode (its tick
-- for outside it off), and the Glow's rule just "inn". A player from before keeps the old start wherever nothing's said:
-- live settings, saved profiles and reset points (by their built-in's old base), backups and older shared codes (stored
-- against the defaults). Tools/offline/atmospherestart.lua. Cost: once ever, a base per copy.
ns.SHOULDER_RULE_OLD = "not indoors or instance" -- (the Shoulder Cam's start rule till 2026-12-31)
local ATMOSPHERE_OLD = { weatherPage = true, outsideCineMusic = true }
local GLOW_ROW, GLOW_OLD = "effect:inn", "inn and indoors"
function ns.AtmosphereStartForImport(store, base)
	if type(store) ~= "table" then return end
	for key, old in pairs(ATMOSPHERE_OLD) do
		if store[key] == nil then
			if base and base[key] ~= nil then store[key] = base[key] else store[key] = old end
		end
	end
	-- (A copy with no rules of its own went by its base's: those, all of them, with the Glow's old one.)
	if type(store.frameRules) ~= "table" then
		local rules = {}
		for key, rule in pairs(base and type(base.frameRules) == "table" and base.frameRules or ns.RULE_DEFAULTS) do rules[key] = rule end
		rules[GLOW_ROW] = GLOW_OLD
		rules["shoulder:cam"] = ns.SHOULDER_RULE_OLD -- (changed since, shoulderNotIndoorsV1 below: not today's written as theirs)
		store.frameRules = rules
	elseif store.frameRules[GLOW_ROW] == nil then
		store.frameRules[GLOW_ROW] = GLOW_OLD
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.atmosphereStartV1 then return end
	if not ns.newInstall then
		-- (The old defaults in place while the bases are worked out: a built-in's "every page off" passes over a page
		-- that's off by default, so Blank Slate and Auto-Hide UI would read as having had Weather on.)
		local defaults, now = ns.DEFAULTS, {}
		for key, old in pairs(ATMOSPHERE_OLD) do now[key], defaults[key] = defaults[key], old end
		local ok, err = pcall(ns.PersonalFormForOld, ns.db, ns.AtmosphereStartForImport)
		for key, value in pairs(now) do defaults[key] = value end
		if not ok then error(err, 0) end
	end
	ns.db.atmosphereStartV1 = true
end

-- Enemy nameplates start at any distance since 2026-12-27 (the user: new installs and Resets only; it was 30 yards). A
-- player from before keeps 30 wherever nothing's said: live settings, saved profiles, reset points, backups and older
-- shared codes. (No built-in sets it.) Tools/offline/enemyanydistance.lua. Cost: once ever.
function ns.EnemyDistanceForImport(store)
	if type(store) == "table" and store.plateNearYards == nil then store.plateNearYards = 30 end
end
STEPS[#STEPS + 1] = function()
	if ns.db.enemyAnyDistanceV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, ns.EnemyDistanceForImport) end
	ns.db.enemyAnyDistanceV1 = true
end

-- Mouse Look's clicks are one pick since 2026-12-27: Left-click what you point at, on, is Clicks on Left; off, or never
-- said, the start, Off, as it was. Its Mark what you point at is gone (the game's own cursor says it, the user: "i just
-- want one cursor"). Live settings, saved profiles, reset points, backups and older shared codes.
-- Tools/offline/mouselookclicks.lua. Cost: once ever.
function ns.MouseLookClicksForImport(store)
	if type(store) ~= "table" then return end
	if store.mouseLookClick == true and store.mouseLookClicks == nil then store.mouseLookClicks = "left" end
	store.mouseLookClick, store.mouseLookMark = nil, nil
end
STEPS[#STEPS + 1] = function()
	if ns.db.mouseLookClicksV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, ns.MouseLookClicksForImport) end
	ns.db.mouseLookClicksV1 = true
end

-- Enemy players' names start on Always since 2026-12-27 (the user: new installs and Resets only; they were up while you're
-- PvP flagged and in battlegrounds). A player from before keeps that wherever nothing's said: live settings, saved
-- profiles, reset points, backups and older shared codes. (No built-in sets it.) Tools/offline/enemynamestart.lua. Cost: once ever.
function ns.EnemyNamesForImport(store)
	if type(store) == "table" and store.nameAlwaysEnemies == nil then store.nameAlwaysEnemies = false end
end
STEPS[#STEPS + 1] = function()
	if ns.db.enemyNamesAlwaysV1 then return end
	if not ns.newInstall then
		ns.PersonalFormForOld(ns.db, ns.EnemyNamesForImport)
		ns.db.startsFromBefore = true -- (what they keep isn't a change of theirs: Profiles.lua's "(changed)")
	end
	ns.db.enemyNamesAlwaysV1 = true
end

-- "Health under" and its like at 100% saved 1, which is Always, from v2.1.75 to v2.1.77 (B247): the frame never hid. It
-- saves "not full" since v2.1.78; this mends a 1 saved in between, only where it's known to be the slider's (the user,
-- 2026-12-28: "unclear cases stay Always"; up to v2.1.74 the menu had a real Always, also a 1).
-- One resource's own (prOwn, new in v2.1.75, its slider never said Always): while its row isn't on Always itself. Live
-- settings, saved profiles, reset points, backups, shared codes.
-- Health, the pet's and the mana bar's: where the profile's newest backup from v2.1.74 or older says something else. The
-- live settings and saved profiles; not reset points (no word on when they were saved), nor backups (the way back).
-- Tools/offline/limitfullkeep.lua. Cost: once ever, a base per saved profile that has a backup that old.
local LIMIT_ROWS = { "prHealthPlayer", "prHealthPrd", "prPetHealth", "prPowerMana" }
local ranSincePowerLines -- (a mark v2.1.75 first saved, as read before this load's steps: ns.RunMigrations)
function ns.LimitFullForImport(store)
	local own = type(store) == "table" and store.prOwn
	for _, side in pairs(type(store) == "table" and type(store.padStash) == "table" and store.padStash or {}) do
		if type(side) == "table" and type(side.rows) == "table" then ns.LimitFullForImport({ prOwn = side.rows.prOwn }) end
	end
	for id, text in pairs(type(own) == "table" and own or {}) do
		local token = type(id) == "string" and id:match(":([%u_]+)$")
		if token and type(text) == "string" and not ns.EMPTY_AT_REST[token] then
			local before, out, after, row = text:match("^([%d.]+/[%d.]+/)([%d.]+)(@[%d.]+/[%d.]+/([%d.]+))$")
			if before and (tonumber(out) or 0) >= 1 and (tonumber(row) or 1) < 1 then
				own[id] = ("%s%.4f%s"):format(before, ns.PR_NOT_FULL, after)
			end
		end
	end
end
-- (A row's share out of fights, its links followed.)
local function LimitOut(values, base, key)
	local row = {}
	for _, part in ipairs({ "", "Calm", "Always", "LinkCalm", "LinkAlways" }) do
		local value = values[key .. part]
		if value == nil then value = base[key .. part] end
		row[key .. part] = value
	end
	return ns.PrColumnShare(row, key, 3)
end
-- (The mouse's or the gamepad UI's values in a store: its own, or its kept copy.)
local function LimitSide(store, mode)
	if (store.padValuesMode or "mouse") == mode then return store end
	local side = type(store.padStash) == "table" and store.padStash[mode]
	return type(side) == "table" and type(side.keys) == "table" and side.keys or nil
end
-- (Not one made by Save: it holds an earlier saved version, whatever its own version says.)
local function LimitOldBackup(list)
	for _, backup in ipairs(type(list) == "table" and list or {}) do
		if type(backup) == "table" and type(backup.settings) == "table" and backup.why ~= "save" then
			local a, b, c = tostring(backup.version):match("^v?(%d+)%.(%d+)%.(%d+)")
			if a and tonumber(a) * 1e6 + tonumber(b) * 1e3 + tonumber(c) < 2001075 then return backup.settings end
		end
	end
end
function ns.LimitFullForOld(db)
	ns.PersonalFormForOld(db, ns.LimitFullForImport)
	if not ranSincePowerLines then return end -- (straight from v2.1.74 or older: never had that slider)
	local backups = type(db.profileBackups) == "table" and db.profileBackups or {}
	local function Mend(store, name)
		local old = type(store) == "table" and LimitOldBackup(backups[name])
		if not old then return end
		local base = ns.RawProfileBase(name)
		for _, mode in ipairs({ "mouse", "pad" }) do
			local now, was = LimitSide(store, mode), LimitSide(old, mode)
			for _, key in ipairs(now and was and LIMIT_ROWS or {}) do
				local link = now[key .. "LinkAlways"]
				if link == nil then link = base[key .. "LinkAlways"] end
				-- (Linked: not the slider's, it gives the row columns of its own.)
				if link == false and now[key .. "Always"] == 1 and LimitOut(was, ns.DEFAULTS, key) < 1 then
					now[key .. "Always"] = ns.PR_NOT_FULL
				end
			end
		end
	end
	Mend(db, ns.ActiveProfile())
	for name, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Mend(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, name)
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.limitFullV1 then return end
	if not ns.newInstall then ns.LimitFullForOld(ns.db) end
	ns.db.limitFullV1 = true
end

-- Quality of Life is one page since 2026-12-28 (UI/QolPage.lua). Its helpers' page had a switch over them all
-- (handleQuality, off to start with) and most of them on under it: each is on now only if it ran, and starts off. The
-- Druid page's one tick (druidCatProwl) is its switch. The wheels have one switch, on if any of theirs was; theirs stay
-- under it as they were. The live settings, saved profiles, reset points, backups and older shared codes. (No built-in's
-- base has any of them on, so a copy that says nothing of one had its old default: QOL_PAGE_OLD.) Before a profile's
-- picked the page's switch is off, so its helpers are too. Tools/offline/qolpagematrix.lua. Cost: once ever, no base made.
local DEV_COPY = (...) == "CinematicDev" -- (some start on in the dev copy)
local QOL_PAGE_OLD = { dragEquipCharacter = issecretvalue == nil, talentLink = true, talentCalc = true, ahDressUp = false,
	centerPanels = false, dragPanels = true, chatCopyButton = DEV_COPY, chatHistory = DEV_COPY, chatKeepTab = false,
	loginZoom = false, reloadButton = false, reloadKeepWindows = true, addonListAll = DEV_COPY, xpLeft = DEV_COPY,
	hideCombatText = false }
function ns.QolPageForImport(store)
	if type(store) ~= "table" then return end
	local page = store.handleQuality == true
	if DEV_COPY and page and store.chatHistoryTime == nil then store.chatHistoryTime = true end
	for key, old in pairs(QOL_PAGE_OLD) do
		local on = store[key]
		if on == nil then on = old end
		store[key] = page and on and true or nil
	end
	store.handleQuality = nil
	local held = type(store.offUntilPicked) == "table" and store.offUntilPicked or nil
	if held then held.handleQuality = nil end
	if store.druidCatProwl == false then
		if store.handleDruid then store.handleDruid = false end
		if held and held.handleDruid then held.handleDruid = false end
	end
	store.druidCatProwl = nil
	for _, key in ipairs({ "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn", "wheelMarkerOn", "wheelWorldOn" }) do
		if store[key] then store.wheelsOn = true end
	end
	store.wheelVisionOn = nil -- (the Vision Wheel, gone: it turned Wheels on with none on, and a code said a newer version's: B285, B289)
end
function ns.QolPageForOld(db)
	local Convert = ns.QolPageForImport
	Convert(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			Convert(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Convert(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.qolPageV1 then return end
	if not ns.newInstall then ns.QolPageForOld(ns.db) end
	ns.db.qolPageV1 = true
end

-- Dungeon cleared's banner says the dungeon's name, with the bosses under it, for new installs and Resets (the user,
-- 2026-12-28). A player from before keeps VICTORY ACHIEVED and its lines: the live settings, saved profiles, backups and
-- older shared codes, wherever they say nothing. Not the reset points: a Reset brings the start.
-- Tools/offline/clearedmatrix.lua. Cost: once ever, two reads a copy.
function ns.ClearedWordsForImport(store)
	if type(store) ~= "table" then return end
	if store.clearedWords == nil then store.clearedWords = "victory" end
	if store.cardClearedBosses == nil then store.cardClearedBosses = false end
end
function ns.ClearedWordsForOld(db)
	local Keep = ns.ClearedWordsForImport
	Keep(db)
	for _, copy in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.clearedWordsKeptV1 then return end
	if not ns.newInstall then ns.ClearedWordsForOld(ns.db) end
	ns.db.clearedWordsKeptV1 = true
end

-- The Reload button on the screen and Hide combat text out of combat are gone (the user, 2026-12-28: "get rid of these
-- 2"): their switches and the button's saved place out of the live settings, saved profiles, reset points, backups and
-- shared codes. The game's combat text left off by a session cut short comes back at the login as any setting held does
-- (Core.lua's RestoreSavedCVars). Tools/offline/helpersgonematrix.lua. Cost: once ever, no table made.
function ns.HelpersGoneForImport(store)
	if type(store) ~= "table" then return end
	store.reloadButton, store.hideCombatText, store.reloadPoint = nil, nil, nil
	local held = type(store.offUntilPicked) == "table" and store.offUntilPicked or nil
	if held then held.reloadButton, held.hideCombatText = nil, nil end
end
function ns.HelpersGoneForOld(db, Drop)
	Drop = Drop or ns.HelpersGoneForImport
	Drop(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for _, copy in pairs(type(list) == "table" and list or {}) do
			Drop(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy)
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Drop(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.helpersGoneV1 then return end
	if not ns.newInstall then ns.HelpersGoneForOld(ns.db) end
	ns.db.helpersGoneV1 = true
end

-- Range Vision's spell icons under you are centered on their spot, as a row (2026-12-29). Before, the first stood on it and
-- the rest to its right: who has several up together keeps the row where it was, by as many pixels to the right as its middle
-- was (rangeHintNudge; gone once they move it). Icons shown at other times than the first stood on the spot alone, and still do.
-- The live settings, saved profiles, reset points, backups and older shared codes. Tools/offline/rangerowkeep.lua.
-- Cost: once ever, a base per saved profile and reset point.
function ns.RangeRowKeepForImport(store, base)
	if type(store) ~= "table" then return end
	local function Now(key)
		local value = store[key]
		if value == nil and base then value = base[key] end
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	local count, when = 0, nil
	for i, slot in ipairs(ns.RANGE_SLOTS_OF.You) do
		if (i == 1 or Now("rangeCopy" .. slot) == true) and Now(ns.RANGE_ROW_CHOICE[slot]) == "spell" then
			local mine = Now("rangePlaceWhen" .. slot)
			when = when or mine
			if mine == when or mine == "always" or when == "always" then count = count + 1 end
		end
	end
	if count < 2 then return end
	local scale = Now("rangeHintScale")
	if Now("rangeHintStyle") == false or Now("tabOn:" .. ns.RANGE_STYLE_TABS .. ":1") == false then scale = ns.DEFAULTS.rangeHintScale end
	store.rangeHintNudge = ((count - 1) * (24 * (tonumber(scale) or 1.5) + 3) + 1) / 2
end
function ns.RangeRowKeepForOld(db)
	local Keep = ns.RangeRowKeepForImport
	local function Base(name)
		local ok, base = pcall(ns.RawProfileBase, name)
		return ok and type(base) == "table" and base or nil
	end
	Keep(db)
	for _, list in ipairs({ db.profiles or false, db.profileResetPoints or false }) do
		for name, copy in pairs(type(list) == "table" and list or {}) do
			Keep(type(copy) == "table" and type(copy.settings) == "table" and copy.settings or copy, Base(name))
		end
	end
	local function Backups(list)
		for _, backup in ipairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then Keep(backup.settings) end
		end
	end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do Backups(list) end
	for _, entry in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		if type(entry) == "table" then Backups(entry.backups) end
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.rangeRowKeepV1 then return end
	if not ns.newInstall then
		if not ns.ModuleLoaded("visions") then return end -- (its settings aren't there to go by till it's back)
		ns.RangeRowKeepForOld(ns.db)
	end
	ns.db.rangeRowKeepV1 = true
end

-- "Enemies, any distance" on Always is Enemy players and Hostile NPCs on Always since 2026-12-29 (the user: it said the same
-- as those two and hid what they said). Only where everything stays as it was: not with a rule on one of the three, nor with
-- When ticks on it in place of Always, nor with a Target line that hides such a target (this line keeps its nameplate up, a
-- kind's doesn't). Those keep the line. plateNearWas...: which Always came from it, so it goes back as a distance is picked,
-- and the game's own names stay off past nameplate range (ns.plates.NamesOnPlates).
-- The live settings, saved profiles, reset points, backups and older shared codes, and the Distance line's clicks.
-- Tools/offline/nearbymovematrix.lua. Cost: once ever, and a few reads a click.
local NEAR_ROW = "NearbyEnemies"
local NEAR_TICKS = { "plateCombat", "plateCombatPvP", "plateCinematic", "plateInCities", "plateGroup", "plateTargetEnemy", "plateTargetFriendly" }
local function PlateRule(store, base, row)
	local rules = type(store.frameRules) == "table" and store.frameRules or base and base.frameRules
	local rule = type(rules) == "table" and rules["plate:" .. row]
	return rule and rule ~= "" and rule or nil
end
-- Whether the Target line keeps up every target that line would.
-- (old: a store from before "enemy" counted in fights too, targetWordsV1 below: its own "enemy" doesn't cover, its base's does.)
local function TargetCovers(store, base, old)
	local rule = PlateRule(store, base, "YourTarget")
	if not rule then
		local always = store.plateAlwaysYourTarget
		if always == nil and base then always = base.plateAlwaysYourTarget end
		if always == nil then always = ns.DEFAULTS.plateAlwaysYourTarget end
		return always == true
	end
	if type(rule) ~= "string" then return false end
	-- (Plain words with "or" between them, those three among them.)
	local said, word = {}, true
	for each in rule:gmatch("%S+") do
		if word and (not each:find("^%l+$") or each == "not" or each == "or" or each == "and") or not word and each ~= "or" then return false end
		if word then said[each] = true end
		word = not word
	end
	if word then return false end
	if said.enemy and not (old and type(store.frameRules) == "table") then return true end
	return said.enemyplayer and said.neutralplayer and said.hostilenpc or false
end
function ns.NearbyIntoKinds(store, base, old)
	if not store["plateAlways" .. NEAR_ROW] or PlateRule(store, base, NEAR_ROW) or not TargetCovers(store, base, old) then return false end
	for kind in pairs(ns.plates.NEAR_WAS) do
		if PlateRule(store, base, kind) then return false end
	end
	for kind, was in pairs(ns.plates.NEAR_WAS) do
		if not store["plateAlways" .. kind] then store["plateAlways" .. kind], store[was] = true, true end
	end
	store["plateAlways" .. NEAR_ROW] = false
	-- (Its ticks said nothing under its Always; left, they'd speak up now.)
	for _, prefix in ipairs(NEAR_TICKS) do if store[prefix .. NEAR_ROW] then store[prefix .. NEAR_ROW] = false end end
	for _, place in ipairs(ns.PLATE_PLACES) do
		if store["plateIn" .. place .. NEAR_ROW] then store["plateIn" .. place .. NEAR_ROW] = false end
	end
	return true
end
-- And back: whether both kinds are on Always, one at least by the line; into the line, its kinds' own ticks theirs again.
function ns.NearbyInKinds(store)
	local moved = false
	for kind, was in pairs(ns.plates.NEAR_WAS) do
		if not store["plateAlways" .. kind] or PlateRule(store, nil, kind) then return false end
		moved = moved or store[was] == true
	end
	return moved
end
function ns.KindsIntoNearby(store)
	if PlateRule(store, nil, NEAR_ROW) or not ns.NearbyInKinds(store) then return false end
	for kind, was in pairs(ns.plates.NEAR_WAS) do
		if store[was] then store["plateAlways" .. kind] = false end
	end
	store["plateAlways" .. NEAR_ROW] = true
	return true
end
-- (What a store from before leaves out was off, and the line's own Always on.)
function ns.NearbyForImport(store, base)
	if type(store) ~= "table" then return end
	for kind, was in pairs(ns.plates.NEAR_WAS) do
		if store["plateAlways" .. kind] == nil then store["plateAlways" .. kind] = false end
		store[was] = false
	end
	if store["plateAlways" .. NEAR_ROW] == nil then store["plateAlways" .. NEAR_ROW] = true end
	local yards = store.plateNearYards
	if yards == nil and base then yards = base.plateNearYards end
	if (yards or 0) == 0 then ns.NearbyIntoKinds(store, base, true) end
end
STEPS[#STEPS + 1] = function()
	if ns.db.nearbyIntoKindsV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, ns.NearbyForImport) end
	ns.db.nearbyIntoKindsV1 = true
end

-- Buff running out has a least length and lists of its own since 2026-12-29: before, any buff over a minute counted but the
-- ones on New buff's Except. Where it's on, both stay as they were; where it's off, it starts as a new install's. (Of the
-- Except list's own start, the ones that could never count aren't taken along: under a minute, no timer, or a debuff.)
-- Same places as the steps above. Tools/offline/buffendingkeep.lua. Cost: once ever.
local NEVER_COUNTED = { ["2479"] = true, ["8326"] = true, ["20584"] = true, ["1953"] = true, ["campfire nearby"] = true }
function ns.BuffEndingKeepForImport(store, base)
	if type(store) ~= "table" then return end
	local function Had(key)
		if store[key] ~= nil then return store[key] end
		if base and base[key] ~= nil then return base[key] end
		return ns.DEFAULTS[key]
	end
	if not Had("buffEnding") then return end
	local lust, never = {}, {}
	for _, id in ipairs(ns.LUST_DEBUFFS) do lust[tostring(id)] = true end
	for entry in tostring(Had("buffPeekIgnore") or ""):gmatch("[^,]+") do
		entry = entry:match("^%s*(.-)%s*$")
		if entry ~= "" and not NEVER_COUNTED[entry:lower()] and not lust[entry] then never[#never + 1] = entry end
	end
	store.buffEndingLongMinutes, store.buffEndingNever = 1, table.concat(never, ", ")
end
STEPS[#STEPS + 1] = function()
	if ns.db.buffEndingListsV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, ns.BuffEndingKeepForImport) end
	ns.db.buffEndingListsV1 = true
end

-- Rules' enemy, friendly and target count in fights too since 2026-12-29 (the user); before, out of real fights only, the
-- Calm Timer after one counting as out. So a rule from before says it: "(enemy and not combat)" where combat is the fight
-- alone (alone; ns.RuleFightAlone), "(enemy and (calm or not combat))" where it's the Calm Timer too. Left as it is where
-- a fight settles the answer anyway: joined by and with "not combat", nocombat or calm, or by or with combat, there or
-- round its brackets. enemy[secs:n]: counted from the fight's end in the Calm Timer too, as it was.
-- Every place a rule is kept, but the fight cards' and combat sounds': read at a fight's edge, where they always counted.
-- The live settings, saved profiles, reset points, backups and older shared codes (a camera trigger's: Camera/Shots.lua).
-- Tools/offline/targetwords.lua. Cost: once ever.
local TARGET_WORD = { enemy = true, friendly = true, target = true }
local EDGE_CARD = { ["card:combatIn"] = true, ["card:combatPvp"] = true, ["card:combatOut"] = true, ["card:boss"] = true }
local JOINS = { ["and"] = "and", ["&"] = "and", ["&&"] = "and", ["or"] = "or", ["|"] = "or", ["||"] = "or", ["not"] = "not", ["!"] = "not" }
-- A rule's words: { what, from, to, held }, what a join, a bracket, or a word's field ("" for a value word); held its
-- [secs:n] as written. nil for one that doesn't read. Its second answer: whether one is in names (field -> anything).
local function RuleTokens(text, names)
	local list, i, named = {}, 1, false
	while i <= #text do
		local from = text:find("%S", i)
		if not from then break end
		local each = text:match("^[()]", from) or text:match("^[&|]+", from) or text:match("^!", from)
		if each then
			i = from + #each
			local held = each == ")" and text:match("^%b[]", i) or nil -- (brackets held: since 2026-12-29)
			i = i + #(held or "")
			list[#list + 1] = { JOINS[each] or each, from, i - 1, held }
		else
			each = text:match("^[%w_]+", from)
			if not each then return nil end
			i = from + #each
			local tail, held = text:match('^:"[^"]*"', i) or text:match("^:[%w_,%.%-']*", i), nil
			if not tail then
				tail = text:match("^%b[]", i)
				held = tail
			end
			each = each:lower()
			local what = JOINS[each] or (tail and not held) and "" or ns.RULE_WORDS[each] or ""
			i = i + #(tail or "")
			list[#list + 1] = { what, from, i - 1, held }
			named = named or names[what] ~= nil
		end
	end
	return list, named
end
function ns.TargetWordsKept(text, alone)
	if type(text) ~= "string" then return text end
	local list, named = RuleTokens(text, TARGET_WORD)
	if not (list and named) then return text end -- (one that doesn't read: its ticks decide)
	-- Whether a fight settles the brackets' level at place k (a word's, or a bracket's) or one round it.
	local function Settled(k)
		local first, last = k, k
		while first and last do
			local open, close
			for _, step in ipairs({ -1, 1 }) do
				local depth, at, sameAnd = 0, (step == 1 and last or first) + step, true
				while list[at] do
					local what = list[at][1]
					if what == (step == 1 and "(" or ")") then depth = depth + 1
					elseif what == (step == 1 and ")" or "(") then
						if depth == 0 then
							if step == -1 then open = at else close = at end
							break
						end
						depth = depth - 1
					elseif depth == 0 then
						local before = list[at - 1] and list[at - 1][1]
						if what == "or" then sameAnd = false
						elseif list[at][4] then -- (held: it lags the fight)
						elseif sameAnd and (what == "nocombat" and before ~= "not" or what == "calm" and before ~= "not"
							or what == "combat" and before == "not" and (not list[at - 2] or list[at - 2][1] ~= "not")) then
							return true
						elseif what == "combat" and (before == nil or before == "or" or before == "(") then
							local after = list[at + 1] and list[at + 1][1]
							if after == nil or after == "or" or after == ")" then return true end
						end
					end
					at = at + step
				end
			end
			first, last = open, close
		end
		return false
	end
	local quiet = alone and "not combat" or "(calm or not combat)"
	local out, last = {}, 1
	for k, each in ipairs(list) do
		-- (One it wrote itself is left: a store seen twice.)
		if TARGET_WORD[each[1]] and (each[4] or not Settled(k)) and not text:find("^ and %(calm%[?[^%]()]*%]? or no[^()]*%)%)", each[3] + 1) then
			local word = text:sub(each[2], each[3])
			out[#out + 1] = text:sub(last, each[2] - 1)
			out[#out + 1] = "(" .. word .. " and " .. (each[4] and "(calm" .. each[4] .. " or nocombat)" or quiet) .. ")"
			last = each[3] + 1
		end
	end
	return table.concat(out) .. text:sub(last)
end
-- Every rule kept in a store (the live settings, a profile's, a shared code's) through Kept(text, alone, edge, key): alone,
-- where the fight is the fight alone; edge, for one read at a fight's edge: true, a fight card's, or a combat sound's own
-- ("in", "out", "kill", "wipe"); key, a row's.
local function EachRule(store, Kept)
	if type(store) ~= "table" then return end
	for key, text in pairs(type(store.frameRules) == "table" and store.frameRules or {}) do
		store.frameRules[key] = Kept(text, ns.RuleFightAlone(key), EDGE_CARD[key], key)
	end
	-- (What a line was before Never or its switch: "frameRules|<row>" -> its rule.)
	for _, was in pairs(type(store.rowWas) == "table" and store.rowWas or {}) do
		for path, text in pairs(type(was) == "table" and was or {}) do
			local key = type(path) == "string" and path:match("^frameRules|(.+)$")
			if key then was[path] = Kept(text, ns.RuleFightAlone(key), EDGE_CARD[key], key) end
		end
	end
	for key, text in pairs(type(store.cameraRows) == "table" and store.cameraRows or {}) do
		if type(key) == "string" and key:find("%.cond$") then store.cameraRows[key] = Kept(text, true) end
	end
	for _, group in pairs(type(store.cooldownPlaceGroups) == "table" and store.cooldownPlaceGroups or {}) do
		if type(group) == "table" then group.cql = Kept(group.cql, true) end
	end
	for key, text in pairs(store) do
		if type(text) == "string" and type(key) == "string"
			and (key == "combatSounds" or key == "cardTimeSounds" or key:find("^cardSounds_")) then
			local chunks = {}
			for chunk in text:gmatch("[^;]+") do
				local edge, rule, sounds = chunk:match("^(%a+)#([^#]*)#(.*)$")
				chunks[#chunks + 1] = edge and edge .. "#" .. Kept(rule, true, key == "combatSounds" and edge or nil) .. "#" .. sounds
					or chunk
			end
			store[key] = table.concat(chunks, ";")
		end
	end
	-- (The other input's kept copy: mouse or gamepad.)
	for _, side in pairs(type(store.padStash) == "table" and store.padStash or {}) do EachRule(side, Kept) end
end
function ns.TargetWordsForImport(store)
	EachRule(store, function(text, alone, edge) return edge and text or ns.TargetWordsKept(text, alone) end)
end
STEPS[#STEPS + 1] = function()
	if ns.db.targetWordsV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, function(store) ns.TargetWordsForImport(store) end) end
	ns.db.targetWordsV1 = true
end

-- Each rule word is one condition since 2026-12-29 (the user). A rule from before says what its word had in it:
--   combat: the fight alone everywhere; a row's own (not alone, ns.RuleFightAlone) had the Calm Timer after it too;
--   boss: a boss fight, no longer a boss targeted out of one (targetboss);
--   hostile, neutral (the mouse's and focus's too): dead ones as well, where only enemies, alive, were;
--   moving, fast, controlled, city, inn: on a flight path as anywhere, where they were false;
--   autorun: not RP walk, which it had in it.
-- Each: the word's text, written out as was; Where it's one word less ("not combat"): that. off, sure: words that settle
-- the answer where the two differ, so it's left as it is: off, joined by and (true: the word, "not": the word with not
-- before it, false then), sure, joined by or (true then).
-- Not the same to the last case: out of fights, boss as targetboss has it (the game's own boss mark counts; one in a
-- scenario doesn't). Tools/offline/onecondition.lua. Cost: once ever.
local NOT_FLYING = { taxi = "not" }
local ONE = {
	combat = { text = "(%s or calm)", quiet = "nocombat", off = { nocombat = true, calm = "not" }, sure = { calm = true } },
	boss = { text = "(%s or (enemy and targetboss))", after = "^%s+or%s+%(enemy and targetboss%)" },
	autorun = { text = "(%s or rpwalk)", off = { rpwalk = "not" }, sure = { rpwalk = true } },
	-- (Beside world, which is true on every flight over a city or an inn.)
	city = { text = "(%s and not taxi)", off = NOT_FLYING, sure = { taxi = true, world = true } },
}
ONE.inn = ONE.city
for _, word in ipairs({ "moving", "fast", "controlled" }) do
	ONE[word] = { text = "(%s and not taxi)", off = NOT_FLYING, sure = { taxi = true } }
end
for _, prefix in ipairs({ "", "hover", "focus" }) do
	local side = { text = "(%s and " .. prefix .. "enemy)", off = { [prefix .. "enemy"] = true } }
	ONE[prefix .. "hostile"], ONE[prefix .. "neutral"] = side, side
end
-- Whether the brackets' level at place k (or one round it) comes out the same whatever that word says there.
local function SettledBy(list, k, one)
	local first, last = k, k
	while first and last do
		local open, close
		for _, step in ipairs({ -1, 1 }) do
			local depth, at, sameAnd = 0, (step == 1 and last or first) + step, true
			while list[at] do
				local what = list[at][1]
				if what == (step == 1 and "(" or ")") then depth = depth + 1
				elseif what == (step == 1 and ")" or "(") then
					if depth == 0 then
						if step == -1 then open = at else close = at end
						break
					end
					depth = depth - 1
				elseif depth == 0 and what == "or" then sameAnd = false
				elseif depth == 0 and not list[at][4] then -- (held: it lags)
					local before = list[at - 1] and list[at - 1][1]
					local off = sameAnd and one.off and one.off[what]
					if off == true and before ~= "not" then return true end
					if off == "not" and before == "not" and (not list[at - 2] or list[at - 2][1] ~= "not") then return true end
					if one.sure and one.sure[what] and (before == nil or before == "or" or before == "(") then
						local after = list[at + 1] and list[at + 1][1]
						if after == nil or after == "or" or after == ")" then return true end
					end
				end
				at = at + step
			end
		end
		if close and list[close][4] then return false end -- (held brackets: they lag what's in them)
		first, last = open, close
	end
	return false
end
function ns.OneConditionKept(text, alone, edge)
	if type(text) ~= "string" then return text end
	local list, named = RuleTokens(text, ONE)
	if not (list and named) then return text end
	local out, last = {}, 1
	for k, each in ipairs(list) do
		local what, held = each[1], each[4]
		local one = ONE[what]
		-- (As a fight starts, and at a boss fight's end, which reads as one: the same boss.)
		if what == "boss" and edge and edge ~= true and edge ~= "out" then one = nil end
		if what == "combat" and alone and not held then one = nil end
		if one and (held or not SettledBy(list, k, one)) and not (one.after and text:find(one.after, each[3] + 1)) then
			local from, new = each[2]
			local word = text:sub(each[2], each[3] - #(held or ""))
			if held then
				-- (The count was all of it: the fight and the Calm Timer as one, for a row read by the fight alone too.)
				new = one.text:format(word) .. held
				if what == "combat" and alone then new = "(" .. word .. " and " .. new .. ")" end
			elseif one.quiet and list[k - 1] and list[k - 1][1] == "not" then
				from, new = list[k - 1][2], one.quiet
			else
				new = one.text:format(word)
				-- (No brackets where they'd say nothing: nothing beside it but its own join.)
				local join = new:match("^%([%w_]+ (%a+) ")
				local before, after = list[k - 1] and list[k - 1][1], list[k + 1] and list[k + 1][1]
				if (before == nil or before == "(" or before == join) and (after == nil or after == ")" or after == join) then
					new = new:sub(2, -2)
				end
			end
			out[#out + 1] = text:sub(last, from - 1)
			out[#out + 1] = new
			last = each[3] + 1
		end
	end
	return table.concat(out) .. text:sub(last)
end
-- (A row's own start rule stays as it is now: only effect:inn's, "inn", has one of the words bare, and no flight is in an inn.)
function ns.OneConditionForImport(store)
	EachRule(store, function(text, alone, edge, key)
		if key and text == ns.RULE_DEFAULTS[key] then return text end
		return ns.OneConditionKept(text, alone, edge)
	end)
end
STEPS[#STEPS + 1] = function()
	if ns.db.oneConditionV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, function(store) ns.OneConditionForImport(store) end) end
	ns.db.oneConditionV1 = true
end

-- Emote Vision's "Someone nearby levels up" is on for a new install and a
-- Reset, off for a player from before, as the Pet ability card (the user,
-- 2026-12-29). Tools/offline/nearlevelupdate.lua. Cost: once ever.
ns.NEAR_LEVEL_ON_NEW = { "emoteVisionNearLevel" }
STEPS[#STEPS + 1] = function()
	if ns.db.nearLevelOnNewV1 then return end
	if not ns.newInstall then
		if ns.DEFAULTS.emoteVisionNearLevel == nil then return end -- (Visions left out: once it's back)
		ns.CardsOnForNewOnly(ns.db, ns.NEAR_LEVEL_ON_NEW)
	end
	ns.db.nearLevelOnNewV1 = true
end

-- Talents button when inspecting is gone (the user, 2026-12-31: "Remove it all"): its two buttons ran the game's talents
-- and inspect windows as ours, and the action bars vanished in the next fight (issue 9, B4). Its switch out of the live
-- settings, saved profiles, reset points, backups and shared codes. Tools/offline/helpersgonematrix.lua. Cost: once ever.
function ns.TalentLinkGoneForImport(store)
	if type(store) ~= "table" then return end
	store.talentLink = nil
	if type(store.offUntilPicked) == "table" then store.offUntilPicked.talentLink = nil end
end
STEPS[#STEPS + 1] = function()
	if ns.db.talentLinkGoneV1 then return end
	if not ns.newInstall then ns.HelpersGoneForOld(ns.db, ns.TalentLinkGoneForImport) end
	ns.db.talentLinkGoneV1 = true
end

-- The Shoulder Cam's Show in row starts as "not indoors" since 2026-12-31 (the user: new installs and Resets only; it was
-- "not indoors or instance"). The live settings hold the old rule already (Core.lua saves a row's start rule as they load);
-- a saved profile, reset point, backup or older shared code with none gets it written. A rule of the player's own, or a
-- cleared one (""), stays. Tools/offline/shoulderdefaultrule.lua. Cost: once ever, a base per saved profile.
function ns.ShoulderRuleOldForImport(store, base)
	if type(store) ~= "table" then return end
	if type(store.frameRules) ~= "table" then
		-- (With no rules of its own it went by its base's: those, all of them.)
		local rules = {}
		for key, rule in pairs(base and type(base.frameRules) == "table" and base.frameRules or ns.RULE_DEFAULTS) do rules[key] = rule end
		rules["shoulder:cam"] = ns.SHOULDER_RULE_OLD
		store.frameRules = rules
	elseif store.frameRules["shoulder:cam"] == nil then
		store.frameRules["shoulder:cam"] = ns.SHOULDER_RULE_OLD
	end
end
STEPS[#STEPS + 1] = function()
	if ns.db.shoulderNotIndoorsV1 then return end
	if not ns.newInstall then ns.PersonalFormForOld(ns.db, ns.ShoulderRuleOldForImport) end
	ns.db.shoulderNotIndoorsV1 = true
end

-- Runs them all, each on its own: an error is logged and reported (the
-- addon's error net, Diagnostics.lua), and the steps after it still run.
-- (A new step that reads Visions code, ns.CARD_STYLES and the like: only
-- if ns.ModuleLoaded("visions"), and not marked done otherwise, so it runs
-- once Visions is loaded again. Left out, Modules.lua, that code isn't
-- there, and "ns.X or {}" would do nothing and mark it done.
-- Tools/offline/modules.lua fails on a step's error with Visions off.)
function ns.RunMigrations()
	ranSinceRollsRow = ns.db.nearbyEnemiesOffV1 == true
	ranSincePowerLines = ns.db.personalManaGradV1 == true
	for index, step in ipairs(STEPS) do
		local ok, err = xpcall(step, function(message)
			return tostring(message) .. "\n" .. ns.Stack(3)
		end)
		if not ok then
			ns.migrationErrors = ns.migrationErrors or {}
			ns.migrationErrors[#ns.migrationErrors + 1] = ("step %d: %s"):format(index, tostring(err):match("^[^\n]*"))
			if ns.ReportError then pcall(ns.ReportError, err) end
		end
	end
end
