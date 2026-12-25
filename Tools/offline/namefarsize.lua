-- Far names (offline, Lua 5.1 via run.py): a unit walks from the camera and back, its plate's scale as the game has it.
--   python -I Tools/offline/run.py Tools/offline/namefarsize.lua forever|retail < /dev/null
-- The user, 2026-12-25: "Both clients, far names at two thirds". Past ~18 yards from the camera a name fades out at
-- one size and in at the other; it is never sized in view, never flips on the line, and holds its size as your
-- target and in a fight. The distance comes from the plate's own scale (rules forever / retail.plate.scale-gives-camera-distance).
-- luacheck: push ignore 111 112 113 121 122 432
local client = arg and arg[1] or "forever"
local RETAIL = client == "retail"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now, fighting, targeted = 100, false, false
GetTime = function() return now end
CheckInteractDistance = function() return true end
GetCameraZoom = function() return 5 end
InCombatLockdown = function() return fighting end
GetPhysicalScreenSize = function() return 2560, 1440 end
local cvars = { nameplateMinScale = "1", nameplateMaxScale = "1", nameplateMinScaleDistance = "10", nameplateMaxScaleDistance = "10",
	nameplateMaxDistance = "60" }
local realGet = GetCVar
GetCVar = function(name) if cvars[name] then return cvars[name] end return realGet(name) end
local ns, loop = {}, nil
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		if line:find("PlateParts.lua", 1, true) then
			local Profiled = ns.Profiled
			ns.Profiled = function(label, fn, ...)
				if label == "Plate names" then loop = fn end
				return Profiled(label, fn, ...)
			end
		end
		local chunk, why = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. ": " .. tostring(why)) else
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
Check(loop ~= nil, "the names' loop found")

