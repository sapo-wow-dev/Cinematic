-- Respect Blizzard setting boxes: your own game options set from the page
-- (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/followgameedit.lua < /dev/null
-- ns.follow.SetGame writes one setting through ns.SetYourCVar (free: written;
-- held by CineMode: saved to put back, not written; a fight: refused), and
-- ns.follow.SetNPCNames writes the NPC Names dropdown's five settings exactly
-- as the game's own dropdown does (its table, Blizzard_SettingsDefinitions_Frame/
-- Nameplates.lua), all or none, and what it wrote reads back as the same
-- choice (ns.follow.NPCChoice). Says PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local cvars = setmetatable({ nameplateShowFriendlyPlayers = "1" }, { __index = function() return "1" end })
local fight = false
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = {
		SetCVar = function(name, value) cvars[name] = tostring(value) end,
		GetCVar = function(name) return cvars[name] end,
		GetCVarDefault = function() return "1" end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	InCombatLockdown = function() return fight end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	debugstack = function() return "Interface/AddOns/CinematicDev/Core.lua:1: in function 'WriteCVar'" end
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
ns.db.cvarsLeftAlone = ns.db.cvarsLeftAlone or {}
ns.db.savedCVars = ns.db.savedCVars or {}
local follow = ns.follow

-- 1. A box on a free setting: written, read back.
cvars.nameplateShowEnemyMinus = "1"
Check("1 free: says yes", follow.SetGame("nameplateShowEnemyMinus", false) == true)
Check("1 free: written", cvars.nameplateShowEnemyMinus == "0", cvars.nameplateShowEnemyMinus)
Check("1 free: reads off", follow.IsOn("nameplateShowEnemyMinus") == false)
follow.SetGame("nameplateShowEnemyMinus", true)
Check("1 free: back on", follow.IsOn("nameplateShowEnemyMinus") == true)

-- 2. Held by CineMode: yours saved to put back, ours stays written.
local HELD = ns.CVarSet("Offline held", "followgameedit.lua",
	{ secure = true, playerWins = true, values = { nameplateShowEnemies = "1" } })
cvars.nameplateShowEnemies = "0"
ns.ApplyCVarSet(HELD, true)
Check("2 held: ours written", cvars.nameplateShowEnemies == "1", cvars.nameplateShowEnemies)
Check("2 held: says yes", follow.SetGame("nameplateShowEnemies", false) == true)
Check("2 held: ours stays", cvars.nameplateShowEnemies == "1", cvars.nameplateShowEnemies)
Check("2 held: yours saved off", ns.db.savedCVars.nameplateShowEnemies == "0", ns.db.savedCVars.nameplateShowEnemies)
Check("2 held: the page reads yours (off)", follow.IsOn("nameplateShowEnemies") == false)
-- (q0d04: a live write let this kind of hold go, ours gone and yours nowhere.)
Check("2 held: still held after the click", ns.IsCVarHeld("nameplateShowEnemies") == true)
ns.ApplyCVarSet(HELD, false)
Check("2 let go: yours back", cvars.nameplateShowEnemies == "0", cvars.nameplateShowEnemies)

-- 3. A fight: a plate setting refused, nothing written.
fight = true
local was = cvars.nameplateShowEnemyMinions
Check("3 fight: refused", follow.SetGame("nameplateShowEnemyMinions", was ~= "1") == false)
Check("3 fight: unchanged", cvars.nameplateShowEnemyMinions == was, cvars.nameplateShowEnemyMinions)

-- 4. NPC Names: all five choices, as the game's dropdown has them.
local GAME = { -- (Blizzard's SetValue, copied as data: special, hostile, interactive, all, circles)
	{ "1", "0", "0", "0", "0" }, { "1", "1", "0", "0", "1" }, { "1", "1", "1", "0", "1" },
	{ "0", "0", "0", "1", "1" }, { "0", "0", "0", "0", "1" },
}
Check("4 order: the game's five settings", #follow.NPC_ORDER == 5 and follow.NPC_ORDER[5] == "ShowQuestUnitCircles")
fight = true
for _, cvar in ipairs(follow.NPC_ORDER) do cvars[cvar] = "9" end
Check("4 fight: refused", follow.SetNPCNames(3) == false)
local none = true
for _, cvar in ipairs(follow.NPC_ORDER) do none = none and cvars[cvar] == "9" end
Check("4 fight: none of the five written", none)
fight = false
Check("4 a choice that's none: refused", follow.SetNPCNames(6) == false)
for choice = 1, 5 do
	Check("4 choice " .. choice .. ": says yes", follow.SetNPCNames(choice) == true)
	local same = true
	for i, cvar in ipairs(follow.NPC_ORDER) do same = same and cvars[cvar] == GAME[choice][i] end
	Check("4 choice " .. choice .. ": the game's values", same)
	Check("4 choice " .. choice .. ": reads back", follow.NPCChoice(true) == choice, follow.NPCChoice(true))
end

-- 5. First setting this client has.
local realGet = GetCVar
GetCVar = function(name) if name == "nameplateShowFriendlyPlayers" then return nil end return realGet(name) end -- luacheck: ignore 111 121 122
Check("5 first this client has", follow.FirstHave({ "nameplateShowFriendlyPlayers", "nameplateShowFriends" }) == "nameplateShowFriends")
Check("5 none: nil", follow.FirstHave({ "nameplateShowFriendlyPlayers" }) == nil)
GetCVar = realGet -- luacheck: ignore 111 121 122

print(fails == 0 and "ALL PASS" or ("FAILS: " .. fails))
os.exit(fails == 0 and 0 or 1)
