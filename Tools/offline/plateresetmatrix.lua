-- Reset Cinematic gives back the game's nameplate settings the Style pages hold (PlateHealthStyle.lua:
-- the nameplate Style, the Nameplate Style page's numbers and ticks), every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-31-plate-holds-reset.md):
--   python -I Tools/offline/run.py Tools/offline/plateresetmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/plateresetmatrix.lua --base <ref>
-- Reset Settings or Reset Everything; which setting (the nameplate Style, Plate size, a cast bar
-- tick); held (no: The game's; yes: a pick held; left: The game's, with yours still noted from a
-- logout in a fight); a built-in profile or your own; a settings change between the reset and its
-- reload or none; read at once, after a calm reload's logout or after one in a fight ("Type /reload
-- to finish" lets a fight start first). Each cell: the game's setting, "yours" or "ours", and the
-- pick the reset's saved copy of your own profile has ("pick=game" where it keeps none).
-- The rule: after a reset the setting is yours, always; Reset Settings keeps your own profile's pick.
-- (cvarresetmatrix.lua has the same for the settings kept in savedCVars alone.)

local client = arg and arg[1] or "forever"
local cvars = {}
local fight = false
local clock = dofile("Tools/offline/checkkit.lua").Clock()
clock.keepErrors = true -- (the time of day tint's timer trips on the stand-in: not this test's)
local YOURS = { style = "0", size = "1", tick = "11000" } -- (the ticks: Spell Name and Spell Icon)
local function Install(...)
	clock.Install(...)
	-- luacheck: push ignore 111 112 113 121 122
	cvars.nameplateStyle, cvars.nameplateSize, cvars.nameplateCastBarDisplay = YOURS.style, YOURS.size, YOURS.tick
	local gameGet = GetCVar
	GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	-- (Style and Size are the game's secure ones: refused in a fight, Tools/engine/api/forever-cvars.txt.)
	SetCVar = function(name, value)
		if fight and (name == "nameplateStyle" or name == "nameplateSize") then return end
		cvars[name] = tostring(value)
	end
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
	CopyTable = function(t)
		local copy = {}
		for k, v in pairs(t) do copy[k] = type(v) == "table" and CopyTable(v) or v end
		return copy
	end
	InCombatLockdown = function() return fight end
	-- luacheck: pop
end
local ns, W = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.Reload = function() end
ns.ResetLayouts = function() return true end
local db = ns.db
local function RunTimers() clock.RunWaiting(5) end

local SETTINGS = {
	style = { key = "stylePlate", cvar = "nameplateStyle", pick = 2, ours = "2" },
	size = { key = "plateGameSize", cvar = "nameplateSize", pick = 3, ours = "3" },
	tick = { key = "plateGameCastAtYou", cvar = "nameplateCastBarDisplay", pick = "on", ours = "11001" },
}
local function Settle()
	ns.RefreshPlateHealthStyle()
	ns.ApplyStyleHolds()
	RunTimers()
end
-- (Running, out of a fight, no reset under way, every one The game's and let go, yours.)
local function Fresh()
	fight = false
	ns.db, CinematicDB = db, db -- luacheck: ignore 111
	ns.resetUnderWay = nil
	db.handlePlates, db.styleGeneral, db.handlePlateStyle, db.plateCastStyle = true, true, true, true
	for _, each in pairs(SETTINGS) do db[each.key] = "game" end
	Settle()
	db.savedCVars, db.cvarsLeftAlone, db.savedCVarBits = {}, {}, nil
	for name, each in pairs(SETTINGS) do cvars[each.cvar] = YOURS[name] end
end
local live, profiles = db.liveProfile, db.profiles
db.offUntilPicked = nil -- (a profile picked: with none, a fresh install saves nothing into one)
local Print = ns.Print

local Matrix = dofile("Tools/offline/matrix.lua")
local result = Matrix.Run({
	name = "plate-holds-reset",
	fixed = { client = client },
	dims = {
		{ "reset", { "settings", "everything" } },
		{ "setting", { "style", "size", "tick" } },
		{ "held", { "no", "yes", "left" } },
		{ "profile", { "builtin", "own" } },
		{ "change", { "no", "yes" } },
		{ "read", { "sameframe", "calmlogout", "fightlogout" } },
	},
	cell = function(c)
		local s = SETTINGS[c.setting]
		ns.Print = function() end
		Fresh()
		db.liveProfile = c.profile == "own" and "Mine" or live
		db.profiles = c.profile == "own" and { Mine = {} } or {}
		if c.held == "yes" then
			db[s.key] = s.pick
			Settle()
			if cvars[s.cvar] ~= s.ours then return "not held: " .. tostring(cvars[s.cvar]) end
		elseif c.held == "left" then
			cvars[s.cvar] = s.ours
			if c.setting == "tick" then
				db.savedCVarBits = { [s.cvar] = { [5] = false } }
			else
				db.savedCVars[s.cvar] = YOURS[c.setting]
			end
		end
		local ok, err = pcall(ns.ResetAddon, c.reset == "settings")
		if not ok then return "error: " .. tostring(err) end
		-- (What the game saves of your own profile: read before anything else touches it.)
		local mine = CinematicDB and CinematicDB.profiles and CinematicDB.profiles.Mine
		local kept = mine and mine[s.key] or "game"
		if c.change == "yes" then
			ns.BumpSettings()
			Settle()
		end
		if c.read ~= "sameframe" then
			RunTimers()
			fight = c.read == "fightlogout"
			W.Fire("PLAYER_LOGOUT")
			RunTimers()
		end
		fight = false
		ns.Print = Print
		local now = cvars[s.cvar]
		return ("%s pick=%s"):format(now == YOURS[c.setting] and "yours" or now == s.ours and "ours" or "other " .. now,
			kept == s.pick and "kept" or tostring(kept))
	end,
	pins = {
		{ "", "yours pick=game" },
		{ "reset=settings held=yes profile=own", "yours pick=kept" },
	},
})
Fresh()
db.liveProfile, db.profiles = live, profiles
print(("plateresetmatrix %s: %d fails"):format(client, result.fails or 0))
