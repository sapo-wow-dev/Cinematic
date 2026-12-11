-- The game's nameplate settings the Style pages hold (PlateHealthStyle.lua: the nameplate Style,
-- the Nameplate Style tabs' numbers and ticks), let go by /cine stop (ns.Suspend: /cine panic, or
-- an error stop) in a fight or out of one, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-plate-holds-release-fight.md):
--   python -I Tools/offline/run.py Tools/offline/platereleasefightmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platereleasefightmatrix.lua --base <ref>
-- Which setting (the nameplate Style, Plate size, creatures' Buffs tick); held (pick a) or The
-- game's; the stop out of a fight or in one; read at once or after the fight's end. Each cell:
-- the game's setting, "yours" or "a". The rule: a stop gives yours back; in a fight the game
-- keeps ours (a plate setting can't change then) and yours comes back as the fight ends.
-- (A logout in a fight: nothing an addon can write then, and no "after" in that session: the
-- card's Risk.)

local client = arg and arg[1] or "forever"
local cvars = {}
local fight = false
local timers = {}
local YOURS = { style = "0", size = "1", tick = "110" }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	cvars.nameplateStyle, cvars.nameplateSize, cvars.nameplateEnemyNpcAuraDisplay = YOURS.style, YOURS.size, YOURS.tick
	local gameGet = GetCVar
	GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCVarBool = function(name) return cvars[name] == "1" end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	C_CVar.GetCVarBitfield = function(name, index)
		local v = cvars[name]
		if type(v) ~= "string" or #v < index then return nil end
		return v:sub(index, index) == "1"
	end
	C_CVar.SetCVarBitfield = function(name, index, on)
		local v = cvars[name]
		cvars[name] = v:sub(1, index - 1) .. (on and "1" or "0") .. v:sub(index + 1)
	end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	InCombatLockdown = function() return fight end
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

local SETTINGS = {
	style = { key = "stylePlate", a = 2, read = function() return cvars.nameplateStyle == YOURS.style and "yours"
		or cvars.nameplateStyle == "2" and "a" or ("other " .. tostring(cvars.nameplateStyle)) end },
	size = { key = "plateGameSize", a = 3, read = function() return cvars.nameplateSize == YOURS.size and "yours"
		or cvars.nameplateSize == "3" and "a" or ("other " .. tostring(cvars.nameplateSize)) end },
	tick = { key = "plateGameNpcBuffs", a = "off", read = function()
		return cvars.nameplateEnemyNpcAuraDisplay:sub(1, 1) == "1" and "yours" or "a" end },
}
local function Settle()
	if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
	if ns.ApplyStyleHolds then ns.ApplyStyleHolds() end
	RunTimers()
end
local Print = ns.Print

local Matrix = dofile("Tools/offline/matrix.lua")
local result = Matrix.Run({
	name = "plate-release-fight",
	fixed = { client = client },
	dims = {
		{ "setting", { "style", "size", "tick" } },
		{ "held", { "no", "yes" } },
		{ "fight", { "no", "yes" } },
		{ "read", { "now", "after" } },
	},
	cell = function(c)
		local s = SETTINGS[c.setting]
		ns.Print = function() end
		-- (Fresh: running, out of a fight, every one The game's and let go, yours.)
		fight = false
		if ns.IsSuspended() then ns.Resume() end
		db.styleGeneral, db.handlePlateStyle, db.plateAuras = true, true, true
		for _, each in pairs(SETTINGS) do db[each.key] = "game" end
		Settle()
		db.savedCVars, db.cvarsLeftAlone, db.savedCVarBits = {}, {}, nil
		cvars.nameplateStyle, cvars.nameplateSize, cvars.nameplateEnemyNpcAuraDisplay = YOURS.style, YOURS.size, YOURS.tick
		if c.held == "yes" then
			db[s.key] = s.a
			Settle()
		end
		fight = c.fight == "yes"
		ns.Suspend("platereleasefightmatrix")
		RunTimers()
		if c.read == "after" and fight then
			fight = false
			W.Fire("PLAYER_REGEN_ENABLED")
			RunTimers()
		end
		fight = false
		ns.Print = Print
		return s.read()
	end,
	pins = {
		{ "", "yours" },
		{ "held=yes fight=yes read=now", "a" },
	},
})
fight = false
if ns.IsSuspended() then ns.Resume() end
for _, each in pairs(SETTINGS) do db[each.key] = "game" end
Settle()
ns.db, CinematicDB = db, db
print(("platereleasefightmatrix %s: %d fails"):format(client, result.fails or 0))
