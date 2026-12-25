-- The dev copy's Name Sizing page (the Dev hub; WoW Forever only): how a name over a
-- head is sized, stage by stage, for a plate you pick (your target, what the mouse is
-- on, or any plate up), live. Every number comes from the real code:
-- ns.PlateNameSolve (a trace of each stage after Look), ns.PlateNameSizeAt (Look, with
-- the what-if inputs), plus what the text really drew at. No formula is copied here
-- (Tools/offline/namesizing.lua checks it). Plan: Tools/name-sizing-dev-page-plan.md,
-- mock: Tools/name-sizing-dev-page-mock.html. Only in CinematicDev.toc.
-- Cost: closed, nothing runs. Open: one Solve and a few reads every TICK seconds; text
-- is set only when a number changed; the curve only when its inputs changed.
local _, ns = ...

local TICK = 0.1
local ZOOM_MAX = 20 -- (the plot's range: this client's camera stops at 15, q471e)
local GOLD, GREY, RED, BLUE = "|cffffd24a", "|cff999999", "|cffff6050", "|cff6aa8e0"

local function N(value, digits)
	if type(value) ~= "number" then return "-" end
	local text = ("%." .. (digits or 3) .. "f"):format(value)
	if text:find(".", 1, true) then text = text:gsub("0+$", ""):gsub("%.$", "") end -- (20 stays 20, not 2)
	return text
end

