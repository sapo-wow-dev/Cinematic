-- Batch 4 of the older tests on the test kit, offline:
--   python -I Tools/offline/run.py Tools/offline/kitbatch4.lua [forever|retail] < /dev/null
-- Each command a kit test, its old start function gone (the addon test's
-- kept for the addon kit, Dev/AddonKitTest.lua, no longer the command's
-- entry point); the ones that can run on the stand-in run to DONE with no
-- Lua error in the test, the rest start, ask, and stop when typed again with
-- their undo cleared. Driven through ns.TestKitRun (what Slash.lua's kit
-- branch calls) while Slash.lua's old branches are still there.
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

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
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
C_Timer.NewTimer = function(delay, fn)
	local t = { Cancel = function(self) self.cancelled = true end }
	timers[#timers + 1] = { at = now + delay, fn = function() if not t.cancelled then fn(t) end end }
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
InCombatLockdown = function() return false end
Screenshot = function() end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine or nil end

-- name, key, the old start function(s) (gone), the kit log
local TESTS = {
	{ "addontest", "addonTest" },
	{ "favorites", "favoritesTest", "FavoritesTest" },
	{ "hvplates", "healPlates", "HealPlatesTest" },
	{ "hrtest", "hrtestTest", "ThresholdTest" },
	{ "lookdock", "lookDockTest", "LookDockTest" },
	{ "questfocus", "questFocus", "QuestFocusTest" },
	{ "release6", "styleSix", "StyleSixTest" },
	{ "cursortest", "cursortestTest", "CursorReplaceTest", "CursorMethodTest" },
	{ "lowmana", "lowmanaTest", "LowManaTest" },
	{ "screenfx", "screenfxTest", "ScoutScreenEffects" },
	{ "dueltarget", "duelTarget", "DuelTargetTest" },
}
for _, t in ipairs(TESTS) do
	local def = ns.TestKit.Has(t[1])
	Check(t[1] .. ": a kit test, key " .. t[2], def ~= nil and def.key == t[2], def and def.key)
	for i = 3, #t do Check(t[1] .. ": ns." .. t[i] .. " gone", ns[t[i]] == nil) end
end
Check("addontest: ns.AddonTest kept for the addon kit", type(ns.AddonTest) == "function"
	and type(ns.AddonTestRunning) == "function")
Check("addontest: solo and the offline checks' helpers kept", type(ns.SoloAddons) == "function"
	and type(ns.AddonTestKind) == "function" and type(ns.AddonTestRows) == "function")

-- A run: its log, with no Lua error in the test.
local function Run(words, seconds, key)
	ns.TestKitRun(words)
	Advance(seconds or 3)
	return CinematicDB[key .. "Log"]
end
local function Done(name, log, want)
	local done = Has(log, "DONE: ")
	local lua = Has(log, "Lua error")
	Check(name .. ": DONE, no Lua error", done ~= nil and not lua, lua or done or tostring(log and log[#log]))
	if want and done then Check(name .. ": " .. want, done:find(want, 1, true) ~= nil, done) end
	return done
end
-- Started, asked, then typed again: STOPPED, undo cleared.
local function Stops(words, key, asked)
	local name = words:match("^%S+")
	local log = Run(words, 3, key)
	Check(name .. ": asks " .. asked, Has(log, asked) ~= nil, Has(log, "asked:") or Has(log, "Lua error") or tostring(log and log[#log]))
	Check(name .. ": no Lua error", Has(log, "Lua error") == nil, Has(log, "Lua error"))
	ns.TestKitRun(name)
	Advance(1)
	Check(name .. ": typed again, STOPPED", Has(log, "STOPPED: ") ~= nil)
	Check(name .. ": undo cleared", CinematicDB[key .. "Undo"] == nil)
end

-- addontest with no addon: the setup says why, the steps skip, DONE.
local log = Run("addontest", 3, "addonTest")
Done("addontest (no addon)", log, "0 pass, 1 fail, 5 skip")
Check("addontest: the setup's why", Has(log, "FAIL run: /cine debug addontest <Addon>") ~= nil)

-- lowmana: 40 s watched, the verdict step (CineMode never on: FAIL), DONE.
log = Run("lowmana", 45, "lowmanaTest")
Done("lowmana", log, "0 pass, 1 fail")
Check("lowmana: asks for CineMode", Has(log, "asked: Turn CineMode ON") ~= nil)
Check("lowmana: the chain logged", Has(log, "CineMode no | page") ~= nil, Has(log, "error:"))
Check("lowmana: its verdict", Has(log, "FAIL verdict: CineMode was never on") ~= nil)

-- dueltarget step 1: CineMode on, pretend duels on; put back after.
log = Run("dueltarget 1", 3, "duelTarget")
Done("dueltarget 1", log, "1 pass, 0 fail")
Check("dueltarget: CineMode back off", cine == false)
-- Step 2 waits on your target.
Stops("dueltarget 2", "duelTarget", "asked: Target a player with a duel border")

-- release6's plate steps: no plates here, a skip each; the theme put back.
local theme = ns.db.plateTheme
log = Run("release6 forge reel", 20, "styleSix")
Done("release6 forge reel", log, "0 pass, 0 fail, 2 skip")
Check("release6: plate theme put back", ns.db.plateTheme == theme, tostring(ns.db.plateTheme))

-- screenfx shots from the last effect: one screenshot, DONE.
local count = ns.SCREEN_EFFECTS and #ns.SCREEN_EFFECTS or 0
Check("screenfx: the effects' data here", count > 0, count)
if count > 0 then
	log = Run("screenfx 2 from=" .. count, 6, "screenfxTest")
	Done("screenfx 2", log, "1 pass, 0 fail")
	Check("screenfx: the shot logged with its effect", Has(log, "screenshot " .. count .. " of " .. count) ~= nil)
	Stops("screenfx 1 id=133", "screenfxTest", "asked: Look through the effects")
end

-- hrtest step 1 with CineMode on: 4 s to read, 12 s recorded, verdicts.
cine, ns.lastCinematic = true, true
local alpha = ns.db.prAlphaPlayer
log = Run("hrtest 1", 20, "hrtestTest")
Done("hrtest 1", log)
Check("hrtest: settings set through the kit", Has(log, "set prAlphaPlayer = 0.4") ~= nil)
Check("hrtest: put back", ns.db.prAlphaPlayer == alpha, tostring(ns.db.prAlphaPlayer))
cine, ns.lastCinematic = false, nil

-- cursortest: plain runs 1-5 (6-10 skipped), methods 6-10.
Stops("cursortest", "cursortestTest", "asked: Move the mouse over open ground")
Stops("cursortest methods", "cursortestTest", "asked: Move the mouse around over open ground")
log = CinematicDB.cursortestTestLog
Check("cursortest methods: the replace steps skipped", Has(log, "SKIP open%-ground: cursortest methods") ~= nil)

-- The ones that wait on you: they ask, and stop when typed again.
Stops("questfocus", "questFocus", "asked: Kill mobs for a quest")
-- (favorites step 1 alone: the stand-in's star has no real place, so a FAIL)
log = Run("favorites 1", 5, "favoritesTest")
Done("favorites 1", log)
Check("favorites: the star read", Has(log, "verdict %u+ star: star shown") ~= nil)
Stops("hvplates", "healPlates", "asked: Go to the OPEN WORLD")

-- lookdock: every page the stand-in made, a verdict each, DONE.
log = Run("lookdock", 150, "lookDockTest")
Done("lookdock", log)
Check("lookdock: settings put back", ns.db.stylePreviewOut == nil, tostring(ns.db.stylePreviewOut))

if fails > 0 then
	for _, line in ipairs(log or {}) do print("  log: " .. line) end
end
print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
