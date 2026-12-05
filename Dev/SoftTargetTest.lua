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

local FILES = { "Camera/ShoulderCam.lua", "Visions/QuestGlow.lua", "Camera/MultiQuestFix.lua", "Camera/Camera.lua" }
local STEP = { key = "zero", title = "soft targeting written 0, then watched", seconds = WATCH + 3, handsOff = true,
	run = Run }

ns.TestKit.Define({
	name = "softtarget",
	key = "softTargetTest",
	title = "Soft target 0 (gamepad UI)",
	about = "soft targeting written 0 with the gamepad UI on: does it stay 0, and who writes it",
	needs = "Out of a fight, anywhere",
	gamepad = true,
	cvars = CVARS,
	consoleWords = { "SoftTarget" },
	files = FILES,
	steps = { STEP },
})

ns.TestKit.Define({
	name = "softtargetkbm",
	key = "softTargetKbmTest",
	title = "Soft target 0 (no gamepad UI)",
	about = "soft targeting written 0 with the gamepad UI off: does it stay 0, and who writes it",
	needs = "Out of a fight, anywhere",
	gamepad = false,
	cvars = CVARS,
	consoleWords = { "SoftTarget" },
	files = FILES,
	steps = { STEP },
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
