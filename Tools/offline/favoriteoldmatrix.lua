-- A favorite starred before its page went into another (the audit kit's matrix, 2026-12-26 checkup): its tile on the
-- Favorites page says that page's name, never the old one's inner name ("HUD:cdm"):
--   python -I Tools/offline/run.py Tools/offline/favoriteoldmatrix.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.MakeLazyPages("favoriteold")
local NOW = { ["HUD:cdm"] = "Cooldown Manager", ["Cooldown Settings"] = "Cooldown Manager",
	["Cooldown Manager Style"] = "Cooldown Manager", ["Personal Resources"] = "HUD:units", ["PRD Keep Up"] = "HUD:prd",
	["Quest tracker"] = "HUD:quests", ["Quest QoL"] = "HUD:quests", ["Info bars"] = "HUD:interface",
	["Error Messages"] = "HUD:interface", ["Group Reveal"] = "HUD:party", ["HUD:raid"] = "HUD:party",
	["Swing timer"] = "HUD:swingtimer", ["Buffs/debuffs"] = "HUD:buffs", ["Damage Vision Look"] = "Damage Vision",
	["Emote Vision Style"] = "Emote Vision", ["Plate Icons"] = "Nameplates", ["Nameplate Names"] = "Nameplates",
	["Chat bubbles"] = "HUD:chat", ["Bubble Style"] = "HUD:chat", ["Letterbox Style"] = "Letterbox", ["Weather Style"] = "Weather",
	["Quest Item Style"] = "Quest Vision", ["Roll Style"] = "Roll Vision", ["Range Hint Style"] = "Range Vision",
	["Player Cast Style"] = "Unit Cast Style", ["Style Quick"] = "Style General",
	-- (Pages still there: as they are.)
	["Tooltips"] = "Tooltips", ["Heal Vision"] = "Heal Vision", ["Unit Style"] = "Unit Style", ["Profiles"] = "Profiles" }
local names, real = {}, {}
for name in pairs(NOW) do names[#names + 1] = name:gsub(" ", "_") real[names[#names]] = name end
table.sort(names)
dofile("Tools/offline/matrix.lua").Run({
	name = "favorite-old-" .. client,
	fixed = { client = client },
	dims = { { "page", names } },
	cell = function(c)
		return (ns.FavoriteLabel({ page = real[c.page], tabs = {} }))
	end,
	expect = function(c) return (ns.PageTileLabel(NOW[real[c.page]])) end,
})
