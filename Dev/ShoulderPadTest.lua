-- /cine debug shoulderpad (gamepad UI on): can an addon let the Shoulder Cam
-- work with Forever's gamepad UI on?
-- Rule forever.gamepad.keeps-centered (padscan, 2026-11-13): with the gamepad
-- UI on, CameraKeepCharacterCentered written 0 reads 1 and none of 105 other
-- settings released it. The game's own code says why: it's a TEMP value, not
-- a lock (Blizzard_Gamepad/Core.lua:45 SetupCVarsForInputMode:
-- C_CVar.SetTempCVar("CameraKeepCharacterCentered", "1"), set again at every
-- load in gamepad mode and on every switch into it, RemoveTempCVar on the
-- way out; the same as soft targeting, rule forever.gamepad.softtarget-temp).
-- A SetCVar writes the value under the temp one, so it never shows. Not
-- tried before: an addon putting its own temp value (way A, SetTempCVar 0),
-- or taking the game's away (way B, RemoveTempCVar, then SetCVar 0).
--   1 temp (hands off): both ways, each read back at once and 1 s later, the
--     dev error / BLOCKED counts after each, 10 s watched for anything that
--     puts the 1 back (every SetCVar / SetTempCVar / RemoveTempCVar on it with
--     its caller, CVAR_UPDATE, INPUT_DEVICE_INTERFACE_TRANSITION), and a shot
--     with the offset written under the game's temp, under way A and way B.
--   2 seen (one Yes/No): the way that read 0 put on again with a 1.5 yd
--     offset: is your character off the middle of the screen now?
--   (1 and 2 proven by q223d; the build, ShoulderCam.lua padHold, way A:)
--   3 built (hands off): the Shoulder Cam on holds it at 0 (ours), the
--     offset written; the game's temp 1 set again (as at a load) is taken
--     back by itself; off gives the game its 1; on again for the reload.
--   4 reload (one click), 5 afterreload: held off again by itself after the
--     login, and one Yes/No: the offset on screen.
--   (Keep the shoulder when selecting yourself, from the gamepad:)
--   6 selfpress: friendly targeting's "you" button (bottom face button) clears
--     your target instead, the offset kept, our target frame of you up; Back
--     puts it away.
--   7 selffight: the same press in a fight: you're never targeted, nothing
--     blocked as the game's bar comes and goes.
-- Shoulder Cam's own writes held (ns.shoulderTestHold) meanwhile. Put back
-- at the end: the game's temp 1, your own stored value under it, the offset.
-- Dev copy only. Ledger: Tools/tests/shoulder-gamepad.md.
local _, ns = ...

local CENTERED, REDUCE, SHOULDER = "CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement",
	"test_cameraOverShoulder"
