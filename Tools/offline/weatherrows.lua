-- What an existing player's weather looks like after the Weather page got a row per weather (ns.WeatherRowsForImport,
-- Migrations.lua's weatherRowsV1):
--   python -I Tools/offline/run.py Tools/offline/weatherrows.lua [forever|retail] < /dev/null
-- Every mix of the old settings, each off, at 0, and up: in each weather, light and heavy, the color, the game's own
-- weather's level, the view, frost, the lens and lightning come out as the old code had them. A second pass changes
-- nothing, the old settings are gone, and what a player had off stays off.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
CinematicDB = { profile = "Mine", liveProfile = "Mine", profileChosen = true, weatherTint = true, weatherTintStrength = 0.4,
	weatherFrost = true, weatherFrostStrength = 0.7, frostAlways = true, rainViewScale = 0,
	profiles = { Mine = { rainViewScale = 0.5 }, Off = { weatherTint = false, weatherTintStrength = 0.4 }, Plain = {} } }
local steps = assert(io.open("Migrations.lua", "rb"))
for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
	if key ~= "weatherRowsV1" then CinematicDB[key] = true end
end
steps:close()
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local pass, fail = 0, 0
local function Check(ok, what, got)
	if ok then pass = pass + 1 return end
	fail = fail + 1
	if fail <= 20 then print("FAIL " .. what .. (got ~= nil and ("  (" .. tostring(got) .. ")") or "")) end
end
local OLD = { "weatherTint", "weatherTintStrength", "weatherDensityOn", "weatherDensityLevel", "rainViewOn", "rainViewScale" }
local db = ns.db
-- The live settings and the saved profiles, as loaded.
Check(db.weatherRowsV1 and db.weatherRainOn and db.weatherSnowOn and db.weatherSandstormOn, "live: a weather's color on everywhere: all three on")
for _, name in ipairs({ "Rain", "Snow", "Sandstorm" }) do
	Check(ns.WeatherPart(name, "color") == 0.4 and ns.WeatherPart(name, "view") == 0, "live: " .. name .. "'s color 40%, no shorter view")
end
Check(ns.WeatherPart("Snow", "frost") == 0.7 and db.weatherFrostFlat and db.frostAlways and db.weatherOldFades, "live: the year-round frost as it was")
Check(ns.WeatherPart("Rain", "lens") == 0 and not db.weatherRainLensFlat, "live: no rain on the lens, as before")
local mine, off, plain = db.profiles.Mine, db.profiles.Off, db.profiles.Plain
Check(mine.weatherSandstormOn and mine.weatherSandstormViewStrength == 0.5 and not mine.weatherSandstormTint, "a saved profile: its shorter view in all three")
Check(not off.weatherRainOn and off.weatherRainTintStrength == 0.4, "a profile with it switched off: off, its strength kept")
local wrote
for key in pairs(plain) do if key:find("^weather") or key:find("^rainView") then wrote = key end end
Check(wrote == nil, "a profile with none of it: untouched", wrote)
for _, key in ipairs(OLD) do Check(db[key] == nil and mine[key] == nil and off[key] == nil, "gone: " .. key) end

-- Every mix, as a store of its own.
local function Same(a, b) return math.abs(a - b) < 1e-9 end
local STATES = { { true, 0 }, { true, 0.6 }, { false, 0.6 }, {} }
local PAIRS = { { "weatherTint", "weatherTintStrength" }, { "weatherDensityOn", "weatherDensityLevel" }, { "rainViewOn", "rainViewScale" },
	{ "weatherFrost", "weatherFrostStrength" }, { "weatherRainLens", "weatherRainLensStrength" }, { "weatherLightning", "weatherLightningStrength" } }
local real = ns.db
for mix = 0, 4 ^ #PAIRS - 1 do
	local store, was = {}, {}
	for i, pair in ipairs(PAIRS) do
		local state = STATES[math.floor(mix / 4 ^ (i - 1)) % 4 + 1]
		store[pair[1]], store[pair[2]] = state[1], state[2] and (i == 2 and state[2] > 0 and 2 or state[2]) or state[2]
		was[i] = state[1] and state[2] > 0 and store[pair[2]] or 0
	end
	ns.WeatherRowsForImport(store)
	local full = setmetatable({}, { __index = function(_, key)
		if store[key] ~= nil then return store[key] end
		return ns.DEFAULTS[key]
	end })
	ns.db = full
	for name, parts in pairs(ns.WEATHER_PARTS) do
		Check(Same(ns.WeatherPart(name, "color"), was[1]), "mix " .. mix .. ": " .. name .. " color", ns.WeatherPart(name, "color"))
		Check(Same(ns.WeatherPart(name, "density"), was[2]), "mix " .. mix .. ": " .. name .. " heavier", ns.WeatherPart(name, "density"))
		Check(Same(ns.WeatherPart(name, "view"), was[3]), "mix " .. mix .. ": " .. name .. " view", ns.WeatherPart(name, "view"))
		local any = was[1] > 0 or was[2] > 0 or was[3] > 0 or name == "Snow" and was[4] > 0 or name == "Rain" and (was[5] > 0 or was[6] > 0)
		Check((full[parts.on] or false) == (any or false), "mix " .. mix .. ": " .. name .. " on only with something on")
	end
	for i, each in ipairs({ { "Snow", "frost", "weatherFrostFlat" }, { "Rain", "lens", "weatherRainLensFlat" }, { "Rain", "lightning", "weatherLightningFlat" } }) do
		local value = ns.WeatherPart(each[1], each[2])
		Check(Same(value, was[i + 3]) and full[each[3]] == (was[i + 3] > 0), "mix " .. mix .. ": " .. each[2] .. " at its full strength in light weather", value)
	end
	Check(full.weatherOldFades == (was[3] > 0 or was[4] > 0 or was[5] > 0), "mix " .. mix .. ": the old fades")
end
ns.db = real
-- luacheck: pop
print(("weather rows, %s: %d pass, %d fail"):format(client, pass, fail))
if fail > 0 or pass == 0 then os.exit(1) end
print("all passed")
