-- /cine debug framesrest (Dev/FramesRestTest.lua) through the kit on the
-- stand-in game, pretend time, the tick's frames part run by hand: all pass.
--   python -I Tools/offline/run.py Tools/offline/framesresttest.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local now, timers, tickers = 100, {}, {}
local updaters = {}
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitExists = function() return false end
	GetFramerate = function() return 60 end
	MouseIsOver = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	-- (All four the game has, hidden: a blank stand-in answers "forbidden".)
	for _, name in ipairs({ "PossessActionBar", "QuestTimerFrame", "QueueStatusButton" }) do
		local other = CreateFrame("Frame", name, UIParent)
		other.IsShown = function() return false end
		other.IsVisible = other.IsShown
	end
	local frame = CreateFrame("Frame", "DurabilityFrame", UIParent)
	local up = false
	local function Set(to)
		if up == to then return end
		up = to
		local fn = frame:GetScript(to and "OnShow" or "OnHide")
		if fn then fn(frame) end
	end
	frame.IsShown = function() return up end
	frame.IsVisible = frame.IsShown
	frame.Show = function() Set(true) end
	frame.Hide = function() Set(false) end
	frame.SetShown = function(_, to) Set(to and true or false) end
	frame.SetAlpha = function(self, alpha) self.testAlpha = alpha end
	frame.GetAlpha = function(self) return self.testAlpha or 1 end
end)
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local create = CreateFrame
CreateFrame = function(...)
	local frame = create(...)
	updaters[#updaters + 1] = frame
	return frame
end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.MarkChatHolders = function() end
ns.AnyUnitPartHidden = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.TestKit.GamepadUI = function() return false end
for _, key in ipairs(ns.HANDLE_SWITCHES) do ns.db[key] = true end
ns.BumpSettings()
ns.BuildManagedList()
ns.lastCinematic = true
ns.HandleSlash("debug framesrest")
for _ = 1, 400 do
	now = now + 0.1
	for i = #timers, 1, -1 do
		if timers[i].at <= now then table.remove(timers, i).fn() end
	end
	for _, t in ipairs(tickers) do
		if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
	end
	if ns.FramesPassWanted(false) ~= false then ns.UpdateFrames(true, 0.1) end
	for _, frame in ipairs(updaters) do
		local fn = frame:GetScript("OnUpdate")
		if fn then pcall(fn, frame, 0.1) end
	end
end
local done
for _, line in ipairs(CinematicDB.framesRestTestLog or {}) do
	print("  " .. tostring(line))
	if line:find("DONE: ", 1, true) then done = line end
end
print((done and done:find("4 pass, 0 fail, 0 skip", 1, true) and "PASS" or "FAIL") .. " the test runs through: "
	.. tostring(done))
-- luacheck: pop
