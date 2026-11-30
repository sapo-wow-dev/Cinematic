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
