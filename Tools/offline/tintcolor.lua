-- The Color tint (Screen Effects) over the time of day and zone colours (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/tintcolor.lua <forever|retail> < /dev/null
-- Tint.lua's ns.tintColor and Migrations.lua's ns.TintColorFromPreset:
--   an old save with a fixed main look (warm, a tint of yours, custom) moves to the Color tint, the main
--   look None at the same strength, and draws the SAME colour as the main look did;
--   the four living looks and an empty or odd save are left alone; tintStyle off keeps the look, off;
--   the Color tint stacks: the time of day's colour is still drawn and the Color tint over it;
--   off, it draws nothing and the tint is not wanted for it; on alone (main look None) it is wanted.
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
local function Near(a, b, tol) return type(a) == "number" and math.abs(a - b) < (tol or 0.003) end

-- luacheck: push ignore 121 122
local now = 100
GetTime = function() return now end
-- luacheck: pop

local db = ns.GetDB()
db.tintPage, db.tintStyle, db.styleGeneral, db.visualEffects = true, true, true, true
db.tintStrength, db.tintDrift, db.tintFloor = 0.8, false, 0
db.timeTintStrength, db.weatherTintStrength = 1, 0
db.tintPreviewHour = 2
db.innGlow = false
ns.effectWanted.inn = false
ns.SetTintPreview(true)

local function Run()
	ns.tintPace.LiveAgain() -- (what draws is worked out again after a settings change: Tint.lua's SettingsGate)
	ns.RefreshTint()
	for _ = 1, 60 do
		now = now + 0.1
		ns.UpdateTint(true, 0.1, false, false)
	end
end

Check("Color tint is off by default", ns.DEFAULTS.tintColorOn == false and ns.DEFAULTS.tintColor == "warm"
	and ns.DEFAULTS.tintColorStrength == 1)

-- ── The picture before: Warm as the main look at 80% ──────────────────────
db.tintPreset, db.tintColorOn = "warm", false
Run()
local old = { r = ns.tintDrawn.r, g = ns.tintDrawn.g, b = ns.tintDrawn.b }
Check("the old main Warm draws a colour", old.b and old.b < 1, old.b)

-- ── The migration of that save ────────────────────────────────────────────
local save = { tintPreset = "warm", tintStrength = 0.8 }
ns.TintColorFromPreset(save)
Check("migrated: main look None", save.tintPreset == "none", save.tintPreset)
Check("migrated: the Color tint is Warm, on, at the same strength",
	save.tintColor == "warm" and save.tintColorOn == true and save.tintColorStrength == 0.8)
local mine = { tintPreset = "mine3", tintStrength = 0.5, tintStyle = true }
ns.TintColorFromPreset(mine)
Check("migrated: a tint of yours keeps its key", mine.tintColor == "mine3" and mine.tintPreset == "none")
local off = { tintPreset = "cool", tintStrength = 1, tintStyle = false }
ns.TintColorFromPreset(off)
Check("tintStyle off: the look is kept, switched off, the time of day stays", off.tintColor == "cool"
	and off.tintColorOn == false and off.tintPreset == "timeofday")
for _, living in ipairs({ "zonetime", "timeofday", "zone", "none" }) do
	local t = { tintPreset = living, tintStrength = 0.6 }
	ns.TintColorFromPreset(t)
	Check("a living look is left alone: " .. living, t.tintPreset == living and t.tintColor == nil
		and t.tintColorOn == nil)
end
ns.TintColorFromPreset(nil)
ns.TintColorFromPreset({})
ns.TintColorFromPreset({ tintPreset = 5 })
Check("an empty or odd save is left alone (no error)", true)
local twice = { tintPreset = "warm", tintStrength = 0.8 }
ns.TintColorFromPreset(twice)
ns.TintColorFromPreset(twice)
Check("run again, nothing changes", twice.tintPreset == "none" and twice.tintColor == "warm"
	and twice.tintColorStrength == 0.8)

-- ── The picture after: the same colour from the Color tint ────────────────
db.tintPreset, db.tintColorOn, db.tintColor, db.tintColorStrength = "none", true, "warm", 0.8
Run()
local c = ns.tintColor
Check("the Color tint is drawn", c.drawn == true and c.texture:IsShown())
Check("the same colour as the old main Warm",
	Near(c.high[1], old.r) and Near(c.high[2], old.g) and Near(c.high[3], old.b),
	("%.3f %.3f %.3f vs %.3f %.3f %.3f"):format(c.high[1], c.high[2], c.high[3], old.r, old.g, old.b))
Check("the main look draws nothing", ns.tintDrawn.none == true)
Check("on alone, the tint is wanted", ns.tintPace.draws.tint == true)

-- ── Stacking over the time of day ─────────────────────────────────────────
db.tintPreset = "timeofday"
Run()
local time = { r = ns.tintDrawn.r, g = ns.tintDrawn.g, b = ns.tintDrawn.b }
Check("time of day still drawn", ns.tintDrawn.none == false and time.r < 1, time.r)
Check("and the Color tint over it", c.drawn == true and Near(c.high[1], old.r))
db.tintColorOn = false
Run()
Check("Color tint off: the time of day alone, the same", Near(ns.tintDrawn.r, time.r) and c.drawn == false)
Check("Color tint off: its texture hidden", not c.texture:IsShown())

-- ── Off and nothing else: not wanted ──────────────────────────────────────
db.tintPreset, db.mapDim = "none", 0
Run()
Check("both off: the tint is not wanted", ns.tintPace.draws.tint == false)
db.tintColorOn, db.tintColorStrength = true, 0
Run()
Check("Color tint at 0: not wanted, not drawn", ns.tintPace.draws.tint == false and c.drawn == false)

-- ── The Color tint is a darkening look: the map dim gets its colour ───────
db.tintColorStrength, db.tintColor = 1, "night"
Run()
Check("a MOD look dims the world map's colour", ns.mapDim.color[3] > ns.mapDim.color[1] and ns.mapDim.color[1] < 1,
	ns.mapDim.color[1])

-- ── Old saves: every fixed look, strengths, Enable Page on and off ─────────
-- The picture before = the engine drawing that look as the main look (the old way, still read);
-- the picture after = the same save through ns.RunMigrations, drawn. The colour the world gets
-- (main tint + Color tint) must be the same, and a save with Enable Page off still shows the default look.
local function Picture()
	local r, g, b, mode = 1, 1, 1, "none"
	if ns.tintDrawn and ns.tintDrawn.none == false then r, g, b = ns.tintDrawn.r, ns.tintDrawn.g, ns.tintDrawn.b end
	local cc = ns.tintColor
	if cc.drawn then r, g, b = r * cc.high[1], g * cc.high[2], b * cc.high[3] end
	return r, g, b, mode
end
local FIELDS = { "tintPreset", "tintColor", "tintColorOn", "tintColorStrength", "tintStrength", "tintStyle" }
local function Load(save)
	for _, key in ipairs(FIELDS) do db[key] = nil end
	for key, value in pairs(save) do db[key] = value end
	if db.tintPreset == nil then db.tintPreset = ns.DEFAULTS.tintPreset end
	db.tintColorOn = db.tintColorOn or false
	db.tintStyle = db.tintStyle ~= false
	Run()
end
local looks, matrixFails = {}, 0
for _, preset in ipairs(ns.TINT_PRESETS) do
	if not ({ none = true, zonetime = true, timeofday = true, zone = true })[preset.key] then
		looks[#looks + 1] = preset.key
	end
end
looks[#looks + 1] = "mine7" -- (a tint of yours: if it is not in the list the engine draws nothing, before and after alike)
db.tintDrift = false
for _, look in ipairs(looks) do
	for _, strength in ipairs({ 0.3, 0.8, 1 }) do
		for _, styleOn in ipairs({ true, false }) do
			local save = { tintPreset = look, tintStrength = strength, tintStyle = styleOn }
			Load(save)
			local r0, g0, b0 = Picture()
			-- the whole save through the real steps: the live db, a profile and a reset point
			local mig = {}
			for key, value in pairs(save) do mig[key] = value end
			ns.db.tintColorMovedV1 = nil
			ns.db.profiles = { P = mig }
			ns.db.profileResetPoints = { P = (function() local t = {} for k, v in pairs(save) do t[k] = v end return t end)() }
			ns.db.tintPreset, ns.db.tintStrength, ns.db.tintStyle = look, strength, styleOn
			ns.RunMigrations()
			local live, prof, point = ns.db, ns.db.profiles.P, ns.db.profileResetPoints.P
			local same = prof.tintPreset == live.tintPreset and prof.tintColor == live.tintColor
				and prof.tintColorOn == live.tintColorOn and prof.tintColorStrength == live.tintColorStrength
				and point.tintColor == live.tintColor
			local snapshot = { tintPreset = live.tintPreset, tintColor = live.tintColor, tintColorOn = live.tintColorOn,
				tintColorStrength = live.tintColorStrength, tintStrength = strength, tintStyle = styleOn }
			Load(snapshot)
			local r1, g1, b1 = Picture()
			if styleOn == false then
				-- (2026-12-18, the switches are the parts: Zones off is no zone moods, the time of day stays. Before,
				-- Zones off drew the whole default look. Declared in Tools/upgrade-declared.txt.)
				Load({ tintPreset = "timeofday", tintStrength = strength, tintStyle = true })
				r0, g0, b0 = Picture()
				Load(snapshot)
				r1, g1, b1 = Picture()
			end
			local ok = Near(r0, r1) and Near(g0, g1) and Near(b0, b1) and same
			if styleOn == false then
				-- Enable Page off showed the default look; the look is kept, off
				ok = ok and snapshot.tintColorOn == false and snapshot.tintColor == look
			elseif look:match("^mine") then
				ok = ok and snapshot.tintColor == look
			else
				ok = ok and snapshot.tintColorOn == true and snapshot.tintColor == look
					and snapshot.tintColorStrength == strength
			end
			if not ok then
				matrixFails = matrixFails + 1
				print(("  %s %.1f styleOn=%s: before %.3f %.3f %.3f, after %.3f %.3f %.3f (%s, %s, %s)"):format(look, strength,
					tostring(styleOn), r0, g0, b0, r1, g1, b1, tostring(snapshot.tintPreset), tostring(snapshot.tintColorOn),
					tostring(same)))
			end
		end
	end
end
Load({ tintPreset = "warm", tintStrength = 1, tintStyle = true })
Check("(the matrix is not empty: Warm at 100% is not white)", select(3, Picture()) < 0.9, select(3, Picture()))
Check(("old saves look the same after: %d looks x 3 strengths x Enable Page on/off"):format(#looks), matrixFails == 0, matrixFails)

if fails > 0 then
	print(("%d FAIL"):format(fails))
	os.exit(1)
end
print("all PASS")
