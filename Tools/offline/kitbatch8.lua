-- Batch 8 of the older tests rewritten onto the test kit (offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/kitbatch8.lua [forever|retail] < /dev/null
-- Each command is a kit test, its key no other test's, and its old start
-- function is gone. The ones that run on the stand-in reach DONE with no Lua
-- error (loose, checks: 0 FAIL; blockedline, favstars: the
-- stand-in has no blocked-line function or layout, so some verdicts
-- FAIL, the run still ends; totemhit: no shaman, each step a SKIP); the ones
-- that need you or the game (a fight, a target, other players, a reload)
-- start their first step and stop cleanly when typed again. Started through /cine debug <cmd> (the kit's own
-- entry where an old Slash.lua branch still takes the command first).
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

-- (A fresh install with Load Quality of Life ticked: a new install starts without it since 2026-12-09,
-- and favstars then asks for a Reload no one here clicks. As check.lua and loadparts.lua.)
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
-- (No menu open: the stub's manager answered a table for an open menu's height, and favstars' "%.0f" of it
-- errored.)
Menu = { GetManager = function() return nil end }
-- (No line lit in the left list either: its name read as the stub.)
SettingsPanel = CreateFrame("Frame", "SettingsPanel")
SettingsPanel.GetCurrentCategory = function() return nil end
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
		for i = #due, 1, -1 do due[i].fn() end
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then
				table.remove(tickers, i)
			elseif t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
InCombatLockdown = function() return false end
Screenshot = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
local Kit = ns.TestKit

-- /cine debug <cmd>: the kit's run, also while an old Slash.lua branch for
-- it is still there (it prints "dev copy only": the kit's entry then).
local function Slash(words)
	local started = false
	local real = Kit.Start
	Kit.Start = function(...) started = true return real(...) end
	ns.HandleSlash("debug " .. words)
	if not started then ns.TestKitRun(words) end
	Kit.Start = real
end

local TESTS = {
	{ cmd = "loose", fn = "LoosePartsSurvey", key = "looseTest" },
	{ cmd = "checks", fn = "ChecksProbe", key = "checksTest" },
	-- (No blocked-line function nor real settings window here: some verdicts FAIL.)
	{ cmd = "blockedline", fn = "BlockedLineTest", key = "blockedLineTest", standIn = true },
	{ cmd = "fightopen", fn = "FightOpenTest", key = "fightOpenTest", asks = true },
	{ cmd = "taintopen", fn = "TaintOpenTest", key = "taintOpenTest", asks = true },
	{ cmd = "rulecheck", fn = "RuleCheckTest", key = "ruleCheck", asks = true },
	{ cmd = "hvicons", fn = "HealIconsCastTest", key = "hvIcons", asks = true },
	{ cmd = "deadmob", fn = "CorpseTest", key = "corpse", asks = true },
	{ cmd = "totemhit", fn = "TotemHitTest", key = "totemHit" }, -- (no shaman here: each step a SKIP; Tools/offline/totemhit.lua runs one)
	{ cmd = "ufdrift", fn = "UnitDriftTest", key = "ufDrift", asks = true },
	-- (No real layout here: each page's look FAILs, the sweep still ends; words: the Chat pages only.)
	{ cmd = "favstars", fn = "FavStarsTest", key = "favStarsTest", words = "chat", standIn = true },
	{ cmd = "euiswing", fn = "EuiSwingTest", key = "euiSwingTest", asks = true },
	{ cmd = "offhold", fn = "OffscreenHoldTest", key = "offHold", asks = true },
	-- (Only for the old welcome window: on Forever and retail, the new one's, it
	-- refuses at its start (r:Require), stopped cleanly; checkup 2026-12-09.)
	{ cmd = "fadedemo", fn = "FadeDemoTest", key = "fadedemoTest", refused = "the old welcome window" },
}

-- Each key its own (WhoseHitTest writes combatTextLog; totemhit doesn't).
local byKey = {}
for _, name in ipairs(Kit.Names()) do
	local key = Kit.Has(name).key
	byKey[key] = byKey[key] or {}
	table.insert(byKey[key], name)
end

for _, t in ipairs(TESTS) do
	local def = Kit.Has(t.cmd)
	Check(t.cmd .. ": a kit test", def ~= nil)
	Check(t.cmd .. ": key " .. t.key .. ", no other test's", def and def.key == t.key and #(byKey[t.key] or {}) == 1,
		def and (def.key .. ": " .. table.concat(byKey[def.key] or {}, ", ")))
	Check(t.cmd .. ": old start ns." .. t.fn .. " gone", ns[t.fn] == nil)
	if def then
		Slash(t.cmd .. (t.words and (" " .. t.words) or ""))
		Advance(t.asks and 3 or 600)
		local log = CinematicDB[t.key .. "Log"]
		local lua = Has(log, "Lua error")
		Check(t.cmd .. ": no Lua error", lua == nil, lua)
		if t.refused then
			local said = Has(log, "needed, not so: " .. t.refused)
			Check(t.cmd .. ": refused at its start (" .. t.refused .. ")", said ~= nil and not Kit.Running(),
				log and log[#log])
		elseif t.asks then
			local asked = Has(log, "%d step 1 ")
			Check(t.cmd .. ": its first step starts", asked ~= nil, log and log[#log])
			Slash(t.cmd) -- (typed again: stops)
			Advance(1)
			Check(t.cmd .. ": stops when typed again", Has(log, "STOPPED: ") ~= nil and not Kit.Running())
		else
			local done = Has(log, "DONE: ")
			Check(t.cmd .. ": DONE", done ~= nil and not Kit.Running(), done or (log and log[#log]))
			if not t.standIn then
				Check(t.cmd .. ": no FAIL", done and done:find(" 0 fail", 1, true) ~= nil, done)
			end
			if done and done:find(" [1-9]%d* fail") and not t.standIn then
				for _, line in ipairs(log) do if line:find("FAIL") then print("  " .. line) end end
			end
		end
		Check(t.cmd .. ": undo cleared", CinematicDB[t.key .. "Undo"] == nil)
		if fails > 0 and os.getenv("KITBATCH_LOG") then
			for _, line in ipairs(log or {}) do print("  log: " .. line) end
		end
	end
end

-- taintopen's ways: steps 2n-1 and 2n, a Reload button on the first.
local plan = Kit.StepPlan("taintopen", "3 4 11 12")
Check("taintopen 3 4 11 12: reload + ours, reload + fight", plan and #plan == 4 and plan[2].key == "ours"
	and plan[4].key == "fight", plan and #plan)
-- A step's key picks it too (a number moves when a step is added before it:
-- run q7d17 2026-12-03 asked perf for 18 and got "turn"); other words left alone.
local perfPlan = Kit.StepPlan("perf", "tickpace")
Check("perf tickpace: that step only, by its key", perfPlan and #perfPlan == 1 and perfPlan[1].key == "tickpace",
	perfPlan and #perfPlan)
local mixed = Kit.StepPlan("taintopen", "ours 11 Bartender4")
Check("taintopen ours 11 Bartender4: the key and the number, the addon word left", mixed and #mixed == 2
	and mixed[1].key == "ours" and mixed[2].number == 11, mixed and #mixed)

for _, warning in ipairs(wow.warnings) do
	if warning:find("Dev/", 1, true) then Check("load: " .. warning, false) end
end
print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
