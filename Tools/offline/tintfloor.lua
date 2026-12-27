-- Never darker than (the Tint page's floor) and Night darkness (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/tintfloor.lua <forever|retail> < /dev/null
-- Tint.lua's ApplyTint with the time-of-day look at night (hour 2, previewed):
--   floor Off (0 or nothing saved, an old save) draws the colour as before;
--   Night at full strength is darker than the default 65%;
--   a floor above the tint's brightness lifts it to the floor, toward white;
--   a floor below it changes nothing;
--   a dark custom colour is lifted the same way, and the weather's colour counts;
--   the Night slider's setter keeps nothing of its own at the default (65%).
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b, tol) return type(a) == "number" and math.abs(a - b) < (tol or 0.005) end

-- luacheck: push ignore 121 122
local now = 100
GetTime = function() return now end
-- luacheck: pop

local db = ns.GetDB()
db.tintPage, db.tintStyle, db.styleGeneral, db.visualEffects = true, true, true, true
db.tintPreset, db.tintStrength, db.tintDrift = "timeofday", 1, false
db.timeTintStrength = 1
db.tintPreviewHour = 2
db.innGlow = false -- (out of an inn: the tint at its full strength, not softened to 40%)
ns.effectWanted.inn = false
ns.SetTintPreview(true)

local function Run()
	ns.RefreshTint()
	for _ = 1, 60 do
		now = now + 0.1
		ns.UpdateTint(true, 0.1, false, false)
	end
end
local function Drawn() return ns.tintDrawn or {} end
local function Luma(d) return (d.r or 1) * 0.299 + (d.g or 1) * 0.587 + (d.b or 1) * 0.114 end

Check("Never darker than is Off by default", ns.DEFAULTS.tintFloor == 0, ns.DEFAULTS.tintFloor)

