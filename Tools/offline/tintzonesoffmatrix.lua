-- The time of day colors with the Zones switch on or off (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-18-tint-zones-off-time-settings.md):
--   python -I Tools/offline/run.py Tools/offline/tintzonesoffmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tintzonesoffmatrix.lua --base <ref>
-- The Time of day page's own settings (a phase's color, a phase's strength, the clock) are that page's, not the
-- Zones page's: the Zones switch off is only "no zone moods" (the tooltips: "this page keeps its settings"; the
-- user 2026-12-18, "the switches are the parts"). Before, Tint.lua's Look() handed back the defaults while Zones
-- was off, so a Night you made red drew the built-in Night, and the sliders did nothing.
-- Each cell: the time of day color the page draws at 02:00 (Night), with the Zones switch on or off and the
-- player's own Night color, Night strength, both or neither saved.
local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
end)
-- luacheck: pop

local db = ns.GetDB()
db.styleGeneral, db.visualEffects, db.tintPage = true, true, true
db.tintPreviewHour, db.tintClock = 2, "game"
ns.SetTintPreview(true)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tint-zones-off-time",
	fixed = { client = client },
	dims = {
		{ "zones", { "on", "off" } },
		{ "own", { "none", "color", "strength" } },
	},
	cell = function(c)
		db.tintStyle = c.zones == "on"
		db.timePhaseColors = c.own == "color" and { Night = { 1, 0, 0 } } or nil
		db.timePhaseStrength = c.own == "strength" and { Night = 0.5 } or nil
		ns.RefreshTint()
		local top = ns.GetTintPictureColors("timeofday")
		return top and ("night=%.3f,%.3f,%.3f"):format(top[1], top[2], top[3]) or "none"
	end,
	pins = {
		{ "own=none", "night=0.800,0.832,0.952" },
		{ "own=color", "night=1.000,0.600,0.600" },
		{ "own=strength", "night=0.750,0.790,0.940" },
	},
})
