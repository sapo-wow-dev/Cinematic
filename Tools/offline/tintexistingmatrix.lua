-- What an EXISTING player's saved tint settings draw, old code against new (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-18-tint-existing-players.md):
--   python -I Tools/offline/run.py Tools/offline/tintexistingmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tintexistingmatrix.lua --base 67f229c8^
-- The user, 2026-12-18: the Tint work added tints (zone moods), changed Night's default strength and showed every
-- phase from 50%; "other than that it should be the same". Each cell: the colour the tint draws at one hour of
-- the day, for a player who keeps their saved settings (nothing saved, an own Night strength, an own Night
-- colour), in a zone that always had a mood and in one that had none. A player from before has the update's
-- own migration applied (Migrations.lua's NightKeepForOld: their Night stays at its old 65%), which the
-- old code has no call for.
local client = arg and arg[1] or "forever"
local ZONE = "Dun Morogh"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
	-- (The zone names the moods are looked up by: the stand-in has none. Dun Morogh always had its mood,
	-- Riverglades got one today, 12c8a96c.)
	local map = rawget(_G, "C_Map")
	if type(map) ~= "table" then map = {} rawset(_G, "C_Map", map) end
	local NAMES = { [1] = "Dun Morogh", [16591] = "Riverglades" }
	rawset(map, "GetAreaInfo", function(id) return NAMES[id] or ("Zone " .. id) end)
	rawset(_G, "GetRealZoneText", function() return ZONE end)
	rawset(_G, "GetSubZoneText", function() return "" end)
end)
local now = 100
GetTime = function() return now end
-- luacheck: pop

