-- /cine debug profilerbox scroll (Dev/ProfilerBoxTest.lua) through the kit on the
-- stand-in game, pretend time and a pretend layout: a page whose height is fitted passes,
-- one that isn't (broken, the bug) fails, so the step can't pass by accident; the
-- settings and the last recording are back after.
--   python -I Tools/offline/run.py Tools/offline/profilerboxscroll.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local now, timers, tickers = 100, {}, {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	debugprofilestop = function() return now * 1000 end
end)
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
if C_AddOns then C_AddOns.GetNumAddOns = function() return 0 end end
GetNumAddOns = function() return 0 end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.TestKit.GamepadUI = function() return false end
for _, entry in ipairs(ns.lazySettingsPages) do entry.Make("profilerboxscroll") end
-- The layout: a 500 view, the page 900 with no recording, each row 18 under that.
local canvas, parts = ns.settingsCanvases.Profiler, ns.profilerPageParts
local content, scroll, broken = canvas.content, canvas.scroll, false
local VIEW, BASE, height, at = 500, 900, 900, 0
local function Shown()
	local n = 0
	for _, row in ipairs(parts.partTable.rows) do if row:IsShown() then n = n + 1 end end
	return n
end
ns.OpenOptions = function() canvas:Show() end
canvas.IsVisible = function() return true end
content.GetEffectiveAlpha = function() return 1 end
content.GetHeight = function() return height end
content.SetHeight = function() end -- (the page's fit, and the step's moment without it: ours below)
content.GetTop = function() return 1000 + at end
content.boxFits[#content.boxFits + 1] = function()
	if not (broken and Shown() > 0) then height = BASE + Shown() * 18 + 16 end
end
scroll.GetHeight = function() return VIEW end
scroll.GetTop, scroll.GetBottom = function() return 1000 end, function() return 1000 - VIEW end
scroll.GetVerticalScrollRange = function() return math.max(0, height - VIEW) end
scroll.SetVerticalScroll = function(_, v) at = v end
local makeRow = parts.partTable.Row
function parts.partTable:Row(i)
	local row = makeRow(self, i)
	row.GetTop = function() return 1000 + at - BASE - (i - 1) * 18 end
	row.GetBottom = function() return 1000 + at - BASE - i * 18 end
	return row
end
-- (The stand-in's Click runs nothing: the record button's own script.)
do
	local function Buttons(frame)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child._scripts and child._scripts.OnClick then
				child.Click = function(self) self._scripts.OnClick(self, "LeftButton") end
			end
			Buttons(child)
		end
	end
	Buttons(canvas)
end
-- (Something to record: a few timed calls each tick.)
local work = {}
for i = 1, 5 do work[i] = ns.Profiled("stand-in work " .. i, function() end) end

local fails = 0
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local function Run(label, isBroken, want)
	broken, at, height = isBroken, 0, BASE
	CinematicDB.profilerBoxTestLog = nil
	local db, mine = ns.GetDB(), { mine = true, sections = {}, lines = {}, total = 1, fps = 60, seconds = 1, frameMs = 16,
		kb = 1, worst = 1, finished = 0, spikes = { [1] = 0, [5] = 0, [16] = 0 } }
	ns.lastProfile = mine
	db.profilerPage, db.profilerNow, db.profilerSeconds = false, false, 120
	ns.HandleSlash("debug profilerbox scroll")
	for _ = 1, 600 do
		now = now + 0.1
		for i = 1, 5 do work[i]() end
		for i = #timers, 1, -1 do
			if timers[i] and timers[i].at <= now then table.remove(timers, i).fn() end
		end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
		local update = canvas._scripts.OnUpdate
		if update then update(canvas, 0.1) end
	end
	local done
	for _, line in ipairs(CinematicDB.profilerBoxTestLog or {}) do
		print("  " .. tostring(line))
		if line:find("DONE: ", 1, true) then done = line end
	end
	Check(done and done:find(want, 1, true), label .. ": " .. tostring(done))
	Check(db.profilerPage == false and db.profilerNow == false and db.profilerSeconds == 120, label .. ": settings back")
	Check(ns.lastProfile == mine and not ns.IsProfiling(), label .. ": the last recording back, none running")
end
Run("the page fitted", false, "8 pass, 0 fail")
Run("the page not fitted (the bug)", true, "6 pass, 2 fail")
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
-- luacheck: pop
