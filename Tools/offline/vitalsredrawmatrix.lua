-- Vitals Vision's themes redrawn (2026-12-24): what a player from before sees after the update.
--   python -I Tools/offline/run.py Tools/offline/vitalsredrawmatrix.lua [forever|retail] < /dev/null
-- Every theme, in each state a save can be in: its look settings as the old theme put them, one changed by the
-- player, one put back at the plain default, a version of the theme they made, a theme of their own from it.
-- The rule: untouched takes the new look, whole; what the player set or made stays as it was.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
if ns.MakeLazyPages then ns.MakeLazyPages("vitalsredraw") end
local db, DEFAULTS = ns.db, ns.DEFAULTS
for _, key in ipairs({ "visionsAll", "styleGeneral", "lowHealth", "lowHealthStyle" }) do db[key] = true end -- (a picked theme read)
local function Up(fn, name)
	for i = 1, 80 do
		local n, v = debug.getupvalue(fn, i)
		if n == name then return v end
		if not n then return nil end
	end
end
local Sync = assert(Up(ns.ResyncVitalsLook, "SyncThemeLook"), "SyncThemeLook")
local NOT_THEMES = assert(Up(Sync, "NOT_THEMES"), "NOT_THEMES")
local all = {}
for _, theme in ipairs(ns.LOW_HEALTH_THEMES) do
	for _, look in ipairs({ theme.look or {}, theme.oldLook or {} }) do
		for key in pairs(look) do if not NOT_THEMES[key] then all[key] = true end end
	end
end
-- The save an old version left with that theme shown.
local function OldSave(theme)
	db.lowHealthThemeEdits, db.lowHealthMyThemes = {}, {}
	ns.VitalsThemesCurrent()
	local values = {}
	for key in pairs(all) do db[key] = DEFAULTS[key] end
	for key, value in pairs(theme.oldLook or {}) do
		if not NOT_THEMES[key] then db[key], values[key] = value, value end
	end
	db.lowHealthFromTheme = { theme = theme.key == "prowl" and "claws" or theme.key, values = values }
	return values
end
-- The first setting that isn't as look says (skip: the player's own).
local function Off(look, skip)
	for key in pairs(all) do
		local want = look and look[key]
		if want == nil then want = DEFAULTS[key] end
		if key ~= skip and db[key] ~= want then return ("%s is %s, not %s"):format(key, tostring(db[key]), tostring(want)) end
	end
end
local keys = {}
for _, theme in ipairs(ns.LOW_HEALTH_THEMES) do keys[#keys + 1] = theme.key end
local CELLS = {}
function CELLS.untouched(theme)
	OldSave(theme)
	Sync(theme)
	local off = Off(theme.look)
	Sync(theme)
	return off or Off(theme.look) or "new look"
end
function CELLS.changed(theme)
	OldSave(theme)
	db.lowHealthDark = 0.4321
	Sync(theme)
	return db.lowHealthDark ~= 0.4321 and "lost the player's" or Off(theme.look, "lowHealthDark") or "theirs kept"
end
function CELLS.putback(theme)
	local key
	for k in pairs(OldSave(theme)) do if db[k] ~= DEFAULTS[k] and (not key or k < key) then key = k end end
	if not key then return "theirs kept" end -- (an old theme with no look of its own)
	db[key] = DEFAULTS[key]
	Sync(theme)
	return db[key] ~= DEFAULTS[key] and "lost the player's" or Off(theme.look, key) or "theirs kept"
end
function CELLS.reset(theme) -- (Reset page: everything at its default, then the theme's look back)
	OldSave(theme)
	for key in pairs(all) do db[key] = DEFAULTS[key] end
	db.lowHealthTheme = theme.key
	ns.ResyncVitalsLook(true)
	return Off(theme.look) or "new look"
end
local OLD = { edge = "Soak", body = { 0.11, 0.22, 0.33 }, glow = { 0.4, 0.5, 0.6 }, shadow = { 0.1, 0, 0 },
	flash = { 0.9, 0.1, 0.1 }, sparks = { { tex = "Bolt", at = "sides", kind = "flicker", rate = 5, life = { 0.2, 0.4 },
	size = { 0.1, 0.2 }, color = { 1, 1, 1 } } } }
local function Made(theme, oldLook)
	if not theme then return "gone" end
	if theme.edge ~= "Soak" or theme.body[1] ~= 0.11 then return "art changed" end
	if not theme.sparks or theme.sparks[1].tex ~= "Bolt" then return "sparks changed" end
	if theme.look ~= oldLook then return "look changed" end
	Sync(theme)
	return Off(oldLook) or "as they made it"
end
function CELLS.edited(theme) -- (Feral's: their version of Claws, which it wore)
	OldSave(theme)
	db.lowHealthThemeEdits = { [theme.key == "prowl" and "claws" or theme.key] = OLD }
	ns.VitalsThemesCurrent()
	return Made(ns.LOW_HEALTH_THEME[theme.key], theme.oldLook)
end
function CELLS.mine(theme)
	OldSave(theme)
	local own = { name = "Mine", from = theme.key }
	for k, v in pairs(OLD) do own[k] = v end
	db.lowHealthMyThemes = { my1 = own }
	ns.VitalsThemesCurrent()
	return Made(ns.LOW_HEALTH_THEME.my1, theme.oldLook)
end
local original = {}
for _, theme in ipairs(ns.LOW_HEALTH_THEMES) do original[theme.key] = theme end
dofile("Tools/offline/matrix.lua").Run({
	name = "vitals-redraw",
	fixed = { client = client },
	dims = { { "theme", keys }, { "save", { "untouched", "changed", "putback", "reset", "edited", "mine" } } },
	cell = function(c) return CELLS[c.save](original[c.theme]) end,
	pins = {
		{ "save=untouched", "new look" }, { "save=reset", "new look" },
		{ "save=changed", "theirs kept" }, { "save=putback", "theirs kept" },
		{ "save=edited", "as they made it" }, { "save=mine", "as they made it" },
	},
})
