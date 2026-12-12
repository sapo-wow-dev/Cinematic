-- /cine debug totemtimers (Dev/TotemTimersTest.lua) run on the stand-in with
-- pretend time and a pretend totem, before it goes in game (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/totemtimerskit.lua [forever|retail] < /dev/null
-- It must ask for a totem, go on once one's down, reach DONE with no Lua error
-- and put its settings back, and (the real fade passes run as it goes) every
-- verdict of its must pass: run qdb43 in game read nil at each, the test's fault.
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

local totem = false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	CreateFrame("Frame", "PlayerFrame", UIParent)
	CreateFrame("Frame", "TotemFrame", PlayerFrame)
	TotemFrame.IsVisible = function() return totem end
	TotemFrame.GetParent = function() return PlayerFrame end
	for _, frame in ipairs({ PlayerFrame, TotemFrame }) do
		frame.CinematicDrift = false -- (the stand-in's answer to any unknown field isn't nil)
		frame.SetIgnoreParentAlpha = function(self, on) self.testIgnore = on and true or false end
		frame.IsIgnoringParentAlpha = function(self) return self.testIgnore or false end
	end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	for _, name in ipairs({ "UnitAffectingCombat", "MouseIsOver", "UnitIsDeadOrGhost", "UnitIsDead", "UnitIsGhost",
		"UnitExists" }) do
		_G[name] = function() return false end
	end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
end)
local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.IsGamePadOn = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
for _, key in ipairs(ns.HANDLE_SWITCHES) do ns.db[key] = true end
ns.db.handleFrames = true
ns.BumpSettings()
ns.BuildManagedList()
local cine = false
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		ns.lastCinematic = cine
		if ns.FramesPassWanted(false) ~= false then ns.UpdateFrames(cine, 0.1) end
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
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

local before = { rowFollow = ns.db.rowFollow, rowHiddenAlpha = ns.db.rowHiddenAlpha, cineShow = ns.db.cineShow }
Check("a kit test", ns.TestKit.Has("totemtimers") ~= nil)
ns.TestKitRun("totemtimers follow ownup owngone back") -- (the leaf step: below)
Advance(20)
Check("waits for a totem", ns.TestKit.Running() and not cine)
totem = true
Advance(120)
local log = CinematicDB.totemTimersTestLog
local lua = Has(log, "Lua error")
Check("no Lua error", lua == nil, lua)
local done = Has(log, "DONE: ")
Check("DONE", done ~= nil and not ns.TestKit.Running(), done or (log and log[#log]))
local judged, wrong = 0, nil
for _, line in ipairs(log or {}) do
	if line:find("  verdict ") then judged = judged + 1 end
	if line:find("  verdict FAIL") then wrong = wrong or line end
end
Check("all nine verdicts judged, none failed", judged == 9 and not wrong, wrong or judged)
Check("undo cleared", CinematicDB.totemTimersTestUndo == nil)
Check("settings put back", ns.db.rowFollow == before.rowFollow and ns.db.rowHiddenAlpha == before.rowHiddenAlpha
	and ns.db.cineShow == before.cineShow)
Check("CineMode off after", not cine)
-- The leaf step (2026-12-12): no layout on the stand-in, so only that it asks
-- twice (no totem, then one), reaches DONE with no Lua error and puts all back.
local look = { ns.db.ufShape, ns.db.ufStyle, ns.db.styleTheme, ns.db.ufOwn_PLAYER }
totem = true
ns.TestKitRun("totemtimers leaf")
Advance(30)
Check("leaf: waits for no totem", ns.TestKit.Running())
totem = false
Advance(30)
Check("leaf: waits for a totem", ns.TestKit.Running())
totem = true
Advance(120)
log = CinematicDB.totemTimersTestLog
lua = Has(log, "Lua error")
Check("leaf: no Lua error", lua == nil, lua)
Check("leaf: DONE", Has(log, "DONE: ") ~= nil and not ns.TestKit.Running(), log and log[#log])
Check("leaf: your look put back", ns.db.ufShape == look[1] and ns.db.ufStyle == look[2] and ns.db.styleTheme == look[3]
	and ns.db.ufOwn_PLAYER == look[4])
Check("leaf: undo cleared", CinematicDB.totemTimersTestUndo == nil)
if os.getenv("KIT_LOG") or fails > 0 then
	for _, line in ipairs(log or {}) do print("  log: " .. line) end
end
print(fails == 0 and "ALL PASS" or ("FAILED " .. fails))
-- luacheck: pop
if fails > 0 then os.exit(1) end
