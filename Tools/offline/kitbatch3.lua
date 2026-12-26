-- Batch 3 of the older tests moved onto the test kit (Dev/TestKit.lua),
-- offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/kitbatch3.lua [forever|retail] < /dev/null
-- Each command is a kit test, its old start function gone (or, for sweep and
-- apidocs, kept only as the engine other code calls), and a run of each on
-- the stand-in with pretend timers reaches DONE with no Lua error in the
-- test. (Driven through ns.TestKitRun, as Slash.lua's /cine debug does once
-- its old branches for these are gone.) /cine debug selftext has its own
-- check: Tools/offline/selftext.lua; the sweep's engine: Tools/offline/sweep.lua.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "GetTime", function() return now end)
end)
GetTime = function() return now end
local timers, tickers = {}, {}
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
Screenshot = function() end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
InCombatLockdown = function() return false end
GetCameraZoom = function() return 8 end -- (deathtest's camera step writes it: a number, as the game's)
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end

-- The frames whose OnUpdate a test runs (a sweep's driver, a watch).
local drivers = {}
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
		for frame in pairs(drivers) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update then update(frame, 0.1) end
		end
	end
end
local function Log(key) return CinematicDB[key .. "Log"] or {} end
local function Has(key, pattern)
	for _, line in ipairs(Log(key)) do if line:find(pattern) then return line end end
end
-- One kit run to its end: DONE, no Lua error in the test.
local function RunKit(cmd, key, words, seconds, want)
	local started = ns.TestKitRun(cmd .. (words and (" " .. words) or ""))
	Check(cmd .. (words and (" " .. words) or "") .. ": started by the kit", started == true)
	Advance(seconds)
	local done = Has(key, "DONE: ")
	Check(cmd .. ": DONE", done ~= nil, done or ("last: " .. tostring(Log(key)[#Log(key)])))
	local err = Has(key, "verdict FAIL Lua error") -- (the kit's: an error in the test's own code)
	Check(cmd .. ": no Lua error in the test", err == nil, err)
	if want then Check(cmd .. ": " .. want, done and done:find(want, 1, true) ~= nil, done) end
	if not done or err then
		for _, line in ipairs(Log(key)) do print("  log: " .. line) end
	end
	if ns.TestKit.Running() then ns.TestKit.Finish(ns.TestKit.Running(), false) end
	return done
end

-- 1. Each a kit test; the old start functions gone.
local OLD = {
	{ cmd = "sweep", key = "sweep" },
	{ cmd = "selftext", key = "selfText", fn = "SelfTextProbe" },
	{ cmd = "stylerevamp", key = "styleRevamp", fn = "StyleRevampTest" },
	{ cmd = "partyflicker", key = "partyFlickerTest", fn = "PartyFlickerTest" },
	{ cmd = "namestest", key = "namesTest", fn = "NamesTest" },
	{ cmd = "dimname", key = "dimName", fn = "DimNameTest" },
	{ cmd = "plateflicker", key = "plateFlicker", fn = "PlateFlickerTest" },
	{ cmd = "turnlag", key = "turnLag", fn = "TurnLagTest" },
	{ cmd = "deathtest", key = "deathTest", fn = "DeathVisionTest" },
	{ cmd = "apidocs", key = "apiDocsTest" },
	{ cmd = "reloadcover", key = "reloadCover", fn = "ReloadCoverTest" },
	{ cmd = "secreterror", key = "secretErrorTest", fn = "SecretErrorTest" },
}
for _, each in ipairs(OLD) do
	local def = ns.TestKit.Has(each.cmd)
	Check(each.cmd .. " is a kit test, key " .. each.key, def ~= nil and def.key == each.key, def and def.key)
	if each.fn then Check(each.cmd .. ": ns." .. each.fn .. " gone", ns[each.fn] == nil) end
end
Check("sweep: its engine kept (prerelease, offline sweep)", type(ns.SettingsSweep) == "function")
Check("apidocs: its walk kept (Tools/engine/apidocs.py)", type(ns.ApiDocsDump) == "function")

-- 2. Runs on the stand-in.
RunKit("secreterror", "secretErrorTest", nil, 10)
RunKit("reloadcover", "reloadCover", nil, 30)
RunKit("partyflicker", "partyFlickerTest", "1", 10, "0 pass, 0 fail, 1 skip") -- (not in a party: a SKIP)
RunKit("plateflicker", "plateFlicker", nil, 60)
RunKit("turnlag", "turnLag", "1 4", 60)
Check("turnlag: CineMode as it was", cine == false)
RunKit("namestest", "namesTest", "1 4", 60)
RunKit("dimname", "dimName", "1 2", 60)
Check("dimname: opacity put back", ns.db.abAlpha ~= 0.5, tostring(ns.db.abAlpha))
RunKit("stylerevamp", "styleRevamp", "3", 40)
-- (Wiring, the camera, its Test, the page off: 1 3 5 before two steps came in between, 2026-12-26.)
RunKit("deathtest", "deathTest", "1 3 5 7", 90)
Check("deathtest: its settings put back", CinematicDB.deathTestUndo == nil)

-- apidocs: step 1 walks a made-up APIDocumentation, step 3 (after the reload) finds it.
APIDocumentation = { systems = { { Name = "Unit", Functions = { { Name = "UnitPower", Arguments = {}, Returns = {} } } } } }
RunKit("apidocs", "apiDocsTest", "1", 5, "1 pass, 0 fail")
Check("apidocs: the dump saved", CinematicDB.apiDocs and #CinematicDB.apiDocs.lines == 1, CinematicDB.apiDocs
	and CinematicDB.apiDocs.counts)
Check("apidocs: a run's end drops step 3's note", CinematicDB.apiDocsWant == nil)
CinematicDB.apiDocsWant = "dump" -- (as step 1 left it before the Reload click: the same run goes on at login)
RunKit("apidocs", "apiDocsTest", "3", 5, "1 pass, 0 fail")

-- sweep: one small page set, layout only, its driver run each frame.
local setOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...)
	if fn then drivers[frame] = true else drivers[frame] = nil end
	return setOnUpdate(frame, fn, ...)
end
local done = RunKit("sweep", "sweep", "pages death", 120)
ns.SetOnUpdate = setOnUpdate
Check("sweep: a verdict for the whole run", Has("sweep", "verdict PASS sweep: sweep done") ~= nil
	or Has("sweep", "verdict FAIL sweep: sweep done") ~= nil, done)
Check("sweep: the engine's lines in the kit's log", Has("sweep", "^[%d%.]+ start ") ~= nil)
Check("sweep: not running after", not ns.SettingsSweepRunning())

for _, warning in ipairs(wow.warnings) do
	for _, each in ipairs({ "Sweep.lua", "SelfTextProbe", "StyleRevampTest", "PartyFlickerTest", "NamesTest",
		"DimNameTest", "PlateFlickerTest", "TurnLagTest", "DeathVisionTest", "ApiDocsDump", "ReloadCoverTest",
		"SecretErrorTest" }) do
		if warning:find(each, 1, true) then Check("load: " .. warning, false) end
	end
end
print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
