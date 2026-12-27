-- The Enemies in ~30 yd fade beside the enemy kinds' own rows (the audit
-- kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/nearshownmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/nearshownmatrix.lua --base <ref>
-- CineMode on, the Nameplates page on, Enemies in ~30 yd on Always; a
-- hostile NPC and an enemy player, both 15 yd away (inside). Their kinds'
-- rows: Always (shown in fights too), In world only (In combat unticked) or
-- off. Each cell, over the second it watches: whether the fade's loop is
-- asleep at its end, how many times each kind's plate was asked its yards,
-- and the lowest each plate's alpha went (KindAlpha: its kind's rows, the
-- fade, the unit rows). Phases: at rest; the NPC row turned off at rest
-- (its plates fading out); a fight starting.
-- The rule (2026-12-03): a kind whose own rows hold its plates up whole
-- isn't looked at (it gains nothing from this row), both = the loop asleep;
-- what the plates look like is the same as before frame by frame: an enemy
-- inside never dips as its row fades or a fight drops its kind. The old
-- code: ns.perfOld.nearShown, the "old" dimension.

local client = arg and arg[1] or "forever"
local now, locked = 1000, false
local timers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	InCombatLockdown = function() return locked end
	UnitAffectingCombat = function() return locked end
	C_Timer.NewTicker = function() return { Cancel = function() end } end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.handlePlates, db.calmTime, db.plateAlwaysNearbyEnemies, db.plateNearYards = true, 0, true, 30
db.fadeInTime, db.fadeOutTime = 1, 1
ns.PlateSuffix = function() return "World" end
ns.IsPvPFlagged = function() return false end

-- luacheck: push ignore 111 112 113 121 122
-- Two plates: nameplate1 a hostile NPC, nameplate2 an enemy player.
local PLAYERS = { nameplate2 = true }
UnitIsFriend = function() return false end
UnitIsPlayer = function(unit) return PLAYERS[unit] == true end
UnitPlayerControlled = function(unit) return PLAYERS[unit] == true end
UnitReaction = function() return 2 end
UnitClassification = function() return "normal" end
UnitGUID = function(unit) return (PLAYERS[unit] and "Player-0-" or "Creature-0-0-0-0-1-") .. tostring(unit) end
local plates = {
	{ namePlateUnitToken = "nameplate1", UnitFrame = { unit = "nameplate1" } },
	{ namePlateUnitToken = "nameplate2", UnitFrame = { unit = "nameplate2" } },
}
C_NamePlate.GetNamePlates = function() return plates end
-- luacheck: pop
local reachable = ns.Reachable
local mine = { [plates[1]] = true, [plates[2]] = true }
ns.Reachable = function(f) return not mine[f] and reachable(f) end
-- Both inside; each yards question counted.
local asked = { nameplate1 = 0, nameplate2 = 0 }
ns.UnitWithinYards = function(unit)
	asked[unit] = (asked[unit] or 0) + 1
	return true
end

local function Upvalue(fn, name)
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v end
	end
end
-- (KindAlpha: the plate file's own, found through the upvalues of the
-- functions it reaches; the same on the old code and the new.)
local function Find(fn, name, depth, seen)
	if type(fn) ~= "function" or seen[fn] or depth > 4 then return nil end
	seen[fn] = true
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if n == name and type(v) == "function" then return v end
	end
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		local found = Find(v, name, depth + 1, seen)
		if found then return found end
	end
end
local KindAlpha = Find(ns.plates.NearUpdate, "KindAlpha", 1, {})
assert(KindAlpha, "KindAlpha not found")
local combatCap = Upvalue(ns.UpdatePlates, "combatCap")
local near = ns.plates.nearFrame
local Step = near:GetScript("OnUpdate")

local STEP = 0.03
-- Frame by frame: the plates' pass, the timers due, the fade's loop while shown.
local function Run(seconds, watch)
	local stop = now + seconds
	while now < stop do
		now = now + STEP
		ns.UpdatePlates(true, STEP)
		local i = 1
		while i <= #timers do
			if timers[i].at <= now then
				local fn = table.remove(timers, i).fn
				fn()
			else
				i = i + 1
			end
		end
		if near:IsShown() then Step(near, STEP) end
		if watch then
			for unit, low in pairs(watch) do
				watch[unit] = math.min(low, KindAlpha(unit))
			end
		end
	end
end

