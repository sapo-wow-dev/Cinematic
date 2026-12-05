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