-- Old save: no tintFloor at all, and 0: the built-in night (0.5, 0.58, 0.88 at 65%, what an existing player
-- has written for them now: Migrations.lua's NightKeepForOld).
db.timePhaseStrength = {}
ns.NightKeepForOld(db)
Check("an old save keeps Night at 65% (written for it)", db.timePhaseStrength.Night == 0.65, db.timePhaseStrength.Night)
local own = { timePhaseStrength = { Night = 0.3 } }
ns.NightKeepForOld(own)
Check("an own Night strength is left alone", own.timePhaseStrength.Night == 0.3)
local bare = {}
ns.NightKeepForOld(bare)
Check("a profile with no phase strengths gets 65% too", bare.timePhaseStrength and bare.timePhaseStrength.Night == 0.65)
db.tintFloor = nil
Run()
local d = Drawn()
Check("no floor saved: night as before", Near(d.r, 0.675) and Near(d.g, 0.727) and Near(d.b, 0.922),
	("%.3f %.3f %.3f"):format(d.r or -1, d.g or -1, d.b or -1))
local before = Luma(d)
db.tintFloor = 0
Run()
Check("floor 0: the same colour", Near(Luma(Drawn()), before), Luma(Drawn()))

-- Night darkness: full strength is darker, the default keeps no saved value.
ns.SetTimePhaseStrength("Night", 1)
Run()
local full = Luma(Drawn())
Check("Night darkness 100% is darker than the default", full < before - 0.05, ("%.3f vs %.3f"):format(full, before))
Check("Night 100%: the colour itself", Near(Drawn().r, 0.5) and Near(Drawn().b, 0.88), Drawn().r)
ns.SetTimePhaseStrength("Night", 0.25)
Run()
Check("Night darkness 25% is brighter than the default", Luma(Drawn()) > before + 0.03, Luma(Drawn()))
ns.SetTimePhaseStrength("Night", 0.4)
Check("Night at the default (40%) keeps no value of its own", db.timePhaseStrength.Night == nil, db.timePhaseStrength.Night)
-- A new install or a reset (nothing saved) draws Night at 40%: 0.5, 0.58, 0.88 at 40% is 0.8, 0.832, 0.952.
Run()
d = Drawn()
Check("a new install's Night is 40%", Near(d.r, 0.8) and Near(d.g, 0.832) and Near(d.b, 0.952),
	("%.3f %.3f %.3f"):format(d.r or -1, d.g or -1, d.b or -1))
Check("...brighter than the 65% an old save keeps", Luma(d) > before + 0.03, Luma(d))

-- The floor lifts a darker tint to itself, toward white (red rises most: it was lowest).
ns.SetTimePhaseStrength("Night", 1)
db.tintFloor = 0.8
Run()
d = Drawn()
Check("floor 80% lifts the night to 80%", Near(Luma(d), 0.8), Luma(d))
Check("...toward white: every channel at least as bright, none past 1",
	(d.r or 0) >= 0.5 - 0.001 and (d.g or 0) >= 0.58 - 0.001 and (d.b or 0) >= 0.88 - 0.001
	and (d.r or 2) <= 1 and (d.g or 2) <= 1 and (d.b or 2) <= 1, ("%.3f %.3f %.3f"):format(d.r or -1, d.g or -1, d.b or -1))
db.tintFloor = 0.3
Run()
Check("a floor below the tint's brightness changes nothing", Near(Luma(Drawn()), full), Luma(Drawn()))
Check("the drawn strength is not touched by the floor", Near(Drawn().strength, 1), Drawn().strength)

-- A dark custom colour (what a gloomy zone times night comes to), same lift.
db.tintPreset = "custom"
db.tintCustomR, db.tintCustomG, db.tintCustomB = 0.3, 0.3, 0.3
db.tintFloor = 0
Run()
Check("custom 0.3 grey, floor off: 0.3", Near(Luma(Drawn()), 0.3), Luma(Drawn()))
db.tintFloor = 0.5
Run()
Check("custom 0.3 grey, floor 50%: 0.5", Near(Luma(Drawn()), 0.5), Luma(Drawn()))

-- The weather's colour counts: the tint alone at 0.5, a weather wash of 0.8 over it
-- is 0.4 on screen, so the floor raises the tint until tint x weather is 0.5.
db.tintCustomR, db.tintCustomG, db.tintCustomB = 0.5, 0.5, 0.5
db.weatherRainOn, db.weatherRainTint, db.weatherRainTintStrength = true, true, 1
db.tintFloor = 0.5
ns.PreviewEffect("weather", 30) -- (a preview shows the weather's own colour)
Run()
local w = Drawn()
local onScreen = (w.r or 1) * (w.wr or 1) * 0.299 + (w.g or 1) * (w.wg or 1) * 0.587 + (w.b or 1) * (w.wb or 1) * 0.114
Check("the weather is drawing over the tint", (w.wr or 1) < 0.99, w.wr)
Check("weather counted: tint x weather on screen reaches the floor", Near(onScreen, 0.5, 0.01), onScreen)
ns.StopEffectPreview()
db.weatherRainOn = false

-- Every client, Style page off: the Night slider greys (the phase strengths need it) but
-- the floor is on the Tint page's own setting and works with the look as is.
db.tintStyle = false
db.tintPreset = "custom"
Run()
db.tintStyle = true

ns.SetTintPreview(false)
ns.effectWanted.inn = nil
db.tintFloor = 0
ns.SetTimePhaseStrength("Night", nil)

-- Shown strengths: every phase's default reads 50%, 100% is double it, the stored value is in the old units.
local function Phase(name)
	for _, p in ipairs(ns.GetTimePhases()) do if p.name == name then return p end end
end
db.timePhaseStrength = {}
for _, name in ipairs({ "Night", "Dawn", "Day", "Golden hour", "Dusk" }) do
	Check(name .. " shows 50% by default", Near(Phase(name).shown, 0.5), Phase(name).shown)
end
ns.SetTimePhaseShown("Dawn", 1)
Check("Dawn 100% stores 2 (twice its default)", Near(db.timePhaseStrength.Dawn, 2), db.timePhaseStrength.Dawn)
Check("...and shows 100%", Near(Phase("Dawn").shown, 1), Phase("Dawn").shown)
ns.SetTimePhaseShown("Night", 1)
Check("Night 100% stores 0.8", Near(db.timePhaseStrength.Night, 0.8), db.timePhaseStrength.Night)
ns.SetTimePhaseShown("Night", 0.5)
Check("Night back at 50% keeps no value of its own", db.timePhaseStrength.Night == nil)
ns.SetTimePhaseShown("Dawn", 0.5)
Check("Dawn back at 50% keeps no value of its own", db.timePhaseStrength.Dawn == nil)
db.timePhaseStrength = { Night = 0.65, Dawn = 1 }
Check("an old save's Night 65% shows 81%, drawn as before", Near(Phase("Night").shown, 0.8125) and Near(Phase("Night").strength, 0.65))
Check("an old save's Dawn 100% shows 50%", Near(Phase("Dawn").shown, 0.5))
db.timePhaseStrength = {}

if fails > 0 then
	print(("%d FAIL"):format(fails))
	os.exit(1)
end
print("all PASS")