local ROWS = { always = "plateAlways", world = "plateInWorld" }
local function SetRow(kind, row)
	db["plateAlways" .. kind], db["plateInWorld" .. kind] = false, false
	if ROWS[row] then db[ROWS[row] .. kind] = true end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "near-shown-gate",
	fixed = { client = client },
	dims = {
		{ "old", { "no", "yes" } },
		{ "npcs", { "always", "world", "off" } },
		{ "players", { "always", "world", "off" } },
		{ "phase", { "rest", "npcRowOff", "fight" } },
	},
	cell = function(c)
		ns.perfOld = c.old == "yes" and { nearShown = true } or nil
		for _, kind in ipairs(ns.PLATE_KINDS) do
			db["plateCombat" .. kind], db["plateAlways" .. kind], db["plateGroup" .. kind] = false, false, false
			db["plateInWorld" .. kind], db["plateCinematic" .. kind] = false, false
			db["plateCombatPvP" .. kind] = false
		end
		SetRow("EnemyNPCs", c.npcs)
		SetRow("Enemies", c.players)
		-- (A clean start: out of any fight, settled, the loop running.)
		locked = false
		now = now + 1000
		for k in pairs(combatCap) do combatCap[k] = nil end
		ns.plates.seen.at = nil
		ns.plates.nearAt = 0
		near:Show()
		Run(3)
		if c.phase == "npcRowOff" then
			SetRow("EnemyNPCs", "off")
			ns.plates.seen.at = nil
		elseif c.phase == "fight" then
			locked = true
			wow.Fire("PLAYER_REGEN_DISABLED")
		end
		asked.nameplate1, asked.nameplate2 = 0, 0
		local low = { nameplate1 = 1, nameplate2 = 1 }
		Run(1, low)
		local out = ("loop=%s asked=%d,%d low=%.2f,%.2f"):format(near:IsShown() and "on" or "asleep",
			asked.nameplate1, asked.nameplate2, low.nameplate1, low.nameplate2)
		locked = false
		ns.perfOld = nil
		return out
	end,
	pins = {
		-- (The old code: each plate asked at every look, 5 a second; the loop
		-- between looks asleep on its timer. Every plate stays up whole: this
		-- row holds both inside.)
		{ "old=yes", "loop=asleep asked=5,5 low=1.00,1.00" },
		-- (New, neither kind held up whole: as before.)
		{ "old=no", "loop=asleep asked=5,5 low=1.00,1.00" },
		-- (One kind held up whole: only the other's plate asked.)
		{ "old=no npcs=always", "loop=asleep asked=0,5 low=1.00,1.00" },
		{ "old=no npcs=world", "loop=asleep asked=0,5 low=1.00,1.00" },
		{ "old=no players=always", "loop=asleep asked=5,0 low=1.00,1.00" },
		{ "old=no players=world", "loop=asleep asked=5,0 low=1.00,1.00" },
		-- (Both: asleep, neither asked.)
		{ "old=no npcs=always players=always", "loop=asleep asked=0,0 low=1.00,1.00" },
		{ "old=no npcs=always players=world", "loop=asleep asked=0,0 low=1.00,1.00" },
		{ "old=no npcs=world players=always", "loop=asleep asked=0,0 low=1.00,1.00" },
		{ "old=no npcs=world players=world", "loop=asleep asked=0,0 low=1.00,1.00" },
		-- (The NPC row turned off: its plate looked at again at once, from
		-- full (no dip); the players' kind still skipped where held up.)
		{ "old=no npcs=always phase=npcRowOff", "loop=asleep asked=5,5 low=1.00,1.00" },
		{ "old=no npcs=world phase=npcRowOff", "loop=asleep asked=5,5 low=1.00,1.00" },
		{ "old=no npcs=always players=always phase=npcRowOff", "loop=asleep asked=5,0 low=1.00,1.00" },
		{ "old=no npcs=always players=world phase=npcRowOff", "loop=asleep asked=5,0 low=1.00,1.00" },
		{ "old=no npcs=world players=always phase=npcRowOff", "loop=asleep asked=5,0 low=1.00,1.00" },
		{ "old=no npcs=world players=world phase=npcRowOff", "loop=asleep asked=5,0 low=1.00,1.00" },
		{ "old=no npcs=off players=always phase=npcRowOff", "loop=asleep asked=5,0 low=1.00,1.00" },
		{ "old=no npcs=off players=world phase=npcRowOff", "loop=asleep asked=5,0 low=1.00,1.00" },
		-- (A fight: In world only (In combat unticked) isn't held up in it:
		-- looked at again at once, from full (no dip). Always still is.)
		{ "old=no phase=fight", "loop=asleep asked=5,5 low=1.00,1.00" },
		{ "old=no npcs=always phase=fight", "loop=asleep asked=0,5 low=1.00,1.00" },
		{ "old=no players=always phase=fight", "loop=asleep asked=5,0 low=1.00,1.00" },
		{ "old=no npcs=always players=always phase=fight", "loop=asleep asked=0,0 low=1.00,1.00" },
	},
})
