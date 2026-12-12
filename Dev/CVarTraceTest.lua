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
--     plates 1 -> 0 in the same second in CineMode, "by tail call"): the
--     game's "all nameplates" key, pressed once by you with CineMode holding
--     both on. PASS / FAIL: both go off and stay off, friendly players' plates
--     go, the log names the key for each, enemy plates first, and CineMode
--     off and on brings enemy plates back but not friendly players' (in a
--     group their hold stays on out of CineMode, so it's never taken again).
--     A later off with the hold gone (SetCVar, hands off): no log line. The
--     key: yours if you have one, else Ctrl-V for this step only (an override,
--     never saved). Alone, the Friends rows stand in for the group's.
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
	if not (C_Console and C_Console.GetAllCommands) then return nil end
	local ok, list = pcall(C_Console.GetAllCommands)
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
local function KeyRelease()
	cvarLines = nil
	if keyOwner and not InCombatLockdown() then ClearOverrideBindings(keyOwner) end
end
local function FriendPlates()
	local function Yes(fn, ...)
		local ok, value = pcall(fn, ...)
		return ok and not (issecretvalue and issecretvalue(value)) and value and true or false
	end
	local count = 0
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and Yes(UnitIsPlayer, unit) and Yes(UnitIsFriend, "player", unit) and not Yes(UnitIsUnit, unit, "player") then
			count = count + 1
		end
	end
	return count
end
-- The lines caught for a setting changed outside: how many, the first, its place.
local function Outside(cvar)
	local n, first, at = 0, nil, nil
	for i, line in ipairs(cvarLines or {}) do
		if line:find(cvar .. " changed to", 1, true) then
			n = n + 1
			if not first then first, at = line, i end
		end
	end
	return n, first, at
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
	-- (The player was in a group: the Group members rows, on by default, hold
	-- friendly players' plates, in CineMode (names) and out of it (nameplates).
	-- Alone, the Friends rows do, by the same hold.)
	if not IsInGroup() then
		r:Set("nameAlwaysFriends", true)
		r:Set("plateAlwaysFriends", true)
	end
	if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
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
	local friends = FriendPlates()
	r:Shot("before the key: friendly players' names")

	-- (Your Ctrl-V may be another action: ours over it for this step only.)
	local key = GetBindingKey("ALLNAMEPLATES")
	r:Log(("all nameplates is on %s; Ctrl-V is %s"):format(tostring(key or "no key"), tostring(GetBindingAction("CTRL-V"))))
	if not key then
		key = "CTRL-V"
		keyOwner = keyOwner or CreateFrame("Frame")
		SetOverrideBinding(keyOwner, true, key, "ALLNAMEPLATES")
	end
	r:Log(("the key now does: %s"):format(tostring(GetBindingAction(key, true))))
	if not keyOwner or not keyOwner.logHooked then
		keyOwner = keyOwner or CreateFrame("Frame")
		keyOwner.logHooked = true
		hooksecurefunc(ns, "Log", function(category, text)
			if cvarLines and category == "cvar" then cvarLines[#cvarLines + 1] = tostring(text) end
		end)
	end
	cvarLines = {}
	local shown = key == "CTRL-V" and "Ctrl-V" or (GetBindingText and GetBindingText(key)) or key
	local woke = r:WaitFor(("Press %s once on the keyboard."):format(shown), {
		check = function() return GetCVar(ENEMIES) ~= "1" or GetCVar(FRIENDS) ~= "1" end,
		buttons = { "Nothing happens" } })
	r:Prompt("Hands off: checking.", nil, 12, nil, true)
	if woke == "button" then
		KeyRelease()
		State("nothing happened")
		return r:Fail("the key changed nothing")
	end
	r:Sleep(0.5)
	State("after the key")
	for _, line in ipairs(cvarLines) do r:Log("logged: " .. line) end
	r:Verdict(Both("0"), "one press turns both enemy and friendly players' plates off in CineMode")
	local enemyLines, enemyLine, enemyAt = Outside(ENEMIES)
	local friendLines, friendLine, friendAt = Outside(FRIENDS)
	r:Verdict(enemyLines == 1 and friendLines == 1 and enemyAt < friendAt,
		("a log line each, enemy plates first (%d and %d)"):format(enemyLines, friendLines))
	r:Verdict(enemyLine and enemyLine:find("ALLNAMEPLATES", 1, true) and friendLine
		and friendLine:find("ALLNAMEPLATES", 1, true) and true or false, "both lines name the key")
	r:Shot("after the key: are friendly players' names gone?")
	r:Sleep(3)
	State("a few seconds later")
	r:Verdict(CineOn() and Both("0"), "CineMode stays on and leaves both off")
	if friends > 0 then
		r:Verdict(FriendPlates() == 0, ("friendly players' plates, so their names, are gone (%d before, %d now)"):format(
			friends, FriendPlates()))
	else
		r:Skip("no friendly player near enough for a plate before the key: their names not checked")
	end

	-- (Once let go, the settings aren't watched: on and off again, by SetCVar.)
	cvarLines = {}
	for _, value in ipairs({ "1", "0" }) do
		SetCVar(ENEMIES, value)
		SetCVar(FRIENDS, value)
		r:Sleep(0.5)
	end
	r:Log(("both on and off again with the hold gone: %d log line(s) for enemy plates, %d for friendly players'"):format(
		(Outside(ENEMIES)), (Outside(FRIENDS))))
	r:Verdict(Both("0") and Outside(ENEMIES) == 0 and Outside(FRIENDS) == 0,
		"known gap: a change after the first leaves no log line")
	KeyRelease()

	-- CineMode off and on: is the hold taken again?
	_G.Cinematic_ToggleCineMode()
	r:Sleep(2)
	State("CineMode off")
	r:Verdict(not CineOn() and Both("0"), "CineMode off leaves both off")
	_G.Cinematic_ToggleCineMode()
	r:Sleep(3)
	State("CineMode on again")
	r:Verdict(CineOn() and GetCVar(ENEMIES) == "1", "CineMode on again turns enemy plates back on")
	r:Verdict(CineOn() and GetCVar(FRIENDS) == "0",
		"but not friendly players' plates: their hold stayed on out of CineMode, so it wasn't taken again")
end

-- Your options and CineMode as they were (the end, or a cut-off run at login).
local function PutBack(extra)
	local said = {}
	KeyRelease()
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
		{ key = "platekey", title = "the game's all nameplates key, pressed in CineMode",
			proven = "queue run q47e9 2026-12-12, Forever: 8 PASS (no player near: names not checked)", run = PlateKey },
	},
})
