-- Another nameplate addon writing the game's plate settings (AddonSupport.lua's
-- ns.FollowOthersPlateWrites, for EllesmereUI, Platynator, Threat Plates) and
-- the Nameplates page's rows (support case 2026-11-29: "everytime i unclick
-- something in the name plates section of the game when i log back in it
-- clicks it back on"):
--   python -I Tools/offline/run.py Tools/offline/plateaddonwrite.lua [forever|retail] < /dev/null
-- A: you switch Enemies off in the game's options, then the addon writes
--    plate settings at login: Enemies stays off (it went back on till then).
-- B: the addon itself switches Enemies off: back on (its row is ticked).
-- C: the addon switches Friendly NPCs on and off again in one pass, which
--    was on before: back on.

local client = arg and arg[1] or "forever"
local cvars, hooks, timers = {}, {}, {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name:lower()] or "0" end -- (as the stand-in: "0" for the rest)
	SetCVar = function(name, value)
		cvars[name:lower()] = tostring(value)
		for _, fn in ipairs(hooks) do fn(name, value) end
	end
	hooksecurefunc = function(a, b, c)
		if a == "SetCVar" then hooks[#hooks + 1] = b
		elseif type(a) == "table" and b == "SetCVar" then -- (C_CVar: same writes, the stand-in has one)
			local _ = c
		end
	end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	-- luacheck: pop
end
for _, name in ipairs({ "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyPlayers",
	"nameplateShowFriendlyNPCs", "nameplateShowFriends", "nameplateShowFriendlyPlayers" }) do
	cvars[name:lower()] = "1"
end
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
local db = ns.db
db.handlePlates = true
db.plateAlwaysEnemies, db.plateAlwaysFriendlyNPCs = true, true

local stack = "game"
ns.Stack = function() return stack end
ns.FollowOthersPlateWrites("Platynator", "Platynator")

local function RunTimers()
	while #timers > 0 do
		local list = timers
		timers = {}
		for _, fn in ipairs(list) do fn() end
	end
end
local function ByAddon(name, value)
	stack = "Interface/AddOns/Platynator/Core.lua:10"
	SetCVar(name, value)
	stack = "game"
end

local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end

-- A
SetCVar("nameplateShowEnemies", "0") -- (the game's options)
ByAddon("nameplateShowEnemies", "0")
ByAddon("nameplateShowAll", "1")
RunTimers()
Check(GetCVar("nameplateShowEnemies") == "0", "A: Enemies you switched off stays off after the addon's write")

-- B
SetCVar("nameplateShowEnemies", "1")
ByAddon("nameplateShowEnemies", "0")
RunTimers()
Check(GetCVar("nameplateShowEnemies") == "1", "B: Enemies the addon switched off is back on (row ticked)")

-- C
ByAddon("nameplateShowFriendlyNPCs", "0")
ByAddon("nameplateShowFriendlyNPCs", "1")
ByAddon("nameplateShowFriendlyNPCs", "0")
RunTimers()
Check(GetCVar("nameplateShowFriendlyNPCs") == "1", "C: Friendly NPCs, on before the addon's pass, back on")

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
