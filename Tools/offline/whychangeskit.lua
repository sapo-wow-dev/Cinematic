-- The whychanges kit test on the stand-in (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/whychangeskit.lua [forever|retail] < /dev/null
-- Dev/WhyChangesTest.lua starts, every step runs to its end with no Lua
-- error, and the run says DONE. (No layout or real frames here: a step's own
-- verdicts are the game's to judge, printed as NOTE.) PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
-- (A click runs the button's OnClick: the stand-in's own does nothing, so the Frame log
-- button's step ran on the one row's log, with no frame count: "attempt to compare number with nil".)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	w.Methods.Click = function(self)
		local click = self:GetScript("OnClick")
		if click then click(self, "LeftButton") end
	end
end)
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
debugprofilestop = debugprofilestop or function() return now * 1000 end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local fight = false
UnitAffectingCombat = function() return fight end
InCombatLockdown = function() return fight end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
Screenshot = function() end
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
-- (An action bar and a faded frame, so the steps go all the way; hooks that work.)
hooksecurefunc = function(target, method, fn)
	local old = type(target) == "table" and type(method) == "string" and target[method]
	if not (old and rawget(target, "_whyTest")) then return end
	target[method] = function(...)
		old(...)
		fn(...)
	end
end
local stack = "[Interface/AddOns/Cinematic/Frames.lua]:440: in function 'x'\n"
debugstack = function() return stack end
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
for _, name in ipairs({ "MainActionBar", "PlayerFrame" }) do
	local frame = CreateFrame("Frame", name, UIParent)
	_G[name] = frame
	rawset(frame, "_whyTest", true)
	frame._alpha = 1
	frame.SetAlpha = function(self, v) self._alpha = v end
	frame.GetAlpha = function(self) return self._alpha end
	frame.GetPoint = function() return "CENTER", UIParent, "CENTER", 0, 0 end
	ns.AddFoundFrame(frame, "extra:" .. name, false, false)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and name == "PlayerFrame" then
			entry.alpha, entry.applied, frame._alpha = 0, 0, 0
			-- (The stand-in's set, then CineMode's put-back.)
			C_Timer.NewTicker(0.3, function()
				if frame._alpha ~= 0 then
					stack = "[Interface/AddOns/Cinematic/Frames.lua]:440: in function 'x'\n"
					frame:SetAlpha(0)
				end
				stack = "[Interface/AddOns/CinematicStandInAddon/Fader.lua]:1: in main chunk\n"
			end)
		end
	end
end
-- luacheck: pop
Check("a kit test", ns.TestKit.Has("whychanges") ~= nil)
ns.TestKitRun("whychanges full")
Advance(60)
-- (The report step asks for Ctrl+C: its button, as the stand-in has no keyboard.)
local running = ns.TestKit.Running()
Check("the report step asks for Ctrl+C", running ~= nil and running.waiting ~= nil)
if running and running.waiting then running.waiting.answer("button", "I pressed it") end
Advance(10)
fight = true
Advance(5)
fight = false
Advance(30)
local log, done, bad, named, fought = CinematicDB.whyChangesTestLog or {}, nil, nil, nil, nil
for _, line in ipairs(log) do
	done = done or (line:find("DONE: ", 1, true) and line)
	bad = bad or ((line:find("Lua error", 1, true) or line:find("attempt to", 1, true)) and line)
	named = named or line:find("PASS named: a fight", 1, true) ~= nil
	fought = fought or line:find("cost: a change's caller", 1, true) ~= nil
	if not line:find("^%s*probe") then print("NOTE " .. line) end
end
Check("no Lua error", not bad, bad)
Check("step 2 names the stand-in", named)
Check("the fight step runs to its cost line", fought)
Check("ran to its DONE", done ~= nil, done)
print(fails == 0 and "all checks passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)
