-- The Calm Timer after a death, by what the dead read says at PLAYER_DEAD
-- (Frames.lua's resurrect watcher; the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-11-resurrect-dead-event.md):
--   python -I Tools/offline/run.py Tools/offline/resurrectdeadmatrix.lua <forever|retail> < /dev/null
--   python -I Tools/audit.py diff Tools/offline/resurrectdeadmatrix.lua --base <ref>
-- Each cell: PLAYER_DEAD with UnitIsDeadOrGhost("player") reading dead, alive or a
-- secret; then, alive again, PLAYER_ALIVE or PLAYER_UNGHOST. The outcome: the after-fight
-- window's cause (ns.AfterFightCause). The rule: PLAYER_DEAD is a death whatever the
-- read says, so coming back opens "resurrect" (492e605c read it, and a secret or a
-- lagging read left the Calm Timer shut).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now = 1000
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local read = false
GetTime = function() return now end
issecretvalue = function(v) return v == SECRET end
UnitIsDeadOrGhost = function(unit) if unit == "player" then return read end return false end
UnitIsGhost = function() return false end
IsFalling = function() return false end
UnitHealthMax = function(unit) return unit == "player" and 648 or 0 end
-- (A fresh load per cell: the watcher's state starts shut each time.)
local function Load()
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
	wow.Fire("ADDON_LOADED", "Cinematic")
	wow.Fire("PLAYER_LOGIN")
	wow.Fire("PLAYER_ENTERING_WORLD", true, false)
	return ns
end
-- luacheck: pop
local READS = { dead = true, alive = false, secret = SECRET }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "resurrect-dead",
	fixed = { client = client },
	dims = { { "read", { "dead", "alive", "secret" } }, { "back", { "PLAYER_ALIVE", "PLAYER_UNGHOST" } } },
	cell = function(c)
		now = now + 1000
		read = false
		local ns = Load()
		if ns.AfterFightCause() then return "open at the start" end
		read = READS[c.read]
		wow.Fire("PLAYER_DEAD")
		read = false
		wow.Fire(c.back)
		return tostring(ns.AfterFightCause() or "shut")
	end,
	pins = {
		{ "", "resurrect" },
	},
})
