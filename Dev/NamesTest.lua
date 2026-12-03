-- /cine debug namestest [steps]: one run on a player's report (2026-11-14):
-- with Cinematic on, even on Blank Slate, names over heads show only near
-- them, with a band further out where units have no name at all. Stand in a
-- busy city with players near and far on screen. A kit test
-- (Dev/TestKit.lua), hands off, CineMode left as you have it: each timed
-- step takes a screenshot 4 seconds in, and the log gets every name and
-- plate setting (yours, the game's default, saved by us, which of our sets
-- holds it) and each plate up now (kind, distance, plate and name
-- shown/alpha).
--   1 as is:       Cinematic running as it is now, friendly names kept up
--                  (ns.namesTestKeepFriends, steps 1 and 2: the player's
--                  setup; the Cinema profile hides them, so the first run,
--                  2026-11-15, had no names to lose);
--   2 no sight:    likewise, Cinematic's sight check off (PlateParts.lua's
--                  sight: a name-only plate's name hides while the game dims
--                  its plate, and a new plate's starts hidden till it's
--                  clear). If the game also dims plates by distance, the
--                  band past ~28 yards has plates (so no game names) and no
--                  names of ours: do they come up in this step?
--   3 paused:      Cinematic stopped (ns.Suspend, every setting of ours put
--                  back), through step 5, started again as the test ends:
--                  do the far names come back?
--   4 plates off:  friendly nameplates switched off for the step;
--   5 plates on:   friendly nameplates switched on for the step.
-- Each plate's line has its own alpha, sight and our text (2nd report,
-- Ironforge 2026-11-14: near names ours, far ones the game's, a band of
-- none between, 9 friendly plates up showing only names). 4 and 5 show the game's own rule: a unit with a plate loses its name over
-- its head. The settings are put back after each (and at the next login
-- after a /reload mid-run: the kit's putBack). Into its own saved list,
-- CinematicDB.namesTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local SETUP, STEP, SHOT = 12, 10, 4 -- seconds: setup, each step, the screenshot into a step

local FRIEND_PLATES = { "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs" }

-- The settings logged: every UnitName*/nameplate* one the client lists, else these.
local FALLBACK = { "UnitNameOwn", "UnitNameNPC", "UnitNameHostleNPC", "UnitNameInteractiveNPC",
	"UnitNameFriendlySpecialNPCName", "UnitNameNonCombatCreatureName", "UnitNameFriendlyPlayerName",
	"UnitNameEnemyPlayerName", "UnitNamePlayerGuild", "UnitNamePlayerPVPTitle", "UnitNameFocused",
	"UnitNameFriendlyMinionName", "UnitNameFriendlyPetName", "UnitNameEnemyMinionName", "UnitNameForceHideMinus",
	"nameplateShowAll", "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs",
	"nameplateShowEnemies", "nameplateShowEnemyPlayers", "nameplateShowOnlyNames",
	"nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateForceShowUnitName", "nameplateMaxDistance",
	"nameplateShowOffscreen", "nameplateOccludedAlphaMult" }

local STEPS = {
	{ key = "as is", say = "AS IS, friendly names kept. Don't move: hands off." },
	{ key = "no sight", say = "Cinematic's SIGHT CHECK OFF for this step. Don't move: hands off." },
	{ key = "paused", say = "Cinematic PAUSED (a red chat line says so, it starts again after). Don't move: hands off." },
	{ key = "plates off", say = "Friendly NAMEPLATES OFF for this step. Don't move: hands off." },
	{ key = "plates on", say = "Friendly NAMEPLATES ON for this step. Don't move: hands off." },
}

local run -- the kit's run going now

local function Say(text)
	if run then run:Log(text) end
end

local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end

local function Call(f, ...)
	if not f then return nil end
	local ok, a, b = pcall(f, ...)
	if ok then return a, b end
	return nil
end

local function CVarNames()
	local names, seen = {}, {}
	local all = C_Console and Call(C_Console.GetAllCommands)
	if type(all) == "table" then
		for _, info in ipairs(all) do
			local name = type(info) == "table" and info.command
			if type(name) == "string" and (name:find("^UnitName") or name:find("^nameplateShow")
				or name:find("^nameplateForceShow") or name == "nameplateMaxDistance") and not seen[name:lower()] then
				seen[name:lower()] = true
				names[#names + 1] = name
			end
		end
	end
	for _, name in ipairs(FALLBACK) do
		if not seen[name:lower()] and GetCVar(name) ~= nil then
			seen[name:lower()] = true
			names[#names + 1] = name
		end
	end
	table.sort(names)
	return names
end

-- Every name and plate setting: its value, and where it isn't the game's
-- default, the default; saved by us, held by which set, kept as yours.
local function LogCVars(title)
	Say("  " .. title .. " (value [default] [saved by us] [held by] [kept yours]):")
	local db = ns.db or {}
	local line = {}
	for _, name in ipairs(CVarNames()) do
		local value = GetCVar(name)
		local default = Call(GetCVarDefault, name)
		local parts = { name .. "=" .. Plain(value) }
		if default ~= nil and tostring(default) ~= tostring(value) then parts[#parts + 1] = "[default " .. Plain(default) .. "]" end
		local saved = db.savedCVars and db.savedCVars[name]
		if saved ~= nil then parts[#parts + 1] = "[saved " .. Plain(saved) .. "]" end
		local holder = ns.CVarHolder and ns.CVarHolder(name)
		if holder then parts[#parts + 1] = "[held: " .. tostring(holder.label) .. "]" end
		if db.cvarsLeftAlone and db.cvarsLeftAlone[name] then parts[#parts + 1] = "[kept yours]" end
		line[#line + 1] = table.concat(parts, " ")
		if #line == 4 then
			Say("    " .. table.concat(line, ", "))
			line = {}
		end
	end
	if #line > 0 then Say("    " .. table.concat(line, ", ")) end
end

local function LogState()
	local db = ns.db or {}
	Say(("  state: profile %s, enabled %s, CineMode %s, paused %s, Nameplates page %s, outside CineMode %s, " ..
		"Chat Cam immersive %s, Name Style %s, combat %s"):format(tostring(ns.ActiveProfile and ns.ActiveProfile()),
		tostring(db.enabled), tostring(ns.lastCinematic), tostring(ns.IsSuspended and ns.IsSuspended()),
		tostring(db.handlePlates), tostring(db.outsideCinePlates),
		tostring(ns.ChatCamImmersive and ns.ChatCamImmersive() or false), tostring(db.plateNameStyle),
		tostring(InCombatLockdown())))
	local held = {}
	for _, set in ipairs(ns.cvarSets or {}) do
		if set.active then held[#held + 1] = tostring(set.label) end
	end
	Say("  our sets holding now: " .. (#held > 0 and table.concat(held, "; ") or "none"))
end

local function Kind(unit)
	local player = Call(UnitIsPlayer, unit)
	local friend = Call(UnitIsFriend, "player", unit)
	local reaction = Call(UnitReaction, unit, "player")
	return ("%s %s%s"):format(Plain(friend) == "true" and "friendly" or (Plain(friend) == "false" and "hostile" or "?"),
		Plain(player) == "true" and "player" or "npc", reaction and (" r" .. Plain(reaction)) or "")
end

local function Distance(unit)
	local squared, checked = Call(UnitDistanceSquared, unit)
	if type(squared) == "number" and not (issecretvalue and issecretvalue(squared)) and checked then
		return ("%.0fyd"):format(math.sqrt(squared))
	end
	-- (Bands: 3 = 10 yards, 4 = 28.)
	for _, band in ipairs({ { 3, "<10yd" }, { 4, "<28yd" } }) do
		if Call(CheckInteractDistance, unit, band[1]) == true then return band[2] end
	end
	return ">28yd?"
end

local function Visible(region)
	if not region then return "none" end
	if region.IsForbidden and Call(region.IsForbidden, region) then return "forbidden" end
	return ("%s a%s"):format(Plain(Call(region.IsVisible, region)), Plain(Call(region.GetEffectiveAlpha, region)))
end

-- Each plate up now: its unit's kind and distance, the plate and its name.
local function LogPlates()
	local plates = C_NamePlate and Call(C_NamePlate.GetNamePlates) or {}
	local named, total = 0, 0
	Say(("  plates up: %d"):format(#plates))
	for i, plate in ipairs(plates) do
		total = total + 1
		local forbidden = plate.IsForbidden and Call(plate.IsForbidden, plate)
		if forbidden then
			Say(("    %d: forbidden plate"):format(i))
		else
			local frame = plate.UnitFrame
			local unit = plate.namePlateUnitToken or (frame and frame.unit)
			local name = frame and frame.name
			local alpha = name and Call(name.GetEffectiveAlpha, name)
			alpha = type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) and alpha or 1
			-- (Ours counts too: the game's own sits at 0 under it, PlateParts.lua.)
			local okSight, sightInfo, ours = false, nil, false
			if ns.DescribePlateSight then okSight, sightInfo, ours = pcall(ns.DescribePlateSight, plate) end
			local nameShown = name and Call(name.IsVisible, name) == true and alpha > 0.05 or (okSight and ours)
			if nameShown then named = named + 1 end
			Say(("    %d: %s, %s, plate %s, name %s, bar %s | %s"):format(i,
				unit and Kind(unit) or "no unit", unit and Distance(unit) or "?", Visible(plate), Visible(name),
				Visible(frame and (frame.healthBar or (frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar))),
				okSight and tostring(sightInfo) or "no sight info"))
		end
	end
	return named, total
end

-- Sets settings for a step; returns how to put them back.
-- (Kept in the kit's undo too: a /reload mid-step gets them back at login.)
local function SetCVars(names, value)
	local old = {}
	for _, name in ipairs(names) do
		local now = GetCVar(name)
		if now ~= nil then
			old[name] = now
			run:Keep("cvar:" .. name, now)
			if not pcall(SetCVar, name, value) then Say("  couldn't set " .. name) end
		end
	end
	return function()
		for name, was in pairs(old) do pcall(SetCVar, name, was) end
	end
end

-- Steps 3 to 5 run with Cinematic stopped, started again as the test ends:
-- 4 and 5 only ask the game, and with CineMode holding the plate settings
-- it saved the test's 0 as yours (2026-11-14 run: friendly plates saved 0).
local function Pause(why)
	if ns.Suspend and not (ns.IsSuspended and ns.IsSuspended()) then
		ns.Suspend(why)
		run:Keep("paused", true)
	end
end
local APPLY = {
	["as is"] = function()
		ns.namesTestKeepFriends = true
		return function() ns.namesTestKeepFriends = nil end
	end,
	["no sight"] = function()
		ns.namesTestKeepFriends, ns.namesTestNoSight = true, true
		return function() ns.namesTestKeepFriends, ns.namesTestNoSight = nil, nil end
	end,
	["paused"] = function() Pause("names test, step 3") end,
	["plates off"] = function()
		Pause("names test, step 4")
		return SetCVars(FRIEND_PLATES, "0")
	end,
	["plates on"] = function()
		Pause("names test, step 5")
		return SetCVars(FRIEND_PLATES, "1")
	end,
}

-- One timed step: its change, a shot 4 s in with what's on screen logged,
-- the rest of its time, then its change put back. (In a fight the game won't
-- change plate settings: SKIP.)
local function Step(number)
	local step = STEPS[number]
	return function(r)
		run = r
		if InCombatLockdown() then return r:Skip("in a fight: plate settings can't change") end
		local ok, undo = pcall(APPLY[step.key])
		if not ok then Say("error: " .. tostring(undo)) end
		r:Sleep(SHOT)
		r:Shot(("step %d %s"):format(number, step.key))
		LogState()
		LogCVars("settings now")
		local named, total = LogPlates()
		r:Log(("recorded: %d of %d plates with a name showing"):format(named or 0, total or 0))
		r:Sleep(math.max(0, STEP - SHOT - 2.7)) -- (the shot's own pauses counted)
		if ok and undo then
			local fine, err = pcall(undo)
			Say("put back" .. (fine and "" or (": " .. tostring(err))))
		end
	end
end

-- The test's flags off, the friendly plate settings as they were, and
-- Cinematic started again (a run cut off too, at the next login).
local function PutBack(extra)
	local said = {}
	ns.namesTestKeepFriends, ns.namesTestNoSight = nil, nil
	for key, was in pairs(extra) do
		local name = type(key) == "string" and key:match("^cvar:(.+)$")
		if name and GetCVar(name) ~= was then
			pcall(SetCVar, name, was)
			said[#said + 1] = name .. "=" .. tostring(was)
		end
	end
	if extra.paused == true and ns.Resume and ns.IsSuspended and ns.IsSuspended() then
		ns.Resume()
		said[#said + 1] = "Cinematic started again"
	end
	if run then LogCVars("settings after") end
	run = nil
	return #said > 0 and table.concat(said, ", ") or "flags off"
end

ns.TestKit.Define({
	name = "namestest",
	key = "namesTest",
	title = "Names over heads",
	about = "names over heads missing far off: as is, no sight check, Cinematic paused, friendly plates off and on",
	needs = "A busy city, zoomed out, looking down a street with players and NPCs near and far (60+ yards), out of a fight",
	cineMode = true, -- (as is: CineMode left as you have it)
	cvars = FRIEND_PLATES,
	files = { "Plates/PlateParts.lua", "Effects.lua" },
	context = function()
		return "Cinematic " .. tostring(C_AddOns and C_AddOns.GetAddOnMetadata
			and Call(C_AddOns.GetAddOnMetadata, "Cinematic", "Version"))
	end,
	setup = function(r)
		run = r
		LogState()
		LogCVars("settings at start")
		if InCombatLockdown() then return end
		r:Prompt("Hands off from now on: don't move or turn till the end (in a BUSY CITY, zoomed out, looking down a"
			.. " street with players and NPCs both NEAR and FAR, 60+ yards).", ("Starts in %d s"):format(SETUP), SETUP,
			nil, true)
		r:Sleep(SETUP)
	end,
	putBack = PutBack,
	-- (Each step's say is STEPS' words, on the box as it starts.)
	steps = {
		{ key = "as-is", title = "as is, friendly names kept", say = STEPS[1].say, seconds = STEP, handsOff = true,
			run = Step(1) },
		{ key = "no-sight", title = "Cinematic's sight check off", say = STEPS[2].say, seconds = STEP, handsOff = true,
			run = Step(2) },
		{ key = "paused", title = "Cinematic paused", say = STEPS[3].say, seconds = STEP, handsOff = true, run = Step(3) },
		{ key = "plates-off", title = "friendly nameplates off", say = STEPS[4].say, seconds = STEP, handsOff = true,
			run = Step(4) },
		{ key = "plates-on", title = "friendly nameplates on", say = STEPS[5].say, seconds = STEP, handsOff = true,
			run = Step(5) },
	},
})

-- /cine debug recentallies: the probe for a Recent allies row on Name Style
-- (2026-12-03: the game's names over heads show recent allies in a light
-- blue; ours, up instead in CineMode, don't). Hands off, no ally needed near:
--   1 api:    the system's switches, the list (asked for if not ready yet), and
--             for each ally on it whether IsRecentAllyByGUID / ByFullName say
--             yes; a stranger's and your own GUID; the cost of a call.
--   2 plates: every player plate up now, whether the game calls it an ally and
--             the Name Style row Cinematic puts its name in.
-- Into CinematicDB.recentAlliesTestLog.
local function AllyAsk(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return "error: " .. tostring(value) end
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end

local allyList = {}

local function AlliesApi(r)
	local api = C_RecentAllies
	if not (api and api.IsRecentAllyByGUID) then return r:Skip("no C_RecentAllies on this client") end
	r:Log(("supported %s, enabled %s, data ready %s"):format(AllyAsk(api.IsSystemSupported),
		AllyAsk(api.IsSystemEnabled), AllyAsk(api.IsRecentAllyDataReady)))
	if AllyAsk(api.IsRecentAllyDataReady) ~= "true" and api.TryRequestRecentAlliesData then
		pcall(api.TryRequestRecentAlliesData)
		for i = 1, 20 do
			if AllyAsk(api.IsRecentAllyDataReady) == "true" then
				r:Log(("data ready after asking, %.1f s"):format(i * 0.5))
				break
			end
			r:Sleep(0.5)
		end
	end
	local ok, list = pcall(api.GetRecentAllies)
	list = ok and type(list) == "table" and list or {}
	r:Log(("%d recent allies on the list"):format(#list))
	wipe(allyList)
	local agree, asked = 0, 0
	for i, ally in ipairs(list) do
		local c = ally.characterData or {}
		local s = ally.stateData or {}
		if c.guid then allyList[c.guid] = c.fullName or c.name or "?" end
		if i <= 15 and c.guid then
			asked = asked + 1
			local byGuid = AllyAsk(api.IsRecentAllyByGUID, c.guid)
			local byName = c.fullName and AllyAsk(api.IsRecentAllyByFullName, c.fullName) or "no name"
			if byGuid == "true" then agree = agree + 1 end
			r:Log(("ally %d: %s, %s; by GUID %s, by name %s; online %s, pinned %s; location %q"):format(i,
				tostring(c.fullName), tostring(c.guid), byGuid, byName, tostring(s.isOnline),
				AllyAsk(api.IsRecentAllyPinned, c.guid), tostring(s.currentLocation)))
		end
	end
	-- (Can a plate hold wait for an online ally in your zone? Their location beside yours.)
	r:Log(("you: zone %q, real zone %q, subzone %q, map %s"):format(tostring(GetZoneText()), tostring(GetRealZoneText()),
		tostring(GetSubZoneText()), tostring(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))))
	local own = UnitGUID("player")
	r:Log(("your own GUID: %s; a made-up player GUID: %s"):format(AllyAsk(api.IsRecentAllyByGUID, own),
		AllyAsk(api.IsRecentAllyByGUID, "Player-0000-00000000")))
	-- (The cost: a plate asks once as it comes up, Name Style's row kept per plate.)
	local sample = next(allyList) or own
	local before, kb = debugprofilestop(), collectgarbage("count")
	for _ = 1, 1000 do pcall(api.IsRecentAllyByGUID, sample) end
	local ms, garbage = debugprofilestop() - before, collectgarbage("count") - kb
	r:Log(("1000 calls: %.3f ms (%.4f ms each), %.1f KB garbage"):format(ms, ms / 1000, garbage))
	if #list == 0 then return r:Skip("no recent allies on this character's list: the yes answers untested") end
	r:Verdict(agree == asked, ("IsRecentAllyByGUID says yes for %d of %d allies on the list"):format(agree, asked))
end

local function AlliesPlates(r)
	local api = C_RecentAllies
	if not (api and api.IsRecentAllyByGUID) then return r:Skip("no C_RecentAllies on this client") end
	local players, allies = 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local okGuid, guid = pcall(UnitGUID, unit or "")
		if okGuid and type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) and guid:find("^Player%-") then
			players = players + 1
			local yes = AllyAsk(api.IsRecentAllyByGUID, guid)
			if yes == "true" then allies = allies + 1 end
			local row = ns.NameRowOf and plate.UnitFrame and AllyAsk(ns.NameRowOf, plate.UnitFrame, unit) or "?"
			if players <= 25 or yes == "true" then
				r:Log(("plate %s: %s; ally %s (on the list %s); can attack %s; name row %s"):format(tostring(unit),
					AllyAsk(UnitName, unit), yes, allyList[guid] and "yes" or "no", AllyAsk(UnitCanAttack, "player", unit), row))
			end
		end
	end
	r:Log(("%d player plates up, %d of them recent allies"):format(players, allies))
	r:Pass("plates read")
end

-- (Does the game's own color table, C_UIColor.GetColors (the globals like
-- NORMAL_FONT_COLOR), have one for allies' or friends' names? Every color
-- whose name has one of these words, with its value.)
local COLOR_WORDS = { "ALLY", "ALLIES", "RECENT", "FRIEND", "PARTY", "RAID", "GROUP", "NAME", "UNIT",
	"PLAYER", "BLUE", "REACTION", "SELECTION", "SOCIAL", "GUILD" }
local function AlliesColors(r)
	if not (C_UIColor and C_UIColor.GetColors) then return r:Skip("no C_UIColor.GetColors on this client") end
	local ok, colors = pcall(C_UIColor.GetColors)
	if not ok or type(colors) ~= "table" then return r:Fail("GetColors: " .. tostring(colors)) end
	local hits = 0
	for _, each in ipairs(colors) do
		local tag, c = tostring(each.baseTag), each.color or {}
		for _, word in ipairs(COLOR_WORDS) do
			if tag:find(word, 1, true) then
				hits = hits + 1
				r:Log(("color %s: %.3f, %.3f, %.3f (%s)"):format(tag, c.r or -1, c.g or -1, c.b or -1,
					c.GenerateHexColor and c:GenerateHexColor() or "?"))
				break
			end
		end
	end
	r:Log(("%d colors in the game's table, %d named with those words"):format(#colors, hits))
	r:Pass("colors read")
end

-- 4 showin (the feature, built 2026-12-03, Tools/recent-allies-plan.md):
-- CineMode on, a friendly player plate near you made an ally for the test
-- (ns.recentAllyStandIn in place of the list, NameRowLook.lua: never the
-- game's C_RecentAllies calls swapped, which would taint its table for the
-- session; put back after). Checks: friendly player plates come on for the Recent allies
-- row only while the "ally" is online in your zone (every other row's want
-- held off for it); our name on the ally's plate reads #53c9ff, other
-- players' don't; the Names grid's Recent allies row (Always) brings that
-- name up and no other (ticked vs unticked, Friendly players' names off for
-- it); the frame time, camera still, with the ally here vs elsewhere (the
-- plates' cost). Logs whether the real list's locations change over the step
-- (RECENT_ALLY_DATA_UPDATED events, their locations before and after).
local allyStub -- (the real FriendRowWanted, while the stand-in ally is up)
local function AllyStubOff()
	if not allyStub then return false end
	ns.recentAllyStandIn = nil
	ns.plates.FriendRowWanted = allyStub.wanted
	ns.EmoteWantsPlates = allyStub.emote
	allyStub = nil
	if ns.RecentAlliesChanged then ns.RecentAlliesChanged() end
	if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
	return true
end
local ALLY_HEX = "53c9ff"
local function TextHex(text)
	local r, g, b = text:GetTextColor()
	if issecretvalue and (issecretvalue(r) or issecretvalue(g)) then return "secret" end
	return ("%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
-- (Friendly players' plates up now, not you, not your group: { plate, unit, guid, name }.)
local function FriendlyPlayerPlates()
	local out = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local okGuid, guid = pcall(UnitGUID, unit or "")
		if okGuid and type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) and guid:find("^Player%-")
			and AllyAsk(UnitIsUnit, unit, "player") ~= "true" and AllyAsk(UnitIsFriend, "player", unit) == "true"
			and AllyAsk(UnitInParty, unit) ~= "true" and AllyAsk(UnitInRaid, unit) ~= "true" then
			out[#out + 1] = { plate = plate, unit = unit, guid = guid, name = AllyAsk(UnitName, unit) }
		end
	end
	return out
end
-- (A player's plate again by GUID: plates come and go, a token can be
-- someone else's 2 s later. Run qf29f read "all" off a stale nameplate12.)
local function Fresh(each)
	for _, now in ipairs(FriendlyPlayerPlates()) do
		if now.guid == each.guid then each.plate, each.unit = now.plate, now.unit return true end
	end
	return false
end
-- (Our name on a plate: its color and how far it shows.)
local function NameRead(each)
	if not Fresh(each) then return "gone", 0 end
	local text = ns.PlateNameText and ns.PlateNameText(each.plate)
	if not text then return "none", 0 end
	-- (No GetEffectiveAlpha on a FontString on Forever, run qe43b: its own alpha times its owner's.)
	local owner = text:GetParent()
	local alpha = text:GetAlpha() * (owner and owner.GetEffectiveAlpha and owner:GetEffectiveAlpha() or 1)
	return TextHex(text), text:IsVisible() and alpha or 0
end
-- (Frame time over a few seconds, camera still: average ms.)
local function FrameMs(r, seconds)
	local frames, total, last = 0, 0, debugprofilestop()
	local meter = CreateFrame("Frame")
	meter:SetScript("OnUpdate", function()
		local now = debugprofilestop()
		frames, total, last = frames + 1, total + (now - last), now
	end)
	r:Sleep(seconds)
	meter:SetScript("OnUpdate", nil)
	return frames > 0 and total / frames or 0, frames
end

local function AlliesShowIn(r)
	local api = C_RecentAllies
	if not (api and api.IsRecentAllyByGUID and api.GetRecentAllies) or not ns.RECENT_ALLIES_ON then
		return r:Skip("no Recent allies rows on this client")
	end
	if InCombatLockdown() then return r:Skip("in a fight: plate settings can't change") end
	-- (Does the real list's location follow an ally? Its events over the step, and the locations before and after.)
	local events, eventFrame = 0, CreateFrame("Frame")
	pcall(eventFrame.RegisterEvent, eventFrame, "RECENT_ALLY_DATA_UPDATED")
	pcall(eventFrame.RegisterEvent, eventFrame, "RECENT_ALLIES_CACHE_UPDATE")
	eventFrame:SetScript("OnEvent", function() events = events + 1 end)
	local function Locations()
		local ok, list = pcall(api.GetRecentAllies)
		local parts = {}
		for i, ally in ipairs(ok and type(list) == "table" and list or {}) do
			if i > 8 then break end
			local c, s = ally.characterData or {}, ally.stateData or {}
			parts[#parts + 1] = ("%s=%s"):format(tostring(c.name or c.fullName), tostring(s.currentLocation))
		end
		return #parts > 0 and table.concat(parts, ", ") or "none"
	end
	local before = Locations()
	r:Log("real list, locations at the start: " .. before)
	-- CineMode on (put back by the kit's putBack).
	r.cineAllowed = true
	r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() or false)
	if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
		pcall(Cinematic_ToggleCineMode)
		r:Log("CineMode turned ON by the test")
	end
	r:Sleep(1.5)
	-- The stand-in: one ally (no one yet), its zone as the step says.
	local zone = GetRealZoneText()
	local stub = { guid = "Player-0-00000000", location = "Nowhere Test Zone" }
	allyStub = { wanted = ns.plates.FriendRowWanted, emote = ns.EmoteWantsPlates }
	ns.recentAllyStandIn = stub
	-- (Emote Vision's plate cards held them on all through run qe43b, so the
	-- hold verdicts proved nothing: its want off for the step too.)
	if ns.EmoteWantsPlates then ns.EmoteWantsPlates = function() return false end end
	-- (Duel Vision, on by default, keeps the hold once anything turned it on
	-- (Effects.lua: duels.on in CineMode), run qf29f: off for the step, the
	-- kit puts it back.)
	r:Log(("Duel Vision (duelPlates) %s: off for the step"):format(tostring(ns.db.duelPlates)))
	if ns.db.duelPlates then r:Set("duelPlates", false) end
	-- (Every other row's want off: only Recent allies' can turn friendly player plates on here.)
	local Wanted = allyStub.wanted
	ns.plates.FriendRowWanted = function(rows, ...)
		if rows == ns.plates.FRIEND_ROWS.allies then return Wanted(rows, ...) end
		return false
	end
	local function Apply(what)
		ns.RecentAlliesChanged()
		ns.plates.friendWants.at = -math.huge
		if ns.plates.seen then ns.plates.seen.at = nil end
		r:Sleep(2)
		local set = ns.plates.FRIEND_PLAYER_CVARS
		local held = set and set.active and true or false
		-- (What else can hold them, outside the rows: Emote Vision's cards, Heal
		-- Vision, a friendly player targeted, a duel. Logged; with one on, the
		-- hold can't tell, and the verdict goes by Recent allies' own want.)
		local w = ns.plates.friendWants
		local heal = ns.HealVisionPlatesOn and ns.HealVisionPlatesOn() or false
		local target = AllyAsk(UnitIsPlayer, "target") == "true" and AllyAsk(UnitIsFriend, "player", "target") == "true"
		local others = (w.plateCards or heal or target) and true or false
		r:Log(("%s: ally here %s (%s), Recent allies row wants %s, friendly player plates held %s, setting %s, " ..
			"%d friendly player plates up; others holding: cards %s, Heal Vision %s, friendly target %s")
			:format(what, tostring(ns.RecentAllyHere()), tostring(ns.RecentAlliesCount()), tostring(w.allies), tostring(held),
			tostring(GetCVar("nameplateShowFriendlyPlayers")), #FriendlyPlayerPlates(), tostring(w.plateCards),
			tostring(heal), tostring(target)))
		if others then
			r:Log("  (something else holds them: this verdict goes by the Recent allies row's own want, not the hold)")
			return (w.allies and ns.RecentAllyHere()) and true or false
		end
		return held
	end
	r:Log(("CineMode %s, plates forced here %s, zone %q, Always %s"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
		tostring(ns.PlatesForcedHere and ns.PlatesForcedHere(ns.IsCineModeOn and ns.IsCineModeOn())), zone,
		tostring(ns.db.nameAlwaysRecentAllies)))
	local elsewhere = Apply("ally online elsewhere")
	r:Verdict(not elsewhere, "the ally elsewhere: no friendly player plates held for the Recent allies row")
	local msElsewhere, framesElsewhere = FrameMs(r, 4)
	stub.location = zone
	local here = Apply("ally online in your zone")
	r:Verdict(here, "the ally in your zone: friendly player plates held on for the Recent allies row")
	local msHere, framesHere = FrameMs(r, 4)
	r:Log(("frame time, camera still: ally elsewhere %.2f ms (%d frames), ally here %.2f ms (%d frames), %d friendly player plates up")
		:format(msElsewhere, framesElsewhere, msHere, framesHere, #FriendlyPlayerPlates()))
	stub.location = "Offline"
	local offline = Apply("ally reads Offline")
	r:Verdict(not offline, "an ally whose location reads Offline: no plates held")
	stub.location = zone
	Apply("ally back in your zone")
	-- A friendly player near you made the ally.
	local players = FriendlyPlayerPlates()
	if #players == 0 then
		r:WaitFor("Stand near a friendly player (not in your group), out of a fight. Hands off", { handsOff = true, seconds = 30,
			check = function() return #FriendlyPlayerPlates() > 0 or nil end })
		players = FriendlyPlayerPlates()
	end
	if #players == 0 then
		AllyStubOff()
		eventFrame:UnregisterAllEvents()
		r.cineAllowed = nil
		return r:Skip("no friendly player plate near: the name's color and Show in untested")
	end
	-- (The nearest one: least likely to walk out of plate range in the step.)
	local ally, nearest = players[1], math.huge
	for _, each in ipairs(players) do
		local ok, d = pcall(UnitDistanceSquared, each.unit)
		if ok and type(d) == "number" and not (issecretvalue and issecretvalue(d)) and d < nearest then
			ally, nearest = each, d
		end
	end
	for i, each in ipairs(players) do
		if each == ally then table.remove(players, i) table.insert(players, 1, ally) break end
	end
	stub.guid = ally.guid
	r:Log(("the stand-in ally: %s (%s), %d other friendly players up"):format(ally.name, ally.unit, #players - 1))
	-- (Friendly players' names off for the step, so only a row for allies can bring the name up.)
	for _, key in ipairs({ "nameAlwaysFriends", "nameKeepFriends", "nameInCitiesFriends", "nameGroupFriends",
		"nameTargetFriendlyFriends", "nameTargetEnemyFriends" }) do
		if ns.db[key] then r:Set(key, false) end
	end
	local rules = ns.db.frameRules
	if rules and rules[ns.NameRuleKey("Friends")] then
		r:Log("Friendly players' Names row has a rule: " .. tostring(rules[ns.NameRuleKey("Friends")]))
	end
	r:Set("nameAlwaysRecentAllies", true)
	ns.RecentAlliesChanged()
	if ns.RefreshPlateNameStyle then ns.RefreshPlateNameStyle() end
	r:Sleep(2)
	Fresh(ally)
	r:Log(("the ally's plate: %s, kind %s, ally by GUID %s, name row %s, %.0f yd"):format(ally.unit,
		AllyAsk(ns.PlateKind, ally.unit), AllyAsk(ns.IsRecentAlly, ally.unit),
		AllyAsk(ns.NameRowOf, ally.plate.UnitFrame, ally.unit), math.sqrt(nearest < math.huge and nearest or 0)))
	local hex, shown = NameRead(ally)
	local othersBlue, othersOn = 0, 0
	for i = 2, math.min(#players, 12) do
		local otherHex, otherShown = NameRead(players[i])
		if otherHex == ALLY_HEX then othersBlue = othersBlue + 1 end
		if otherShown > 0.5 then othersOn = othersOn + 1 end
		r:Log(("other %s: name %s, shown %.2f"):format(players[i].name, otherHex, otherShown))
	end
	r:Log(("the ally's name: %s, shown %.2f"):format(hex, shown))
	r:Shot("the stand-in ally's name in light blue", { behind = ns.PlateNameText(ally.plate) or ally.plate })
	r:Verdict(hex == ALLY_HEX, ("our name on the ally's plate reads #%s (want #%s)"):format(hex, ALLY_HEX))
	r:Verdict(othersBlue == 0, ("other friendly players' names not light blue: %d of %d are"):format(othersBlue,
		math.max(0, math.min(#players, 12) - 1)))
	-- Show in: unticked, the ally's name goes (as the others'); ticked, back.
	r:Set("nameAlwaysRecentAllies", false)
	r:Sleep(2)
	local _, shownOff = NameRead(ally)
	local othersOff = 0
	for i = 2, math.min(#players, 12) do
		local _, otherShown = NameRead(players[i])
		if otherShown > 0.5 then othersOff = othersOff + 1 end
	end
	-- (Waits for the fade in, not a fixed 2 s: run q51b5 read 0.14 at 2 s, still
	-- fading. Logged against Fade in time.)
	r:Set("nameAlwaysRecentAllies", true)
	local fadeIn = ns.FadeInTime and ns.FadeInTime() or 1
	local ticked, shownOn = GetTime(), 0
	r:WaitFor("Hands off: the ally's name fading back in", { handsOff = true, seconds = fadeIn + 6, check = function()
		local _, now = NameRead(ally)
		shownOn = now
		if now > 0.95 or GetTime() - ticked > fadeIn + 6 then return true end
	end })
	r:Log(("Show in: Always unticked, the ally's name shown %.2f (others up %d); ticked again %.2f after %.1f s " ..
		"(Fade in time %.1f s) (others up %d before)"):format(shownOff, othersOff, shownOn, GetTime() - ticked, fadeIn, othersOn))
	r:Verdict(shownOn > 0.5 and shownOff < 0.5, ("the Recent allies row brings the ally's name up: %.2f ticked, %.2f unticked")
		:format(shownOn, shownOff))
	r:Verdict(othersOn == othersOff, ("no other name comes up with it: %d others up ticked, %d unticked"):format(othersOn, othersOff))
	AllyStubOff()
	r:Sleep(1)
	local after = Locations()
	r:Log(("real list, locations at the end: %s; %d list events in the step; changed: %s"):format(after, events,
		tostring(after ~= before)))
	eventFrame:UnregisterAllEvents()
	-- (CineMode off again, as the kit keeps it; the kit's putBack sets it as it was at the end.)
	if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r.cineAllowed = nil
end

ns.TestKit.Define({
	name = "recentallies",
	key = "recentAlliesTest",
	title = "Recent allies probe",
	about = "can Name Style tell a recent ally's plate: the API's answers, its cost, the plates up now",
	needs = "WoW Forever, out of a fight",
	gamepad = false,
	settings = { "duelPlates", "nameAlwaysRecentAllies", "nameAlwaysFriends", "nameKeepFriends", "nameInCitiesFriends",
		"nameGroupFriends", "nameTargetFriendlyFriends", "nameTargetEnemyFriends" },
	cvars = { "nameplateShowFriendlyPlayers", "nameplateShowFriends" },
	files = { "Plates/NameRowLook.lua", "Plates/PlateParts.lua", "Effects.lua" },
	-- (The stand-in ally's calls back, and CineMode as it was.)
	putBack = function(extra)
		local said = {}
		if AllyStubOff() then said[#said + 1] = "the Recent allies calls back" end
		if extra.cineWas ~= nil and ns.IsCineModeOn and Cinematic_ToggleCineMode
			and (ns.IsCineModeOn() and true or false) ~= (extra.cineWas == true) then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode as it was"
		end
		return table.concat(said, ", ")
	end,
	steps = {
		{ key = "api", title = "the Recent allies list and its answers", handsOff = true, run = AlliesApi },
		{ key = "plates", title = "player plates up now", handsOff = true, run = AlliesPlates },
		{ key = "colors", title = "the game's color table: any for allies' names", handsOff = true, run = AlliesColors },
		{ key = "showin", title = "a stand-in ally near you: light blue name, Show in, plates only with the ally here",
			handsOff = true, seconds = 40, run = AlliesShowIn },
	},
})
