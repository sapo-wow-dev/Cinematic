-- Nameplates (handlePlateStyle) at the game's look or not, by Name Style's All
-- names outline and shadow (StylePages.lua's ns.styleChanges.handlePlateStyle,
-- as ns.SettleStyleToGame reads it), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-style-game-off-plate-names.md):
--   python -I Tools/offline/run.py Tools/offline/stylegameplatenamesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/stylegameplatenamesmatrix.lua forever --base <ref>
-- All names' outline and shadow reach the game's names on the plates through
-- Smart's rows pass (PlateRowLook.lua's NamesLayer, from PlateParts.lua's
-- RefreshTargetArrow), which runs only with Smart (plateMarks) on, itself under
-- the Nameplates page's switch. The plates otherwise at the game's look (The
-- game's theme, no Smart row shown), the page on, then the settle (as at login
-- on the update, a profile loaded, The game's theme). The states: Name Style
-- on or off, All names' Outline and Shadow at the game's (inherit) or set,
-- Smart on or off. Each cell: the Nameplates page's switch after the settle,
-- and whether All names' outline or shadow would be drawn on a plate then
-- (drawn=yes: Smart on and NamesLayer has one).
-- The rule (the user, 2026-12-10): a page that draws something of yours stays
-- On; one at the game's look goes Off.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
InCombatLockdown = function() return false end
pcall(ns.SetProfile, "Cinema")

local ROW = "platemark:show"
local TAB = "tabOn:Nameplates:PlateStyleShow"
local LISTS = { "cineShow", "combatShow", "enemyShow", "friendlyShow", "quietShow", "camShow" }
for _, place in ipairs(ns.PLACE_SHOW or {}) do LISTS[#LISTS + 1] = place.list end
local function Key(kind, key)
	if key == "ColorName" or key == "ColorBar" or key == "ColorBorder" then return kind .. key end
	return kind == "target" and "targetArrow" .. key or kind .. "Mark" .. key
end
local ROW_KEYS = { "Show", "Style", "Alpha", "PlateWidth", "PlateHeight", "PlateColor", "ColorName", "ColorBar",
	"ColorBorder", "LookTextSize", "LookOutline", "LookShadow" }
local function Kinds()
	local kinds = {}
	for _, kind in ipairs(ns.TargetMarkOrder()) do kinds[#kinds + 1] = kind end
	kinds[#kinds + 1] = "others"
	return kinds
end

-- (As stylegameplatemarksmatrix.lua's: the game's theme, no Smart row shown.)
local function Fresh()
	ns.ApplyStyleTheme("game", true)
	local db = ns.db
	db.styleGeneral, db.styleTheme = true, "game"
	db.targetArrowAlways, db[TAB] = nil, nil
	for _, list in ipairs(LISTS) do
		if type(db[list]) == "table" then db[list][ROW] = nil end
	end
	if type(db.frameRules) == "table" then db.frameRules[ROW] = nil end
	for _, kind in ipairs(Kinds()) do
		for _, key in ipairs(ROW_KEYS) do db[Key(kind, key)] = ns.DEFAULTS[Key(kind, key)] end
	end
	db.plateNameOutline, db.plateNameShadow = "inherit", "inherit"
	ns.BumpSettings()
end

-- Whether All names' outline or shadow reaches a plate now: Smart's pass runs
-- (plateMarks on, under the page) and a plate no row fits gets a look.
local function Drawn()
	if not ns.StyleOn("plateMarks") then return "no" end
	if ns.PlateLooksChanged then ns.PlateLooksChanged() end
	local look = ns.PlateRowLookFor and ns.PlateRowLookFor(false)
	return look and (look.outline ~= nil or look.shadow ~= nil) and "yes" or "no"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-game-off-plate-names",
	fixed = { client = client },
	dims = {
		{ "names", { "on", "off" } },
		{ "outline", { "game", "set" } },
		{ "shadow", { "game", "set" } },
		{ "smart", { "on", "off" } },
	},
	cell = function(c)
		pcall(ns.SetProfile, "Cinema")
		Fresh()
		local db = ns.db
		db.handlePlateStyle = true
		db.plateMarks = c.smart == "on"
		db.plateNameStyle = c.names == "on"
		ns.BumpSettings()
		if not ns.StyleOn("handlePlateStyle") then return "page not on" end
		if ns.StylePageChanges("handlePlateStyle") then return "changed already" end
		if c.outline == "set" then db.plateNameOutline = 1 end
		if c.shadow == "set" then db.plateNameShadow = true end
		ns.BumpSettings()
		ns.SettleStyleToGame("update")
		return ("switch=%s drawn=%s"):format(ns.StyleOn("handlePlateStyle") and "on" or "off", Drawn())
	end,
	pins = {
		-- (Nothing of All names' drawn through the page: off.)
		{ "", "switch=off drawn=no" },
		-- (Name Style on, Smart on, an outline or a shadow set: drawn by the page, it stays on.)
		{ "names=on outline=set smart=on", "switch=on drawn=yes" },
		{ "names=on shadow=set smart=on", "switch=on drawn=yes" },
	},
})
-- luacheck: pop
