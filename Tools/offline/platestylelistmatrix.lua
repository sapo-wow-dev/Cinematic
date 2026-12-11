-- The Style hub's Nameplate style list (Style/Studio/Frames/GeneralBand.lua's stylePlate row,
-- PlateHealthStyle.lua's ns.GamePlateStyleChoices), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-plate-style-list.md):
--   python -I Tools/offline/run.py Tools/offline/platestylelistmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platestylelistmatrix.lua --base <ref>
-- The game's own menu as each client has it (Blizzard_SettingsDefinitions_Frame's
-- NameplatesOverrides.GetNameplateStyleOptions: WoW Forever's Thin, Modern, Block, Cast Focus;
-- retail's Modern, Thin, Block, Health Focus, Cast Focus, Legacy), or none to read; the style
-- saved (The game's, one the menu has, one it doesn't). Read: the values offered after The
-- game's, in order. The rule (audit 2026-12-10): the client's own menu, its order; a saved pick
-- it doesn't offer stays at the end so it isn't lost; no menu to read, our six.
-- (Before: always our six, Forever offering Clean Health and Legacy Red, which its own menu
-- doesn't.)

local client = arg and arg[1] or "forever"
local cvars = { nameplateStyle = "0" }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	local gameGet = GetCVar
	GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return gameGet(name) end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	InCombatLockdown = function() return false end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db

-- The row as the hub draws it.
local function Row()
	local f = ns.Studio and ns.Studio.frames and ns.Studio.frames.general
	for _, part in ipairs(f and f.parts or {}) do
		for _, group in ipairs(part.groups or {}) do
			for _, prop in ipairs(group.props or {}) do
				if prop.key == "stylePlate" then return prop end
			end
		end
	end
end
local MENUS = {
	forever = { { 1, "Thin" }, { 0, "Modern" }, { 2, "Block" }, { 4, "Cast Focus" } },
	retail = { { 0, "Modern" }, { 1, "Thin" }, { 2, "Block" }, { 3, "Health Focus" }, { 4, "Cast Focus" }, { 5, "Legacy" } },
}

local Matrix = dofile("Tools/offline/matrix.lua")
local result = Matrix.Run({
	name = "plate-style-list",
	fixed = { client = client },
	dims = {
		{ "menu", { "forever", "retail", "none" } },
		{ "saved", { "game", "offered", "notoffered" } },
	},
	cell = function(c)
		local menu = MENUS[c.menu]
		-- luacheck: push ignore 111 112 113 121 122
		NameplatesOverrides = menu and { GetNameplateStyleOptions = function()
			local data = {}
			for _, each in ipairs(menu) do data[#data + 1] = { value = each[1], label = each[2], text = each[2] } end
			return data
		end } or nil
		-- luacheck: pop
		db.stylePlate = c.saved == "game" and "game" or c.saved == "offered" and 2 or 5
		local row = Row()
		if not row then return "no row" end
		local list = type(row.options) == "function" and row.options() or row.options
		local values = {}
		for _, choice in ipairs(list or {}) do
			local value = choice.value ~= nil and choice.value or choice[1]
			if value ~= "game" then values[#values + 1] = tostring(value) end
		end
		return table.concat(values, ",")
	end,
	pins = {
		{ "menu=none", "0,1,2,3,4,5" },
		{ "menu=retail", "0,1,2,3,4,5" },
		{ "menu=forever", "1,0,2,4" },
		-- (Legacy Red (5) saved where Forever's menu hasn't it: kept, at the end.)
		{ "menu=forever saved=notoffered", "1,0,2,4,5" },
	},
})
ns.db, CinematicDB = db, db
print(("platestylelistmatrix %s: %d fails"):format(client, result.fails or 0))
