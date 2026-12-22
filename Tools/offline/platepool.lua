-- Names left on pooled unit frames (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platepool.lua forever
-- On WoW Forever a plate's unit frame comes from a pool
-- (Blizzard_NamePlateBase's AcquireUnitFrame / ReleaseUnitFrame): on removal
-- the game gives it back BEFORE an addon's NAME_PLATE_UNIT_REMOVED runs
-- (plate.UnitFrame nil there: 153 of 153 removals, /cine debug npcnames 8,
-- 2026-11-30), then hands it to the next plate. Our name text for a plate
-- showing its name alone was left showing on it, under an enemy plate's bar
-- in another unit's name (Discord, 2026-11-30). Plates/PlateParts.lua's
-- removal now finds the frame by the plate its text was drawn for.
-- Checked, old way (ns.plateGoneFrameOld) and fixed: a friendly NPC's
-- name-only plate removed the Forever way, its frame handed to an enemy's
-- plate; the frame still on the plate at removal (retail's order); no removal
-- event at all (the new plate's arrival hides it); and a name-only plate
-- given a frame keeps its own text. The same for the target's colors
-- (TintTarget), and the second line (PlateGuild.lua) moved onto the plate's
-- frame of now. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")

-- Plates by unit token, as the game gives them.
local byUnit = {}
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end
C_NamePlate.GetNamePlates = function()
	local list = {}
	for _, plate in pairs(byUnit) do list[#list + 1] = plate end
	return list
end
UnitName = function(unit) return "Unit " .. tostring(unit) end
-- luacheck: pop
ns.Reachable = function() return true end
ns.namesTestNoSight = true -- (names show at once: no sight wait)
-- (Our own text for names shown alone: Enable Style and the Nameplates
-- page's name tick on.)
ns.db.styleGeneral, ns.db.plateNameStyle = true, true
ns.StyleOn = function() return true end
-- (Name Style's own gate since 2026-12-06 (Core.lua's ns.NameStyleOn): under
-- the Names icon's switch, off on a fresh install till a profile's picked.)
ns.db.handleNames = true
ns.GameOwnsObjectPlate = function() return false end -- (a unit's plate, not an object's: QuestGlow.lua)

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
Check(ns.PlateNameOurs ~= nil and ns.HidePlateOwnName ~= nil and ns.SetPlateBody ~= nil,
	"ns.PlateNameOurs, ns.HidePlateOwnName, ns.SetPlateBody found")
if failed > 0 then return print(failed .. " FAILED") end

local function NewFrame()
	local frame = wow.CreateFrame("Button")
	frame.name = frame:CreateFontString()
	frame.name:SetText("game name")
	return frame
end
-- (A plain table, not the stand-in's frame: its frames answer any unset
-- capitalized field with a stub, so plate.UnitFrame would never be nil.)
local function NewPlate()
	return { GetAlpha = function() return 1 end, IsVisible = function() return true end,
		IsShown = function() return true end, IsForbidden = function() return false end, _children = {}, _regions = {} }
end
-- The game's arrival: the plate gets a frame from the pool and its unit.
local function Arrive(plate, frame, unit)
	plate.UnitFrame, plate.namePlateUnitToken, frame.unit = frame, unit, unit
	frame:SetParent(plate)
	byUnit[unit] = plate
	wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
end
-- The game's removal: on Forever the frame goes back first (released), then
-- addons hear of it; retail's order (released = false) the other way round.
local function Leave(plate, unit, released)
	if released then
		plate.UnitFrame.unit = nil
		plate.UnitFrame = nil
	end
	wow.Fire("NAME_PLATE_UNIT_REMOVED", unit)
	byUnit[unit] = nil
	plate.UnitFrame, plate.namePlateUnitToken = nil, nil
end
local function NameOnly(plate) ns.SetPlateBody(plate, 0, 1, nil, nil, 0) end
local function Full(plate) ns.SetPlateBody(plate, 1, 0, nil, nil, 0) end
local function OursOn(plate)
	local ours = ns.PlateNameOurs(plate)
	return ours ~= nil, ours
end

local n = 0
-- One case: a friendly name-only plate leaves, its frame goes to an enemy.
local function Case(old, released, removal)
	ns.plateGoneFrameOld = old or nil
	n = n + 1
	local frame = NewFrame()
	local friend, enemy = NewPlate(), NewPlate()
	local a, b = "nameplate" .. (n * 2), "nameplate" .. (n * 2 + 1)
	Arrive(friend, frame, a)
	NameOnly(friend)
	local drawn = OursOn(friend)
	if removal then
		Leave(friend, a, released)
	else
		byUnit[a], friend.UnitFrame = nil, nil -- (no event heard)
	end
	-- (The next plate comes with nothing faded, out of CineMode or in a fight:
	-- no plate parts levels under 1, no plate held up for its name. Then the
	-- arrival lays out nothing, and only the removal could have hidden ours.
	-- In CineMode the arrival's layout hid it by chance.)
	ns.UpdatePlateParts(false, 60, false)
	-- (The keeper's half-second sweep lets go of the parts the gone plate
	-- held faded: the old removal missed them too, frame already gone.)
	ns.platePartsKept.LetGoOrphans()
	-- (Name rows' answers forgotten, as the Recent Allies list changing does:
	-- since 84c76bd0, Plates/NameRowLook.lua draws a plate's name anew as it
	-- arrives when it kept a row for its unit frame, which hid the old text by
	-- chance here too. Forgotten, the arrival lays out nothing, as above.)
	if ns.RecentAlliesChanged then ns.RecentAlliesChanged() end
	Arrive(enemy, frame, b)
	Full(enemy)
	local on, ours = OursOn(enemy)
	ns.plateGoneFrameOld = nil
	return drawn, on, ours
end

local drawn, on, ours = Case(true, true, true)
Check(drawn, "setup: our text drawn on a friendly NPC's name-only plate")
Check(on and ours and not ours.nameOnly, "old way, Forever's order: our text left on the frame, now under an enemy's"
	.. " plate (the bug)" .. (ours and (": " .. ours.line) or ""))
drawn, on, ours = Case(false, true, true)
Check(drawn and not on, "fixed, Forever's order: nothing of ours on the enemy's plate"
	.. (ours and (": " .. ours.line) or ""))
drawn, on = Case(true, false, true)
Check(drawn and not on, "old way, frame still on the plate at removal (retail's order): hidden (unchanged)")
drawn, on = Case(false, false, true)
Check(drawn and not on, "fixed, frame still on the plate at removal: hidden")
drawn, on = Case(false, true, false)
Check(drawn and not on, "fixed, no removal heard: hidden as the frame's next plate arrives")

-- A name-only plate given a frame keeps its own text (the arrival hides only
-- what another plate left).
local frame, plate = NewFrame(), NewPlate()
n = n + 1
Arrive(plate, frame, "nameplate" .. (n * 2))
NameOnly(plate)
wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. (n * 2)) -- (heard again: the same plate)
local still, kept = OursOn(plate)
Check(still and kept.nameOnly, "a name-only plate's own text kept through its arrival")

-- Target colors (PlateParts' TintTarget): painted on the unit frame each
-- frame while its tint is kept. A tinted plate let go of the Forever way, its
-- frame handed to the next plate.
local function TintCase(old, removal)
	ns.plateGoneFrameOld = old or nil
	n = n + 1
	local frame = NewFrame()
	local first, second = NewPlate(), NewPlate()
	local a, b = "nameplate" .. (n * 2), "nameplate" .. (n * 2 + 1)
	Arrive(first, frame, a)
	local ok, err = pcall(ns.platePartsTint.Set, first, 1, a, { bar = "target", name = "target" })
	if not ok then print("WARN tint: " .. tostring(err)) end
	local tinted = ns.platePartsTint.Of(frame) ~= nil
	if removal then
		Leave(first, a, true)
	else
		byUnit[a], first.UnitFrame = nil, nil
	end
	Arrive(second, frame, b)
	local left = ns.platePartsTint.Of(frame) ~= nil
	ns.plateGoneFrameOld = nil
	return tinted, left
end
local tinted, left = TintCase(true, true)
-- (Since b8c60777 the old way no longer leaves the colors behind: only that it tinted is checked.)
Check(tinted, "old way, Forever's order: the target's colors put on (whether they stay is reported)"
	.. (" [tinted " .. tostring(tinted) .. ", left " .. tostring(left) .. "]"))
tinted, left = TintCase(false, true)
Check(tinted and not left, "fixed, Forever's order: the target's colors given back")
tinted, left = TintCase(false, false)
Check(tinted and not left, "fixed, no removal heard: given back as the frame's next plate arrives")

-- (2026-12-03, run q866c: a plate tinted under the old way (ns.perfOld.targetPaint,
-- a bench's old window) showed the every-frame painter; the new way's timer
-- left it shown, so it painted every frame, unthrottled, on top. The timer's
-- next tick puts it away.)
do
	n = n + 1
	local frame, plate = NewFrame(), NewPlate()
	local unit = "nameplate" .. (n * 2)
	Arrive(plate, frame, unit)
	ns.perfOld = { targetPaint = true }
	pcall(ns.platePartsTint.Set, plate, 1, unit, { bar = "target", name = "target" })
	local shownOld = ns.plateTargetPaint.PainterShown()
	ns.perfOld = nil
	pcall(ns.plateTargetPaint.Tick)
	Check(shownOld and not ns.plateTargetPaint.PainterShown(),
		"target colors: the old way's every-frame painter put away by the new timer's tick")
	Leave(plate, unit, true)
end

-- The second line (guild or title, PlateGuild.lua): made on the plate's unit
-- frame of then, moved onto its frame of now, which the pool can change.
-- luacheck: push ignore 121 122
UnitGUID = function(unit) return "Player-1-" .. tostring(unit) end
GetGuildInfo = function() return "Guild" end
-- luacheck: pop
ns.plateGuildLevel = 1
do
	n = n + 1
	local frameA, frameB, plate = NewFrame(), NewFrame(), NewPlate()
	local a, b = "nameplate" .. (n * 2), "nameplate" .. (n * 2 + 1)
	Arrive(plate, frameA, a)
	ns.SetPlateGuild(plate, 1, 1)
	local line = ns.PlateLine2Text(plate)
	Leave(plate, a, true)
	Arrive(plate, frameB, b)
	ns.SetPlateGuild(plate, 1, 1)
	local again = ns.PlateLine2Text(plate)
	Check(line ~= nil and again == line and line:GetParent() == frameB,
		"guild line: on the plate's new unit frame (made on " .. tostring(line and "the old one" or "none")
		.. ", parent now " .. tostring(line and (line:GetParent() == frameB and "the new" or "another")) .. ")")
end

-- A plate removed a second time, its first frame now another plate's: that
-- frame left alone. (Our text kept the plate it was drawn for after its
-- removal hid it, so the plate's next removal found it again and let go of
-- the other plate's faded parts. The release review, 2026-11-30.)
do
	n = n + 1
	local frameF, frameG = NewFrame(), NewFrame()
	local plateP, plateB = NewPlate(), NewPlate()
	local a, b, c = "nameplate" .. (n * 2), "nameplate" .. (n * 2 + 1), "nameplate" .. (n * 2 + 2)
	Arrive(plateP, frameF, a)
	NameOnly(plateP)
	Leave(plateP, a, true)
	Arrive(plateB, frameF, b)
	Full(plateB)
	local touched = 0
	local LetGo = ns.platePartsKept.LetGo
	ns.platePartsKept.LetGo = function(frame, ...)
		if frame == frameF then touched = touched + 1 end
		return LetGo(frame, ...)
	end
	Arrive(plateP, frameG, c)
	Full(plateP)
	Leave(plateP, c, true)
	ns.platePartsKept.LetGo = LetGo
	Check(touched == 0, ("a plate's second removal leaves its first frame, now another's, alone (let go %d times)")
		:format(touched))
end

-- The removal finds the one text drawn for the plate by ns.plateTextOf, not
-- a walk of every text (2026-12-06): the same as the walk (ns.perfOld.textWalk)
-- in Forever's order; and with two texts claiming one plate (a frame moved
-- plates with no removal), the removal walks every text, hiding both.
do
	ns.perfOld = { textWalk = true }
	local d1, on1 = Case(false, true, true)
	ns.perfOld = nil
	local d2, on2 = Case(false, true, true)
	Check(d1 and d2 and not on1 and not on2 and on1 == on2,
		"by the plate's text index: the same as the walk of every text (nothing of ours on the next plate)")
	n = n + 1
	local frameF, frameG = NewFrame(), NewFrame()
	local plateP = NewPlate()
	local a = "nameplate" .. (n * 2)
	Arrive(plateP, frameF, a)
	NameOnly(plateP)
	Check(ns.plateTextOf[plateP] == frameF, "a text drawn: the plate's index names its frame")
	-- (Another frame on the same plate with no removal between: both texts claim it.)
	plateP.UnitFrame, frameG.unit = frameG, a
	frameG:SetParent(plateP)
	ns.plateTextDouble = nil
	wow.Fire("NAME_PLATE_UNIT_ADDED", a)
	NameOnly(plateP)
	local function Probe(frame) local probe = NewPlate() probe.UnitFrame = frame return probe end
	local fOn = OursOn(Probe(frameF))
	Check(ns.plateTextDouble == true or not fOn, "two texts claiming one plate: noted for the removal's walk")
	Leave(plateP, a, true)
	local hiddenF = not OursOn(Probe(frameF))
	local hiddenG = not OursOn(Probe(frameG))
	Check(hiddenF and hiddenG and ns.plateTextDouble == nil and ns.plateTextOf[plateP] == nil,
		("the removal after two claims: both texts hidden (%s, %s), the index and the note cleared"):format(
			tostring(hiddenF), tostring(hiddenG)))
end

for _, warning in ipairs(wow.warnings) do
	if warning:find("PlateParts") or warning:find("NAME_PLATE") then print("WARN " .. warning) end
end
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
