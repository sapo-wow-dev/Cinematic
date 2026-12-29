-- The Camp Benefits timer (Visions/SleepingBag.lua, Forever): resting by a
-- campfire, its bar fills over the minute and waits at 98% for Camp Benefits.
-- If it never comes, the timer goes after CAMP_GIVE_UP and doesn't start
-- again till you're up. (2026-12-03: "camp benefits timer doesnt go away",
-- held at 98% while sitting.) When it comes, full and gone 5 s later, and so
-- when only Boosted Rest comes; none at all with Boosted Rest already on you.
-- Sat with the cursor never on the fire (/sit, B303): the buff starts it.
--   python -I Tools/offline/run.py Tools/offline/camptimer.lua
local now = 1000
local tickers = {}
local benefitsEnd -- Camp Benefits' end on you (nil: not on you)
local boosted     -- Boosted Rest on you
local welcome     -- the Welcoming Campfire buff on you (1229739: while seated at the fire)
local welcomeEnds -- its end (60 s from when it came)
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
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
		if id == 1229741 and benefitsEnd then return { expirationTime = benefitsEnd } end
		if id == 1229451 and boosted then return { expirationTime = now + 3600 } end
		if id == 1229739 and welcome then return { expirationTime = welcomeEnds } end
	end }
	-- (Only SleepingBag.lua's and Campfire.lua's half-second watches are run.)
	C_Timer.NewTicker = function(_, fn)
		local t = { fn = fn }
		function t.Cancel() t.cancelled = true end
		local source = debug.getinfo(Unwrapped(fn), "S").source
		if source:find("SleepingBag", 1, true) or source:find("Campfire", 1, true) then tickers[#tickers + 1] = t end
		return t
	end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
local db = ns.db
db.enabled, db.visions, db.cards = true, true, true
ns.CampTimerOn = function() return true end
local resting = false
ns.IsResting = function() return resting end

local frame = ns.SleepBagState().frame
local appeared, wasUp, otherWords = 0, false, nil
local function Run(seconds)
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		local s = ns.SleepBagState()
		local isUp = s.shown and s.wanted and true or false
		if isUp and not wasUp then appeared = appeared + 1 end
		wasUp = isUp
		-- (Fading out too: the line never turns into the sleeping bag's words.)
		if s.shown and s.text and s.text ~= "" and s.text ~= "Camp Benefits" then otherWords = s.text end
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

-- 3: sat through 10 minutes of renewals (AFK by the fire): the bar once, the
-- card's signal once. Through Campfire.lua's own UNIT_AURA watch. (A player,
-- 2026-12-19: "the Camp Benefits bar just flashes in and out", B105.)
ns.HasCampBenefits = function() return true end
local signals = 0
ns.Listen("CAMP_BENEFITS", function() signals = signals + 1 end)
wow.Fire("PLAYER_ENTERING_WORLD") -- (the watch's first look: not on you)
local function Arrive()
	benefitsEnd = now + 3600
	wow.Fire("UNIT_AURA", "player")
end
local function Stand()
	resting = false
	Run(1)
end
local function Sit()
	resting = true
	Run(1)
end
Stand()
appeared = 0
Sit()
for _ = 1, 10 do
	Run(59)
	Arrive()
end
Run(30)
s = select(2, Up())
Check(appeared == 1, ("10 minutes seated with renewals: the bar came %d time(s)"):format(appeared))
Check(signals == 1, ("...and Camp Benefits signaled %d time(s)"):format(signals))
Check(not s.shown, ("...gone while still seated, its updates stopped: shown %s"):format(tostring(s.shown)))

-- 4: up (a jump does the same) and sat again: it shows again, once.
Stand()
appeared, signals = 0, 0
Sit()
Run(59)
Arrive()
Run(30)
Check(appeared == 1 and signals == 1, ("sat again: bar %d, signal %d"):format(appeared, signals))

-- 5: moved away and back to the fire: it shows again.
ns.playerMoving = true
resting = false
ns.Signal("CAMPFIRE_LEFT")
Run(2)
ns.playerMoving = false
appeared, signals = 0, 0
ns.Signal("CAMPFIRE_REST", "Campfire")
Sit()
Run(59)
Arrive()
Run(30)
Check(appeared == 1 and signals == 1, ("moved and came back: bar %d, signal %d"):format(appeared, signals))

-- 6: a sit that gives Boosted Rest and no Camp Benefits (run q0e34): full as
-- it arrives, then gone.
Stand()
appeared = 0
Sit()
Run(59)
boosted = true
Run(1)
up, s = Up()
Check(up and s.share == 1, ("Boosted Rest came: full: up %s, share %.2f"):format(tostring(up), s.share))
Run(30)
s = select(2, Up())
Check(appeared == 1 and not s.shown, ("...once, then gone: bar %d, shown %s"):format(appeared, tostring(s.shown)))

-- 7: sat again with Boosted Rest still on you: nothing to wait for, no bar.
Stand()
appeared = 0
Sit()
Run(100)
Check(appeared == 0, ("sat with Boosted Rest on: the bar came %d time(s)"):format(appeared))

-- 8: it has run out: the next sit shows it again.
boosted = false
Stand()
appeared = 0
Sit()
Run(10)
Check(appeared == 1, ("Boosted Rest gone, sat again: bar %d"):format(appeared))

-- 9: an emote done sitting (an addon's /thank, B105 back on v2.1.72): the game
-- keeps you seated, the Welcoming Campfire buff stays, our emote tracking says
-- you're up. Camp Benefits' card must not close and reopen, nor the bar start
-- over. Then really standing (the buff gone) closes it.
local dones = 0
ns.Listen("CAMP_BENEFITS_DONE", function() dones = dones + 1 end)
Stand()
ns.playerMoving = false
ns.Signal("CAMPFIRE_REST", "Campfire")
appeared, signals, dones = 0, 0, 0
welcome, welcomeEnds = true, now + 60
wow.Fire("UNIT_AURA", "player")
Sit()
Run(59)
-- (The minute: the buff runs out as Camp Benefits arrives, and is back 5 s later, run qbe96.)
welcome = false
Arrive()
Run(2)
resting = false -- (the /thank, 1-2 s after the gain, in the buff's gap: OnEmote cleared the sit)
Run(3)
welcome, welcomeEnds = true, now + 60 -- (back, 5 s on)
wow.Fire("UNIT_AURA", "player")
Run(5)
Check(dones == 0, ("a /thank in the buff's gap at the minute, seated: the card stays, DONE %d time(s)"):format(dones))
Arrive() -- (the next renewal, still "not resting")
Run(5)
Check(signals == 1, ("...and the renewal doesn't bring the card back: CAMP_BENEFITS %d time(s)"):format(signals))
Check(appeared == 1, ("...nor the bar: it came %d time(s)"):format(appeared))
welcome = false -- (really standing: the buff goes)
wow.Fire("UNIT_AURA", "player")
Run(2)
Check(dones == 1, ("really standing, the buff gone: the card goes, DONE %d time(s)"):format(dones))

-- 10: /sit or the sit key, the cursor never on the fire (B303): no
-- CAMPFIRE_REST, only the Welcoming Campfire buff, 3 s after sitting.
local function Buff(on)
	welcome, welcomeEnds = on, on and now + 60 or welcomeEnds
	wow.Fire("UNIT_AURA", "player")
end
local function Fresh() -- (up and away from the fire, nothing left of the last sit)
	Stand()
	Buff(false)
	ns.Signal("CAMPFIRE_LEFT")
	Run(12)
	appeared, signals = 0, 0
end
Fresh()
Sit()
Run(2)
Check(appeared == 0, ("sat, no buff yet (any other fire): bar %d"):format(appeared))
Buff(true)
Run(30)
up, s = Up()
Check(up and appeared == 1 and math.abs(s.share - 0.5) < 0.03,
	("never hovered, the buff on: the bar is up, half way at 30 s: up %s, bar %d, share %.2f"):format(tostring(up), appeared, s.share))
Run(29.5)
for _ = 1, 5 do -- (five minutes: the buff out as Camp Benefits comes, back 5 s on)
	welcome = false
	Arrive()
	Run(5)
	Buff(true)
	Run(55)
end
Check(appeared == 1 and signals == 1, ("...once a sit through the renewals: bar %d, signal %d"):format(appeared, signals))
local function Watching()
	for _, t in ipairs(tickers) do
		if not t.cancelled then return true end
	end
	return false
end
Stand()
Buff(false)
Run(2)
Check(not ns.SleepBagState().campByFire and not Watching(), "...up: the watch is off, no ticker left")

-- 11: straight down again, no hover: a fresh bar (nothing left waiting).
appeared, signals = 0, 0
Sit()
Buff(true)
Run(20)
Check(appeared == 1, ("sat again, no hover: bar %d"):format(appeared))
-- ...and up before the minute: gone.
Stand()
Buff(false)
Run(3)
s = select(2, Up())
Check(not s.shown and not Watching(), ("up at 20 s: gone: shown %s"):format(tostring(s.shown)))

-- 12: a /reload while seated: the buff is read with 20 s left, the bar starts there.
Fresh()
resting = false -- (our emote tracking starts over with a reload)
welcome, welcomeEnds = true, now + 20
wow.Fire("PLAYER_ENTERING_WORLD")
Run(1)
up, s = Up()
Check(up and s.share > 0.6 and s.share < 0.75, ("reloaded seated, 20 s left: up %s, share %.2f"):format(tostring(up), s.share))

-- 13: the fire goes out while you stay down: gone, and not back till you're up.
Fresh()
Sit()
Buff(true)
Run(20)
Buff(false)
Run(5)
s = select(2, Up())
Check(not s.shown, ("the fire out at 20 s, still sitting: gone: shown %s"):format(tostring(s.shown)))

-- 14: no hover, Boosted Rest already on you: no bar.
Fresh()
boosted = true
Sit()
Buff(true)
Run(30)
Check(appeared == 0, ("no hover, Boosted Rest on: bar %d"):format(appeared))
boosted = false

-- 15: hovered first, then the buff: still one bar.
Fresh()
ns.Signal("CAMPFIRE_REST", "Campfire")
Sit()
Run(3)
Buff(true)
Run(40)
Check(appeared == 1, ("hovered, sat, the buff on: bar %d"):format(appeared))

-- 16: the timer switched off: the buff starts nothing.
Fresh()
ns.CampTimerOn = function() return false end
Sit()
Buff(true)
Run(10)
Check(appeared == 0 and not ns.SleepBagState().campByFire, ("timer off: bar %d, no watch"):format(appeared))
ns.CampTimerOn = function() return true end

Check(otherWords == nil, ("never the sleeping bag's words on the fire's line: %s"):format(tostring(otherWords)))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
