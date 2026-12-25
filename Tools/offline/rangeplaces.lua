-- Range Vision's places (Tools/range-vision-alerts-plan.md, 2026-12-11): a
-- row per place, each its own spell, When and Show in row.
--   python -I Tools/offline/run.py Tools/offline/rangeplaces.lua [forever|retail]
-- Two places, two spells: each shows by its own answer, both spells' checks
-- on, each asked once a check. When: in range, coming in (held, then gone),
-- going out. Each place's Show in row its own. Saved settings moved
-- (Migrations.lua's ns.RangePlacesMove): the one spell each place's, the one
-- row each place's, a tab left off its looks None.
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, RL, Check, Run, Answer = env.ns, env.RH, env.RL, env.Check, env.Run, env.Answer

-- Saved settings moved.
do
	local db = {
		handleRangeHint = true, rangeHintSpellMAGE = 116, rangeHintSpellDRUID = "melee", rangeVisionAlways = false,
		enemyShow = { ["range:vision"] = true },
		["tabOn:Range Hint/looks:2"] = false, rangeLookPlate = "brackets",
		["tabOn:Range Hint/looks:5"] = false, rangeLookClick = "bolt", rangeLookClickRing = true,
		profiles = { Other = { settings = { handleRangeHint = true, rangeVisionAlways = true, rangeHintSpellMAGE = 133 } } },
	}
	ns.RangePlacesMove(db)
	Check(db.rangePlaceSpellYouMAGE == 116 and db.rangePlaceSpellCameraMAGE == 116 and db.rangePlaceSpellPlateDRUID == "melee"
		and db.rangePlaceSpellClickMAGE == nil, "moved: the one spell, every ranged place's, per class (Click none)")
	-- (The one row's Always and ticks not copied since 2026-12-11, the user:
	-- "they should all have the same defaults of always".)
	Check(db.rangePlaceAlwaysYou == nil and db.rangePlaceAlwaysClick == nil
		and (db.combatShow == nil or db.combatShow["range:you"] == nil) and db.enemyShow["range:plate"] == nil,
		"moved: the one row's Always and ticks not copied (each place's row its default, Always)")
	Check(db.rangeLookPlate == "none" and db.rangeLookClick == "none" and db.rangeLookClickRing == false
		and db["tabOn:Range Hint/looks:2"] == nil, "moved: a tab left off, its looks None, its switch cleared")
	local other = db.profiles.Other.settings
	Check(other.rangePlaceAlwaysYou == nil and other.rangePlaceSpellEdgeMAGE == 133, "moved: in a saved profile too")
	-- Every row back to Always (Migrations.lua's ns.RangeRowsAlways): an
	-- earlier copy's Always off and In combat ticks cleared, other rows' kept,
	-- in a saved profile too.
	local copied = { rangePlaceAlwaysYou = false, rangePlaceAlwaysSelf = true, rangePlaceAlwaysClick = false,
		rangePlaceWhenYou = "in", combatShow = { ["range:you"] = true, ["range:self"] = true, ["hud:minimap"] = true },
		enemyShow = { ["range:plate"] = false },
		profiles = { Other = { settings = { rangePlaceAlwaysEdge = false, combatShow = { ["range:edge"] = true } } } } }
	ns.RangeRowsAlways(copied)
	Check(copied.rangePlaceAlwaysYou == nil and copied.rangePlaceAlwaysSelf == nil and copied.rangePlaceAlwaysClick == nil
		and copied.combatShow["range:you"] == nil and copied.combatShow["range:self"] == nil
		and copied.enemyShow["range:plate"] == nil, "every row's Always and ticks cleared: each reads Always")
	Check(copied.combatShow["hud:minimap"] == true and copied.rangePlaceWhenYou == "in",
		"other rows' ticks and the rows' When kept")
	Check(copied.profiles.Other.settings.rangePlaceAlwaysEdge == nil
		and copied.profiles.Other.settings.combatShow["range:edge"] == nil, "every row Always: in a saved profile too")
	Check(ns.DEFAULTS.rangePlaceAlwaysYou == true and ns.DEFAULTS.rangePlaceAlwaysClick == true
		and ns.DEFAULTS.rangePlaceAlwaysSelf == true, "each row's default: Always")
	local fresh = { rangeHintSpellMAGE = 116 }
	ns.RangePlacesMove(fresh)
	Check(fresh.rangePlaceSpellYouMAGE == nil and fresh.rangePlaceAlwaysYou == nil,
		"never turned on: nothing moved, the new defaults (Always)")
	-- Self highlight's own row (Migrations.lua's ns.RangeSelfRowMove): on, its
	-- row starts as Under you's; one already set stays; off, nothing copied.
	local on = { rangeLookSelfHighlight = true, rangePlaceSpellYouMAGE = 116, rangePlaceSpellYouDRUID = "melee",
		rangePlaceSpellSelfDRUID = 5176, rangePlaceWhenYou = "in", rangePlaceAlwaysYou = false,
		combatShow = { ["range:you"] = true }, enemyShow = { ["range:you"] = false },
		profiles = { Other = { settings = { rangeLookSelfHighlight = true, rangePlaceWhenYou = "leave" } } } }
	ns.RangeSelfRowMove(on)
	Check(on.rangePlaceSpellSelfMAGE == 116 and on.rangePlaceSpellSelfDRUID == 5176 and on.rangePlaceWhenSelf == "in"
		and on.rangePlaceAlwaysSelf == false, "Self highlight on: its row's spell, When and Always Under you's (one set stays)")
	Check(on.combatShow["range:self"] == true and on.enemyShow["range:self"] == false,
		"Self highlight on: its Show in row ticked where Under you's is")
	Check(on.profiles.Other.settings.rangePlaceWhenSelf == "leave", "Self highlight's row: in a saved profile too")
	-- (Off too since run qe9b1: its row read "-" in Combat, its neighbors In combat.)
	local off = { rangeLookSelfHighlight = false, rangePlaceWhenYou = "in", combatShow = { ["range:you"] = true } }
	ns.RangeSelfRowMove(off)
	Check(off.rangePlaceWhenSelf == "in" and off.combatShow["range:self"] == true,
		"Self highlight off: its row still starts as Under you's (In combat ticked)")
	local new = {}
	ns.RangeSelfRowMove(new)
	Check(next(new) == nil, "nothing of Under you's saved: nothing written (the defaults)")
	-- Click's row (Migrations.lua's ns.RangeClickRowMove, 2026-12-12): the ring's
	-- tick gone, its Look Ring where it was on alone; Click's spell Under you's.
	local clicks = { rangeLookClick = "none", rangeLookClickRing = true, rangePlaceSpellYouMAGE = 116,
		rangePlaceSpellYouDRUID = "melee", rangePlaceSpellClickDRUID = 5176,
		profiles = { Off = { settings = { rangeLookClick = "none", rangeLookClickRing = false } },
			Line = { settings = { rangeLookClick = "bolt", rangeLookClickRing = false } },
			Both = { settings = { rangeLookClick = "tracer", rangeLookClickRing = true } } } }
	ns.RangeClickRowMove(clicks)
	Check(clicks.rangeLookClick == "ring" and clicks.rangeLookClickRing == nil, "the ring ticked, no line: Click's Look is Ring")
	Check(clicks.rangePlaceSpellClickMAGE == 116 and clicks.rangePlaceSpellClickDRUID == 5176,
		"Click's spell starts as Under you's (one set stays)")
	local off2, line, both = clicks.profiles.Off.settings, clicks.profiles.Line.settings, clicks.profiles.Both.settings
	Check(off2.rangeLookClick == "none" and off2.rangeLookClickRing == nil, "no line, no ring: still None, the ring on once a line's picked")
	Check(line.rangeLookClick == "bolt" and line.rangeLookClickRing == false, "a line, the ring off: still off")
	Check(both.rangeLookClick == "tracer" and both.rangeLookClickRing == true, "a line and the ring: both still on")
	local first = { rangeLookClickRing = false }
	ns.RangeClickRowMove(first)
	ns.RangeClickRowMove(first)
	Check(next(first) == nil, "twice the same: nothing more written")
	-- The trail's Most marks (ns.RangeTrailMostThree, 2026-12-12): the old
	-- default, 1, written at every login, cleared for the new one, 3.
	local trail = { rangeLookTrailMost = 1, profiles = { A = { settings = { rangeLookTrailMost = 1 } },
		B = { settings = { rangeLookTrailMost = 4 } } } }
	ns.RangeTrailMostThree(trail)
	Check(trail.rangeLookTrailMost == nil and trail.profiles.A.settings.rangeLookTrailMost == nil
		and ns.DEFAULTS.rangeLookTrailMost == 3, "the trail's saved 1 cleared, in a saved profile too: it starts at 3")
	Check(trail.profiles.B.settings.rangeLookTrailMost == 4, "another Most marks picked: stays")
	-- Click's In range color (ns.RangeClickInBlue, 2026-12-12): the old default
	-- green, written at every login, cleared for the new blue; a picked one stays.
	local function Colors(id, r, g, b) return { [id .. "InR"] = r, [id .. "InG"] = g, [id .. "InB"] = b } end
	local LINE, RING = "rangeLookClick", "rangeLookClickRing"
	local click = Colors(LINE, 0.43, 0.82, 0.47)
	click.rangeLookClickRingInR, click.rangeLookClickRingInG, click.rangeLookClickRingInB = 0.43, 0.5, 0.47
	click.profiles = { A = { settings = Colors(RING, 0.43, 0.82, 0.47) }, B = Colors(LINE, 1, 0.82, 0.47) }
	click.profileResetPoints = { A = { settings = Colors(LINE, 0.43, 0.82, 0.47) } }
	ns.RangeClickInBlue(click)
	Check(click.rangeLookClickInR == nil and click.rangeLookClickInG == nil and click.rangeLookClickInB == nil,
		"Click's saved green cleared: its line starts blue")
	Check(click.rangeLookClickRingInR == 0.43 and click.rangeLookClickRingInG == 0.5 and click.rangeLookClickRingInB == 0.47,
		"a ring color that only shares two parts with the green: picked, stays whole")
	Check(next(click.profiles.A.settings) == nil and next(click.profileResetPoints.A.settings) == nil,
		"the green cleared in a saved profile and a reset point too")
	Check(click.profiles.B.rangeLookClickInR == 1 and click.profiles.B.rangeLookClickInB == 0.47, "a picked line color in a profile: stays")
	-- The Spell icon's tint, on before (ns.RangeIconOwnColors, 2026-12-13).
	local tint = { rangeHintIconTint = true, profiles = { A = { settings = { rangeHintIconTint = true } },
		B = { settings = { rangeHintIconTint = false } } }, profileResetPoints = { A = { settings = { rangeHintIconTint = true } } } }
	ns.RangeIconOwnColors(tint)
	Check(tint.rangeHintIconTint == nil and next(tint.profiles.A.settings) == nil and next(tint.profileResetPoints.A.settings) == nil
		and ns.DEFAULTS.rangeHintIconTint == false, "the saved tint cleared, in a saved profile and a reset point too: it starts off")
	Check(tint.profiles.B.settings.rangeHintIconTint == false, "a tint already off: stays")
	-- The orange to the Look picker's gold (ns.RangeMarkGold, 2026-12-13).
	local function RGB(store, id, r, g, b) store[id .. "R"], store[id .. "G"], store[id .. "B"] = r, g, b; return store end
	local gold = RGB(RGB(RGB({}, "rangeHint", 0.94, 0.54, 0.31), "rangeHintText", 0.95, 0.72, 0.56), "rangeLookReticle", 0.94, 0.54, 0.31)
	gold.rangeLookTrailOwn = true
	RGB(gold, "rangeLookTrail", 0.94, 0.54, 0.31)
	gold.profiles = { A = { settings = RGB({}, "rangeHint", 0.94, 0.54, 0.31) }, B = { settings = RGB({}, "rangeHint", 0.94, 0.2, 0.31) } }
	gold.profileResetPoints = { A = { settings = RGB({}, "rangeLookHalo", 0.94, 0.54, 0.31) } }
	ns.RangeMarkGold(gold)
	Check(gold.rangeHintR == nil and gold.rangeHintG == nil and gold.rangeHintB == nil and gold.rangeHintTextR == nil
		and gold.rangeLookReticleR == nil, "the saved orange cleared: the mark, its words and a look start gold")
	Check(gold.rangeLookTrailR == 0.94 and gold.rangeLookTrailG == 0.54, "a look's own color, switched on: stays")
	Check(next(gold.profiles.A.settings) == nil and next(gold.profileResetPoints.A.settings) == nil,
		"the orange cleared in a saved profile and a reset point too")
	Check(gold.profiles.B.settings.rangeHintR == 0.94 and gold.profiles.B.settings.rangeHintG == 0.2, "a picked mark color: stays whole")
	-- (Every look that takes the mark's color is in the migration, and starts as the mark.)
	for id, def in pairs(ns.RANGE_LOOK_STYLE) do
		if def[1] == nil and id ~= "Cone" then -- (the cone: made after the orange was gone)
			local key = "rangeLook" .. id
			local one = RGB({}, key, 0.94, 0.54, 0.31)
			ns.RangeMarkGold(one)
			Check(next(one) == nil, id .. ": its saved orange cleared")
			Check(ns.DEFAULTS[key .. "R"] == 1 and ns.DEFAULTS[key .. "G"] == 0.82 and ns.DEFAULTS[key .. "B"] == 0, id .. ": starts gold")
		end
	end
	for _, id in ipairs({ LINE, RING }) do
		local r, g, b = ns.DEFAULTS[id .. "InR"], ns.DEFAULTS[id .. "InG"], ns.DEFAULTS[id .. "InB"]
		Check(b > g and g > r, ("%s's In range color starts blue (%s, %s, %s)"):format(id, tostring(r), tostring(g), tostring(b)))
	end
end

-- Two places, two spells: Under you a trail on Frostbolt (30), Screen edge
-- the vignette on Fire Blast (20).
env.EventMode()
ns.IsCineModeOn = function() return false end
ns.db.handleRangeHint = true
ns.RangeHintPickSpell(116, "You")
ns.RangeHintPickSpell(2136, "Edge")
env.Only("rangeLookTrail:chevrons", "rangeLookVignette")
Answer(116, false, true)
Answer(133, true, true)
Answer(2136, true, true)
env.Target(true)
ns.RangeHintRefresh()
Run(0.5)
local P = RH.Places()
Check(P.You.spell == 116 and P.Edge.spell == 2136, ("each place asks its own spell (%s, %s)"):format(
	tostring(P.You.spell), tostring(P.Edge.spell)))
Check(P.You.show and not P.Edge.show, "Frostbolt out, Fire Blast in: under you shows, the edge doesn't")
local L = RL.State()
Check(L.targetOf.You > 0 and L.targetOf.Edge == 0, ("the looks: each its place's (%s, %s)"):format(
	tostring(L.targetOf.You), tostring(L.targetOf.Edge)))
local on = RH.Enabled()
Check(on[116] and on[2136] and on[133], "both spells' checks on (and Fireball, the trail's next step)")
Check(not P.Plate.on and P.Plate.spell == nil and not P.Camera.on and not P.Self.on, "a place set to None asks nothing")

-- Self highlight's own row: its own spell, apart from Under you's. On Fire
-- Blast (in) no ring while Under you's Frostbolt (out) shows; Fire Blast out:
-- the game's ring held by its row.
do
	local cv = env.cvars
	cv.findYourselfAnywhere, cv.findYourselfModeCircle, cv.findYourselfModeOutline, cv.findYourselfModeIcon = "0", "0", "1", "0"
	ns.db.rangeLookSelfHighlight = true
	ns.RangeHintPickSpell(2136, "Self")
	ns.RangeLooksRefresh()
	ns.RangeHintRefresh()
	Run(0.5)
	Check(P.Self.spell == 2136 and not P.Self.show and P.You.show and not ns.RangeSelfHighlightHeld(),
		("Self highlight on Fire Blast, in range: no ring, Under you's Frostbolt out shows (spell %s, held %s)"):format(
		tostring(P.Self.spell), tostring(ns.RangeSelfHighlightHeld())))
	Answer(2136, false)
	Run(0.5)
	Check(P.Self.show and ns.RangeSelfHighlightHeld() and cv.findYourselfAnywhere == "1",
		"Fire Blast out: the game's ring held by its own row")
	Answer(2136, true)
	ns.db.rangeLookSelfHighlight = false
	ns.RangeLooksRefresh()
	ns.RangeHintRefresh()
	Run(0.5)
	Check(not ns.RangeSelfHighlightHeld() and cv.findYourselfAnywhere == "0" and cv.findYourselfModeOutline == "1",
		"Self highlight off: let go, yours back")
end

-- Each spell asked once a check, however many places use it.
ns.RangeHintPickSpell(116, "Edge")
ns.RangeHintRefresh()
env.asked = 0
ns.RangeHintRecheck()
local askedTwice = env.asked
Check(askedTwice <= 2, ("two places on one spell: asked once a check (%d asks, with the step)"):format(askedTwice))
ns.RangeHintPickSpell(2136, "Edge")

-- When: in range.
ns.db.rangePlaceWhenEdge = "in"
ns.RangeHintRefresh()
Run(0.5)
Check(P.Edge.show and P.Edge.want == 1, "the edge While in range: up with Fire Blast in range")
Answer(2136, false)
Run(0.5)
Check(not P.Edge.show, "Fire Blast out: the edge gone")

-- When: coming into range, held, then gone by itself.
ns.db.rangePlaceWhenEdge = "arrive"
ns.RangeHintRefresh()
Run(0.5)
Check(not P.Edge.show, "Coming into range: nothing while out")
Answer(2136, true)
Run(0.3)
Check(P.Edge.show and RL.State().targetOf.Edge == 1, "Coming into range: up as it comes in")
Run(RH.ARRIVE_HOLD + 0.5)
Check(not P.Edge.show, ("Coming into range: gone after %.1f s by itself"):format(RH.ARRIVE_HOLD))

-- When: going out of range.
ns.db.rangePlaceWhenEdge = "leave"
ns.RangeHintRefresh()
Run(0.5)
Check(not P.Edge.show, "Going out of range: nothing while in")
Answer(2136, false)
Run(0.6) -- (0.25 s of it the confirm: an in-range place told out is asked again, 2026-12-22)
Check(P.Edge.show, "Going out of range: up as it goes out")
Run(RH.ARRIVE_HOLD + 0.5)
Check(not P.Edge.show, "Going out of range: gone after the hold")
ns.db.rangePlaceWhenEdge = nil

-- Each place's Show in row its own.
ns.IsCineModeOn = function() return true end
ns.RowOnNow = function(key) return key == "range:you" end
Run(0.5)
Check(ns.RangeVisionHere("You") and not ns.RangeVisionHere("Edge"), "CineMode on: each place's own row decides")
ns.IsCineModeOn = function() return false end

env.Target(false)
Run(0.5)
Check(not P.You.show and not P.Edge.show and RL.State().targetOf.You == 0, "no target: no place shows")
env.Done("rangeplaces")
