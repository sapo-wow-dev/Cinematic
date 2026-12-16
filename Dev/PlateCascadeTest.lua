-- /cine debug platecascade (dev copy only): does the game rewrite a plate kind's
-- pets, guardians and totems when its Minions setting changes? btpsupport's
-- put-back failed twice the same way (q0b35, q9138: EnemyTotems and
-- FriendlyPlayerPets 0 to 1, FriendlyPlayerGuardians and FriendlyPlayerTotems 1
-- to 0). In q9138 the crowd set read them as already 1 the moment it took hold
-- (02:18:17.06, "1 -> 1") and, as it let go, the game wrote 0 to two of them that
-- Cinematic had written 1 (console lines at 02:19:09). Not known: whether the
-- game does it when its Minions setting is written. This writes only the
-- game's own settings, one pair at a time, and reads the other three after
-- each write; your values are put back last (parent first, then the three).
--   enemy    nameplateShowEnemyMinions -> its pets, guardians, totems
--   friendly nameplateShowFriendlyPlayerMinions -> its pets, guardians, totems
-- Each: a known start (parent 0, kids 1 0 1), parent to 1, kids read at 0.2 s
-- and 1 s; kids put to 1 0 1 again, parent to 0, kids read the same way.
local _, ns = ...
local Steps = ns.TestSteps

local PAIRS = {
	{ key = "enemy", parent = "nameplateShowEnemyMinions",
		kids = { "nameplateShowEnemyPets", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems" } },
	{ key = "friendly", parent = "nameplateShowFriendlyPlayerMinions",
		kids = { "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" } },
}
local START = { "1", "0", "1" }
local cvars = {}
for _, p in ipairs(PAIRS) do
	cvars[#cvars + 1] = p.parent
	for _, k in ipairs(p.kids) do cvars[#cvars + 1] = k end
end

local function Read(p)
	local out = {}
	for i, k in ipairs(p.kids) do out[i] = tostring(GetCVar(k)) end
	return table.concat(out, " ")
end
local function Write(name, value) return pcall(SetCVar, name, value) end
local function Kids(p, values)
	for i, k in ipairs(p.kids) do Write(k, values[i]) end
end

local function Pair(r, p)
	if GetCVar(p.parent) == nil then return r:Skip(p.parent .. " isn't on this client") end
	r:Keep("cascade:" .. p.key, { parent = GetCVar(p.parent), kids = Read(p) })
	-- (A known start: the parent off first, then the kids.)
	Write(p.parent, "0")
	r:Sleep(0.5)
	Kids(p, START)
	r:Sleep(0.5)
	local start = Read(p)
	r:Verdict(start == table.concat(START, " ") and tostring(GetCVar(p.parent)) == "0",
		("%s: the start holds: parent %s, kids %s (asked 0 and 1 0 1)"):format(p.key, tostring(GetCVar(p.parent)), start))
	-- Parent on.
	Write(p.parent, "1")
	r:Sleep(0.2)
	local up1 = Read(p)
	r:Sleep(0.8)
	local up2 = Read(p)
	r:Log(("%s parent 0 -> 1: kids %s -> %s at 0.2 s -> %s at 1 s"):format(p.key, start, up1, up2))
	r:Verdict(true, ("%s: the game %s its kids when the parent went on (%s -> %s)"):format(p.key,
		up2 == start and "left" or "REWROTE", start, up2))
	-- Parent off, from the same kids.
	Kids(p, START)
	r:Sleep(0.5)
	local before = Read(p)
	Write(p.parent, "0")
	r:Sleep(0.2)
	local dn1 = Read(p)
	r:Sleep(0.8)
	local dn2 = Read(p)
	r:Log(("%s parent 1 -> 0: kids %s -> %s at 0.2 s -> %s at 1 s"):format(p.key, before, dn1, dn2))
	r:Verdict(true, ("%s: the game %s its kids when the parent went off (%s -> %s)"):format(p.key,
		dn2 == before and "left" or "REWROTE", before, dn2))
end

-- Yours back: the parent first, then the three (the order that can't be undone by the game).
local function Back(extra)
	local did = {}
	for _, p in ipairs(PAIRS) do
		local kept = type(extra) == "table" and extra["cascade:" .. p.key]
		if type(kept) == "table" and kept.parent ~= nil and not InCombatLockdown() then
			Write(p.parent, kept.parent)
			local values = {}
			for v in tostring(kept.kids):gmatch("%S+") do values[#values + 1] = v end
			Kids(p, values)
			did[#did + 1] = p.key
		end
	end
	return #did > 0 and ("the " .. table.concat(did, " and ") .. " minion plate settings") or nil
end

local steps = {
	{ key = "setup", title = "out of a fight, CineMode off", run = function(r)
		if not Steps.Need(r, "outOfFight") then return r:Abort("in a fight: plate settings can't change") end
		Steps.Cine(r, false)
	end },
}
for _, p in ipairs(PAIRS) do
	steps[#steps + 1] = { key = p.key, title = p.key .. " minions and their kids", handsOff = true, run = function(r) Pair(r, p) end }
end
steps[#steps + 1] = { key = "back", title = "yours back", handsOff = true, run = function(r)
	local extra = ns.db and CinematicDB.plateCascadeTestUndo and CinematicDB.plateCascadeTestUndo.extra
	local said = Back(extra)
	r:Sleep(1)
	for _, p in ipairs(PAIRS) do
		local kept = extra and extra["cascade:" .. p.key]
		if kept then
			r:Verdict(tostring(GetCVar(p.parent)) == tostring(kept.parent) and Read(p) == kept.kids,
				("%s back as it was: parent %s, kids %s (was %s, %s)"):format(p.key, tostring(GetCVar(p.parent)), Read(p),
					tostring(kept.parent), tostring(kept.kids)))
		end
	end
	r:Log("put back: " .. tostring(said))
end }

ns.TestKit.Define({
	name = "platecascade",
	key = "plateCascadeTest",
	title = "Minions and their kids",
	about = "does the game rewrite a plate kind's pets, guardians and totems when its Minions setting changes",
	needs = "Out of a fight",
	gamepad = false,
	cvars = cvars,
	putBack = Back,
	steps = steps,
})
