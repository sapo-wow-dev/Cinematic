-- Dev/FlareUIHealthClickTest.lua's fight step through the test kit (offline):
--   python -I Tools/offline/run.py Tools/offline/flareclickrun.lua < /dev/null
-- A stand-in FlareUI bar and button, pretend time and clicks: the step ends by
-- itself with a right-click, and when the fight ends without one.
-- luacheck: ignore 111 112 121 122 (it stands in for the game and FlareUI)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local now, timers, tickers = 100, {}, {}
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
		for i = #timers, 1, -1 do
			if timers[i] and timers[i].at <= now then table.remove(timers, i).fn() end
		end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
end
local fight = false
InCombatLockdown = function() return fight end
Screenshot = function() end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
ns.AddonUp = function() return true end
ns.IsCineModeOn = function() return true end
Cinematic_ToggleCineMode = function() end
local function Frame(rect)
	return {
		IsVisible = function() return true end, IsShown = function() return true end,
		IsMouseOver = function() return true end, GetRect = function() return unpack(rect) end,
		GetEffectiveScale = function() return 1 end, GetEffectiveAlpha = function() return 1 end,
		GetDebugName = function() return "FlareUI_ResourceHealthClick" end,
	}
end
local bar, button = Frame({ 1, 2, 3, 4 }), Frame({ 1, 2, 3, 4 })
FlareUI_Resource_health, FlareUI_ResourceHealthClick = bar, button
FlareUI = { Visibility = { GetShow = function() return "combat" end } }
ns.MouseFocus = function() return button end
ns.managed = ns.managed or {}
table.insert(ns.managed, { frame = bar })
ns.IsEntryHovered = function() return true end

local function Has(pattern)
	for _, line in ipairs(CinematicDB.flareClickTestLog or {}) do
		if line:find(pattern) then return line end
	end
end
local function Run(click, setup)
	CinematicDB.flareClickTestLog, fight = nil, false
	ns.HandleSlash("debug flareclick " .. (setup and "1 3" or "3"))
	Advance(3)
	fight = true
	wow.Fire("PLAYER_REGEN_DISABLED")
	Advance(3)
	if click then wow.Fire("GLOBAL_MOUSE_DOWN", "RightButton") Advance(4) end
	fight = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	Advance(8)
	if not click then
		-- (No click: still waiting, until "Can't do it" or Skip.)
		Check("fight ends with no click: the step waits on", Has("step fight end") == nil)
		ns.HandleSlash("debug flareclick")
		Advance(3)
	end
	for _, line in ipairs(CinematicDB.flareClickTestLog or {}) do
		if line:find("verdict") or line:find("error") or line:find("DONE") then print("   " .. line) end
	end
end

Run(true)
Check("with a right-click: 4 passes, done", Has("DONE: 4 pass, 0 fail") ~= nil)
Run(false)
-- The setup step with your row unticked: on for the run, back after.
ns.db.combatShow[ns.FollowKey("prd")] = false
FlareUI.db = { profile = { unitframes = { resource = {} } } }
Run(true, true)
Check("setup turns the row on for the run", Has("on for this test: true") ~= nil)
Check("your row is back unticked after", ns.db.combatShow[ns.FollowKey("prd")] == false)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
