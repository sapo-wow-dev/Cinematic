-- The tint's three parts, equal since 2026-12-26 (the user: "should we make them all same level?"; offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/tintparts.lua [forever|retail] < /dev/null
-- Time of day, Zones and Color tint: each its own switch and its own Off, CineMode or Always (Core.lua's ns.TintAsked,
-- Tint.lua's LivePreset and ns.tintColor.Fade). 1. A player from before sees the same: every state of the old switches and
-- tick, old rule against new. 2. What draws in and out of CineMode, every switch and tick. 3. Fades, no jump. 4. The three
-- rows. 5. The welcome window's Tint, all three at once.
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122 212
local function Save(settings) settings.profileChosen = true return settings end
CinematicDB = Save({ tintPage = false, outsideCineTint = true, tintColorOn = true,
	profiles = { Off = { tintPage = false, tintStyle = true, tintColorOn = true }, On = { tintPage = true, outsideCineTint = true },
		Held = { outsideCineTint = false }, Nothing = { fadeUI = true }, Wrapped = { settings = { tintPage = false } } },
	profileBackups = { Off = { { settings = { tintPage = false } } } } })
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
	rawset(_G, "GetGameTime", function() return 23, 0 end)
	local map = rawget(_G, "C_Map")
	if type(map) ~= "table" then map = {} rawset(_G, "C_Map", map) end
	local NAMES = { [1] = "Dun Morogh" }
	rawset(map, "GetAreaInfo", function(id) return NAMES[id] or ("Zone " .. id) end)
	rawset(_G, "GetRealZoneText", function() return "Dun Morogh" end)
	rawset(_G, "GetSubZoneText", function() return "" end)
end)
local now = 100
GetTime = function() return now end
-- luacheck: pop
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db

-- 1. Players from before.
local function Said(t)
	return ("%s %s %s / %s %s %s"):format(tostring(t.tintPage), tostring(t.tintStyle), tostring(t.tintColorOn),
		tostring(t.outsideCineTint), tostring(t.outsideCineZones), tostring(t.outsideCineTintColor))
end
local function Is(name, t, want) Check(name, Said(t) == want, Said(t)) end
Check("the update ran, for an existing player", db.tintPartsV1 == true and not ns.newInstall)
Is("live, Time of day off: all three off, each on Always", db, "false false false / true true true")
Is("a copy with it off: all off", db.profiles.Off, "false false false / nil nil nil")
Is("a copy on, Always: each on Always", db.profiles.On, "true nil nil / true true true")
Is("a copy held to CineMode: each held", db.profiles.Held, "nil nil nil / false false false")
Is("a copy that says nothing: nothing said", db.profiles.Nothing, "nil nil nil / nil nil nil")
Is("a wrapped copy", db.profiles.Wrapped.settings, "false false nil / nil nil nil")
Is("a backup", db.profileBackups.Off[1].settings, "false false nil / nil nil nil")
local blank = { tintPage = false, tintStyle = false }
local over = { tintPage = true }
ns.TintPartsForImport(over, blank)
Is("over Blank Slate with Time of day turned on: its zone moods kept", over, "true true nil / nil nil nil")
local still = {}
ns.TintPartsForImport(still, blank)
Is("over Blank Slate, nothing said: still nothing", still, "nil nil nil / nil nil nil")
local waiting = { tintPage = false, tintStyle = true, offUntilPicked = { tintPage = true } }
ns.TintPartsForImport(waiting)
Check("no profile picked yet: the held-off switches aren't theirs", waiting.tintStyle == true)
local base = ns.RawProfileBase and ns.RawProfileBase("Blank Slate")
if base then Check("Blank Slate: every part off", not ns.TintPartOn(base), Said(base)) end
local function Read(path) local f = assert(io.open(path, "rb")) local s = f:read("*a") f:close() return s end
local since, stamp = Read("Profiles/Share.lua"):match("< (%d+) and ns%.TintPartsForImport"), Read("Profiles/Share.lua"):match("defaultsSince = (%d+)")
Check("shared codes: from before its stamp only", since ~= nil and tonumber(stamp) >= tonumber(since), since)

-- What draws, once still: the look and the Color tint.
ns.RowOnNow = function() return true end
db.styleGeneral, db.visualEffects = true, true
db.tintStrength, db.tintDrift, db.weatherTintStrength, db.innGlow, db.tintFloor, db.mapDim = 1, false, 0, false, 0, 0
db.tintPreset, db.tintColor, db.tintColorStrength = "zonetime", "warm", 1
local function Run(cine, ticks)
	for _ = 1, ticks do
		now = now + 0.1
		ns.UpdateTint(ns.TintAsked(cine), 0.1, false, false)
	end
end
local function Drawn()
	local d = ns.tintDrawn or {}
	return (d.none and "none" or d.preset or "none") .. (ns.tintColor.drawn and "+color" or "")
end
local LOOK = { [true] = { [true] = "zonetime", [false] = "timeofday" }, [false] = { [true] = "zone", [false] = "none" } }
local function Set(time, zone, color, tTick, zTick, cTick)
	db.tintPage, db.tintStyle, db.tintColorOn = time, zone, color
	db.outsideCineTint, db.outsideCineZones, db.outsideCineTintColor = tTick, zTick, cTick
	if ns.tintPace.LiveAgain then ns.tintPace.LiveAgain() end
	ns.RefreshTint()
end

