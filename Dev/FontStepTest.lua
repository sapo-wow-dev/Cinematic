-- /cine debug fontstep: does text drawn 0.1 font size bigger look bigger?
-- (The user, 2026-11-23, after the namescale smooth A/B looked "same": "can
-- we set font sizes in .1 increments". Rule all.fontstring.scale-steps-by-
-- font-size says letters draw at whole sizes; untested for a plain SetFont.)
-- Nothing to do: it draws one grid in the middle of the screen, white on
-- black, and takes one screenshot. Columns: three ways to size text, each
-- at two sizes (7 like a far name, 12 like a near one); rows: every 0.1 from
-- the size to the size + 1.
--   font   FontString:SetFont(file, size)         (what names use now)
--   text   SetFont(file, base) + SetTextScale(size / base)
--   frame  SetFont(file, base) on a frame SetScale(size / base)
-- Each cell's place on screen in pixels is logged ("cell" lines), with the
-- game's own reads (GetStringWidth/Height, GetFont size, GetTextScale).
-- The verdict comes from the picture: Tools/tests/fontstep_measure.py reads
-- the cells off the screenshot (ink width, height and amount) and says, per
-- column, whether each 0.1 step drew bigger or the text only jumps at whole
-- sizes.
-- Step 2 (bigcard, /cine debug fontstep 2): a Discovered card as a player
-- had it (2026-12-13): the name at 300, its small lines at 250%, so
-- "Discovered" over it wants 270, past the game's 120. It plays on a frame
-- of the test's own (nothing of yours changes), and under it "Discovered"
-- the old way (SetPlateNameFont at 270: SetTextHeight), one screenshot of
-- both. The card's small line must be at 120 grown by its text scale
-- (PASS/FAIL), the shot says whether it's as sharp as the name; the reads
-- say whether GetStringWidth/Height have the text scale in (run q5313: yes,
-- so nothing multiplies a width by it). Then a Chapter card at 300:
-- the line under the name 1.6 times the name's width as drawn (PASS/FAIL).
-- Into CinematicDB.fontStepTestLog. Dev copy only.
local _, ns = ...

local TEXT = "Stormwind City Guard Stormwind City"
local BASES = { 7, 12 }
local WAYS = { "font", "text", "frame" }
local STEPS = 10 -- 0.0 to 1.0 in 0.1
-- (UI units at scale 1, where the screen is 768 high: 3 columns of 270 and
-- 22 rows of 30 fit any screen. Six columns side by side overflowed 3440 px.)
local CELL_W, CELL_H, GAP = 260, 26, 10

