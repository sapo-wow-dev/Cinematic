-- Another nameplate addon's pass over the game's plate settings (EllesmereUI,
-- Platynator, Threat Plates, Plater), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-11-29-plate-writes-known.md):
--   python -I Tools/offline/run.py Tools/offline/platewritesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platewritesmatrix.lua --base <ref>
-- A plate setting on or off when the addon loads; the game then setting its
-- stored value without a SetCVar we see (on, off, or not at all) as the
-- variables load; then the addon writing it on, off, or the same. Each cell:
-- whether Cinematic switches it back on (where its Nameplates rows show it).
-- The rule (a player 2026-11-29, 1bfd22f; release review 2026-11-29): only a
-- setting the addon itself switched from on to off goes back on.

local client = arg and arg[1] or "forever"
local cvars, timers, hooks, catching = {}, {}, {}, false
local CVAR = "nameplateShowEnemyMinions"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name:lower()] or "0" end
	SetCVar = function(name, value) cvars[name:lower()] = tostring(value) end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	-- (The stand-in's hooks do nothing: the ones FollowOthersPlateWrites sets are kept to call.)
	local Hook = hooksecurefunc
	hooksecurefunc = function(a, b, c)
		if catching and (a == "SetCVar" or b == "SetCVar") then hooks[#hooks + 1] = type(a) == "table" and c or b end
		return Hook(a, b, c)
	end
	-- luacheck: pop
end)
ns.db.handlePlates = true
local put = {}
ns.EnsurePlateRows = function(only) for key in pairs(only or {}) do put[key] = true end end
-- (Its writes come from its own folder, as the call stack says.)
local stackNow = ""
ns.Stack = function() return stackNow end
local function RunTimers()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
end

local first = true
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plate-writes",
	fixed = { client = client },
	dims = {
		{ "atLoad", { "on", "off" } },
		{ "stored", { "on", "off", "same" } },
		{ "addon", { "on", "off" } },
	},
	cell = function(c)
		cvars[CVAR:lower()] = c.atLoad == "on" and "1" or "0"
		if first then
			first = false
			catching = true
			ns.FollowOthersPlateWrites("Plater", "Plater")
			catching = false
		end
		-- (Each cell from its own load: the value at the addon's load noted, as
		-- a write by nobody watched.)
		stackNow = "[Interface/AddOns/Blizzard_Settings/Settings.lua]:1: in function"
		for _, hook in ipairs(hooks) do pcall(hook, CVAR) end
		RunTimers()
		-- (The game sets its stored value, no SetCVar seen.)
		if c.stored ~= "same" then cvars[CVAR:lower()] = c.stored == "on" and "1" or "0" end
		wow.Fire("VARIABLES_LOADED")
		wow.Fire("PLAYER_LOGIN")
		put = {}
		stackNow = "[Interface/AddOns/Plater/Plater.lua]:1: in function"
		SetCVar(CVAR, c.addon == "on" and "1" or "0")
		for _, hook in ipairs(hooks) do pcall(hook, CVAR) end
		RunTimers()
		stackNow = ""
		if #hooks == 0 then return "no hooks" end
		return put[CVAR:lower()] and "back on" or "left"
	end,
	pins = {
		{ "", "left" },
		-- (It was on just before the addon switched it off: back on.)
		{ "stored=on addon=off", "back on" },
		{ "atLoad=on stored=same addon=off", "back on" },
	},
})
