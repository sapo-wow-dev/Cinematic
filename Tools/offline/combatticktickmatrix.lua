-- Your tick in the game's Combat options stays (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-21-combat-text-your-tick.md):
--   python -I Tools/offline/run.py Tools/offline/combatticktickmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/combatticktickmatrix.lua --base <ref>
-- The user, 2026-12-21: Damage under Text on Target, ticked in the game's options, went back off at
-- once while Combat Text Style drew Your damage. The game's Damage numbers
-- (floatingCombatTextCombatDamage_v2) held by Combat Text Style's kept set (row Cinematic's: off;
-- Game's: on), CineMode's combat text off holding them too or not, then a write by
--   tick      the game's Settings window (its code in the stack): your choice, the value stands and the
--             row turns to The game's (ticked) or None (unticked)
--   defaults  the window's Defaults button (SettingsPanel:CheckIsSettingDefaults() true): written back
--   addon     another addon's code: written back (as before)
--   console   no Lua at all (a /console): written back
-- The setting read after the page's refresh and its timers, and the row it left.

local client = arg and arg[1] or "forever"
local DAMAGE = "floatingCombatTextCombatDamage_v2"
local OLD = "floatingCombatTextCombatDamage"
local cvars = { Sound_MusicVolume = "1", Sound_EnableMusic = "1" }
local timers = {}
local stackOf = ""
local defaultsNow = false

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = {
		SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end,
		GetCVar = function(name) return cvars[name] end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	SettingsPanel = { CheckIsSettingDefaults = function() return defaultsNow end }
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
	debugstack = function()
		if stackOf ~= "" then return stackOf end
		return "Interface/AddOns/CinematicDev/Core.lua:1: in function 'WriteCVar'"
	end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local function RunTimers()
	for _ = 1, 5 do
		local now = timers
		timers = {}
		for _, fn in ipairs(now) do fn() end
	end
end
local cineSet
for _, set in ipairs(ns.cvarSets) do
	if set.label == "Combat text off" then cineSet = set end
end
-- (CineMode's own is gone since 2026-12-28: a second set of the test's in its place, so two still hold one setting.)
if not cineSet then
	cineSet = ns.CVarSet("Combat text off", "the test's own", { playerWins = true, values = { [DAMAGE] = "0", [OLD] = "0" } })
end
local pageOn = false
ns.StyleOn = function(key) return key == "combatTextStyle" and pageOn end
ns.MasterOff = function() return false end
local db = ns.db

local STACKS = {
	tick = "[Interface/AddOns/Blizzard_SettingsDefinitions_Frame/Mainline/CombatOverrides.lua]:166: in function 'SetCheckboxSelected'",
	defaults = "[Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingsPanel.lua]:480: in function 'SetCurrentCategorySettingsToDefaults'",
	addon = "[Interface/AddOns/SomeOtherAddon/Main.lua]:12: in function 'Fix'",
	console = "",
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "combat-text-your-tick",
	fixed = { client = client },
	dims = {
		{ "writer", { "tick", "defaults", "addon", "console" } },
		{ "row", { "ours", "game" } },
		{ "cinemode", { "held", "free" } },
	},
	cell = function(c)
		ns.db = db
		CinematicDB = db
		db.savedCVars, db.cvarsLeftAlone = {}, {}
		db.combatTextDamageBy, db.combatTextHealBy, db.combatTextPetBy = nil, nil, nil
		pageOn = false
		stackOf, defaultsNow = "", false
		ns.RefreshCombatTextStyle()
		if cineSet then ns.ApplyCVarSet(cineSet, false) end
		RunTimers()
		for name in pairs(cineSet and cineSet.values or {}) do cvars[name] = "1" end
		cvars[DAMAGE], cvars[OLD] = "1", "1"
		if c.cinemode == "held" then
			if not cineSet then return "no CineMode set" end
			ns.ApplyCVarSet(cineSet, true)
		end
		db.combatTextDamageBy = c.row
		pageOn = true
		ns.RefreshCombatTextStyle()
		RunTimers()
		-- (What is held now: ours off, or the game's on.)
		local held = c.row == "ours" and "0" or "1"
		if cvars[DAMAGE] ~= held and not (c.cinemode == "held" and c.row == "game") then
			return "not held first: " .. tostring(cvars[DAMAGE])
		end
		-- (The write: the tick flips what is held; the others write the game's own default, ticked.)
		local value = c.writer == "tick" and (held == "0" and "1" or "0") or "1"
		stackOf = STACKS[c.writer]
		defaultsNow = c.writer == "defaults"
		local ok, err = pcall(SetCVar, DAMAGE, value)
		stackOf, defaultsNow = "", false
		if not ok then return "error: " .. tostring(err) end
		RunTimers()
		ns.RefreshCombatTextStyle()
		RunTimers()
		return ("damage=%s row=%s"):format(tostring(cvars[DAMAGE]), tostring(db.combatTextDamageBy))
	end,
	pins = {
		{ "writer=tick row=ours", "damage=1 row=game" },
		{ "writer=tick row=game", "damage=0 row=none" },
		{ "writer=defaults row=ours", "damage=0 row=ours" },
		{ "writer=defaults row=game", "damage=1 row=game" },
		{ "writer=addon row=ours", "damage=0 row=ours" },
		{ "writer=addon row=game", "damage=1 row=game" },
		{ "writer=console row=ours", "damage=0 row=ours" },
		{ "writer=console row=game", "damage=1 row=game" },
	},
})
ns.db, CinematicDB = db, db
