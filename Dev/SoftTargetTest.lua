-- /cine debug softtarget (gamepad UI on) and /cine debug softtargetkbm (off):
-- why soft targeting set to 0 reads back 1 (the user, 2026-12-05: set
-- SoftTargetEnemy / Friend / Interact to 0 with /console, they read
-- Enemy 1, Friend 0, Interact 1, later Interact 3; nothing of Cinematic's
-- saved for any of them: shoulderCamYours and savedCVars nil).
-- The game's own code (Blizzard_Gamepad/Core.lua SetupCVarsForInputMode)
-- puts TEMP values on them while the gamepad UI is on (C_CVar.SetTempCVar:
-- Enemy 1, Friend 0, Interact 1, and more), and Blizzard_GamepadTargeting
-- TargetLogic.lua sets Interact's temp again (0 or 1) on every target change
-- and fight start / end. Rule forever.gamepad.keeps-centered: the same
-- lock already hid a 0 written to CameraKeepCharacterCentered (also a temp one).
-- One step, hands off, out of a fight. Each of the three: its value, default
-- and C_CVar.GetCVarInfo; who holds it in Cinematic; then written 0 as
-- /console would (SetCVar) and read back at once and a second later;
-- Interact also written 3 and read (the 3 the user saw), then 0 again. Then
-- 20 s watched: every SetCVar, C_CVar.SetCVar, C_CVar.SetTempCVar and
-- RemoveTempCVar on them, with who called (Cinematic, the game's UI, or no
-- Lua: the engine), CVAR_UPDATE and INPUT_DEVICE_INTERFACE_TRANSITION.
-- PASS / FAIL: each reads 0 after the write with the gamepad UI off; with it
-- on, the game's temp value (rule forever.gamepad.softtarget-temp, run qde0c:
-- a written 0 or 3 reads 1); Cinematic wrote none of them.
-- NOT put back: it leaves them at 0, the value the user asked for.
-- Dev copy only. Ledger: Tools/tests/softtarget.md.
local _, ns = ...

local CVARS = { "SoftTargetEnemy", "SoftTargetFriend", "SoftTargetInteract" }
local WATCH = 20
-- The gamepad UI's temp values (Blizzard_Gamepad/Core.lua SetupCVarsForInputMode).
local PAD_TEMP = { SoftTargetEnemy = "1", SoftTargetFriend = "0", SoftTargetInteract = "1" }
local watched = {}
for _, cvar in ipairs(CVARS) do watched[cvar:lower()] = cvar end

local watching = false
local seen = {} -- (lines from the hooks: logged after the watch)
local ourWrites = 0
local hooked = false
local writing = false -- (the test's own writes: shown, not counted as Cinematic's)

local function Write(cvar, value)
	writing = true
	local ok, err = pcall(SetCVar, cvar, value)
	writing = false
	return ok, err
end

-- Who called: Cinematic's file:line, the game's UI file, or no Lua (engine).
local function Caller()
	local stack = debugstack(3, 12, 0) or ""
	local first
	for raw in stack:gmatch("[^\n]+") do
		local addon, file, line = raw:match("AddOns[/\\]([^/\\]+)[/\\]([^\"%]]-%.lua)\"?%]?:(%d+)")
		if addon and not file:find("SoftTargetTest", 1, true) then
			local where = ("%s/%s:%s"):format(addon, file:gsub("\\", "/"), line)
			if addon:find("^Cinematic") then return "Cinematic " .. where, true end
			first = first or where
		end
	end
	return first and ("game UI " .. first) or "no Lua caller (the engine)", false
end

