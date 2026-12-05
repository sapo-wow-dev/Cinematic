-- Range Vision's looks (Visions/RangeLooks.lua) at rest (the rest sleep,
-- 2026-12-03), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangekickrestmatrix.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.rangeKick: Range Hint's
-- once-a-second settings tick woke the looks every time, one frame drawn)
-- and "new" (woken only when a look turned on or off, the settings were
-- bumped, a settings window is open, or (2026-12-03, the user's call) a
-- setting a look on reads changed with no bump: a /run, compared once a
-- second). An enemy targeted out of range,
-- Range Hint's own loop running as in the game. After each wake path (a
-- look turned on with no bump, one turned off, a size changed and bumped, a
-- color changed with a settings window open), what shows must read the same
-- in both (FAIL: the new asleep where the old acted). Then 20 s standing
-- still: the new draws no frame, the old one a second. PASS or FAIL.
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/rangekickrestmatrix.lua", client)
	clock.RestCheck("rest frames drawn", oldRuns, newRuns, 0, 15)
	-- (A setting written straight in the db, no bump, no window: drawn
	-- within the second, its color and strength as the old.)
	clock.Check(("a /run setting drawn within 1.1 s (new %s frames)"):format(tostring(newRuns["frames for a /run setting"])),
		(newRuns["frames for a /run setting"] or 0) > 0)
	clock.Done()
	return
end

-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	clock.Install()
	-- (Colors that keep their values: the edge's gradient read back.)
	CreateColor = function(r, g, b, a)
		return { r = r, g = g, b = b, a = a, SetRGBA = function(c, r2, g2, b2, a2) c.r, c.g, c.b, c.a = r2, g2, b2, a2 end }
	end
end)
local SPELLS = { [116] = { name = "Frostbolt", range = 30 }, [133] = { name = "Fireball", range = 35 } }
local bars = { [1] = 116, [2] = 133 }
local target = { exists = false }
local answer = { [116] = false, [133] = false }
GetActionInfo = function(slot) if bars[slot] then return "spell", bars[slot] end end
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id)
	local spell = SPELLS[id]
	if spell then return { name = spell.name, maxRange = spell.range, minRange = 0 } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.IsSpellHarmful = function(id) return SPELLS[id] ~= nil end
C_Spell.IsSpellHelpful = function() return false end
C_Spell.IsSpellInRange = function(id, unit)
	if unit == "target" and target.exists then return answer[id] end
end
UnitExists = function(unit) return unit == "target" and target.exists or unit == "player" end
UnitIsDeadOrGhost = function() return false end
UnitCanAttack = function() return true end
UnitIsFriend = function(_, unit) return unit == "player" end
UnitClass = function() return "Mage", "MAGE" end
UnitIsUnit = function(a, b) return a == b end
InCombatLockdown = function() return false end
local settingsOpen = false
ns.OurSettingsShown = function() return settingsOpen end
-- luacheck: pop
if which == "old" then ns.perfOld = { rangeKick = true } end
clock.Watch(wow, { "Visions/RangeHint.lua", "Visions/RangeLooks.lua" })

local RL, RH = ns.RangeLooks, ns.RangeHint
local db = ns.db
db.handleRangeHint, db.handleFrames = true, true
db.rangeHintSpellMAGE = 116
db.styleGeneral, db.rangeHintStyle = true, true
-- (The vignette: the edge look since 2026-12-05, the warm edge gone.)
db.rangeLookYou, db.rangeLookPlate, db.rangeLookEdge = "none", "none", "vignette"
ns.BumpSettings()
RH.frame:Show()
ns.RangeLooksRefresh()
-- (The stand-in frames keep no alpha or color: these do, for what shows.)
local F = RL.frames
local function Track(t)
	t.SetAlpha = function(self, a) self._a = a end
	t.SetVertexColor = function(self, r) self._r = r end
	t.SetColorTexture = function(self, r) self._r = r end
	-- (The edge's strength and color go into its gradient's colors.)
	t.SetGradient = function(self, _, from, to)
		local strong = (from.a or 0) >= (to.a or 0) and from or to
		self._a, self._r = strong.a, strong.r
	end
	t.Hide = function(self) self._a = 0 end
	-- (The vignette's strength: its vertex color's alpha, and shown or not.)
	t.SetVertexColor = function(self, r, _, _, a)
		self._r = r
		if a then self._a = a end
	end
	t.SetShown = function(self, on) if not on then self._a = 0 end end
end
for _, t in pairs(F.vignette) do Track(t) end
for _, t in ipairs(F.pips) do Track(t) end
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
clock.Advance(4)

-- What shows: the edge (its tint's alpha, color), the trail's lit dots
-- under you, the looks' easing (k).
local function Shows(name)
	local s = RL.State()
	local edgeA, edgeR, lit = 0, "-", 0
	for _, t in pairs(F.vignette) do
		edgeA = math.max(edgeA, t._a or 0)
		if t._r then edgeR = ("%.2f"):format(t._r) end
	end
	for _, t in ipairs(F.pips) do if (t._a or 0) > 0.5 then lit = lit + 1 end end
	clock.Obs(name, ("edge %s alpha %.2f color %s, trail dots %d, k %.2f"):format(tostring(s.edgeShown), edgeA,
		edgeR, lit, s.k or 0))
end
Shows("start: out of range, vignette")

-- A look turned on with no bump (a /run, as the tick sees it).
db.rangeLookYou = "trail:dots"
clock.Advance(2.5)
Shows("trail turned on, no bump")
-- One turned off.
db.rangeLookEdge = "none"
clock.Advance(2.5)
Shows("edge turned off, no bump")
db.rangeLookEdge = "vignette"
clock.Advance(2.5)
Shows("edge back on, no bump")
-- A strength and a color written straight in the db (a /run): no bump, no window.
do
	local before = RL.State().drawn
	db.rangeLookVignetteStrength, db.rangeLookVignetteOwn, db.rangeLookVignetteR = 0.45, true, 0.5
	clock.Advance(1.1)
	print(("RUNS frames for a /run setting %d"):format(RL.State().drawn - before))
	Shows("a strength and color by /run, 1.1 s on")
	db.rangeLookVignetteOwn, db.rangeLookVignetteR = nil, nil
	clock.Advance(1.5)
	Shows("the color by /run put back")
	-- The trail's shape by /run (the same look on: its choice only).
	db.rangeLookYou = "trail:chevrons"
	clock.Advance(1.1)
	Shows("the trail's shape by /run")
	db.rangeLookYou = "trail:dots"
	clock.Advance(1.5)
end
-- A strength changed, the settings bumped (a profile, a theme).
db.rangeLookVignetteStrength = 0.3
ns.BumpSettings()
clock.Advance(2.5)
Shows("a strength changed, bumped")
-- A color changed with a settings window open (no bump while picking).
settingsOpen = true
db.rangeLookVignetteOwn, db.rangeLookVignetteR = true, 0.2
clock.Advance(2.5)
Shows("a color picked, settings open")
settingsOpen = false
clock.Advance(2)

-- Standing still.
local before = RL.State().drawn
clock.Advance(20)
print(("RUNS rest frames drawn %d"):format(RL.State().drawn - before))
Shows("after standing still")
-- In range then: the looks still answer.
answer[116], answer[133] = true, true
clock.Advance(3)
Shows("came into range")
-- (Errors in other files' timers, like Visions/TimeOfDay.lua's on the
-- stand-in clock, are not this test's.)
clock.Check("no errors in the looks' loops", not tostring(clock.lastError or ""):find("Range", 1, true),
	clock.lastError)
clock.Done()
