-- Rows that follow a row (Show in's Follow a row) and stand in for one till
-- they have ticks of their own (ns.ROW_FALLBACK), in a circle: every way to ask
-- a tick must end. The audit kit's matrix:
--   python -I Tools/offline/run.py Tools/offline/followloopmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/followloopmatrix.lua forever --base <ref>
-- Found by the checkup of 2026-12-12: Totem timers > Follow a row > None, then
-- Player frame > Follow a row > Totem timers: the game froze, and again at
-- every login. Each cell: a list, the Player frame's own tick, its Pet frame's
-- and Totem timers' state, the row the Player frame follows; the answers for
-- the Player frame, the Totem timers and the Pet frame. "endless": still going
-- after 5 million steps.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local IS = { combatShow = ns.IsCombatShowOn, enemyShow = ns.IsEnemyShowOn, cineShow = ns.IsCineShowOn,
	worldShow = function(key) return ns.IsPlaceShowOn("worldShow", key) end,
	instanceShow = function(key) return ns.IsPlaceShowOn("instanceShow", key) end, quietShow = ns.IsQuietShowOn }
local LISTS = { "combatShow", "enemyShow", "cineShow", "worldShow", "instanceShow", "quietShow" }
local ROWS = { "player", "totemtimers", "petframe" }

local function Ask(list, key)
	local steps = 0
	debug.sethook(function()
		steps = steps + 1
		if steps > 50 then error("endless", 0) end
	end, "", 100000)
	local ok, on = pcall(IS[list], key)
	debug.sethook()
	if not ok then return tostring(on):find("endless", 1, true) and "endless" or tostring(on) end
	return on and "on" or "off"
end

-- The fallbacks alone never go round: what ends a circle leans on it.
local circle
for key in pairs(ns.ROW_FALLBACK) do
	local at, n = key, 0
	while at and n < 50 do at, n = ns.ROW_FALLBACK[at], n + 1 end
	if at then circle = key end
end
print((circle and "FAIL" or "PASS") .. " no circle in the rows' fallbacks " .. tostring(circle or ""))

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "follow-loop",
	fixed = { client = client },
	dims = {
		{ "list", LISTS },
		{ "player", { "on", "off" } }, -- (its own tick)
		{ "timers", { "follows", "none", "on", "off" } }, -- (the Player frame, as to start; None, no tick; None and ticked)
		{ "pet", { "unset", "timers" } }, -- (no tick of its own; following the Totem timers)
		{ "follow", { "none", "totemtimers", "petframe" } }, -- (what the Player frame follows)
	},
	cell = function(c)
		db.rowFollow, db[c.list] = {}, {}
		db[c.list].player = c.player == "on"
		if c.timers ~= "follows" then ns.SetRowLeader("totemtimers", nil) end
		if c.timers == "on" or c.timers == "off" then db[c.list].totemtimers = c.timers == "on" end
		if c.pet == "timers" then ns.SetRowLeader("petframe", "totemtimers") end
		if c.follow ~= "none" then ns.SetRowLeader("player", c.follow) end
		local said = {}
		for _, key in ipairs(ROWS) do said[#said + 1] = Ask(c.list, key) end
		return table.concat(said, " ")
	end,
	-- The Player frame's own tick wherever nothing else is set; the Totem
	-- timers' own for them and whoever follows them.
	expect = function(c)
		local own = c.timers == "on" or c.timers == "off"
		local timers = own and c.timers or c.player
		local player = c.player
		if own and (c.follow == "totemtimers" or c.follow == "petframe" and c.pet == "timers") then player = c.timers end
		local pet = c.pet == "timers" and timers or player
		return table.concat({ player, timers, pet }, " ")
	end,
})
if circle or (cells.fails or 0) > 0 then os.exit(1) end
