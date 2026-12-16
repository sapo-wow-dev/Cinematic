-- Ghost Wolf learned as the Resting aura: the card stuck on "Well-Rested 0/3" in wolf form
-- (a player, 2026-12-16). Based on the card at 3/3 (Visions/SleepingBag.lua, Forever): lying in
-- the bag already full, it stays up the whole stay with Fully rested and
-- Well-Rested's time left, and fades as you get up. (2026-12-01: it faded 5 s
-- after 3/3. Offline because the Cozy Sleeping Bag works once an hour.)
--   python -I Tools/offline/run.py Tools/offline/sleepbagfull.lua
local now = 1000
local auras = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end,
		GetAuraDataByIndex = function(_, i) local list = {} for id, a in pairs(auras) do a.spellId, a.name = id, a.name or tostring(id) list[#list + 1] = a end table.sort(list, function(x, y) return x.spellId < y.spellId end) return list[i] end }
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
local db = ns.db
db.enabled, db.visions, db.cards, db.cardSleepBagOn = true, true, true, true
db.sleepBagRestingID = nil -- (not learned yet)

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
local GHOST_WOLF, UNROLL = 2645, 429961
-- Unroll Bag cast, and within 5 s a shapeshift into Ghost Wolf (no bag aura at all).
watcher._scripts.OnEvent(watcher, "UNIT_SPELLCAST_SUCCEEDED", "player", "x", UNROLL)
now = now + 1
auras[GHOST_WOLF] = { applications = 0, duration = 0, expirationTime = 0 }
Aura()
local s = ns.SleepBagState()
print("saved ID:", s.savedID, "inBag:", s.inBag, "stacks:", s.stacks)
Check(s.savedID ~= GHOST_WOLF, "Ghost Wolf is not learned as the Resting aura: saved " .. tostring(s.savedID))
Run(5)
s = ns.SleepBagState()
Check(not s.inBag and not s.shown, ("in Ghost Wolf with no bag: not in bag %s, shown %s, text %q"):format(
	tostring(not s.inBag), tostring(s.shown), tostring(s.text)))
-- A player already holding it saved: forgotten on the next read.
db.sleepBagRestingID = GHOST_WOLF
Aura()
Run(5)
s = ns.SleepBagState()
Check(not s.inBag and not s.shown and db.sleepBagRestingID == nil, "Ghost Wolf saved from before: forgotten, card not up")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
