-- The Atmosphere effects' looks by Style's gates (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-06-atmosphere-looks-without-style.md):
--   python -I Tools/offline/run.py Tools/offline/atmospherelooksgatematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/atmospherelooksgatematrix.lua forever --base <ref>
-- Each effect's look (its Style page: Tint Style, Letterbox Style, Weather
-- Style) by every switch the gate reads: the Style part loaded or left out
-- (Load Style; LEFT_OUT_SWITCHES.styleGeneral, as its ModuleLeftOut sets it),
-- the Atmosphere part loaded or left out (its ModuleLeftOut's keys, set here
-- the same way: the effects' code stays loaded, only the gates are asked),
-- Enable Style on/off, the look page's own switch on/off, the Atmosphere
-- hub's master (visualEffects) on/off. Each cell:
--   look= one of its settings as the effect draws it: saved or default
--         (tint: a zone's tint of yours, ns.GetZoneTintInfo; letterbox: the
--         bars' size, ns.LetterboxLook; weather: its blend time, ns.WeatherBlendTime)
--   page= its page's switch as the options grey by it (ns.PageSetting): on or grey
-- The rule (2026-12-06, the user: "i think we have the same issue with tint"):
-- we draw the tint, the bars and the weather, so with Style left out each
-- look still goes by its page, under the Atmosphere hub's master (Style's is
-- gone with it). With Style loaded nothing changes: Enable Style holds them.
-- Atmosphere left out: off, whatever Style says.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

-- (The keys Atmosphere's ModuleLeftOut sets, Core.lua.)
local ATMOSPHERE_OUT = { "visualEffects", "letterboxPage", "tintPage", "weatherPage", "screenEffectsPage", "graphicsPlus",
	"musicInCinematic", "letterboxStyle", "tintStyle", "weatherStyle", "depthOfField" }

-- name, its page's switch, how to read its look (saved or default).
local LOOKS = {
	{ "tint", "tintStyle", function()
		local was = db.zoneTints
		db.zoneTints = { ["Elwynn Forest"] = "none" }
		local _, _, yours = ns.GetZoneTintInfo("Elwynn Forest")
		db.zoneTints = was
		return yours and "saved" or "default"
	end },
	{ "letterbox", "letterboxStyle", function()
		local was = db.letterboxSize
		db.letterboxSize = 0.123
		local got = ns.LetterboxLook().letterboxSize
		db.letterboxSize = was
		return got == 0.123 and "saved" or "default"
	end },
	{ "weather", "weatherStyle", function()
		local was = db.weatherBlendTime
		db.weatherBlendTime = 7.5
		local got = ns.WeatherBlendTime()
		db.weatherBlendTime = was
		return got == 7.5 and "saved" or "default"
	end },
}
local byName, names = {}, {}
for _, v in ipairs(LOOKS) do
	byName[v[1]] = v
	names[#names + 1] = v[1]
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "atmosphere-looks-gate-retail" or "atmosphere-looks-gate",
	fixed = { client = client },
	dims = {
		{ "effect", names },
		{ "style", { "loaded", "out" } },
		{ "atmosphere", { "loaded", "out" } },
		{ "styleGeneral", { "on", "off" } },
		{ "look", { "on", "off" } },
		{ "effects", { "on", "off" } },
	},
	cell = function(c)
		local v = byName[c.effect]
		local wasGeneral, wasEffects, wasSwitch = db.styleGeneral, db.visualEffects, db[v[2]]
		db.styleGeneral = c.styleGeneral == "on"
		db.visualEffects = c.effects == "on"
		db[v[2]] = c.look == "on"
		local left = ns.LEFT_OUT_SWITCHES
		local wasLeft = {}
		for _, key in ipairs(ATMOSPHERE_OUT) do wasLeft[key] = left[key] end
		left.styleGeneral = c.style == "out" or nil
		if c.atmosphere == "out" then
			for _, key in ipairs(ATMOSPHERE_OUT) do left[key] = true end
		end
		local out
		local ok, err = pcall(function()
			out = ("look=%s page=%s"):format(v[3](), ns.PageSetting(v[2]) and "on" or "grey")
		end)
		left.styleGeneral = nil
		for _, key in ipairs(ATMOSPHERE_OUT) do left[key] = wasLeft[key] end
		db.styleGeneral, db.visualEffects, db[v[2]] = wasGeneral, wasEffects, wasSwitch
		if not ok then return "error: " .. tostring(err) end
		return out
	end,
	-- What's right: Atmosphere left out, off; Style loaded, by Enable Style and
	-- the page (as before); Style left out, by the page under the Atmosphere
	-- hub's master.
	pins = {
		{ "", "look=default page=grey" },
		{ "style=loaded atmosphere=loaded styleGeneral=on look=on", "look=saved page=on" },
		-- (The tint by its own switch, Enable Style on or off, since 2026-12-25, OK'd by the user:
		-- Tools/audits/2026-12-25-style-only-the-games-frames.md.)
		{ "effect=tint style=loaded atmosphere=loaded look=on", "look=saved page=on" },
		{ "style=out atmosphere=loaded look=on effects=on", "look=saved page=on" },
		-- (The letterbox's and weather's are on their own pages since 2026-12-26, the user's pick: Enable Style no
		-- longer holds them, the Atmosphere hub's master does, Style loaded or not.)
		{ "effect=letterbox style=loaded", "look=default page=grey" },
		{ "effect=letterbox style=loaded atmosphere=loaded look=on effects=on", "look=saved page=on" },
		{ "effect=weather style=loaded", "look=default page=grey" },
		{ "effect=weather style=loaded atmosphere=loaded look=on effects=on", "look=saved page=on" },
	},
})
