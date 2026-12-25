-- Nameplates > Style, the settings one page had no control for (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-25-plate-cast-rows.md):
--   python -I Tools/offline/run.py Tools/offline/platecastrowsmatrix.lua [forever|retail] < /dev/null
-- B161: Important glow, Glow at you, and My own border's size and color lost theirs with the old tabs, and Reset page
-- left what was saved. Each cell: whether a row of the page has the setting, and whether Reset page puts it back.
-- (Plain, height: two that always worked.)
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
if ns.MakeLazyPages then ns.MakeLazyPages("plate cast rows matrix") end
local P = ns.platePage
local canvas = ns.settingsCanvases and ns.settingsCanvases[ns.L["Nameplates"]]
local content = P and P.content or canvas and canvas.content
-- id: the row's; saved: where All plates' is kept; mine: a player's value.
local SETTINGS = {
	importantglow = { "plateGameCastImportant", "plateGameCastImportant", "on" },
	atyou = { "plateGameCastAtYou", "plateGameCastAtYou", "on" },
	castsize = { "cast:plateCastBorderSize", "plateCastBorderSize_PLATE", 7 },
	castred = { "cast:plateCastBorderR", "plateCastBorderR_PLATE", 0.37 },
	castgreen = { "cast:plateCastBorderG", "plateCastBorderG_PLATE", 0.37 },
	castblue = { "cast:plateCastBorderB", "plateCastBorderB_PLATE", 0.37 },
	barsize = { "look:LookBorderSize", "othersMarkLookBorderSize", 7 },
	barred = { "look:LookBorderR", "othersMarkLookBorderR", 0.37 },
	bargreen = { "look:LookBorderG", "othersMarkLookBorderG", 0.37 },
	barblue = { "look:LookBorderB", "othersMarkLookBorderB", 0.37 },
	castinggreen = { "cast:plateCastG", "plateCastG_PLATE", 0.37 },
	castingblue = { "cast:plateCastB", "plateCastB_PLATE", 0.37 },
	castingred = { "cast:plateCastR", "plateCastR_PLATE", 0.37 },
	height = { "plateStyleHeight", "plateStyleHeight", 1.37 },
	castborder = { "cast:plateCastBorder", "plateCastBorder_PLATE", "thick" },
}
local names = {}
for name in pairs(SETTINGS) do names[#names + 1] = name end
table.sort(names)
local function HasRow(id)
	for _, pages in pairs(P.ROWS) do
		for _, list in ipairs(pages) do
			for _, row in ipairs(list) do
				if row.id == id then return true end
				-- (A color row writes all three.)
				if row.t == "col" and row.writes and row.id:sub(1, -2) == id:sub(1, -2) and id:find("[GB]$") then return true end
			end
		end
	end
	return false
end
dofile("Tools/offline/matrix.lua").Run({
	name = "plate-cast-rows",
	fixed = { client = client },
	dims = { { "setting", names } },
	cell = function(c)
		if not (P and P.ROWS and content) then return "no page" end
		local id, saved, mine = unpack(SETTINGS[c.setting])
		local was = db[saved]
		db[saved] = mine
		StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, content)
		local out = (HasRow(id) and "a row" or "no row") .. (db[saved] == mine and ", kept by Reset page" or ", reset")
		db[saved] = was
		return out
	end,
	pins = { { "", "a row, reset" } },
})
