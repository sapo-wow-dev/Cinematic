-- Style, one page: a part's own look kept beside while it's on Theme or Off, and back on My own; and no choice there changes
-- anything in a fight. The audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/styleownbackmatrix.lua [forever|retail] < /dev/null
-- Each cell: what the part says after the clicks, and whether its own look is there ("mine") or the theme's.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local fight = false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() InCombatLockdown = function() return fight end end)
local db, P = ns.db, ns.stylePage
ns.OpenOptions("Style General")
local parts = {}
for _, part in ipairs(P.PARTS) do parts[part.id] = part end
P.PickTheme("codex")
-- (own: a setting of the part's changed; a plate theme of its own; or both.)
local LOOKS = {
	unit = { "Unit Frames", { { "ufHealthColor", "class" } } },
	platetheme = { "Nameplates", { { "plateTheme", "game" } } },
	platefont = { "Nameplates", { { "plateCastR", 0.123 } } },
	plateboth = { "Nameplates", { { "plateTheme", "game" }, { "plateCastR", 0.123 } } },
}
local WAYS = { theme = { "theme" }, off = { "off" }, themeown = { "theme", "own" }, offown = { "off", "own" },
	themeoffown = { "theme", "off", "own" }, themeofftheme = { "theme", "off", "theme" } }
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
local start = Copy(db)
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-own-back-" .. client,
	fixed = { client = client },
	dims = { { "look", { "unit", "platetheme", "platefont", "plateboth" } },
		{ "way", { "theme", "off", "themeown", "offown", "themeoffown", "themeofftheme" } }, { "fight", { "no", "yes" } } },
	cell = function(c)
		fight = false
		for k in pairs(db) do if start[k] == nil then db[k] = nil end end
		for k, v in pairs(start) do db[k] = Copy(v) end
		ns.BumpSettings()
		local part, look = parts[LOOKS[c.look][1]], LOOKS[c.look][2]
		P.Pick(part, "own")
		for _, each in ipairs(look) do db[each[1]] = each[2] end
		ns.BumpSettings()
		fight = c.fight == "yes"
		for _, value in ipairs(WAYS[c.way]) do P.Pick(part, value) end
		fight = false
		local mine = 0
		for _, each in ipairs(look) do if db[each[1]] == each[2] then mine = mine + 1 end end
		return P.State(part) .. (mine == #look and " mine" or mine == 0 and " theme's" or " half mine")
	end,
	-- (Off changes nothing of the look: mine is there still, unless the theme's was on before it.)
	expect = function(c)
		if c.fight == "yes" then return "own mine" end
		return ({ theme = "theme theme's", off = "off mine", themeown = "own mine", offown = "own mine", themeoffown = "own mine",
			themeofftheme = "theme theme's" })[c.way]
	end,
})
