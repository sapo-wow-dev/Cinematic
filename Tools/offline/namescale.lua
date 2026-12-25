-- Names over heads sized like the game's own (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/namescale.lua forever
-- Plates/PlateParts.lua's Look (ns.PlateNameSizeAt) against the game's names measured by
-- /cine debug namescale (Stormwind 2026-11-23, Tools/tests/name-scale.md):
-- width ~ 3510 px / (camera to unit + 3.4 yd), where our size 1 was 241 px:
-- so size ~ 14.6 / (camera to unit + 3.4). Checked: the size within 10% of
-- the game's from 8 to 50 yards from the camera; the height -45 to -38 (run
-- 3); the same on screen at another UI scale; walking never resizes a name
-- (the size follows the zoom only, the user 2026-11-23: per-distance sizes
-- popping every second were too much); zooming in and out, every font set at
-- a whole pixel, once per pixel, never flickering at a line; and the
-- migration clears a close/far size and height saved for an older curve (the
-- account's and a saved profile's). PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
CinematicDB = { plateNameCloseSize = 1.6, plateNameFarSize = 0.3, plateNameCloseY = 7, plateNameFarY = -86,
	nameScaleV1 = true, nameScaleV2 = true,
	profiles = { Mine = { plateNameCloseSize = 2, plateNameFarSize = 0.3, other = 1 } } }
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local Look = ns.PlateNameSizeAt
-- (The curve and zoom checks below are Size by Zoom's: Fixed is the default
-- since 2026-11-23, checked with the Size by checks further down.)
ns.db.plateNameSizeBy = "zoom"
Check(Look ~= nil and ns.PlateNameReach == nil, "ns.PlateNameSizeAt found; no per-distance guess (ns.PlateNameReach) any more")
if not Look then return print("1 FAILED") end

-- The migration (ADDON_LOADED ran it).
local db = CinematicDB
-- (Cleared, then filled with the new defaults as every missing setting is.)
Check(db.plateNameCloseSize == ns.DEFAULTS.plateNameCloseSize and db.plateNameFarSize == ns.DEFAULTS.plateNameFarSize
	and db.plateNameCloseSize == 1.3 and db.plateNameCloseY == -45 and db.plateNameFarY == -38
	and db.nameScaleV3 == true and db.nameScaleV1 == nil and db.nameScaleV2 == nil,
	"migration (V3, after V1/V2 ran): the old close/far sizes and heights replaced by the new defaults, once")
Check(db.profiles.Mine.plateNameCloseSize == nil and db.profiles.Mine.other == 1,
	"migration: a saved profile's cleared, its other settings kept")

-- Retail: its plates scale themselves, ours stay size 1 at any distance.
if client == "retail" then
	local same = true
	for yards = 2, 50, 4 do if Look(yards) ~= 1 then same = false end end
	Check(same, "retail: size 1 at every distance (unchanged)")
	-- Same size at any distance: the text is put at the UI's scale right after the
	-- measure, so the measure gives no plate ratio (release review 2026-12-15).
	local oldUi, oldPhys = UIParent.GetEffectiveScale, GetPhysicalScreenSize
	UIParent.GetEffectiveScale = function() return 0.64 end -- luacheck: ignore 122
	GetPhysicalScreenSize = function() return 2560, 1440 end -- luacheck: ignore 111 121
	local fixedText = { pxBase = 14, GetEffectiveScale = function() return 0.64 * 0.4 end }
	ns.db.plateNameFixedSize = true
	ns.PlateNamePxPer(fixedText)
	Check(fixedText.pxPer ~= nil and fixedText.scaleRatio == nil, "retail, same size at any distance: measured, no plate ratio")
	ns.db.plateNameFixedSize = false
	local freeText = { pxBase = 14, GetEffectiveScale = function() return 0.64 * 0.4 end }
	ns.PlateNamePxPer(freeText)
	Check(freeText.scaleRatio and math.abs(freeText.scaleRatio - 0.4) < 0.01, "retail, not same size: the plate's ratio taken (0.4)")
	ns.db.plateNameFixedSize = nil
	UIParent.GetEffectiveScale, GetPhysicalScreenSize = oldUi, oldPhys -- luacheck: ignore 111 121 122
	print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
	return
end