local OFFSET = "1.5" -- (yards: well off the middle at any zoom, Run 3's numbers)
local WATCH = 10

local seen = {}
local watching, hooked, writing = false, false, false
local start -- (what to put back: the offset, your value under the temp)
local wayFound -- (step 1's way that read 0, for step 2: "A", "B" or nil)

local function Text(value)
	local ok, text = pcall(tostring, value)
	return ok and text or "secret"
end

local function Read() return Text(GetCVar(CENTERED)) end

-- Who called: Cinematic's file:line, the game's UI file, or no Lua (engine).
local function Caller()
	local stack = debugstack(3, 12, 0) or ""
	local first
	for raw in stack:gmatch("[^\n]+") do
		local addon, file, line = raw:match("AddOns[/\\]([^/\\]+)[/\\]([^\"%]]-%.lua)\"?%]?:(%d+)")
		if addon and not file:find("ShoulderPadTest", 1, true) then
			local where = ("%s/%s:%s"):format(addon, file:gsub("\\", "/"), line)
			if addon:find("^Cinematic") then return "Cinematic " .. where end
			first = first or where
		end
	end
	return first and ("game UI " .. first) or "no Lua caller (the engine)"
end

local function Note(how, name, value)
	if not watching or type(name) ~= "string" or name:lower() ~= CENTERED:lower() then return end
	seen[#seen + 1] = ("%.2f %s(%s) by %s; reads %s"):format(GetTime(), how, Text(value),
		writing and "this test" or Caller(), Read())
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, a, b)
	if not watching then return end
	if event == "CVAR_UPDATE" then
		if type(a) == "string" and a:lower() == CENTERED:lower() then
			seen[#seen + 1] = ("%.2f CVAR_UPDATE, reads %s"):format(GetTime(), Read())
		end
	else
		seen[#seen + 1] = ("%.2f INPUT_DEVICE_INTERFACE_TRANSITION new %s old %s"):format(GetTime(), Text(a), Text(b))
	end
end)

local function Hook()
	if hooked then return end
	hooked = true
	hooksecurefunc("SetCVar", function(name, value) pcall(Note, "SetCVar", name, value) end)
	for _, fn in ipairs({ "SetCVar", "SetTempCVar", "RemoveTempCVar" }) do
		if C_CVar[fn] then
			hooksecurefunc(C_CVar, fn, function(name, value) pcall(Note, "C_CVar." .. fn, name, value) end)
		end
	end
end

local function Watch(on)
	watching = on
	if on then
		events:RegisterEvent("CVAR_UPDATE")
		events:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
	else
		events:UnregisterAllEvents()
	end
end

-- A call of the test's own (its hook line says "this test").
local function Call(fn, ...)
	writing = true
	local ok, err = pcall(fn, ...)
	writing = false
	return ok, err
end

local function Style()
	local ok, style = pcall(function() return _G.C_InputInterfaceStyle.GetCurrentStyle() end)
	return ok and Text(style) or "?"
end

-- (Every dev error and BLOCKED line so far, summed: grows = this call made one.)
local function Counts()
	local total = 0
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do total = total + (entry.count or 1) end
	return ("%d dev error/blocked line(s) so far"):format(total)
end

-- The game's experimental camera warning kept quiet, as ShoulderCam.lua's
-- QuietWarning does (it would sit over the shots).
local function Quiet()
	local game = _G.GameEvent
	if game and game.UnregisterInternalEvent then
		pcall(game.UnregisterInternalEvent, "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED")
	end
	pcall(UIParent.UnregisterEvent, UIParent, "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED")
end

-- The game's state again: its temp 1 over your own value.
-- (A game that refuses addon temps leaves your own value showing till the
-- next /reload, when the game's own load sets its temp again.)
local function GameState()
	if start and start.stored ~= nil then Call(SetCVar, CENTERED, start.stored) end
	if Style() == "1" then
		local ok, err = Call(C_CVar.SetTempCVar, CENTERED, "1")
		if not ok then return "the game's temp 1 refused (" .. Text(err) .. "): a /reload sets it again" end
	end
	return "the game's temp 1 back"
end

local function Way(r, name, apply)
	local ok, err = Call(apply)
	local now = Read()
	r:Log(("%s: %s; reads %s at once (%s)"):format(name, ok and "called" or ("ERROR " .. Text(err)), now, Counts()))
	r:Sleep(1)
	local later = Read()
	r:Log(("%s: reads %s 1 s later"):format(name, later))
	return ok and now == "0" and later == "0"
end

local function Fields(r, label)
	r:Fields(label, {
		style = Style,
		padUI = function() return ns.IsGamePadOn and ns.IsGamePadOn() end,
		centered = Read,
		default = function() return C_CVar.GetCVarDefault(CENTERED) end,
		info = function()
			local v, d, acct, char, locked, secure, ro = C_CVar.GetCVarInfo(CENTERED)
			return ("value %s default %s account %s char %s locked %s secure %s readonly %s"):format(Text(v),
				Text(d), Text(acct), Text(char), Text(locked), Text(secure), Text(ro))
		end,
		reduce = function() return GetCVar(REDUCE) end,
		offset = function() return GetCVar(SHOULDER) end,
		zoom = function() return GetCameraZoom() end,
	})
end

local function StepTemp(r)
	if InCombatLockdown() then return r:Skip("in a fight: out of one, please (Requeue)") end
	if Style() ~= "1" then return r:Skip("the gamepad UI isn't on (input style " .. Style() .. ")") end
	Hook()
	ns.shoulderTestHold = true
	Quiet()
	start = start or { offset = GetCVar(SHOULDER) }
	Fields(r, "at the start")
	-- (The offset written under the game's temp: the rule says it can't show.
	-- No SetCVar 0 here, padscan's: it would write over your own stored value
	-- before way B reads it to put back.)
	Call(SetCVar, SHOULDER, OFFSET)
	r:Shot("game's temp 1, offset " .. OFFSET)

	seen = {}
	Watch(true)
	-- Way A: our own temp value over the game's.
	local a = Way(r, "way A SetTempCVar 0", function() C_CVar.SetTempCVar(CENTERED, "0") end)
	r:Verdict(a, "way A: SetTempCVar(" .. CENTERED .. ", 0) reads 0")
	if a then
		r:Shot("way A, offset " .. OFFSET)
		r:Sleep(WATCH)
		r:Log(("way A: reads %s after %d s hands off"):format(Read(), WATCH))
		r:Verdict(Read() == "0", ("way A: still 0 after %d s"):format(WATCH))
	end
	Call(C_CVar.SetTempCVar, CENTERED, "1")
	r:Log(("the game's temp 1 back: reads %s"):format(Read()))

	-- Way B: the game's temp taken away, then your stored value shows.
	local okRemove, errRemove = Call(C_CVar.RemoveTempCVar, CENTERED)
	start.stored = start.stored or Read()
	r:Log(("way B RemoveTempCVar: %s; your stored value under it reads %s (%s)"):format(okRemove and "called"
		or ("ERROR " .. Text(errRemove)), start.stored, Counts()))
	local b = okRemove and Way(r, "way B SetCVar 0 after the remove", function() SetCVar(CENTERED, "0") end)
	r:Verdict(b, "way B: RemoveTempCVar then SetCVar 0 reads 0")
	if b then r:Shot("way B, offset " .. OFFSET) end
	r:Log(("put back: your %s, %s; reads %s"):format(Text(start.stored), GameState(), Read()))
	Watch(false)
	r:Log(("watched %d line(s):"):format(#seen))
	for _, line in ipairs(seen) do r:Log("  " .. line) end
	wayFound = a and "A" or b and "B" or nil
	Fields(r, "after step 1")
end

local function StepSeen(r)
	if InCombatLockdown() then return r:Skip("in a fight: out of one, please (Requeue)") end
	if Style() ~= "1" then return r:Skip("the gamepad UI isn't on") end
	local way = wayFound
	if not way then return r:Skip("neither way read 0 in step 1 (or step 1 didn't run): nothing to look at") end
	ns.shoulderTestHold = true
	Quiet()
	start = start or { offset = GetCVar(SHOULDER) }
	Call(SetCVar, SHOULDER, OFFSET)
	if way == "A" then
		Call(C_CVar.SetTempCVar, CENTERED, "0")
	else
		Call(C_CVar.RemoveTempCVar, CENTERED)
		start.stored = start.stored or Read()
		Call(SetCVar, CENTERED, "0")
	end
	r:Log(("way %s on, offset %s: reads %s"):format(way, GetCVar(SHOULDER), Read()))
	r:Sleep(1)
	r:Shot("way " .. way .. ", the question")
	local _, answer = r:WaitFor("Look at your character: off to one side of the screen's middle, not centered?",
		{ buttons = { "Yes, off to a side", "No, in the middle", "Can't tell" } })
	r:Log("you said: " .. Text(answer))
	r:Verdict(answer == "Yes, off to a side", ("way %s: the offset shows on screen"):format(way))
	r:Log(("put back: %s; reads %s"):format(GameState(), Read()))
end

-- The build (ShoulderCam.lua padHold, way A): the Shoulder Cam itself holds
-- the game's centering off with the gamepad UI on, and gives it back off.
local function Settle(r, want, seconds)
	r:WaitFor(nil, { handsOff = true, seconds = seconds,
		check = function() return Read() == want or GetTime() - r.stepStart > seconds end })
end

-- (CineMode's off for a test: the Shoulder Cam allowed outside it too, Core.lua
-- OutsideBlocked, or it stays off. And Enable Cameras on, its page's switch:
-- only the Shoulder Cam and the Skyriding Cam are under it.)
local function ShoulderOn(r)
	r:Set("cameraModes", true)
	r:Set("outsideCineCameras", true)
	r:Set("outsideCineShoulder", true)
	r:Set("shoulderCamNoticed", true)
	r:Set("shoulderCam", true)
	ns.ApplyShoulderCam()
end

local function StepBuilt(r)
	if InCombatLockdown() then return r:Skip("in a fight: out of one, please (Requeue)") end
	if Style() ~= "1" then return r:Skip("the gamepad UI isn't on") end
	ns.shoulderTestHold = nil
	r.stepStart = GetTime()
	ShoulderOn(r)
	Settle(r, "0", 3)
	r:Sleep(1.5) -- (the offset's ease in, BLEND_TIME 0.9 s)
	Fields(r, "Shoulder Cam on")
	r:Verdict(Read() == "0" and ns.ShoulderPadHeld and ns.ShoulderPadHeld(), "on: centering reads 0, ours held")
	r:Verdict((tonumber(GetCVar(SHOULDER)) or 0) ~= 0, "on: the offset written (" .. Text(GetCVar(SHOULDER)) .. ")")
	r:Shot("Shoulder Cam on, gamepad UI")
	-- (The game setting its temp 1 again, as at a load or a switch into the
	-- gamepad UI: ours back over it by itself, CVAR_UPDATE's wake.)
	r.stepStart = GetTime()
	Call(C_CVar.SetTempCVar, CENTERED, "1")
	r:Log(("the game's temp 1 set again (as at a load): reads %s"):format(Read()))
	Settle(r, "0", 3)
	r:Verdict(Read() == "0", ("ours back over it in %.1f s"):format(GetTime() - r.stepStart))
	-- Off: the game's own again.
	r:Set("shoulderCam", false)
	ns.ApplyShoulderCam()
	r:Log(("Shoulder Cam off: reads %s, held %s, offset %s"):format(Read(), Text(ns.ShoulderPadHeld()),
		Text(GetCVar(SHOULDER))))
	r:Verdict(Read() == "1" and not ns.ShoulderPadHeld(), "off: the game's temp 1 back")
	if not r:Proven("q223d step 2: offset seen off the middle with centering 0") then
		r:Log("(the offset on screen: step 2 asks)")
	end
	ShoulderOn(r) -- (on again for the reload)
	r:Log(("on again for the reload: reads %s"):format(Read()))
end

local function StepReload(r)
	r:WaitFor("Click Reload: after the login the Shoulder Cam must hold the centering off again by itself.",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

local function StepAfterReload(r)
	if Style() ~= "1" then return r:Skip("the gamepad UI isn't on") end
	ns.shoulderTestHold = nil
	r.stepStart = GetTime()
	r:Log(("after the login: reads %s, Shoulder Cam setting %s"):format(Read(), Text(ns.db.shoulderCam)))
	Settle(r, "0", 5)
	Fields(r, "after the login")
	r:Verdict(Read() == "0" and ns.ShoulderPadHeld(), ("after a reload: centering 0, ours held (%.1f s in)")
		:format(GetTime() - r.stepStart))
	r:Sleep(1)
	r:Shot("after the reload, Shoulder Cam on")
	local _, answer = r:WaitFor("Look at your character: off to one side of the screen's middle, not centered?",
		{ buttons = { "Yes, off to a side", "No, in the middle", "Can't tell" } })
	r:Log("you said: " .. Text(answer))
	r:Verdict(answer == "Yes, off to a side", "the Shoulder Cam's offset shows with the gamepad UI on")
end

-- Every press of the gamepad's "you" button, down only: your target before
-- and after it (PreClick, PostClick: the game's own action runs between).
local press = { count = 0, fights = 0, selfs = 0, hooked = {} }
local function Targeted()
	if not UnitExists("target") then return "none" end
	return ns.Flag(UnitIsUnit("target", "player")) and "you" or "someone"
end
local function HookPress(r, button)
	press.r = r
	if press.hooked[button] then return end
	press.hooked[button] = true
	button:HookScript("PreClick", function(_, _, down) if down then press.before = Targeted() end end)
	button:HookScript("PostClick", function(self, mouse, down)
		if not down then return end
		local after = Targeted()
		press.count = press.count + 1
		if InCombatLockdown() then press.fights = press.fights + 1 end
		if after == "you" then press.selfs = press.selfs + 1 end
		if press.r then
			press.r:Log(("press %d (%s): target %s -> %s, in a fight %s, the button's unit %s"):format(press.count, Text(mouse),
				Text(press.before), after, Text(InCombatLockdown()), Text(self:GetAttribute("unit"))))
		end
	end)
end

-- (The shoulder button, not the trigger: "which trigger?", the user, q5107.
-- The game's GamepadSwapTargetModifiers swaps LB and RB.)
local FACE = ("hold %s (the green crosshair: your portrait shows), press the bottom face button (A on the bar), let go"):format(
	GetCVar("GamepadSwapTargetModifiers") == "1" and "RB, the right shoulder button" or "LB, the left shoulder button")

-- (The option on, with every place and camera that'd pause it allowed; the
-- button covered, or why not.)
local function SelfOn(r)
	if Style() ~= "1" then r:Skip("the gamepad UI isn't on") return nil end
	ns.shoulderTestHold = nil
	ShoulderOn(r)
	r:Set("shoulderCamFakeSelf", true)
	r:Set("shoulderCamAlways", true)
	for _, key in ipairs({ "shoulderCamAllowVista", "shoulderCamAllowCozy", "shoulderCamAllowAFK" }) do r:Set(key, true) end
	ns.ApplyShoulderCam()
	local from = GetTime()
	r:WaitFor(nil, { handsOff = true, check = function()
		return ns.ShoulderSelfPadButton() ~= nil or GetTime() - from > 6
	end })
	local state = ns.ShoulderFakeSelfState()
	local button = ns.ShoulderSelfPadButton()
	r:Log(("the option %s (%s); the gamepad's button %s, type %s, unit %s, after %.1f s"):format(state.want and "on" or "NOT on",
		Text(state.why), button and Text(button:GetName()) or "not covered", Text(button and button:GetAttribute("type")),
		Text(button and button:GetAttribute("unit")), GetTime() - from))
	r:Verdict(button ~= nil and button:GetAttribute("unit") == "none", "the gamepad's button for yourself is covered")
	if button then HookPress(r, button) end
	return button
end

local function StepSelfPress(r)
	if InCombatLockdown() then return r:Skip("in a fight: out of one, please (Requeue)") end
	if not SelfOn(r) then return end
	r:Sleep(1.5) -- (the offset's ease in, BLEND_TIME 0.9 s)
	local from, selfs = press.count, press.selfs
	r:WaitFor("Select yourself: " .. FACE, { check = function() return press.count > from end })
	r:Sleep(1.5) -- (the game's own ease to the middle, ~0.5 s, would be over)
	r:Verdict(press.selfs == selfs and Targeted() ~= "you", "the press didn't target you")
	r:Verdict((tonumber(GetCVar(SHOULDER)) or 0) ~= 0 and Read() == "0",
		("the shoulder kept: offset %s, centering %s"):format(Text(GetCVar(SHOULDER)), Read()))
	local up = ns.ShoulderSelfTargetUp()
	r:Verdict(up, "our target frame of you is up")
	r:Shot("after selecting yourself from the gamepad")
	if not up then return end
	r:WaitFor("Press Back (the right face button, the red X on the bar)",
		{ check = function() return not ns.ShoulderSelfTargetUp() end })
	r:Pass("our target frame of you put away (the main log says by what)")
end

local function StepSelfFight(r)
	if not SelfOn(r) then return end
	local from, selfs = press.fights, press.selfs
	r:WaitFor("Attack an easy mob. IN THE FIGHT, " .. FACE, { check = function() return press.fights > from end })
	r:Sleep(3) -- (the game's bar put away in the fight: a blocked line would come now)
	r:Verdict(press.selfs == selfs, "in the fight the press didn't target you")
	r:Log(("after it: target %s, our target frame of you %s, offset %s"):format(Targeted(),
		ns.ShoulderSelfTargetUp() and "up" or "away", Text(GetCVar(SHOULDER))))
end

if not ns.TestKit then return end
ns.TestKit.Define({
	name = "shoulderpad", key = "shoulderPadTest", title = "Shoulder Cam with the gamepad UI",
	about = "the gamepad UI's temp Keep Character Centered: an addon's own temp 0 (A) or the temp taken away (B); does the offset show",
	needs = "outdoors on foot near an easy mob, out of a fight, nothing targeted, the camera zoomed out a bit",
	gamepad = true,
	settings = { "shoulderCam", "shoulderCamNoticed", "cameraModes", "outsideCineCameras", "outsideCineShoulder",
		"shoulderCamFakeSelf", "shoulderCamAlways", "shoulderCamAllowVista", "shoulderCamAllowCozy", "shoulderCamAllowAFK" },
	files = { "Camera/ShoulderCam.lua" },
	cvars = { CENTERED, REDUCE, SHOULDER, "cameraFov" },
	consoleWords = { "Centered" },
	context = function()
		return ("input style %s, gamepad UI %s, Shoulder Cam setting %s"):format(Style(),
			Text(ns.IsGamePadOn and ns.IsGamePadOn()), Text(ns.db and ns.db.shoulderCam))
	end,
	putBack = function()
		local said = GameState()
		if start then Call(SetCVar, SHOULDER, start.offset) end
		start, wayFound = nil, nil
		Watch(false)
		ns.shoulderTestHold = nil
		if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
		return ("%s, your value under it, the offset back, Shoulder Cam applied again (reads %s)"):format(said, Read())
	end,
	steps = {
		{ key = "temp", title = "the game's temp centering: our temp 0 (A), or it taken away (B)", handsOff = true,
			seconds = WATCH + 12, run = StepTemp,
			proven = "q223d (2026-12-10): way A and way B read 0, held 10 s, 0 errors/blocked" },
		{ key = "seen", title = "the way that read 0, with an offset: off the middle?", run = StepSeen,
			proven = "q223d (2026-12-10): way A, you said off to a side; shots ~200 px left" },
		{ key = "built", title = "the Shoulder Cam on: centering held off, the game's 1 again taken back, off gives it back",
			handsOff = true, seconds = 12, run = StepBuilt,
			proven = "q8703 (2026-12-10): on 0 + offset 1.51, retaken in 0.2 s, off gives 1 back" },
		{ key = "reload", title = "a reload with the Shoulder Cam on", run = StepReload,
			proven = "q8703 (2026-12-10)" },
		{ key = "afterreload", title = "after the login: held off again by itself, the offset on screen",
			run = StepAfterReload, proven = "q8703 (2026-12-10): 0 at 0.2 s, offset 1.85, you said off to a side" },
		{ key = "selfpress", title = "selecting yourself from the gamepad keeps the shoulder", run = StepSelfPress,
			proven = "q5107 (2026-12-13): never targeted, offset 0.92 kept, our target frame of you up, Back put it away" },
		{ key = "selffight", title = "the same press in a fight", run = StepSelfFight,
			proven = "q5107 (2026-12-13): target someone -> none in the fight, 0 blocked" },
	},
})
