-- Enemy nameplates in dungeons and raids, CineMode holding them on there too
-- (ns.plates.ENEMY_CVARS). The audit kit's matrix; fix card
-- Tools/audits/2026-12-12-dungeon-enemy-plates.md:
--   python -I Tools/offline/run.py Tools/offline/dungeonenemymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/dungeonenemymatrix.lua forever --base <ref>
-- The real plate pass and held settings on a stand-in game (as
-- friendretakematrix.lua); plate settings refused in a fight to our code, all
-- of them (the strictest case).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ENEMY = { "nameplateShowEnemies", "nameplateShowEnemyMinus", "nameplateShowEnemyPets" }
local FRIEND = { "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs", "nameplateShowAll" }
local cvars, now, cine, fight, place = {}, 1000, false, false, nil
local timers, W = {}, nil

local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
	W = w
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return gameGet(name)
	end
	C_CVar.SetCVar = function(name, value)
		if fight and name:find("^nameplate") then return end
		local was = cvars[name]
		cvars[name] = tostring(value)
		if was ~= cvars[name] then W.Fire("CVAR_UPDATE", name, cvars[name]) end
	end
	GetCVar = C_CVar.GetCVar
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	IsInGroup = function() return false end
	IsInInstance = function() return false, "none" end
end)
-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off, as for
-- players who had Cinematic before it.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followGameNames = false, false, false
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
ns.PlateSuffix = function() return place end
ns.GetPlaceType = function() return place and "dungeon" or nil end

local function Pass()
	for _ = 1, 16 do
		now = now + 0.5
		local due = timers
		timers = {}
		for _, fn in ipairs(due) do fn() end
		ns.UpdatePlates(cine, 0.5)
		if cine ~= ns.lastCinematic then
			ns.lastCinematic = cine
			ns.plates.FriendsYours(cine)
		end
	end
end
local function Fight(on)
	-- (As Core.lua: the plates up, or let go, just before the lockdown.)
	if on then ns.ShowPlatesNow() end
	fight = on
	W.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local function Read(list)
	local out = ""
	for _, name in ipairs(list) do out = out .. tostring(cvars[name]) end
	return out
end
local ROWS = { "NearbyEnemies", "EnemyNPCs", "NeutralNPCs", "Enemies", "EnemyMinions", "EnemyMinor", "NeutralMinor",
	"Friends", "FriendlyNPCs", "FriendlyMinions", "GroupMembers", "GroupMinions", "MyPet", "QuestMobs", "ServiceNPCs",
	"YourTarget", "YourMouseover", "PartMarker" }
