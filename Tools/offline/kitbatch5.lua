-- Batch 5 of the older tests moved onto the test kit, offline:
--   python -I Tools/offline/run.py Tools/offline/kitbatch5.lua [forever|retail] < /dev/null
-- Each command is a kit test, its old start function gone, and each run on
-- the stand-in game with pretend time (every wait skipped, as Skip step
-- does) reaches DONE with no Lua error and its put back said.
-- (Run through ns.TestKitRun: Slash.lua's old branches for these go at the
-- end of the move; till then they catch /cine debug <cmd> first.)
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
-- (Edit Mode with no layouts of anyone's, where the stand-in has it.)
if C_EditMode then
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
end
Screenshot = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

-- (noRun: the stand-in's stub frames answer any method, so the welcome
-- window's shelf row and EllesmereUI's cast bar "exist" with nothing real in
-- them: those two are checked as kit tests only.)
local TESTS = {
	{ cmd = "shelf", old = "ShelfTest", key = "shelfTest", noRun = true },
	-- (noGate: it stops at the start without EllesmereUI, which the stand-in hasn't got; its own steps are what's run here.)
	{ cmd = "euicd", old = "EuiCooldownTest", key = "euiCdTest", noGate = true },
	{ cmd = "euicd", args = "bars", old = "EuiCooldownTest", key = "euiCdTest", noGate = true },
	{ cmd = "npcnames", old = "NpcNamesTest", key = "npcNames" },
	-- (Name Style on vs off, 2026-12-06: Style loaded, both states read.)
	{ cmd = "npcnames", args = "namestyleload namestyle", old = "NpcNamesTest", key = "npcNames" },
	{ cmd = "platecost", old = "PlateCostTest", key = "plateCost" },
	{ cmd = "gradtest", old = "GradientTest", key = "gradientTest" },
	{ cmd = "offscreen", old = "OffscreenProbe", key = "offscreenProbe" },
	{ cmd = "euicast", old = "EuiCastTest", key = "euiCastTest", noRun = true },
	{ cmd = "chatreveal", old = "ChatRevealTest", key = "chatRevealTest" },
	{ cmd = "themeart", old = "ThemeArtTest", key = "themeArt" },
	{ cmd = "resettest", old = "ResetTest", key = "resetTest" },
	{ cmd = "resettest", args = "logout", old = "ResetTest", key = "resetTest" },
	{ cmd = "selftextstyle", old = "SelfTextStyleTest", key = "selfTextStyle" },
	{ cmd = "whosehit", old = "WhoseHitTest", key = "whoseHit" },
}

local keys = {}
for _, t in ipairs(TESTS) do
	local def = ns.TestKit.Has(t.cmd)
	if not t.args then
		Check(t.cmd .. ": a kit test", def ~= nil)
		Check(t.cmd .. ": its key " .. t.key, def and def.key == t.key, def and def.key)
		Check(t.cmd .. ": the old start function gone", ns[t.old] == nil)
		-- (Dev/TestKitWrap.lua's OLD list loses these at the end of the move:
		-- said, not failed, till then.)
		for _, entry in ipairs(ns.TestKitOld or {}) do
			if entry.cmd == t.cmd then print("NOTE " .. t.cmd .. ": still on TestKitWrap.lua's OLD list") end
		end
	end
	if def and t.noRun then keys[def.key] = (keys[def.key] or 0) + 1 end
	if def and not t.noRun then
		keys[def.key] = (keys[def.key] or 0) + 1
		if t.noGate then def.addons = nil end
		ns.TestKitRun(t.cmd .. (t.args and (" " .. t.args) or ""))
		for _ = 1, 400 do
			Advance(2)
			local run = ns.TestKit.Running()
			if not run or run.stopped then break end
			if run.waiting then run:SkipStep() end
		end
		local log = CinematicDB[t.key .. "Log"]
		local label = t.cmd .. (t.args and (" " .. t.args) or "")
		local done = Has(log, "DONE: ")
		Check(label .. ": DONE", done ~= nil, done)
		local err = Has(log, "Lua error")
		Check(label .. ": no Lua error", err == nil, err)
		local back = Has(log, "put back: ")
		Check(label .. ": put back", back ~= nil and not back:find("failed", 1, true), back)
		if err or not done then
			for _, line in ipairs(log or {}) do print("  log: " .. line) end
		end
	end
end
-- (Keys of their own: none shared with another kit test.)
local all = {}
for _, name in ipairs(ns.TestKit.Names()) do
	local key = ns.TestKit.Has(name).key
	all[key] = (all[key] or 0) + 1
end
for key in pairs(keys) do Check(key .. ": no other test has it", all[key] == 1, all[key]) end

print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
