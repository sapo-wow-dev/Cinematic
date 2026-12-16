-- /cine debug hitaction (Dev/HitActionTest.lua) offline, Forever stand-in, pretend time
-- (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/hitaction.lua < /dev/null
-- Replays the in-game probe before the game sees it: it starts where you are (a dungeon), asks nothing else,
-- counts UNIT_COMBAT action plain / secret (in and out of a fight), runs LowHealth's compare in a pcall
-- (the stand-in secret errors on ~= here: plain Lua cannot make == / ~= against a string raise, so Q2 is
-- driven by a stand-in whose __eq cannot fire; the game's own answer is what the run is for), says
-- NOT ANSWERED with no event, ends by itself at 6 events with a fight one, puts CineMode back.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local realType = type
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
local SECRET = {}
local instance, fight, cine = "party", false, false
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return rawequal(value, SECRET) end
	type = function(value) if rawequal(value, SECRET) then return "string" end return realType(value) end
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
Screenshot = function() end
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.lastCinematic = cine
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
IsInInstance = function() return instance ~= "none", instance end
InCombatLockdown = function() return fight end

local Slash = ns.HandleSlash
local function Run(text)
	local was = cine
	Slash(text)
	if not was and cine then Advance(1.6) end
	Advance(1)
end
local H = ns.HitAction
Check("0: defined and listed in the kit", H and H.OnEvent and ns.TestKit.Has("hitaction") ~= nil)

-- Run 1: in a dungeon, CineMode off at the start. Three plain events out of a fight, one secret in a fight, more to end.
Run("debug hitaction")
Advance(3)
local log = CinematicDB.hitActionLog
Check("run 1: CineMode on for the run", cine == true)
Check("run 1: started where I am, collecting", Has(log, "collecting") ~= nil, Has(log, "collecting"))
wow.Fire("UNIT_COMBAT", "player", "WOUND", "", 10, 1)
wow.Fire("UNIT_COMBAT", "player", "HEAL", "", 5, 1)
Advance(1)
fight = true
wow.Fire("UNIT_COMBAT", "player", SECRET, "", 7, 1)
wow.Fire("UNIT_COMBAT", "player", "WOUND", "", SECRET, 1)
wow.Fire("UNIT_COMBAT", "player", "MISS", "", 0, 1)
Advance(0.5)
wow.Fire("UNIT_COMBAT", "player", "WOUND", "", 3, 1)
Advance(3)
log = CinematicDB.hitActionLog
Check("run 1: counted 6 events, 1 action secret (in a fight), plain words WOUND x3 HEAL x1 MISS x1",
	H.data.n == 6 and H.data.actionSecret == 1 and H.data.secretFight == 1 and H.data.actionPlain == 5
	and H.data.words.WOUND == 3 and H.data.words.HEAL == 1 and H.data.words.MISS == 1,
	("n %s secret %s"):format(tostring(H.data.n), tostring(H.data.actionSecret)))
Check("run 1: amount secret counted once", H.data.amountSecret == 1 and H.data.amountPlain == 5)
Check("run 1: ended by itself with the Q lines", Has(log, "Q1 action: 6 events") ~= nil and Has(log, "Q2 compare") ~= nil
	and Has(log, "Q3 amount") ~= nil, Has(log, "Q1"))
Check("run 1: a fight was seen, no NOT ANSWERED", Has(log, "a fight was seen") ~= nil and Has(log, "NOT ANSWERED") == nil)
Check("run 1: verdict PASS", Has(log, "PASS") ~= nil or Has(log, "DONE") ~= nil, Has(log, "DONE") or Has(log, "FAIL"))
Check("run 1: CineMode put back (it was off)", cine == false)
-- events after the run count nothing
local before = H.data.n
wow.Fire("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
Check("after the run: collector off, nothing counted", H.data.n == before)

-- Run 2: nobody hit you: after 90 s with no event it says NOT ANSWERED... (it needs an event to end: stop it with the button's path)
fight = false
Run("debug hitaction")
Advance(5)
Check("run 2: counters start fresh", H.data.n == 0)
Advance(95)
local log2 = CinematicDB.hitActionLog
Check("run 2: no event: still waiting after 90 s (needs an event or Done here, never ends on nothing)", Has(log2, "Q1 action") == nil)

-- luacheck: pop
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
