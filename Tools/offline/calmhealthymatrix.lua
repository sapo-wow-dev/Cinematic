-- Exit Calm Timer when healthy after a fight (Core.lua's tick, its second
-- half: lastFightAt and the healthy check), every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-09-calm-fight-end.md):
--   python -I Tools/offline/run.py Tools/offline/calmhealthymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/calmhealthymatrix.lua forever --base <ref>
-- The real update tick runs every 0.1 s (woken as its sleep's timer would
-- wake it); a fight starts (PLAYER_REGEN_DISABLED) and lasts 2 s or 20 s with
-- nothing else waking the tick's second half (standing and casting); it ends
-- (PLAYER_REGEN_ENABLED) with health and power full or not, Exit Calm Timer
-- when healthy on or off; the Calm Timer is 10 s, back to full counts at once.
-- Each cell: the Calm Timer cut (and how long after the fight's end, to
-- 0.5 s) or not within 5 s.
-- The rule (the checkup 2026-12-09): the Calm Timer is counted from the
-- fight's end, however long the fight and whatever woke the tick in it: with
-- the box on and health full, it's cut at once after the fight.
local client = arg and arg[1] or "forever"
local T = { now = 1000, fight = false }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- luacheck: push ignore 111 112 113 121 122
GetTime = function() return T.now end
InCombatLockdown = function() return T.fight end
UnitAffectingCombat = function() return T.fight end
UnitIsDeadOrGhost = function() return false end
IsModifierKeyDown = function() return false end
-- (On the ground: the stand-in's UnitOnTaxi is its do-anything stub, true,
-- so the flight camera said it moved and the second half ran every 0.1 s.)
UnitOnTaxi = function() return false end
-- luacheck: pop
local function Up(fn, name)
	for i = 1, 80 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return end
		if n == name then return v end
	end
end
local idleTick = Up(ns.WakeTick, "idleTick")
local ticker = idleTick and Up(idleTick.Resume, "ticker")
assert(ticker, "Core's tick frame not found")
-- (Chat windows the stand-in doesn't build are its do-anything stub, whose
-- GetParent gives the stub back: ns.MarkChatHolders' walk up to UIParent
-- never ended and the first tick hung. No chat here.)
ns.MarkChatHolders = function() end
local db = ns.db
local healthy = true
ns.IsPlayerRecovering = function() return not healthy end
local cutAt
local realEnd = ns.EndCalm
ns.EndCalm = function(...)
	cutAt = cutAt or T.now
	return realEnd(...)
end
-- (Frames of 0.1 s; the tick asleep woken as its timer would, no change marked.)
local function Run(seconds)
	local stop = T.now + seconds
	while T.now < stop do
		T.now = T.now + 0.1
		-- (No plates come or go: the stand-in's never seen, "plates woken" ran
		-- the second half every 0.1 s. As idletick.lua's SettleParts.)
		if ns.plates and ns.plates.seen and ns.plates.seen.at == nil then ns.plates.seen.at = T.now end
		if not ticker:GetScript("OnUpdate") then idleTick.Resume("look") end
		local fn = ticker:GetScript("OnUpdate")
		if fn then pcall(fn, ticker, 0.1) end
	end
end

-- (frames: resting, no frame fades (Frames.lua's ns.FramesPassWanted false,
-- as the stand-in has it), or fading: the frames pass wanted, its whole
-- pass every fightSettledWait in a fight.)
local framesWanted = ns.FramesPassWanted

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "calm-healthy",
	fixed = { client = client },
	dims = {
		{ "box", { "on", "off" } },
		{ "frames", { "resting", "fading" } },
		{ "fight", { "2s", "20s" } },
		{ "health", { "full", "low" } },
	},
	cell = function(c)
		db.enabled = true
		db.calmTime, db.calmFullAfter = 10, 0
		db.calmEndsAtFull, db.calmEndsAtFullPet = c.box == "on", false
		healthy = c.health == "full"
		ns.FramesPassWanted = c.frames == "fading" and function() return true end or framesWanted
		T.fight = false
		Run(11) -- (out of the last cell's Calm Timer)
		cutAt = nil
		T.fight = true
		wow.Fire("PLAYER_REGEN_DISABLED")
		Run(c.fight == "2s" and 2 or 20)
		T.fight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		local endAt = T.now
		Run(5)
		if not cutAt then return "not cut" end
		return ("cut +%.1fs"):format(math.floor((cutAt - endAt) * 2 + 0.5) / 2)
	end,
	pins = {
		{ "box=off", "not cut" },
		{ "health=low", "not cut" },
		{ "box=on health=full", "cut +0.0s" },
	},
})
