-- Batch 2 of the older tests rewritten onto the test kit (Dev/TestKit.lua),
-- offline:
--   python -I Tools/offline/run.py Tools/offline/kitbatch2.lua [forever|retail] < /dev/null
-- Each command is a kit test, its old start function gone, and a run on the
-- stand-in (pretend time; every wait that needs you skipped with the kit's
-- Skip step) reaches DONE with no Lua error in the test and its own state
-- put back. Driven through ns.TestKitRun (what Slash.lua's kit branch calls)
-- while Slash.lua's old branches are still there; through ns.HandleSlash
-- once they're gone.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now = 100
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local tickers = {}
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
local cvars = {}
GetCVar = function(name) return cvars[name:lower()] or "0" end
SetCVar = function(name, value) cvars[name:lower()] = tostring(value) end
InCombatLockdown = function() return false end
Screenshot = function() end
GetFramerate = function() return 60 end
GetCameraZoom = function() return 8 end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

-- cmd, its old start function, its kit key (<key>Log the old log).
local TESTS = {
	{ "namescale", "NameScaleTest", "nameScale" },
	{ "linecolors", "LineColorProbe", "lineColor" },
	{ "friendplates", "FriendPlatesTest", "friendPlates" },
	{ "pace", "PaceTest", "pace" },
	{ "bufftest", "BuffFadeTest", "buffTest" },
	{ "chattab", "ChatTabTest", "chattabTest" },
	{ "gsedit", "GameSettingsEditTest", "gsEdit" },
	{ "cttest", "CombatTextTest", "combatTextTest" },
	{ "emotefit", "EmoteFitTest", "emoteFit" },
	{ "numbers", "NumberStyleTest", "numbersTest" },
	{ "petplate", "PetPlateTest", "petPlate" },
}

-- A run: started, its waits skipped, till it says DONE (or a minute's pretend
-- time of skipping goes by).
-- (A start makes its log new: still the old one, an old Slash.lua branch took it.)
local function Start(words, key)
	local before = CinematicDB[key .. "Log"]
	if ns.HandleSlash then pcall(ns.HandleSlash, "debug " .. words) end
	if CinematicDB[key .. "Log"] == before then ns.TestKitRun(words) end
end
local function Drive(words, key)
	Start(words, key)
	for _ = 1, 120 do
		Advance(2)
		local run = ns.TestKit.Running()
		if not run then break end
		if run.waiting or run.step then run:SkipStep() end
	end
	return CinematicDB[key .. "Log"]
end

for _, test in ipairs(TESTS) do
	local cmd, fn, key = test[1], test[2], test[3]
	local def = ns.TestKit.Has(cmd)
	Check(cmd .. ": a kit test", def ~= nil)
	Check(cmd .. ": key " .. key, def and def.key == key, def and def.key)
	Check(cmd .. ": ns." .. fn .. " gone", ns[fn] == nil)
	if def then
		-- (emotefit declares gamepad = true: the stand-in in gamepad mode for it.)
		local input = _G.InputUtil
		if cmd == "emotefit" then _G.InputUtil = { IsGamepadUIEnabled = function() return true end } end
		local log = Drive(cmd, key)
		_G.InputUtil = input
		local done = Has(log, "DONE: ")
		Check(cmd .. ": reaches DONE", done ~= nil, Has(log, "STOPPED") or (log and log[#log]))
		Check(cmd .. ": no Lua error in the test", Has(log, "Lua error") == nil, Has(log, "Lua error"))
		Check(cmd .. ": no own put back failed", Has(log, "own put back failed") == nil and Has(log, "own finish failed") == nil,
			Has(log, "put back failed") or Has(log, "finish failed"))
		Check(cmd .. ": undo cleared", CinematicDB[key .. "Undo"] == nil)
		Check(cmd .. ": CineMode as it was (off)", cine == false)
	end
end

-- namescale: a plain run leaves the proven steps and the ruler out; "ruler" runs the ruler alone.
local log = Drive("namescale", "nameScale")
Check("namescale: a plain run, no ruler, no walk 1", Has(log, "step 9 ruler") == nil and Has(log, "step 3 game") == nil
	and Has(log, "step 5 ours") ~= nil)
log = Drive("namescale ruler", "nameScale")
Check("namescale ruler: the ruler alone", Has(log, "step 9 ruler") ~= nil and Has(log, "step 1 setup") == nil)

-- numbers: the plain styles judged without a fight.
log = Drive("numbers 1", "numbersTest")
Check("numbers 1: verdicts per style", Has(log, "plain 22K via") ~= nil, Has(log, "plain"))

-- emotefit: a card per size and set, put back after (the real Emote Vision read again).
local opt = ns.EmoteOpt
Drive("emotefit 1", "emoteFit")
Check("emotefit: Emote Vision's readers put back", ns.EmoteOpt == opt)
-- (The backgrounds' own step: fourteen cards measured, its readers put back.
-- The test declares gamepad = true, so the stand-in in gamepad mode for it; its
-- waits run out, no Skip step. The stand-in has no art, so only the background lines are counted.)
local input = _G.InputUtil
_G.InputUtil = { IsGamepadUIEnabled = function() return true end }
Start("emotefit backs", "emoteFit")
for _ = 1, 240 do
	Advance(1)
	if not ns.TestKit.Running() then break end
end
log = CinematicDB.emoteFitLog
_G.InputUtil = input
local drawn = 0
for _, line in ipairs(log or {}) do
	if line:find(": background ", 1, true) and not line:find("DONE: ", 1, true) and not line:find("verdicts:", 1, true) then drawn = drawn + 1 end
end
Check("emotefit backs: fourteen cards with their backgrounds read", drawn == 14, drawn)
Check("emotefit backs: reaches DONE", Has(log, "DONE: ") ~= nil, log and log[#log])
Check("emotefit backs: no Lua error", Has(log, "Lua error") == nil, Has(log, "Lua error"))
Check("emotefit backs: readers put back", ns.EmoteOpt == opt)

-- bufftest: its buff settings set for the run and put back.
ns.db.buffPeek, ns.db.handleFrames = false, false
log = Drive("bufftest 1", "buffTest")
Check("bufftest: settings set for the run", Has(log, "set buffPeek = true") ~= nil)
Check("bufftest: and put back", ns.db.buffPeek == false and ns.db.handleFrames == false)

-- pace: Show on mouse-over set for the run and put back.
ns.db.mouseover = false
Drive("pace 1", "pace")
Check("pace: mouse-over put back", ns.db.mouseover == false)

-- (Our files loaded clean.)
for _, warning in ipairs(wow.warnings or {}) do
	for _, file in ipairs({ "NameScaleTest", "LineColorProbe", "FriendPlatesTest", "PaceTest", "BuffFadeTest",
		"ChatTabTest", "GameSettingsEditTest", "CombatTextTest", "EmoteFitTest", "NumberStyleTest", "PetPlateTest" }) do
		if tostring(warning):find(file, 1, true) then Check("load: " .. tostring(warning), false) end
	end
end
print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
