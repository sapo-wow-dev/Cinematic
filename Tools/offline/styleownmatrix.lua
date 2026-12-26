-- What Enable Style reaches (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-25-style-only-the-games-frames.md):
--   python -I Tools/offline/run.py Tools/offline/styleownmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/styleownmatrix.lua forever --base <ref>
-- The rule (2026-12-25, the user): Enable Style is over the game's own frames only. Names over heads, Zones and the
-- Visions, all drawn by us, look the same with it on or off. Who had it off before that (old=yes, db.styleOffOld)
-- sees what they saw, till they turn it on.
-- Each cell: what one part shows: "yours" (its saved look), "plain" (its own start) or "off".

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

local function Page(switch) return function() return ns.StyleOn(switch, db) and "yours" or "plain" end end
local function Font(key, switch)
	return function()
		db[key] = "general"
		local font = ns.StyleLook(switch)[key]
		return font == "VFONT" and "yours" or font == "GFONT" and "yours" or "plain"
	end
end
local PARTS = {
	-- The game's frames.
	{ "units", Page("ufStyle") }, { "bars", Page("abStyle") }, { "plates", Page("handlePlateStyle") },
	{ "combattext", Page("combatTextStyle") }, { "youtext", Page("selfTextStyle") }, { "tooltips", Page("tooltipStyle") },
	{ "overrides", Page("styleOverrides") }, { "recolor", Page("irStyle") },
	-- Ours.
	{ "names", function() return ns.NameStyleOn() and "yours" or "plain" end },
	{ "zones", Page("tintStyle") },
	{ "holidays", function() return ns.HolidayMoodsOn() and "yours" or "plain" end },
	{ "vitals", Page("lowHealthStyle") }, { "roll", Page("rollStyle") }, { "emote", Page("emoteStyle") },
	{ "allvisions", Page("visionsStyle") }, { "cards", Page("cards") }, { "damage", Page("damageVisionLook") },
	{ "range", Page("rangeHintStyle") }, { "letterbox", Page("letterboxStyle") }, { "weather", Page("weatherStyle") },
	{ "damagefont", Font("damageVisionFont", "damageVisionLook") }, { "cardfont", Font("cardFont", "cards") },
	{ "rangefont", Font("rangeHintFont", "rangeHintStyle") },
	{ "textscale", function() return ns.VisionTextScale() == 1.2 and "yours" or "plain" end },
	{ "nametheme", function() db.nameTheme = "main" return ns.NameThemeNow() and "yours" or "plain" end },
	-- (The theme's panel as a Vision takes it: the argument means nothing to the old code.)
	{ "themepanel", function() return ns.ThemePanel(true) and "yours" or "plain" end },
	{ "gamepanel", function() return ns.ThemePanel() and "yours" or "plain" end },
}
local names, byName = {}, {}
for i, part in ipairs(PARTS) do names[i], byName[part[1]] = part[1], part[2] end

local KEYS = { "styleGeneral", "styleOffOld", "ufStyle", "abStyle", "handlePlateStyle", "combatTextStyle", "selfTextStyle",
	"tooltipStyle", "styleOverrides", "irStyle", "plateNameStyle", "handleNames", "handlePlates", "tintStyle", "holidayMoods",
	"lowHealthStyle", "rollStyle", "emoteStyle", "visionsStyle", "cards", "damageVisionLook", "rangeHintStyle",
	"letterboxStyle", "weatherStyle", "visionsAll", "visualEffects", "showInUnits", "showInBars", "mouseover", "handleFrames",
	"handleTooltips" }

local GAME = { "units", "bars", "plates", "combattext", "youtext", "tooltips", "overrides", "recolor", "gamepanel" }
-- (These left Enable Style 2026-12-25; the rest of ours was out already.)
local MOVED = { "zones", "holidays", "vitals", "roll", "emote", "allvisions", "cards", "damagefont", "cardfont", "rangefont",
	"textscale", "themepanel" }

local pins = { { "", "yours" } }
local function Pin(list, cells, want)
	for _, part in ipairs(list) do pins[#pins + 1] = { "part=" .. part .. " " .. cells, want } end
end
Pin(GAME, "style=off", "plain")
Pin(GAME, "module=out", "plain")
Pin(MOVED, "module=loaded style=off old=yes", "plain")
-- (Left out: names' themes and General's values are in Style; the Visions keep their own page's look.)
Pin({ "names", "rangefont" }, "module=out", "plain")
Pin({ "nametheme", "themepanel", "gamepanel" }, "module=out", "-")

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "style-own-retail" or "style-own",
	fixed = { client = client },
	dims = { { "part", names }, { "style", { "on", "off" } }, { "old", { "no", "yes" } }, { "module", { "loaded", "out" } } },
	cell = function(c)
		-- (The theme's parts are in Style's files: with it left out they aren't there to ask.)
		if c.module == "out" and (c.part == "nametheme" or c.part == "themepanel" or c.part == "gamepanel") then return "-" end
		local was = {}
		for _, key in ipairs(KEYS) do was[key] = db[key] end
		local more = { "styleTheme", "nameTheme", "styleFont", "visionStyleFont", "visionStyleTextSize", "damageVisionFont",
			"cardFont", "rangeHintFont" }
		for _, key in ipairs(more) do was[key] = db[key] end
		for _, key in ipairs(KEYS) do db[key] = true end
		db.styleGeneral, db.styleOffOld = c.style == "on", c.old == "yes"
		db.styleTheme, db.styleFont, db.visionStyleFont, db.visionStyleTextSize = "forge", "GFONT", "VFONT", 1.2
		ns.LEFT_OUT_SWITCHES.styleGeneral = c.module == "out" or nil
		local ok, out = pcall(byName[c.part])
		ns.LEFT_OUT_SWITCHES.styleGeneral = nil
		for _, key in ipairs(KEYS) do db[key] = was[key] end
		for _, key in ipairs(more) do db[key] = was[key] end
		return ok and out or "error: " .. tostring(out)
	end,
	pins = pins,
})
