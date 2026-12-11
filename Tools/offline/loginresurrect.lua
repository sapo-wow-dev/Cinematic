-- The Calm Timer at a login (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/loginresurrect.lua <forever|retail>
-- WoW Forever fires PLAYER_ALIVE at every fresh login, alive (rule
-- forever.events.player-alive-at-login, run q4a39), and the login's first
-- UNIT_HEALTH (its max health changing) came while the game had you
-- falling. Both opened the Calm Timer (ns.AfterFightCause "resurrect",
-- "fall") and kept the PRD's In Calm Timer rows up out of combat. Checks,
-- with the events in the order the game sent them: a login opens nothing;
-- a death, release and coming back still opens "resurrect"; a real fall's
-- health loss still opens "fall". PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now = 1000
local dead, ghost, falling, maxHealth = false, false, false, 648
GetTime = function() return now end
UnitIsDeadOrGhost = function(unit) return unit == "player" and (dead or ghost) end
UnitIsGhost = function(unit) return unit == "player" and ghost end
IsFalling = function() return falling end
UnitHealthMax = function(unit) return unit == "player" and maxHealth or 0 end
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
-- luacheck: pop

local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
local function Cause() return (ns.AfterFightCause()) end

-- A fresh login, as q4a39 logged it.
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
wow.Fire("PLAYER_ENTERING_WORLD", true, false)
wow.Fire("PLAYER_ALIVE")
Check(Cause() == nil, "login's PLAYER_ALIVE, alive: no Calm Timer (" .. tostring(Cause()) .. ")")
now = now + 1.5
falling, maxHealth = true, 828
wow.Fire("UNIT_HEALTH", "player")
falling = false
Check(Cause() == nil, "login's first UNIT_HEALTH (max 648 to 828) while falling: no Calm Timer (" .. tostring(Cause()) .. ")")

-- A real fall: health lost, max the same.
now = now + 100
falling = true
wow.Fire("UNIT_HEALTH", "player")
falling = false
Check(Cause() == "fall", "a fall's health loss, max the same: Calm Timer \"fall\" (" .. tostring(Cause()) .. ")")

-- Dying, releasing, coming back at the corpse.
now = now + 100
dead = true
wow.Fire("PLAYER_DEAD")
dead, ghost = false, true
wow.Fire("PLAYER_ALIVE") -- (as you release: a ghost)
Check(Cause() == nil, "PLAYER_ALIVE as a ghost: no Calm Timer yet (" .. tostring(Cause()) .. ")")
ghost = false
wow.Fire("PLAYER_UNGHOST")
Check(Cause() == "resurrect", "back to life after a death: Calm Timer \"resurrect\" (" .. tostring(Cause()) .. ")")

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
