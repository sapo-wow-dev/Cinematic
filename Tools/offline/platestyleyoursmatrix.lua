-- The game's nameplate Style held by the Style hub (PlateHealthStyle.lua's STYLE_SET), changed by
-- the player in the game's own Options, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-plate-style-yours-wins.md):
--   python -I Tools/offline/run.py Tools/offline/platestyleyoursmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platestyleyoursmatrix.lua --base <ref>
-- Nameplate style picked or The game's; the player changing the game's setting in its Options
-- or not; read at once, or after a logout and the next login. Each cell: our setting (game or
-- picked) and the game's (yours, ours or changed: the player's new pick). The rule (the plan
-- 2026-12-10): your change wins for good: ours turns to The game's, so the next login leaves
-- yours alone. (Before: it won till the logout; the next login took ours back over it.)

local client = arg and arg[1] or "forever"
local cvars = {}
local YOURS, OURS, CHANGED = "0", "2", "1"
local timers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	cvars.nameplateStyle = YOURS
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.SetCVar = function(name, value) cvars[name] = tostring(value) end
	C_CVar.GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = C_CVar.GetCVar
	GetCVarBool = function(name) return cvars[name] == "1" end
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
	-- (Your change: from the game's options, not the addon.)
	debugstack = function() return "Interface/AddOns/Blizzard_Settings/Options.lua:1: in function 'SetValue'" end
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
	name = "plate-style-yours",
	fixed = { client = client },
	dims = {
		{ "style", { "game", "picked" } },
		{ "change", { "none", "yours" } },
		{ "read", { "now", "relogin" } },
	},
	cell = function(c)
		db.stylePlate = "game"
		if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
		RunTimers()
		db.savedCVars, db.cvarsLeftAlone = {}, {}
		cvars.nameplateStyle = YOURS
		db.styleGeneral = true
		db.stylePlate = c.style == "picked" and tonumber(OURS) or "game"
		if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
		RunTimers()
		if c.change == "yours" then
			SetCVar("nameplateStyle", CHANGED)
			RunTimers()
		end
		if c.read == "relogin" then
			W.Fire("PLAYER_LOGOUT")
			RunTimers()
			W.Fire("PLAYER_LOGIN")
			if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
			RunTimers()
		end
		local now = cvars.nameplateStyle
		local game = now == YOURS and "yours" or now == OURS and "ours" or now == CHANGED and "changed" or tostring(now)
		return ("setting=%s game=%s"):format(db.stylePlate == "game" and "game" or "picked", game)
	end,
	pins = {
		{ "style=game change=none", "setting=game game=yours" },
		{ "style=game change=yours", "setting=game game=changed" },
		-- (Held now; at the logout yours back, at the next login ours again: what's read.)
		{ "style=picked change=none", "setting=picked game=ours" },
		{ "style=picked change=yours", "setting=game game=changed" },
	},
})
ns.db, CinematicDB = db, db
print(("platestyleyoursmatrix %s: %d fails"):format(client, result.fails or 0))
