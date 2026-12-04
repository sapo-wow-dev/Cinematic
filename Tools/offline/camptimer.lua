-- The Camp Benefits timer (Visions/SleepingBag.lua, Forever): resting by a
-- campfire, its bar fills over the minute and waits at 98% for Camp Benefits.
-- If it never comes, the timer goes after CAMP_GIVE_UP and doesn't start
-- again till you're up. (2026-12-03: "camp benefits timer doesnt go away",
-- held at 98% while sitting.) When it comes, full and gone 5 s later.
--   python -I Tools/offline/run.py Tools/offline/camptimer.lua
local now = 1000
local tickers = {}
-- (The ticker's own function: since 2a418e08 a file's tickers come wrapped by
-- the profiler's timer (Modules.lua's ns.TimedFile), which keeps it as fn.)
local function Unwrapped(fn)
	for _ = 1, 3 do
		local inner
		for i = 1, 20 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "fn" and type(value) == "function" then inner = value break end
		end
		if not inner then break end
		fn = inner
	end
	return fn
end
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
	C_UnitAuras = { GetPlayerAuraBySpellID = function() return nil end }
	-- (Only SleepingBag.lua's tickers are run: the half-second camp watch.)
	C_Timer.NewTicker = function(_, fn)
		local t = { fn = fn }
		function t.Cancel() t.cancelled = true end
		if debug.getinfo(Unwrapped(fn), "S").source:find("SleepingBag", 1, true) then tickers[#tickers + 1] = t end
		return t
	end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
local db = ns.db
db.enabled, db.visions, db.cards = true, true, true
ns.CampTimerOn = function() return true end
local resting = false
ns.IsResting = function() return resting end

local frame = ns.SleepBagState().frame
local function Run(seconds)
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		now = now + 0.1
		local update = frame:IsShown() and frame._scripts.OnUpdate
		if update then update(frame, 0.1) end
		-- (The half-second watch: CampWatch.)
		if math.floor(now * 10 + 0.5) % 5 == 0 then
			for _, t in ipairs(tickers) do
				if not t.cancelled then t.fn() end
			end
		end
	end
end

local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
local function Up() local s = ns.SleepBagState() return s.shown and s.wanted, s end

-- 1: by the fire, sitting, Camp Benefits never comes.
ns.Signal("CAMPFIRE_REST", "Campfire")
resting = true
Run(1)
local up, s = Up()
Check(up, ("sat by the fire: the timer is up: shown %s, wanted %s, text %q"):format(tostring(s.shown),
	tostring(s.wanted), tostring(s.text)))
Run(69)
up, s = Up()
Check(up and s.share == 0.98, ("70 s, no Camp Benefits yet: held at 98%%: up %s, share %.2f"):format(tostring(up), s.share))
Run(25)
s = select(2, Up())
Check(not s.wanted, ("95 s, never came: no longer wanted: wanted %s"):format(tostring(s.wanted)))
Run(2)
s = select(2, Up())
Check(not s.shown, ("faded and hidden: shown %s"):format(tostring(s.shown)))
Run(60)
s = select(2, Up())
Check(not s.shown and not s.wanted, ("still sitting a minute on: not back: shown %s, wanted %s"):format(
	tostring(s.shown), tostring(s.wanted)))

-- 2: up and sat again: a fresh minute, and Camp Benefits comes this time.
resting = false
Run(1)
resting = true
Run(1)
up, s = Up()
Check(up and s.share < 0.1, ("up and sat again: a fresh timer from empty: up %s, share %.2f"):format(tostring(up), s.share))
Run(60)
ns.Signal("CAMP_BENEFITS")
Run(1)
up, s = Up()
Check(up and s.share == 1, ("Camp Benefits came: full: up %s, share %.2f"):format(tostring(up), s.share))
Run(7)
s = select(2, Up())
Check(not s.wanted, ("5 s after it came: going: wanted %s"):format(tostring(s.wanted)))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
