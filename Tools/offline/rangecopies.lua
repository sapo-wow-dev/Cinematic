-- Range Vision's row copies (the user, 2026-12-18; Tools/range-copies-plan.md): a
-- Duplicate row on the Nameplate and Target frame rows, each copy with its own
-- look, spell, When and Show in; a look held by ONE row of its place.
--   python -I Tools/offline/run.py Tools/offline/rangecopies.lua [forever|retail]
-- Nothing changes for a player who adds none (every base pick holds its look and
-- draws as before); a copy not added does nothing even with a look saved on it;
-- each plate look follows its own row's answer and When; a look picked twice
-- belongs to the first row; a removed copy puts every setting of its back; the
-- asks grow only with the copies in use; the page's buttons add and take away.
-- luacheck: push ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, RL, Check, Run, Answer = env.ns, env.RH, env.RL, env.Check, env.Run, env.Answer

C_Texture.GetAtlasInfo = function(atlas) -- (the game's art measured: numbers, as the looks read them)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
env.EventMode()
ns.IsCineModeOn = function() return false end
ns.db.handleRangeHint = true
-- (Under you starts on its trail, which asks the longer attacks too: every other row off, so the asks are the rows' own.)
for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do ns.db[choice.key] = "none" end
ns.db.rangeLookSelfHighlight = false
local function Set(key, value) ns.db[key] = value ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Alpha(regions) -- (the most any of its regions shows)
	local most = 0
	for _, t in ipairs(regions) do most = math.max(most, t:GetAlpha() or 0) end
	return most
end
local function Plate() -- the plate looks' alphas: brackets, arrows, beacon
	local F = RL.frames
	return Alpha(F.corners), Alpha(F.ends), F.beacon:GetAlpha() or 0
end

-- What every player has, and what a copy starts as.
Check(#ns.RANGE_PLACES == 7 and #ns.RANGE_SLOTS == 3 and #ns.RANGE_ALL_PLACES == 10,
	"seven rows for everyone, three copies (Nameplate 2, 3 and Target frame 2)")
for _, slot in ipairs(ns.RANGE_SLOTS) do
	Check(ns.DEFAULTS["rangeCopy" .. slot] == false and ns.DEFAULTS["rangeLook" .. slot] == "none"
		and ns.DEFAULTS["rangePlaceWhen" .. slot] == "out" and ns.DEFAULTS["rangePlaceAlways" .. slot] == true
		and ns.DEFAULTS["rangePlaceSpell" .. slot .. "MAGE"] == "auto" and not ns.RangeSlotAdded(slot),
		slot .. ": not added, None, While out, Always, Auto")
end

-- Base picks hold their look, as before: every plate and frame look on its base row.
local HELD = { brackets = "rangeLookBrackets", arrows = "rangeLookArrows", beacon = "rangeLookBeacon" }
local FRAME_HELD = { fade = "rangeLookFrameFade", portraitring = "rangeLookFrameRing" }
local ok = true
for value, look in pairs(HELD) do
	ns.db.rangeLookPlate = value
	ok = ok and ns.RangeLookHolder(look) == "Plate" and ns.RangePlaceOn("Plate") and not ns.RangePlaceOn("Plate2")
end
for value, look in pairs(FRAME_HELD) do
	ns.db.rangeLookFrame = value
	ok = ok and ns.RangeLookHolder(look) == "Frame" and ns.RangePlaceOn("Frame") and not ns.RangePlaceOn("Frame2")
end
ns.db.rangeLookPlate, ns.db.rangeLookFrame = "none", "none"
Check(ok, "no copies: every look's holder is its own row, as before")
Check(ns.RangeLookHolder("rangeLookArrows") == nil and not ns.RangePlaceOn("Plate"), "a look nobody picked: no holder, the row off")

-- A look saved on a copy that isn't added does nothing.
ns.db.rangeLookPlate2 = "arrows"
Refresh()
Check(ns.RangeLookHolder("rangeLookArrows") == nil and not ns.RangePlaceOn("Plate2"),
	"Nameplate 2 not added: its saved look holds nothing and the row is off")
ns.db.rangeLookPlate2 = nil

-- Three rows, three looks, three spells: Fire Blast 20, Frostbolt 30, Fireball 35.
ns.db.rangeCopyPlate2, ns.db.rangeCopyPlate3 = true, true
ns.db.rangeLookPlate, ns.db.rangeLookPlate2, ns.db.rangeLookPlate3 = "brackets", "arrows", "beacon"
ns.db[ns.RangeHintSpellKey("Plate")] = 2136
ns.db[ns.RangeHintSpellKey("Plate2")] = 116
ns.db[ns.RangeHintSpellKey("Plate3")] = 133
for _, place in ipairs({ "Plate", "Plate2", "Plate3" }) do ns.db["rangePlaceWhen" .. place] = "out" end
Refresh()
Check(ns.RangeLookHolder("rangeLookBrackets") == "Plate" and ns.RangeLookHolder("rangeLookArrows") == "Plate2"
	and ns.RangeLookHolder("rangeLookBeacon") == "Plate3", "each look held by the row that picked it")
Check(ns.RangePlaceOn("Plate") and ns.RangePlaceOn("Plate2") and ns.RangePlaceOn("Plate3"), "all three rows in use")

-- 25 yd: Fire Blast (20) out, Frostbolt and Fireball in: only the brackets show.
Answer(2136, false) Answer(116, true) Answer(133, true)
env.Target(true)
Run(1)
local places = RH.Places()
Check(places.Plate.show and not places.Plate2.show and not places.Plate3.show,
	"25 yd: Plate shows (out of Fire Blast), Plate 2 and 3 don't")
local b, a, c = Plate()
Check(b > 0.1 and a < 0.05 and c < 0.05, ("25 yd: the brackets show, the arrows and beacon don't (%.2f %.2f %.2f)"):format(b, a, c))
-- 33 yd: Frostbolt (30) out too: brackets and arrows.
Answer(116, false)
Run(1)
b, a, c = Plate()
Check(b > 0.1 and a > 0.1 and c < 0.05, ("33 yd: the brackets and arrows show, the beacon doesn't (%.2f %.2f %.2f)"):format(b, a, c))
-- 40 yd: all three.
Answer(133, false)
Run(1)
b, a, c = Plate()
Check(b > 0.1 and a > 0.1 and c > 0.1, ("40 yd: all three show (%.2f %.2f %.2f)"):format(b, a, c))
-- Back to 25 yd: only the brackets.
Answer(116, true) Answer(133, true)
Run(1.5)
b, a, c = Plate()
Check(b > 0.1 and a < 0.05 and c < 0.05, ("back to 25 yd: the brackets only (%.2f %.2f %.2f)"):format(b, a, c))

-- Each row's own When: Plate2 "in" shows its arrows while Frostbolt reaches.
Set("rangePlaceWhenPlate2", "in")
Run(1)
local _, a2 = Plate(); a = a2
Check(a > 0.1, ("Nameplate 2 on While in range: its arrows show with Frostbolt reaching (%.2f)"):format(a))
Set("rangePlaceWhenPlate2", "out")
Run(1)

-- Coming into range on a copy (its own row's flash and hold): nothing while out, up as Frostbolt is
-- reached, gone after the hold; the other rows keep their own answers meanwhile.
Set("rangePlaceWhenPlate2", "arrive")
Answer(116, false)
Run(1.5)
local _, aOut = Plate()
Answer(116, true)
Run(0.5)
local bIn, aIn = Plate()
Run((RH.ARRIVE_HOLD or 1.5) + 1)
local _, aAfter = Plate()
Check(aOut < 0.05 and aIn > 0.1 and aAfter < 0.05,
	("Nameplate 2 on Coming into range: nothing out (%.2f), arrows up as it is reached (%.2f), gone after the hold (%.2f)"):format(aOut, aIn, aAfter))
Check(bIn > 0.1, ("Nameplate's own row meanwhile as it was: the brackets show (%.2f)"):format(bIn))
Set("rangePlaceWhenPlate2", "out")
Run(1)

-- (Brackets and arrows show steps, so they ask the longer attacks too: three spells either way.)
local on = 0
for _ in pairs(env.checksOn) do on = on + 1 end
Check(on == 3, ("three rows in use: the game's range check on for 3 spells, none twice (%d)"):format(on))

-- A look picked twice belongs to the first row; the second row holds nothing.
ns.db.rangeLookPlate2 = "brackets"
Refresh()
Check(ns.RangeLookHolder("rangeLookBrackets") == "Plate" and not ns.RangePlaceOn("Plate2"),
	"Brackets picked on two rows: the first (Nameplate) holds it, Nameplate 2 is off")
ns.db.rangeLookPlate2 = "arrows"
Refresh()

-- Removing a copy puts its settings back.
ns.db.rangePlaceAlwaysPlate2 = false
ns.RangeResetSlot("Plate2")
Refresh()
Check(ns.db.rangeCopyPlate2 == nil and ns.db.rangeLookPlate2 == nil and ns.db.rangePlaceWhenPlate2 == nil
	and ns.db.rangePlaceAlwaysPlate2 == nil and ns.db[ns.RangeHintSpellKey("Plate2")] == nil and not ns.RangeSlotAdded("Plate2"),
	"Remove: Nameplate 2's settings back to their defaults")
Check(ns.RangeLookHolder("rangeLookArrows") == nil and ns.RangePlaceOn("Plate") and ns.RangePlaceOn("Plate3"),
	"Remove: its look let go, the other rows as they were")
Run(1)
local _, a3 = Plate(); a = a3
Check(a < 0.05, ("Remove: its arrows gone (%.2f)"):format(a))
ns.RangeResetSlot("Plate3")
ns.RangeResetSlot("Plate") -- (a base row: nothing happens)
ns.db.rangeLookPlate = "beacon" -- (no steps: it asks its own spell and no longer ones)
Check(ns.db.rangeCopyPlate3 == nil and ns.db.rangeLookPlate == "beacon", "Remove on a base row does nothing")
Refresh()
Run(2)
on = 0
for _ in pairs(env.checksOn) do on = on + 1 end
Check(on == 1, ("only the base row left: one spell asked (%d)"):format(on))

-- The target frame's two looks on two rows: the portrait fades for one spell, the ring for another.
ns.db.rangeLookPlate = "none"
ns.db.rangeCopyFrame2 = true
ns.db.rangeLookFrame, ns.db.rangeLookFrame2 = "fade", "portraitring"
ns.db[ns.RangeHintSpellKey("Frame")] = 133
ns.db[ns.RangeHintSpellKey("Frame2")] = 2136
Refresh()
Check(ns.RangeLookHolder("rangeLookFrameFade") == "Frame" and ns.RangeLookHolder("rangeLookFrameRing") == "Frame2"
	and ns.RangePlaceOn("Frame") and ns.RangePlaceOn("Frame2"), "Target frame: the fade on Frame, the ring on Frame 2")
Answer(2136, true) Answer(133, false)
Run(1)
local st = RL.State()
Check((st.kOf.FrameFade or 0) > 0.5 and (st.kOf.FrameRing or 0) == 0,
	("Fireball out, Fire Blast in: the fade is up, the ring isn't (%.2f, %.2f)"):format(st.kOf.FrameFade or 0, st.kOf.FrameRing or 0))
Answer(2136, false)
Run(1)
st = RL.State()
Check((st.kOf.FrameRing or 0) > 0, ("Fire Blast out too: the ring comes up (%.2f)"):format(st.kOf.FrameRing or 0))
ns.RangeResetSlot("Frame2")
ns.db.rangeLookFrame = "none"
Refresh()

-- The page: a Duplicate row on Nameplate and Target frame, a Remove on each copy.
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangecopies", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
local rows = ns.rangePlaceRows or {}
Check(rows.Plate and rows.Plate.copy and rows.Frame and rows.Frame.copy and rows.Plate2 and rows.Plate2.copy
	and rows.Plate3 and rows.Frame2 and rows.Frame2.copy, "the page has a copy button on Nameplate, Target frame and each copy")
Check(not rows.Plate2.name:IsShown() and not rows.Plate3.name:IsShown() and not rows.Frame2.name:IsShown()
	and rows.Plate.copy:IsShown() and rows.Frame.copy:IsShown() and not rows.You.copy,
	"nothing added: the copies' rows hidden, Duplicate shown on the two rows")
local function Click(button) button:GetScript("OnClick")(button) end
Click(rows.Plate.copy)
Check(ns.db.rangeCopyPlate2 == true and rows.Plate2.name:IsShown() and rows.Plate2.look:IsShown() and not rows.Plate3.name:IsShown(),
	"Duplicate row: Nameplate 2 added and shown")
Click(rows.Plate.copy)
Check(ns.db.rangeCopyPlate3 == true and rows.Plate3.name:IsShown() and not rows.Plate.copy:IsShown(),
	"Duplicate row again: Nameplate 3 added, no room left so Duplicate goes")
Click(rows.Plate2.copy)
Check(ns.db.rangeCopyPlate2 == nil and not rows.Plate2.name:IsShown() and rows.Plate3.name:IsShown() and rows.Plate.copy:IsShown(),
	"Remove on Nameplate 2: gone, Nameplate 3 stays, Duplicate back")
Click(rows.Plate.copy)
Check(ns.db.rangeCopyPlate2 == true, "Duplicate row takes the first free copy (Nameplate 2 again)")
-- A look held by another row is greyed on this one's tiles.
ns.db.rangeLookPlate = "brackets"
Refresh()
ns.rangePlaceOpen("Plate2", "look")
local tiles = ns.rangePlaceTiles and ns.rangePlaceTiles.Plate2 or {}
for _, t in ipairs(tiles) do t:Refresh() end -- (the page's own refresh runs them; here asked directly)
local held, free
for _, tile in ipairs(tiles) do
	if tile.lookValue == "brackets" then held = tile end
	if tile.lookValue == "arrows" then free = tile end
end
-- (The stand-in's IsEnabled always says yes: the control's own test says what it greys on.)
Check(held ~= nil and free ~= nil and held.greyTest(ns.db) == false and free.greyTest(ns.db) == true,
	"Nameplate 2's look list: Brackets (Nameplate's) greyed, Arrows free")
ns.rangePlaceClose()
-- (Reset page taking the copies away: rangeresetmatrix's cells, not here.)

-- The Show in rows of the copies exist and grey while not added.
Check(ns.RANGE_PLACE_ROW.Plate2 == "range:plate2" and ns.CINE_SHOW_SETTING["range:plate2"] == "rangePlaceAlwaysPlate2"
	and ns.RANGE_PLACE_ROW.Frame2 == "range:frame2", "a Show in row for each copy (its greying while not added: Menu Lab and the kit step, not here)")
Check(RH ~= nil, "Range Vision loaded")
env.Done("rangecopies")
-- luacheck: pop
