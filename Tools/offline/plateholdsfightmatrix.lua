-- The game's nameplate settings the Style pages hold (PlateHealthStyle.lua: the nameplate Style,
-- HoldPlateStyle; the Nameplate Style tabs' numbers and ticks, ns.ApplyStyleHolds), picked again
-- in a fight, every state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-plate-holds-fight-change.md):
--   python -I Tools/offline/run.py Tools/offline/plateholdsfightmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/plateholdsfightmatrix.lua --base <ref>
-- Which setting (the nameplate Style, Plate size, creatures' Buffs tick); what it was (The game's,
-- or pick a) and what it's changed to (The game's, a, or b); out of a fight or in one; read at
-- once or after the fight's end. Each cell: the game's setting, "yours" (the player's own), "a"
-- or "b" (the tick: "on" or "off", yours on). The rule: a plate setting can't change in a fight
-- (Core's SecureCVar), so in one the game keeps what it had; once the fight's over the game has
-- what's picked now. (Before: a pick changed from a to b in a fight stayed a after it, till the
-- next settings change or loading screen.)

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

-- Each setting's picks: our setting's value for The game's, a and b, and how the game's reads.
local SETTINGS = {
	style = { key = "stylePlate", picks = { game = "game", a = 2, b = 4 },
		read = function()
			local v = cvars.nameplateStyle
			return v == YOURS.style and "yours" or v == "2" and "a" or v == "4" and "b" or ("other " .. tostring(v))
		end },
	size = { key = "plateGameSize", picks = { game = "game", a = 3, b = 4 },
		read = function()
			local v = cvars.nameplateSize
			return v == YOURS.size and "yours" or v == "3" and "a" or v == "4" and "b" or ("other " .. tostring(v))
		end },
	tick = { key = "plateGameNpcBuffs", picks = { game = "game", a = "off", b = "on" },
		read = function() return cvars.nameplateEnemyNpcAuraDisplay:sub(1, 1) == "1" and "on" or "off" end },
}
local function Settle()
	if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
	if ns.ApplyStyleHolds then ns.ApplyStyleHolds() end
	RunTimers()
end

-- (What's right, worked out per cell from the rule above.)
local function Label(setting, pick)
	if setting == "tick" then return (pick == "a") and "off" or "on" end
	return pick == "game" and "yours" or pick
end
local pins = {}
for setting in pairs(SETTINGS) do
	for _, from in ipairs({ "game", "a" }) do
		for _, to in ipairs({ "game", "a", "b" }) do
			pins[#pins + 1] = { ("setting=%s from=%s to=%s"):format(setting, from, to), Label(setting, to) }
			pins[#pins + 1] = { ("setting=%s from=%s to=%s fight=yes read=now"):format(setting, from, to), Label(setting, from) }
		end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
local result = Matrix.Run({
	name = "plate-holds-fight",
	fixed = { client = client },
	dims = {
		{ "setting", { "style", "size", "tick" } },
		{ "from", { "game", "a" } },
		{ "to", { "game", "a", "b" } },
		{ "fight", { "no", "yes" } },
		{ "read", { "now", "after" } },
	},
	cell = function(c)
		local s = SETTINGS[c.setting]
		-- (Fresh: out of a fight, every one The game's and let go, yours.)
		fight = false
		db.styleGeneral, db.handlePlateStyle, db.plateAuras = true, true, true
		for _, each in pairs(SETTINGS) do db[each.key] = "game" end
		Settle()
		db.savedCVars, db.cvarsLeftAlone, db.savedCVarBits = {}, {}, nil
		cvars.nameplateStyle, cvars.nameplateSize, cvars.nameplateEnemyNpcAuraDisplay = YOURS.style, YOURS.size, YOURS.tick
		-- (What it was, held out of a fight.)
		db[s.key] = s.picks[c.from]
		Settle()
		-- (Picked again, in a fight or not.)
		fight = c.fight == "yes"
		db[s.key] = s.picks[c.to]
		Settle()
		if c.read == "after" and fight then
			fight = false
			W.Fire("PLAYER_REGEN_ENABLED")
			RunTimers()
		end
		fight = false
		return s.read()
	end,
	pins = pins,
})
-- (Every one The game's again, yours.)
fight = false
for _, each in pairs(SETTINGS) do db[each.key] = "game" end
Settle()
ns.db, CinematicDB = db, db
print(("plateholdsfightmatrix %s: %d fails"):format(client, result.fails or 0))
