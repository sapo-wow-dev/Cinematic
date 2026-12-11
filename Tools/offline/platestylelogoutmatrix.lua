-- The game's nameplate Style held by the Style hub (PlateHealthStyle.lua's STYLE_SET), at
-- logout and /cine stop, every state (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-11-plate-style-logout.md):
--   python -I Tools/offline/run.py Tools/offline/platestylelogoutmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platestylelogoutmatrix.lua --base <ref>
-- Nameplate style picked or The game's; the Style hub on or off; then a logout, a
-- /cine stop or neither. Read: the game's setting, "yours" (the player's own) or
-- "ours" (the style picked). The rule (the plan 2026-12-10, the user "will adjusting our
-- game setting alter their game settings?"): every hold gives yours back as the session
-- ends, so the game's saved setting is always yours; a stop the same; else ours while held.
-- (Before: logout left ours in the game's saved settings, and a player who took Cinematic
-- out kept our style.)

local client = arg and arg[1] or "forever"
local cvars = {}
local YOURS, OURS = "0", "2"
local timers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	cvars.nameplateStyle = YOURS
	local gameGet = GetCVar
	GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCVarBool = function(name) return cvars[name] == "1" end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	InCombatLockdown = function() return false end
	-- luacheck: pop
end
local ns, W = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local function RunTimers()
	for _ = 1, 5 do
		local now = timers
		timers = {}
		for _, fn in ipairs(now) do fn() end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
local result = Matrix.Run({
	name = "plate-style-logout",
	fixed = { client = client },
	dims = {
		{ "style", { "game", "picked" } },
		{ "hub", { "on", "off" } },
		{ "then", { "none", "logout", "stop" } },
	},
	cell = function(c)
		-- (Fresh: resumed, let go, yours.)
		if ns.Resume and ns.IsSuspended and ns.IsSuspended() then ns.Resume() end
		db.stylePlate = "game"
		if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
		RunTimers()
		db.savedCVars, db.cvarsLeftAlone = {}, {}
		cvars.nameplateStyle = YOURS
		db.styleGeneral = c.hub == "on"
		db.stylePlate = c.style == "picked" and tonumber(OURS) or "game"
		if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
		RunTimers()
		if c["then"] == "logout" then
			W.Fire("PLAYER_LOGOUT")
			RunTimers()
		elseif c["then"] == "stop" then
			ns.Suspend("matrix")
			RunTimers()
		end
		local now = cvars.nameplateStyle
		return now == YOURS and "yours" or now == OURS and "ours" or ("other " .. tostring(now))
	end,
	pins = {
		{ "", "yours" },
		{ "style=picked hub=on then=none", "ours" },
	},
})
if ns.Resume and ns.IsSuspended and ns.IsSuspended() then ns.Resume() end
ns.db, CinematicDB = db, db
print(("platestylelogoutmatrix %s: %d fails"):format(client, result.fails or 0))
