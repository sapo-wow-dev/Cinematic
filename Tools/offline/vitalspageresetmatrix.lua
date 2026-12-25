-- Reset page on Vitals Vision keeps its rows' switches (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-25-vitals-page-reset.md):
--   python -I Tools/offline/run.py Tools/offline/vitalspageresetmatrix.lua [forever|retail] < /dev/null
-- B164: Health's switch is two saved settings, off if either is, and the reset put one of them back on. Each cell: a
-- row's switch on or off, one of the page's settings changed: the switch and the setting after Reset page and Yes.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
if ns.MakeLazyPages then ns.MakeLazyPages("vitals page reset matrix") end
local canvas = ns.settingsCanvases and ns.settingsCanvases[ns.L["Vitals Vision"]]
local content = canvas and canvas.content
local HEALTH = { "lowHealthEdges", ns.VITALS_HEALTH_TAB }
local MANA, BREATH = { "tabOn:VitalsVision:mana" }, { "tabOn:VitalsVision:breath" }
for key in pairs(ns.DEFAULTS) do
	if type(key) == "string" and key:lower():find("vitalsvision", 1, true) then
		if key:find("mana") then MANA = { key } elseif key:find("breath") then BREATH = { key } end
	end
end
local SWITCH = { health = HEALTH, edges = { "lowHealthEdges" }, tab = { ns.VITALS_HEALTH_TAB }, mana = MANA, breath = BREATH }
dofile("Tools/offline/matrix.lua").Run({
	name = "vitals-page-reset",
	fixed = { client = client },
	dims = { { "switch", { "health", "edges", "tab", "mana", "breath" } }, { "was", { "on", "off" } } },
	cell = function(c)
		if not content then return "no page" end
		local keys = SWITCH[c.switch]
		if ns.DEFAULTS[keys[1]] == nil then return "kept, settings reset" end -- (not on this client)
		for _, set in pairs({ HEALTH, MANA, BREATH }) do for _, key in ipairs(set) do db[key] = ns.DEFAULTS[key] end end
		for _, key in ipairs(keys) do db[key] = c.was == "on" end
		db.lowHealthStart = 0.123
		StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, content)
		local kept = true
		for _, key in ipairs(keys) do if db[key] ~= (c.was == "on") then kept = false end end
		return (kept and "kept" or "changed") .. (db.lowHealthStart == 0.123 and ", settings left" or ", settings reset")
	end,
	pins = { { "", "kept, settings reset" } },
})