-- The stages as rows from a trace, in the order the code does them. text: the name
-- (its row, measures); trace: ns.PlateNameSolve's. Returns the rows (made in `rows`
-- if given), each { name, ["in"], out, why, held }, and rows.size, rows.y, rows.px
-- (what the code would set). Pure: nothing is written to the text.
function ns.NameSizingRows(text, smooth, what, rows)
	local reach = ns.PLATE_NAME_REACH
	rows = rows or {}
	local trace = rows.trace or {}
	local size, y, px = ns.PlateNameSolve(text, smooth, trace, what)
	local n = 0
	local function Row(name, inn, out, why, held)
		n = n + 1
		local row = rows[n] or {}
		rows[n] = row
		row.name, row["in"], row.out, row.why, row.held = name, inn, out, why, held and true or false
	end
	local sizeBy = what and what.sizeBy or ns.db.plateNameSizeBy
	if trace.flat then
		-- (Flat pixels: the perspective rows below are Fixed's, used only before the first pixel measure.)
		Row("Exact pixels", ("20 px x row Size %s = %s px"):format(N(text.rowMul, 2), N(trace.flatPx, 0)),
			("size %s of the font"):format(N(trace.sizeLook and trace.pxPer and trace.flatPx / trace.pxPer)),
			"Names are Exact pixels: zoom, UI scale, distance, Min and Max do not change it; the rows below up to Min px are not used", true)
	else
	Row("Camera and unit", ("zoom %s%s, unit %d yd"):format(N(what and what.zoom or trace.zoomUsed, 1),
		sizeBy == "fixed" and (" (Fixed: " .. reach.FIXED_ZOOM .. ")") or "", 8),
		("camera %s, far %s"):format(N(trace.camera, 1), N(trace.far, 1)),
		sizeBy == "fixed" and "Size by Fixed pins the zoom" or "Size by Zoom uses the live zoom")
	end
	Row("Perspective t", "1/camera - 1/far", "t " .. N(trace.t), trace.t and trace.t >= 1 and "at the close point" or "between Far and Close",
		trace.t and trace.t >= 1)
	Row("Close/Far points", "Far to Close", ("size %s, raise %s"):format(N(trace.s0), N(trace.y0, 1)), "")
	Row("UI scale", ("UI %s, x %s"):format(N(trace.ui, 2), N(trace.ui and reach.REF_SCALE / trace.ui)),
		("size %s, raise %s"):format(N(trace.s1), N(trace.y1, 1)), ("same on screen at any UI scale (%s)"):format(N(reach.REF_SCALE, 2)))
	local floored = trace.s1 and trace.s1 < reach.FLOOR
	local capped = trace.s1 and trace.s1 > 3
	Row("Floor and cap", ("size %s"):format(N(trace.s1)), ("size %s, raise %s"):format(N(trace.s2), N(trace.y)),
		floored and ("HELD AT THE FLOOR " .. reach.FLOOR) or capped and "held at the cap 3" or "not held", floored or capped)
	Row("4% steps", smooth and "smooth" or "steps", ("size %s"):format(N(trace.s3)), smooth and "skipped (Forever default)" or "rounded to 4%")
	Row("Rounded", "3 decimals", ("size %s"):format(N(trace.size)), "what Look gives")
	Row("Far step", trace.farOut and ("past 28 yd, x " .. N(trace.farStep, 2)) or "within 28 yd",
		("size %s"):format(N(trace.sizeFar)), trace.farOut and "a step smaller (own floor)" or "no step", trace.farOut)
	Row("Plate scale floor", ("ratio %s"):format(N(trace.ratio, 2)), ("size %s"):format(N(trace.sizeRatio)),
		"the plate's scale against the UI's, never under the floor on screen", trace.ratio and trace.sizeRatio ~= trace.sizeFar)
	Row("Max px", ("%s px, %s px per 1"):format(N(trace.maxPx, 0), N(trace.pxPer, 2)), ("size %s"):format(N(trace.sizeMax)),
		trace.maxHeld and "HELD AT MAX" or "not held", trace.maxHeld)
	Row("Min px", ("%s px"):format(N(trace.minPx, 0)), ("size %s"):format(N(trace.sizeMin)), trace.minHeld and "HELD AT MIN" or "not held",
		trace.minHeld)
	local pxWhy = "no measure yet: no pixel steps"
	if trace.pxRaw then
		pxWhy = trace.pxDropped and "measure off by over 25%: size as it is" or trace.pxKept
			and ("kept: within " .. N(0.5 + reach.PIXEL_HOLD, 2) .. " px of the held height") or "a new whole pixel"
	end
	Row("Whole pixel and hold", ("%s px raw, held %s"):format(N(trace.pxRaw, 2), N(trace.pxBefore, 0)),
		("%s px, size %s"):format(N(px, 0), N(size)), pxWhy, trace.pxKept)
	Row("Row Size", ("row %s"):format(tostring(text.nameRow or "?")), ("x %s"):format(N(text.rowMul, 2)),
		"in the pixel numbers above (DrawName)", text.rowMul and math.abs(text.rowMul - 1) > 0.01)
	rows.size, rows.y, rows.px, rows.trace = size, y, px, trace
	rows.n = n
	for i = n + 1, #rows do rows[i] = nil end
	return rows
end

-- The pixel height a text really draws at now (its font's height x its effective scale
-- x the screen's, as ns.PlateNamePxPer measures), or nil.
local function Measured(text)
	if not text.GetFont then return nil end
	local okF, _, height = pcall(text.GetFont, text)
	local okS, scale = pcall(text.GetEffectiveScale, text)
	local _, screenHigh = GetPhysicalScreenSize()
	if okF and okS and type(height) == "number" and type(scale) == "number" and screenHigh
		and not (issecretvalue and (issecretvalue(height) or issecretvalue(scale))) then
		return height * scale * screenHigh / 768
	end
	return nil
end

function ns.CreateNameSizingPage(kit)
	local canvas, content = kit.CreateScrollPage(true)
	local title = kit.Label(content, "GameFontNormalLarge", "Name Sizing")
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, "How a name over a head is sized on WoW Forever, stage by stage, for the plate "
		.. "you pick. HOW TO USE: with CineMode on and a name showing over a head, this picks one by itself (your target, else "
		.. "what the mouse is on, else any name up). Read the table top to bottom: each row is one step the code does, In is "
		.. "what went in, Out what came out; a gold row is one that held the size. The last row is the pixels you see. Next "
		.. "plate steps through the names up. Freeze keeps the Out column, so you can zoom or move and see which row changed. "
		.. "What if tries other zoom, UI scale, Size by or Far without changing the game. Nothing here changes a setting.")
	local function MakeBody()
		local mode, listIndex, list = "auto", 1, {}
		local what -- (the what-if inputs, nil: off)
		local frozen, rowCells = nil, {}
		local rows = {}
		local lastKey, plateName = nil, ""
		local tickTrace = {}

		local function Button(label, width, x, y, onClick)
			local button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
			button:SetSize(width, 22)
			button:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", x, y)
			button:SetText(label)
			button:SetScript("OnClick", onClick)
			return button
		end
		local function Box(label, width, x, y, value, onChange)
			local caption = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			caption:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", x, y)
			caption:SetText(label)
			local box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
			box:SetSize(width, 20)
			box:SetPoint("LEFT", caption, "RIGHT", 8, 0)
			box:SetAutoFocus(false)
			box:SetText(value)
			box:SetScript("OnEnterPressed", function(self) self:ClearFocus() onChange(self:GetText()) end)
			box:SetScript("OnEditFocusLost", function(self) onChange(self:GetText()) end)
			return box
		end

		local picked = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		picked:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
		picked:SetJustifyH("LEFT")
		local function Pick(newMode) mode = newMode lastKey = nil end
		Button("Auto", 50, 344, -34, function() Pick("auto") end)
		Button("Target", 70, 0, -34, function() Pick("target") end)
		Button("Mouseover", 90, 76, -34, function() Pick("mouseover") end)
		Button("Prev plate", 80, 172, -34, function()
			wipe(list)
			ns.PlateNameEach(function(plate) list[#list + 1] = plate end)
			listIndex = (#list > 0) and ((listIndex - 2) % #list + 1) or 1
			Pick("list")
		end)
		Button("Next plate", 80, 258, -34, function()
			wipe(list)
			ns.PlateNameEach(function(plate) list[#list + 1] = plate end)
			listIndex = (#list > 0) and (listIndex % #list + 1) or 1
			Pick("list")
		end)

		-- What if: the same code, other inputs. Nothing in the game is changed.
		local whatInputs = { zoom = nil, ui = nil, sizeBy = nil, out = nil }
		local function Num(text) local v = tonumber(text) if v and v == v then return v end end
		Box("What if zoom", 40, 0, -66, "", function(text) whatInputs.zoom = Num(text) lastKey = nil end)
		Box("UI scale", 40, 150, -66, "", function(text) whatInputs.ui = Num(text) lastKey = nil end)
		Button("Size by: game's", 110, 290, -62, function(self)
			local order = { [false] = "fixed", fixed = "zoom", zoom = "flat", flat = false }
			whatInputs.sizeBy = order[whatInputs.sizeBy or false]
			self:SetText("Size by: " .. (whatInputs.sizeBy or "game's"))
			lastKey = nil
		end)
		Button("Far: game's", 90, 406, -62, function(self)
			-- (the game's -> past 28 yd -> within 28 yd -> the game's)
			if whatInputs.out == nil then whatInputs.out = true
			elseif whatInputs.out == true then whatInputs.out = false
			else whatInputs.out = nil end
			self:SetText("Far: " .. (whatInputs.out == nil and "game's" or whatInputs.out and "past 28" or "within 28"))
			lastKey = nil
		end)

		-- The answer first, in words: what this name is, right now.
		local big = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		big:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -96)
		big:SetJustifyH("LEFT")
		big:SetWidth(700)
		local state = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		state:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -126)
		state:SetJustifyH("LEFT")
		state:SetWidth(700)

		-- The waterfall: a line a stage.
		local COLS = { { "#", 0, 16 }, { "Stage", 18, 118 }, { "In", 138, 150 }, { "Out (blue: frozen)", 290, 150 }, { "Why", 442, 270 } }
		local top = -166
		local ROW_H = 17
		local function Cell(parent, col, y, font)
			local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
			fs:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", COLS[col][2], y)
			fs:SetWidth(COLS[col][3])
			fs:SetJustifyH("LEFT")
			fs:SetWordWrap(false)
			return fs
		end
		for c, col in ipairs(COLS) do Cell(content, c, top, "GameFontNormalSmall"):SetText(col[1]) end
		for i = 1, 14 do
			local cells = {}
			for c = 1, #COLS do cells[c] = Cell(content, c, top - i * ROW_H) end
			rowCells[i] = cells
		end

		-- The curve: size against camera zoom (unit 8 yd): the Zoom curve (gold), Fixed
		-- (blue), the floor (red), the plate (white). Made once, redrawn when its inputs change.
		local PLOT_W, PLOT_H = 480, 130
		local plotTop = top - 14 * ROW_H - 52
		local plot = CreateFrame("Frame", nil, content)
		plot:SetSize(PLOT_W, PLOT_H)
		plot:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 30, plotTop)
		local back = plot:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.35)
		local plotTitle = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		plotTitle:SetPoint("BOTTOMLEFT", plot, "TOPLEFT", 0, 4)
		plotTitle:SetText("Size against camera zoom (0 to " .. ZOOM_MAX .. "), unit 8 yd: Zoom curve gold, Fixed blue, floor red")
		local SIZE_TOP = 1.6
		local function Dot(kind, i)
			plot.dots = plot.dots or {}
			local key = kind .. i
			local dot = plot.dots[key]
			if not dot then
				dot = plot:CreateTexture(nil, "ARTWORK")
				dot:SetSize(kind == "now" and 7 or 3, kind == "now" and 7 or 3)
				plot.dots[key] = dot
			end
			return dot
		end
		local function Put(dot, zoom, size)
			dot:ClearAllPoints()
			dot:SetPoint("CENTER", plot, "BOTTOMLEFT", zoom / ZOOM_MAX * PLOT_W,
				math.min(PLOT_H, math.max(0, size / SIZE_TOP * PLOT_H)))
		end
		local plotKey
		local scratch = {}
		local function DrawPlot(trace)
			local db = ns.db
			local key = ("%s %s %s %s %s"):format(tostring(db.plateNameCloseSize), tostring(db.plateNameFarSize),
				tostring(whatInputs.ui or UIParent:GetEffectiveScale()), tostring(db.plateNameCloseY), tostring(db.plateNameFarY))
			if key ~= plotKey then
				plotKey = key
				for z = 0, ZOOM_MAX do
					scratch.zoom, scratch.sizeBy, scratch.ui = z, "zoom", whatInputs.ui
					local zoomed = ns.PlateNameSizeAt(nil, true, scratch)
					local dot = Dot("z", z)
					dot:SetColorTexture(1, 0.82, 0.29, 1)
					Put(dot, z, zoomed)
					scratch.sizeBy = "fixed"
					local fixed = ns.PlateNameSizeAt(nil, true, scratch)
					local dotF = Dot("f", z)
					dotF:SetColorTexture(0.42, 0.66, 0.88, 1)
					Put(dotF, z, fixed)
					local floor = Dot("floor", z)
					floor:SetColorTexture(0.84, 0.35, 0.29, 0.8)
					Put(floor, z, ns.PLATE_NAME_REACH.FLOOR)
				end
			end
			local now = Dot("now", 1)
			now:SetColorTexture(1, 1, 1, 1)
			Put(now, what and what.zoom or trace.zoomUsed or 0, trace.finalSize or 0)
		end

		-- Snapshot: Freeze keeps the Out column, Log writes it to the saved log, Copy shows it as text.
		local snapBox
		local function SnapshotText()
			local lines = { ("Name Sizing %s: %s, UI %s, zoom %s, %s"):format(date("%Y-%m-%d %H:%M:%S"), plateName,
				N(UIParent:GetEffectiveScale(), 3), N(GetCameraZoom and GetCameraZoom(), 1), ns.db.plateNameSizeBy or "?") }
			for i = 1, rows.n or 0 do
				lines[#lines + 1] = ("%d %s | %s | %s | %s"):format(i, rows[i].name, rows[i]["in"], rows[i].out, rows[i].why)
			end
			lines[#lines + 1] = ("final: %s px, size %s, raise %s"):format(N(rows.px, 0), N(rows.size), N(rows.y, 0))
			return table.concat(lines, "\n")
		end
		local buttonsAt = plotTop - PLOT_H - 22
		local function Freeze()
			frozen = frozen or {}
			for i = 1, rows.n or 0 do frozen[i] = rows[i].out end
			for i = (rows.n or 0) + 1, #frozen do frozen[i] = nil end
			lastKey = nil
		end
		local function Log()
			CinematicDB = CinematicDB or {}
			local log = CinematicDB.nameSizingLog or {}
			CinematicDB.nameSizingLog = log
			log[#log + 1] = SnapshotText()
			while #log > 40 do table.remove(log, 1) end
		end
		Button("Freeze", 70, 0, buttonsAt, Freeze)
		Button("Clear", 60, 76, buttonsAt, function() frozen = nil lastKey = nil end)
		Button("Log", 60, 142, buttonsAt, Log)
		Button("Copy text", 80, 208, buttonsAt, function()
			snapBox:SetText(SnapshotText())
			snapBox:HighlightText()
			snapBox:SetFocus()
		end)
		local sweepText = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		sweepText:SetJustifyH("LEFT")
		sweepText:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, buttonsAt - 60)
		Button("Sweep zoom 0 to 40", 130, 294, buttonsAt, function()
			local lines = { "zoom  Zoom px / Fixed px  (this plate, its row, the real code)" }
			local probe = rows.sourceText
			if not probe then sweepText:SetText("No plate picked.") return end
			local scratchText = { plate = nil, pxPer = probe.pxPer, minPx = probe.minPx, minSoft = probe.minSoft, maxPx = probe.maxPx,
				scaleRatio = probe.scaleRatio, nameRow = probe.nameRow, rowMul = probe.rowMul }
			for z = 0, ZOOM_MAX, 2 do
				local a = ns.NameSizingRows(scratchText, true, { zoom = z, sizeBy = "zoom", out = false })
				local zoomPx = a.px
				local b = ns.NameSizingRows(scratchText, true, { zoom = z, sizeBy = "fixed", out = false })
				lines[#lines + 1] = ("%2d    %s / %s"):format(z, N(zoomPx, 0), N(b.px, 0))
			end
			sweepText:SetText(table.concat(lines, "\n"))
		end)
		snapBox = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
		snapBox:SetMultiLine(true)
		snapBox:SetAutoFocus(false)
		snapBox:SetSize(320, 20) -- (was 520: past the page by 191, Menu Lab)
		snapBox:SetFontObject("GameFontHighlightSmall")
		snapBox:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 294, buttonsAt - 30)
		snapBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

		local known = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		known:SetJustifyH("LEFT")
		known:SetWidth(760)
		known:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, buttonsAt - 360)
		known:SetText("Not known (probe in game): the final size against the game's own head names; whether Fixed zoom 4 is right; what the "
			.. "0.5 floor does in practice; the font height the game gives a name; how far each unit really is from the camera; the highest "
			.. "zoom on this client.")

		local function PlateText()
			if mode == "auto" then
				-- (Your target if it has a name of ours up, else the mouse's, else any.)
				for _, unit in ipairs({ "target", "mouseover" }) do
					if C_NamePlate and UnitExists(unit) then
						local plate = C_NamePlate.GetNamePlateForUnit(unit)
						if plate then
							local _, _, _, _, text = ns.PlateNameState(plate)
							if text and text.drawn then return text, plate end
						end
					end
				end
				local foundText, foundPlate
				ns.PlateNameEach(function(plate, text) if not foundText and text.drawn then foundText, foundPlate = text, plate end end)
				return foundText, foundPlate
			end
			if mode == "target" or mode == "mouseover" then
				local unit = mode
				if not (C_NamePlate and UnitExists(unit)) then return nil end
				local plate = C_NamePlate.GetNamePlateForUnit(unit)
				if not plate then return nil end
				local _, _, _, _, text = ns.PlateNameState(plate)
				return text, plate
			end
			local plate = list[listIndex]
			if not plate then return nil end
			local _, _, _, _, text = ns.PlateNameState(plate)
			return text, plate
		end

		local function Refresh()
			if ns.NameSizingState then ns.NameSizingState.ticks = ns.NameSizingState.ticks + 1 end
			local text, plate = PlateText()
			if not text then
				picked:SetText("Plate: none (" .. mode .. "). No name of ours is up for it: turn CineMode on and look at a unit with a name over its head.")
				-- (Nothing of the last plate left showing.)
				if lastKey then
					lastKey = nil
					state:SetText("")
					big:SetText("")
					for i = 1, 14 do for c = 1, #rowCells[i] do rowCells[i][c]:SetText("") end end
				end
				return
			end
			rows.sourceText = text
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			plateName = (unit and UnitName(unit)) or "?"
			local smooth = not ns.plateNameSteps
			-- (A change check on the numbers first, one reused trace: nothing is built when nothing moved.)
			local trace = tickTrace
			ns.PlateNameSolve(text, smooth, trace, what)
			local measured = Measured(text)
			local zoomNow = GetCameraZoom and GetCameraZoom() or 0
			local key1, key2, key3, key4 = trace.finalSize, trace.finalY, trace.px, trace.ui
			local sameAsLast = lastKey and lastKey[1] == key1 and lastKey[2] == key2 and lastKey[3] == key3 and lastKey[4] == key4
				and lastKey[5] == zoomNow and lastKey[6] == measured and lastKey[7] == text.size and lastKey[8] == plate
				and lastKey[9] == trace.farOut and lastKey[10] == text.rowMul and lastKey[11] == trace.sizeLook
			lastKey = lastKey or {}
			lastKey[1], lastKey[2], lastKey[3], lastKey[4], lastKey[5], lastKey[6], lastKey[7], lastKey[8], lastKey[9], lastKey[10],
				lastKey[11] = key1, key2, key3, key4, zoomNow, measured, text.size, plate, trace.farOut, text.rowMul, trace.sizeLook
			if sameAsLast then return end
			ns.NameSizingRows(text, smooth, what, rows)
			do
				local why = {}
				if trace.farOut then why[#why + 1] = "past 28 yd from you, so a step smaller (x" .. N(trace.farStep, 2) .. ")" end
				if trace.minHeld then why[#why + 1] = "held at your Min px" end
				if trace.maxHeld then why[#why + 1] = "held at your Max px" end
				if trace.s1 and trace.s1 < ns.PLATE_NAME_REACH.FLOOR then why[#why + 1] = "held at the smallest size" end
				local by = what and what.sizeBy or ns.db.plateNameSizeBy
				big:SetText(("%s: letters %s px high, raised %s. %s"):format(plateName, N(rows.px, 0), N(rows.y, 0),
					by == "flat" and "Size by Flat pixels: every name is the same height." or by == "fixed" and "Size by Fixed: the camera does not change it." or "Size by Zoom: the camera's zoom sets it."))
				state:SetText(("Size %s of the game's name font (%s px per 1.0, UI scale %s, row %s). Camera zoom now %s%s.%s%s"):format(
					N(rows.size), N(trace.pxPer, 1), N(trace.ui, 2), tostring(text.nameRow or "?"), N(zoomNow, 1),
					by == "fixed" and (", but Fixed sizes it as zoom " .. N(trace.zoomUsed, 0)) or "",
					#why > 0 and (" Held: " .. table.concat(why, "; ") .. ".") or "",
					(not what and text.drawn and (text.size ~= rows.size or text.y ~= rows.y)) and (RED .. " STALE: the name is not at this size.|r") or
					(measured and rows.px and math.abs(measured - rows.px) > 1 and (RED .. " Drawn at " .. N(measured, 1) .. " px, not this.|r") or "")))
			end
			picked:SetText(("Plate: %s (%s), row %s"):format(plateName, mode, tostring(text.nameRow or "?")))
			for i = 1, 14 do
				local row, cells = rows[i], rowCells[i]
				if row then
					local lit = row.held and GOLD or ""
					cells[1]:SetText(i)
					cells[2]:SetText(lit .. row.name)
					cells[3]:SetText(row["in"])
					local was = frozen and frozen[i]
					cells[4]:SetText(lit .. row.out .. ((was and was ~= row.out) and (BLUE .. "  was " .. was) or ""))
					cells[5]:SetText(GREY .. row.why)
				else
					for c = 1, #cells do cells[c]:SetText("") end
				end
			end
			-- Row 14 of the order above has no stage: the last line is what you see.
			rowCells[14][1]:SetText(14)
			rowCells[14][2]:SetText("On screen")
			rowCells[14][3]:SetText(("%s px solved"):format(N(rows.px, 0)))
			rowCells[14][4]:SetText(("%s px measured"):format(N(measured, 1)))
			rowCells[14][5]:SetText(GREY .. "what you see; raise " .. N(rows.y, 0))
			DrawPlot(trace)
		end

		local since = 0
		ns.SetOnUpdate(canvas, function(_, elapsed)
			since = since + elapsed
			if since < TICK then return end
			since = 0
			if what ~= nil or whatInputs.zoom or whatInputs.ui or whatInputs.sizeBy or whatInputs.out ~= nil then
				what = what or {}
				what.zoom, what.ui, what.sizeBy, what.out = whatInputs.zoom, whatInputs.ui, whatInputs.sizeBy, whatInputs.out
				if not (what.zoom or what.ui or what.sizeBy or what.out ~= nil) then what = nil end
			end
			Refresh()
			kit.FitContentHeight(content)
		end)
		canvas:SetScript("OnShow", kit.PageShown(function() lastKey = nil Refresh() end, content))
		-- (For Dev/NameSizingPageTest.lua: the page's own state and buttons.)
		ns.NameSizingState = { canvas = canvas, rows = rows, list = list, tickTrace = tickTrace, ticks = 0, Freeze = Freeze, Log = Log,
			Pick = function(newMode, index) mode, listIndex = newMode, index or listIndex lastKey = nil
				if newMode == "list" then wipe(list) ns.PlateNameEach(function(plate) list[#list + 1] = plate end) end end,
			Refresh = function() lastKey = nil Refresh() end, Frozen = function() return frozen end, Measured = Measured,
			PlateName = function() return plateName end }
	end
	ns.LazyPageBody(canvas, "Name Sizing", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Name Sizing", "Name Sizing")
end