-- The curve (zoom 0 offline: camera to unit = the unit's distance), at the
-- UI scale it was measured at (the stand-in's is 1: the fix off here).
ns.plateNameNoUiFix = true
local worst, at = 0, nil
-- (Up to where the game's size is still 0.5: the floor holds names there.)
for yards = 8, 25, 1 do
	local size = Look(yards)
	local game = 14.6 / (yards + 3.4)
	local off = math.abs(size / game - 1)
	if off > worst then worst, at = off, yards end
end
Check(worst <= 0.10, ("size within 10%% of the game's from 8 to 25 yards (worst %.0f%% at %s yd)"):format(worst * 100,
	tostring(at)))
-- The floor (the user, 2026-12-15, names too small): no name under half size
-- at any distance or zoom, even with the lowest Far size.
local smallest = 99
ns.db.plateNameFarSize = 0.1
for yards = 2, 200, 2 do smallest = math.min(smallest, (Look(yards))) end
ns.db.plateNameFarSize = ns.DEFAULTS.plateNameFarSize
for yards = 2, 200, 2 do smallest = math.min(smallest, (Look(yards))) end
Check(smallest >= 0.5 - 1e-9 and smallest <= 0.52, ("no name under half size at any distance (smallest %.3f)"):format(smallest))
Check(Look(2) == Look(8), "no bigger than the close point (8 yards, camera right in)")
-- Height: 0 at any distance, up from the plate's bottom edge, where the game's
-- own names stand (rule forever.plate.pinned-by-bottom; -45 to -38 from the
-- game's plate name till 2026-12-25).
local lowY, highY = 999, -999
for yards = 2, 60, 2 do
	local _, y = Look(yards)
	lowY, highY = math.min(lowY, y), math.max(highY, y)
end
Check(lowY == 0 and highY == 0, ("height 0 from the plate's edge at any distance (%d to %d)"):format(lowY, highY))
-- At UI scale 1 (the stand-in's), the same on screen: size and height times 0.64.
local size64, y64 = Look(8)
ns.plateNameNoUiFix = nil
local size1, y1 = Look(8)
Check(math.abs(size1 / size64 - 0.64) < 0.04 and math.abs(y1 - y64 * 0.64) <= 1,
	("UI scale 1: size %.3f and height %d (at 0.64: %.3f, %d)"):format(size1, y1, size64, y64))
ns.plateNameNoUiFix = true

-- Zoom only: walking (any distance, any time) never resizes a name; zooming
-- in and out does, a whole pixel at a time, held against flicker.
local Update = ns.PlateNameUpdateLook
Check(Update ~= nil and ns.PlateNameZoom ~= nil, "ns.PlateNameUpdateLook and ns.PlateNameZoom found")
if Update and ns.PlateNameZoom then
	local PX_PER = 14 * 1.2 -- (a 14 pt font at UI 0.64 on 1440p: 1.2 px a point)
	ns.PlateNameZoom(8)
	local shown = { pxPer = PX_PER }
	Update(shown)
	shown.dirty = nil
	local resized = 0
	for _ = 1, 600 do -- (ten seconds of walking: nothing but time passes)
		Update(shown)
		if shown.dirty then resized, shown.dirty = resized + 1, nil end
	end
	Check(resized == 0, ("walking: no resize in 10 s at one zoom (%d)"):format(resized))
	-- Zooming out 2 to 30 yards and back in, a little each frame.
	local sets, offPixel, turns, lastSize, lastPx = 0, 0, 0, shown.size, nil
	local function Zoom(z, dir)
		ns.PlateNameZoom(z)
		Update(shown)
		if shown.dirty then
			shown.dirty = nil
			if shown.size ~= lastSize then
				sets = sets + 1
				local px = shown.size * PX_PER
				if math.abs(px - math.floor(px + 0.5)) > 1e-6 then offPixel = offPixel + 1 end
				local pxNow = math.floor(px + 0.5)
				if lastPx and (pxNow > lastPx and 1 or -1) ~= dir then turns = turns + 1 end
				lastPx = pxNow
			end
			lastSize = shown.size
		end
	end
	for z = 2, 30, 0.05 do Zoom(z, -1) end
	local out = sets
	for z = 30, 2, -0.05 do Zoom(z, 1) end
	Check(offPixel == 0, ("zooming: every font set at a whole pixel height (%d off)"):format(offPixel))
	Check(turns == 0, ("zooming: the size only ever goes the way of the zoom (%d flickers)"):format(turns))
	-- (Once a pixel: no more sets than pixel heights crossed, zoom 2 to 30.)
	ns.PlateNameZoom(2)
	local big = Look()
	ns.PlateNameZoom(30)
	local small = Look()
	local span = math.ceil((big - small) * PX_PER) + 1
	Check(out <= span and sets - out <= span, ("zooming: font set %d times out, %d back in (once a pixel: %d or fewer)")
		:format(out, sets - out, span))
	-- Hovering: the zoom wobbling at a pixel line (the camera gliding).
	local hover = { pxPer = PX_PER }
	local flips, lastHover, clock = 0, nil, 0
	ns.plateNameSizeTest = function(text)
		if text ~= hover then return nil end
		return (10.5 + 0.3 * math.sin(clock * 7)) / PX_PER
	end
	for _ = 1, 180 do
		clock = clock + 1 / 60
		Update(hover)
		if hover.dirty then
			hover.dirty = nil
			if lastHover and hover.size ~= lastHover then flips = flips + 1 end
			lastHover = hover.size
		end
	end
	ns.plateNameSizeTest = nil
	Check(flips == 0, ("zooming: a size hovering at a pixel line holds one height (%d flips in 3 s)"):format(flips))
	-- A plate measured while still scaling in (2026-11-24, a merchant's
	-- title many times its size): its name back to the zoom's size once the
	-- plate is its size, and never past it meanwhile.
	ns.PlateNameZoom(8)
	local want = Look()
	-- (The stand-in's UI scale is 1; a plate at 0.64 is at the UI's here: 0.64.)
	local oldUiScale = UIParent.GetEffectiveScale
	UIParent.GetEffectiveScale = function() return 0.64 end -- luacheck: ignore 122
	local effective = 0.001
	GetPhysicalScreenSize = function() return 2560, 1440 end -- luacheck: ignore 111 121
	local stuck = { pxBase = 14, GetEffectiveScale = function() return effective end }
	ns.PlateNamePxPer(stuck)
	Update(stuck)
	local early = stuck.size
	stuck.pxPer = 0.05 -- (a measure taken before the guard: the old way in)
	stuck.px = nil
	Update(stuck)
	local tiny = stuck.size
	effective = 0.64
	for _ = 1, 3 do
		ns.PlateNamePxPer(stuck)
		Update(stuck)
	end
	local late = stuck.size
	Check(early <= want * 1.25 and tiny <= want * 1.25,
		("scaling in: the name no bigger than the zoom's size (%.2f, %.2f; zoom's %.2f)"):format(early, tiny, want))
	Check(math.abs(late / want - 1) < 0.1 and stuck.px ~= nil,
		("scaling in: at its size, the zoom's size on a whole pixel (%.2f; zoom's %.2f)"):format(late, want))
	-- Walking with plates not held at one size (CineMode off, your own scale
	-- CVars): the plate's scale drifts a little each draw. Once settled, the
	-- name keeps its size (no new font set, no steps while walking: the
	-- user's rule, 2026-11-23); a 10x wrong measure still comes undone above.
	local steps, last = 0, stuck.size
	for i = 1, 60 do
		effective = 0.64 * (1 + 0.25 * math.sin(i / 6))
		ns.PlateNamePxPer(stuck)
		Update(stuck)
		if stuck.size ~= last then steps = steps + 1 end
		last = stuck.size
	end
	Check(steps == 0, ("walking: the name's size held while its plate's scale drifts 25%% (%d steps)"):format(steps))
	-- The same walk on a plate the game draws at 0.4 of the UI's scale (the on-screen
	-- floor works): the ratio is held with pxPer, so the name makes no steps as the
	-- plate drifts (release review 2026-12-15), and it shows at the floor or more.
	local sizeByWas = ns.db.plateNameSizeBy
	ns.db.plateNameSizeBy = "fixed"
	effective = 0.64 * 0.4
	local driftText = { pxBase = 14, GetEffectiveScale = function() return effective end }
	ns.PlateNamePxPer(driftText)
	Update(driftText)
	local first = driftText.size
	local firstRatio = driftText.scaleRatio
	local smallSteps, smallLast = 0, driftText.size
	for i = 1, 60 do
		effective = 0.64 * 0.4 * (1 + 0.25 * math.sin(i / 6))
		ns.PlateNamePxPer(driftText)
		Update(driftText)
		if driftText.size ~= smallLast then smallSteps = smallSteps + 1 end
		smallLast = driftText.size
	end
	Check(smallSteps == 0, ("walking on a small plate: the name's size held while the plate's scale drifts 25%% (%d steps)")
		:format(smallSteps))
	Check(firstRatio and math.abs(firstRatio - 0.4) < 0.01 and first * firstRatio >= 0.5 - 0.5 / 16.8,
		("a plate at 0.4 of the UI's scale: measured %.2f, the name shows at half or more (%.2f)"):format(firstRatio or -1,
		first * (firstRatio or 0)))
	ns.db.plateNameSizeBy = sizeByWas
	UIParent.GetEffectiveScale = oldUiScale -- luacheck: ignore 122
	ns.PlateNameZoom(0)
end

-- Size by (the Name Style page, 2026-11-23): Zoom follows the camera, Fixed
-- keeps one size at any zoom (as at a middle zoom), and back.
if ns.PlateNameZoom then
	Check(ns.DEFAULTS.plateNameSizeBy == "fixed", "Size by: Fixed to start (the user, 2026-11-23)")
	ns.plateNameNoUiFix = true
	ns.PlateNameZoom(2)
	local zoomedIn = Look()
	ns.PlateNameZoom(30)
	local zoomedOut = Look()
	Check(zoomedIn > zoomedOut,
		("Size by Zoom: bigger zoomed in (%.3f) than out (%.3f)"):format(zoomedIn, zoomedOut))
	ns.db.plateNameSizeBy = "fixed"
	ns.PlateNameZoom(2)
	local fixedIn = Look()
	ns.PlateNameZoom(30)
	local fixedOut = Look()
	ns.PlateNameZoom(ns.PLATE_NAME_REACH.FIXED_ZOOM)
	ns.db.plateNameSizeBy = "zoom"
	local middle = Look()
	Check(fixedIn == fixedOut and fixedIn == middle, ("Size by Fixed: one size at any zoom (%.3f, %.3f), the middle "
		.. "zoom's (%.3f)"):format(fixedIn, fixedOut, middle))
	-- (Its size: about v2.1.27's at a usual zoom, 0.84-1.10 at zoom 4-8;
	-- 0.76 at FIXED_ZOOM 8 was "too small", the user 2026-11-24.)
	Check(ns.PLATE_NAME_REACH.FIXED_ZOOM == 4 and fixedIn >= 0.9 and fixedIn <= 1.0,
		("Size by Fixed: as at zoom 4, about v2.1.27's size (%.3f, 0.90-1.00)"):format(fixedIn))
	ns.PlateNameZoom(0)
end

-- Far names from you (2026-11-23, "from your character"): past 28 yards a
-- name is FarStep smaller, whatever the zoom; the first reading at once, a
-- change after a second; never the game's camera step any more.
if Update and ns.plateSightNear and ns.plateSightNear.Decide then
	local near, Decide = ns.plateSightNear, ns.plateSightNear.Decide
	local plateA = {}
	Check(Decide(plateA, true, 10) == false and near.out[plateA] == true, "first reading (past 28) taken at once")
	Check(Decide(plateA, false, 10.2) == false and near.out[plateA] == true, "a change waits: still past at 0.2 s")
	Check(Decide(plateA, true, 10.6) == false and near.outAt[plateA] == nil, "the change undone before 1 s: nothing, wait reset")
	Decide(plateA, false, 11)
	Check(Decide(plateA, false, 12.1) == true and near.out[plateA] == false, "a change held 1 s: applied, its name to size again")
	-- The size: past 28 a step smaller at any zoom, within full; Same size: none.
	ns.plateNameNoUiFix = true
	local PX = 14 * 1.2
	local inText, outText = { pxPer = PX, plate = {} }, { pxPer = PX, plate = {} }
	near.out[inText.plate], near.out[outText.plate] = false, true
	ns.db.plateNameFarStep = 0.8
	local ratios = {}
	for _, z in ipairs({ 2, 6, 10 }) do
		ns.PlateNameZoom(z)
		inText.px, outText.px = nil, nil
		Update(inText)
		Update(outText)
		ratios[#ratios + 1] = outText.size / inText.size
	end
	local good = true
	for _, ratio in ipairs(ratios) do if math.abs(ratio - 0.8) > 0.08 then good = false end end
	Check(good, ("past 28 yards 0.8 of near at zoom 2, 6, 10 (%.2f, %.2f, %.2f; whole pixels)"):format(ratios[1], ratios[2],
		ratios[3]))
	-- The floor holds under the step too (the user, 2026-12-15): zoomed far
	-- out, Much smaller (0.65) on a name already near 0.5 stays at 0.5.
	ns.db.plateNameSizeBy = "zoom"
	ns.db.plateNameFarStep = 0.65
	ns.PlateNameZoom(39)
	inText.px, outText.px = nil, nil
	Update(inText)
	Update(outText)
	Check(inText.size >= 0.5 - 0.5 / PX and outText.size >= 0.5 - 0.5 / PX, -- (a whole pixel: half a pixel under at most)
		("Far names Much smaller at full zoom-out: no name under half size (%.3f, %.3f)"):format(inText.size, outText.size))
	-- On screen too (the user, 2026-12-15: "no scenario where text is that
	-- small", a player's untargeted names tiny): a name on a plate the game
	-- draws at 0.3 of the UI's scale is made bigger so it shows at the floor.
	ns.db.plateNameSizeBy, ns.db.plateNameFarStep = "fixed", 1
	ns.PlateNameZoom(4)
	local shrunk = { pxPer = PX, plate = {}, scaleRatio = 0.3 }
	near.out[shrunk.plate] = false
	Update(shrunk)
	Check(shrunk.size * 0.3 >= 0.5 - 0.5 / PX, ("a plate drawn at 0.3 of the UI's scale: the name still shows at half size or more (size %.2f, %.2f on screen)")
		:format(shrunk.size, shrunk.size * 0.3))
	local whole = { pxPer = PX, plate = {}, scaleRatio = 1 }
	near.out[whole.plate] = false
	Update(whole)
	Check(whole.size > 0.9 and whole.size < 1.05, ("a plate at the UI's scale: unchanged (%.2f)"):format(whole.size))
	-- The Min size setting (the user, 2026-12-15): pixels of letter height on
	-- screen. A name under it is raised to it; one over it is left alone; no
	-- measure of its pixels yet (no pxPer): nothing to raise by.
	local small = { pxPer = 10, plate = {}, scaleRatio = 1, minPx = 12 }
	local plain = { pxPer = 10, plate = {}, scaleRatio = 1, minPx = 8 }
	local never = { pxPer = 10, plate = {}, scaleRatio = 1, minPx = 0 }
	for _, each in ipairs({ small, plain, never }) do near.out[each.plate] = false; Update(each) end
	Check(small.size * 10 >= 12 - 0.5 and small.size <= 3, ("Min size 12: a name drawn at 10 px raised to 12 (size %.2f, %.1f px)")
		:format(small.size, small.size * 10))
	Check(plain.size > 0.9 and plain.size < 1.05, ("Min size 8: a name over it left alone (%.2f)"):format(plain.size))
	Check(never.size == plain.size, "Min size 0: nothing raised")
	ns.db.plateNameMinPx = nil
	Check(ns.NameLookValue("all", "MinPx") == 8, "Min size: Default's value starts at 8 px (the game's)")
	ns.db.plateNameMinPx = 14
	Check(ns.NameLookValue("all", "MinPx") == 14 and ns.NameLookValue("FriendlyNPCs", "MinPx") == 14,
		"Min size: a row with none of its own takes Default's")
	ns.db.nameLookFriendlyNPCsMinPx = 20
	Check(ns.NameLookValue("FriendlyNPCs", "MinPx") == 20 and ns.NameLookValue("all", "MinPx") == 14,
		"Min size: a row's own beats Default's, and only on that row")
	ns.db.nameLookFriendlyNPCsMinPx, ns.db.plateNameMinPx = nil, nil
	-- The Max size setting (the user, 2026-12-15, a name drawn 1.5x for a frame):
	-- no name over it; 0 off (the default); Min wins where the two cross.
	-- (2026-12-16, the user: a name far too big on screen; 24 px as a safeguard.)
	Check(ns.NameLookValue("all", "MaxPx") == 24, "Max size: Default's value starts at 24 px (a safeguard)")
	local huge = { pxPer = 40, plate = {}, scaleRatio = 1, minPx = 8, maxPx = ns.NameLookValue("all", "MaxPx") }
	near.out[huge.plate] = false; Update(huge)
	Check(huge.size * 40 <= 24.5, ("Max size 24 (the default): a name drawn at 40 px held to 24 (%.1f px)"):format(huge.size * 40))
	local capped = { pxPer = 10, plate = {}, scaleRatio = 1, minPx = 0, maxPx = 6 }
	local crossed = { pxPer = 10, plate = {}, scaleRatio = 1, minPx = 12, maxPx = 6 }
	local uncapped = { pxPer = 10, plate = {}, scaleRatio = 1, minPx = 0, maxPx = 0 }
	for _, each in ipairs({ capped, crossed, uncapped }) do near.out[each.plate] = false; Update(each) end
	Check(capped.size * 10 <= 6.5, ("Max size 6: a name drawn at 10 px lowered to 6 (%.1f px)"):format(capped.size * 10))
	Check(crossed.size * 10 >= 11.5, ("Max size 6 under Min size 12: Min wins (%.1f px)"):format(crossed.size * 10))
	Check(uncapped.size == never.size, "Max size 0: nothing lowered")
	-- The hold (the user, 2026-12-15, "the sudden change is unnatural"): a new
	-- measure of a name's plate comes at once for the first and the one
	-- correcting it, then at most one per 0.3 s.
	local oldClock, clock, scale = GetTime, 100, 0.64
	GetTime = function() return clock end -- luacheck: ignore 121
	local heldText = { pxBase = 14, GetEffectiveScale = function() return scale end }
	ns.PlateNamePxPer(heldText)
	local first = heldText.pxPer
	scale = 0.40; clock = clock + 0.016
	ns.PlateNamePxPer(heldText)
	local second = heldText.pxPer
	scale = 0.30; clock = clock + 0.016
	ns.PlateNamePxPer(heldText)
	local third = heldText.pxPer
	clock = clock + 0.35
	ns.PlateNamePxPer(heldText)
	local fourth = heldText.pxPer
	Check(second < first and third == second and fourth < second,
		("hold: first, then its correction at once, the next held 0.3 s (%.1f, %.1f, %.1f, %.1f)")
			:format(first or 0, second or 0, third or 0, fourth or 0))
	GetTime = oldClock -- luacheck: ignore 121
	ns.plateNameNoUiFix = true
	local lone = { pxPer = PX, plate = {} } -- (no measure yet: the size as it was)
	near.out[lone.plate] = false
	Update(lone)
	Check(lone.size == whole.size, "no measure of its scale yet: the size as it was")
	ns.db.plateNameSizeBy = "zoom"
	-- /cine why's lines on a name: its size, what Size by did, and the floor.
	if ns.PlateNameWhyLines then
		ns.db.plateNameFarStep = 0.65 -- (at 1 there is no far size to name)
		local lines = ns.PlateNameWhyLines(outText)
		local joined = table.concat(lines, " | ")
		Check(#lines >= 3 and joined:find("Size by Zoom", 1, true) and joined:find("smallest a name goes", 1, true)
			and joined:find("Far names", 1, true), "/cine why on a name: " .. joined)
	else
		Check(false, "ns.PlateNameWhyLines found")
	end
	ns.db.plateNameSizeBy = "fixed"
	ns.db.plateNameFarStep = 1
	inText.px, outText.px = nil, nil
	Update(inText)
	Update(outText)
	Check(inText.size == outText.size, "Far names Same size: past 28 the same size")
	ns.db.plateNameFarStep = nil
	ns.PlateNameZoom(0)
end

-- Plates one size (since 2026-11-23): while wanted, the game's plates held at
-- one size (2% off at the far end, 2026-12-25) whatever Far names says (our step is our own); yours back
-- when let go; the old set's leftover distances 41 / 5 put back to the
-- game's defaults once.
do
	-- luacheck: push ignore 111 112 113 121 122
	local cvars = { nameplateMinScale = "0.8", nameplateMaxScale = "1", nameplateMaxScaleDistance = "41",
		nameplateMinScaleDistance = "5" }
	local defaults = { nameplateMaxScaleDistance = "10", nameplateMinScaleDistance = "10" }
	local oldGet, oldSet, oldCSet, oldDefault = GetCVar, SetCVar, C_CVar, GetCVarDefault
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end
	GetCVarDefault = function(name) return defaults[name] end
	C_CVar = { SetCVar = SetCVar, GetCVar = GetCVar }
	local far = ns.plates.FAR_NAME_CVARS
	local wanted = true
	local oldWanted = ns.plates.FarWanted
	ns.plates.FarWanted = function() return wanted end
	-- (V1 already ran and skipped, a 41 saved as yours: farnames run 14's case.)
	ns.db.farNamesLeftoversV1, ns.db.farNamesLeftoversV2 = true, nil
	ns.db.savedCVars = { nameplateMaxScaleDistance = "41" }
	ns.plates.FarStepChanged()
	-- (Saved as yours: the set holds both distances itself since 2026-12-25.)
	Check(ns.db.savedCVars.nameplateMinScaleDistance == "10" and ns.db.farNamesLeftoversV2
		and ns.db.savedCVars.nameplateMaxScaleDistance == "10",
		("the old set's leftovers 41 / 5 put back to the game's 10 / 10 (saved %s / %s), V1 run or not"):format(
		tostring(ns.db.savedCVars.nameplateMaxScaleDistance), tostring(ns.db.savedCVars.nameplateMinScaleDistance)))
	Check(cvars.nameplateMinScale == "0.98" and cvars.nameplateMaxScale == "1" and cvars.nameplateMaxScaleDistance == "0"
		and cvars.nameplateMinScaleDistance == "0" and far.active,
		"wanted: plates held one size (min " .. cvars.nameplateMinScale .. ", max " .. cvars.nameplateMaxScale .. ")")
	for _, step in ipairs({ 1, 0.9, 0.65 }) do
		ns.db.plateNameFarStep = step
		ns.plates.FarStepChanged()
		Check(cvars.nameplateMinScale == "0.98" and far.active,("Far names %s: plates still one size (%s)"):format(step,
			cvars.nameplateMinScale))
	end
	wanted = false
	ns.plates.FarStepChanged()
	Check(cvars.nameplateMinScale == "0.8" and not far.active, "not wanted (CineMode off): let go, yours back ("
		.. cvars.nameplateMinScale .. ")")
	cvars.nameplateMaxScaleDistance = "41"
	cvars.nameplateMinScaleDistance = "5"
	ns.plates.FarStepChanged()
	Check(cvars.nameplateMaxScaleDistance == "41", "the leftovers cleanup runs once only (a later 41 is yours)")
	ns.db.plateNameFarStep = 0.3
	Check(ns.plates.FarStep() == 0.67, "a value out of range reads as 0.67")
	ns.db.plateNameFarStep, ns.db.farNamesLeftoversV1, ns.db.farNamesLeftoversV2 = nil, nil, nil
	ns.plates.FarWanted = oldWanted
	GetCVar, SetCVar, C_CVar, GetCVarDefault = oldGet, oldSet, oldCSet, oldDefault
	-- luacheck: pop
end

-- The ruler (/cine debug namescale ruler, ns.NameRuler): marks your spot, shows yards
-- walked from it, and logs what our name does with its yards. A walk 0 to
-- 32 yards, our name dimming at 29.
-- luacheck: push ignore 111 112 113 121 122
do
	local px, py, now, shots, tick = 0, 0, 100, 0, nil
	local oldTicker, oldTime = C_Timer.NewTicker, GetTime
	C_Timer.NewTicker = function(_, fn) tick = fn return { Cancel = function() tick = nil end } end
	GetTime = function() return now end
	UnitPosition = function() return py, px end
	UnitExists = function() return true end
	UnitName = function() return "Fishing Supplier" end
	UnitDistanceSquared = function() return nil, false end
	CheckInteractDistance = function(_, n) return px < (n == 4 and 28 or 10) end
	GetCameraZoom = function() return 12 end
	Screenshot = function() shots = shots + 1 end
	local ourAlpha = 1
	local ours = { IsVisible = function() return true end, GetAlpha = function() return ourAlpha end }
	local plate = { GetAlpha = function() return 1 end, UnitFrame = {} }
	C_NamePlate = { GetNamePlateForUnit = function() return plate end }
	local oldState = ns.PlateNameState
	ns.PlateNameState = function() return nil, 8, 0.69, -41, ours end
	local chunk = assert(loadfile("Dev/NameScaleTest.lua"))
	chunk("Cinematic", ns)
	-- (/cine debug namescale ruler is a kit step now, Dev/TestKit.lua: the ruler itself, ns.NameRuler.)
	Check(ns.NameScaleTest == nil, "ruler: the old namescale start is gone (a kit test now)")
	ns.NameRuler()
	Check(tick ~= nil, "ruler: started, ticking")
	for x = 0, 32, 0.5 do
		px, now = x, now + 0.1
		if x >= 29 then ourAlpha = 0.4 end
		if tick then tick() end
	end
	local log = table.concat(CinematicDB.nameScaleLog, "\n")
	Check(log:find("29.0 yd: our name alpha 1 %-> 0.4") ~= nil, "ruler: our name dimming logged at 29.0 yd")
	Check(log:find("28.0 yd: game's range <28yd %-> >28yd") ~= nil, "ruler: the game's 28-yard band logged where it changed")
	Check(log:find("  30.0 yd: range >28yd", 1, true) ~= nil and log:find("  31.0 yd: range", 1, true) == nil,
		"ruler: a line every 2 yards")
	Check(shots == 2, ("ruler: a screenshot per change (%d)"):format(shots))
	ns.NameRuler()
	Check(tick == nil and log ~= "" and CinematicDB.nameScaleLog[#CinematicDB.nameScaleLog] :find("ruler stopped") ~= nil,
		"ruler: typed again, stops")
	C_Timer.NewTicker, GetTime, ns.PlateNameState = oldTicker, oldTime, oldState
end
-- Your target's plate grown by the game (nameplateSelectedScale, the user
-- 2026-12-01: a vendor's name grew as it was clicked): our name, its fill
-- copy and its title take the growth off, through the ease and back; a plate
-- the game made smaller keeps that; the old way (tests) takes nothing off.
if client == "forever" then
	local counter = ns.plateNameCounter
	local ui, plateScale = 0.64, 0.64
	local oldUi = UIParent.GetEffectiveScale
	UIParent.GetEffectiveScale = function() return ui end
	local parent = { GetEffectiveScale = function() return plateScale end }
	-- (Drawn: while it ignores its plate's scale, its own times something of
	-- the plate's that isn't its growth (0.96 or 0.66 in game, run q59b5: 0.6
	-- here); else the plate's times its own.)
	local text = { GetParent = function() return parent end, SetScale = function(self, s) self.set = s end,
		SetIgnoreParentScale = function(self, on) self.ignore = on end }
	function text:GetEffectiveScale()
		return self.ignore and (self.set or 1) * 0.6 or plateScale * (self.set or 1)
	end
	local function At(scale)
		plateScale = ui * scale
		counter.Apply(text)
		return text:GetEffectiveScale() / ui
	end
	Check(At(1) == 1 and text.ignore == true, "target scale: a plate at the UI's scale, the name ignores it (same size)")
	Check(math.abs(At(1.2) - 1) < 0.001, "target scale: grown 1.2x, our name drawn at the UI's scale")
	Check(math.abs(At(1.1) - 1) < 0.001, "target scale: easing back at 1.1x, still the UI's")
	Check(math.abs(At(0.8) - 0.8) < 0.001 and text.ignore == false and math.abs(At(1) - 1) < 0.001,
		"target scale: a plate made smaller keeps it (0.8), back at 1 the same as before")
	local oldLockdown = InCombatLockdown
	InCombatLockdown = function() return true end -- luacheck: ignore 121
	local before = text.ignore
	At(0.8)
	Check(text.ignore == before and counter.owed == true, "target scale: in a fight nothing set, owed till it ends")
	InCombatLockdown = oldLockdown -- luacheck: ignore 121
	counter.owed = nil
	ns.plateNameNoCounter = true
	Check(math.abs(At(1.5) - 1.5) < 0.001, "target scale: the old way grows with the plate (1.5)")
	ns.plateNameNoCounter = nil
	Check(math.abs(At(1.5) - 1) < 0.001, "target scale: 1.5x, the UI's")
	-- (Since 6668a330 (the rest sleep), with no name text of ours on any plate
	-- Watch starts nothing; ns.perfOld.nameScaleEmpty is the way before. This
	-- stand-in's text isn't one of PlateParts' own texts.)
	counter.frame:Hide()
	counter.Watch()
	Check(not counter.frame:IsShown(), "target scale: no name text on a plate, Watch starts no per-frame watch")
	local oldPerf = ns.perfOld
	ns.perfOld = { nameScaleEmpty = true }
	counter.Watch()
	Check(counter.frame:IsShown(), "target scale: the old way (perfOld), Watch starts the per-frame watch")
	ns.perfOld = oldPerf
	counter.frame:Hide()
	UIParent.GetEffectiveScale = oldUi
end
-- luacheck: pop

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
