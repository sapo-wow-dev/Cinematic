-- /cine debug selftext check (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selftext.lua < /dev/null
-- The Shoulder Cam text-on-you probe (Dev/SelfTextProbe.lua, a test kit
-- test) on a stand-in of the game's CombatText: the kit starts it, CineMode
-- goes off, each step waits for 4 hits (no time limit) and moves on, its
-- setup is done and put back (pink hook, font object, frame alpha, the CVar),
-- our stand-in text takes the amount, errors are counted per step, the
-- verdicts are the kit's, a step named runs alone, and typed again mid-run it
-- stops with everything put back. (Driven through ns.TestKitRun, as Slash.lua's
-- /cine debug does once its old selftext branch is gone.)
-- luacheck: push ignore 111 112 113 121 122 212 213
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
GetTime = function() return now end
local timers, tickers = {}, {}
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local cvars = { enableFloatingCombatText = "1", floatingCombatTextFloatMode = "1" }
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
C_Console = { GetAllCommands = function()
	return { { command = "enableFloatingCombatText" }, { command = "floatingCombatTextFloatMode" }, { command = "other" } }
end }
-- (A real hooksecurefunc: the stand-in's does nothing.)
hooksecurefunc = function(obj, name, fn)
	if type(obj) == "string" then obj, name, fn = _G, obj, name end
	local old = obj[name]
	obj[name] = function(...)
		local a, b, c, d = old(...)
		fn(...)
		return a, b, c, d
	end
end
Screenshot = function() end
InCombatLockdown = function() return false end
local info = { "COMBO_POINTS", 3 }
C_CombatText = { GetCurrentEventInfo = function() return unpack(info) end, GetActiveUnit = function() return "player" end }
local cine = true
ns.IsCineModeOn = function() return cine end
_G.Cinematic_ToggleCineMode = function() cine = not cine end
local box = ""
ns.PadTestBox = function(text, sub) box = tostring(text) .. " | " .. tostring(sub) end
ns.PadTestBoxHide = function() end
ns.TestPrompt = function() end

-- The game's CombatText: a frame with three texts, its font object.
local ct = CreateFrame("Frame")
local ctAlpha = 1
ct.SetAlpha = function(_, a) ctAlpha = a end
ct.GetAlpha = function() return ctAlpha end
_G.CombatText = ct
local texts = {}
for i = 1, 3 do
	local fs = ct:CreateFontString()
	fs._color = { 1, 1, 1 }
	fs.SetTextColor = function(self, r, g, b) self._color = { r, g, b } end
	fs.GetTextColor = function(self) return unpack(self._color) end
	fs.GetFont = function() return "Fonts\\FRIZQT__.TTF", 25, "" end
	fs.GetFontObject = function() return _G.CombatTextFont end
	texts[i] = fs
end
local font = { file = "Fonts\\FRIZQT__.TTF", size = 25, flags = "" }
_G.CombatTextFont = {
	GetFont = function() return font.file, font.size, font.flags end,
	SetFont = function(_, file, size, flags) font.file, font.size, font.flags = file, size, flags end,
	GetName = function() return "CombatTextFont" end,
}
-- luacheck: pop

local function Tick(seconds)
	for _ = 1, math.floor((seconds or 0.2) / 0.1 + 0.5) do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
-- (A run that turns CineMode off waits 1.5 s before its first step, for your
-- game settings to come back, Dev/TestKit.lua since 48cec31c: passed here.)
do
	local Run = ns.TestKitRun
	ns.TestKitRun = function(...)
		local was, started = cine, Run(...)
		if was and not cine then Tick(1.6) end
		return started
	end
end
local function Log() return CinematicDB.selfTextLog or {} end
local function Has(text)
	for _, line in ipairs(Log()) do if line:find(text, 1, true) then return line end end
end
local function Fire(event, ...) wow.Fire(event, ...) end
local function Hits(n, action)
	for _ = 1, n do
		Fire("UNIT_COMBAT", "player", action or "WOUND", "", 50, 1)
		Tick(0.4)
	end
	Tick(1.6)
end
local function Step(n, of) return box:find(("step %d/%d"):format(n, of or 7), 1, true) ~= nil end

Check("a kit test", ns.TestKit.Has("selftext") ~= nil)
Check("the old command is gone", ns.SelfTextProbe == nil)

-- 1. A whole run.
Check("the kit starts it", ns.TestKitRun("selftext") == true)
Check("CineMode off for the run", cine == false)
Check("start logged", Has("start: Forever") ~= nil)
Check("survey: font object", Has("CombatTextFont table: Fonts\\FRIZQT__.TTF, 25.00") ~= nil)
Check("survey: the CVars", Has("cvar floatingCombatTextFloatMode = 1") ~= nil)
Check("survey: C_CombatText", Has("C_CombatText: GetActiveUnit GetCurrentEventInfo") ~= nil)
Check("step 1 asks for hits", Step(1) and box:find("TAKE HITS", 1, true) ~= nil, box)
Tick(5)
Check("no time limit: still step 1 with no hits", Step(1), box)
Fire("COMBAT_TEXT_UPDATE", "COMBO_POINTS")
Check("event info logged", Has("COMBAT_TEXT_UPDATE COMBO_POINTS | info COMBO_POINTS, 3.00") ~= nil)
Hits(4)
Check("hit logged", Has("UNIT_COMBAT player WOUND  amount 50.00 school 1.00") ~= nil)
Check("texts read at a screenshot", Has("screenshot step 1 watch hit 1: WoWScrnShot_") ~= nil)
Check("verdict 1", Has("verdict PASS watch: 1 watch: no errors") ~= nil)
Check("on to step 2", Step(2), box)
texts[1]:SetTextColor(1, 1, 1)
Check("step 2: the game's color turns pink", texts[1]._color[3] == 1 and texts[1]._color[2] == 0.3,
	table.concat(texts[1]._color, " "))
Hits(4)
Check("verdict 2: recolored", Has("verdict PASS color: 2 color: no errors, 1 recolored") ~= nil)
Check("step 3: font object bigger", font.size == 40 and font.flags == "THICKOUTLINE", font.size .. " " .. font.flags)
texts[1]:SetTextColor(1, 1, 1)
Check("pink hook idle after its step", texts[1]._color[2] == 1)
ns.Log("deverror", "CombatText.lua:364: compare boom")
Hits(4)
Check("verdict 3: error counted", Has("verdict FAIL font: 3 font: ERRORS 1 (first: CombatText.lua:364: compare boom)") ~= nil)
Check("font put back", font.size == 25 and font.flags == "", font.size)
Check("step 4: frame hidden", ctAlpha == 0)
Hits(4)
Check("alpha put back", ctAlpha == 1)
Check("step 5: the game's text off", cvars.enableFloatingCombatText == "0")
Fire("COMBAT_TEXT_UPDATE", "AURA_START")
Hits(4)
Check("verdict 5: events still come", Has("verdict PASS off: 5 off: COMBAT_TEXT_UPDATE still comes") ~= nil)
Check("CVar put back", cvars.enableFloatingCombatText == "1")
Fire("COMBAT_TEXT_UPDATE", "COMBO_POINTS")
Hits(3)
Hits(1, "DODGE")
Check("verdict 6: ours drawn", Has("verdict PASS ours: 6 ours: drew 4 hits, 1 other kinds") ~= nil)
Check("step 7: the game's frame hidden", ctAlpha == 0)
Check("step 7 box", Step(7), box)
-- (The game draws each hit: color, then its words.)
for _ = 1, 4 do
	texts[2]:SetTextColor(1, 0.1, 0.1)
	texts[2]:SetText("-12")
	Fire("UNIT_COMBAT", "player", "WOUND", "", 12, 1)
	Tick(0.4)
end
Tick(1.6)
Check("verdict 7: copied", Has("verdict PASS mirror: 7 mirror: copied 4 of 4 drawn (2 from the words given, 2 read back), 4 colored") ~= nil)
Check("alpha put back after the mirror", ctAlpha == 1)
local done = Has("DONE: ")
Check("DONE: 6 pass, 1 fail", done and done:find("6 pass, 1 fail", 1, true) ~= nil, done)
Check("CineMode put back", cine == true)
Check("nothing errored", not Has("Lua error") and not Has("survey error"))
Check("not running after", ns.TestKit.Running() == nil)

-- 1b. Only the mirror step, named.
ns.TestKitRun("selftext mirror")
Check("named step only", Step(7) and Has("--- step 7 mirror") ~= nil, box)
Check("no other step", not Has("--- step 1 watch"))
texts[3]:SetText("Mana Low")
Hits(4)
done = Has("DONE: ")
Check("one-step run done", done and done:find("1 pass, 0 fail", 1, true) ~= nil
	and Has("verdict PASS mirror: 7 mirror: copied 1 of 1") ~= nil, done)

-- 2. Typed again mid-run (in the hide step): stops, all put back.
ns.TestKitRun("selftext")
Hits(4)
Hits(4)
Hits(4)
Check("mid-run: frame hidden", ctAlpha == 0)
ns.TestKitRun("selftext")
Check("stopped", Has("STOPPED: ") ~= nil, box)
Check("alpha put back after a stop", ctAlpha == 1)
Check("CineMode put back after a stop", cine == true)
Hits(4)
Check("no step after a stop", not Has("--- step 5"))

for _, warning in ipairs(wow.warnings) do
	if warning:find("SelfText", 1, true) then Check("load: " .. warning, false) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
