-- Your version of a Vitals theme put back as it comes (its Reset on Vitals Style: ns.ResetVitalsTheme), every theme (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-25-vitals-theme-reset.md):
--   python -I Tools/offline/run.py Tools/offline/vitalsthemeresetmatrix.lua [forever|retail] < /dev/null
-- B160: a version made before the redraw (2026-12-24) has the old look's numbers on the page's settings; put back, the
-- art was the new one with the old numbers. version: made before the redraw or after; yours: one of the look's
-- settings changed by the player or not; wearing: that theme picked, or another. Outcome: the settings after.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
if ns.MakeLazyPages then ns.MakeLazyPages("vitalsthemereset") end
local db, DEFAULTS = ns.db, ns.DEFAULTS
for _, key in ipairs({ "visionsAll", "styleGeneral", "lowHealth", "lowHealthStyle" }) do db[key] = true end
local all, keys, original = {}, {}, {}
for _, theme in ipairs(ns.LOW_HEALTH_THEMES) do
	if not theme.game then
		keys[#keys + 1] = theme.key
		original[theme.key] = theme
	end
	for _, look in ipairs({ theme.look or {}, theme.oldLook or {} }) do for key in pairs(look) do all[key] = true end end
end
local OLD = { edge = "Soak", body = { 0.11, 0.22, 0.33 }, glow = { 0.4, 0.5, 0.6 }, shadow = { 0.1, 0, 0 },
	flash = { 0.9, 0.1, 0.1 }, sparks = {} }
local function Is(look, skip)
	for key in pairs(all) do
		local want = look and look[key]
		if want == nil then want = DEFAULTS[key] end
		if key ~= skip and db[key] ~= want then return false end
	end
	return true
end
dofile("Tools/offline/matrix.lua").Run({
	name = "vitals-theme-reset",
	fixed = { client = client },
	dims = { { "theme", keys }, { "version", { "old", "new" } }, { "yours", { "no", "yes" } }, { "wearing", { "it", "other" } } },
	cell = function(c)
		local theme = original[c.theme]
		db.lowHealthThemeEdits, db.lowHealthMyThemes, db.lowHealthFromTheme = {}, {}, nil
		for key in pairs(all) do db[key] = DEFAULTS[key] end
		local own = {}
		for k, v in pairs(OLD) do own[k] = v end
		own.v = c.version == "new" and ns.LOW_HEALTH_VERSION or nil
		db.lowHealthThemeEdits = { [c.theme] = own }
		local other = c.theme == "blood" and "frost" or "blood"
		db.lowHealthTheme = c.wearing == "it" and c.theme or other
		ns.VitalsThemesCurrent()
		ns.ResyncVitalsLook()
		if c.yours == "yes" then db.lowHealthDark = 0.4321 end
		ns.ResetVitalsTheme(c.theme)
		local skip = c.yours == "yes" and "lowHealthDark" or nil
		if skip and db.lowHealthDark ~= 0.4321 then return "lost the player's" end
		if ns.LOW_HEALTH_THEME[c.theme].edited then return "still theirs" end
		local worn = c.wearing == "it" and theme or original[other]
		return Is(worn.look, skip) and "the look as it comes" or "the old look's numbers"
	end,
	pins = { { "", "the look as it comes" } },
})
