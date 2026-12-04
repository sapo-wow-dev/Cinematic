-- How often our SetCVar hooks check a write, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-11-30-cvar-hook-once.md):
--   python -I Tools/offline/run.py Tools/offline/cvarhookmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cvarhookmatrix.lua --base <ref>
-- The addon loaded offline with a working hooksecurefunc, and a nameplate
-- addon followed (ns.FollowOthersPlateWrites). The game's SetCVar calls
-- C_CVar.SetCVar (as Forever's Blizzard_SharedXMLBase CvarUtil.lua does) or
-- doesn't (a client where it may not). The writes: one by SetCVar, one by
-- C_CVar.SetCVar, the same write twice in a frame or in two frames, two values
-- in a frame. Each cell: how many times Core.lua's held-setting check ("SetCVar
-- hook") and the nameplate addon's ("Nameplate addon SetCVar hook") ran, from
-- the profiler's call counts. Each write checked once, by each hook: a
-- second write of the same, even in the same frame, may come from another
-- addon (the plate addon hook reads who from the call stack).
local client = arg and arg[1] or "forever"
local now = 100
local forwards = true
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	rawset(_G, "hooksecurefunc", function(a, b, c)
		local into, key, fn = _G, a, b
		if type(a) == "table" then into, key, fn = a, b, c end
		local original = into[key]
		into[key] = function(...)
			local r1, r2 = original(...)
			fn(...)
			return r1, r2
		end
	end)
	C_CVar = C_CVar or {}
	C_CVar.SetCVar = function() return true end
	C_CVar.GetCVar = function() return "1" end
	GetCVar = function() return "1" end
	SetCVar = function(name, value)
		if forwards then
			return C_CVar.SetCVar(name, type(value) == "boolean" and (value and "1" or "0") or tostring(value))
		end
	end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
assert(ns.FollowOthersPlateWrites, "no ns.FollowOthersPlateWrites")
ns.FollowOthersPlateWrites("Plater", "Plater")

local WRITES = {
	global = function() SetCVar("nameplateShowAll", "1") end, -- luacheck: ignore 113
	c = function() C_CVar.SetCVar("nameplateShowAll", "1") end, -- luacheck: ignore 113
	twice = function() SetCVar("nameplateShowAll", "1") SetCVar("nameplateShowAll", "1") end, -- luacheck: ignore 113
	frames = function() -- luacheck: ignore 113
		SetCVar("nameplateShowAll", "1")
		now = now + 0.02
		SetCVar("nameplateShowAll", "1")
	end,
	values = function() SetCVar("nameplateShowAll", "1") SetCVar("nameplateShowAll", "0") end, -- luacheck: ignore 113
}

local function Cell(c)
	forwards = c.forwards == "yes"
	now = now + 1
	ns.StartProfile(9999, true, false)
	WRITES[c.writes]()
	ns.StopProfile()
	local calls = {}
	-- (A section's parts too: since 2a418e08 the hook itself is timed ("Core.lua
	-- hook SetCVar"), so the check's own row is a part under it.)
	local function Add(list)
		for _, s in ipairs(list or {}) do
			calls[s.name] = (calls[s.name] or 0) + s.calls
			Add(s.parts or s.children)
		end
	end
	Add(ns.lastProfile.sections)
	return ("held check %d, plate addon check %d"):format(calls["SetCVar hook"] or 0,
		calls["Nameplate addon SetCVar hook"] or 0)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "cvar-hook",
	fixed = { client = client },
	dims = { { "forwards", { "yes", "no" } }, { "writes", { "global", "c", "twice", "frames", "values" } } },
	cell = Cell,
	pins = {
		{ "", "held check 2, plate addon check 2" },
		{ "writes=global", "held check 1, plate addon check 1" },
		{ "writes=c", "held check 1, plate addon check 1" },
	},
})
