-- /cine why's Quality of Life rows, each with a line's switch on that page, not a page's (B290; the audit kit's matrix,
-- fix card Tools/audits/2026-12-28-why-line-switch.md):
--   python -I Tools/offline/run.py Tools/offline/whyqolmatrix.lua [forever|retail] < /dev/null
-- row: each of them, and a Vision for the pages that do have a switch of their own. switch: on or off.
-- Each cell: the row's status and its line.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
ns.HunterHelpers, ns.DruidHelpers = function() return true end, function() return true end -- (each class's row)
-- luacheck: pop
local KEYS = { Fishing = "handleFishing", Hunter = "handleHunter", Druid = "handleDruid", Keyboard_Map = "keyboardMap", Wheels = "wheelsOn" }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "why-qol-switch",
	fixed = { client = client },
	dims = { { "row", { "Fishing", "Hunter", "Druid", "Keyboard_Map", "Wheels", "Heal_Vision" } }, { "switch", { "on", "off" } } },
	cell = function(c)
		local name = c.row:gsub("_", " ")
		local vision = c.row == "Heal_Vision"
		ns.db[vision and "handleHealVision" or KEYS[c.row]] = c.switch == "on"
		for _, provider in ipairs(ns.WhyProviders()) do
			if provider.id == (vision and "visions" or "qol") then
				for _, section in ipairs(provider.fn()) do
					for _, row in ipairs(section.rows) do
						if row.key == "page:" .. name then
							return row.status == "off" and "off: " .. row.main.text or "not off"
						end
					end
				end
			end
		end
		return "no row"
	end,
	pins = {
		{ "switch=on", "not off" },
		{ "row=Fishing switch=off", "off: Fishing is off" },
		{ "row=Hunter switch=off", "off: Hunter is off" },
		{ "row=Druid switch=off", "off: Druid is off" },
		{ "row=Keyboard_Map switch=off", "off: Keyboard Map is off" },
		{ "row=Wheels switch=off", "off: Wheels is off" },
		{ "row=Heal_Vision switch=off", "off: Its Enable Page switch is off" },
	},
})
