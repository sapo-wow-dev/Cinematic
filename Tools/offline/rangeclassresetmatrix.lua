-- Range Vision's Reset page and the settings each class has of its own: only yours go back (the audit kit's matrix; card
-- Tools/audits/2027-01-02-range-class-reset.md). DEMONHUNTER ends in HUNTER: a hunter's Reset took the Demon Hunter's too.
--   python -I Tools/offline/run.py Tools/offline/rangeclassresetmatrix.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local me = "MAGE"
local function Hook() UnitClass = function() return me, me end end -- luacheck: ignore 121
local pages = {}
local function Page(class)
	if pages[class] then return pages[class] end
	me = class
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Hook)
	Hook()
	if ns.MakeLazyPages then ns.MakeLazyPages("range class reset matrix") end
	local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Range Vision") or ns.settingsCanvases and ns.settingsCanvases[ns.L["Range Vision"]]
	pages[class] = { ns = ns, content = canvas and canvas.content, popup = StaticPopupDialogs.CINEMATIC_RESET_PAGE }
	return pages[class]
end
local KEY = { spell = "rangeHintSpell%s", place = "rangePlaceSpellPlate%s", press = "rangePlacePressPlate%s", ranges = "rangeYardsPlate" .. "Ranges%s" }
local classes = { "HUNTER", "DEMONHUNTER", "MAGE" }
dofile("Tools/offline/matrix.lua").Run({
	name = "range-class-reset",
	fixed = { client = client },
	dims = { { "you", classes }, { "whose", classes }, { "what", { "spell", "place", "press", "ranges" } } },
	cell = function(c)
		local page = Page(c.you)
		me = c.you
		if not page.content then return "no page" end
		local key = KEY[c.what]:format(c.whose)
		local base = page.ns.DEFAULTS[key]
		if base == nil then return "no such setting" end
		local mine = c.what == "ranges" and "-20:ffff00" or "melee"
		page.ns.db[key] = mine
		page.popup.OnAccept(nil, page.content)
		local now = page.ns.db[key]
		return now == mine and "kept" or now == base and "reset" or "other"
	end,
	expect = function(c) return c.you == c.whose and "reset" or "kept" end,
})