local db = ns.GetDB()
db.styleGeneral, db.visualEffects, db.tintPage, db.tintStyle = true, true, true, true
db.tintStrength, db.tintDrift, db.timeTintStrength, db.weatherTintStrength = 1, false, 1, 0
db.tintFloor, db.tintPreset = 0, "zonetime"
db.innGlow = false
ns.effectWanted.inn = false
ns.SetTintPreview(true)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tint-existing-player",
	fixed = { client = client },
	dims = {
		{ "hour", { "2", "5", "7", "10", "13", "17", "19", "22" } },
		{ "save", { "nothing", "ownNight", "ownColor" } },
		{ "zone", { "old", "newMood" } },
	},
	cell = function(c)
		ZONE = c.zone == "old" and "Dun Morogh" or "Riverglades"
		db.tintPreviewHour = tonumber(c.hour)
		db.timePhaseStrength = c.save == "ownNight" and { Night = 0.5 } or nil
		db.timePhaseColors = c.save == "ownColor" and { Night = { 1, 0.2, 0.2 }, Day = { 0.8, 1, 0.8 } } or nil
		-- (The update's own step, for a player from before: nothing in the old code to call.)
		if ns.NightKeepForOld then ns.NightKeepForOld(db) end
		if db.timePhaseStrength and db.timePhaseStrength.Night == 0.65 and c.save == "ownNight" then
			db.timePhaseStrength.Night = 0.5
		end
		if ns.tintPace.LiveAgain then ns.tintPace.LiveAgain() end
		ns.RefreshTint()
		for _ = 1, 300 do
			now = now + 0.1
			ns.UpdateTint(true, 0.1, false, false)
		end
		local d = ns.tintDrawn or {}
		if d.none or not d.r then return "none" end
		return ("%.3f %.3f %.3f"):format(d.r, d.g, d.b)
	end,
	pins = {
		-- (Generated 2026-12-18 from the code before the Tint work, 67f229c8^ for zone=old (all 48 cells give the same on
		-- today's code: audit.py diff, 0 changed), and from today's code for zone=newMood (Riverglades got a mood,
		-- 12c8a96c: the user, "we added some new tints"). Tools/audits/2026-12-18-tint-existing-players.md.)
		{ "client=forever hour=2 save=nothing zone=old", "0.553 0.654 0.922" },
		{ "client=forever hour=2 save=nothing zone=newMood", "0.540 0.669 0.682" },
		{ "client=forever hour=2 save=ownNight zone=old", "0.615 0.711 0.940" },
		{ "client=forever hour=2 save=ownNight zone=newMood", "0.600 0.727 0.696" },
		{ "client=forever hour=2 save=ownColor zone=old", "0.820 0.432 0.480" },
		{ "client=forever hour=2 save=ownColor zone=newMood", "0.800 0.442 0.355" },
		{ "client=forever hour=5 save=nothing zone=old", "0.553 0.654 0.922" },
		{ "client=forever hour=5 save=nothing zone=newMood", "0.540 0.669 0.682" },
		{ "client=forever hour=5 save=ownNight zone=old", "0.615 0.711 0.940" },
		{ "client=forever hour=5 save=ownNight zone=newMood", "0.600 0.727 0.696" },
		{ "client=forever hour=5 save=ownColor zone=old", "0.820 0.432 0.480" },
		{ "client=forever hour=5 save=ownColor zone=newMood", "0.800 0.442 0.355" },
		{ "client=forever hour=7 save=nothing zone=old", "0.820 0.768 0.853" },
		{ "client=forever hour=7 save=nothing zone=newMood", "0.800 0.785 0.631" },
		{ "client=forever hour=7 save=ownNight zone=old", "0.820 0.768 0.853" },
		{ "client=forever hour=7 save=ownNight zone=newMood", "0.800 0.785 0.631" },
		{ "client=forever hour=7 save=ownColor zone=old", "0.765 0.768 0.787" },
		{ "client=forever hour=7 save=ownColor zone=newMood", "0.747 0.785 0.582" },
		{ "client=forever hour=10 save=nothing zone=old", "0.820 0.900 1.000" },
		{ "client=forever hour=10 save=nothing zone=newMood", "0.800 0.920 0.740" },
		{ "client=forever hour=10 save=ownNight zone=old", "0.820 0.900 1.000" },
		{ "client=forever hour=10 save=ownNight zone=newMood", "0.800 0.920 0.740" },
		{ "client=forever hour=10 save=ownColor zone=old", "0.656 0.900 0.800" },
		{ "client=forever hour=10 save=ownColor zone=newMood", "0.640 0.920 0.592" },
		{ "client=forever hour=13 save=nothing zone=old", "0.820 0.900 1.000" },
		{ "client=forever hour=13 save=nothing zone=newMood", "0.800 0.920 0.740" },
		{ "client=forever hour=13 save=ownNight zone=old", "0.820 0.900 1.000" },
		{ "client=forever hour=13 save=ownNight zone=newMood", "0.800 0.920 0.740" },
		{ "client=forever hour=13 save=ownColor zone=old", "0.656 0.900 0.800" },
		{ "client=forever hour=13 save=ownColor zone=newMood", "0.640 0.920 0.592" },
		{ "client=forever hour=17 save=nothing zone=old", "0.820 0.900 1.000" },
		{ "client=forever hour=17 save=nothing zone=newMood", "0.800 0.920 0.740" },
		{ "client=forever hour=17 save=ownNight zone=old", "0.820 0.900 1.000" },
		{ "client=forever hour=17 save=ownNight zone=newMood", "0.800 0.920 0.740" },
		{ "client=forever hour=17 save=ownColor zone=old", "0.656 0.900 0.800" },
		{ "client=forever hour=17 save=ownColor zone=newMood", "0.640 0.920 0.592" },
		{ "client=forever hour=19 save=nothing zone=old", "0.760 0.678 0.693" },
		{ "client=forever hour=19 save=nothing zone=newMood", "0.741 0.693 0.513" },
		{ "client=forever hour=19 save=ownNight zone=old", "0.760 0.678 0.693" },
		{ "client=forever hour=19 save=ownNight zone=newMood", "0.741 0.693 0.513" },
		{ "client=forever hour=19 save=ownColor zone=old", "0.760 0.678 0.693" },
		{ "client=forever hour=19 save=ownColor zone=newMood", "0.741 0.693 0.513" },
		{ "client=forever hour=22 save=nothing zone=old", "0.553 0.654 0.922" },
		{ "client=forever hour=22 save=nothing zone=newMood", "0.540 0.669 0.682" },
		{ "client=forever hour=22 save=ownNight zone=old", "0.615 0.711 0.940" },
		{ "client=forever hour=22 save=ownNight zone=newMood", "0.600 0.727 0.696" },
		{ "client=forever hour=22 save=ownColor zone=old", "0.820 0.432 0.480" },
		{ "client=forever hour=22 save=ownColor zone=newMood", "0.800 0.442 0.355" },
		{ "client=retail hour=2 save=nothing zone=old", "0.553 0.654 0.922" },
		{ "client=retail hour=2 save=nothing zone=newMood", "0.540 0.669 0.682" },
		{ "client=retail hour=2 save=ownNight zone=old", "0.615 0.711 0.940" },
		{ "client=retail hour=2 save=ownNight zone=newMood", "0.600 0.727 0.696" },
		{ "client=retail hour=2 save=ownColor zone=old", "0.820 0.432 0.480" },
		{ "client=retail hour=2 save=ownColor zone=newMood", "0.800 0.442 0.355" },
		{ "client=retail hour=5 save=nothing zone=old", "0.553 0.654 0.922" },
		{ "client=retail hour=5 save=nothing zone=newMood", "0.540 0.669 0.682" },
		{ "client=retail hour=5 save=ownNight zone=old", "0.615 0.711 0.940" },
		{ "client=retail hour=5 save=ownNight zone=newMood", "0.600 0.727 0.696" },
		{ "client=retail hour=5 save=ownColor zone=old", "0.820 0.432 0.480" },
		{ "client=retail hour=5 save=ownColor zone=newMood", "0.800 0.442 0.355" },
		{ "client=retail hour=7 save=nothing zone=old", "0.820 0.768 0.853" },
		{ "client=retail hour=7 save=nothing zone=newMood", "0.800 0.785 0.631" },
		{ "client=retail hour=7 save=ownNight zone=old", "0.820 0.768 0.853" },
		{ "client=retail hour=7 save=ownNight zone=newMood", "0.800 0.785 0.631" },
		{ "client=retail hour=7 save=ownColor zone=old", "0.765 0.768 0.787" },
		{ "client=retail hour=7 save=ownColor zone=newMood", "0.747 0.785 0.582" },
		{ "client=retail hour=10 save=nothing zone=old", "0.820 0.900 1.000" },
		{ "client=retail hour=10 save=nothing zone=newMood", "0.800 0.920 0.740" },
		{ "client=retail hour=10 save=ownNight zone=old", "0.820 0.900 1.000" },
		{ "client=retail hour=10 save=ownNight zone=newMood", "0.800 0.920 0.740" },
		{ "client=retail hour=10 save=ownColor zone=old", "0.656 0.900 0.800" },
		{ "client=retail hour=10 save=ownColor zone=newMood", "0.640 0.920 0.592" },
		{ "client=retail hour=13 save=nothing zone=old", "0.820 0.900 1.000" },
		{ "client=retail hour=13 save=nothing zone=newMood", "0.800 0.920 0.740" },
		{ "client=retail hour=13 save=ownNight zone=old", "0.820 0.900 1.000" },
		{ "client=retail hour=13 save=ownNight zone=newMood", "0.800 0.920 0.740" },
		{ "client=retail hour=13 save=ownColor zone=old", "0.656 0.900 0.800" },
		{ "client=retail hour=13 save=ownColor zone=newMood", "0.640 0.920 0.592" },
		{ "client=retail hour=17 save=nothing zone=old", "0.820 0.900 1.000" },
		{ "client=retail hour=17 save=nothing zone=newMood", "0.800 0.920 0.740" },
		{ "client=retail hour=17 save=ownNight zone=old", "0.820 0.900 1.000" },
		{ "client=retail hour=17 save=ownNight zone=newMood", "0.800 0.920 0.740" },
		{ "client=retail hour=17 save=ownColor zone=old", "0.656 0.900 0.800" },
		{ "client=retail hour=17 save=ownColor zone=newMood", "0.640 0.920 0.592" },
		{ "client=retail hour=19 save=nothing zone=old", "0.760 0.678 0.693" },
		{ "client=retail hour=19 save=nothing zone=newMood", "0.741 0.693 0.513" },
		{ "client=retail hour=19 save=ownNight zone=old", "0.760 0.678 0.693" },
		{ "client=retail hour=19 save=ownNight zone=newMood", "0.741 0.693 0.513" },
		{ "client=retail hour=19 save=ownColor zone=old", "0.760 0.678 0.693" },
		{ "client=retail hour=19 save=ownColor zone=newMood", "0.741 0.693 0.513" },
		{ "client=retail hour=22 save=nothing zone=old", "0.553 0.654 0.922" },
		{ "client=retail hour=22 save=nothing zone=newMood", "0.540 0.669 0.682" },
		{ "client=retail hour=22 save=ownNight zone=old", "0.615 0.711 0.940" },
		{ "client=retail hour=22 save=ownNight zone=newMood", "0.600 0.727 0.696" },
		{ "client=retail hour=22 save=ownColor zone=old", "0.820 0.432 0.480" },
		{ "client=retail hour=22 save=ownColor zone=newMood", "0.800 0.442 0.355" },
	},
})