-- The game's plate: smaller evenly with the camera's distance, the UI's scale in it; your target's never.
local ui = 0.64
UIParent.GetEffectiveScale = function() return ui end
local yards, reads = 5, 0
local grown, bornAt = 1, 0 -- (a new plate's scale as it comes, eased to 1 over ~0.4 s)
local RANGE = RETAIL and 63 or 46
local function PlateScale()
	if targeted then return ui end
	local low, high = tonumber(cvars.nameplateMinScale), tonumber(cvars.nameplateMaxScale)
	local from, to = tonumber(cvars.nameplateMaxScaleDistance), RANGE - tonumber(cvars.nameplateMinScaleDistance)
	local share = 1 + (grown - 1) * math.exp(-12 * (now - bornAt))
	return share * ui * (high - (high - low) * math.min(1, math.max(0, (yards - from) / (to - from))))
end
local frame = wow.CreateFrame("Button")
frame.name = frame:CreateFontString()
frame.name:SetText("Gothor Brumn")
-- (Our texts keep the alpha they're given: the stand-in's own always says 1.)
local Make = frame.CreateFontString
rawset(frame, "CreateFontString", function(...)
	local text, alpha = Make(...), 1
	rawset(text, "SetAlpha", function(_, a) alpha = a end)
	rawset(text, "GetAlpha", function() return alpha end)
	-- (On its plate: the plate's scale and its own.)
	local own, SetScale = 1, text.SetScale
	rawset(text, "SetScale", function(self, s) own = s if SetScale then SetScale(self, s) end end)
	if RETAIL then rawset(text, "GetEffectiveScale", function() return own * frame:GetEffectiveScale() end) end
	return text
end)
frame.unit = "nameplate1"
local plate = { GetAlpha = function() return 1 end, IsVisible = function() return true end, IsShown = function() return true end,
	IsForbidden = function() return false end, _children = {}, _regions = {}, UnitFrame = frame, namePlateUnitToken = "nameplate1",
	GetScale = function() reads = reads + 1 return PlateScale() end, GetEffectiveScale = function() return PlateScale() end }
frame:SetParent(plate)
rawset(frame, "GetEffectiveScale", PlateScale)
C_NamePlate.GetNamePlateForUnit = function(unit)
	if unit == "nameplate1" or unit == "target" and targeted then return plate end
end
C_NamePlate.GetNamePlates = function() return { plate } end
UnitName = function() return "Gothor Brumn" end
local units = 0
UnitGUID = function() return "Player-1-" .. units end -- (each Up: someone new)
UnitIsPlayer = function() return true end
UnitIsUnit = function(a, b) return a == b or targeted and b == "target" end
GetGuildInfo = function() return nil end
ns.Reachable = function() return true end
ns.namesTestNoSight = true
ns.db.styleGeneral, ns.db.plateNameStyle, ns.db.handleNames = true, true, true
ns.StyleOn = function() return true end
ns.GameOwnsObjectPlate = function() return false end
local near = ns.plateSightNear
local function Text() return ns.PlateNameText(plate) end
-- Runs the loop, 60 a second, for so long. each(text): every frame.
local function Run(seconds, each)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		now = now + 1 / 60
		loop(wow.CreateFrame("Frame"), 1 / 60)
		if each and Text() then each(Text()) end -- (none: hidden)
	end
end
local function Up()
	wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	units = units + 1
	wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	ns.SetPlateBody(plate, 0, 1, nil, nil, 0)
end

-- 1. What CineMode holds.
local set = ns.plates.FAR_NAME_CVARS.values
Check(set.nameplateMinScale == "0.98" and set.nameplateMaxScale == "1" and set.nameplateMinScaleDistance == "0"
	and set.nameplateMaxScaleDistance == "0", "plates held 2% smaller at the far end, from the camera on")
Check(ns.DEFAULTS.plateNameFarStep == 0.67 and ns.plates.FarStep() == 0.67, "far names two thirds to start with")
near.FarLines()
Check(near.farOut == nil, "plates at one size: no distance told, no guess")
for key, value in pairs(set) do cvars[key] = value end

-- 2. A walk away and back. (A picked Min of 8: names here draw ~14 px near, so the start's 14 holds them at one
-- size. Its own cases: 9.)
ns.db.plateNameMinPx = 8
Up()
Run(0.5)
local full = Text().size
Check(near.out[plate] == false and Text():GetAlpha() == 1, "5 yards: near, full size " .. tostring(full))
local function Walk(to, speed)
	local seen = { turns = 0, visible = 0, least = 1 }
	local last, lastAlpha = Text().size, Text():GetAlpha()
	local steps = math.floor(math.abs(to - yards) / speed * 60)
	local by = (to - yards) / steps
	local function Look(text)
		if text.size ~= last then
			seen.turns = seen.turns + 1
			seen.at, seen.ratio = yards, text.size / last
			seen.visible = math.max(seen.visible, lastAlpha, text:GetAlpha())
		end
		seen.least = math.min(seen.least, text:GetAlpha())
		last, lastAlpha = text.size, text:GetAlpha()
	end
	for _ = 1, steps do
		yards = yards + by
		Run(1 / 60, Look)
	end
	Run(3, Look)
	return seen
end
local out = Walk(35, 7)
Check(out.turns == 1 and math.abs(out.ratio - 0.67) < 0.06, ("walking to 35 yards: one change, to %.2f of it, %.1f yards out")
	:format(out.ratio or 0, out.at or 0))
Check(out.visible <= 0.13 and out.least < 0.13, ("sized while faded out: at most %.2f of it showing"):format(out.visible))
Check(out.at and out.at > 20 and out.at < 28, "20 yards, the half second it must hold and the fade out (7 yards a second)")
Check(Text():GetAlpha() == 1, "and fully back after")
local back = Walk(5, 7)
Check(back.turns == 1 and Text().size == full and back.visible <= 0.13 and Text():GetAlpha() == 1,
	("back to 5 yards: one change, the full size again (%.1f yards out)"):format(back.at or 0))

-- 3. On the line: nothing.
yards = 18
Run(2)
local changes, was = 0, Text().size
for i = 1, 40 do
	yards = 18 + (i % 2 == 0 and 1.8 or -1.8)
	Run(0.5, function(text) if text.size ~= was or text:GetAlpha() < 1 then changes = changes + 1 end end)
end
Check(changes == 0, "back and forth 1.8 yards round the line for 20 s: no change, no fade")
for i = 1, 20 do
	yards = i % 2 == 0 and 25 or 12
	Run(0.4, function(text) if text.size ~= was then changes = changes + 1 end end)
end
Check(changes == 0, "past it and back faster than half a second: no change")

-- 4. Your target's plate tells nothing: the size it has stays. And in a fight.
yards = 40
Run(3)
local small = Text().size
targeted = true
Run(3)
Check(small < full and Text().size == small, "targeted while far: stays small (its plate no longer shrinks)")
targeted = false
Run(3)
Check(Text().size == small, "and let go of: still small")
fighting, yards = true, 5
Run(3)
Check(Text().size == small, "walking up in a fight: keeps its size")
fighting = false
Run(3)
Check(Text().size == full, "the fight over: full size")

-- 5. A plate coming up far: small from its first frame, no fade for it.
yards = 40
ns.namesTestNoSight = false -- (as in game: a new name starts hidden)
Up()
local sizes, shownAt = {}, nil
local began = now
Run(1.5, function(text)
	if text:GetAlpha() > 0 then sizes[text.size], shownAt = true, shownAt or now - began end
end)
Check(sizes[small] and not sizes[full] and Text():GetAlpha() == 1, "new and far: small as it comes up, never full first")
Check(shownAt and shownAt < 0.12, ("and no later than a moment: %.2f s"):format(shownAt or 9))

-- (Growing in, a near plate's scale passes far's: a chest 12 yards off came up small, q1ddc. Eased, 0.3 s.)
local function GrowIn(from)
	grown, bornAt = from, now
	Up()
	local shown, all = {}, 0
	Run(2, function(text)
		if text:GetAlpha() > 0 then shown[text.size] = true end
		all = math.max(all, text:GetAlpha())
	end)
	grown = 1
	return shown, all
end
ns.namesTestNoSight = false
for _, from in ipairs({ 0.3, 0.9, 1.2 }) do
	yards = 12
	local shown, all = GrowIn(from)
	Check(shown[full] and not shown[small] and all == 1, ("a near plate growing in from %.1f: full size, never small"):format(from))
	yards = 40
	shown, all = GrowIn(from)
	Check(shown[small] and not shown[full] and all == 1, ("a far one growing in from %.1f: small, never full"):format(from))
end
-- (Measured on a plate at 79% of its size, a far name was under Min size's 8 px and drew at 0.84 for a frame, retail, q74fa.)
if RETAIL then
	yards = 40
	Up()
	Run(2)
	local text = Text()
	local settled = text.pxPer
	grown, bornAt = 0.79, now
	text.pxPer, text.px, text.pxAt = nil, nil, nil
	text:SetScale(1)
	ns.PlateNamePxPer(text)
	local size = ns.PlateNameSolve(text, false)
	Check(math.abs(text.pxPer - settled) < 0.01 and size == small,
		("measured on a plate still growing: as settled, size %.2f (%.1f px a size, %.1f settled)"):format(size, text.pxPer, settled))
	grown = 1
end
-- (Forever: some names read 0.64 of the scale they draw at, so Min size held far ones at 82%: q5aee.)
if not RETAIL then
	yards = 40
	Up()
	Run(2)
	local text = Text()
	local settled, real, right = text.pxPer, text.GetEffectiveScale, (ns.PlateNameSolve(text, false))
	text.pxPer, text.px, text.pxAt = nil, nil, nil
	rawset(text, "GetEffectiveScale", function() return ui * 0.64 end)
	ns.PlateNamePxPer(text)
	local size = ns.PlateNameSolve(text, false)
	Check(text.pxPer and math.abs(text.pxPer - settled) < 0.01 and size == right,
		("a scale read wrong: measured as drawn, size %.2f (%.1f px a size, %.1f settled)"):format(size, text.pxPer or 0, settled))
	rawset(text, "GetEffectiveScale", real)
end
-- (Away for a moment and back: the size it had, at once.)
Up()
Run(2)
wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
Run(0.3)
wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
Check(near.out[plate] == true, "back within a moment: known far at once")
ns.namesTestNoSight = true
Run(1)

-- 6. The same size either way: no fade for nothing.
ns.db.plateNameFarStep = 1
yards = 5
Up()
Run(1)
local least = 1
yards = 40
Run(3, function(text) least = math.min(least, text:GetAlpha()) end)
Check(least == 1 and Text().size == full, "Far names 100%: no change, no fade")
ns.db.plateNameFarStep = 0.5
yards = 5
Run(3)
yards = 40
Run(3)
-- (Half, or Min size's 8 px where half is under it.)
local half = math.max(0.5, 8 / Text().pxPer / full)
Check(math.abs(Text().size / full - half) < 0.06, ("Far names 50%%: half, never under Min size (%.2f)"):format(Text().size / full))
ns.db.plateNameFarStep = 0.67
if RETAIL then
	ns.db.plateNameFixedSize = false
	ns.RefreshPlateNameStyle()
	Run(1)
	Check(Text().size == full, "Grow with nameplates on: no step on top of the plates' own")
	ns.db.plateNameFixedSize = true
else
	ns.db.plateNameSizeBy = "flat"
	yards = 5
	Up()
	Run(1)
	local exact = Text().size
	yards, least = 40, 1
	Run(3, function(text) least = math.min(least, text:GetAlpha()) end)
	Check(Text().size == exact and least == 1, "Exact pixels: the same at any distance, no fade")
	ns.db.plateNameSizeBy = "fixed"
end

-- 7. Your own plate settings tell the distance too.
cvars.nameplateMinScale, cvars.nameplateMinScaleDistance, cvars.nameplateMaxScaleDistance = "0.8", "10", "10"
yards = 5
Up()
Run(1)
Check(near.out[plate] == false, "your own 0.8, 10 and 10: near at 5 yards")
yards = 22
Run(3)
Check(near.out[plate] == true, "and far at 22")
if RETAIL then
	local forced = ns.PlatesForcedHere
	ns.PlatesForcedHere = function() return true end
	pcall(ns.UpdatePlates, true, 0)
	ns.db.savedCVars = {}
	Check(ns.plates.FarWanted() == false, "retail, your plates shrinking already: yours left alone, enemies' bars as they were")
	cvars.nameplateMinScale = "1"
	Check(ns.plates.FarWanted() == true, "retail, yours at one size: ours held")
	ns.db.plateNameFarStep = 1
	Check(ns.plates.FarWanted() == false, "retail, Far names 100%: nothing held")
	ns.db.plateNameFarStep = 0.67
	ns.PlatesForcedHere = forced
end

-- 8. What it costs.
for key, value in pairs(set) do cvars[key] = value end
yards = 5
Up()
Run(2)
reads = 0
Run(10)
Check(reads <= 42, ("10 s standing: %d scale reads a plate (4 a second)"):format(reads))
collectgarbage() collectgarbage("stop")
local before = collectgarbage("count")
for i = 1, 10000 do near.Far(plate, i % 2 == 0, ui) end
local made = collectgarbage("count") - before
collectgarbage("restart")
Check(made < 1, ("10000 readings: %.2f KB made"):format(made))

-- 9. Min size's start, 14 px (the user, 2026-12-25: far names too small to read): it holds what distance takes off,
-- and makes no name bigger than it is up close. A picked one holds them all, as before.
ns.db.plateNameMinPx = nil
do
	local minPx, from = ns.NameLookValue("all", "MinPx")
	Check(minPx == 14 and from == "game", "Min size starts at 14 px, not picked")
	local at = {}
	near.out[at] = false
	local function Px(per, far, picked, maxPx)
		near.out[at] = far
		local text = { plate = at, pxPer = per, scaleRatio = 1, minPx = picked or 14, minSoft = not picked, maxPx = maxPx or 24 }
		return math.floor(ns.PlateNameSolve(text, true) * per + 0.5)
	end
	local base = Px(100, false, 1, 0) / 100
	-- { near px, picked Min, Max, the near px drawn, the far px drawn }
	for _, c in ipairs({ { 17, nil, 24, 17, 14 }, { 24, nil, 24, 24, 16 }, { 15, nil, 24, 15, 14 }, { 12, nil, 24, 12, 12 },
		{ 10, nil, 24, 10, 10 }, { 6, nil, 24, 8, 8 }, { 17, nil, 12, 12, 12 }, { 17, 8, 24, 17, 11 }, { 10, 14, 24, 14, 14 },
		{ 17, 20, 24, 20, 20 } }) do
		local nearPx, farPx = Px(c[1] / base, false, c[2], c[3]), Px(c[1] / base, true, c[2], c[3])
		Check(nearPx == c[4] and farPx == c[5], ("%d px near, Min %s, Max %d: %d near, %d far (%d, %d)"):format(c[1],
			c[2] and c[2] .. " picked" or "as it starts", c[3], nearPx, farPx, c[4], c[5]))
	end
	-- (On a plate: told soft as it's drawn, and picked at once.)
	yards = 5
	Up()
	Run(1)
	Check(Text().minSoft == true and Text().minPx == 14, "drawn: the start")
	ns.db.plateNameMinPx = 14
	ns.RefreshPlateNameStyle()
	Run(1)
	Check(Text().minSoft == false, "14 picked by hand: held whatever the name's size")
	ns.db.plateNameMinPx = nil
	-- (The page's preview.)
	Check(ns.NameSizeAt(20, 4, true) == 14 and ns.NameSizeAt(20, 4, false) == 20 and ns.NameSizeAt(10, 4, true) == 10,
		("the page's sample: 20 near, 14 far; 10 stays 10 (%d, %d, %d)"):format(ns.NameSizeAt(20, 4, false),
			ns.NameSizeAt(20, 4, true), ns.NameSizeAt(10, 4, true)))
end
print(failed == 0 and "ALL PASS" or failed .. " FAILED")
if failed > 0 then os.exit(1) end
-- luacheck: pop
