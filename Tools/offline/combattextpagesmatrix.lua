-- The update to the one-page Combat Text (Migrations.lua's combatTextPagesV1; the audit kit's matrix): whoever draws a
-- text before draws it after. Every mix of the old page's switches (the page, its General and Texts tabs, the numbers,
-- All texts, Damage) with who draws your damage and your pet's, alone and in a group.
--   python -I Tools/offline/run.py Tools/offline/combattextpagesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/combattextpagesmatrix.lua forever --base <ref>
-- Each cell: a swing, your pet's hit, a heal: ours, the game's or none; and the game's own numbers held off or not.
local client = arg and arg[1] or "forever"
local cvars, grouped = {}, false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] or "1" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	IsInGroup = function() return grouped end
	IsInRaid = function() return false end
	-- luacheck: pop
end)
local db, CT = ns.db, ns.CombatTexts
local TAB = "tabOn:Combat Text Style/page:"
local KEYS = { "styleGeneral", "combatTextStyle", TAB .. 1, TAB .. 2, "combatTextNumbers", "ct_all_Show", "ct_damage_Show", "ct_pet_Show",
	"combatTextDamageBy", "combatTextHealBy", "combatTextPetBy" }
local function Who(id)
	local line = ns.CombatTextStateLine()
	if line:match("page on=(%a+)") ~= "true" then return "game" end
	local by = ns.CombatTextBy(CT.Kind(id))
	if by == "game" then return "game" end
	return by == "ours" and line:match("^numbers on=(%a+)") == "true" and CT.Shows(id) and "ours" or "none"
end
local on = { "on", "off" }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "combat-text-pages",
	fixed = { client = client },
	dims = { { "page", on }, { "general", on }, { "texts", on }, { "numbers", on }, { "all", on }, { "damage", on },
		{ "by", { "ours", "game", "none" } }, { "pet", { "ours", "game", "group", "none" } }, { "group", { "no", "yes" } } },
	cell = function(c)
		for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end
		grouped = c.group == "yes"
		db.styleGeneral, db.combatTextStyle, db.combatTextNumbers = true, c.page == "on", c.numbers == "on"
		if c.general == "off" then db[TAB .. 1] = false end
		if c.texts == "off" then db[TAB .. 2] = false end
		if c.all == "off" then db.ct_all_Show = false end
		if c.damage == "off" then db.ct_damage_Show = false end
		db.combatTextDamageBy, db.combatTextPetBy = c.by, c.pet
		if ns.CombatTextPagesForOld then ns.CombatTextPagesForOld(db) end
		ns.RefreshCombatTextStyle()
		return ("swing=%s pet=%s heal=%s held=%s"):format(Who("swing"), Who("pet"), Who("heal"),
			cvars.floatingCombatTextCombatDamage_v2 == "0" and "yes" or "no")
	end,
	expect = function(c)
		local page = c.page == "on" and c.general == "on"
		if not page then return "swing=game pet=game heal=game held=no" end
		local ours = c.numbers == "on" and c.texts == "on" and c.all == "on"
		local pet = c.pet == "group" and (c.group == "yes" and "game" or "ours") or c.pet
		local swing = c.by == "ours" and not (ours and c.damage == "on") and "none" or c.by
		if pet == "ours" and not (ours and c.damage == "on") then pet = "none" end
		return ("swing=%s pet=%s heal=%s held=%s"):format(swing, pet, ours and "ours" or "none", c.by ~= "game" and "yes" or "no")
	end,
})
