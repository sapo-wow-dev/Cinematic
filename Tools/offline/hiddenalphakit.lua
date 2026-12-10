-- /cine debug hiddenalpha (Dev/HiddenAlphaTest.lua) run on the stand-in
-- with pretend time, before it goes in game (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/hiddenalphakit.lua [forever|retail] < /dev/null
-- It must reach DONE with no Lua error and put its settings back. The
-- stand-in has no real bars, chat or layout, so its verdicts aren't judged
-- here (Tools/offline/hiddenalpha.lua checks the floor itself); its log is
-- printed with KIT_LOG=1.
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

local before = { hiddenAlpha = ns.db.hiddenAlpha, rowHiddenAlpha = ns.db.rowHiddenAlpha, cineShow = ns.db.cineShow }
Check("a kit test", ns.TestKit.Has("hiddenalpha") ~= nil)
ns.TestKitRun("hiddenalpha")
Advance(120)
local log = CinematicDB.hiddenAlphaTestLog
local lua = Has(log, "Lua error")
Check("no Lua error", lua == nil, lua)
local done = Has(log, "DONE: ")
Check("DONE", done ~= nil and not ns.TestKit.Running(), done or (log and log[#log]))
Check("undo cleared", CinematicDB.hiddenAlphaTestUndo == nil)
Check("settings put back", ns.db.hiddenAlpha == before.hiddenAlpha and ns.db.rowHiddenAlpha == before.rowHiddenAlpha
	and ns.db.cineShow == before.cineShow)
Check("CineMode off after", not cine)
if os.getenv("KIT_LOG") or fails > 0 then
	for _, line in ipairs(log or {}) do print("  log: " .. line) end
end
print(fails == 0 and "ALL PASS" or ("FAILED " .. fails))
-- luacheck: pop
if fails > 0 then os.exit(1) end
