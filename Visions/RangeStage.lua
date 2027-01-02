-- Cinematic: the picture on Range Vision's page (Visions/RangePage.lua; Tools/range-vision-menu-plan.md): you, an enemy as far off
-- as you like, and each spell where its range ends on the ground between you. Drag the enemy: everything answers as it would
-- in the game. Drag a spell: its range is set. Each row is decided by the game's own code (ns.RangeWhenShows) and drawn by it
-- (ns.RangeDraw: the live looks' rig), so it can't drift from what you get.
-- Cost: nothing with the page shut. Open, a frame loop only while something moves: a drag, the walk (13 s, as the page
-- opens and with the eye) or a look easing; then it rests. Everything is made once with the page.
local _, ns = ...
ns.Module("visions", function()
local D = ns.RangeDraw
if not D then return end
local Y = ns.RangeYards
local L = ns.L
local min, max, floor, ceil, abs = math.min, math.max, math.floor, math.ceil, math.abs

local X0, PX = 74, 9.2 -- (where you stand, and how wide a yard is)
local DRAG_FROM = 4 -- (a spell's icon pressed is dragged once the cursor has moved this far, screen pixels)
local NEAR, FAR = 6, 46 -- (how close and how far the enemy goes)
local GROUND, ICON = 20, 19 -- (the ground line over the picture's bottom; a spell's icon on it)
local WALK_TIME, PRESS_EVERY, CLICK_EVERY = 13, 2.2, 2.6
local YOU_SCALE, PLATE_SCALE = 0.7, 0.8
local FAMILIES = { "You", "Plate", "Frame" }
local MARK_PX = { You = 24, Plate = 20, Frame = 18 }
local GAME_PX = { You = 0.7, Plate = 0.77, Frame = 0.82 } -- (the game's icons to the picture's: its gaps)
local ROOM = { Plate = 34, Frame = 22 } -- (over a bar or a portrait, up to the picture's top: bigger icons are drawn to fit it)
-- (A thin line in the picture, which is drawn small: put on whole pixels, one side of a border was gone, run qc424.)
local function Soft(line)
	if line.SetSnapToPixelGrid then line:SetSnapToPixelGrid(false) end
	if line.SetTexelSnappingBias then line:SetTexelSnappingBias(0) end
end
local function MakeParts(holder)
	local parts = ns.RangeHintMakeParts(holder)
	parts.pixelsOf = holder:GetParent():GetParent() -- (its row's box, not an icon drawn smaller to fit)
	for _, edge in ipairs(parts.edges or {}) do Soft(edge) end
	return parts
end
local BLUE = { 0.55, 0.85, 1 } -- (the game's Self Highlight)

-- How far the enemy is at a moment of the walk: in, a while in range, out again.
local function WalkAt(t)
	local p = t / WALK_TIME
	p = p < 0.4 and p / 0.4 or p < 0.55 and 1 or p < 0.9 and 1 - (p - 0.55) / 0.35 or 0
	return 42 - 35 * p * p * (3 - 2 * p)
end
local function Ease(now, want, dt, time)
	if now == want then return now end
	local step = dt / time
	return want > now and min(want, now + step) or max(want, now - step)
end
-- How far a spell reaches on the picture.
function ns.RangeStageYards(spell) return spell and (Y.Of(spell) or ns.RangeSpellReach(spell)) or 5 end
local Yards = ns.RangeStageYards
local textures = {}
local function Texture(spell)
	local file = textures[spell]
	if not file then
		file = spell and (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell) or GetSpellTexture and GetSpellTexture(spell))
			or 134400 -- (the question mark)
		textures[spell or 0] = file
	end
	return file
end
ns.RangeSpellTexture = Texture

local function SpellIcon(parent, size)
	local icon = CreateFrame("Frame", nil, parent)
	icon:SetSize(size, size)
	local edge = icon:CreateTexture(nil, "BACKGROUND")
	local out = ns.RangeLineOut(ns.RangePixel(parent))
	edge:SetPoint("TOPLEFT", -out, out)
	edge:SetPoint("BOTTOMRIGHT", out, -out)
	edge:SetColorTexture(0, 0, 0, 0.8)
	icon.edge = edge
	icon.art = icon:CreateTexture(nil, "ARTWORK")
	icon.art:SetAllPoints()
	icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	return icon
end

-- picture: UI/CardKit.lua's (its .fx, .width, .height). how: { drag(spell, yards) a spell dragged to a new range, also() one
-- more spell to show on the ground (the page's, on its own list), place() the place on the page whose icon or distance can be
-- dragged there, spot(place, side, x, y) it dropped at a side or a spot of its own, pick(slot, add) an icon clicked, picked(slot)
-- whether it's lit as one of those picked, moved(yards) the enemy is somewhere else now }.
function ns.MakeRangeStage(picture, how)
	local fx, W, H = picture.fx, picture.width, picture.height
	local stage = CreateFrame("Frame", nil, fx)
	stage:SetAllPoints(fx)

	-- The world (the camera's two looks move it), the screen over it.
	local world = CreateFrame("Frame", nil, stage)
	world:SetSize(W, H)
	world:SetPoint("CENTER", stage, "CENTER", 0, 0)
	local screen = CreateFrame("Frame", nil, stage)
	screen:SetAllPoints(stage)
	screen:SetFrameLevel(world:GetFrameLevel() + 12)
	local glow = world:CreateTexture(nil, "BACKGROUND", nil, -7)
	glow:SetTexture(ns.TEXTURES .. "SoftGlow")
	glow:SetPoint("TOPLEFT", world, "TOPLEFT", 40, 30)
	glow:SetPoint("BOTTOMRIGHT", world, "BOTTOMRIGHT", -40, -30)
	glow:SetVertexColor(0.45, 0.58, 0.66, 0.3)

	-- The ground, lit as far as you reach, and the enemy's spot on it.
	local function Line(sub, r, g, b, a)
		local line = world:CreateTexture(nil, "BACKGROUND", nil, sub)
		line:SetColorTexture(r, g, b, a)
		line:SetHeight(2)
		line:SetPoint("LEFT", world, "BOTTOMLEFT", X0, GROUND)
		return line
	end
	Line(1, 1, 1, 1, 0.18):SetWidth((FAR - 0) * PX)
	local lit = Line(2, 1, 0.82, 0, 0.5)
	local drop = world:CreateTexture(nil, "BACKGROUND", nil, 1)
	drop:SetColorTexture(1, 1, 1, 0.2)
	drop:SetWidth(1)

	-- You, and what lies under you.
	local figure = ns.VisionPreviewUnit(world, "player", 34, 0.35, 0.6, 1)
	figure:SetPoint("CENTER", world, "TOPLEFT", X0, -84)
	local youHost = CreateFrame("Frame", nil, world)
	youHost:SetScale(YOU_SCALE)
	youHost:SetSize(1, 1)
	youHost:SetPoint("CENTER", world, "TOPLEFT", X0 / YOU_SCALE, -108 / YOU_SCALE)
	local ring = figure:CreateTexture(nil, "BACKGROUND", nil, 2)
	ring:SetTexture(ns.RangeArtPath("wave_normal"))
	ring:SetSize(78, 26)
	ring:SetPoint("CENTER", figure, "BOTTOM", 0, -3)
	local outline = figure:CreateTexture(nil, "OVERLAY")
	outline:SetTexture(ns.RangeArtPath("ring_bold"))
	outline:SetSize(54, 54)
	outline:SetPoint("CENTER")
	local over = figure:CreateTexture(nil, "OVERLAY")
	over:SetTexture(ns.RangeArtPath("chevron_normal"))
	over:SetTexCoord(0, 1, 1, 0)
	over:SetSize(26, 26)
	over:SetPoint("BOTTOM", figure, "TOP", 0, -4)
	local selfs = { Circle = ring, Outline = outline, Icon = over }
	for _, t in pairs(selfs) do
		t:SetVertexColor(BLUE[1], BLUE[2], BLUE[3])
		t:SetAlpha(0)
	end

	-- The enemy: its portrait, its nameplate over it.
	local mob = ns.VisionPreviewUnit(world, "Interface\\Icons\\Ability_Hunter_Pet_Bear", 32, 0.85, 0.22, 0.22)
	local plateHost = CreateFrame("Frame", nil, world)
	plateHost:SetScale(PLATE_SCALE)
	plateHost:SetSize(1, 1)
	local bar = CreateFrame("Frame", nil, plateHost)
	bar:SetSize(96, 9)
	bar:SetPoint("CENTER", plateHost, "CENTER", 0, 0)
	local back = bar:CreateTexture(nil, "BACKGROUND")
	back:SetPoint("TOPLEFT", -1, 1)
	back:SetPoint("BOTTOMRIGHT", 1, -1)
	back:SetColorTexture(0, 0, 0, 0.8)
	local fill = bar:CreateTexture(nil, "ARTWORK")
	fill:SetAllPoints()
	fill:SetColorTexture(0.79, 0.2, 0.2, 1)
	local name = plateHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	name:SetPoint("BOTTOM", bar, "TOP", 0, 3)
	name:SetText(L["Bear"])
	name.searchSkip = true

	-- The rig the looks draw on, as the live one.
	local rig = D.MakeRig({ you = youHost, plate = plateHost, edge = screen, height = function() return H end, width = function() return W end })
	D.PlacePlate(rig, bar)
	local small = D.You.SmallFrame(screen, 38)
	small:SetPoint("TOPLEFT", stage, "TOPLEFT", 14, -12)

	-- The icons and the distances: a line of them by each family.
	local boxes = {}
	for _, family in ipairs(FAMILIES) do
		local box = CreateFrame("Frame", nil, family == "Frame" and screen or world)
		box:SetSize(1, 1)
		box:SetFrameLevel(screen:GetFrameLevel() + 6)
		box.icons = {}
		box.words = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		box.words:SetShadowOffset(1, -1)
		box.words.searchSkip = true
		box.words:SetAlpha(0)
		boxes[family] = box
	end
	-- (Each side's spot, from the bar's or the portrait's middle; px: the game's to the picture's, for a spot of your own.)
	boxes.Plate.on, boxes.Plate.px = bar, 0.77
	boxes.Plate.at = { above = { "BOTTOM", 0, 22 }, below = { "TOP", 0, -10 }, left = { "RIGHT", -45, 0 }, right = { "LEFT", 45, 0 } }
	boxes.Frame.on, boxes.Frame.px = small.unit, 0.655
	boxes.Frame.at = { above = { "BOTTOM", 0, 23 }, below = { "TOP", 0, -23 }, left = { "RIGHT", -88, 0 }, right = { "LEFT", 27, 0 } }
	boxes.You:SetPoint("CENTER", youHost, "CENTER", 0, 0)
	boxes.You:SetScale(YOU_SCALE) -- (as the first icon, on youHost: the others were drawn bigger, over it, run qa494)
	local mark = CreateFrame("Frame", nil, youHost) -- (Under you's first icon: Range Hint's own, drawn by it)
	mark:SetSize(140, 40)
	mark:SetPoint("CENTER", youHost, "CENTER", 0, 0)
	mark:SetAlpha(0)
	stage.youBox, stage.youMark = boxes.You, mark -- (the tests)
	local markParts, markInfo = MakeParts(mark), { why = "out of range" }
	markParts.pixelsOf = youHost
	local lookStamp, plain = 0, { plain = true }

	-- (Its lines never thinner than a pixel, or one isn't drawn.)
	local function Thin(ring)
		local line = ns.RangeLineOn(ring)
		if ring.line == line then return end
		ring.line = line
		for i, side in ipairs(ring.sides) do if i < 3 then side:SetHeight(line) else side:SetWidth(line) end end
	end
	-- An icon picked on the page: a gold line round it. (Made the first time one is.)
	local function Lit(icon, slot, wide)
		local on = how.picked and how.picked(slot) or false
		if not on and not icon.ring then return end
		if not icon.ring then
			icon.ring = CreateFrame("Frame", nil, icon)
			icon.ring:SetPoint("CENTER")
			icon.ring.sides = {}
			for i = 1, 4 do
				local side = icon.ring:CreateTexture(nil, "OVERLAY")
				side:SetColorTexture(1, 0.82, 0, 0.9)
				Soft(side)
				local across = i < 3
				side:SetPoint(across and (i == 1 and "TOPLEFT" or "BOTTOMLEFT") or i == 3 and "TOPLEFT" or "TOPRIGHT")
				side:SetPoint(across and (i == 1 and "TOPRIGHT" or "BOTTOMRIGHT") or i == 3 and "BOTTOMLEFT" or "BOTTOMRIGHT")
				icon.ring.sides[i] = side
			end
		end
		icon.ring:SetSize(wide + 6, wide + 6)
		icon.ring:SetShown(on)
		if on then Thin(icon.ring) end
	end
	local function PickHere(slot) if how.pick then how.pick(slot, IsControlKeyDown() or IsShiftKeyDown()) end end

	-- What the settings say --------------------------------------------------------------------------------------------
	local st = D.NewState()
	st.targetOf, st.maxStepsOf, st.wasInOf, st.maxSteps = {}, {}, {}, 3
	local pls, slots = {}, {} -- ([slot] = its kept answer; the slots in use)
	for _, slot in ipairs(ns.RANGE_ALL_PLACES) do
		pls[slot] = { heldUntil = 0, show = false, want = 0, k = 0, slot = slot }
		st.targetOf[slot], st.maxStepsOf[slot] = 0, 3
	end
	st.holdNow = function(_, id)
		local pl = pls[D.RowOf[id]]
		return pl and pl.used and pl.when == "always" and pl.reaches == true or false
	end
	local on, lookOn, ids, plateOut = false, {}, {}, { Brackets = false, Arrows = false, Beacon = false, Claws = false }
	local clock, d, held, walkAt = 0, 38, nil, nil
	local pressAt, clickAt, camK, selfK = -9, -9, 0, 0
	local ground, used = {}, {} -- (the ground's icons, by spell)
	local function Want(look) return lookOn[look] == true end
	local function Setting(key)
		local value = ns.GetDB()[key]
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	local function XOf(yards) return X0 + yards * PX end

	-- A spell's icon on the ground, draggable.
	local dragging -- { enemy = true }, { spell = id } or a box of marks ({ family = })
	local function CursorYards()
		local x = GetCursorPosition()
		local left = stage:GetLeft()
		return left and (x / stage:GetEffectiveScale() - left - X0) / PX or 0
	end
	local driver = CreateFrame("Frame", nil, stage)
	driver:Hide()
	local function StartDrag(what)
		dragging, walkAt = what, nil
		driver:Show()
	end
	local function StopDrag() dragging = nil end
	local function GroundIcon(spell)
		local icon = ground[spell]
		if icon then return icon end
		icon = SpellIcon(world, ICON)
		icon:SetFrameLevel(world:GetFrameLevel() + 5)
		icon.art:SetTexture(Texture(spell))
		icon.spell = spell
		if how.drag and Y.Can() then
			icon:EnableMouse(true)
			icon:SetScript("OnMouseDown", function()
				icon.pressedAt = GetCursorPosition() -- (till it moves, only a press: nothing set, B231)
				StartDrag(icon)
			end)
			icon:SetScript("OnMouseUp", StopDrag)
		end
		icon:SetScript("OnEnter", function()
			GameTooltip:SetOwner(icon, "ANCHOR_TOP")
			GameTooltip:SetText(("%s, %s"):format(ns.RangeSpellName(spell) or "?", L["%d yd"]:format(Yards(spell))), 1, 0.82, 0)
			if how.drag and Y.Can() then GameTooltip:AddLine(L["Drag it to set its range."], 1, 1, 1, true) end
			GameTooltip:Show()
		end)
		icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
		ground[spell] = icon
		return icon
	end
	-- The icons and distance of the place on the page, draggable: near a side they go there, elsewhere they stay where dropped.
	local SNAP = 9
	-- (The middle of what's drawn, from its box's point.)
	local function Middle(box, side)
		if side == "right" then return box.wide / 2, 0 elseif side == "left" then return -box.wide / 2, 0 end
		if side == "above" then return 0, box.tall / 2 elseif side == "below" then return 0, -box.tall / 2 end
		return 0, 0
	end
	-- (Where a side's box stands from the bar's or the portrait's middle, moved off it as the settings say.)
	local function Stand(box)
		local at = box.at[box.side]
		return (at and at[2] or 0) + box.sx * box.px, (at and at[3] or 0) + box.sy * box.px
	end
	-- (The cursor from the bar's or the portrait's middle, in the picture's px.)
	local function CursorFrom(box)
		local x, y = GetCursorPosition()
		local ax, ay = box.on:GetCenter()
		if not (ax and x) then return nil end
		local scale, theirs = stage:GetEffectiveScale(), box.on:GetEffectiveScale()
		return (x - ax * theirs) / scale, (y - ay * theirs) / scale
	end
	local function SpotTo(box, x, y)
		for _, side in ipairs(ns.RANGE_SPOT_SIDES) do
			local at = box.at[side]
			local mx, my = Middle(box, side)
			local dx, dy = x - (at and at[2] or 0) - mx, y - (at and at[3] or 0) - my
			if dx * dx + dy * dy < SNAP * SNAP then return side, 0, 0 end
		end
		local function Whole(n, most) return floor(max(-most, min(most, n / box.px)) + 0.5) end
		return "free", Whole(x, 250), Whole(y, 110)
	end
	local function DragSpot(box)
		if box.pressX then
			local nowX, nowY = GetCursorPosition()
			if abs(nowX - box.pressX) < DRAG_FROM and abs(nowY - box.pressY) < DRAG_FROM then return end
			box.pressX, box.pressY = nil, nil
		end
		local x, y = CursorFrom(box)
		if not x then return end
		local side, sx, sy = SpotTo(box, x + box.grabX, y + box.grabY)
		if side ~= box.side or sx ~= box.sx or sy ~= box.sy then how.spot(box.family, side, sx, sy) end
	end
	for _, family in ipairs({ "Plate", "Frame" }) do
		local box = boxes[family]
		box.family, box.wide, box.tall = family, 1, 1
		local grab = CreateFrame("Frame", nil, box)
		grab:SetFrameLevel(box:GetFrameLevel() + 4)
		grab:EnableMouse(true)
		grab:Hide()
		grab:SetScript("OnMouseDown", function()
			local x, y = CursorFrom(box)
			box.pressX, box.pressY = GetCursorPosition()
			if not (x and how.spot) then return end
			local mx, my = Middle(box, box.side)
			local bx, by = Stand(box)
			box.grabX, box.grabY = bx + mx - x, by + my - y
			GameTooltip:Hide()
			StartDrag(box)
		end)
		grab:SetScript("OnMouseUp", function()
			StopDrag()
			-- (Pressed and let go where it was: the icon under the cursor picked.)
			local pressed = box.pressX
			box.pressX, box.pressY = nil, nil
			if not pressed then return end
			for _, icon in pairs(box.icons) do
				if icon.k > 0 and icon:IsMouseOver() then return PickHere(icon.slot) end
			end
		end)
		grab:SetScript("OnEnter", function()
			GameTooltip:SetOwner(grab, "ANCHOR_TOP")
			GameTooltip:SetText(L["Drag it where you want it."], 1, 0.82, 0)
			GameTooltip:Show()
		end)
		grab:SetScript("OnLeave", function() GameTooltip:Hide() end)
		box.grab = grab
	end
	local function PlaceBox(box)
		local side, x, y = ns.RangeSpot(box.family)
		if box.side ~= side or box.sx ~= x or box.sy ~= y then
			box.side, box.sx, box.sy = side, x, y
			local at = box.at[side]
			box:ClearAllPoints()
			if at then box:SetPoint(at[1], box.on, "CENTER", at[2] + x * box.px, at[3] + y * box.px)
			else box:SetPoint("CENTER", box.on, "CENTER", x * box.px, y * box.px) end
		end
	end
	-- (The target frame: on its own page in from the corner, room all round to drag; else at the corner, only as far in as its
	-- marks need to show: an enemy close by walks past there.)
	local function PlaceSmall(marks)
		local box, x, y = boxes.Frame, 14, -12
		if marks and how.place and how.place() == "Frame" then x, y = 116, -28
		elseif marks and box.side == "left" then x = 80
		elseif marks and box.side == "above" then y = -28
		elseif marks and box.side == "free" then x, y = 14 + max(0, min(66, -box.sx * box.px - 50)), -12 - max(0, min(16, box.sy * box.px - 18)) end
		if small.x == x and small.y == y then return end
		small.x, small.y = x, y
		small:ClearAllPoints()
		small:SetPoint("TOPLEFT", stage, "TOPLEFT", x, y)
	end

	local stacked = {}
	local function Ground()
		local reach = 0
		wipe(stacked)
		for spell, icon in pairs(ground) do if not used[spell] then icon:Hide() end end
		for i = 1, #used do
			local spell = used[i]
			local icon, yards = GroundIcon(spell), Yards(spell)
			stacked[yards] = (stacked[yards] or 0) + 1
			icon:ClearAllPoints()
			icon:SetPoint("CENTER", world, "BOTTOMLEFT", XOf(min(FAR, yards)), GROUND + (stacked[yards] - 1) * (ICON + 3))
			local within = d <= yards
			if icon.within ~= within then
				icon.within = within
				icon.art:SetDesaturated(not within)
				local c = within and 1 or 0.6
				icon.art:SetVertexColor(c, c, c)
				icon.edge:SetColorTexture(within and 1 or 0.3, within and 0.82 or 0.3, within and 0 or 0.3, 1)
			end
			icon:Show()
			reach = max(reach, yards)
		end
		lit:SetWidth(max(1, min(d, reach) * PX))
	end
	local function Use(spell)
		if spell and spell > 0 and not used[spell] then -- (a plain distance: no icon)
			used[spell] = true
			used[#used + 1] = spell
		end
	end

	-- The settings read: each row in use, its look, spell and When.
	local function Read()
		on = ns.RangeHintPageOn()
		wipe(slots)
		wipe(ids)
		wipe(used)
		local st_of = ns.RANGE_LOOK_STYLE_OF
		for _, look in ipairs(ns.RANGE_LOOKS) do
			lookOn[look] = on and D.On(look, true) or false
			local id = st_of[look]
			if lookOn[look] and id then ids[#ids + 1] = id end
		end
		for _, slot in ipairs(ns.RANGE_ALL_PLACES) do
			local pl = pls[slot]
			pl.used = on and ns.RangePlaceOn(slot, true) or false
			if pl.used then
				slots[#slots + 1] = pl
				local when = Setting("rangePlaceWhen" .. slot)
				if when ~= pl.when then pl.upAt, pl.heldUntil, pl.wasIn, pl.kept = nil, 0, nil, false end
				pl.when = when
				pl.keep = ns.RANGE_KEEP_KEY[slot] and tonumber(Setting(ns.RANGE_KEEP_KEY[slot]))
				pl.spell = ns.RangeHintChosenSpell(slot) or ns.RangeDistance.Farthest(slot) -- (as in play: RangeHint.lua's Evaluate)
				pl.yards = Yards(pl.spell)
				pl.choice = ns.RANGE_ROW_CHOICE[slot] and Setting(ns.RANGE_ROW_CHOICE[slot])
				Use(pl.spell)
			else
				pl.show, pl.want, pl.reaches, st.targetOf[slot] = false, 0, nil, 0
			end
		end
		PlaceBox(boxes.Plate)
		PlaceBox(boxes.Frame)
		local marks = false
		for _, slot in ipairs(ns.RANGE_SLOTS_OF.Frame) do
			local pl = pls[slot]
			marks = marks or pl.used and (pl.choice == "spell" or pl.choice == "yards")
		end
		PlaceSmall(marks)
		if #used == 0 then Use(ns.RangeHintChosenSpell("page")) end
		if how.also then Use(how.also()) end
		if not held then held = min(44, Yards(ns.RangeHintChosenSpell("page")) + 8) d = held end
		lookStamp = lookStamp + 1 -- (the settings may have changed: Under you's icons drawn again)
		if lookOn.rangeLookSpell then
			markInfo.slot = ns.RangeLookHolder("rangeLookSpell")
			markInfo.spell = ns.RangeHintChosenSpell(markInfo.slot)
			ns.RangeHintDraw(markParts, markInfo)
		end
	end

	-- Icons and distances, by their rows.
	local function Marks(dt)
		local moving = false
		for _, family in ipairs(FAMILIES) do
			local box, keys = boxes[family], ns.RANGE_MARK_KEYS[family]
			local base, words = MARK_PX[family], nil
			local all, tall, any = 0, 0, false -- (how wide the row is, its tallest, one up)
			local pixel, before = ns.RangePixel(box), nil
			-- (The gap as small as the picture is, but there.)
			local gap = tonumber(Setting(keys.gap)) or 1
			if gap > 0 then gap = max(1, floor(gap * GAME_PX[family] + 0.5)) end
			local markRow = family == "You" and lookOn.rangeLookSpell and ns.RangeLookHolder("rangeLookSpell")
			local close = Setting(keys.close) -- (off: each keeps its place, up or not)
			for i, slot in ipairs(ns.RANGE_SLOTS_OF[family]) do
				local pl, icon = pls[slot], box.icons[i]
				local isIcon = pl.used and pl.choice == "spell"
				local want = isIcon and pl.show and 1 or 0
				local wide, size = 0, 0
				if isIcon then
					local out
					wide, size, out = ns.RangeIconWide(slot, base, pixel)
					if want == 1 then any, tall = true, max(tall, wide) end
					if want == 1 or not close then
						if before then all = all + ns.RangeIconGap(gap, pixel, before, out) end
						before = out
					end
					pl.along = want == 1 and all or nil
					pl.wide = wide
					if want == 1 or not close then all = all + wide end
				end
				if slot == markRow then
					if pl.k ~= want then
						pl.k = Ease(pl.k, want, dt, 0.2)
						moving = moving or pl.k ~= want
					end
					mark:SetAlpha(pl.k * (tonumber(ns.RangeIconSetting(slot, "alpha")) or 1))
					if want == 1 then
						mark.along, mark.wide = pl.along, wide
						local far, inside = pl.reaches == false, pl.reaches == true
						if mark.far ~= far or mark.inside ~= inside or mark.stamp ~= lookStamp then
							mark.far, mark.inside, mark.stamp, markInfo.far, markInfo.inside = far, inside, lookStamp, far, inside
							ns.RangeHintDraw(markParts, markInfo)
						end
						Lit(mark, slot, wide)
						local cools = ns.RangeIconSetting(slot, "cooldown") and true or false
						if cools and not mark.swipe then
							mark.swipe = CreateFrame("Cooldown", nil, mark, "CooldownFrameTemplate")
							mark.swipe:SetAllPoints(markParts.shape)
							mark.swipe:EnableMouse(false)
							if mark.swipe.SetDrawEdge then mark.swipe:SetDrawEdge(false) end
						end
						if mark.swipe and mark.cools ~= cools then
							mark.cools = cools
							if cools then mark.swipe:SetCooldown(GetTime(), 8) else mark.swipe:Clear() end
						end
						if not mark.hand then
							mark.hand = CreateFrame("Frame", nil, mark)
							mark.hand:SetAllPoints(markParts.shape)
							mark.hand:EnableMouse(true)
							mark.hand:SetScript("OnMouseUp", function() if mark:GetAlpha() > 0 then PickHere(ns.RangeLookHolder("rangeLookSpell")) end end)
						end
					end
				else
					if want == 1 and not icon then
						icon = SpellIcon(box, size)
						if family == "You" then
							icon:EnableMouse(true)
							icon:SetScript("OnMouseUp", function() if icon.k > 0 then PickHere(icon.slot) end end)
						end
						icon:SetAlpha(0)
						if box.fit then icon:SetScale(box.fit) end
						icon.k = 0
						box.icons[i] = icon
					end
					if icon then
						if icon.k ~= want then
							icon.k = Ease(icon.k, want, dt, 0.18)
							moving = moving or icon.k ~= want
							icon:SetAlpha(icon.k)
						end
						if want == 1 then
							icon.along, icon.wide, icon.slot = pl.along, wide, slot
							local red, cools = ns.RangeIconSetting(slot, "red"), ns.RangeIconSetting(slot, "cooldown") and true or false
							-- (Drawn as in the game: Under you's as the first, another place's once it has a look past the plain one.)
							local fancy = family == "You" or ns.RangeIconFancy(slot) and true or false
							if fancy and not icon.parts then
								icon.holder = CreateFrame("Frame", nil, icon)
								icon.holder:SetPoint("CENTER")
								icon.parts = MakeParts(icon.holder)
							end
							if icon.fancy ~= fancy then
								icon.fancy = fancy
								icon.edge:SetShown(not fancy)
								icon.art:SetShown(not fancy)
								if icon.holder then icon.holder:SetShown(fancy) end
							end
							local room = family == "You" and size or wide
							icon:SetSize(room, room)
							Lit(icon, slot, wide)
							if fancy then
								local far, inside = red and pl.reaches == false, pl.reaches == true
								if icon.stamp ~= lookStamp or icon.far ~= far or icon.inside ~= inside or icon.drawn ~= pl.spell then
									icon.stamp, icon.far, icon.inside, icon.drawn = lookStamp, far, inside, pl.spell
									plain.spell, plain.far, plain.inside, plain.slot, plain.px = pl.spell, far, inside, slot, base
									ns.RangeHintDraw(icon.parts, plain)
									icon.holder:SetAlpha(tonumber(ns.RangeIconSetting(slot, "alpha")) or 1)
								end
							end
							if icon.spell ~= pl.spell then
								icon.spell = pl.spell
								icon.art:SetTexture(Texture(pl.spell))
							end
							local far = red and pl.reaches == false
							icon.art:SetVertexColor(far and 0.9 or 1, far and 0.12 or 1, far and 0.12 or 1)
							if cools and not icon.swipe then
								icon.swipe = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
								icon.swipe:SetPoint("CENTER")
								icon.swipe:SetFrameLevel(icon:GetFrameLevel() + 3)
								icon.swipe:EnableMouse(false)
								if icon.swipe.SetDrawEdge then icon.swipe:SetDrawEdge(false) end
							end
							if icon.swipe then icon.swipe:SetSize(size, size) end
							if icon.swipe and icon.cools ~= cools then
								icon.cools = cools
								if cools then icon.swipe:SetCooldown(GetTime(), 8) else icon.swipe:Clear() end
							end
						end
					end
				end
				if not words and pl.used and pl.choice == "yards" and pl.show then words = pl end
			end
			if family == "You" and not markRow then mark:SetAlpha(0) end
			if not any then all = 0 end
			-- (Under you: centered on the spot, the mark one of them. One going out stays where it was.)
			if markRow and mark.along and pls[markRow].along then
				local _, x = ns.RangeIconAt(nil, mark.along, mark.wide, all, pixel)
				mark:ClearAllPoints()
				mark:SetPoint("CENTER", youHost, "CENTER", x, 0)
			end
			for _, icon in pairs(box.icons) do
				if icon.k > 0 and icon.along and pls[icon.slot].along then
					local point, x = ns.RangeIconAt(box.side, icon.along, icon.wide, all, pixel)
					icon:ClearAllPoints()
					icon:SetPoint(point, box, point, x, 0)
				end
			end
			if family ~= "You" and any then
				local fit = box.side == "above" and min(1, (ROOM[family] - (words and 14 or 0)) / tall) or 1
				if box.fit ~= fit then
					box.fit = fit
					for _, icon in pairs(box.icons) do
						icon:SetScale(fit)
						if icon.parts then ns.RangePlaceLines(icon.parts) end
						if icon.ring then Thin(icon.ring) end
					end
				end
				all, tall = all * fit, tall * fit
			end
			local want = words and 1 or 0
			box.k = Ease(box.k or 0, want, dt, 0.18)
			moving = moving or box.k ~= want
			box.words:SetAlpha(box.k)
			if words then
				local inside = words.reaches == true
				local r, g, b
				if ns.RangeDistance.Has(family) then
					if box.stepStamp ~= lookStamp then
						box.stepStamp = lookStamp
						box.steps = ns.RangeDistance.Read(family, words.slot, box.steps)
					end
					local step = ns.RangeDistance.At(box.steps, d)
					inside = step and true or false
					if step and not step.base then r, g, b = step.r, step.g, step.b end
				end
				if r then -- (one of its closer ranges')
				elseif inside and Setting(keys.inOwn) then r, g, b = Setting(keys.inR), Setting(keys.inG), Setting(keys.inB)
				elseif not inside and Setting(keys.own) then r, g, b = Setting(keys.r), Setting(keys.g), Setting(keys.b)
				else r, g, b = ns.RangeHintMarkColor(words.spell, inside) end
				box.words:SetTextColor(r, g, b)
				local near, far
				for _, stop in ipairs(Y.STOPS) do
					if d > stop then near = stop elseif not far then far = stop end
				end
				local text = Y.Words(near, far, true, Setting(keys.yText))
				if box.said ~= text then
					box.said = text
					box.words:SetText(text or "")
				end
				box.words:SetTextHeight(12 * max(0.4, tonumber(Setting(keys.ySize)) or 1) / (family == "You" and YOU_SCALE or 1))
				box.words:ClearAllPoints()
				if family == "You" then box.words:SetPoint("TOP", box, "CENTER", 0, any and -tall / 2 - 3 or 5)
				else
					local point, x, y = ns.RangeWordsAt(box.side, all, tall, Setting(keys.yAlign), 12 * max(0.4, tonumber(Setting(keys.ySize)) or 1))
					box.words:SetPoint(point, box, box.at[box.side] and point or "CENTER", x, y)
				end
			end
			if family == "Plate" then
				local over = box.side == "above" and (any and tall + 4 or 0) + (words and 14 or 0) or 0
				rig.beaconLift = (17 * PLATE_SCALE + over) / PLATE_SCALE
			end
			-- (What a drag takes hold of: the icons, or the words alone; the page's own place, while they show.)
			if box.grab then
				local wide, high = all, tall
				if not any then wide, high = words and box.words:GetStringWidth() or 0, 12 * max(0.4, tonumber(Setting(keys.ySize)) or 1) end
				-- (The words alone, lined up by an end: held where they're drawn.)
				local align, aside = words and not any and box.side ~= "left" and box.side ~= "right" and Setting(keys.yAlign), 0
				if align == "left" then aside = wide / 2 - 2 * high elseif align == "right" then aside = 2 * high - wide / 2 end
				local held_ = dragging == box
				if wide > 0 then box.wide, box.tall = wide, high end
				local show = held_ or (wide > 0 and how.place ~= nil and how.place() == family)
				if box.grab.up ~= show then
					box.grab.up = show
					box.grab:SetShown(show)
				end
				if show and (box.grab.side ~= box.side or box.grab.wide ~= box.wide or box.grab.tall ~= box.tall
					or box.grab.aside ~= aside) then
					box.grab.side, box.grab.wide, box.grab.tall, box.grab.aside = box.side, box.wide, box.tall, aside
					local mx, my = Middle(box, box.side)
					box.grab:SetSize(box.wide + 6, box.tall + 6)
					box.grab:ClearAllPoints()
					box.grab:SetPoint("CENTER", box, "CENTER", mx + aside, my)
				end
			end
		end
		return moving
	end

	-- One frame: the enemy moved, every row answered, all of it drawn. Gives whether anything still moves.
	local function Place()
		local x = XOf(d)
		mob:ClearAllPoints()
		mob:SetPoint("CENTER", world, "TOPLEFT", x, -92)
		plateHost:ClearAllPoints()
		plateHost:SetPoint("CENTER", world, "TOPLEFT", x / PLATE_SCALE, -60 / PLATE_SCALE)
		drop:ClearAllPoints()
		drop:SetPoint("BOTTOM", world, "BOTTOMLEFT", x, GROUND)
		drop:SetHeight(max(1, H - GROUND - 112))
		if how.moved then how.moved(d) end
	end
	local function Click()
		local line, rng = ns.RangeLookHolder("rangeLookClickLine"), ns.RangeLookHolder("rangeLookClickRing")
		local function Plays(slot, look)
			local pl = slot and lookOn[look] and pls[slot]
			if not pl then return false, nil end
			local reaches = d <= Yards(ns.RangeHintChosenSpell(slot))
			return ns.RangeClickPlays(Setting("rangePlaceWhen" .. slot), reaches), reaches
		end
		local lineOn, lineIn = Plays(line, "rangeLookClickLine")
		local ringOn, ringIn = Plays(rng, "rangeLookClickRing")
		if not (lineOn or ringOn) then return end
		local reaches = lineIn
		if not lineOn then reaches = ringIn end
		D.AddClick(rig, { from = bar, age = 0, line = lineOn, ring = ringOn, reaches = reaches, reachesRing = ringIn })
	end
	local function Step(_, dt)
		clock = clock + dt
		if dragging then
			local yards = not dragging.family and CursorYards()
			if dragging.family then DragSpot(dragging)
			elseif dragging.spell then
				if dragging.pressedAt and abs((GetCursorPosition()) - dragging.pressedAt) >= DRAG_FROM then dragging.pressedAt = nil end
				local stop = not dragging.pressedAt and Y.Nearest(yards, dragging.spell)
				if stop and stop ~= Yards(dragging.spell) then how.drag(dragging.spell, stop) end
			else
				held = max(NEAR, min(FAR, yards))
				d = held
			end
		elseif walkAt then
			local t = clock - walkAt
			if t >= WALK_TIME then walkAt = nil else d = WalkAt(t) end
		end
		if not walkAt and not dragging and d ~= held then d = Ease(d, held, dt, 0.05) end
		Place()
		Ground()
		-- (An attack pressed and the enemy clicked, over and over while it walks.)
		local pressed = on and walkAt and clock - pressAt >= PRESS_EVERY or stage.pressNow and on
		if pressed then pressAt = clock end
		if on and (walkAt and clock - clickAt >= CLICK_EVERY or stage.clickNow) then
			clickAt = clock
			Click()
		end
		stage.pressNow, stage.clickNow = nil, nil
		local waiting = false
		for i = 1, #slots do
			local pl = slots[i]
			if pl.when ~= "any" and ns.RANGE_BASE_OF_SLOT[pl.slot] ~= "Click" and pl.slot ~= "Click" then
				local reaches = d <= pl.yards
				local n = reaches and 0 or max(1, min(3, ceil((d - pl.yards) / 4)))
				local press = ns.RANGE_PRESS_WHEN[pl.when]
				if pressed and press and (pl.when == "pressin") == reaches then pl.heldUntil = clock + ns.RangeMomentTime(pl.keep) end
				pl.show, pl.want = ns.RangeWhenShows(pl, pl.when, false, true, not reaches, reaches and "in range" or "out of range", reaches, n,
					clock, pl.keep)
				if press and pl.show and pl.when == "pressout" then pl.want = 3 end
				pl.reaches = reaches
				st.targetOf[pl.slot] = pl.want
				if pl.heldUntil > clock or pl.kept then waiting = true end
			end
		end
		st.target, st.has, st.dt = st.targetOf.You, on, dt
		local moving = D.Advance(st, dt, ids)
		for i = 1, #slots do
			local pl = slots[i]
			if pl.reaches ~= nil and not ns.RANGE_PRESS_WHEN[pl.when] then
				local isIn = pl.reaches and not pl.kept
				if isIn and st.wasInOf[pl.slot] == false and pl.when ~= "leave" then D.Arrive(st, pl.slot) end
				st.wasInOf[pl.slot] = isIn
			end
		end
		st.wasIn = st.wasInOf.You
		local ripple = lookOn.rangeLookRippleYou and (st.targetOf[D.RowOf.RippleYou] or 0) > 0
		D.Pulse(st, ripple)
		local r, g, b = D.Color()
		D.DrawYou(rig, st, Want, 1, r, g, b)
		rig.plate:Show()
		for id in pairs(plateOut) do plateOut[id] = (st.targetOf[D.RowOf[id]] or 0) > 0 end
		D.DrawPlate(rig, st, Want, 1, r, g, b, plateOut)
		D.You.DrawFrame(small.rig, st, Want, 1, r, g, b)
		D.DrawEdges(rig, st, Want, 1, r, g, b)
		D.ClicksAge(rig, dt)
		D.DrawClick(rig, Want, 1, r, g, b)
		if Marks(dt) then moving = true end
		-- The game's Self Highlight, and the camera easing back or turning.
		local selfWant = lookOn.rangeLookSelfHighlight and st.targetOf.Self > 0 and 1 or 0
		selfK = Ease(selfK, selfWant, dt, 0.2)
		for part, t in pairs(selfs) do t:SetAlpha(D.Part(part) and selfK or 0) end
		local breathe = lookOn.rangeLookBreathe and st.targetOf[D.RowOf.Breathe] > 0
		local lean = lookOn.rangeLookLean and st.targetOf[D.RowOf.Lean] > 0
		local camWant = (breathe or lean) and 1 or 0
		stage.cam = lookOn.rangeLookLean and "lean" or "breathe"
		if camK ~= camWant or stage.camDrawn ~= stage.cam then
			stage.camDrawn = stage.cam
			camK = Ease(camK, camWant, dt, 0.5)
			local k = camK * camK * (3 - 2 * camK)
			world:SetScale(lookOn.rangeLookBreathe and 1 - 0.08 * k or 1)
			world:SetPoint("CENTER", stage, "CENTER", lookOn.rangeLookLean and -16 * k or 0, 0)
		end
		return moving or waiting or ripple or walkAt ~= nil or dragging ~= nil or d ~= held or selfK ~= selfWant or camK ~= camWant
			or st.rippleYou > 0 or st.flash > 0 or st.flashYou > 0 or st.flashFrame > 0 or st.clawing or D.ClicksFlying(rig)
	end
	-- (At rest a few frames after the last change: the still things settle.)
	local quiet = 0
	ns.SetOnUpdate(driver, function(_, elapsed)
		if dragging and not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then dragging = nil end
		if D.Fresh(Step, nil, min(0.05, elapsed)) then quiet = 0 else quiet = quiet + 1 end
		if quiet > 3 then driver:Hide() end
	end, function() driver:Hide() end)
	function stage.Wake()
		quiet = 0
		driver:Show()
	end

	-- What the page calls -----------------------------------------------------------------------------------------------
	-- A setting changed: read again, and drawn till it rests. show: a slot whose look only shows for a moment, played once.
	function stage.Changed(show)
		Read()
		if show and not walkAt then
			local when = Setting("rangePlaceWhen" .. show)
			if ns.RANGE_BASE_OF_SLOT[show] == "Click" or show == "Click" then
				if clock - clickAt > 0.8 then stage.clickNow = true end
			elseif ns.RANGE_PRESS_WHEN[when] then
				stage.pressNow = true
			elseif when == "arrive" or when == "leave" then
				stage.Walk()
			end
		end
		stage.Wake()
	end
	function stage.Walk(off)
		walkAt = not off and clock or nil
		pressAt, clickAt = clock - PRESS_EVERY + 1, clock - CLICK_EVERY + 0.5
		stage.Wake()
	end
	function stage.Walking() return walkAt ~= nil end
	-- (The tests' and the page shots': the enemy put there, everything as it settles.)
	function stage.At(yards, seconds)
		walkAt, held, d = nil, yards, yards
		Read()
		for _ = 1, floor((seconds or 2) / 0.05) do D.Fresh(Step, nil, 0.05) end
	end
	function stage.Distance() return d end
	stage.seconds = WALK_TIME
	stage.rig, stage.state, stage.rows, stage.boxes, stage.ground, stage.small, stage.driver = rig, st, pls, boxes, ground, small, driver

	-- The enemy's handle, over it and its line down to the ground.
	local handle = CreateFrame("Frame", nil, world)
	handle:SetPoint("TOPLEFT", plateHost, "CENTER", -44, 10)
	handle:SetPoint("BOTTOMRIGHT", mob, "BOTTOMRIGHT", 28, -14)
	handle:SetFrameLevel(world:GetFrameLevel() + 4)
	handle:EnableMouse(true)
	handle:SetScript("OnMouseDown", function() StartDrag({}) end)
	handle:SetScript("OnMouseUp", StopDrag)
	handle:SetScript("OnEnter", function()
		GameTooltip:SetOwner(handle, "ANCHOR_TOP")
		GameTooltip:SetText(L["Drag it closer or farther."], 1, 0.82, 0)
		GameTooltip:Show()
	end)
	handle:SetScript("OnLeave", function() GameTooltip:Hide() end)
	stage.handle = handle
	stage:SetScript("OnShow", function() figure:Face() end)
	return stage
end

-- Your screen, small, over the picture while Under you's spot is set: its middle's two lines, you, and the row where it is; drag
-- it, or click where it goes. how: { spells(list) fills list with each icon's spell (none: a dot for another look), get() gives
-- x, y in pixels from the middle and how far the screen goes each way, set(x, y) }.
-- Cost: drawn as the page is; a frame loop only while it's dragged.
function ns.MakeRangeScreen(picture, how)
	local W, H = picture.width, picture.height
	local screen = CreateFrame("Frame", nil, picture.fx)
	screen:SetAllPoints(picture.fx)
	screen:SetFrameLevel(picture.fx:GetFrameLevel() + 40)
	screen:EnableMouse(true)
	screen:Hide()
	local function Fill(sub, r, g, b, a)
		local t = screen:CreateTexture(nil, "BACKGROUND", nil, sub)
		t:SetColorTexture(r, g, b, a)
		return t
	end
	Fill(-8, 0.04, 0.05, 0.06, 1):SetAllPoints()
	local ground = Fill(-7, 0.1, 0.13, 0.15, 1)
	ground:SetPoint("CENTER")
	local up, across = Fill(-6, 1, 1, 1, 0.2), Fill(-6, 1, 1, 1, 0.12)
	up:SetPoint("CENTER")
	across:SetPoint("CENTER")
	local you = ns.VisionPreviewUnit(screen, "player", 16, 0.35, 0.6, 1)
	you:SetPoint("CENTER")
	local row = CreateFrame("Frame", nil, screen)
	row:SetSize(1, 1)
	row:SetFrameLevel(screen:GetFrameLevel() + 6)
	local icons, spells = {}, {}
	local words = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	words:SetPoint("BOTTOMLEFT", screen, "BOTTOMLEFT", 12, 8)
	words.searchSkip = true
	local SIZE, MIDDLE = 12, 3 -- (an icon; how near the middle line it's held by it, the picture's px)
	local a = 1 -- (the screen's pixels in one of the picture's)
	function screen.Draw()
		local x, y, halfW, halfH = how.get()
		a = max(1, 2 * halfH / H, 2 * halfW / (W - 20))
		ground:SetSize(2 * halfW / a, 2 * halfH / a)
		up:SetSize(1, 2 * halfH / a)
		across:SetSize(2 * halfW / a, 1)
		up:SetColorTexture(1, x == 0 and 0.82 or 1, x == 0 and 0 or 1, x == 0 and 0.8 or 0.2)
		across:SetColorTexture(1, y == 0 and 0.82 or 1, y == 0 and 0 or 1, y == 0 and 0.8 or 0.12)
		row:ClearAllPoints()
		row:SetPoint("CENTER", screen, "CENTER", x / a, y / a)
		wipe(spells)
		how.spells(spells)
		local count = max(1, #spells)
		-- (The gap as big to the icons as in the game, but there; whole pixels, so all are even.)
		local pixel, keep = ns.RangePixel(row), (ns.db or ns.DEFAULTS)[ns.RANGE_MARK_KEYS.You.gap]
		local gap, size = tonumber(keep) or 1, ns.RangeWhole(SIZE, pixel)
		local _, real = ns.RangeIconWide("You", 24, pixel)
		if gap > 0 then gap = max(1, floor(gap * size / max(1, real) + 0.5)) end
		local step = size + (gap + 2 * floor(ns.RangeLineOut(pixel) / pixel + 0.5)) * pixel
		local left = -ns.RangeWhole((count - 1) * step / 2, pixel)
		for i = 1, count do
			local icon = icons[i]
			if not icon then
				icon = SpellIcon(row, SIZE)
				icons[i] = icon
			end
			if spells[i] then
				icon.art:SetTexture(Texture(spells[i]))
				icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			else
				icon.art:SetTexture(ns.HELP_DISC)
				icon.art:SetTexCoord(0, 1, 0, 1)
			end
			icon.edge:SetShown(spells[i] ~= nil)
			icon.art:SetVertexColor(1, spells[i] and 1 or 0.82, spells[i] and 1 or 0)
			icon:SetSize(size, size)
			icon:SetPoint("CENTER", row, "CENTER", left + (i - 1) * step, 0)
			icon:Show()
		end
		for i = count + 1, #icons do icons[i]:Hide() end
		words:SetText(("%d, %d"):format(x, y))
	end
	local driver = CreateFrame("Frame", nil, screen)
	driver:Hide()
	local wasX, wasY
	local function Follow()
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return driver:Hide() end
		local cx, cy = GetCursorPosition()
		if cx == wasX and cy == wasY then return end
		wasX, wasY = cx, cy
		local mx, my = screen:GetCenter()
		if not mx then return end
		local scale = screen:GetEffectiveScale()
		local x, y = cx / scale - mx, cy / scale - my
		if abs(x) < MIDDLE then x = 0 end
		if abs(y) < MIDDLE then y = 0 end
		local _, _, halfW, halfH = how.get()
		how.set(floor(max(-halfW, min(halfW, x * a)) + 0.5), floor(max(-halfH, min(halfH, y * a)) + 0.5))
	end
	ns.SetOnUpdate(driver, Follow, function() driver:Hide() end)
	screen:SetScript("OnMouseDown", function()
		wasX, wasY = nil, nil
		driver:Show()
		Follow()
	end)
	screen:SetScript("OnMouseUp", function() driver:Hide() end)
	screen:SetScript("OnHide", function() driver:Hide() end)
	screen:SetScript("OnShow", function() if you.Face then you:Face() end end)
	screen.driver, screen.row, screen.icons, screen.words = driver, row, icons, words -- (the tests')
	return screen
end
end) -- (ns.Module "visions")
