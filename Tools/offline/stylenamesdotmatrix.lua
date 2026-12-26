-- The Style page's Names and Unit Frame Cast Bars rows (Style/StylePage.lua; the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-style-names-dot.md, their cards' dots on Style > Pages
-- till 2026-12-26: Names was there twice):
--   python -I Tools/offline/run.py Tools/offline/stylenamesdotmatrix.lua [forever|retail] < /dev/null
-- Each row's own switch on or off x Interface on or off: how many rows, what's picked, and whether it's grey.
-- Right: one row each; Names by its own switch alone (Interface isn't over it); Cast Bars keep their choice, grey
-- while Interface is off.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
if ns.MakeLazyPages then ns.MakeLazyPages("stylenamesdot test") end
ns.OpenOptions("Style General")
local db = ns.db
db.handlePlates, db.handleNames, db.ufStyle, db.nameTheme = true, true, true, "cinematic"
local function Rows(name)
	local n, words = 0, nil
	for _, row in ipairs(ns.stylePage.rows) do
		if row.part.id == name then
			n = n + 1
			words = tostring(ns.stylePage.State(row.part)) .. (row.shield:IsShown() and ", grey" or "")
		end
	end
	return ("%d row(s): %s"):format(n, tostring(words))
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-names-dot",
	fixed = { client = client },
	dims = {
		{ "row", { "Names", "Unit Frame Cast Bars" } },
		{ "switch", { "on", "off" } },
		{ "style", { "on", "off" } },
	},
	cell = function(c)
		db[c.row == "Names" and "plateNameStyle" or "unitCastStyle"] = c.switch == "on"
		db.styleGeneral = c.style == "on"
		if ns.BumpSettings then ns.BumpSettings() end
		ns.stylePage.Draw(true)
		return Rows(c.row)
	end,
	pins = {
		{ "row=Names switch=on", "1 row(s): cinematic" },
		{ "row=Names switch=off", "1 row(s): nil" },
		{ "row=Unit Frame Cast Bars switch=on", "1 row(s): on" },
		{ "row=Unit Frame Cast Bars switch=off", "1 row(s): off" },
		{ "row=Unit Frame Cast Bars switch=on style=off", "1 row(s): on, grey" },
		{ "row=Unit Frame Cast Bars switch=off style=off", "1 row(s): off, grey" },
	},
})
-- luacheck: pop