local grid
local bigStage -- (step 2's frame for its card)

local function FontFile()
	local object = _G.SystemFont_NamePlate or _G.GameFontNormal
	local file = object and object:GetFont()
	return file or "Fonts\\FRIZQT__.TTF"
end

local function Num(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.3f"):format(value) end
	return tostring(value)
end

-- One cell: a black-backed box, the text left-aligned in it, sized one way.
local function Cell(parent, way, base, size, x, y, file)
	local cell = CreateFrame("Frame", nil, parent)
	cell:SetSize(CELL_W, CELL_H)
	cell:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	local host = cell
	if way == "frame" then
		host = CreateFrame("Frame", nil, cell)
		local scale = size / base
		host:SetScale(scale)
		host:SetSize(CELL_W / scale, CELL_H / scale)
		host:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
	end
	local text = host:CreateFontString(nil, "OVERLAY")
	text:SetFont(file, way == "font" and size or base, "")
	text:SetTextColor(1, 1, 1, 1)
	text:SetShadowOffset(0, 0)
	text:SetPoint("LEFT", host, "LEFT", 4, 0)
	text:SetText(TEXT)
	if way == "text" and text.SetTextScale then text:SetTextScale(size / base) end
	cell.text = text
	return cell
end

ns.TestKit.Define({
	name = "fontstep",
	key = "fontStepTest",
	title = "Font size steps",
	about = "one grid of text at every 0.1 font size, three ways, one screenshot; a Discovered card at 300: nothing to do",
	gamepad = false,
	context = function()
		local w, h = GetPhysicalScreenSize()
		return ("screen %sx%s px, UIParent scale %s, font %s"):format(Num(w), Num(h),
			Num(UIParent:GetEffectiveScale()), FontFile())
	end,
	steps = {
		{ key = "grid", title = "the grid, one screenshot", run = function(r)
			local file = FontFile()
			local _, physH = GetPhysicalScreenSize()
			local pxPerUnit = (physH or 768) / 768
			grid = grid or CreateFrame("Frame", nil, UIParent)
			grid:SetFrameStrata("FULLSCREEN_DIALOG")
			grid:SetScale(1 / UIParent:GetEffectiveScale()) -- (cells in units at scale 1)
			grid:SetSize(#WAYS * (CELL_W + GAP) + GAP, #BASES * ((STEPS + 1) * (CELL_H + 4) + GAP) + GAP)
			grid:ClearAllPoints()
			grid:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
			local back = grid.back or grid:CreateTexture(nil, "BACKGROUND")
			grid.back = back
			back:SetAllPoints()
			back:SetColorTexture(0, 0, 0, 1)
			for _, child in ipairs({ grid:GetChildren() }) do child:Hide() end
			for block, base in ipairs(BASES) do
				for column, way in ipairs(WAYS) do
					local reads = {}
					for step = 0, STEPS do
						local size = base + step / 10
						local cellY = GAP + (block - 1) * ((STEPS + 1) * (CELL_H + 4) + GAP) + step * (CELL_H + 4)
						local cell = Cell(grid, way, base, size, GAP + (column - 1) * (CELL_W + GAP), cellY, file)
						local text = cell.text
						local okW, width = pcall(text.GetStringWidth, text)
						local okH, height = pcall(text.GetStringHeight, text)
						local _, fontSize = text:GetFont()
						local textScale = text.GetTextScale and text:GetTextScale() or nil
						reads[#reads + 1] = ("%.1f:w%s h%s f%s t%s"):format(size, Num(okW and width), Num(okH and height),
							Num(fontSize), Num(textScale))
						-- (The cell's box in screen pixels, from the top left.)
						local s = cell:GetEffectiveScale()
						local left, top, right, bottom = cell:GetLeft(), cell:GetTop(), cell:GetRight(), cell:GetBottom()
						if left and top then
							r:Log(("cell %s %d %.1f px %.1f %.1f %.1f %.1f"):format(way, base, size, left * s * pxPerUnit,
								(physH or 768) - top * s * pxPerUnit, right * s * pxPerUnit, (physH or 768) - bottom * s * pxPerUnit))
						end
					end
					r:Log(("reads %s %d: %s"):format(way, base, table.concat(reads, " ")))
				end
			end
			grid:Show()
			-- (The grid on screen whole: a cell off the edge can't be measured.)
			local w, h = GetPhysicalScreenSize()
			local s = grid:GetEffectiveScale() * (h or 768) / 768
			local gl, gt, gr, gb = grid:GetLeft(), grid:GetTop(), grid:GetRight(), grid:GetBottom()
			if gl and w and h then
				r:Verdict(gl * s >= 0 and gr * s <= w and gb * s >= 0 and gt * s <= h,
					("grid on screen: %.0f to %.0f px across of %s, %.0f to %.0f up of %s"):format(gl * s, gr * s, Num(w),
						gb * s, gt * s, Num(h)))
			end
			r:Shot("the grid", { behind = grid, pad = 4, color = { 0, 0, 0, 1 } })
			grid:Hide()
			-- (The game's own reads: whether its numbers move each 0.1. What's
			-- drawn is the screenshot's to say: fontstep_measure.py.)
			r:Verdict(true, "grid drawn and shot: run Tools/tests/fontstep_measure.py on it for the verdict")
		end },
		{ key = "bigcard", title = "Discovered at 300: the small line as sharp as the name, the name measured once", seconds = 18, run = function(r)
			local SIZE, SMALL = 300, 2.5
			local want = math.floor(SIZE * 0.36 * SMALL + 0.5) -- (CombatVision's line over the words)
			local stage = bigStage or CreateFrame("Frame", nil, UIParent)
			bigStage = stage
			stage:SetAllPoints(UIParent)
			stage:SetFrameStrata("FULLSCREEN_DIALOG")
			stage:Show()
			local look = ns.CardLookWith("discover", { Place = "screen", Style = "title", Anim = "fade", Size = SIZE,
				SmallSize = SMALL, Hold = 8, Outline = 0, IconShow = false, Pulse = 0 })
			-- (OffsetY 0.12 put Discovered's top off the screen, run q5313.)
			ns.PlayCard(stage, look, UIParent:GetWidth(), UIParent:GetHeight(), 1,
				{ meta = ns.L["Discovered"], name = "FELWOOD", sub = "" })
			r:Sleep(1.5)
			local cue = stage.cue
			local meta, words = cue and cue.meta, cue and cue.text
			if not (meta and words and ns.Flag(meta:IsShown())) then
				r:Fail("no card, or no Discovered line on it")
				return
			end
			-- The old way under it, the same font and words, sized as before the fix.
			local old = stage.oldWay or stage:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
			stage.oldWay = old
			local file = meta:GetFont()
			old:ClearAllPoints()
			old:SetPoint("TOP", words, "BOTTOM", 0, -20)
			old:SetText(ns.L["Discovered"])
			ns.SetPlateNameFont(old, GameFontNormalHuge, file, want, 1, "")
			old:SetTextColor(0.8, 0.78, 0.72, 1)
			old:SetShadowOffset(1, -1)
			old:Show()
			local function Reads(label, fs)
				local _, size = fs:GetFont()
				local scale = fs.GetTextScale and fs:GetTextScale() or 1
				local w, h = fs:GetStringWidth(), fs:GetStringHeight()
				r:Log(("%s: font %s, text scale %s, string %s x %s, box %s x %s"):format(label, Num(size), Num(scale),
					Num(w), Num(h), Num(fs:GetWidth()), Num(fs:GetHeight())))
				return size, scale, w, h
			end
			local mSize, mScale, mW, mH = Reads("card's Discovered (new way)", meta)
			local _, _, oW, oH = Reads("Discovered the old way (SetTextHeight " .. want .. ")", old)
			Reads("card's name FELWOOD (at 120 + text scale since 2026-11-18)", words)
			r:Verdict(type(mSize) == "number" and mSize <= 120.5 and math.abs(mScale - want / 120) < 0.01,
				("the card's Discovered at the game's 120 at most, grown by text scale %.3f (font %s, scale %s)"):format(
					want / 120, Num(mSize), Num(mScale)))
			if type(mW) == "number" and type(oW) == "number" and oW > 0 then
				-- (Both want 270 tall, but text scale grows no further than 213.3
				-- (run q5313: rule forever.font.past-120-textheight-blurry-
				-- textscale-cap). GetStringWidth has the scale in when width and
				-- height shrink alike against the old way's. CombatVision's
				-- words' widths times textBoost (its span in a bar, the
				-- subtitle's lift) count it twice.)
				local wide, tall = mW / oW, (type(mH) == "number" and type(oH) == "number" and oH > 0) and mH / oH or 0
				r:Verdict(math.abs(wide - tall) < 0.03,
					("GetStringWidth has the text scale in past 120: width %.1f / %.1f = %.3f, height %.1f / %.1f = %.3f"):format(
						mW, oW, wide, mH, oH, tall))
			end
			r:Shot("Discovered over FELWOOD at 300 (top), the old way under them", { behind = { meta, words, old }, pad = 12,
				color = { 0.25, 0.32, 0.25, 1 } })
			old:Hide()
			ns.ClearCard(stage)
			-- The name's width counted once: a Chapter card at 300 (drawn at 195,
			-- 120 x 1.625), its line under the name 1.6 times the width as drawn.
			-- (Before: times 1.625 again; after a small card, read at its scale.)
			local chapter = ns.CardLookWith("discover", { Place = "screen", Style = "chapter", Anim = "fade",
				Size = SIZE, SmallSize = 1, Hold = 8, Outline = 0, IconShow = false, Pulse = 0 })
			ns.PlayCard(stage, chapter, UIParent:GetWidth(), UIParent:GetHeight(), 1,
				{ meta = ns.L["Discovered"], name = "FELWOOD", sub = "" })
			r:Sleep(1.5)
			cue = stage.cue
			local drawnW = cue and cue.text:GetStringWidth()
			local lineWant = type(drawnW) == "number" and math.max(drawnW * 1.6, UIParent:GetWidth() * 0.3)
			r:Verdict(lineWant and type(cue.lineWidth) == "number" and math.abs(cue.lineWidth - lineWant) < 1,
				("Chapter at 300: its line %s for the name %s wide as drawn (want %s), text scale %s"):format(
					Num(cue and cue.lineWidth), Num(drawnW), Num(lineWant), Num(cue and cue.text:GetTextScale())))
			r:Shot("a Chapter card at 300: the line under FELWOOD 1.6 times its width", { behind = { cue.text, cue.line },
				pad = 12, color = { 0.25, 0.32, 0.25, 1 } })
			ns.ClearCard(stage)
			stage:Hide()
		end },
	},
})
