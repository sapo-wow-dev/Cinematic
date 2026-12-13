-- /cine debug freelook (Dev/CursorDriverTest.lua) on a stand-in game: the
-- probe runs to DONE, reads a click that ends the turning and one that
-- doesn't, waits out clicks that never come, fails if the turning won't stay
-- on, and leaves nothing on (the turning, the button's job, the Vignette
-- row's rule, CineMode), stopped partway too. What the real game does is what the
-- probe asks; nothing here says so.
--   python -I Tools/offline/run.py Tools/offline/freelookkit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, text)
	for _, line in ipairs(log or {}) do
		if line:find(text, 1, true) then return line end
	end
end

local looking, fight, held, bound, sticks, ends, blocked = false, false, false, {}, true, true, 0
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	IsMouselooking = function() return looking end
	MouselookStart = function() looking = sticks end
	MouselookStop = function() looking = false end
	-- (In a fight the game blocks it and changes nothing, run q3ca7.)
	SetMouselookOverrideBinding = function(key, job)
		if fight then blocked = blocked + 1 else bound[key] = job end
	end
	IsMouseButtonDown = function() return held end
	GetCursorPosition = function() return 100, 100 end
end)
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
InCombatLockdown = function() return fight end
Screenshot = function() end
local cine = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.GamepadUIOn = function() return false end
ns.PadTestBoxHide = function() end
local rule = function() return ns.db.frameRules and ns.db.frameRules["effect:vignette"] end
-- The frame the probe listens for clicks on.
local click, asked = nil, nil
local Make = CreateFrame
CreateFrame = function(...)
	local frame = Make(...)
	local Set = frame.SetScript
	frame.SetScript = function(self, what, fn)
		if what == "OnEvent" and fn and debug.getinfo(fn, "S").source:find("CursorDriverTest", 1, true) then click = fn end
		return Set(self, what, fn)
	end
	return frame
end
local clicks = true
ns.PadTestBox = function(text) asked = tostring(text) end

local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		-- (the Vignette row as its rule says: its own working out is ruletests')
		ns.effectWanted.vignette = cine and rule() == "mouselook" and looking
		if asked and asked:find("Hit the mob", 1, true) then fight = true end
		for _, button in ipairs({ "Right", "Left" }) do
			if clicks and click and asked and asked:find("the " .. button:upper() .. " mouse button", 1, true) then
				asked = nil
				click(nil, "GLOBAL_MOUSE_DOWN", button .. "Button")
				if ends and button == "Right" then looking = false end
				click(nil, "GLOBAL_MOUSE_UP", button .. "Button")
			end
		end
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
local function Clean(name)
	Check(name .. ": nothing left on", not looking and next(bound) == nil and rule() == "combat" and cine == true,
		("turning %s, job %s, rule %s, CineMode %s"):format(tostring(looking), tostring(next(bound)), tostring(rule()),
			tostring(cine)))
end
local function Run(name, seconds)
	fight, click, asked = false, nil, nil
	ns.db.frameRules = ns.db.frameRules or {}
	ns.db.frameRules["effect:vignette"] = "combat"
	ns.HandleSlash("debug freelook full")
	Advance(seconds)
	return CinematicDB.freeLookTestLog
end

local log = Run("a right click ends it", 90)
local done = Has(log, "DONE: ")
Check("runs to DONE with no fail", done ~= nil and done:find(" 0 fail", 1, true) ~= nil, done or log and log[#log])
Check("the right click read as ending it", Has(log, "RightButton read: the turning ends with it") ~= nil)
Check("the left click read as leaving it on", Has(log, "LeftButton read: the turning goes on after it") ~= nil)
Clean("after DONE")

clicks = false
log = Run("no clicks", 120)
Check("no clicks: skipped after 20 s, still DONE", Has(log, "LeftButton: no click seen in 20 s") ~= nil
	and Has(log, "DONE: ") ~= nil)
Clean("no clicks")

clicks, sticks = true, false
log = Run("the turning won't stay on", 120)
Check("a game that won't stay turning fails", Has(log, "FAIL look: stayed on") ~= nil, Has(log, "stayed on"))
Clean("won't stay on")

sticks = true
Run("stopped partway", 1.5)
Check("partway: turning", looking)
ns.HandleSlash("debug freelook")
Clean("stopped partway")
Check("the button's job never touched in a fight (the game blocks it)", blocked == 0, blocked)
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
-- luacheck: pop