local function Note(how, name, value)
	if not watching or type(name) ~= "string" then return end
	local cvar = watched[name:lower()]
	if not cvar then return end
	local who, ours = Caller()
	if writing then
		who, ours = "this test", false
	end
	if ours then ourWrites = ourWrites + 1 end
	seen[#seen + 1] = ("%.2f %s(%s, %s) by %s; reads %s"):format(GetTime(), how, cvar, tostring(value), who,
		tostring(GetCVar(cvar)))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, a, b)
	if not watching then return end
	if event == "CVAR_UPDATE" then
		local cvar = type(a) == "string" and watched[a:lower()]
		if cvar then seen[#seen + 1] = ("%.2f CVAR_UPDATE %s, reads %s"):format(GetTime(), cvar, tostring(GetCVar(cvar))) end
	else
		seen[#seen + 1] = ("%.2f INPUT_DEVICE_INTERFACE_TRANSITION new %s old %s"):format(GetTime(), tostring(a), tostring(b))
	end
end)

local function Hook()
	if hooked then return end
	hooked = true
	hooksecurefunc("SetCVar", function(name, value) pcall(Note, "SetCVar", name, value) end)
	if C_CVar then
		for _, fn in ipairs({ "SetCVar", "SetTempCVar", "RemoveTempCVar" }) do
			if C_CVar[fn] then
				hooksecurefunc(C_CVar, fn, function(name, value) pcall(Note, "C_CVar." .. fn, name, value) end)
			end
		end
	end
end

local function Style()
	local ok, style = pcall(function() local s = _G.C_InputInterfaceStyle; return s and s.GetCurrentStyle() end)
	return ok and tostring(style) or "?"
end

local function Run(r)
	if InCombatLockdown() then
		return r:Skip("in a fight: the game blocks writes to soft targeting then (forever.softtarget.cvars-protected-combat)")
	end
	Hook()
	r:Log(("input style %s (0 mouse/keyboard, 1 gamepad), gamepad UI %s; temp calls %s"):format(Style(),
		tostring(ns.IsGamePadOn and ns.IsGamePadOn()), C_CVar and C_CVar.SetTempCVar and "there" or "missing"))
	for _, cvar in ipairs(CVARS) do
		local holder = ns.CVarHolder and ns.CVarHolder(cvar)
		r:Fields(cvar, {
			now = function() return GetCVar(cvar) end,
			default = function() return C_CVar.GetCVarDefault(cvar) end,
			info = function()
				local v, d, acct, char, locked, secure, ro = C_CVar.GetCVarInfo(cvar)
				return ("value %s default %s account %s char %s locked %s secure %s readonly %s"):format(tostring(v),
					tostring(d), tostring(acct), tostring(char), tostring(locked), tostring(secure), tostring(ro))
			end,
			heldBy = function() return holder and tostring(holder.label) or "none" end,
			saved = function() return tostring(ns.db and ns.db.savedCVars and ns.db.savedCVars[cvar]) end,
			shoulder = function() return tostring(ns.db and ns.db.shoulderCamYours and ns.db.shoulderCamYours[cvar]) end,
		})
	end
	watching, seen, ourWrites = true, {}, 0
	events:RegisterEvent("CVAR_UPDATE")
	events:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
	-- (As /console would: SetCVar, each read back in the same frame.)
	local at = {}
	for _, cvar in ipairs(CVARS) do
		local ok, err = Write(cvar, "0")
		at[cvar] = GetCVar(cvar)
		r:Log(("%s written 0 (%s): reads %s at once"):format(cvar, ok and "ok" or ("error " .. tostring(err)), tostring(at[cvar])))
	end
	r:Sleep(1)
	-- (Gamepad UI on: the game's temp values win, rule forever.gamepad.softtarget-temp,
	-- run qde0c; this checks they still do. Off: yours, 0.)
	local pad = ns.TestKit.GamepadUI and ns.TestKit.GamepadUI()
	for _, cvar in ipairs(CVARS) do
		local now, want = GetCVar(cvar), pad and PAD_TEMP[cvar] or "0"
		r:Verdict(now == want, ("%s written 0 reads %s a second later (at once %s; expected %s%s)"):format(cvar,
			tostring(now), tostring(at[cvar]), want, pad and ", the gamepad UI's own value" or ""))
	end
	-- (The 3 the user saw: does a written 3 show over the temp value?)
	Write("SoftTargetInteract", "3")
	r:Log("SoftTargetInteract written 3: reads " .. tostring(GetCVar("SoftTargetInteract")))
	Write("SoftTargetInteract", "0")
	r:Log("SoftTargetInteract written 0 again: reads " .. tostring(GetCVar("SoftTargetInteract")))
	local stopAt = GetTime() + WATCH
	r:WaitFor(("Watching who writes soft targeting for %d s: hands off."):format(WATCH),
		{ handsOff = true, seconds = WATCH, check = function() return GetTime() >= stopAt end })
	watching = false
	events:UnregisterAllEvents()
	r:Log(("writes and updates seen: %d"):format(#seen))
	for _, line in ipairs(seen) do r:Log("  " .. line) end
	local ends = {}
	for _, cvar in ipairs(CVARS) do ends[#ends + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	r:Log("at the end: " .. table.concat(ends, " ") .. " (left as written: not put back)")
	r:Verdict(ourWrites == 0, ("Cinematic wrote soft targeting %d time(s) in the run"):format(ourWrites))
end

-- Step compass (gamepad UI on; the user's shot, 2026-12-10: a yellow ring
-- on the ground under you with a notch on its edge, "could we use it in
-- Range Vision?"). No Blizzard Lua or XML draws it; the gamepad UI registers
-- GamepadCompassCustomFilterFriendly/Enemy/Boss/Party/Critter
-- (Blizzard_Gamepad/Core.lua:64-68) that no Lua reads, so the engine does:
-- is that the ring? Ledger: Tools/tests/gamepad-compass.md.
-- Run 1 (q8324, step compass): the five are icon filters for "the
-- compass" (their help lines), all 0; flipped one by one and all 0
-- together: no ring in any shot, nor before. The player moved through the
-- shots (nothing said hands off) and the turn ask ended in 0.8 s on that.
-- Self Highlight's circle needs findYourselfModeCircle AND
-- findYourselfAnywhere on together; run 1 flipped each alone. CineMode
-- holds ObjectSelectionCircle (the circle under your target) at 0
-- (Effects.lua TARGET_CIRCLE_CVARS); it read 0, default 1, at the start.
-- Step ring (run 2): the state read (target: you or who, soft targets,
-- the circle CVars and who holds them); ONE action: make the ring show as
-- you saw it, click Ring shows (or Can't). Then hands off, a shot as is,
-- then each candidate with a shot, put back at once (the kit's putBack
-- too if stopped): the target circle the other way, Self Highlight
-- circle + anywhere on together, all compass filters 1 together.
local HELD = { "ObjectSelectionCircle", "findYourselfModeCircle", "findYourselfAnywhere", "findYourselfMode" }
local COMPASS_KNOWN = { "GamepadCompassCustomFilterFriendly", "GamepadCompassCustomFilterEnemy",
	"GamepadCompassCustomFilterBoss", "GamepadCompassCustomFilterParty", "GamepadCompassCustomFilterCritter" }

local function Who(unit)
	if not UnitExists(unit) then return "none" end
	if UnitIsUnit(unit, "player") then return "you" end
	return tostring(UnitName(unit))
end

local function Where()
	local facing = GetPlayerFacing and GetPlayerFacing()
	return ("facing %s, target %s, soft enemy %s, soft friend %s, soft interact %s"):format(
		facing and ("%.2f rad"):format(facing) or "nil", Who("target"), Who("softenemy"), Who("softfriend"),
		Who("softinteract"))
end

-- Each circle CVar: value, default, who in Cinematic holds it.
local function Held(r, label)
	local parts = {}
	for _, cvar in ipairs(HELD) do
		local holder = ns.CVarHolder and ns.CVarHolder(cvar)
		parts[#parts + 1] = ("%s=%s (default %s, held by %s)"):format(cvar, tostring(GetCVar(cvar)),
			tostring(C_CVar.GetCVarDefault(cvar)), holder and tostring(holder.label) or "none")
	end
	r:Log(label .. ": " .. table.concat(parts, "; "))
end

-- Several CVars set together for one shot, then put back.
local function Together(r, values, label)
	local was = {}
	for cvar, value in pairs(values) do
		was[cvar] = GetCVar(cvar)
		if was[cvar] ~= nil then
			r:Keep("cvar:" .. cvar, was[cvar])
			pcall(SetCVar, cvar, value)
		end
	end
	local reads = {}
	for cvar in pairs(values) do reads[#reads + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	table.sort(reads)
	r:Log(label .. ": " .. table.concat(reads, " "))
	r:Shot(label .. ": " .. Where())
	for cvar, value in pairs(was) do pcall(SetCVar, cvar, value) end
	r:Log(label .. ": put back")
end

-- The compass CVars the console knows, plus the five the gamepad UI names.
local function CompassNames(r)
	local names, have = {}, {}
	local ok, list = pcall(_G.ConsoleGetAllCommands or function() return {} end)
	for _, c in ipairs(ok and type(list) == "table" and list or {}) do
		if type(c) == "table" and c.commandType == 0 and type(c.command) == "string"
			and c.command:lower():find("compass", 1, true) and not have[c.command:lower()] then
			names[#names + 1], have[c.command:lower()] = c.command, true
		end
	end
	for _, cvar in ipairs(COMPASS_KNOWN) do
		if not have[cvar:lower()] and GetCVar(cvar) ~= nil then
			names[#names + 1], have[cvar:lower()] = cvar, true
			r:Log(cvar .. ": not in the console's list, but GetCVar reads " .. tostring(GetCVar(cvar)))
		end
	end
	table.sort(names)
	r:Log(("compass CVars: %d (%s)"):format(#names, table.concat(names, ", ")))
	return names
end

-- Step ring (run 2): see the header above Who.
local function Ring(r)
	if InCombatLockdown() then return r:Skip("in a fight: this step writes CVars only out of one") end
	r:Log(("input style %s, gamepad UI %s; %s"):format(Style(), tostring(ns.IsGamePadOn and ns.IsGamePadOn()), Where()))
	Held(r, "circle CVars at the start")
	local parts = {}
	ns.TestKit.ConsoleWords({ "selection", "highlight" }, parts, 60)
	for _, line in ipairs(parts) do r:Log(line) end
	local _, answer = r:WaitFor("Make the yellow ring show under you the way you saw it (Esc first if needed), "
		.. "stand still, then click Ring shows", { buttons = { "Ring shows", "Can't make it show" } })
	r:Log(("answer: %s; %s"):format(tostring(answer), Where()))
	Held(r, "circle CVars with the ring up")
	r:Prompt("Stand still, hands off: shots of the ring with each setting", nil, 16, nil, true)
	r:Shot("as you are, after your answer: " .. Where())
	local circle = GetCVar("ObjectSelectionCircle")
	if circle == "0" or circle == "1" then
		Together(r, { ObjectSelectionCircle = circle == "1" and "0" or "1" },
			"target circle (ObjectSelectionCircle) the other way, was " .. circle)
	end
	Together(r, { findYourselfModeCircle = "1", findYourselfAnywhere = "1" }, "Self Highlight circle on, anywhere")
	local filters = {}
	for _, cvar in ipairs(CompassNames(r)) do filters[cvar] = "1" end
	if next(filters) then Together(r, filters, "every compass filter 1") end
	Held(r, "circle CVars at the end")
	r:Verdict(answer ~= nil, "answered: " .. tostring(answer) .. " (the shots say which setting is the ring)")
end

-- Step ring of softtargetkbm (gamepad UI off; the user, 2026-12-10: "does
-- this work not in gamepad mode?"). Run q71b7 showed the ring with the
-- gamepad UI on from findYourselfModeCircle + findYourselfAnywhere set
-- together (rule forever.self-highlight.circle-is-gamepad-ring). Hands off:
-- a shot as is, a shot with both on, put back. The shots say if it shows.
local function RingNoPad(r)
	if InCombatLockdown() then return r:Skip("in a fight: this step writes CVars only out of one") end
	r:Log(("input style %s, gamepad UI %s; %s"):format(Style(), tostring(ns.IsGamePadOn and ns.IsGamePadOn()), Where()))
	Held(r, "circle CVars at the start")
	r:Prompt("Stand still, hands off: two shots of the ground under you", nil, 8, nil, true)
	r:Shot("as you are, gamepad UI off: " .. Where())
	Together(r, { findYourselfModeCircle = "1", findYourselfAnywhere = "1" },
		"Self Highlight circle on, anywhere, gamepad UI off")
	Held(r, "circle CVars at the end")
	r:Verdict(GetCVar("findYourselfModeCircle") ~= nil, "Self Highlight CVars there with the gamepad UI off (the shot says if the ring shows)")
end

-- Step arrow, both tests (the user, 2026-12-10: "the arrow pointing where
-- it is is pretty cool. can we try getting that?"). Their first shot: the
-- ring with a notch on its rim, on the side the character faced. In our
-- ring shots (134140, 134654) the character faced away from the camera, so
-- that side of the rim was behind its legs. No Lua option for it (Blizzard
-- CombatOverrides.lua: only Circle / Outline / Icon); the ground art isn't
-- in the interface art export. Circle + Anywhere on (put back at the end,
-- the kit's putBack too); ONE action: turn your character side-on to the
-- camera, then say if you see the arrow; a shot side-on, hands off.
local function Arrow(r)
	if InCombatLockdown() then return r:Skip("in a fight: this step writes CVars only out of one") end
	local pad = ns.IsGamePadOn and ns.IsGamePadOn()
	r:Log(("input style %s, gamepad UI %s; %s"):format(Style(), tostring(pad), Where()))
	Held(r, "circle CVars at the start")
	local was = {}
	for _, cvar in ipairs({ "findYourselfModeCircle", "findYourselfAnywhere" }) do
		was[cvar] = GetCVar(cvar)
		r:Keep("cvar:" .. cvar, was[cvar])
		pcall(SetCVar, cvar, "1")
	end
	r:Log(("Self Highlight circle on: findYourselfModeCircle=%s findYourselfAnywhere=%s"):format(
		tostring(GetCVar("findYourselfModeCircle")), tostring(GetCVar("findYourselfAnywhere"))))
	local _, answer = r:WaitFor("The ring is on under you. Turn your character side-on to the camera, "
		.. "stand still, then say if you see an arrow on the ring", { buttons = { "I see the arrow", "No arrow" } })
	r:Log(("answer: %s; %s"):format(tostring(answer), Where()))
	r:Prompt("Stand still, hands off: a shot of the ring side-on", nil, 4, nil, true)
	r:Shot(("side-on, gamepad UI %s, answer %s: %s"):format(pad and "on" or "off", tostring(answer), Where()))
	for cvar, value in pairs(was) do pcall(SetCVar, cvar, value) end
	Held(r, "circle CVars put back")
	r:Verdict(answer ~= nil, ("answered with the gamepad UI %s: %s"):format(pad and "on" or "off", tostring(answer)))
end

-- Step fight (the user, 2026-12-10: "maybe we could have a range vision tab
-- for self highlight?": Range Vision would turn the game's Self Highlight on
-- while a foe is out of range, mostly in fights). Unknown: can addon code
-- write findYourselfAnywhere in a fight? The SoftTarget ones can't (rule
-- forever.softtarget.cvars-protected-combat; those carry the "secure" flag,
-- findYourself* don't, run q8324's console list). Out of a fight: Circle 1,
-- Anywhere 0 (no ring). ONE action: start a fight. In it: Anywhere 1 (pcall,
-- read back, a shot), then 0 (read back, a shot); the kit counts errors
-- and BLOCKED per step. Put back after.
local function HighlightFight(r)
	if InCombatLockdown() then return r:Skip("already in a fight: it starts out of one") end
	local was = {}
	for _, cvar in ipairs({ "findYourselfModeCircle", "findYourselfAnywhere" }) do
		was[cvar] = GetCVar(cvar)
		r:Keep("cvar:" .. cvar, was[cvar])
	end
	pcall(SetCVar, "findYourselfModeCircle", "1")
	pcall(SetCVar, "findYourselfAnywhere", "0")
	Held(r, "out of a fight, circle picked, anywhere off")
	r:WaitFor("Start a fight: hit a mob once and stay in the fight (don't run off)", { check = function()
		return InCombatLockdown() and "in a fight"
	end })
	for _, step in ipairs({ { "1", "on" }, { "0", "off" } }) do
		local ok, err = pcall(SetCVar, "findYourselfAnywhere", step[1])
		r:Log(("in a fight (lockdown %s): findYourselfAnywhere written %s: %s, reads %s"):format(
			tostring(InCombatLockdown()), step[1], ok and "ok" or ("error " .. tostring(err)),
			tostring(GetCVar("findYourselfAnywhere"))))
		r:Shot(("in a fight, Self Highlight %s from addon code: %s"):format(step[2], Where()))
		r:Verdict(ok and GetCVar("findYourselfAnywhere") == step[1],
			("findYourselfAnywhere %s written in a fight reads %s"):format(step[1], tostring(GetCVar("findYourselfAnywhere"))))
	end
	-- (Put back once the fight is over: a write refused in it would leave
	-- your Self Highlight changed.)
	r:WaitFor("Finish the fight: your Self Highlight goes back after it", {
		check = function() return not InCombatLockdown() and "out of the fight" end })
	for cvar, value in pairs(was) do pcall(SetCVar, cvar, value) end
	Held(r, "put back, out of the fight")
end

-- Step arrowtarget (the user, 2026-12-10: "can we control where the arrow
-- points?"). Runs q0bbe / qb466: the arrow was on the side the character
-- faced; in qb466 the target (a boar) was on that same side, so facing vs
-- target wasn't told apart. Circle + Anywhere on, ONE action: target a mob
-- off to your side, face away from it, say where the arrow points; a shot,
-- hands off; put back.
local function ArrowTarget(r)
	if InCombatLockdown() then return r:Skip("in a fight: this step writes CVars only out of one") end
	local pad = ns.IsGamePadOn and ns.IsGamePadOn()
	r:Log(("input style %s, gamepad UI %s; %s"):format(Style(), tostring(pad), Where()))
	local was = {}
	for _, cvar in ipairs({ "findYourselfModeCircle", "findYourselfAnywhere" }) do
		was[cvar] = GetCVar(cvar)
		r:Keep("cvar:" .. cvar, was[cvar])
		pcall(SetCVar, cvar, "1")
	end
	-- (Run 6, q57a6: the spider was ahead of you, the camera behind: target
	-- and facing one way again, the arrow behind your legs. Now: you face
	-- AWAY from the target, then turn only the camera (left mouse drag, or
	-- the right stick) to see yourself side-on with its nameplate on screen.
	-- The shot shows which side the plate is on: a plate's place can't be
	-- read (memory plate-screen-position: GetCenter errors, restricted).)
	-- (Run 7, qb7dd: no target at the click, nothing checked it first. The
	-- target is asked for on its own now, the step goes on once there is one.)
	r:WaitFor("The ring is on. Target a mob first (click it)", { check = function()
		return UnitExists("target") and not UnitIsUnit("target", "player") and "target"
	end })
	local _, answer = r:WaitFor("Keep your target. 2) Turn your character to face AWAY from it. "
		.. "3) Turn only the camera (left mouse drag or right stick) until you see yourself side-on AND the mob's "
		.. "nameplate. Stand still, then say where the arrow points",
		{ buttons = { "Where I face", "At my target", "Somewhere else" } })
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	r:Log(("answer: %s; %s; target plate %s"):format(tostring(answer), Where(),
		plate and "there (its side: the shot)" or "none"))
	r:Prompt("Stand still, hands off: a shot of the ring and your target", nil, 4, nil, true)
	r:Shot(("arrow with a target off to the side, gamepad UI %s, answer %s: %s"):format(pad and "on" or "off",
		tostring(answer), Where()))
	for cvar, value in pairs(was) do pcall(SetCVar, cvar, value) end
	Held(r, "circle CVars put back")
	r:Verdict(UnitExists("target") and not UnitIsUnit("target", "player"),
		("a target other than you while asked: %s; answer %s"):format(Who("target"), tostring(answer)))
end

local function PutBackCVars(extra)
	local done = {}
	for key, value in pairs(extra) do
		local cvar = type(key) == "string" and key:match("^cvar:(.+)$")
		if cvar and value ~= "<nil>" then
			pcall(SetCVar, cvar, value)
			done[#done + 1] = cvar .. "=" .. tostring(GetCVar(cvar))
		end
	end
	return #done > 0 and table.concat(done, " ") or "no CVars"
end

local FILES = { "Camera/ShoulderCam.lua", "Visions/QuestGlow.lua", "Camera/MultiQuestFix.lua", "Camera/Camera.lua" }
local STEP = { key = "zero", title = "soft targeting written 0, then watched", seconds = WATCH + 3, handsOff = true,
	run = Run }

-- Step held (gamepad UI on, hands off, about 10 s; Tools/gamepad-kit.md): the
-- settings the gamepad UI lays its own values over, held by us, for real.
-- Open till it runs: does the game take our temporary value on
-- SoftTargetIconGameObject (proven only for CameraKeepCharacterCentered, run
-- q223d), does it stay, and does the game's come back? Hide object icons
-- ticked: reads 0, still 0 after 5 s; unticked: 1 again. Then Glow on quest
-- objects' set taken and let go at once: none of the laid-over ones saved or
-- changed. The stored icon value (read by taking the temporary one away a
-- moment; not a setting a fight protects) the same at the end.
local function HeldOver(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local ICON = "SoftTargetIconGameObject"
	-- (Not taken away where the game won't let us put it back.)
	local mayPeek, why = pcall(C_CVar.SetTempCVar, ICON, GetCVar(ICON))
	r:Log("our temporary value " .. (mayPeek and "taken without an error" or ("refused: " .. tostring(why))))
	local function Stored()
		if not mayPeek then return "not read" end
		local temp = GetCVar(ICON)
		C_CVar.RemoveTempCVar(ICON)
		local value = GetCVar(ICON)
		C_CVar.SetTempCVar(ICON, temp)
		return value
	end
	r:Set("hideObjectIcons", false)
	r:Set("questObjectGlow", false)
	r:Set("questVision", true)
	ns.UpdateQuestGlow()
	r:Sleep(1)
	r:Verdict(ns.PadLays(ICON), "ns.PadLays says the gamepad UI lays its own value over " .. ICON)
	local stored = Stored()
	r:Log(("%s: reads %s, stored under it %s"):format(ICON, tostring(GetCVar(ICON)), tostring(stored)))
	r:Set("hideObjectIcons", true)
	ns.UpdateQuestGlow()
	r:Verdict(GetCVar(ICON) == "0", "Hide object icons ticked: reads " .. tostring(GetCVar(ICON)) .. " at once (0 wanted)")
	r:Sleep(5)
	r:Verdict(GetCVar(ICON) == "0", "still " .. tostring(GetCVar(ICON)) .. " 5 s later")
	r:Set("hideObjectIcons", false)
	ns.UpdateQuestGlow()
	r:Verdict(GetCVar(ICON) == "1", "unticked: reads " .. tostring(GetCVar(ICON)) .. " (the gamepad UI's 1 wanted)")
	local set
	for _, each in ipairs(ns.cvarSets) do
		if each.label == "Quest soft targeting" then set = each end
	end
	if set then
		local before, wrong = {}, {}
		for cvar in pairs(set.values) do before[cvar] = GetCVar(cvar) end
		ns.ApplyCVarSet(set, true)
		for cvar in pairs(set.values) do
			if ns.PadLays(cvar) and (ns.db.savedCVars[cvar] ~= nil or GetCVar(cvar) ~= before[cvar]) then
				wrong[#wrong + 1] = cvar
			end
		end
		ns.ApplyCVarSet(set, false)
		for cvar, value in pairs(before) do
			if GetCVar(cvar) ~= value then wrong[#wrong + 1] = cvar .. " after" end
		end
		r:Verdict(#wrong == 0, "the glow's settings taken and let go: " .. (#wrong == 0 and "none of the gamepad UI's touched"
			or table.concat(wrong, ", ")))
	else
		r:Fail("the glow's set wasn't found")
	end
	local now = Stored()
	r:Verdict(now == stored, ("stored %s at the end: %s (was %s)"):format(ICON, tostring(now), tostring(stored)))
end

-- Step lock (gamepad UI off, a quest object near): the glow's lock finds the
-- locked object's plate by its unit in the plates' list. Forever's plates have
-- no namePlateUnitToken (secret probe q6b2f): the unit is on plate.UnitFrame.unit.
-- Visions/QuestGlow.lua's LockedPlate read only the field, so once soft targeting
-- hopped to another object the lock was lost (fixed 2026-12-16, offline
-- Tools/offline/questglowunitof.lua). This is the same read with real plates.
local function LockStep(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Set("questVision", true)
	r:Set("hideObjectIcons", false)
	r:Set("questObjectGlow", true)
	ns.UpdateQuestGlow()
	-- (A wait that ends with no glow says why every 5 s: the run q33db, 2026-12-16, was skipped by hand after
	-- 43 s with nothing logged about why no glow came.)
	local lastWhy, startedAt, dumped, pickedAt = -math.huge, GetTime(), 0, nil
	local got = r:WaitFor("Stand within a few yards of an object your quest needs (a glowing one), facing it", {
		handsOff = true, seconds = 45, check = function()
			ns.UpdateQuestGlow()
			if GetTime() - lastWhy >= 5 then
				lastWhy = GetTime()
				r:Log("waiting: " .. ns.QuestGlowWhy())
				-- (The facts while something IS soft targeted: q7e60's came 12 s on, with the soft target gone, name nil.)
				if dumped < 2 and UnitName("softinteract") ~= nil then
					dumped = dumped + 1
					for _, line in ipairs(ns.QuestGlowFacts()) do r:Log("fact: " .. line) end
				end
			end
			if ns.QuestGlowShown() then return "glowing" end
			-- (12 s from the first soft target, not from the start: q1396 had none for its whole 12 s, 0 plates up,
			-- so nothing was read. Up to 45 s for something to be picked.)
			if UnitName("softinteract") ~= nil then pickedAt = pickedAt or GetTime() end
			if pickedAt then return GetTime() - pickedAt >= 12 and "no glow" end
			return GetTime() - startedAt >= 45 and "nothing picked"
		end })
	if got == "no glow" or got == "nothing picked" then
		for _, line in ipairs(ns.QuestGlowFacts()) do r:Log("fact: " .. line) end
	end
	local soft = UnitGUID("softinteract")
	r:Log(("glow %s; soft target guid %s; plates up %d"):format(tostring(got), tostring(soft),
		#(C_NamePlate.GetNamePlates() or {})))
	if got ~= "glowing" then
		return r:Fail(got == "nothing picked" and "nothing was soft targeted in 45 s: stand facing the object, within a few yards"
			or ("no glow came in 12 s of a soft target (" .. (soft and "set" or "none") .. ")"))
	end
	r:Sleep(1)
	local guid, unit = ns.QuestGlowLockProbe()
	r:Log(("lock guid %s; found by the plates' list as %s"):format(tostring(guid), tostring(unit)))
	r:Verdict(guid ~= nil, "the glow took a lock on the object")
	r:Verdict(unit ~= nil, "the locked object's plate is found by its unit in the plates' list, plate.UnitFrame.unit read")
	local plate = C_NamePlate.GetNamePlateForUnit("softinteract")
	if plate then
		r:Log(("that plate: namePlateUnitToken %s, UnitFrame.unit %s"):format(tostring(plate.namePlateUnitToken),
			tostring(plate.UnitFrame and plate.UnitFrame.unit)))
	end
end

ns.TestKit.Define({
	name = "softtarget",
	key = "softTargetTest",
	title = "Soft target 0 (gamepad UI)",
	about = "soft targeting written 0 with the gamepad UI on: does it stay 0, and who writes it; the ring under you",
	needs = "Out of a fight, anywhere",
	gamepad = true,
	cvars = CVARS,
	consoleWords = { "SoftTarget" },
	files = FILES,
	putBack = PutBackCVars,
	-- (Written out: the queue picks steps by the keys it reads here.)
	steps = {
		{ key = "zero", title = STEP.title, seconds = STEP.seconds, handsOff = true, run = Run },
		{ key = "ring", title = "the gamepad ring under you: shown by you, each circle setting with a shot", run = Ring },
		{ key = "arrow", title = "the ring's arrow, side-on, gamepad UI on", run = Arrow },
		{ key = "held", title = "our held settings under the gamepad UI's own: Hide object icons, the quest glow", seconds = 10,
			handsOff = true, proven = "run q1fb5 (2026-12-12, Forever): 6 PASS, 0 blocked", run = HeldOver },
	},
})

ns.TestKit.Define({
	name = "softtargetkbm",
	key = "softTargetKbmTest",
	title = "Soft target 0 (no gamepad UI)",
	about = "soft targeting written 0 with the gamepad UI off: does it stay 0, and who writes it; the ring under you",
	needs = "Out of a fight, anywhere",
	gamepad = false,
	cvars = CVARS,
	consoleWords = { "SoftTarget" },
	files = FILES,
	putBack = PutBackCVars,
	-- (Written out: the queue picks steps by the keys it reads here.)
	steps = {
		{ key = "zero", title = STEP.title, seconds = STEP.seconds, handsOff = true, run = Run },
		{ key = "ring", title = "the Self Highlight ring under you, gamepad UI off", seconds = 8, handsOff = true,
			run = RingNoPad },
		{ key = "arrow", title = "the ring's arrow, side-on, gamepad UI off", run = Arrow },
		{ key = "arrowtarget", title = "the ring's arrow with a target off to the side, gamepad UI off",
			run = ArrowTarget },
		{ key = "highlightfight", title = "Self Highlight switched on and off from addon code in a fight",
			run = HighlightFight },
		{ key = "lock", title = "the quest glow's lock finds its plate by the frame's unit (a quest object near)",
			seconds = 60, handsOff = true, run = LockStep },
	},
})

-- /cine debug padswitch: our secure macro button switching the gamepad UI.
-- (The user, 2026-12-05: "these tests can turn on the feature?") SetCVar from
-- our code can't (rule forever.gamepad.interface-style-protected, run q6ff9),
-- but /console InputDeviceInterfaceStyle 1 from a click on our button did,
-- 0 blocked, and the UI reloaded by itself (run q66f0); typed in chat too.
-- Now: gamepad = true, so the kit's gate offers that button (off to on, the
-- gate's own click); step 1, the Turn off button (on to off: untested, and
-- does that reload by itself?), 6 s watched for the CVar, the style, every
-- blocked/forbidden event and ConsoleExec / SetCVar calls on it, the pick-up
-- saved first; step 2, the end state. The gate isn't asked again after
-- step 1's reload (the kit's midRun pick-up).
-- NOT put back: the gamepad UI is left off. Ledger: Tools/tests/padswitch.md.
local PAD_CVAR = "InputDeviceInterfaceStyle"
local padSeen, padWatching, padHooked = {}, false, false
local padEvents = CreateFrame("Frame")
padEvents:SetScript("OnEvent", function(_, event, a, b)
	if not padWatching then return end
	if event == "CVAR_UPDATE" and not (type(a) == "string" and a:lower() == PAD_CVAR:lower()) then return end
	padSeen[#padSeen + 1] = ("%.2f %s %s %s"):format(GetTime(), event, tostring(a), tostring(b))
end)
local function PadHook()
	if padHooked then return end
	padHooked = true
	hooksecurefunc("ConsoleExec", function(cmd)
		if padWatching then padSeen[#padSeen + 1] = ("%.2f ConsoleExec(%s)"):format(GetTime(), tostring(cmd)) end
	end)
	hooksecurefunc("SetCVar", function(name, value)
		if padWatching and type(name) == "string" and name:lower() == PAD_CVAR:lower() then
			padSeen[#padSeen + 1] = ("%.2f SetCVar(%s, %s)"):format(GetTime(), name, tostring(value))
		end
	end)
end
local function PadWatch(on)
	padWatching = on
	if on then
		padSeen = {}
		PadHook()
		for _, event in ipairs({ "CVAR_UPDATE", "INPUT_DEVICE_INTERFACE_TRANSITION", "ADDON_ACTION_BLOCKED",
			"ADDON_ACTION_FORBIDDEN", "MACRO_ACTION_BLOCKED", "MACRO_ACTION_FORBIDDEN" }) do
			pcall(padEvents.RegisterEvent, padEvents, event)
		end
	else
		padEvents:UnregisterAllEvents()
	end
end
local function PadState(r, label)
	local v, d, acct, char, locked, secure, ro = C_CVar.GetCVarInfo(PAD_CVAR)
	r:Log(("%s: gamepad UI %s, style %s, %s value %s default %s account %s char %s locked %s secure %s readonly %s"):format(
		label, tostring(ns.TestKit.GamepadUI()), Style(), PAD_CVAR, tostring(v), tostring(d), tostring(acct),
		tostring(char), tostring(locked), tostring(secure), tostring(ro)))
end
local function PadLogSeen(r)
	r:Log(("seen: %d"):format(#padSeen))
	for _, line in ipairs(padSeen) do r:Log("  " .. line) end
end
-- (Waits for the gamepad UI to read want, or 6 s after the click.)
local function PadAwait(r, text, want, opts)
	local doneAt
	opts.check = function()
		if ns.TestKit.GamepadUI() == want then return "switched" end
		if not doneAt and opts.acted() then doneAt = GetTime() end
		return doneAt and GetTime() - doneAt >= 6 and "not switched"
	end
	return r:WaitFor(text, opts)
end

ns.TestKit.Define({
	name = "padswitch",
	key = "padSwitchTest",
	title = "Gamepad UI switched by a click",
	about = "our secure macro button (/console InputDeviceInterfaceStyle) switching the gamepad UI on (the gate) and off",
	needs = "WoW Forever, out of a fight",
	gamepad = true,
	cvars = {},
	consoleWords = { PAD_CVAR },
	files = { "Dev/TestKit.lua" },
	steps = {
		{ key = "off", title = "the Turn off button, clicked", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: secure buttons can't be made then") end
			PadState(r, "before")
			r:SaveResume() -- (switched, the UI may reload by itself)
			local clicked = false
			PadWatch(true)
			local got = PadAwait(r, "Click Turn off the gamepad UI", false, { acted = function() return clicked end,
				buttons = { { kind = "padoff", preClick = function() clicked = true end } } })
			PadWatch(false)
			PadLogSeen(r)
			PadState(r, "after the click")
			r:Verdict(got == "switched", "the Turn off button turned the gamepad UI off with no reload (" .. tostring(got) .. ")")
		end },
		{ key = "result", title = "the gamepad UI at the end", handsOff = true, run = function(r)
			PadState(r, "at the end")
			r:Verdict(not ns.TestKit.GamepadUI(), "the gamepad UI is off at the end (left off: not put back)")
		end },
	},
})
