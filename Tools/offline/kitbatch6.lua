-- Batch 6 of the older tests moved onto the test kit (2026-11-29), offline:
--   python -I Tools/offline/run.py Tools/offline/kitbatch6.lua [forever|retail] < /dev/null
-- Each command is a kit test now, its old start function gone (the unit
-- frames' run too: unitmatch, unitmasks, unitauras), and each one that can run
-- on the stand-in reaches DONE with pretend timers and no Lua error in it
-- (its own verdicts may fail here: no spells, no Spoken, no AddOns window).
-- The selftextall and previewwatch runs have their own checks
-- (selftextall.lua, previewwatchon.lua).
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern, 1, true) then return line end
	end
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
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
		for i = #due, 1, -1 do pcall(due[i].fn) end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				pcall(t.fn, t)
			end
		end
	end
end
InCombatLockdown = function() return false end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine; ns.lastCinematic = cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
Screenshot = function() end

-- Every command: a kit test, the old start gone.
local TESTS = {
	{ cmd = "previewmatch", key = "previewMatchTest", old = "PreviewMatch" },
	{ cmd = "unitmatch", key = "unitMatch", old = "PreviewMatchUnits" },
	{ cmd = "unitmasks", key = "unitMasks", old = "PreviewMatchUnits" },
	{ cmd = "unitauras", key = "unitAuras", old = "PreviewMatchUnits" },
	{ cmd = "mythemes", key = "myThemes", old = "MyThemesTest" },
	{ cmd = "selftextall", key = "selfTextAll", old = "SelfTextCatalog" },
	{ cmd = "keysbars", key = "keysBars", old = "KeysBarsTest" },
	{ cmd = "dotnumbers", key = "dotNumbers", old = "DotNumbersTest" },
	{ cmd = "spokentest", key = "spokenTest", old = "SpokenTest" },
	{ cmd = "anytime", key = "anyTime", old = "ReadyAnyTimeTest" },
	{ cmd = "templates", key = "templatesTest", old = "TemplateProbe" },
	{ cmd = "flickertest", key = "flickerTest", old = "FlickerTest" },
	{ cmd = "addonlist", key = "addonList", old = "AddonListAllTest" },
	{ cmd = "ctkeep", key = "combatTextKeep", old = "CombatTextKeepTest" },
	{ cmd = "previewwatch", key = "previewWatchTest", old = "PreviewWatch" },
}
for _, test in ipairs(TESTS) do
	local def = ns.TestKit.Has(test.cmd)
	Check(test.cmd .. ": a kit test, key " .. test.key, def ~= nil and def.key == test.key, def and def.key)
	Check(test.cmd .. ": ns." .. test.old .. " gone", ns[test.old] == nil)
end

-- The ones that run on the stand-in: to DONE, no Lua error. (Words: the
-- steps that need nothing of you, or hands-off ones.)
local RUNS = {
	{ "templates", 10 },
	{ "ctkeep 1 2 3 4 6", 15 }, -- (not step 5, tickreal: it asks for a real click, since bd193fd8)
	{ "dotnumbers", 10 },
	{ "anytime", 10 },
	{ "addonlist", 10 },
	{ "keysbars 1 2 7", 40 },
	{ "spokentest", 75 },
	{ "flickertest 3", 40 },
	{ "previewmatch 5", 10 },
	{ "mythemes 2", 20 },
}
for _, each in ipairs(RUNS) do
	local words, seconds = each[1], each[2]
	local name = words:match("^(%S+)")
	local key = ns.TestKit.Has(name) and ns.TestKit.Has(name).key
	-- (flickertest is about CineMode: it waits for you to turn it on.)
	if name == "flickertest" then Cinematic_ToggleCineMode() end
	local ok, err = pcall(ns.TestKitRun, words)
	Check(words .. ": started", ok, err)
	Advance(seconds)
	local log = key and CinematicDB[key .. "Log"]
	local done = Has(log, "DONE: ")
	Check(words .. ": DONE", done ~= nil, done or (log and log[#log]))
	local lua = Has(log, "Lua error")
	Check(words .. ": no Lua error in it", lua == nil, lua)
	if ns.TestKit.Running() then ns.TestKitRun(name) end -- (still going: stopped)
	Check(words .. ": its undo cleared", CinematicDB[key .. "Undo"] == nil)
	if fails > 0 and not done then
		for _, line in ipairs(log or {}) do print("  log: " .. line) end
	end
end

-- The old words "previewmatch units": says where it went, runs nothing.
-- (The unit frames' run itself: Tools/offline/unitmatch.lua.)
ns.TestKitRun("previewmatch units")
Advance(5)
Check("previewmatch units: points to unitmatch", Has(CinematicDB.previewMatchTestLog, "is /cine debug unitmatch now") ~= nil
	and ns.TestKit.Running() == nil)

print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