local HEADS = {}
for key in pairs(ns.db) do
	for _, row in ipairs(ROWS) do
		if type(key) == "string" and key:find("^plate") and key:sub(-#row) == row and type(ns.db[key]) == "boolean" then
			HEADS[key] = true
		end
	end
end
local function Reset(c)
	fight, cine, place = false, false, nil
	ns.db.handlePlates = true
	ns.db.calmTime = 0 -- (else a fight's plates stay up into the next cell)
	Pass()
	for key in pairs(HEADS) do ns.db[key] = false end
	ns.db.plateAlwaysEnemyNPCs = c.rows == "kept"
	ns.db.plateCombatEnemyNPCs = true
	ns.db.plateInstanceFriends, ns.db.plateInstanceFriendlyMinions, ns.db.plateInstanceFriendlyNPCs =
		c.friends, c.friends, c.friends
	ns.db.cvarsLeftAlone, ns.db.savedCVars = {}, {}
	if ns.BumpSettings then ns.BumpSettings() end
	Pass()
	for _, name in ipairs(ENEMY) do SetCVar(name, c.own == "on" and "1" or "0") end
	for _, name in ipairs(FRIEND) do SetCVar(name, "1") end
	Pass()
end

local Matrix = dofile("Tools/offline/matrix.lua")
local DIMS = {
	{ "own", { "on", "off" } },
	{ "rows", { "kept", "none" } },
	{ "friends", { "hide", "show" } },
	{ "place", { "world", "dungeon" } },
	{ "way", { "stay", "fight", "fightexit", "cross", "switch", "key", "keep" } },
}
local function Run(c, list)
	Reset(c)
	place = c.place == "dungeon" and "Instances" or nil
	Pass()
	local seen = { "out " .. Read(list) }
	if c.way == "keep" then ns.KeepYourCVar(ENEMY[1]) end
	cine = true
	Pass()
	seen[#seen + 1] = "cine " .. Read(list)
	if c.way == "fight" then
		Fight(true)
	elseif c.way == "fightexit" then
		ns.ShowPlatesNow()
		ns.plates.LetGoForFight()
		cine = false
		Fight(true)
	elseif c.way == "cross" then
		place = not place and "Instances" or nil
	elseif c.way == "switch" then
		ns.db.handlePlates = false
		if ns.BumpSettings then ns.BumpSettings() end
	elseif c.way == "key" then
		SetCVar(ENEMY[1], "0")
	end
	Pass()
	seen[#seen + 1] = "mid " .. Read(list)
	if fight then
		Fight(false)
		cine = true
		Pass()
		seen[#seen + 1] = "after " .. Read(list)
	end
	cine = false
	Pass()
	seen[#seen + 1] = "end " .. Read(list)
	return table.concat(seen, ", ")
end

-- The enemy settings: enemies, minor, pets (1 on).
Matrix.Run({
	name = "dungeon-enemies",
	fixed = { client = client },
	dims = DIMS,
	cell = function(c) return Run(c, ENEMY) end,
	expect = function(c)
		local own = c.own == "on" and "111" or "000"
		local keep = c.way == "keep"
		local function Held(dungeon, fighting)
			-- (Every plate faded out in a dungeon: nameplateShowEnemies off on top, out of fights.)
			local first = keep and own:sub(1, 1) or "1"
			if dungeon and c.rows == "none" and not fighting and not keep then first = "0" end
			return first .. "11"
		end
		local dungeon = c.place == "dungeon"
		local held = Held(dungeon)
		local out = { "out " .. own, "cine " .. held }
		local mid, last = held, own
		if c.way == "fight" then mid = Held(dungeon, true)
		elseif c.way == "fightexit" or c.way == "switch" then mid = own
		elseif c.way == "cross" then mid = Held(not dungeon)
		elseif c.way == "key" and c.own == "on" and held:sub(1, 1) == "1" then last = "011" end -- (yours from then on)
		out[#out + 1] = "mid " .. mid
		-- (After a fight: back to what the place holds. Before 35d028d3 (Respect Blizzard setting) a fight
		-- CineMode stayed on through left the faded plates switched on after it; the user's OK 2026-12-17.)
		if c.way == "fight" or c.way == "fightexit" then out[#out + 1] = "after " .. held end
		out[#out + 1] = "end " .. last
		return table.concat(out, ", ")
	end,
})
-- The friendly ones and the all-plates switch: pinned by the old code's
-- answer (audit.py diff: no cell of this one may change).
Matrix.Run({
	name = "dungeon-friends",
	fixed = { client = client },
	dims = DIMS,
	cell = function(c) return Run(c, FRIEND) end,
	expect = function(c)
		local dungeon, shown = c.place == "dungeon", c.friends == "show"
		local function Held(inDungeon)
			if not inDungeon then return "111" end
			if c.rows == "none" or not shown then return "001" end
			return "111"
		end
		local held = Held(dungeon)
		local mid = held
		if c.way == "fight" and dungeon then mid = shown and "111" or "001"
		elseif c.way == "fightexit" then
			-- (As before this fix: ones a dungeon hides stay off through that fight.)
			mid = (dungeon and not shown) and "001" or "111"
		elseif c.way == "switch" then mid = "111"
		elseif c.way == "cross" then mid = Held(not dungeon) end
		return "out 111, cine " .. held .. ", mid " .. mid
			.. ((c.way == "fight" or c.way == "fightexit") and ", after " .. held or "") .. ", end 111"
	end,
})
-- luacheck: pop
