-- /cine debug nameprobe: how the game places and sizes names, for a better
-- name system of ours (a player's report, 2026-12-25: our names sit on the
-- NPC's face, lower the further off it is). Forever, CineMode off: the
-- game's own plates and names, none of ours. Ledger: Tools/tests/name-system.md.
-- A kit test (Dev/TestKit.lua). Steps:
--   1 place      you face a few friendly NPCs, no target, and click Ready
--   2 distance   does a plate's scale give the camera's distance to its unit?
--                nameplateMinScale 0.5 then 0.98, spread over the whole plate
--                range, read at six zooms, then while the camera glides
--   3 pin        which part of a plate stays put over the unit as its size,
--                style and padding change (marks: red top, yellow middle,
--                cyan bottom, magenta where our names' bottom sits today)
--   4 reference  one camera, three zooms: the marks, our candidate (the title
--                on the plate's bottom edge, the name on it) and the game's names
--   5 slug       text in the plate font's Slug mode at every 0.1 size, beside
--                the plain one (rule all.fontstring.scale-steps-by-font-size
--                was only ever tested plain): a grid, one screenshot
--   6 feel       the two growing and shrinking side by side: you pick
--   7 settings   every name and plate setting with its value and help
--   8 built      (2026-12-25, run 2) the placement as built, CineMode on: our
--                names at plate sizes 1, 3, 5 and Block, a cyan line on each
--                plate's bottom edge; zoom 3 and 15, titles alone, icons, your target
--   9 players    (the user, 2026-12-25: a city gives a lot of data) the same with
--                friendly players' names and guilds on; skipped with none near
-- Addons can't read where a plate is, so 3 and 4 are read off the
-- screenshots; 5's cells are logged as fontstep's are ("cell" lines).
-- Settings held by sets of ours (ns.CVarSet), let go at the end, on Stop or at
-- the next login; your zoom put back. Into CinematicDB.nameProbeTestLog.
-- Dev copy only.
local _, ns = ...

local Steps = ns.TestSteps
local ZOOMS = { 2, 3, 5, 8, 11, 15 }
local MIN_PLATES = 3

local function Set(label, values)
	return ns.CVarSet("Name probe: " .. label, "/cine debug nameprobe", { secure = true, values = values })
end
local BASE = Set("names and plates", { UnitNameNPC = "1", UnitNameFriendlySpecialNPCName = "1", UnitNameInteractiveNPC = "1",
	SoftTargetNameplateInteract = "0", SoftTargetNameplateFriend = "0", nameplateShowAll = "1",
	nameplateShowFriendlyNPCs = "1", nameplateMaxDistance = "60", nameplateShowOffscreen = "0", nameplateMinAlpha = "1",
	nameplateMaxAlpha = "1", nameplateMinScale = "1", nameplateMaxScale = "1", nameplateSelectedScale = "1",
	nameplateStackingTypes = "", nameplateSize = "3", nameplateStyle = "1", nameplateDebuffPadding = "0",
	nameplateOtherAtBase = "0" })
local PLATES_OFF = Set("friendly NPC plates off", { nameplateShowFriendlyNPCs = "0" })
local HALF = Set("scale by distance, 0.5", { nameplateMinScale = "0.5", nameplateMaxScaleDistance = "0",
	nameplateMinScaleDistance = "0" })
local TINY = Set("scale by distance, 0.98", { nameplateMinScale = "0.98", nameplateMaxScaleDistance = "0",
	nameplateMinScaleDistance = "0" })
-- (One thing changed at a time over BASE: size 3, style 1 (Thin), no padding.)
local LOOKS = {
	{ "size 3, Thin (the base)" },
	{ "size 1", Set("size 1", { nameplateSize = "1" }) },
	{ "size 5", Set("size 5", { nameplateSize = "5" }) },
	{ "Block style", Set("style 2", { nameplateStyle = "2" }) },
	{ "padding 30 (taller at the top only)", Set("padding 30", { nameplateDebuffPadding = "30" }) },
	{ "plates at the unit's base", Set("at base", { nameplateOtherAtBase = "1" }) },
}
local SETS = { BASE, PLATES_OFF, HALF, TINY }
for _, look in ipairs(LOOKS) do if look[2] then SETS[#SETS + 1] = look[2] end end

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function Ask(fn, ...)
	if not fn then return nil end
	local ok, value = pcall(fn, ...)
	if not ok then return nil end
	return Plain(value) -- (false stays false: UnitIsPlayer's "no" is an answer)
end
local function Num(value, digits)
	value = Steps.Num(value)
	return value and (("%." .. (digits or 2) .. "f"):format(value)) or "unreadable"
end

local function ZoomTo(r, yards)
	local zoom = ns.GAME_ZOOM or {}
	local out, into = zoom.CameraZoomOut or CameraZoomOut, zoom.CameraZoomIn or CameraZoomIn
	into(50)
	if yards > 0 then out(yards) end
	r:Sleep(1.2) -- (the camera glides ~0.5 s: rule forever.zoom.getcamerazoom-is-end)
end

-- Friendly NPCs' plates: { plate, unit, name }.
local function NPCPlates()
	local found = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and Ask(UnitIsPlayer, unit) == false and not Ask(UnitPlayerControlled, unit)
			and (Ask(UnitReaction, unit, "player") or 0) >= 4 then
			found[#found + 1] = { plate = plate, unit = unit, name = Ask(UnitName, unit) or "?" }
		end
	end
	return found
end
local function TitleOf(each)
	local ok, words = pcall(ns.DescribePlateTitle, each.plate, each.unit)
	return ok and type(words) == "string" and words:match("^title=(<.->)") or nil
end

Steps.DefineNeed("nameProbePlates", {
	ask = "Outdoors, face 3 or more friendly NPCs (one tall, one short, one with a title). No target (Escape).",
	read = function(_, info)
		info.plates, info.titled = 0, 0
		info.target, info.fight = UnitExists("target") and true or false, InCombatLockdown() and true or false
		for _, each in ipairs(NPCPlates()) do
			info.plates = info.plates + 1
			if TitleOf(each) then info.titled = info.titled + 1 end
		end
		return info.plates >= MIN_PLATES and info.titled > 0 and not info.target and not info.fight
	end,
	line = function(info)
		return ("%d friendly NPCs (need %d), %d with a title (need 1)%s%s"):format(info.plates or 0, MIN_PLATES,
			info.titled or 0, info.target and ", you have a TARGET" or "", info.fight and ", in a fight" or "")
	end,
})

-- Marks and candidate text --------------------------------------------------
-- (On a frame of ours on the plate itself, not its UnitFrame: that one is
-- faded for the shots, and the game swaps it.)
local marks = {}
local MARKS = { { "TOP", 1, 0.1, 0.1 }, { "CENTER", 1, 0.9, 0 }, { "BOTTOM", 0, 1, 1 } }
local PLATE_FONT = "Fonts\\FRIZQT__.TTF"

local function PxPerUnit(scale)
	local _, height = GetPhysicalScreenSize()
	return (scale or 1) * (Steps.Num(height) or 768) / 768
end

local function MarkOf(plate)
	local mark = marks[plate]
	if mark then return mark end
	mark = CreateFrame("Frame", nil, plate)
	mark:SetAllPoints(plate)
	mark:SetFrameStrata("HIGH")
	if mark.SetIgnoreParentAlpha then mark:SetIgnoreParentAlpha(true) end
	mark.lines = {}
	for i, spec in ipairs(MARKS) do
		local line = mark:CreateTexture(nil, "OVERLAY")
		line:SetSize(70, 2)
		line:SetPoint("CENTER", plate, spec[1], 0, 0)
		line:SetColorTexture(spec[2], spec[3], spec[4], 1)
		mark.lines[i] = line
	end
	mark.today = mark:CreateTexture(nil, "OVERLAY")
	mark.today:SetSize(40, 2)
	mark.today:SetColorTexture(1, 0, 1, 1)
	mark.name = mark:CreateFontString(nil, "OVERLAY")
	mark.title = mark:CreateFontString(nil, "OVERLAY")
	marks[plate] = mark
	return mark
end

-- show: "marks", "text" or nil (all hidden, the game's plates back).
local function Dress(r, show)
	for plate, mark in pairs(marks) do
		mark:Hide()
		if plate.UnitFrame then pcall(plate.UnitFrame.SetAlpha, plate.UnitFrame, 1) end
	end
	if not show then return 0 end
	local list, failed = NPCPlates(), nil
	for _, each in ipairs(list) do
		local ok, err = pcall(function()
			local mark, frame = MarkOf(each.plate), each.plate.UnitFrame
			local isMarks = show == "marks"
			for _, line in ipairs(mark.lines) do line:SetShown(isMarks) end
			mark.today:SetShown(isMarks and frame ~= nil and frame.name ~= nil)
			mark.name:SetShown(not isMarks)
			mark.title:SetShown(not isMarks)
			if isMarks and frame and frame.name then
				-- (PlateParts' Look at its Fixed zoom: 43 down at UI scale 0.64.)
				mark.today:ClearAllPoints()
				mark.today:SetPoint("CENTER", frame.name, "BOTTOM", 0, -43 * 0.64 / UIParent:GetEffectiveScale())
			end
			if not isMarks then
				-- (20 pixels high, as our names at UI scale 0.64 on 1440p.)
				local size = 20 / PxPerUnit(UIParent:GetEffectiveScale())
				local title = TitleOf(each)
				for _, text in ipairs({ mark.name, mark.title }) do
					text:SetFont(PLATE_FONT, size, "OUTLINE")
					text:SetTextColor(0.2, 1, 0.2)
					text:ClearAllPoints()
				end
				mark.title:SetText(title or "")
				mark.title:SetPoint("BOTTOM", each.plate, "BOTTOM", 0, 0)
				mark.name:SetText(each.name)
				if title then
					mark.name:SetPoint("BOTTOM", mark.title, "TOP", 0, 1)
				else
					mark.name:SetPoint("BOTTOM", each.plate, "BOTTOM", 0, 0)
				end
			end
			mark:Show()
			if frame then frame:SetAlpha(0) end
		end)
		if not ok then failed = err end
	end
	if failed then r:Log("dressing a plate failed: " .. tostring(failed)) end
	return failed and 0 or #list
end

local function PlateNames(list)
	local names = {}
	for _, each in ipairs(list) do names[#names + 1] = each.name .. (TitleOf(each) or "") end
	return table.concat(names, ", ")
end

-- Every step starts from the same settings, with plates to look at.
local function Start(r)
	if InCombatLockdown() then
		r:Skip("in a fight: plate settings can't change")
		return false
	end
	r:Keep("zoom", Steps.Num(Ask(GetCameraZoom)) or 8)
	ns.ApplyCVarSet(BASE, true)
	r:Sleep(1.5)
	return true
end
local function StartWithPlates(r)
	if not Start(r) then return false end
	if #NPCPlates() == 0 then
		r:Skip("no friendly NPC plate up")
		return false
	end
	if UnitExists("target") then r:Log("NOTE: you have a target; its plate never shrinks by distance") end
	return true
end

-- Slug grid -------------------------------------------------------------------
local TEXT, BASE_SIZE, SIZE_STEPS = "Stormwind City Guard", 12, 10
local CELL_W, CELL_H, GAP = 200, 26, 8
local WAYS = { "plain", "slugfont", "slugtext", "slugframe", "object" }
local grid, feel

local function SizedText(host, way, size)
	local text
	if way == "object" then
		text = host:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlate")
		text:SetTextHeight(BASE_SIZE)
	else
		text = host:CreateFontString(nil, "OVERLAY")
		text:SetFont(PLATE_FONT, (way == "slugtext" or way == "slugframe") and BASE_SIZE or size, way == "plain" and "" or "SLUG")
	end
	text:SetTextColor(1, 1, 1, 1)
	text:SetShadowOffset(0, 0)
	text:SetPoint("LEFT", host, "LEFT", 4, 0)
	text:SetText(TEXT)
	if way == "slugtext" and text.SetTextScale then text:SetTextScale(size / BASE_SIZE) end
	return text
end

local function MakeGrid(r)
	grid = grid or CreateFrame("Frame", nil, UIParent)
	grid:SetFrameStrata("FULLSCREEN_DIALOG")
	grid:SetScale(1 / UIParent:GetEffectiveScale())
	grid:SetSize(#WAYS * (CELL_W + GAP) + GAP, (SIZE_STEPS + 1) * (CELL_H + 4) + GAP)
	grid:SetPoint("CENTER")
	for _, child in ipairs({ grid:GetChildren() }) do child:Hide() end
	local _, physH = GetPhysicalScreenSize()
	local px, made = PxPerUnit(1), 0
	for column, way in ipairs(WAYS) do
		local reads = {}
		for step = 0, SIZE_STEPS do
			local size = BASE_SIZE + step / 10
			local cell = CreateFrame("Frame", nil, grid)
			cell:SetSize(CELL_W, CELL_H)
			cell:SetPoint("TOPLEFT", grid, "TOPLEFT", GAP + (column - 1) * (CELL_W + GAP), -GAP - step * (CELL_H + 4))
			local host = cell
			if way == "slugframe" or way == "object" then
				local scale = size / BASE_SIZE
				host = CreateFrame("Frame", nil, cell)
				host:SetScale(scale)
				host:SetSize(CELL_W / scale, CELL_H / scale)
				host:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
			end
			local ok, text = pcall(SizedText, host, way, size)
			if ok then
				made = made + 1
				local _, font, flags = text:GetFont()
				reads[#reads + 1] = ("%.1f:w%s f%s"):format(size, Num(text:GetStringWidth(), 3), Num(font, 3))
				if step == 0 then r:Log(("%s: GetFont size %s flags '%s'"):format(way, Num(font, 3), Steps.Show(flags))) end
				local s = cell:GetEffectiveScale()
				local left, top, right, bottom = cell:GetLeft(), cell:GetTop(), cell:GetRight(), cell:GetBottom()
				if left and top then
					r:Log(("cell %s %d %.1f px %.1f %.1f %.1f %.1f"):format(way, BASE_SIZE, size, left * s * px,
						physH - top * s * px, right * s * px, physH - bottom * s * px))
				end
			elseif step == 0 then
				r:Log(way .. " can't be made: " .. tostring(text))
			end
		end
		r:Log(("reads %s: %s"):format(way, table.concat(reads, " ")))
	end
	grid:Show()
	return made
end

-- Two names growing and shrinking as if walked up to: A plain, B Slug.
local function MakeFeel()
	if feel then feel:Show() return end
	feel = CreateFrame("Frame", nil, UIParent)
	feel:SetAllPoints(UIParent)
	feel.hosts = {}
	for i, letter in ipairs({ "A", "B" }) do
		local spot = CreateFrame("Frame", nil, feel)
		spot:SetSize(10, 10)
		spot:SetPoint("CENTER", UIParent, "CENTER", i == 1 and -260 or 260, 60)
		local label = spot:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
		label:SetPoint("BOTTOM", spot, "TOP", 0, 60)
		label:SetText(letter)
		local host = CreateFrame("Frame", nil, spot)
		host:SetSize(10, 10)
		host:SetPoint("CENTER", spot, "CENTER", 0, 0)
		for row, words in ipairs({ "Gothor Brumn", "<Armorer>" }) do
			local text = host:CreateFontString(nil, "OVERLAY")
			text:SetFont(PLATE_FONT, 16, i == 1 and "OUTLINE" or "OUTLINE, SLUG")
			text:SetTextColor(0.2, 1, 0.2)
			text:SetPoint("CENTER", host, "CENTER", 0, row == 1 and 9 or -9)
			text:SetText(words)
		end
		feel.hosts[i] = host
	end
	feel.time = 0
	feel:SetScript("OnUpdate", function(self, elapsed)
		-- (0.6 to 1.6 and back in 12 s: about the game's growth over a walk up.)
		self.time = self.time + elapsed
		local scale = 1.1 - 0.5 * math.cos(self.time * math.pi / 6)
		for _, host in ipairs(self.hosts) do host:SetScale(scale) end
	end)
end

-- Distance ----------------------------------------------------------------------
-- Every plate's own scale at each zoom: seen[guid][zoom] = scale.
local function Sweep(r, label)
	local seen = {}
	for _, zoom in ipairs(ZOOMS) do
		ZoomTo(r, zoom)
		-- (The first one read 9.26 of 2, still gliding, q9aa7.)
		for _ = 1, 30 do
			if math.abs((Steps.Num(Ask(GetCameraZoom)) or zoom) - zoom) < 0.1 then break end
			r:Sleep(0.1)
		end
		r:Log(("%s, zoom asked %d, read %s"):format(label, zoom, Num(Ask(GetCameraZoom))))
		for _, each in ipairs(NPCPlates()) do
			local guid = Ask(UnitGUID, each.unit)
			local scale = Steps.Num(Ask(each.plate.GetScale, each.plate))
			r:Log(("  %s [%s]: scale %s effective %s alpha %s, within 10 yd %s, 28 yd %s"):format(each.name,
				type(guid) == "string" and guid:sub(-6) or "?", Num(scale, 5),
				Num(Ask(each.plate.GetEffectiveScale, each.plate), 5), Num(Ask(each.plate.GetAlpha, each.plate)),
				tostring(Ask(CheckInteractDistance, each.unit, 3)), tostring(Ask(CheckInteractDistance, each.unit, 4))))
			if type(guid) == "string" and scale then
				seen[guid] = seen[guid] or { name = each.name }
				-- (A plate's own scale has the UI scale in it: 0.64 is "not shrunk".)
				seen[guid][zoom] = scale / UIParent:GetEffectiveScale()
			end
		end
	end
	return seen
end

local function Distance(r)
	if not StartWithPlates(r) then return end
	r:Prompt("Hands off, stand still: zooming in and out.", nil, 28, nil, true)
	ns.ApplyCVarSet(HALF, true)
	r:Sleep(1)
	r:Log(("settings: min scale %s, max scale distance %s, min scale distance %s, max distance %s"):format(
		tostring(GetCVar("nameplateMinScale")), tostring(GetCVar("nameplateMaxScaleDistance")),
		tostring(GetCVar("nameplateMinScaleDistance")), tostring(GetCVar("nameplateMaxDistance"))))
	local half = Sweep(r, "min 0.5")
	-- The camera gliding out: does the scale follow it frame by frame?
	ZoomTo(r, 3)
	local first = NPCPlates()[1]
	if first then
		local trace, from = {}, GetTime();
		((ns.GAME_ZOOM or {}).CameraZoomOut or CameraZoomOut)(12)
		for _ = 1, 24 do
			trace[#trace + 1] = ("%.2f:%s"):format(GetTime() - from, Num(Ask(first.plate.GetScale, first.plate), 4))
			r:Sleep(0.05)
		end
		r:Log(("glide 3 to 15, %s: %s"):format(first.name, table.concat(trace, " ")))
	end
	ns.ApplyCVarSet(HALF, false)
	ns.ApplyCVarSet(TINY, true)
	r:Sleep(1)
	local tiny = Sweep(r, "min 0.98")
	ns.ApplyCVarSet(TINY, false)
	-- (Followed: smaller at every zoom further out. Agree: how far down from 1
	-- to the smallest, 0.5's and 0.98's: the same distance read twice.)
	local units, followed, pairsRead, worst = 0, 0, 0, 0
	for guid, reads in pairs(half) do
		local near, far = reads[ZOOMS[1]], reads[ZOOMS[#ZOOMS]]
		if near and far then
			units = units + 1
			local falls, last = true, nil
			for _, zoom in ipairs(ZOOMS) do
				if reads[zoom] then
					-- (At the smallest already, past ~46 yards: it can't fall further.)
					if last and reads[zoom] >= last and reads[zoom] > 0.501 then falls = false end
					last = reads[zoom]
				end
			end
			if falls then followed = followed + 1 end
		end
		for _, zoom in ipairs(ZOOMS) do
			local small = tiny[guid] and tiny[guid][zoom]
			if reads[zoom] and small then
				pairsRead = pairsRead + 1
				worst = math.max(worst, math.abs((1 - reads[zoom]) / 0.5 - (1 - small) / 0.02))
			end
		end
	end
	r:Verdict(units > 0 and followed == units,
		("a plate's scale falls at every zoom further out: %d of %d NPCs"):format(followed, units))
	r:Verdict(pairsRead > 0 and worst < 0.02,
		("0.98 reads the same distance as 0.5: %d pairs, worst %.4f of the range (%.1f of 60 yd)"):format(pairsRead,
			worst, worst * 60))
	-- What it would cost: one read a plate.
	if first and debugprofilestop then
		local began = debugprofilestop()
		for _ = 1, 1000 do first.plate:GetScale() end
		r:Log(("cost: 1000 GetScale reads %.3f ms"):format(debugprofilestop() - began))
	end
end

local function Pin(r)
	if not StartWithPlates(r) then return end
	r:Prompt("Hands off, stand still: marks on the plates, six looks.", nil, 32, nil, true)
	ZoomTo(r, 5)
	local sizes, dressed = {}, 0
	for i, look in ipairs(LOOKS) do
		if look[2] then ns.ApplyCVarSet(look[2], true) end
		r:Sleep(1)
		local count = Dress(r, "marks")
		if count > 0 then dressed = dressed + 1 end
		local ok, width, height = pcall(C_NamePlate.GetNamePlateSize)
		sizes[i] = ok and Num(height, 1) or "error"
		r:Log(("%s: plate %s x %s; size %s style %s padding %s at base %s; %d marked: %s"):format(look[1],
			ok and Num(width, 1) or "error", sizes[i], tostring(GetCVar("nameplateSize")), tostring(GetCVar("nameplateStyle")),
			tostring(GetCVar("nameplateDebuffPadding")), tostring(GetCVar("nameplateOtherAtBase")), count,
			PlateNames(NPCPlates())))
		r:Shot("pin " .. look[1])
		Dress(r, nil)
		if look[2] then ns.ApplyCVarSet(look[2], false) end
	end
	r:Verdict(dressed == #LOOKS, ("marks drawn in %d of %d looks"):format(dressed, #LOOKS))
	r:Verdict(sizes[1] ~= sizes[2] and sizes[1] ~= sizes[3] and sizes[1] ~= sizes[5],
		("the plate's height changed with size and padding: %s"):format(table.concat(sizes, ", ")))
end

local function Reference(r)
	if not StartWithPlates(r) then return end
	r:Prompt("Hands off, stand still: our candidate and the game's names, three zooms.", nil, 45, nil, true)
	local pairsShot = 0
	for _, zoom in ipairs({ 3, 8, 15 }) do
		ZoomTo(r, zoom)
		local marked = Dress(r, "marks")
		r:Log(("zoom %d (read %s): %s"):format(zoom, Num(Ask(GetCameraZoom)), PlateNames(NPCPlates())))
		r:Shot(("zoom %d marks"):format(zoom))
		local texts = Dress(r, "text")
		r:Shot(("zoom %d candidate"):format(zoom))
		Dress(r, nil)
		ns.ApplyCVarSet(PLATES_OFF, true)
		r:Sleep(1.5)
		local left = #NPCPlates()
		r:Shot(("zoom %d the game's names"):format(zoom))
		r:Log(("zoom %d: %d marked, %d with our text, %d plates left for the game's names"):format(zoom, marked, texts, left))
		if marked > 0 and texts > 0 and left == 0 then pairsShot = pairsShot + 1 end
		ns.ApplyCVarSet(PLATES_OFF, false)
		r:Sleep(1.5)
	end
	r:Verdict(pairsShot == 3, ("%d of 3 zooms shot as marks, candidate and the game's names"):format(pairsShot))
end

-- The built placement ----------------------------------------------------------
-- Our real names in CineMode: the lowest line on the plate's bottom edge at any
-- plate size and style (its cyan line is that edge), the name over its title.
local BUILT = { { "size 3, Thin", Set("built, size 3 Thin", { nameplateSize = "3", nameplateStyle = "1" }) },
	{ "size 1, Thin", Set("built, size 1 Thin", { nameplateSize = "1", nameplateStyle = "1" }) },
	{ "size 1, Block", Set("built, size 1 Block", { nameplateSize = "1", nameplateStyle = "2" }) },
	{ "size 5, Thin", Set("built, size 5 Thin", { nameplateSize = "5", nameplateStyle = "1" }) } }
for _, look in ipairs(BUILT) do SETS[#SETS + 1] = look[2] end

-- Friendly players' plates, yours left out. (No names kept: they're other people's.)
local function PlayerPlates()
	local found = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and Ask(UnitIsPlayer, unit) and Ask(UnitIsUnit, unit, "player") ~= true
			and (Ask(UnitReaction, unit, "player") or 0) >= 5 then
			found[#found + 1] = { plate = plate, unit = unit, name = "player " .. unit }
		end
	end
	return found
end

local function Edges(on, list)
	for _, mark in pairs(marks) do mark:Hide() end
	if not on then return end
	for _, each in ipairs(list or NPCPlates()) do
		local mark = MarkOf(each.plate)
		for i, line in ipairs(mark.lines) do line:SetShown(i == 3) end
		mark.today:Hide()
		mark.name:Hide()
		mark.title:Hide()
		mark:Show()
	end
end

-- Every NPC name of ours: how it's lifted. Wrong: a title drawn under it and no
-- lift, a lift with no title, or a height of its own (the usual is 0).
local function Built(r, label, list)
	local drawn, titled, wrong = 0, 0, 0
	for _, each in ipairs(list or NPCPlates()) do
		local text, line = ns.PlateNameText(each.plate), ns.PlateLine2Text(each.plate)
		if text then
			drawn = drawn + 1
			local lift, icon = text.rise or 0, line and line.iconFront ~= nil
			if line then titled = titled + 1 end
			local under = line ~= nil and not icon -- (an icon in front lifts nothing)
			local ok = text.y == 0 and under == (lift > 0)
			if not ok then wrong = wrong + 1 end
			r:Log(("  %s %s: height %s, lifted %s, name %s px, line under it %s%s"):format(label, each.name, tostring(text.y),
				tostring(lift), tostring(text.px), line and "yes" or "no", ok and "" or " WRONG"))
		end
	end
	return drawn, titled, wrong
end

local function Refreshed(r)
	if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshAllPlates then ns.RefreshAllPlates() end
	r:Sleep(1.2)
end

-- Every row a name near you can go by, on for the run whatever yours say. (q0188, a city: the five NPCs near
-- were no service NPCs, the friendly NPCs row was off there, and the step waited for names that never came.
-- Tools/offline/nameproberows.lua proves these bring each kind up.)
ns.nameProbeRows = { handleNames = true, handlePlates = true, plateNameStyle = true, nameTheme = "game",
	nameServiceShow = "name", nameServiceIcons = false,
	followFriendlyNPCNames = false, followFriendlyNames = false, followFriendlyPlates = false, followFriendlyNPCs = false,
	plateNameCloseY = ns.DEFAULTS.plateNameCloseY, plateNameFarY = ns.DEFAULTS.plateNameFarY }
for _, row in ipairs({ "AllNames", "ServiceNPCs", "FriendlyNPCs", "YourTarget", "Friends", "Guild" }) do
	ns.nameProbeRows["nameAlways" .. row] = true
end
for _, tab in ipairs({ "NamesPlayers", "NamesService", "NamesExtras", "NamesTarget" }) do
	ns.nameProbeRows["tabOn:Nameplates:" .. tab] = true
end
-- (No bars on them: with its bar up a plate has the game's own name.)
for _, row in ipairs({ "FriendlyNPCs", "ServiceNPCs", "Friends", "YourTarget" }) do
	for _, prefix in ipairs({ "plateAlways", "plateCombat", "plateCinematic", "plateGroup", "plateInCities", "plateTargetFriendly" }) do
		if ns.DEFAULTS[prefix .. row] ~= nil then ns.nameProbeRows[prefix .. row] = false end
	end
end

local PLAYERS_ON = Set("friendly players' plates", { nameplateShowFriends = "1", nameplateShowFriendlyPlayers = "1" })
SETS[#SETS + 1] = PLAYERS_ON

-- Everything on for a step, CineMode too: nothing for you to set.
local function Ready(r, players)
	if InCombatLockdown() then
		r:Skip("in a fight: plate settings can't change")
		return false
	end
	r:Keep("zoom", Steps.Num(Ask(GetCameraZoom)) or 8)
	for key, value in pairs(ns.nameProbeRows) do r:Set(key, value) end
	r:Set("frameRules", {})
	ns.ApplyCVarSet(BASE, false) -- (CineMode's own plate settings, not the probe's)
	if not Steps.Cine(r, true) then return false end
	if players then ns.ApplyCVarSet(PLAYERS_ON, true) end
	Refreshed(r)
	return true
end

-- Up to 12 s for enough names of a list; never an ask. Too few: what each plate said, in the log.
local function Names(r, List, want)
	local till = GetTime() + 12
	local drawn, lines
	repeat
		drawn, lines = 0, 0
		for _, each in ipairs(List()) do
			if ns.PlateNameText(each.plate) then drawn = drawn + 1 end
			if ns.PlateLine2Text(each.plate) then lines = lines + 1 end
		end
		if drawn >= want and lines > 0 then break end
		r:Sleep(0.5)
	until GetTime() >= till
	local list = List()
	r:Log(("%d plates near, %d with our name, %d with a line under it"):format(#list, drawn, lines))
	if drawn < want then
		for _, each in ipairs(list) do
			local frame = each.plate.UnitFrame
			r:Log(("  %s: our name %s, row %s, level %s, the game's name %s, %s"):format(each.name,
				ns.PlateNameText(each.plate) and "up" or "NOT UP", tostring(frame and Ask(ns.NameRowOf, frame, each.unit)),
				Num(Ask(ns.PlateNameLevel, each.unit, each.plate)), frame and frame.name and "there" or "missing",
				tostring(Ask(ns.DescribePlateTitle, each.plate, each.unit))))
		end
	end
	return drawn, lines
end

-- The one thing you do: click an NPC with a title. The rest goes on from there.
Steps.DefineNeed("nameProbeTarget", {
	ask = "Click a friendly NPC with a title (a vendor, a captain...), then hands off till it's done.",
	read = function(_, info)
		info.has, info.title = UnitExists("target") and true or false, nil
		local plate = info.has and C_NamePlate.GetNamePlateForUnit("target")
		if plate and Ask(UnitIsPlayer, "target") == false and (Ask(UnitReaction, "target", "player") or 0) >= 4 then
			info.title = TitleOf({ plate = plate, unit = "target" })
		end
		return info.title ~= nil
	end,
	line = function(info)
		return info.title and ("your target: " .. info.title) or info.has and "your target has no title: pick another"
			or "no target yet"
	end,
})

local function BuiltLooks(r)
	if not Ready(r) then return end
	local clicked = Steps.Need(r, "nameProbeTarget")
	r:Prompt("Hands off, stand still: the new names, NPCs then players. About a minute and a half.", nil, 50, nil, true)
	ZoomTo(r, 5)
	local up = Names(r, NPCPlates, MIN_PLATES)
	if up == 0 then return r:Fail("no name of ours on any NPC near: the lines above say why") end
	local seen, titles, bad = 0, 0, 0
	local function Look(label, edges)
		local drawn, titled, wrong = Built(r, label)
		Edges(edges)
		r:Shot("built " .. label)
		Edges(false)
		if drawn > 0 then seen = seen + 1 end
		titles, bad = titles + titled, bad + wrong
	end
	for _, look in ipairs(BUILT) do
		ns.ApplyCVarSet(look[2], true)
		r:Sleep(1.2)
		Look(look[1], true)
		if look ~= BUILT[2] then ns.ApplyCVarSet(look[2], false) end
	end
	-- (The game's own plate size from here on: what a new player has.)
	ns.ApplyCVarSet(BUILT[2][2], true)
	local plate = clicked and C_NamePlate.GetNamePlateForUnit("target")
	local text = plate and ns.PlateNameText(plate)
	if clicked then
		r:Verdict(text ~= nil and (text.rise or 0) > 0, "your target: our name over its title")
	end
	ZoomTo(r, 15)
	Look("size 1, zoom 15", false)
	ZoomTo(r, 3)
	Look("size 1, zoom 3", false)
	ZoomTo(r, 5)
	r:Set("nameServiceShow", "title")
	Refreshed(r)
	Edges(true)
	r:Shot("built titles alone")
	Edges(false)
	r:Set("nameServiceShow", "name")
	r:Set("nameServiceIcons", true)
	Refreshed(r)
	Look("icons", true)
	r:Set("nameServiceIcons", false)
	r:Verdict(seen == 7, ("our names drawn in %d of 7 looks"):format(seen))
	r:Verdict(titles > 0 and bad == 0, ("%d names over a title or icon, %d wrongly placed"):format(titles, bad))
	ns.ApplyCVarSet(BUILT[2][2], false)
end

-- The same for friendly players, a guild under each that has one. Skips by itself with none near.
local function PlayerLooks(r)
	if not Ready(r, true) then return end
	r:Prompt("Hands off, stand still: friendly players' names and guilds.", nil, 30, nil, true)
	ZoomTo(r, 5)
	local up = Names(r, PlayerPlates, MIN_PLATES)
	if #PlayerPlates() == 0 then return r:Skip("no friendly player near") end
	if up == 0 then return r:Fail("no name of ours on any player near: the lines above say why") end
	r:Sleep(1.5) -- (the guilds' fade in: each lifts its name as it comes)
	local names, guilds, bad, looks = 0, 0, 0, 0
	local function Look(label, edges)
		local list = PlayerPlates()
		local drawn, guilded, wrong = Built(r, "players " .. label, list)
		Edges(edges, list)
		r:Shot("players " .. label)
		Edges(false)
		if drawn > 0 then looks = looks + 1 end
		names, guilds, bad = names + drawn, guilds + guilded, bad + wrong
	end
	for _, look in ipairs(BUILT) do
		ns.ApplyCVarSet(look[2], true)
		r:Sleep(1.2)
		Look(look[1], true)
		ns.ApplyCVarSet(look[2], false)
	end
	ns.ApplyCVarSet(BUILT[2][2], true)
	ZoomTo(r, 15)
	Look("size 1, zoom 15", false)
	ns.ApplyCVarSet(BUILT[2][2], false)
	r:Verdict(looks == 5, ("friendly players' names drawn in %d of 5 looks"):format(looks))
	r:Verdict(guilds > 0 and bad == 0, ("%d player names read, %d over a guild, %d wrongly placed"):format(names, guilds, bad))
end

-- (However a step ends, short or whole: CineMode off again and the sets let go.)
local function AllOff(r)
	Edges(false)
	for i = #SETS, 1, -1 do ns.ApplyCVarSet(SETS[i], false) end
	if ns.IsCineModeOn() then Steps.Cine(r, false) end
end

ns.TestKit.Define({
	name = "nameprobe",
	key = "nameProbeTest",
	title = "Name probe",
	about = "how the game places and sizes names: plate scale as distance, where plates are pinned, Slug text",
	needs = "A city, outdoors, by a friendly NPC with a title, out of a fight",
	gamepad = false,
	cvars = { "cameraFov", "nameplateSize", "nameplateStyle", "nameplateMinScale", "nameplateMaxDistance",
		"nameplateStackingTypes", "UnitNameNPC" },
	context = function()
		local width, height = GetPhysicalScreenSize()
		return ("screen %sx%s px, UI scale %s, zoom %s"):format(Num(width, 0), Num(height, 0),
			Num(UIParent:GetEffectiveScale(), 3), Num(Ask(GetCameraZoom)))
	end,
	putBack = function(extra)
		for plate, mark in pairs(marks) do
			mark:Hide()
			if plate.UnitFrame then pcall(plate.UnitFrame.SetAlpha, plate.UnitFrame, 1) end
		end
		if grid then grid:Hide() end
		if feel then feel:Hide() end
		for i = #SETS, 1, -1 do ns.ApplyCVarSet(SETS[i], false) end
		local zoom = Steps.Num(extra and extra.zoom)
		if zoom then
			local game = ns.GAME_ZOOM or {};
			(game.CameraZoomIn or CameraZoomIn)(50);
			(game.CameraZoomOut or CameraZoomOut)(zoom)
		end
		return "plate and name settings let go, zoom back"
	end,
	steps = {
		{ key = "place", title = "face a few friendly NPCs",
			proven = "q0188 2026-12-25: only the measuring steps need it", run = function(r)
			if not Start(r) then return end
			r:WaitFor("Outdoors, stand still and face 3 or more friendly NPCs: one tall, one short, one with a title. "
				.. "No target. Then click Ready.", { buttons = { "Ready" } })
			if not Steps.Need(r, "nameProbePlates") then return r:Abort("no NPCs to look at") end
			r:Pass("ready: " .. PlateNames(NPCPlates()))
		end },
		{ key = "distance", title = "a plate's scale as its distance", handsOff = true, seconds = 28, run = Distance,
			proven = "q9aa7 2026-12-25: read off its log, within 0.02 yd; the design needs no distance" },
		{ key = "pin", title = "which part of a plate stays put", handsOff = true, seconds = 32, run = Pin,
			proven = "q9aa7 2026-12-25: the bottom edge, to the pixel, 9 NPCs in 6 looks" },
		{ key = "reference", title = "the game's names beside our candidate", handsOff = true, seconds = 45, run = Reference,
			proven = "q9aa7 2026-12-25: the game's names stand on the plate's bottom edge at zoom 3, 8 and 15" },
		{ key = "slug", title = "Slug text at every 0.1 size", handsOff = true, seconds = 4,
			proven = "q9aa7 2026-12-25: Slug steps at whole pixels like plain text", run = function(r)
			local made = MakeGrid(r)
			r:Shot("the slug grid", { behind = grid, pad = 4, color = { 0, 0, 0, 1 } })
			grid:Hide()
			r:Verdict(made == #WAYS * (SIZE_STEPS + 1), ("%d of %d cells drawn; smooth or not is read off the shot"):format(made,
				#WAYS * (SIZE_STEPS + 1)))
		end },
		{ key = "feel", title = "A or B: which grows more smoothly",
			proven = "q9aa7 2026-12-25: neither; the user wants no growing names", run = function(r)
			MakeFeel()
			local _, answer = r:WaitFor("Watch A and B grow and shrink. Which looks smoother?",
				{ buttons = { "A", "B", "The same", "Neither is good" } })
			feel:Hide()
			r:Log("ANSWER feel: " .. tostring(answer) .. " (A is plain text, B is Slug)")
			r:Pass("you picked: " .. tostring(answer))
		end },
		{ key = "settings", title = "every name and plate setting", handsOff = true, seconds = 2,
			proven = "q9aa7 2026-12-25: listed", run = function(r)
			local all = ConsoleGetAllCommands and Ask(ConsoleGetAllCommands)
			local lines = {}
			for _, info in ipairs(type(all) == "table" and all or {}) do
				local name = type(info) == "table" and info.command
				local lower = type(name) == "string" and name:lower() or ""
				if lower:find("nameplate") or lower:find("unitname") or lower:find("worldtext") or lower:find("overhead") then
					lines[#lines + 1] = ("%s = %s (default %s) %s"):format(name, tostring(Ask(GetCVar, name)),
						tostring(Ask(GetCVarDefault, name)), tostring(info.help or ""))
				end
			end
			table.sort(lines)
			for _, line in ipairs(lines) do r:Log(line) end
			r:Verdict(#lines > 0, ("%d name and plate settings listed"):format(#lines))
		end },
		{ key = "built", title = "our new names on NPCs (click one, then hands off)", seconds = 60, run = function(r)
			BuiltLooks(r)
			AllOff(r)
		end },
		{ key = "players", title = "friendly players' names and guilds", handsOff = true,
			proven = "q0cea 2026-12-25: 180 names in 5 looks, a guild under 141, none wrong", seconds = 35, run = function(r)
			PlayerLooks(r)
			AllOff(r)
		end },
	},
})
