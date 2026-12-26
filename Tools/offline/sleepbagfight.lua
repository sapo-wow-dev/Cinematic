-- The Sleeping bag line after getting up into a fight (Visions/SleepingBag.lua,
-- Forever): buffs aren't read in a fight, only as it ends; where the game still
-- said you were fighting right then, the read was dropped and "Fully rested"
-- stayed up till your next buff change (2026-12-25). It's asked again now.
--   python -I Tools/offline/run.py Tools/offline/sleepbagfight.lua
local RESTING, WELL_RESTED = 1331671, 429959
local now = 1000
local auras = {}
local fightUnit, fightLock, unreadable = false, false, false
local tickers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	UnitAffectingCombat = function() return fightUnit end
	InCombatLockdown = function() return fightLock end
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
		if unreadable then error("Auras cannot be accessed when secret while tainted") end
		return auras[id]
	end }
	C_Timer.NewTicker = function(every, fn)
		local handle = { fn = fn, every = every, at = now + every }
		function handle.Cancel() handle.cancelled = true end
		tickers[#tickers + 1] = handle
		return handle
	end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
local db = ns.db
db.enabled, db.visions, db.cards, db.cardSleepBagOn = true, true, true, true
db.sleepBagRestingID = RESTING -- (learned, as the code before 2026-12-25 needs it)

-- (Its handler is wrapped by ns.Profiled: the file is looked for in the
-- wrapper's functions too, else another addon frame was taken and nothing
-- read the bag.)
local function FromBag(fn, depth)
	if debug.getinfo(fn, "S").source:find("SleepingBag", 1, true) then return true end
	if depth > 2 then return false end
	for i = 1, 20 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if type(value) == "function" and FromBag(value, depth + 1) then return true end
	end
	return false
end
local watcher
for _, frame in ipairs(wow.frames) do
	if frame._events.UNIT_AURA and frame._events.PLAYER_REGEN_ENABLED and frame._scripts.OnEvent
		and FromBag(frame._scripts.OnEvent, 0) then
		watcher = frame
		break
	end
end
assert(watcher, "no sleeping bag watcher")
local function Aura() watcher._scripts.OnEvent(watcher, "UNIT_AURA", "player") end
local frame = ns.SleepBagState().frame
local sweepAt = now
-- A ticker of the bag's own (its loop's function sits in a table, run).
local function Walk(f, depth, seen)
	if depth > 6 or type(f) ~= "function" or seen[f] then return false end
	seen[f] = true
	if debug.getinfo(f, "S").source:find("SleepingBag.lua", 1, true) then return true end
	for i = 1, 60 do
		local name, value = debug.getupvalue(f, i)
		if not name then break end
		if Walk(value, depth + 1, seen) then return true end
		if type(value) == "table" and Walk(rawget(value, "run"), depth + 1, seen) then return true end
	end
	return false
end
local function Run(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		local update = frame:IsShown() and frame._scripts.OnUpdate
		if update then update(frame, 0.1) end
		-- (The loops' own sweep each second, and the bag's tickers.)
		if now >= sweepAt then
			sweepAt = now + 1
			ns.SyncFeatureLoops()
		end
		for i = 1, #tickers do
			local handle = tickers[i]
			if handle.bag == nil then handle.bag = Walk(handle.fn, 0, {}) end
			if handle.bag and not handle.cancelled and now >= handle.at then
				handle.at = now + handle.every
				handle.fn()
			end
		end
	end
end

local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end

-- Lying down at 3/3 with no fight on.
local function Lie()
	fightUnit, fightLock, unreadable = false, false, false
	auras[WELL_RESTED] = { applications = 3, duration = 7200, expirationTime = now + 7200 }
	auras[RESTING] = { applications = 0, duration = 0, expirationTime = 0 }
	Aura()
	Run(3)
	local s = ns.SleepBagState()
	Check(s.inBag and s.shown and s.wanted, "lying in the bag: the line is up")
end
-- Getting up as a fight starts: its aura event comes in the fight, unread.
local function UpInFight()
	fightUnit, fightLock = true, true
	auras[RESTING] = nil
	Aura()
end
local function FightEnds() watcher._scripts.OnEvent(watcher, "PLAYER_REGEN_ENABLED") end
local function Gone(what)
	Run(4)
	local s = ns.SleepBagState()
	Check(not s.inBag and not s.shown and not s.unread, ("%s: in bag %s, shown %s, unread %s"):format(what,
		tostring(s.inBag), tostring(s.shown), tostring(s.unread)))
end

Lie()
UpInFight()
fightUnit, fightLock = false, false
FightEnds()
Gone("fight over, read at its end: the line is gone")

Lie()
UpInFight()
fightLock = false
FightEnds()
Run(3)
Check(ns.SleepBagState().unread == true, "still told as a fight at its end: the read is kept waiting")
fightUnit = false
Gone("the fight told as over after its event, no buff change: the line is gone")

Lie()
UpInFight()
fightUnit, fightLock, unreadable = false, false, true
FightEnds()
Run(1)
unreadable = false
Gone("buffs not readable yet as the fight ends: read once they are, the line is gone")

Lie()
fightUnit, fightLock = true, true
Aura()
fightLock = false
FightEnds()
fightUnit = false
Run(4)
local s = ns.SleepBagState()
Check(s.inBag and s.shown and not s.unread, "still in the bag after a fight: the line stays")

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