-- 2 (and 1 again, by what draws). Every switch and tick, in and out of CineMode.
local wrong, asked, kept = {}, 0, {}
for bits = 0, 127 do
	local function Bit(n) return math.floor(bits / 2 ^ n) % 2 == 1 end
	local time, zone, color, cine = Bit(0), Bit(1), Bit(2), Bit(6)
	local tTick, zTick, cTick = Bit(3), Bit(4), Bit(5)
	Set(time, zone, color, tTick, zTick, cTick)
	Run(cine, 80)
	local t, z, c = time and (cine or tTick), zone and (cine or zTick), color and (cine or cTick)
	local want = LOOK[t][z] .. (c and "+color" or "")
	local got = Drawn()
	asked = asked + 1
	if got ~= want then wrong[#wrong + 1] = ("%d: %s, want %s"):format(bits, got, want) end
	-- (The old rule: Time of day's switch and tick over all three.)
	if tTick == zTick and tTick == cTick then
		local old = time and (cine or tTick)
		local oldWant = old and (LOOK[true][zone] .. (color and "+color" or "")) or "none"
		local store = { tintPage = time, tintStyle = zone, tintColorOn = color, outsideCineTint = tTick }
		ns.TintPartsForImport(store)
		Set(store.tintPage, store.tintStyle, store.tintColorOn, tTick, store.outsideCineZones, store.outsideCineTintColor)
		Run(cine, 80)
		if Drawn() ~= oldWant then kept[#kept + 1] = ("%d: %s, was %s"):format(bits, Drawn(), oldWant) end
	end
end
Check(asked .. " states of the switches, ticks and CineMode draw their parts alone", #wrong == 0, table.concat(wrong, "; ", 1, math.min(4, #wrong)))
Check("a player from before sees what they saw, each state", #kept == 0, table.concat(kept, "; ", 1, math.min(4, #kept)))

-- 3. CineMode going, the Color tint on Always and the rest not: the rest fades out, the color stays; and back.
Set(true, true, true, false, false, true)
Run(true, 80)
local full = ns.tintDrawn.strength
Run(false, 5)
local part = ns.tintDrawn.strength
Check("CineMode ends: Time of day and Zones fade, no jump", part < full and part > 0, ("%.2f of %.2f"):format(part, full))
Check("the Color tint stays whole meanwhile", ns.tintColor.drawn and ns.tintColor.level == 1)
Run(false, 80)
Check("then the Color tint alone", Drawn() == "none+color", Drawn())
Set(true, false, true, true, false, false)
Run(true, 80)
Run(false, 5)
local level = ns.tintColor.level
Check("the other way: the Color tint fades, no jump", level > 0 and level < 1 and Drawn() == "timeofday+color", level)
Run(false, 80)
Check("then Time of day alone", Drawn() == "timeofday", Drawn())
-- All on CineMode: the whole tint fades as it was, no part swapped on the way out.
Set(true, true, true, false, false, false)
Run(true, 80)
now = now + 0.02
ns.UpdateTint(ns.TintAsked(false), 0.02, false, false)
Check("all on CineMode: fades out whole", Drawn() == "zonetime+color" and ns.tintColor.level == 1, Drawn())
Run(false, 80)
Check("and is gone", Drawn() == "none", Drawn())

-- 4. The rows on Atmosphere's page: equal, by their pages' names, each writing its own keys.
local page = ns.settingsCanvases.Effects
if ns.MakeLazyPages then ns.MakeLazyPages("tint parts") end
while page and page ~= UIParent do page:Show() page = page:GetParent() end
local list, rows, order = ns.hubCardsMade.Atmosphere, {}, {}
for _, card in ipairs(list.cards) do rows[card.entry.open] = card order[#order + 1] = card.name:GetText() end
Check("the list starts Time of day, Zones, Color tint", table.concat(order, ","):find("^Time of day,Zones,Color tint,") ~= nil, table.concat(order, ","))
local function Left(card) return select(4, card.picture:GetPoint(1)) end
Check("on one level", rows.Tint and Left(rows.Tint) == Left(rows["Tint Zones"]) and Left(rows.Tint) == Left(rows["Tint Style"])
	and Left(rows.Tint) == Left(rows.Letterbox))
local KEYS = { "tintPage", "tintStyle", "tintColorOn", "outsideCineTint", "outsideCineZones", "outsideCineTintColor" }
local OWN = { Tint = { "tintPage", "outsideCineTint" }, ["Tint Zones"] = { "tintStyle", "outsideCineZones" },
	["Tint Style"] = { "tintColorOn", "outsideCineTintColor" } }
for name, own in pairs(OWN) do
	Set(true, true, true, false, false, false)
	list.Refresh()
	local before = {}
	for _, key in ipairs(KEYS) do before[key] = db[key] end
	local drop, reads = rows[name].control, {}
	for _, i in ipairs({ 3, 1, 2 }) do
		ns.OutsideApply(drop.state, drop.ticks, i)
		list.Refresh()
		reads[#reads + 1] = drop.label:GetText()
		if i == 3 then Check(name .. ": Always is its tick", db[own[1]] and db[own[2]] == true) end
		if i == 1 then Check(name .. ": Off is its switch", not db[own[1]]) end
		for _, key in ipairs(KEYS) do
			if key ~= own[1] and key ~= own[2] and db[key] ~= before[key] then Check(name .. " left " .. key .. " alone", false) end
		end
	end
	Check(name .. ": Always, Off, CineMode read back", table.concat(reads, ",") == "Always,Off,CineMode", table.concat(reads, ","))
end

-- 5. The welcome window's Tint: all off, and back as they were.
Set(true, false, true, false, false, false)
ns.SetTint(false)
Check("all off at once", not ns.TintPartOn(db))
ns.SetTint(true)
Check("and on again as they were", db.tintPage and not db.tintStyle and db.tintColorOn)

print(fails == 0 and "all PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
