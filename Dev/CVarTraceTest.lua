-- /cine debug cvartrace: what Cinematic changes as you log in that brings up
-- friendly NPCs' plates (2026-11-20: with Cinematic off, no friendly plates
-- and an NPC's name and title over its head at any range; with it loaded,
-- friendly NPCs get plates with their names only, the title gone, though the
-- plate settings read the same both ways: the first trace, plate, name and
-- soft target settings only, found Cinematic only writing them as they were).
-- Stand near friendly NPCs (vendors, trainers). The command arms it and
-- reloads; from then on, hands off. Loaded near the top of CinematicDev.toc,
-- so its hooks are in before the rest of Cinematic's files run. Recorded:
--   every game setting as this file loads (C_Console's list), and at the
--     end every one that differs: whatever changed, hooked or not
--   every change for WATCH_FOR s after entering the world, any setting: old
--     and new value and who made it (the calling addon, file and line; a
--     change with no Lua call, CVAR_UPDATE alone: the game or the console);
--     writes of the value it already had counted, not listed
--   every C_NamePlate Set* call, its arguments and caller
--   CineMode turned off a second in (CineMode on brings every plate up by
--     design), and each time it turns on or off after; put back at the end
--   each second: NPC plates up, friendly ones, and how many show a name
-- At the end: the plate and name settings, which of our sets hold each, and
-- the values Cinematic keeps for you. Into CinematicDB.cvarTraceLog. Dev copy
-- only.
--
-- A kit test (Dev/TestKit.lua): /cine debug cvartrace runs all three steps,
-- /cine debug cvartrace 2 3 the trace alone (no options switched off).
--   1 untick (2026-11-29, a player: "everytime i unclick something in the
--     name plates section of the game when i log back in it clicks it back
--     on"). As a player would: CineMode on, the game's plate options in
--     UNTICK switched off while it holds them, then CineMode off (PASS /
--     FAIL: each stays off).
--   2 reload: armed, then your click on Reload (the kit picks up after it).
--   3 trace: the trace as above, hands off; at its end a PASS / FAIL per
--     option (still off after the login?), and what an other plate addon's
--     write does (EllesmereUI, Platynator, Threat Plates and Plater support
--     call ns.EnsurePlateRows then; called here). The verdicts go in the
--     kit's log (cvarTraceTestLog), the whole trace stays in cvarTraceLog.
--   4 giveback (2026-12-01: a Druid's logout gave its own enemy plates value
--     back past CineMode's "All plates on" hold; the hold took it for the
--     player's change and every CineMode off after switched enemy plates
--     off, on every character). Hands off, no CineMode needed: a stand-in
--     hold on nameplateShowEnemies at its value, a stand-in row value of
--     yours, ns.GiveBackOwnCVars, then: still held, unchanged, yours in the
--     hold's saved value, the row's value kept; and yours is the account's
--     (db.cvarsBefore): kept while a stand-in other character still has a
--     value of ours, forgotten after (PASS / FAIL). All put back in the same
--     frame. Also Dev/Prerelease.lua's smoke check.
--   5 enemieson (2026-12-01, the user: "fix my saved enemy plates value"):
--     your own enemy plates set to on (ns.SetYourCVar, and the account's own
--     taken as on), then CineMode on and off: PASS if they stay on. NOT put
--     back: it fixes the saved value. Only when asked: /cine debug cvartrace 5.
--   6 platekey (2026-12-12, a player's log: enemy, then friendly players'
--     plates 1 -> 0 in the same second in CineMode, "by tail call"): CineMode
--     needs both on, so whatever switches them off there, they're back a
--     frame later (fix card Tools/audits/2026-12-12-friend-plates-retake.md).
--     The game's "all nameplates" key: one real press of yours first, with what
--     the game handed on if it changes nothing (run q63c9), then its own lines
--     run by the test: once, again, and in a fight (yours to start). PASS / FAIL each: both on and still held, one log line each with
--     the key's name and one each saying it's back, friendly players' plates
--     and names never gone for more than a frame. Then CineMode off: your own values as
--     they were; then both switched off by code run as text (as a /run, hands
--     off) in CineMode: back on, and off as CineMode ends. Nobody near: asks
--     you to stand by a friendly player. The key: yours if you have one, else
--     Ctrl-V for this step only (an override, never saved). Alone, the
--     Friends row's Nameplates stand in for the group's rows.
--   7 optionspage (2026-12-12, support: setting the game's Nameplates options
--     in CineMode "resets" them): you open Options > Nameplates in CineMode.
--     PASS / FAIL: every setting there at your own value while it's open, two
--     of them changed stay as set (by code, as a box's write), ours back as it
--     closes (by code), what you set yours as CineMode ends. Its shot: the
--     boxes and the NPC Names list match the log's "yours" line.
--   9 optionssearch (B230, 2026-12-27): the same as 7, the settings found with the Options window's search box.
--   10 fightwrites (2026-12-29, 45 blocked lines on Retail from the search box in
--     a fight): with Cinematic paused, every nameplateShow* and UnitName* on/off
--     setting changed and put back in a fight, one at a time, the Nameplates
--     page's first. One line each: the game's secure flag, how often it was
--     blocked, what it reads, and which other settings moved with it. You hit a
--     training dummy; about 15 s.
-- Your own values and CineMode put back at the end (or at the next login if
-- the run was cut off: the kit's putBack).
local _, ns = ...

local WATCH_FOR = 30 -- seconds after entering the world
-- The game's Nameplates options a player unticks (shown kinds, Always show).
local UNTICK = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyPlayers", "nameplateShowFriendlyNPCs",
	"nameplateShowFriends", "nameplateShowFriendlyPlayers" }
local SNAPSHOT = { "nameplateShowAll", "nameplateShowFriendlyNPCs", "nameplateShowFriends", "nameplateShowEnemyPlayers",
	"nameplateShowFriendlyPlayers", "nameplateShowEnemies", "nameplateShowOnlyNames", "nameplateForceShowUnitName",
	"nameplateMaxDistance", "nameplateShowOffscreen", "UnitNameNPC", "UnitNameInteractiveNPC",
	"UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameFriendlyPlayerName", "UnitNameOwn",
	"SoftTargetInteract", "SoftTargetNameplateInteract", "SoftTargetIconInteract" }

local buffer = {} -- (lines before the saved settings load)
local recording = true -- (till ADDON_LOADED says whether it's armed)
local startAt = GetTime()
local stopAt
local rewrites = {} -- [name] = writes of the value it already had

local function Say(text)
	local line = ("%.2f %s"):format(GetTime() - startAt, text)
	local log = CinematicDB and CinematicDB.cvarTraceLog
	if log then log[#log + 1] = line elseif buffer then buffer[#buffer + 1] = line end
end

local function Snapshot(label)
	local parts = {}
	for _, cvar in ipairs(SNAPSHOT) do parts[#parts + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	Say(label .. ": " .. table.concat(parts, " "))
end

-- Every game setting's name (C_Console's list), or nil where there's none.
local function AllCVars()
	-- (Retail has the old name only: rule retail.console.c-console-getallcommands-nil.)
	local all = C_Console and C_Console.GetAllCommands or _G.ConsoleGetAllCommands
	if not all then return nil end
	local ok, list = pcall(all)
	if not ok or type(list) ~= "table" then return nil end
	local cvarType = Enum and Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
	local names = {}
	for _, info in ipairs(list) do
		if info.commandType == cvarType and type(info.command) == "string" then names[#names + 1] = info.command end
	end
	return names
end

-- The calling lines, file:line, the addon folder too where there is one.
local function Callers()
	local stack = debugstack(4, 10, 0) or ""
	local lines = {}
	for raw in stack:gmatch("[^\n]+") do
		local addon, file, line = raw:match("AddOns[/\\]([^/\\]+)[/\\]([^\"%]]-%.lua)\"?%]?:(%d+)")
		if addon then
			lines[#lines + 1] = ("%s/%s:%s"):format(addon, file:gsub("\\", "/"), line)
		else
			local other, otherLine = raw:match("([%w_]+%.lua)\"?%]?:(%d+)")
			if other then lines[#lines + 1] = other .. ":" .. otherLine end
		end
		if #lines >= 6 then break end
	end
	return #lines > 0 and table.concat(lines, " < ") or "no Lua caller (the game)"
end

-- Every setting as this file loads, and each one's last known value.
-- (Its events registered first, and each load step guarded: a step that
-- fails is logged, the rest still runs. The first widened run left no log at
-- all, 2026-11-20: an error as the file loads is lost, the saved settings not
-- loaded yet.)
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("CVAR_UPDATE")
local function Step(label, fn)
	local ok, err = pcall(fn)
	if not ok then Say(("load step failed (%s): %s"):format(label, tostring(err))) end
end
local start, known = {}, {}
local allNames
local unreadable = 0
Step("every setting's value", function()
	allNames = AllCVars()
	for _, cvar in ipairs(allNames or SNAPSHOT) do
		local ok, value = pcall(GetCVar, cvar)
		if ok then
			start[cvar] = value
			known[cvar:lower()] = value
		else
			unreadable = unreadable + 1
		end
	end
end)

local function Same(a, b)
	if a == b then return true end
	local x, y = tonumber(a), tonumber(b)
	return x ~= nil and x == y
end

local function Noted(name, value, how)
	if not recording or type(name) ~= "string" then return end
	if stopAt and GetTime() > stopAt then return end
	local key = name:lower()
	local was = known[key]
	local now = value ~= nil and tostring(value) or GetCVar(name)
	if was ~= nil and Same(was, now) then
		rewrites[name] = (rewrites[name] or 0) + 1
		return
	end
	known[key] = now
	Say(("  %s %s -> %s (%s)%s"):format(name, tostring(was == nil and "?" or was), tostring(now), how,
		how == "CVAR_UPDATE" and "" or (": " .. Callers())))
end

Step("SetCVar hooks", function()
	hooksecurefunc("SetCVar", function(name, value) Noted(name, value, "SetCVar") end)
	if C_CVar and C_CVar.SetCVar then
		hooksecurefunc(C_CVar, "SetCVar", function(name, value) Noted(name, value, "C_CVar.SetCVar") end)
	end
end)

-- Every C_NamePlate Set* call.
-- (Names gathered first, hooked after: not while going through the table.)
local plateCalls = {}
Step("C_NamePlate hooks", function()
	if not C_NamePlate then return end
	for name, fn in pairs(C_NamePlate) do
		if type(fn) == "function" and name:find("^Set") then plateCalls[#plateCalls + 1] = name end
	end
	table.sort(plateCalls)
	for _, name in ipairs(plateCalls) do
		Step("hook C_NamePlate." .. name, function()
			hooksecurefunc(C_NamePlate, name, function(...)
				if not recording or (stopAt and GetTime() > stopAt) then return end
				local args = {}
				for i = 1, select("#", ...) do args[i] = tostring((select(i, ...))) end
				Say(("  C_NamePlate.%s(%s): %s"):format(name, table.concat(args, ", "), Callers()))
			end)
		end)
	end
end)
Step("first snapshot", function() Snapshot("as this file loads") end)
-- (The game's own defaults: a setting at its default isn't in config-cache.wtf,
-- so a fresh start without Cinematic has these. And whether this is a fresh
-- start: settings live on through a /reload, so after one the values above
-- are whatever the last session left, Cinematic's holds included.)
Step("defaults", function()
	local parts = {}
	local Default = C_CVar and C_CVar.GetCVarDefault or GetCVarDefault
	for _, cvar in ipairs(SNAPSHOT) do
		local ok, value = pcall(Default, cvar)
		parts[#parts + 1] = cvar .. "=" .. tostring(ok and value or "?")
	end
	Say("the game's defaults: " .. table.concat(parts, " "))
end)

local function CineOn()
	return ns.IsCineModeOn and ns.IsCineModeOn() and true or false
end

-- NPC plates up now: all, friendly, and how many show their name.
local function PlateCount()
	local npcs, friendly, named = 0, 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local okGuid, guid = pcall(UnitGUID, unit)
		local player = okGuid and type(guid) == "string" and not (issecretvalue and issecretvalue(guid))
			and guid:find("^Player%-")
		if unit and not player and plate:IsVisible() then
			npcs = npcs + 1
			local okFriend, isFriend = pcall(UnitIsFriend, "player", unit)
			if okFriend and isFriend == true then friendly = friendly + 1 end
			local name = plate.UnitFrame and plate.UnitFrame.name
			local okShown, shown = pcall(function() return name and name:IsVisible() and name:GetAlpha() > 0.05 end)
			if okShown and shown then named = named + 1 end
		end
	end
	return npcs, friendly, named
end

local watch -- (the per-second ticker)
local cineWas, lastCine, lastPlates

local Finish2 -- (the end: below)
local function Finish()
	if not recording then return end
	if watch then watch:Cancel() end
	Snapshot("at the end")
	-- Every setting that isn't as it was when this file loaded.
	local changed = {}
	for cvar, was in pairs(start) do
		local now = GetCVar(cvar)
		if not Same(was, now) then changed[#changed + 1] = ("%s %s -> %s"):format(cvar, tostring(was), tostring(now)) end
	end
	table.sort(changed)
	Say(("settings changed since this file loaded (of %d %s): %d"):format(#(allNames or SNAPSHOT),
		allNames and "in the game's list" or "snapshotted, no list on this client", #changed))
	for _, line in ipairs(changed) do Say("  " .. line) end
	local again = {}
	for name, count in pairs(rewrites) do again[#again + 1] = ("%s x%d"):format(name, count) end
	table.sort(again)
	Say("written again with the value they had: " .. (#again > 0 and table.concat(again, ", ") or "none"))
	for _, cvar in ipairs(SNAPSHOT) do
		local holder = ns.CVarHolder and ns.CVarHolder(cvar)
		local keep = ns.chardb or ns.db or {}
		local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[cvar]
		local before = ns.db and ns.db.cvarsBefore and ns.db.cvarsBefore[cvar]
		local ours = keep.cvarsOurs and keep.cvarsOurs[cvar]
		if holder or saved ~= nil or before ~= nil or ours ~= nil then
			Say(("  %s: held by %s; saved %s; yours before Cinematic %s, Cinematic's %s"):format(cvar,
				holder and tostring(holder.label) or "none", tostring(saved), tostring(before), tostring(ours)))
		end
	end
	Say(("pages: Nameplates %s, Names %s; CineMode %s"):format(tostring(ns.db and ns.db.handlePlates),
		tostring(ns.db and ns.db.handleNames), tostring(CineOn())))
	local unticked = CinematicDB.cvarTraceUnticked
	if unticked then
		-- (Each option the run switched off: still off after the login?)
		for _, cvar in ipairs(UNTICK) do
			if unticked[cvar] then
				local now = GetCVar(cvar)
				Say(("%s: %s after the login (unticked before it)%s"):format(Same(now, "0") and "PASS" or "FAIL", cvar,
					Same(now, "0") and " stayed off" or (" is " .. tostring(now) .. ": switched back on, who: the lines above")))
			end
		end
		local addons = {}
		for folder in pairs(ns.OTHERS_CVAR_ADDONS or {}) do addons[#addons + 1] = folder end
		table.sort(addons)
		Say("plate addons followed this session: " .. (#addons > 0 and table.concat(addons, ", ") or "none"))
		-- (An other plate addon's write, through its support's own hook
		-- (AddonSupport.lua, ns.FollowOthersPlateWrites): a stand-in addon
		-- folder, its writes told by the stack. A: it rewrites the options
		-- you switched off (still 0): they stay off. B: it switches Enemies
		-- off from on: back on where its row is ticked. 2026-11-29 fix.)
		if ns.FollowOthersPlateWrites and ns.Stack and not InCombatLockdown() then
			local FAKE = "CinematicTraceStandIn"
			ns.FollowOthersPlateWrites(FAKE, "Stand-in plate addon")
			local RealStack = ns.Stack
			local function ByAddon(cvar, value)
				ns.Stack = function() return "Interface/AddOns/" .. FAKE .. "/Core.lua:1" end
				local ok, err = pcall(SetCVar, cvar, value)
				ns.Stack = RealStack
				if not ok then Say("stand-in write errored: " .. tostring(err)) end
			end
			for _, cvar in ipairs(UNTICK) do
				if unticked[cvar] then ByAddon(cvar, "0") end
			end
			ByAddon("nameplateForceShowUnitName", GetCVar("nameplateForceShowUnitName"))
			C_Timer.After(1, function()
				local on = {}
				for _, cvar in ipairs(UNTICK) do
					if unticked[cvar] and not Same(GetCVar(cvar), "0") then on[#on + 1] = cvar .. "=" .. GetCVar(cvar) end
				end
				Say(("%s: A, an other plate addon's write at login %s"):format(#on == 0 and "PASS" or "FAIL",
					#on == 0 and "leaves the options you switched off off" or ("switches them back on: " .. table.concat(on, ", "))))
				local rowTicked = ns.db and (ns.db.plateAlwaysEnemies or ns.db.plateCinematicEnemies
					or ns.db.plateCinematicEnemyNPCs or ns.db.plateAlwaysEnemyNPCs)
				SetCVar("nameplateShowEnemies", "1") -- (as the game's options)
				ByAddon("nameplateShowEnemies", "0")
				C_Timer.After(1, function()
					local now = GetCVar("nameplateShowEnemies")
					if rowTicked then
						Say(("%s: B, Enemies the addon switched off is %s (its row is ticked)"):format(
							Same(now, "1") and "PASS" or "FAIL", tostring(now)))
					else
						Say(("B: Enemies the addon switched off is %s (no Enemies row ticked here: not judged)"):format(tostring(now)))
					end
					ns.OTHERS_CVAR_ADDONS[FAKE] = nil
					Finish2()
				end)
			end)
			return
		end
		Finish2()
		return
	end
	Finish2()
end

-- The end, after the untick checks: your options and CineMode as they were.
Finish2 = function()
	if CinematicDB.cvarTraceUnticked then
		ns.CVarTraceUndo()
		if CinematicDB.cvarTraceCineWas ~= nil then cineWas = CinematicDB.cvarTraceCineWas end
		CinematicDB.cvarTraceCineWas = nil
		if not cineWas and CineOn() and _G.Cinematic_ToggleCineMode then
			_G.Cinematic_ToggleCineMode()
			Say("CineMode turned off again (as it was before the run)")
		end
	end
	if cineWas and not CineOn() and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		Say("CineMode turned back on")
	end
	Say("done")
	recording = false
	CinematicDB.cvarTraceDone = true -- (the kit's step 3 waits on it)
end

-- Each second: CineMode turning on or off, and the NPC plates up.
local function Watch()
	local cine = CineOn()
	if cine ~= lastCine then
		Say(("  CineMode %s%s"):format(cine and "ON" or "OFF", lastCine == nil and " (at the start)" or ""))
		lastCine = cine
	end
	local npcs, friendly, named = PlateCount()
	local plates = ("%d/%d/%d"):format(npcs, friendly, named)
	if plates ~= lastPlates then
		Say(("  NPC plates up %d, friendly %d, showing a name %d"):format(npcs, friendly, named))
		lastPlates = plates
	end
end

events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if not (CinematicDB and type(CinematicDB) == "table") then return end
		self:UnregisterEvent("ADDON_LOADED")
		if not CinematicDB.cvarTraceArmed then
			-- (A run cut before its end: the kit's putBack, below, at login.)
			recording = false
			buffer, start, known = nil, nil, {}
			self:UnregisterAllEvents()
			return
		end
		CinematicDB.cvarTraceArmed = nil
		-- (The untick run's lines from before the reload first.)
		local log = CinematicDB.cvarTracePre or {}
		CinematicDB.cvarTracePre = nil
		for _, line in ipairs(buffer) do log[#log + 1] = line end
		CinematicDB.cvarTraceLog = log
		buffer = nil
		Say(("armed: %s loaded (game %s); %s settings in the game's list (%d unreadable); C_NamePlate Set calls hooked:"
			.. " %s"):format(tostring(arg1), tostring((select(4, GetBuildInfo()))), allNames and tostring(#allNames) or "no",
			unreadable,
			#plateCalls > 0 and table.concat(plateCalls, ", ") or "none"))
		Snapshot("at our ADDON_LOADED")
	elseif event == "PLAYER_ENTERING_WORLD" then
		if not recording then return end
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
		Snapshot(("entering the world (%s)"):format(arg1 and "a fresh login: the values above are as saved"
			or "after a /reload: the values above are what the last session left"))
		stopAt = GetTime() + WATCH_FOR
		watch = C_Timer.NewTicker(1, function() pcall(Watch) end)
		C_Timer.After(1, function()
			-- (CineMode keeps every plate on by design: off for the run, so
			-- what's left is what Cinematic does outside it.)
			cineWas = CineOn()
			if cineWas and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				Say("CineMode turned OFF by the test")
			end
		end)
		C_Timer.After(WATCH_FOR, Finish)
	elseif event == "CVAR_UPDATE" then
		-- (Changes made without a Lua call: the game's own, the console. A Lua
		-- one fires this too, after its hook: then the value's already known.)
		if recording and type(arg1) == "string" then
			local now = GetCVar(arg1)
			if not Same(known[arg1:lower()], now) then Noted(arg1, now, "CVAR_UPDATE") end
		end
	end
end)

-- Your own values for the options an untick run switched off, put back (in a
-- hold's saved value if one holds them now: ns.SetYourCVar), and forgotten.
function ns.CVarTraceUndo()
	local undo = CinematicDB and CinematicDB.cvarTraceUndo
	if not undo then return end
	local parts = {}
	for cvar, value in pairs(undo) do
		if ns.SetYourCVar then ns.SetYourCVar(cvar, value) elseif GetCVar(cvar) ~= value then SetCVar(cvar, value) end
		parts[#parts + 1] = cvar .. "=" .. tostring(value)
	end
	table.sort(parts)
	CinematicDB.cvarTraceUndo, CinematicDB.cvarTraceUnticked = nil, nil
	Say("your options put back: " .. table.concat(parts, " "))
end

local function Untick(r)
	if InCombatLockdown() then
		return r:Skip("in a fight: the game won't change plate options then")
	end
	local pre = {}
	local t0 = GetTime()
	local function P(text)
		pre[#pre + 1] = ("pre %.1f %s"):format(GetTime() - t0, text)
		r:Log(text)
	end
	local function Values(label)
		local parts = {}
		for _, cvar in ipairs(UNTICK) do
			local holder = ns.CVarHolder and ns.CVarHolder(cvar)
			local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[cvar]
			parts[#parts + 1] = ("%s=%s%s%s"):format(cvar, tostring(GetCVar(cvar)),
				holder and (" held:" .. tostring(holder.label)) or "", saved ~= nil and (" yours:" .. tostring(saved)) or "")
		end
		P(label .. ": " .. table.concat(parts, " | "))
	end
	local cineAtStart = CineOn()
	CinematicDB.cvarTraceCineWas = cineAtStart
	r:Keep("cineWas", cineAtStart)
	-- (Your own values, before anything: what's put back at the end.)
	local undo, unticked = {}, {}
	for _, cvar in ipairs(UNTICK) do
		if GetCVar(cvar) ~= nil then
			local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[cvar]
			undo[cvar] = saved ~= nil and saved or GetCVar(cvar)
		end
	end
	CinematicDB.cvarTraceUndo = undo
	local keep = ns.chardb or ns.db or {}
	local ours = {}
	for cvar, value in pairs(keep.cvarsOurs or {}) do ours[#ours + 1] = cvar .. "=" .. tostring(value) end
	table.sort(ours)
	P(("untick run: CineMode %s, Nameplates page %s, Cinematic's kept plate values: %s"):format(tostring(cineAtStart),
		tostring(ns.db and ns.db.handlePlates), #ours > 0 and table.concat(ours, " ") or "none"))
	Values("at the start")
	if not cineAtStart and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	r:Sleep(2)
	Values(("CineMode %s"):format(CineOn() and "ON" or "off (could not turn it on)"))
	-- (As the game's options would: each one on switched off.)
	for _, cvar in ipairs(UNTICK) do
		if GetCVar(cvar) ~= nil and GetCVar(cvar) ~= "0" then
			SetCVar(cvar, "0")
			unticked[cvar] = true
		end
	end
	CinematicDB.cvarTraceUnticked = unticked
	r:Sleep(1)
	Values("unticked in CineMode")
	if CineOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	r:Sleep(2)
	Values("CineMode off again")
	local any = false
	for _, cvar in ipairs(UNTICK) do
		if unticked[cvar] then
			any = true
			local now = GetCVar(cvar)
			r:Verdict(now == "0", ("%s after CineMode let go (unticked in it)%s"):format(cvar,
				now == "0" and " stayed off" or (" is " .. tostring(now))))
		end
	end
	if not any then r:Skip("every option in the list was off already: nothing to untick") end
	CinematicDB.cvarTracePre = pre
end

-- Step 4 (and the prerelease smoke check): a setting the rows wrote, given
-- back at logout (ns.GiveBackOwnCVars) while a set of ours holds it. A
-- stand-in hold at the setting's own value (nothing on screen changes) and
-- stand-in row values (only this setting: your real ones untouched), all put
-- back before it returns (no yield in it). Returns ok (nil: skipped), detail.
function ns.CVarTraceGiveBackCheck()
	local cvar = "nameplateShowEnemies"
	if InCombatLockdown() then return nil, "in a fight: plate settings can't change then" end
	if GetCVar(cvar) == nil then return nil, cvar .. " isn't on this client" end
	if not (ns.db and ns.db.savedCVars and ns.ApplyCVarSet and ns.GiveBackOwnCVars and ns.IsCVarHeld) then
		return nil, "Cinematic's held settings aren't loaded"
	end
	if ns.db.cvarsLeftAlone and ns.db.cvarsLeftAlone[cvar] then
		return nil, cvar .. " is kept as yours on the Game Settings page: never held"
	end
	local keep = ns.chardb or ns.db
	local value = GetCVar(cvar)
	local realHolder = ns.CVarHolder(cvar)
	if not realHolder and ns.db.savedCVars[cvar] ~= nil then
		-- (Letting the stand-in go would write that one.)
		return nil, ("a value of yours left over unheld (%s): put back at the next login"):format(
			tostring(ns.db.savedCVars[cvar]))
	end
	local beforeWas, oursWas, charsWas = ns.db.cvarsBefore, keep.cvarsOurs, ns.db.cvarsOursChars
	local set = { playerWins = true, values = { [cvar] = value } }
	ns.CVarSet("Give-back check (test)", "Dev/CVarTraceTest.lua step 4, let go at once", set)
	ns.ApplyCVarSet(set, true)
	local yours = ns.db.savedCVars[cvar]
	local stand = yours == "1" and "0" or "1" -- (yours before the rows wrote: the other value)
	local me = ns.OwnCVarsChar()
	ns.db.cvarsBefore, keep.cvarsOurs = { [cvar] = stand }, { [cvar] = yours }
	ns.db.cvarsOursChars = { [cvar] = { [me] = true, ["Stand-in-Other"] = true } }
	local ok, err = pcall(ns.GiveBackOwnCVars)
	local held, now, saved, oursLeft = ns.IsCVarHeld(cvar), GetCVar(cvar), ns.db.savedCVars[cvar], keep.cvarsOurs[cvar]
	-- (The player's own is the account's: dropping this character's value of
	-- ours keeps it while another character has one, forgets it after.)
	local ok2, keptWithOther, leftAfter = pcall(function()
		ns.NoteOwnCVar(cvar, nil)
		local kept = ns.db.cvarsBefore[cvar]
		local chars = ns.db.cvarsOursChars and ns.db.cvarsOursChars[cvar]
		if chars then chars["Stand-in-Other"] = nil end
		ns.NoteOwnCVar(cvar, nil)
		return kept, ns.db.cvarsBefore[cvar]
	end)
	ns.db.cvarsBefore, keep.cvarsOurs, ns.db.cvarsOursChars = beforeWas, oursWas, charsWas
	ns.db.savedCVars[cvar] = yours -- (what letting go puts back, or what a real hold keeps)
	ns.ApplyCVarSet(set, false)
	for i = #ns.cvarSets, 1, -1 do
		if ns.cvarSets[i] == set then table.remove(ns.cvarSets, i) end
	end
	local after = GetCVar(cvar)
	local detail = ("%s %s, also held by %s; yours %s, before-the-rows stand-in %s | after the give-back: held %s,"
		.. " value %s, saved %s, row value %s%s | put back: %s"):format(cvar, tostring(value),
		realHolder and tostring(realHolder.label) or "none", tostring(yours), stand, tostring(held), tostring(now),
		tostring(saved), tostring(oursLeft), ok and "" or (", errored: " .. tostring(err)), tostring(after))
		.. (" | the account's own: kept while another character has a value of ours %s, forgotten after %s%s"):format(
		tostring(keptWithOther), tostring(leftAfter == nil), ok2 and "" or (", errored: " .. tostring(keptWithOther)))
	local good = ok and held and now == value and saved == stand and oursLeft == yours and after == value
		and ok2 and keptWithOther == stand and leftAfter == nil
	return good and true or false, detail
end

-- Step 6: the game's "all nameplates" key while CineMode holds both on.
local ENEMIES, FRIENDS = "nameplateShowEnemies", "nameplateShowFriendlyPlayers"
local keyOwner -- (the frame holding the step's key override)
local cvarLines -- the log's held setting lines while the step runs
local blink -- the frame watching plates across a press
local function KeyRelease()
	cvarLines = nil
	if blink then
		blink:Hide()
		blink:UnregisterAllEvents()
	end
	if not keyOwner then return end
	if InCombatLockdown() then
		keyOwner:RegisterEvent("PLAYER_REGEN_ENABLED")
		keyOwner:SetScript("OnEvent", function(self, event)
			self:UnregisterEvent(event)
			ClearOverrideBindings(self)
		end)
	else
		ClearOverrideBindings(keyOwner)
	end
end
-- Friendly players' plates up, and how much of their names shows (each one's
-- alpha, its parents' with it, added up; nil: not readable).
local function FriendPlates()
	local function Yes(fn, ...)
		local ok, value = pcall(fn, ...)
		return ok and not (issecretvalue and issecretvalue(value)) and value and true or false
	end
	local function Alpha(fn, ...)
		local ok, value = pcall(fn, ...)
		return ok and not (issecretvalue and issecretvalue(value)) and tonumber(value) or nil
	end
	local count, shown = 0, 0
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and Yes(UnitIsPlayer, unit) and Yes(UnitIsFriend, "player", unit) and not Yes(UnitIsUnit, unit, "player") then
			count = count + 1
			local frame = plate.UnitFrame
			local name = frame and frame.name
			local a = name and Alpha(frame.GetEffectiveAlpha, frame)
			local b = a and Alpha(name.GetAlpha, name)
			shown = shown and b and shown + (Yes(name.IsVisible, name) and a * b or 0) or nil
		end
	end
	return count, shown
end
-- Plates across one press, frame by frame: from WatchPlates() on, the last frame
-- before the first log line is the "before"; then a second and a bit.
local function WatchPlates()
	if not blink then
		blink = CreateFrame("Frame")
		ns.SetOnUpdate(blink, function(self, elapsed)
			local w = self.watch
			local count, shown = FriendPlates()
			if not w.at then
				w.count, w.shown = count, shown
				return
			end
			if GetTime() - w.at > 1.2 then return self:Hide() end
			w.frames = w.frames + 1
			w.least = math.min(w.least or count, count)
			if count * 2 < w.count then w.gone, w.goneFrames = w.gone + elapsed, w.goneFrames + 1 end
			if shown and w.shown then
				w.leastShown = math.min(w.leastShown or shown, shown)
				if shown * 2 < w.shown then w.faded, w.fadedFrames = w.faded + elapsed, w.fadedFrames + 1 end
			end
		end)
		blink:SetScript("OnEvent", function(self, event)
			if self.watch.at then self.watch[event] = (self.watch[event] or 0) + 1 end
		end)
	end
	blink.watch = { frames = 0, gone = 0, goneFrames = 0, faded = 0, fadedFrames = 0, count = 0 }
	blink:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	blink:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	blink:Show()
end
-- The log's held setting lines caught from here on, while cvarLines is there.
local function HookLog()
	if keyOwner and keyOwner.logHooked then return end
	keyOwner = keyOwner or CreateFrame("Frame")
	keyOwner.logHooked = true
	hooksecurefunc(ns, "Log", function(category, text)
		if not (cvarLines and category == "cvar") then return end
		cvarLines[#cvarLines + 1] = tostring(text)
		if blink and blink.watch and not blink.watch.at then
			blink.watch.at, blink.watch.fight = GetTime(), InCombatLockdown()
		end
	end)
end
-- The lines caught for a setting changed outside in CineMode (or, with back,
-- put back): how many, and the first.
local function Outside(cvar, back)
	local n, first = 0, nil
	for _, line in ipairs(cvarLines or {}) do
		if line:find(cvar .. (back and " put back to" or " changed to"), 1, true) then
			n, first = n + 1, first or line
		end
	end
	return n, first
end
-- Both settings written as another's code would (run as text: the log names
-- it by its name here, as it does a key binding).
local STAND_IN = "cvartrace stand-in"
-- (The timer calls the text itself: a function of this file around it is in
-- the stack, and it reads as an addon's write. Run q68ad named this file.)
local WriteBothOff = loadstring(("SetCVar(%q, '0') SetCVar(%q, '0') return 1"):format(ENEMIES, FRIENDS), STAND_IN)
-- The all nameplates key's own lines (Forever's Bindings_Camelot.xml, less its
-- message), named as the game names them: the stack reads as a press's. Not
-- RunBinding: forbidden to addons (run q7ac0, rule forever.keys.runbinding-forbidden).
local RunKey = loadstring(("local enemies, friends = %q, %q "
	.. "local on = not Settings.GetValue(enemies) or not Settings.GetValue(friends) "
	.. "Settings.SetValue(enemies, on) Settings.SetValue(friends, on) return 1"):format(ENEMIES, FRIENDS), "ALLNAMEPLATES")
-- (From a timer, not the step's coroutine: an event sent by a write in one has
-- the stack of whoever resumed it, the kit, not the writer's. Run q0240 named
-- TestKit.lua for that. Rule shared.cvar.event-stack-coroutine.)
local function RunLater(r, text)
	C_Timer.After(0, text)
	r:Sleep(0.5)
end
-- What a real press of the key meets: each key the game hands on, who has the
-- keyboard, and the game's own line for it ("All Nameplates ..."). Run q63c9:
-- Ctrl-V, on the key already, changed nothing, and no line said why.
local keyWatch
local function WatchKeys(r)
	local taking = {}
	local frame = EnumerateFrames()
	while frame do
		local ok, takes = pcall(function()
			return frame:IsVisible() and frame:IsKeyboardEnabled() and not frame:GetPropagateKeyboardInput()
		end)
		if ok and takes == true then taking[#taking + 1] = tostring(frame:GetDebugName()) end
		frame = EnumerateFrames(frame)
	end
	local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	r:Log(("the keyboard: typing in %s; frames that keep keys: %s"):format(focus and tostring(focus:GetDebugName()) or "nothing",
		#taking > 0 and table.concat(taking, ", ") or "none"))
	-- (Locked, the game's setting object takes no value: Blizzard_Setting.lua SetValue.)
	for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
		local ok, text = pcall(function()
			local setting = Settings.GetSetting(cvar)
			return setting and ("value %s, locked %s, pending %s"):format(tostring(setting:GetValue()), tostring(setting:IsLocked()),
				tostring(setting.pendingValue)) or "none"
		end)
		r:Log(("the game's setting object for %s: %s"):format(cvar, ok and text or "not readable"))
	end
	if not keyWatch then
		keyWatch = CreateFrame("Frame", nil, UIParent)
		keyWatch:SetFrameStrata("TOOLTIP")
		keyWatch:SetScript("OnKeyDown", function(self, key)
			if #self.seen < 12 then
				self.seen[#self.seen + 1] = (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
					.. (IsAltKeyDown() and "ALT-" or "") .. key
			end
		end)
		hooksecurefunc(UIErrorsFrame, "AddMessage", function(_, text)
			if keyWatch.on and not (issecretvalue and issecretvalue(text)) then keyWatch.said = tostring(text) end
		end)
	end
	keyWatch.seen, keyWatch.said, keyWatch.on = {}, nil, true
	keyWatch:SetPropagateKeyboardInput(true) -- (every key still goes on to the game)
	keyWatch:EnableKeyboard(true)
end
local function KeysSeen()
	keyWatch.on = false
	if not InCombatLockdown() then keyWatch:EnableKeyboard(false) end
	return ("keys the game handed on: %s; its last message: %s"):format(
		#keyWatch.seen > 0 and table.concat(keyWatch.seen, " ") or "none", tostring(keyWatch.said or "none"))
end
local function PlateKey(r)
	if InCombatLockdown() then return r:Skip("in a fight: plate settings and keys can't change then") end
	if IsInInstance() then return r:Skip("in a dungeon, raid or battleground: plates are held another way there") end
	if not (ns.db.handlePlates and ns.IsCVarHeld and SetOverrideBinding) then
		return r:Skip("the Nameplates page is off, or this client has no key overrides")
	end
	local function State(label)
		local parts = {}
		for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
			local holder = ns.CVarHolder(cvar)
			parts[#parts + 1] = ("%s %s (set %s, watched %s, yours %s)"):format(cvar, tostring(GetCVar(cvar)),
				holder and tostring(holder.label) or "none", tostring(ns.IsCVarHeld(cvar)), tostring(ns.db.savedCVars[cvar]))
		end
		r:Log(("%s: %s | friendly player plates up %d | in a group %s | game's friendly player names %s"):format(label,
			table.concat(parts, " | "), FriendPlates(), tostring(IsInGroup()), tostring(GetCVar("UnitNameFriendlyPlayerName"))))
	end
	local function Both(value) return GetCVar(ENEMIES) == value and GetCVar(FRIENDS) == value end
	local function BothHeld() return Both("1") and ns.IsCVarHeld(ENEMIES) and ns.IsCVarHeld(FRIENDS) end
	State("before")
	-- (Which of the ones CineMode needs a fight keeps from being written: the game's own flag.)
	local flags = {}
	for _, cvar in ipairs({ ENEMIES, FRIENDS, "nameplateShowAll", "nameplateShowFriendlyNPCs", "nameplateShowEnemyMinions",
		"nameplateShowEnemyPets", "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets",
		"nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateShowOffscreen" }) do
		local ok, flag = pcall(function() return (select(6, C_CVar.GetCVarInfo(cvar))) end)
		flags[#flags + 1] = cvar:gsub("^nameplate", "") .. " " .. tostring(ok and flag)
	end
	r:Log("secure flag: " .. table.concat(flags, ", "))
	r:Keep("cineWas", CineOn())
	r:Keep("plateKey", true)
	-- (The account's own from before our rows: putting yours back writes over it.)
	for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
		r:Keep("before:" .. cvar, ns.db.cvarsBefore and ns.db.cvarsBefore[cvar])
	end
	local undo = {}
	for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
		local saved = ns.db.savedCVars[cvar]
		undo[cvar] = saved ~= nil and saved or GetCVar(cvar)
	end
	CinematicDB.cvarTraceUndo = undo
	r:Set("stayInCombat", true) -- (the press in a fight: CineMode stays on in it)
	-- (With these ticked a key turns yours over instead: /cine debug namesalone, step follow.)
	r:Set("followEnemyPlates", false)
	r:Set("followFriendlyPlates", false)
	r:Set("followFriendlyNPCs", false)
	-- (The player was in a group: the Group members rows, on by default, hold
	-- friendly players' plates, in CineMode (names) and out of it (nameplates).
	-- Alone, the Friends rows do, by the same hold.)
	-- (Not for names: either Friends row ticked, Names or Nameplates, has the
	-- game show its own names once the plates are off (ns.plates.NamesOnPlates),
	-- which the group's rows don't. Runs q0240, q68ad.)
	if not IsInGroup() then
		r:Set("plateAlwaysFriends", true)
	end
	if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
	-- (Out of CineMode first: what's yours there, to compare at the end.)
	local function Outs()
		return ("%s %s, kept for you %s %s"):format(tostring(GetCVar(ENEMIES)), tostring(GetCVar(FRIENDS)),
			tostring(ns.db.savedCVars[ENEMIES]), tostring(ns.db.savedCVars[FRIENDS]))
	end
	if CineOn() then _G.Cinematic_ToggleCineMode() end
	r:Sleep(3)
	State("CineMode off, before")
	local before = Outs()
	if not CineOn() then _G.Cinematic_ToggleCineMode() end
	r:WaitFor("CineMode on: waiting for both plate settings.", { handsOff = true, seconds = 15, check = (function()
		local till = GetTime() + 15
		return function() return BothHeld() or GetTime() > till end
	end)() })
	r:Sleep(2)
	State("CineMode " .. (CineOn() and "on" or "off"))
	if not BothHeld() then
		return r:Fail("the setup: CineMode doesn't hold both plate settings on here, so the key wasn't asked for")
	end
	if FriendPlates() == 0 then
		local till = GetTime() + 120
		r:WaitFor("Stand near another friendly player (a group member if you can), in view.", { seconds = 120,
			buttons = { "Nobody near" }, check = function() return FriendPlates() > 0 or GetTime() > till end })
		r:Prompt("Hands off: checking.", nil, 25, nil, true)
		r:Sleep(2)
	end
	local friends = FriendPlates()
	r:Shot("before the key: friendly players' names")

	HookLog()
	-- One switch-off judged: both back, held, logged with who (names), no blink.
	local function Judge(label, names, fight)
		r:Sleep(1.5)
		State(label)
		for _, line in ipairs(cvarLines) do r:Log("logged: " .. line) end
		local w = blink.watch
		r:Verdict(CineOn() and BothHeld(), label .. ": both plate settings on again, and still held")
		local e, eLine = Outside(ENEMIES)
		local f, fLine = Outside(FRIENDS)
		r:Verdict(e == 1 and f == 1 and eLine:find(names, 1, true) and fLine:find(names, 1, true) and true or false,
			("%s: a log line each naming %s (%d and %d)"):format(label, names, e, f))
		r:Verdict(Outside(ENEMIES, true) == 1 and Outside(FRIENDS, true) == 1, label .. ": a log line each, put back")
		if fight then r:Verdict(w.fight and true or false, label .. ": written in the fight") end
		r:Log(("plates across it: %d friendly players' before, %s at least, under half for %.3f s; their names' alpha %s before,"
			.. " %s at least, under half for %.3f s; %d removed, %d added, %d frames"):format(w.count, tostring(w.least), w.gone,
			tostring(w.shown), tostring(w.leastShown), w.faded, w.NAME_PLATE_UNIT_REMOVED or 0, w.NAME_PLATE_UNIT_ADDED or 0, w.frames))
		if w.count > 0 then
			-- (One frame may pass between the write and ours back: too short to see.)
			r:Verdict(w.goneFrames <= 1 and w.fadedFrames <= 1,
				("%s: no blink, the plates or their names gone for a frame at most (%d and %d frames)"):format(
				label, w.goneFrames, w.fadedFrames))
		else
			r:Skip(label .. ": no friendly player's plate up, so no blink to see")
		end
	end
	local function Changed() return cvarLines and (Outside(ENEMIES) > 0 or Outside(FRIENDS) > 0) end
	local presses = 0 -- (each turns yours over, since 2026-12-13: step 8 has the messages)

	-- The real key, once, before the test's own presses touch the game's setting
	-- objects. Changing nothing, it's logged with why, and the test goes on.
	-- (Your Ctrl-V may be another action: ours over it for this step only.)
	local key = GetBindingKey("ALLNAMEPLATES")
	r:Log(("all nameplates is on %s; Ctrl-V is %s"):format(tostring(key or "no key"), tostring(GetBindingAction("CTRL-V"))))
	if not key then
		key = "CTRL-V"
		SetOverrideBinding(keyOwner, true, key, "ALLNAMEPLATES")
	end
	r:Log(("the key now does: %s"):format(tostring(GetBindingAction(key, true))))
	local shown = key == "CTRL-V" and "Ctrl-V" or (GetBindingText and GetBindingText(key)) or key
	cvarLines = {}
	WatchPlates()
	WatchKeys(r)
	-- (Told by the log's line, not the settings: ours are back a frame later.)
	local woke = r:WaitFor(("Press %s once. The nameplates should stay; this box moves on by itself."):format(shown), {
		check = Changed, buttons = { "Pressed, box still here" } })
	r:Log(KeysSeen())
	if woke == "button" then
		State("nothing happened")
		r:Fail(("the real key: %s changed nothing"):format(shown))
	else
		presses = presses + 1
		Judge("the real key", "ALLNAMEPLATES")
	end
	KeyRelease()
	if not BothHeld() then return end -- (not put back: nothing more to learn)
	r:Prompt("Hands off: checking.", nil, 20, nil, true)

	-- A press: the game's own code for the key, run by the test.
	local function Press(label, fight)
		cvarLines = {}
		WatchPlates()
		r:Sleep(0.5)
		RunLater(r, RunKey)
		if not Changed() then
			State("nothing happened")
			r:Fail(label .. ": the key's own code changed nothing")
			return false
		end
		presses = presses + 1
		Judge(label, "ALLNAMEPLATES", fight)
		return BothHeld() -- (not put back: nothing more to learn from another press)
	end
	if not Press("the key") then return end
	r:Shot("after the key: friendly players' names still there?")
	Press("the key again")
	local answer = r:WaitFor("Get into a fight (any enemy or a training dummy), and stay in it.", {
		check = function() return InCombatLockdown() end, buttons = { "No fight here" } })
	if answer == "button" then
		r:Skip("no fight: the key in one not checked")
	else
		r:Prompt("Stay in the fight: checking.", nil, 10, nil, true)
		Press("the key in a fight", true)
		r:WaitFor("Finish the fight.", { handsOff = true, seconds = 180, check = function() return not InCombatLockdown() end })
		r:Sleep(1)
		r:Verdict(BothHeld(), "after the fight: both on and held")
	end
	r:Prompt("Hands off: checking.", nil, 20, nil, true)
	_G.Cinematic_ToggleCineMode()
	r:Sleep(3)
	State("CineMode off")
	local on = undo[ENEMIES] == "1" and undo[FRIENDS] == "1"
	for _ = 1, presses do on = not on end
	r:Verdict(not CineOn() and Both(on and "1" or "0"), ("%d presses: both your own %s out of CineMode (%s, before %s)"):format(
		presses, on and "on" or "off", Outs(), before))

	_G.Cinematic_ToggleCineMode()
	r:Sleep(4)
	r:Verdict(CineOn() and BothHeld(), "CineMode on again: both on and held")

	-- Both switched off in CineMode by code run as text, as a /run or the
	-- game's options: back on at once, off as it ends.
	cvarLines = {}
	WatchPlates()
	r:Sleep(0.5)
	RunLater(r, WriteBothOff)
	Judge("a /run", STAND_IN)
	r:Shot("after the /run: friendly players' names still there?")
	_G.Cinematic_ToggleCineMode()
	r:Sleep(3)
	State("CineMode off again")
	r:Verdict(not CineOn() and Both("0"), "CineMode off: both off, as you set them")
	if friends > 0 then r:Verdict(FriendPlates() == 0, "and friendly players' plates gone") end
	_G.Cinematic_ToggleCineMode()
	r:Sleep(4)
	State("CineMode on once more")
	r:Verdict(CineOn() and BothHeld(), "CineMode on once more: both on again")
end

-- Step 7: the game's own Nameplates options page, opened in CineMode.
local PAGE = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowEnemyMinus",
	"nameplateShowFriendlyPlayers", "nameplateShowFriendlyPlayerMinions", "nameplateShowOnlyNameForFriendlyPlayerUnits",
	"nameplateShowFriendlyNPCs", "nameplateShowOffscreen", "UnitNameOwn", "UnitNameNPC", "UnitNameHostleNPC",
	"UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName", "UnitNameNonCombatCreatureName",
	"UnitNameFriendlyPlayerName", "UnitNameFriendlyMinionName", "UnitNameEnemyPlayerName", "UnitNameEnemyMinionName" }
local function OptionsPage(r, search)
	if InCombatLockdown() then return r:Skip("in a fight: some of these settings can't change then") end
	if not (ns.db.handlePlates and ns.PlatesPageClick and Settings and Settings.NAMEPLATE_OPTIONS_CATEGORY_ID) then
		return r:Skip("the Nameplates page is off, or this client's options have no Nameplates page we can tell")
	end
	r:Keep("cineWas", CineOn())
	r:Keep("plateKey", true)
	for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
		r:Keep("before:" .. cvar, ns.db.cvarsBefore and ns.db.cvarsBefore[cvar])
	end
	if CineOn() then _G.Cinematic_ToggleCineMode() end
	r:Sleep(3)
	-- (Yours, out of CineMode; the two changed here put back at the end.)
	-- (live: as they are out of CineMode, a row's own hold there included.)
	local own, live, undo = {}, {}, {}
	for _, cvar in ipairs(PAGE) do
		local saved = ns.db.savedCVars[cvar]
		live[cvar] = GetCVar(cvar)
		own[cvar] = saved ~= nil and saved or GetCVar(cvar)
	end
	for _, cvar in ipairs({ ENEMIES, "UnitNameOwn" }) do undo[cvar] = own[cvar] end
	CinematicDB.cvarTraceUndo = undo
	local function Line(label)
		local parts = {}
		for _, cvar in ipairs(PAGE) do
			parts[#parts + 1] = ("%s=%s/%s%s"):format(cvar:gsub("^nameplate", ""):gsub("^UnitName", "Name"), tostring(GetCVar(cvar)),
				tostring(own[cvar]), ns.IsCVarHeld(cvar) and " held" or "")
		end
		r:Log(label .. " (now/yours): " .. table.concat(parts, ", "))
	end
	local function Differ()
		local list = {}
		for _, cvar in ipairs(PAGE) do
			if own[cvar] ~= nil and tostring(GetCVar(cvar)) ~= tostring(own[cvar]) then list[#list + 1] = cvar end
		end
		return #list, table.concat(list, " ")
	end
	_G.Cinematic_ToggleCineMode()
	r:Sleep(4)
	Line("CineMode on")
	local ours = Differ()
	if ours == 0 then return r:Skip("CineMode changes none of that page's settings here: nothing to see") end
	r:Log(("CineMode has %d of the page's settings at its own value"):format(ours))
	HookLog()
	cvarLines = {}
	local open = false
	EventRegistry:RegisterCallback("Settings.CategoryChanged", function(_, category)
		open = category ~= nil and category.GetID ~= nil and category:GetID() == Settings.NAMEPLATE_OPTIONS_CATEGORY_ID
	end, "CinematicCVarTraceTest")
	-- (search, step 9: the same settings found with the window's search box.)
	local function Typed()
		local box = SettingsPanel and SettingsPanel.SearchBox
		local text = box and box:GetText()
		return type(text) == "string" and not (issecretvalue and issecretvalue(text)) and #text >= 9
	end
	local answer = r:WaitFor(search and "Open the game menu (Escape), Options, and type  nameplate  in the search box at the top. Leave it open."
		or "Open the game menu (Escape), Options, and click Nameplates in the list. Leave it open.", {
		check = search and Typed or function() return open end, buttons = { "No such page" } })
	EventRegistry:UnregisterCallback("Settings.CategoryChanged", "CinematicCVarTraceTest")
	if answer == "button" then
		cvarLines = nil
		return r:Skip("no Nameplates page in the game's options")
	end
	r:Prompt("Hands off: checking.", nil, 20, nil, true)
	r:Sleep(1)
	Line("the page open")
	for _, line in ipairs(cvarLines) do r:Log("logged: " .. line) end
	if not search then
		local clicked = false
		for _, line in ipairs(cvarLines) do if line:find("its line clicked", 1, true) then clicked = true end end
		r:Verdict(clicked, "yours put in place before the page was drawn (its line's click)")
	else
		r:Verdict(not open, "found by the search alone, the Nameplates page not picked")
	end
	local left, which = Differ()
	r:Verdict(left == 0, ("the page open in CineMode: all at your own values (%d not: %s)"):format(left, which))
	r:Shot("the page: its boxes and NPC Names as in the log's yours")
	local set = {}
	for cvar, value in pairs(undo) do set[cvar] = value == "1" and "0" or "1" end
	C_Timer.After(0, function() for cvar, value in pairs(set) do SetCVar(cvar, value) end end)
	r:Sleep(2)
	local stay = true
	for cvar, value in pairs(set) do stay = stay and GetCVar(cvar) == value end
	r:Verdict(stay and CineOn(), "two of them changed with it open: they stay as set, CineMode on")
	r:Shot("the page after the change: Enemy units and My name turned round")
	SettingsPanel:Close(true)
	r:Sleep(2)
	Line("the page closed")
	r:Verdict(CineOn() and GetCVar(ENEMIES) == "1" and ns.IsCVarHeld(ENEMIES), "the page closed: CineMode's enemy plates on and held")
	_G.Cinematic_ToggleCineMode()
	r:Sleep(3)
	Line("CineMode off")
	cvarLines = nil
	stay = true
	for cvar, value in pairs(set) do stay = stay and GetCVar(cvar) == value end
	r:Verdict(not CineOn() and stay, "CineMode off: both as you set them on the page")
	for cvar, value in pairs(set) do live[cvar] = value end
	own = live
	left, which = Differ()
	r:Verdict(left == 0, ("and every other one as before CineMode (%d not: %s)"):format(left, which))
end

-- Step 8: the three nameplate keys in CineMode, what each says and does to
-- yours (2026-12-13: they only ever said off). Your own enemy nameplates key
-- once, then each key's code twice, its message with it.
local WORDS = { NAMEPLATES = "ENEMY", FRIENDNAMEPLATES = "FRIENDLY", ALLNAMEPLATES = "ALL" }
local function KeyCode(key)
	local e, f = key ~= "FRIENDNAMEPLATES" and ENEMIES or FRIENDS, key ~= "NAMEPLATES" and FRIENDS or ENEMIES
	return loadstring(("local a, b, word = %q, %q, %q local on = not (Settings.GetValue(a) and Settings.GetValue(b)) "
		.. "Settings.SetValue(a, on) if b ~= a then Settings.SetValue(b, on) end "
		.. "UIErrorsFrame:AddMessage(_G['NAMEPLATES_MESSAGE_' .. word .. (on and '_ON' or '_OFF')], 1, 1, 0) return 1"):format(
		e, f, WORDS[key]), key)
end
local heardSaid
local function KeysSay(r)
	if InCombatLockdown() then return r:Skip("in a fight: CineMode can't be set up then") end
	if IsInInstance() then return r:Skip("in a dungeon, raid or battleground: plates are held another way there") end
	if not (ns.db.handlePlates and ns.IsCVarHeld and SetOverrideBinding and UIErrorsFrame) then
		return r:Skip("the Nameplates page is off, or this client has no key overrides")
	end
	local function Yours(cvar)
		local saved = ns.IsCVarHeld(cvar) and ns.db.savedCVars[cvar]
		return saved or GetCVar(cvar)
	end
	r:Keep("cineWas", CineOn())
	r:Keep("plateKey", true)
	local undo = {}
	for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
		r:Keep("before:" .. cvar, ns.db.cvarsBefore and ns.db.cvarsBefore[cvar])
		undo[cvar] = Yours(cvar)
	end
	CinematicDB.cvarTraceUndo = undo
	if not CineOn() then _G.Cinematic_ToggleCineMode() end
	r:Sleep(3)
	if not (CineOn() and ns.IsCVarHeld(ENEMIES) and GetCVar(ENEMIES) == "1") then
		return r:Fail("the setup: CineMode doesn't hold enemy plates on here, so no key was asked for")
	end
	HookLog()
	if not heardSaid then
		heardSaid = {}
		hooksecurefunc(UIErrorsFrame, "AddMessage", function(_, text)
			if heardSaid.on and not (issecretvalue and issecretvalue(text)) then heardSaid[#heardSaid + 1] = tostring(text) end
		end)
	end
	local want
	-- What a press should say, worked out before it.
	local function Expect(key)
		local e, f = Yours(ENEMIES) == "1", Yours(FRIENDS) == "1"
		local on = not ((key == "FRIENDNAMEPLATES" or e) and (key == "NAMEPLATES" or f))
		want = { on = on and "1" or "0", held = ns.IsCVarHeld(FRIENDS) }
		want.text = _G["NAMEPLATES_MESSAGE_" .. WORDS[key] .. (not on and "_OFF" or Yours("nameplateShowAll") == "1" and "_ON" or "_ON_AUTO")]
		want.other = key == "NAMEPLATES" and Yours(FRIENDS) or key == "FRIENDNAMEPLATES" and Yours(ENEMIES) or nil
		for i = #heardSaid, 1, -1 do heardSaid[i] = nil end
		heardSaid.on, cvarLines = true, {}
	end
	local function Judge(label, key)
		heardSaid.on = false
		local last = heardSaid[#heardSaid]
		r:Log(("%s: said %s | %s now %s yours %s | %s now %s yours %s held %s"):format(label, table.concat(heardSaid, " > "),
			ENEMIES, tostring(GetCVar(ENEMIES)), tostring(Yours(ENEMIES)), FRIENDS, tostring(GetCVar(FRIENDS)),
			tostring(Yours(FRIENDS)), tostring(ns.IsCVarHeld(FRIENDS))))
		r:Verdict(last == want.text, ("%s: it says %s (wanted %s)"):format(label, tostring(last), tostring(want.text)))
		local right = (key == "FRIENDNAMEPLATES" or Yours(ENEMIES) == want.on) and (key == "NAMEPLATES" or Yours(FRIENDS) == want.on)
			and (want.other == nil or want.other == Yours(key == "NAMEPLATES" and FRIENDS or ENEMIES))
		r:Verdict(right, label .. ": your own setting is the way it says, the other one left alone")
		r:Verdict(CineOn() and ns.IsCVarHeld(ENEMIES) and GetCVar(ENEMIES) == "1" and (not want.held or GetCVar(FRIENDS) == "1"),
			label .. ": CineMode still has the plates on")
	end
	local key = GetBindingKey("NAMEPLATES")
	if not key then
		key = "CTRL-V"
		SetOverrideBinding(keyOwner, true, key, "NAMEPLATES")
	end
	Expect("NAMEPLATES")
	local shown = key == "CTRL-V" and "Ctrl-V" or (GetBindingText and GetBindingText(key)) or key
	local woke = r:WaitFor(("Press %s once (Show Enemy Nameplates). This box moves on by itself."):format(shown), {
		check = function() return #heardSaid > 0 end, buttons = { "Pressed, box still here" } })
	r:Prompt("Hands off: checking.", nil, 20, nil, true)
	if woke == "button" then
		r:Fail(("the real key: %s changed nothing"):format(shown))
	else
		r:Sleep(0.4)
		r:Shot("the real key: one line at the top, " .. tostring(want.text))
		Judge("the real key", "NAMEPLATES")
	end
	KeyRelease()
	for _, each in ipairs({ "NAMEPLATES", "FRIENDNAMEPLATES", "ALLNAMEPLATES" }) do
		for i = 1, 2 do
			Expect(each)
			RunLater(r, KeyCode(each))
			Judge(("%s, press %d"):format(each, i), each)
		end
	end
	-- (Enemies once more: yours differ between the two as CineMode ends.)
	Expect("NAMEPLATES")
	RunLater(r, KeyCode("NAMEPLATES"))
	heardSaid.on, cvarLines = false, nil
	local e, f = Yours(ENEMIES), Yours(FRIENDS)
	_G.Cinematic_ToggleCineMode()
	r:Sleep(3)
	r:Verdict(not CineOn() and GetCVar(ENEMIES) == e and Yours(FRIENDS) == f,
		("CineMode off: plates as the keys left them (enemies %s, wanted %s; friendly %s, wanted %s)"):format(
		tostring(GetCVar(ENEMIES)), tostring(e), tostring(Yours(FRIENDS)), tostring(f)))
end

-- Which settings a fight blocks as they change (step 10).
local FIGHT_PAGE = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowEnemyMinus",
	"nameplateShowFriendlyPlayers", "nameplateShowFriendlyPlayerMinions", "nameplateShowOnlyNameForFriendlyPlayerUnits",
	"nameplateShowFriendlyNPCs", "nameplateShowOffscreen", "UnitNameOwn", "UnitNameNPC", "UnitNameHostleNPC",
	"UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName", "UnitNameNonCombatCreatureName",
	"UnitNameFriendlyPlayerName", "UnitNameFriendlyMinionName", "UnitNameEnemyPlayerName", "UnitNameEnemyMinionName" }
-- The snapshot's settings that read something else now, written back. Returns how many still differ.
local function FightWritesBack(before)
	local left = 0
	for cvar, value in tostring(before):gmatch("([%w_]+)=([^;]*);") do
		if GetCVar(cvar) ~= value and not (ns.IsCVarHeld and ns.IsCVarHeld(cvar)) then
			pcall(SetCVar, cvar, value)
			if GetCVar(cvar) ~= value then left = left + 1 end
		end
	end
	return left
end
local function FightWrites(r)
	if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("still in a fight") end
	if ns.Suspend and not ns.IsSuspended() then
		r:Keep("fightPaused", true)
		ns.suspendQuiet = true
		ns.Suspend("which settings a fight blocks: paused so it holds none")
		ns.suspendQuiet = nil
	end
	r:Sleep(1)
	local list, seen = {}, {}
	local function Add(cvar)
		local ok, value = pcall(GetCVar, cvar)
		if ok and (value == "0" or value == "1") and not seen[cvar:lower()] then
			seen[cvar:lower()] = true
			list[#list + 1] = { name = cvar, value = value }
		end
	end
	for _, cvar in ipairs(FIGHT_PAGE) do Add(cvar) end
	local onPage = #list
	for _, cvar in ipairs(AllCVars() or {}) do
		local low = cvar:lower()
		if low:find("^nameplateshow") or low:find("^unitname") then Add(cvar) end
	end
	local parts = {}
	for _, each in ipairs(list) do parts[#parts + 1] = each.name .. "=" .. each.value .. ";" end
	local before = table.concat(parts)
	r:Keep("fightBefore", before)
	r:Log(("%d settings, the first %d on the Nameplates page"):format(#list, onPage))
	-- What happens inside a write, in order.
	local heard = {}
	local ears = CreateFrame("Frame")
	for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "CVAR_UPDATE" }) do ears:RegisterEvent(event) end
	ears:SetScript("OnEvent", function(_, event, a, b)
		if event == "CVAR_UPDATE" then
			heard[#heard + 1] = tostring(a)
		else
			heard[#heard + 1] = "BLOCKED"
			heard.blocked = heard.blocked + 1
			heard.by = tostring(a) .. " " .. tostring(b)
		end
	end)
	local function Write(cvar, value)
		heard = { blocked = 0 }
		local ok, err = pcall(SetCVar, cvar, value)
		local inside = heard.blocked
		r:Sleep(0.05) -- (one told of a frame later)
		local moved = {}
		for _, each in ipairs(list) do
			local now = GetCVar(each.name)
			if each.name ~= cvar and now ~= each.value then moved[#moved + 1] = each.name .. "=" .. tostring(now) end
		end
		return heard.blocked, ("blocked %d (%d at once)%s, reads %s, order: %s, others now not as before: %s"):format(heard.blocked,
			inside, ok and "" or " error " .. tostring(err), tostring(GetCVar(cvar)), #heard > 0 and table.concat(heard, " ") or "-",
			#moved > 0 and table.concat(moved, " ") or "none")
	end
	local flags = C_CVar and C_CVar.GetCVarInfo
	local blocked, free, done, by = {}, 0, 0, nil
	for i, each in ipairs(list) do
		if not InCombatLockdown() and not ns.TestSteps.Need(r, "fight", {
			ask = "Hit a training dummy and keep hitting it, about 15 s. It goes on by itself." }) then break end
		local ok, flag = false, nil
		if flags then ok, flag = pcall(function() return (select(6, flags(each.name))) end) end
		local same = Write(each.name, each.value)
		local there, thereLine = Write(each.name, each.value == "1" and "0" or "1")
		by = heard.by or by
		local back, backLine = Write(each.name, each.value)
		local inFight = InCombatLockdown()
		r:Log(("fightwrite|%s|%s|secure %s|in fight %s|same value: blocked %d"):format(each.name, i <= onPage and "page" or "other",
			ok and tostring(flag) or "?", tostring(inFight), same))
		r:Log(("  %s -> %s: %s"):format(each.value, each.value == "1" and "0" or "1", thereLine))
		r:Log("  and back: " .. backLine)
		if inFight then
			done = done + 1
			if same + there + back > 0 then
				blocked[#blocked + 1] = each.name .. (flag and " (secure)" or " (NOT secure)")
			else
				free = free + 1
			end
		end
	end
	ears:UnregisterAllEvents()
	r:Log(("blocked in a fight, %d of %d (named %s): %s"):format(#blocked, done, tostring(by),
		#blocked > 0 and table.concat(blocked, ", ") or "none"))
	r:Verdict(done == #list, ("%d of %d settings answered in a fight, %d of them free"):format(done, #list, free))
	if not ns.TestSteps.Need(r, "outOfFight", { ask = "Done with the fight: step away from the dummy.", handsOff = false }) then return end
	r:Verdict(FightWritesBack(before) == 0, "every setting as it was, after the fight")
end

-- Your options and CineMode as they were (the end, or a cut-off run at login).
local function PutBack(extra)
	local said = {}
	KeyRelease()
	if extra and extra.fightBefore and extra.fightBefore ~= "<nil>" then
		local before = extra.fightBefore
		if InCombatLockdown() then -- (stopped in the fight: once it's over)
			local later = CreateFrame("Frame")
			later:RegisterEvent("PLAYER_REGEN_ENABLED")
			later:SetScript("OnEvent", function(self)
				self:UnregisterAllEvents()
				FightWritesBack(before)
				if extra.fightPaused == true and ns.IsSuspended() then ns.Resume() end
			end)
			said[#said + 1] = "your name and plate settings go back as the fight ends"
		else
			FightWritesBack(before)
			said[#said + 1] = "your name and plate settings put back"
		end
	end
	if extra and extra.fightPaused == true and ns.IsSuspended and ns.IsSuspended() and not InCombatLockdown() then
		ns.Resume()
		said[#said + 1] = "Cinematic started again"
	end
	if CinematicDB.cvarTraceUndo then
		ns.CVarTraceUndo()
		said[#said + 1] = "your plate options put back"
	end
	if extra and extra.plateKey then
		for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
			local before = extra["before:" .. cvar]
			if ns.db.cvarsBefore and before ~= nil and before ~= "<nil>" then ns.db.cvarsBefore[cvar] = before end
		end
		-- (A hold still on that let go of yours: taken again, as Ours on the
		-- Game Settings page does, or the plates stay off till the next /reload.)
		for _, cvar in ipairs({ ENEMIES, FRIENDS }) do
			if ns.CVarHolder(cvar) and not ns.IsCVarHeld(cvar) and not (ns.db.cvarsLeftAlone and ns.db.cvarsLeftAlone[cvar]) then
				ns.UseOurCVar(cvar)
			end
		end
	end
	CinematicDB.cvarTraceArmed, CinematicDB.cvarTraceCineWas, CinematicDB.cvarTracePre = nil, nil, nil
	local was = extra and extra.cineWas
	if was ~= nil and was ~= "<nil>" and CineOn() ~= was and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		said[#said + 1] = "CineMode " .. (was and "on" or "off") .. " again"
	end
	return #said > 0 and table.concat(said, ", ") or "nothing to put back"
end

ns.TestKit.Define({
	name = "cvartrace",
	key = "cvarTraceTest",
	title = "CVar trace",
	about = "plate options you untick stay off through a login, and who changes plate settings at login (2 3: the trace alone)",
	needs = "Open world or a city (not a dungeon), out of a fight, near friendly NPCs",
	gamepad = false, -- (step 6 asks for a key press)
	cineMode = true, -- (step 1 turns it on and off itself; the trace turns it off)
	cvars = UNTICK,
	files = { "AddonSupport.lua", "Effects.lua", "Support/Plater.lua", "Core.lua" },
	putBack = PutBack,
	steps = {
		{ key = "untick", title = "the game's plate options unticked in CineMode", seconds = 6, handsOff = true,
			run = Untick },
		{ key = "reload", title = "armed: reload", run = function(r)
			CinematicDB.cvarTraceArmed = true
			CinematicDB.cvarTraceLog, CinematicDB.cvarTraceDone = nil, nil
			r:WaitFor("Click Reload: the trace records the next login (hands off after it).",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "trace", title = "the login traced", seconds = WATCH_FOR + 5, run = function(r)
			if not CinematicDB.cvarTraceLog then
				return r:Skip("no trace recorded: step 2's reload didn't arm it")
			end
			r:WaitFor(("Recording the login for %d s: hands off."):format(WATCH_FOR),
				{ handsOff = true, seconds = WATCH_FOR, check = function() return CinematicDB.cvarTraceDone end })
			CinematicDB.cvarTraceDone = nil
			local log = CinematicDB.cvarTraceLog or {}
			local judged = 0
			for _, line in ipairs(log) do
				local result, text = line:match("^[%d%.]+ (%u%u%u%u?): (.+)$")
				if result == "PASS" or result == "FAIL" then
					judged = judged + 1
					r:Verdict(result == "PASS", text)
				elseif line:find(" B: ", 1, true) or line:find("plate addons followed", 1, true)
					or line:find("settings changed since", 1, true) then
					r:Log(line)
				end
			end
			if judged == 0 then r:Log("no options unticked before the reload: nothing judged (the trace alone)") end
			r:Log(("the whole trace: %d lines in cvarTraceLog (read_log.py cvarTraceLog)"):format(#log))
		end },
		{ key = "giveback", title = "a held setting given back at logout", seconds = 3, handsOff = true,
			run = function(r)
				-- (The values Cinematic keeps for you now, for the log.)
				local parts = {}
				for _, cvar in ipairs(UNTICK) do
					local holder = ns.CVarHolder and ns.CVarHolder(cvar)
					local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[cvar]
					parts[#parts + 1] = ("%s=%s%s%s"):format(cvar, tostring(GetCVar(cvar)),
						holder and (" held:" .. tostring(holder.label)) or "", saved ~= nil and (" yours:" .. tostring(saved)) or "")
				end
				r:Log("now: " .. table.concat(parts, " | "))
				local ok, detail = ns.CVarTraceGiveBackCheck()
				if ok == nil then return r:Skip(detail) end
				r:Verdict(ok, "the give-back under a hold keeps the hold, puts yours in its saved value: " .. detail)
			end },
		-- (Not put back: it fixes the player's saved value, on purpose.)
		{ key = "enemieson", title = "your own enemy plates set on, kept through CineMode off", seconds = 8, handsOff = true,
			run = function(r)
				local cvar = "nameplateShowEnemies"
				if InCombatLockdown() then return r:Skip("in a fight: plate settings can't change then") end
				if GetCVar(cvar) == nil then return r:Skip(cvar .. " isn't on this client") end
				local function State(label)
					local holder = ns.CVarHolder(cvar)
					local chars = {}
					for name in pairs(ns.db.cvarsOursChars and ns.db.cvarsOursChars[cvar] or {}) do chars[#chars + 1] = name end
					table.sort(chars)
					r:Log(("%s: %s %s, held by %s, yours saved %s, account's own %s, characters with a row value %s"):format(
						label, cvar, tostring(GetCVar(cvar)), holder and tostring(holder.label) or "none",
						tostring(ns.db.savedCVars[cvar]), tostring(ns.db.cvarsBefore and ns.db.cvarsBefore[cvar]),
						#chars > 0 and table.concat(chars, ", ") or "none"))
				end
				State("before")
				local cineWas = CineOn()
				r:Keep("cineWas", cineWas)
				-- (Yours set as the Game Settings page's Yours column does; and the
				-- account's own taken as on, so a character's older 0 can't move
				-- over it at that character's next login.)
				r:Verdict(ns.SetYourCVar(cvar, "1") == true, "yours set to 1 (ns.SetYourCVar)")
				ns.OwnCVarsBefore()[cvar] = "1"
				State("set")
				-- (Through a CineMode off, as the run that found it: on, then off.)
				if not cineWas and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
				r:Sleep(2)
				State("CineMode " .. (CineOn() and "on" or "off (could not turn it on)"))
				if CineOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
				r:Sleep(2)
				State("CineMode off")
				r:Verdict(not CineOn() and GetCVar(cvar) == "1" and ns.db.savedCVars[cvar] == nil,
					("after CineMode off: enemy plates %s (yours saved %s)"):format(tostring(GetCVar(cvar)),
					tostring(ns.db.savedCVars[cvar])))
				if cineWas and not CineOn() and _G.Cinematic_ToggleCineMode then
					_G.Cinematic_ToggleCineMode()
					r:Log("CineMode back on, as it was")
				end
			end },
		{ key = "platekey", title = "the all nameplates key in CineMode: plates stay on",
			run = PlateKey },
		{ key = "optionspage", title = "the game's Nameplates options page, opened in CineMode", run = OptionsPage },
		{ key = "keyssay", title = "the three nameplate keys in CineMode: on, then off", run = KeysSay },
		{ key = "optionssearch", title = "the game's options searched in CineMode", run = function(r) return OptionsPage(r, true) end },
		{ key = "fightwrites", title = "name and plate settings changed in a fight: which are blocked", blockedOk = true,
			proven = "cvartrace run q18e4 (Retail): every UnitName* takes and sets off blocked actions, plate settings go by the secure flag",
			run = FightWrites },
	},
})
