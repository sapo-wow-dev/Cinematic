-- Nameplates (handlePlateStyle) at the game's look or not, by Smart's marks
-- (StylePages.lua's ns.styleChanges.handlePlateStyle, as ns.SettleStyleToGame
-- reads it), every state (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-style-game-off-plate-marks.md):
--   python -I Tools/offline/run.py Tools/offline/stylegameplatemarksmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/stylegameplatemarksmatrix.lua forever --base <ref>
-- The plates at the game's look otherwise (The game's theme), the page on, then
-- the settle (as at login on the update, a profile loaded, The game's theme).
-- The marks show by their Show in row (platemark:show, PlateIcons.lua): its
-- Always (targetArrowAlways) or a tick (Tar enemy, Open world); the Nameplates
-- page's Style tab on or off (off, none show); the rows as a new install has
-- them (every row's Show off), your target's row shown (its arrow, as players
-- from before have it: Core.lua's SMART_OLD), every row shown but drawing
-- nothing (no mark, no Also color, full opacity, the plate's own size), or
-- that with your target's Opacity at 50%, its Width at 80% or its bar in its
-- Also color; and a row with a Look of its own or none.
-- Each cell: the Nameplates page's switch after the settle.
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
-- (A row's own setting's key: PlateParts.lua's OwnSetting.)
local function Key(kind, key)
	if key == "ColorName" or key == "ColorBar" or key == "ColorBorder" then return kind .. key end
	return kind == "target" and "targetArrow" .. key or kind .. "Mark" .. key
end
local ROW_KEYS = { "Show", "Style", "Alpha", "PlateWidth", "PlateHeight", "PlateColor", "ColorName", "ColorBar",
	"ColorBorder", "LookTextSize", "LookOutline" }
local function Kinds()
	local kinds = {}
	for _, kind in ipairs(ns.TargetMarkOrder()) do kinds[#kinds + 1] = kind end
	kinds[#kinds + 1] = "others"
	return kinds
end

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
		-- (Each as it comes, not the profile's: Cinema's base turns some rows off.)
		for _, key in ipairs(ROW_KEYS) do db[Key(kind, key)] = ns.DEFAULTS[Key(kind, key)] end
	end
	ns.BumpSettings()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-game-off-plate-marks",
	fixed = { client = client },
	dims = {
		{ "always", { "on", "off" } },
		{ "tick", { "none", "enemy", "world" } },
		{ "rows", { "new", "target", "plain", "alpha", "width", "tint" } },
		{ "tab", { "on", "off" } },
		{ "look", { "none", "row", "default" } },
	},
	cell = function(c)
		pcall(ns.SetProfile, "Cinema")
		Fresh()
		local db = ns.db
		db.handlePlateStyle = true
		if not ns.StyleOn("handlePlateStyle") then return "page not on" end
		if ns.StylePageChanges("handlePlateStyle") then return "changed already" end
		db.targetArrowAlways = c.always == "on"
		if c.tick ~= "none" then
			local list = c.tick == "enemy" and "enemyShow" or "worldShow"
			db[list] = db[list] or {}
			db[list][ROW] = true
		end
		if c.tab == "off" then db[TAB] = false end
		for _, kind in ipairs(Kinds()) do
			if c.rows ~= "new" and c.rows ~= "target" then
				db[Key(kind, "Show")] = true
				db[Key(kind, "Style")] = "none"
				db[Key(kind, "Alpha")], db[Key(kind, "PlateWidth")], db[Key(kind, "PlateHeight")] = 1, 1, 1
				db[Key(kind, "ColorName")], db[Key(kind, "ColorBar")], db[Key(kind, "ColorBorder")] = false, false, false
			end
		end
		if c.rows == "target" then db.targetArrowShow = true end
		if c.rows == "alpha" then db.targetArrowAlpha = 0.5 end
		if c.rows == "width" then db.targetArrowPlateWidth = 0.8 end
		if c.rows == "tint" then db.targetArrowPlateColor, db.targetColorBar = "same", true end
		if c.look == "row" then db.targetArrowLookTextSize = 1.3 end
		-- (Default's Look, under every row: its outline. Not its text size, which
		-- Nameplate Quick's theme reads too: an edited theme, counted on its own.)
		if c.look == "default" then db.othersMarkLookOutline = 1 end
		ns.BumpSettings()
		ns.SettleStyleToGame("update")
		return "switch=" .. (ns.StyleOn("handlePlateStyle") and "on" or "off")
	end,
	pins = {
		-- (Nothing of Smart's drawn: off.)
		{ "", "switch=off" },
		-- (The marks shown (Always, or a tick), the Style tab on, and a row that
		-- draws something: your target's arrow, an opacity, a size, an Also color.)
		{ "always=on tab=on rows=target", "switch=on" },
		{ "always=on tab=on rows=alpha", "switch=on" },
		{ "always=on tab=on rows=width", "switch=on" },
		{ "always=on tab=on rows=tint", "switch=on" },
		{ "tick=enemy tab=on rows=target", "switch=on" },
		{ "tick=enemy tab=on rows=alpha", "switch=on" },
		{ "tick=enemy tab=on rows=width", "switch=on" },
		{ "tick=enemy tab=on rows=tint", "switch=on" },
		{ "tick=world tab=on rows=target", "switch=on" },
		{ "tick=world tab=on rows=alpha", "switch=on" },
		{ "tick=world tab=on rows=width", "switch=on" },
		{ "tick=world tab=on rows=tint", "switch=on" },
		-- (Your target's row with a Look of its own, or Default's Look under every
		-- row: on only while the marks show and a row is shown for it to reach,
		-- PlateParts.lua's FittingRow. Here the rows shown but drawing nothing.
		-- Before: on with the marks shown nowhere too; the user 2026-12-10, "Count
		-- it only while shown". Fix card 2026-12-10-style-game-off-row-look.md.)
		{ "always=on tab=on rows=plain look=row", "switch=on" },
		{ "tick=enemy tab=on rows=plain look=row", "switch=on" },
		{ "tick=world tab=on rows=plain look=row", "switch=on" },
		-- (Default's own row is shown as a new install has it: its Look reaches
		-- every plate no other row fits, rows=new too.)
		{ "always=on tab=on look=default", "switch=on" },
		{ "tick=enemy tab=on look=default", "switch=on" },
		{ "tick=world tab=on look=default", "switch=on" },
	},
})
-- luacheck: pop
