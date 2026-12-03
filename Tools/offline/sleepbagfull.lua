-- The Sleeping bag card at 3/3 (Visions/SleepingBag.lua, Forever): lying in
-- the bag already full, it stays up the whole stay with Fully rested and
-- Well-Rested's time left, and fades as you get up. (2026-12-01: it faded 5 s
-- after 3/3. Offline because the Cozy Sleeping Bag works once an hour.)
--   python -I Tools/offline/run.py Tools/offline/sleepbagfull.lua
local RESTING, WELL_RESTED = 1331671, 429959
local now = 1000
local auras = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end }
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
local db = ns.db
db.enabled, db.visions, db.cards, db.cardSleepBagOn = true, true, true, true
db.sleepBagRestingID = RESTING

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
	if frame._events.UNIT_AURA and frame._events.UNIT_SPELLCAST_SUCCEEDED and frame._scripts.OnEvent
		and FromBag(frame._scripts.OnEvent, 0) then
		watcher = frame
		break
	end
end
assert(watcher, "no sleeping bag watcher")
local function Aura() watcher._scripts.OnEvent(watcher, "UNIT_AURA", "player") end
local frame = ns.SleepBagState().frame
local function Run(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		local update = frame:IsShown() and frame._scripts.OnUpdate
		if update then update(frame, 0.1) end
	end
end

local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end

-- Full before lying down: 3/3, 47 minutes left.
auras[WELL_RESTED] = { applications = 3, duration = 7200, expirationTime = now + 47 * 60 }
Aura()
Check(not ns.SleepBagState().shown, "not in the bag: the card is not up")
auras[RESTING] = { applications = 0, duration = 0, expirationTime = 0 }
Aura()
local s = ns.SleepBagState()
Check(s.inBag == true and s.stacks == 3, ("lying down full: in bag %s, stacks %s"):format(tostring(s.inBag), tostring(s.stacks)))
Check(s.allowed, "the row may show: " .. tostring(s.allowed) .. (s.why and (" (" .. s.why .. ")") or ""))
local last = 0
local function At(at)
	Run(at - last)
	last = at
	s = ns.SleepBagState()
	Check(s.shown and s.wanted,
		("%d s into the stay at 3/3: shown %s, alpha %.2f, text %q"):format(at, tostring(s.shown), s.alpha, tostring(s.text)))
end
-- (2026-12-03: lying down full to refresh it, the bar sat full, no timer
-- moving. Now one part, counting the minute till the refresh.)
At(2)
At(30)
Check(s.refreshWait and s.parts == 1 and s.share > 0.45 and s.share < 0.55,
	("30 s in, waiting for the refresh: one part, half full: wait %s, parts %s, share %.2f"):format(
		tostring(s.refreshWait), tostring(s.parts), s.share))
At(59)
Check(s.share > 0.95 and s.share < 1, ("59 s in: nearly full, not full: share %.2f"):format(s.share))
At(70)
Check(s.share == 0.98, ("no refresh yet at 70 s: held short of full: share %.2f"):format(s.share))
-- The refresh: Well-Rested's end two hours on.
auras[WELL_RESTED] = { applications = 3, duration = 7200, expirationTime = now + 7200 }
Aura()
At(71)
Check(not s.refreshWait and s.share == 1 and s.parts == 3,
	("refreshed: the bar full in three parts: wait %s, parts %s, share %.2f"):format(
		tostring(s.refreshWait), tostring(s.parts), s.share))
At(300)
Check(type(s.text) == "string" and s.text:find("Fully rested (", 1, true) ~= nil,
	"it says Fully rested and the time left: " .. tostring(s.text))

-- Getting up: fades and hides.
auras[RESTING] = nil
Aura()
for _ = 1, 30 do
	Run(0.1)
	s = ns.SleepBagState()
	if os.getenv("SLEEPBAG_TRACE") then print(now, s.shown, s.alpha, s.wanted, s.inBag) end
end
-- (The offline frames keep no alpha: whether it's up is what's checked.)
Check(not s.shown and not s.wanted, ("got up: faded and hidden: shown %s, wanted %s"):format(tostring(s.shown), tostring(s.wanted)))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
