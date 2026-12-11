-- A held nameplate setting of the Style pages (PlateHealthStyle.lua: the nameplate Style, Plate
-- size) changed outside Cinematic, by whom, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-plate-holds-settings-only.md):
--   python -I Tools/offline/run.py Tools/offline/platesettingsonlymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platesettingsonlymatrix.lua --base <ref>
-- Which setting (the nameplate Style, Plate size), held at our pick; changed by the game's own
-- Settings window (Blizzard_Settings* in the stack), another addon, or a /run; read at once,
-- after a later settings change, or after a logout and the next login. Each cell: our setting
-- (picked or game) and the game's (ours, or changed: the new value). The rule (the user,
-- checkup 2026-12-11): only the game's own Settings window turns our pick to The game's for good;
-- any other writer only lets the hold go for the session (yours stands till the next login, then
-- ours again), as before b5bb7995. (Before: any writer turned our pick to The game's for good.)

local client = arg and arg[1] or "forever"
local cvars = {}
local YOURS = { style = "0", size = "1" }
local OURS = { style = "2", size = "3" }
local CHANGED = { style = "1", size = "4" }
local CVAR = { style = "nameplateStyle", size = "nameplateSize" }
local KEY = { style = "stylePlate", size = "plateGameSize" }
local STACKS = {
	settings = "Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Setting.lua:286: in function 'SetValueDerived'",
	addon = "Interface/AddOns/SomePlates/Core.lua:12: in function 'Apply'",
	run = "[string \"SetCVar(\"nameplateStyle\", 1)\"]:1: in main chunk",
}
local stackNow = ""
local timers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	cvars.nameplateStyle, cvars.nameplateSize = YOURS.style, YOURS.size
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
	-- (Who wrote it: the cell's writer.)
	debugstack = function() return stackNow end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	InCombatLockdown = function() return false end
	-- luacheck: pop
end
local ns, W = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
-- (Nameplates' own switch, the plate looks' feature since 813c496b: off on a fresh
-- install till a profile's picked.)
db.handlePlates = true
local function RunTimers()
	for _ = 1, 5 do
		local now = timers
		timers = {}
		for _, fn in ipairs(now) do fn() end
	end
end
local function Settle()
	if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
	if ns.ApplyStyleHolds then ns.ApplyStyleHolds() end
	RunTimers()
end

local Matrix = dofile("Tools/offline/matrix.lua")
local result = Matrix.Run({
	name = "plate-settings-only",
	fixed = { client = client },
	dims = {
		{ "setting", { "style", "size" } },
		{ "writer", { "settings", "addon", "run" } },
		{ "read", { "now", "later", "relogin" } },
	},
	cell = function(c)
		-- (Fresh: every one The game's and let go, yours.)
		stackNow = ""
		db.styleGeneral, db.handlePlateStyle = true, true
		db.stylePlate, db.plateGameSize = "game", "game"
		Settle()
		db.savedCVars, db.cvarsLeftAlone = {}, {}
		cvars.nameplateStyle, cvars.nameplateSize = YOURS.style, YOURS.size
		-- (Held at our pick.)
		db[KEY[c.setting]] = tonumber(OURS[c.setting])
		Settle()
		-- (Changed outside Cinematic.)
		stackNow = STACKS[c.writer]
		SetCVar(CVAR[c.setting], CHANGED[c.setting])
		stackNow = ""
		RunTimers()
		if c.read == "later" then
			Settle()
		elseif c.read == "relogin" then
			W.Fire("PLAYER_LOGOUT")
			RunTimers()
			W.Fire("PLAYER_LOGIN")
			Settle()
		end
		local now = cvars[CVAR[c.setting]]
		local game = now == YOURS[c.setting] and "yours" or now == OURS[c.setting] and "ours"
			or now == CHANGED[c.setting] and "changed" or tostring(now)
		return ("setting=%s game=%s"):format(db[KEY[c.setting]] == "game" and "game" or "picked", game)
	end,
	pins = {
		-- (The game's Settings window: yours for good.)
		{ "writer=settings", "setting=game game=changed" },
		-- (Anyone else: yours stands for the session, ours still picked; the next login holds it again.)
		{ "writer=addon", "setting=picked game=changed" },
		{ "writer=run", "setting=picked game=changed" },
		{ "writer=addon read=relogin", "setting=picked game=ours" },
		{ "writer=run read=relogin", "setting=picked game=ours" },
	},
})
db.stylePlate, db.plateGameSize = "game", "game"
Settle()
ns.db, CinematicDB = db, db
print(("platesettingsonlymatrix %s: %d fails"):format(client, result.fails or 0))
