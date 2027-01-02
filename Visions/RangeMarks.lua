-- Cinematic: Range Vision's spell icons and distances (Tools/range-vision-menu-plan.md): one for each row that picked one, as
-- many as you like, on the target's nameplate, its frame, or under you. (Every other look is held by one row,
-- Visions/RangeLooks.lua. Under you's first icon row stays Range Hint's own mark, Visions/RangeHint.lua: here only its cooldown.)
-- When each shows, its spell and whether it's in range: the rows' own answers (ns.RangeState.places), nothing asked again.
-- Cost: nothing with none picked (no events, no frames made). Shown: drawn when an answer, a setting or a plate changes; the
-- cooldown read when the game says one changed; a distance asked 4 times a second, 4 questions at most for all of them. Per
-- frame: only the icons sliding together, half a second as one comes or goes; the fades, the swipe and the glow are the game's
-- own animations.
local _, ns = ...
ns.Module("visions", function()
local DEFAULTS = ns.DEFAULTS
local Y = ns.RangeYards
local FAMILIES = { "You", "Plate", "Frame" }
for _, family in ipairs(FAMILIES) do
	if family ~= "You" then
		DEFAULTS["rangeIcon" .. family .. "Size"] = 1
		DEFAULTS["rangeIcon" .. family .. "Red"], DEFAULTS["rangeIcon" .. family .. "Cooldown"] = true, true
	end
	-- (The ready glow; and Close the gaps, as the Cooldown Manager's: the shown icons together, centered. Off: each keeps its place.)
	DEFAULTS["rangeIcon" .. family .. "Flash"], DEFAULTS["rangeIcon" .. family .. "Close"] = true, true
	DEFAULTS["rangeIcon" .. family .. "Gap"] = 1 -- (between two icons, in the screen's pixels)
	-- (Where they sit, by the bar or the portrait: a side, or "free", the user's own spot, that far from its middle.)
	if family ~= "You" then
		DEFAULTS["rangeSpot" .. family] = family == "Plate" and "above" or "right"
		DEFAULTS["rangeSpot" .. family .. "X"], DEFAULTS["rangeSpot" .. family .. "Y"] = 0, 0
		DEFAULTS["rangeSpot" .. family .. "OffX"], DEFAULTS["rangeSpot" .. family .. "OffY"] = 0, 0 -- (moved from its side, pixels)
	end
	-- (A distance's colors: the page's till it has its own.)
	local yards = "rangeYards" .. family
	DEFAULTS[yards .. "Size"] = 1
	DEFAULTS[yards .. "Text"] = "range" -- ("20–25 yd"; "over": "> 20 yd"; "bare": "> 20", RangeYards.lua's Words)
	DEFAULTS[yards .. "Align"] = "center" -- (the side that stays put as the words change: "left", "center" or "right")
	DEFAULTS[yards .. "Own"], DEFAULTS[yards .. "InOwn"] = false, false
	DEFAULTS[yards .. "R"], DEFAULTS[yards .. "G"], DEFAULTS[yards .. "B"] = 1, 0.82, 0
	DEFAULTS[yards .. "InR"], DEFAULTS[yards .. "InG"], DEFAULTS[yards .. "InB"] = 0.36, 0.72, 1
end
local KEYS = {} -- [family] = its settings' names, joined once
for _, family in ipairs(FAMILIES) do
	local icon, yards = "rangeIcon" .. family, "rangeYards" .. family
	KEYS[family] = { size = family == "You" and "rangeHintScale" or icon .. "Size", red = family == "You" and "rangeHintRed" or icon .. "Red",
		cooldown = family == "You" and "rangeHintCooldown" or icon .. "Cooldown", flash = icon .. "Flash", close = icon .. "Close", gap = icon .. "Gap",
		ySize = yards .. "Size", yText = yards .. "Text", yAlign = yards .. "Align", own = yards .. "Own",
		r = yards .. "R", g = yards .. "G", b = yards .. "B", inOwn = yards .. "InOwn", inR = yards .. "InR", inG = yards .. "InG",
		inB = yards .. "InB", spot = family ~= "You" and "rangeSpot" .. family or nil,
		spotX = "rangeSpot" .. family .. "X", spotY = "rangeSpot" .. family .. "Y",
		offX = family ~= "You" and "rangeSpot" .. family .. "OffX" or nil, offY = family ~= "You" and "rangeSpot" .. family .. "OffY" or nil }
end
ns.RANGE_MARK_KEYS = KEYS
local PX = { You = 24, Plate = 26, Frame = 22 } -- (an icon at 100%)
local GAP = 3 -- (the words' off the icons)
local RED = { 0.9, 0.12, 0.12 } -- (as an action button's out of range)

local function Get(family, name) -- (an icon's own settings: ns.RangeIconSetting, Visions/RangeHint.lua)
	local key = KEYS[family][name]
	local db = ns.db
	local value = db and db[key]
	if value == nil then value = DEFAULTS[key] end
	return value
end

-- Where a family's marks sit: its side ("right", "left", "above", "below", "on" or "free"), and how far off it (free: off the
-- bar's or the portrait's middle).
local SIDES = { right = true, left = true, above = true, below = true, on = true, free = true }
ns.RANGE_SPOT_SIDES = { "right", "left", "above", "below", "on" }
function ns.RangeSpot(family)
	if family == "You" then return nil, 0, 0 end
	local side = Get(family, "spot")
	if not SIDES[side] then side = DEFAULTS[KEYS[family].spot] end
	if side ~= "free" then return side, tonumber(Get(family, "offX")) or 0, tonumber(Get(family, "offY")) or 0 end
	return side, tonumber(Get(family, "spotX")) or 0, tonumber(Get(family, "spotY")) or 0
end
-- How they stand on their side, the game's and the page's picture alike: away from the bar or the portrait. An icon's point
-- on the box and how far across its middle goes (along: how wide what's before it is, gaps and all; wide: its own; all: the
-- whole row's; pixel: one of the screen's, a middle row starts on a whole one); then the words' (all 0: no icon up; tall: the
-- tallest).
local ICON_POINT = { above = "BOTTOM", below = "TOP" }
function ns.RangeIconAt(side, along, wide, all, pixel)
	local x = along + wide / 2
	if side == "left" then x = x - all elseif side ~= "right" then x = x - ns.RangeWhole(all / 2, pixel) end
	return ICON_POINT[side] or "CENTER", x
end
-- (align, px: the words' and their size. Left and right: that end of the room the longest words take in the middle, so the
-- words stay about where they were. Beside the icons they start there anyway.)
local ENDS = { left = "LEFT", right = "RIGHT" }
function ns.RangeWordsAt(side, all, tall, align, px)
	local up = all > 0
	if side == "right" then return "LEFT", up and all + GAP or 0, 0 end
	if side == "left" then return "RIGHT", up and -all - GAP or 0, 0 end
	local at = ENDS[align]
	local x = at and (align == "left" and -2 or 2) * px or 0
	if side == "above" then return at and "BOTTOM" .. at or "BOTTOM", x, up and tall + 5 or 0 end
	if side == "below" then return at and "TOP" .. at or "TOP", x, up and -tall - 5 or 0 end
	if up then return at and "TOP" .. at or "TOP", x, -tall / 2 - 4 end
	return at or "CENTER", x, 0
end
-- An icon's room in its row: its size, and its background's edge round it; then how far a border stands out past that. All in
-- whole pixels, as ns.RangeHintDraw draws them.
function ns.RangeIconWide(slot, px, pixel)
	local size = ns.RangeWhole(px * math.max(0.3, tonumber(ns.RangeIconSetting(slot, "scale")) or 1), pixel)
	local back, lined = ns.RangeIconSetting(slot, "back"), ns.RangeIconSetting(slot, "border") ~= "none"
	if back == "none" then return size, size, lined and ns.RangeLineOut(pixel) or 0 end
	return size + 2 * ns.RangeWhole(tonumber(ns.RangeIconSetting(slot, "pad")) or 0, pixel), size, 0
end
-- The gap between two icons (gap: the setting's, in pixels): their borders keep clear of each other.
function ns.RangeIconGap(gap, pixel, before, out) return math.max(0, math.floor((tonumber(gap) or 1) + 0.5)) * pixel + before + out end
local spots = { Plate = {}, Frame = {} } -- (read with the settings; a change places the box again)

-- What's picked: rows[family] = { spells = {slot...}, yards = {slot...} }, read at each settings change.
local rows, any, anyYards, anyPlate = {}, false, false, false
for _, family in ipairs(FAMILIES) do rows[family] = { spells = {}, yards = {} } end
local function ReadRows()
	any, anyYards, anyPlate = false, false, false
	for family, spot in pairs(spots) do
		local side, x, y = ns.RangeSpot(family)
		if spot.side ~= side or spot.x ~= x or spot.y ~= y then
			spot.side, spot.x, spot.y, spot.moved = side, x, y, true
		end
	end
	local on = ns.RangeHintOn()
	for _, family in ipairs(FAMILIES) do
		local r = rows[family]
		wipe(r.spells)
		wipe(r.yards)
		for _, slot in ipairs(on and ns.RANGE_SLOTS_OF[family] or {}) do
			if ns.RangePlaceOn(slot) then
				local db = ns.db
				local value = db and db[ns.RANGE_ROW_CHOICE[slot]]
				if value == nil then value = DEFAULTS[ns.RANGE_ROW_CHOICE[slot]] end
				local list = value == "spell" and r.spells or value == "yards" and r.yards or nil
				if list then
					list[#list + 1] = slot
					any = true
					if value == "yards" then anyYards = true end
					if family == "Plate" then anyPlate = true end
				end
			end
		end
	end
end

-- The pieces -----------------------------------------------------------------------------------------------------------
local boxes = {} -- [family] = its holder, its icons and its words
local Draw -- (below)
local function Fade(frame)
	local up, down = frame:CreateAnimationGroup(), frame:CreateAnimationGroup()
	local a = up:CreateAnimation("Alpha")
	a:SetFromAlpha(0)
	a:SetToAlpha(1)
	a:SetDuration(0.15)
	local b = down:CreateAnimation("Alpha")
	b:SetFromAlpha(1)
	b:SetToAlpha(0)
	b:SetDuration(0.2)
	down:SetScript("OnFinished", function()
		frame:Hide()
		if frame.at then Draw() end -- (an icon: its place in the line is free now)
	end)
	frame.up, frame.down = up, down
end
local function Put(frame, on, now) -- (now: no fade)
	if on then
		if frame.on then return false end
		frame.on = true
		frame.down:Stop()
		frame:Show()
		if not now then frame.up:Play() end
		return true
	elseif frame.on then
		frame.on = false
		frame.up:Stop()
		if now then frame:Hide() else frame.down:Play() end
	elseif now and frame:IsShown() then
		frame.down:Stop()
		frame:Hide()
	end
	return false
end
-- The ready glow: the action bar's own, a burst (30 pictures in 0.7 s), then its loop a moment. Made at an icon's first.
local function Sheet(icon, atlas, size, seconds, loops)
	local t = (icon.over or icon):CreateTexture(nil, "OVERLAY", nil, 2)
	t:SetPoint("CENTER")
	t:SetSize(size, size)
	t:Hide()
	if not pcall(t.SetAtlas, t, atlas) then return nil end
	local group = t:CreateAnimationGroup()
	local ok, flip = pcall(group.CreateAnimation, group, "FlipBook")
	if not (ok and flip and flip.SetFlipBookFrames) then return nil end
	flip:SetFlipBookRows(6)
	flip:SetFlipBookColumns(5)
	flip:SetFlipBookFrames(30)
	flip:SetFlipBookFrameWidth(0)
	flip:SetFlipBookFrameHeight(0)
	flip:SetDuration(seconds)
	flip:SetOrder(1)
	if loops then
		group:SetLooping("REPEAT")
	end
	t.group, t.share = group, size
	return t
end
-- (Hidden, not only see-through: a player's shot had its sparks on a red icon, 2026-12-28. Not reproduced: see-through hid it
-- in game too, run q5f2d; hiding is only the surer way.)
local function Glow(icon, on)
	if not on then
		if icon.burst then
			icon.burst.group:Stop()
			icon.loop.group:Stop()
			icon.burst:Hide()
			icon.loop:Hide()
			icon.glowing = nil
		end
		return
	end
	if icon.burst == nil then
		icon.burst = Sheet(icon, "UI-HUD-ActionBar-Proc-Start-Flipbook", 1, 0.7) or false
		icon.loop = icon.burst and Sheet(icon, "UI-HUD-ActionBar-Proc-Loop-Flipbook", 1, 1, true) or false
		if not icon.loop then icon.burst = false end
		if icon.burst then
			icon.burst.group:SetScript("OnFinished", function()
				icon.burst:Hide()
				if not icon.glowing then return end
				icon.loop:Show()
				icon.loop.group:Play()
				local token = icon.glowing
				C_Timer.After(1.2, function() if icon.glowing == token then Glow(icon, false) end end)
			end)
		end
	end
	if not icon.burst then return end
	local size = icon.px or icon:GetWidth()
	icon.burst:SetSize(size * 150 / 54, size * 150 / 54)
	icon.loop:SetSize(size * 76 / 54, size * 76 / 54)
	Glow(icon, false)
	icon.glowing = GetTime()
	icon.burst:Show()
	icon.burst.group:Play()
end
-- When it plays, every icon by this one rule (the first had a copy of its own): the same spell on the same enemy went from out
-- of range to in, on an icon that shows in range by its When. One up only out of range glowed by chance, when it was still up
-- its least time as you came in (the user, 2026-12-29: "sometimes the icons glow when i walk out of range"). An empty answer
-- between is no answer. Asked once a draw for every row, drawn or not: a row hidden as you came in doesn't glow later.
local GLOWS = { always = true, ["in"] = true, arrive = true }
function ns.RangeIconGlows(when) return GLOWS[when] or false end
local wasIn, wasSpell, came = {}, {}, {} -- [row] = its last answer about this enemy, the spell it was for, just came in
local function Arrivals()
	local places = ns.RangeState.places
	for _, family in ipairs(FAMILIES) do
		for _, slot in ipairs(rows[family].spells) do
			local pl = places[slot]
			came[slot] = pl.reaches == true and wasIn[slot] == false and wasSpell[slot] == pl.spell
			if pl.reaches ~= nil then wasIn[slot], wasSpell[slot] = pl.reaches, pl.spell end
		end
	end
end
local function ReadyGlow(icon, slot, up) -- (icon: what it's drawn on; up: it shows now)
	local pl = ns.RangeState.places[slot]
	if not (up and GLOWS[pl.when] and ns.RangeIconSetting(slot, "flash")) or pl.reaches == false then Glow(icon, false)
	elseif came[slot] then Glow(icon, true) end
end
-- (Drawn by Range Hint's own code, as Under you's first icon: its border, background, opacity, tint, round and glow. A player,
-- 2026-12-29: only the first had them. The nameplate's and the target frame's too, once one has a look past the plain icon.)
local function Dressed(icon)
	icon.holder = CreateFrame("Frame", nil, icon)
	icon.holder:SetPoint("CENTER")
	icon.dress = ns.RangeHintMakeParts(icon.holder)
end
local function MakeIcon(box, family)
	local icon = CreateFrame("Frame", nil, box)
	icon:EnableMouse(false)
	icon:Hide()
	icon.over = CreateFrame("Frame", nil, icon) -- (the ready glow's)
	icon.over:SetPoint("CENTER")
	icon.over:SetSize(1, 1)
	icon.over:SetFrameLevel(icon:GetFrameLevel() + 4)
	if family == "You" then
		Dressed(icon)
		icon.parts, icon.art = icon.dress, icon.dress.shape
		Fade(icon)
		return icon
	end
	local edge = icon:CreateTexture(nil, "BACKGROUND")
	icon.edge = edge
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(0, 0, 0, 0.8)
	icon.art = icon:CreateTexture(nil, "ARTWORK")
	icon.art:SetAllPoints()
	icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon.plain = icon.art
	Fade(icon)
	return icon
end
-- One on the nameplate or the target frame: plain, or drawn as Under you's.
local function Dress(icon, fancy)
	if (icon.parts ~= nil) == fancy then return end
	if fancy and not icon.dress then Dressed(icon) end
	icon.parts = fancy and icon.dress or nil
	icon.art = fancy and icon.dress.shape or icon.plain
	icon.plain:SetShown(not fancy)
	icon.edge:SetShown(not fancy)
	icon.holder:SetShown(fancy)
	icon.spell, icon.stamp, icon.far = nil, nil, nil -- (drawn afresh)
end
local function Swipe(owner, over)
	local swipe = CreateFrame("Cooldown", nil, owner, "CooldownFrameTemplate")
	swipe:SetAllPoints(over)
	swipe:EnableMouse(false)
	if swipe.SetDrawEdge then swipe:SetDrawEdge(false) end
	if swipe.SetDrawBling then swipe:SetDrawBling(false) end
	return swipe
end
-- The game's own cooldown of a spell on a swipe, secret in a fight or not (Frames.lua's way: its duration takes a secret).
local function SetCooldown(swipe, spell)
	local length = C_Spell and C_Spell.GetSpellCooldownDuration
	if length and swipe.SetCooldownFromDurationObject then
		-- (The global cooldown left out: the icon would flash at every attack.)
		local ok, object = pcall(length, spell, true)
		if ok and type(object) ~= "nil" then
			pcall(swipe.SetCooldownFromDurationObject, swipe, object, true)
			return
		end
	end
	local info = C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spell)
	local start, duration = info and info.startTime, info and info.duration
	if not info and GetSpellCooldown then start, duration = GetSpellCooldown(spell) end
	if type(start) == "number" and not (issecretvalue and (issecretvalue(start) or issecretvalue(duration))) and duration and duration > 1.5 then
		swipe:SetCooldown(start, duration)
	else
		swipe:Clear()
	end
end

-- A frame for the nameplate's marks. With an addon in that draws its own debuffs there: of the one kind the game lets hang on
-- them, rule forever.auracontainer.who-may-hang-on-it (a client without it: an ordinary one).
local function Hanger(parent)
	if ns.PlateOwnDebuffs then
		local ok, made = pcall(CreateFrame, "Frame", nil, parent, "DisableUntrustedLayoutScriptsTemplate")
		if ok and made then return made end
	end
	return CreateFrame("Frame", nil, parent)
end
-- Where each family's icons and words go: its box, set in place. nil: nowhere now (no plate, no frame).
local function BoxOf(family)
	local box = boxes[family]
	if box then return box end
	local parent = UIParent
	if family == "Frame" then
		-- (Hidden and faded with the target frame. Its children can't be made in a fight: after it.)
		if InCombatLockdown() then return nil end
		local frame = _G.TargetFrame
		local holder = frame and frame.TargetFrameContainer
		local portrait = holder and holder.Portrait or frame and frame.portrait or _G.TargetFramePortrait
		if not (portrait and ns.Reachable and ns.Reachable(portrait)) then return nil end
		parent, boxes.portrait = frame, portrait
	elseif family == "You" then
		parent = _G.CinematicRangeHint or UIParent
	end
	box = family == "Plate" and Hanger(parent) or CreateFrame("Frame", nil, parent)
	box:SetSize(1, 1)
	box:EnableMouse(false)
	box:Hide()
	box.icons, box.words = {}, {}
	boxes[family] = box
	if family == "Frame" then box:SetFrameLevel(parent:GetFrameLevel() + 20) end -- (over the portrait, set on it)
	return box
end
-- By the portrait. Left: past the frame's far end (its art starts 157 from the portrait's middle, TargetFrame.xml). Below: beside
-- the buffs, which end short of the portrait (where they are is the game's secret, rule
-- forever.targetframe.aura-container-place-secret); under the target of target's little frame with that on.
local FRAME_AT = { right = { "LEFT", "RIGHT", 16, 0 }, left = { "RIGHT", "LEFT", -138, 0 }, above = { "BOTTOM", "TOP", 0, 10 },
	below = { "TOP", "BOTTOM", 0, -9 }, on = { "CENTER", "CENTER", 0, 0 } }
local TOT_LOWER = 56
local function FramePlace(box)
	local spot = spots.Frame
	local low = spot.side == "below" and GetCVarBool and GetCVarBool("showTargetOfTarget") and TOT_LOWER or 0
	if box.placed and not spot.moved and box.low == low then return end
	box.placed, spot.moved, box.low = true, false, low
	local at = FRAME_AT[spot.side]
	box:ClearAllPoints()
	if at then box:SetPoint(at[1], boxes.portrait, at[2], at[3] + spot.x, at[4] - low + spot.y)
	else box:SetPoint("CENTER", boxes.portrait, "CENTER", spot.x, spot.y) end
end
-- The plate's own icons there: your debuffs over the bar, crowd control past the level box, its marker, elite mark and buffs to
-- the left. The marks go past them (a player, 2026-12-28: "moins de 5 m" on the debuffs); with none up they stay where they were.
-- Hung on the game's row, so they follow it (run q5f2d: allowed, in a fight too). A row the Layout tab hangs elsewhere, or one
-- that's hidden: as if empty.
-- Cost: asked as the marks are placed, and when one of the target's rows changes size (its hook does nothing for other plates).
local rowPlate, rowHooked = setmetatable({}, { __mode = "kv" }), setmetatable({}, { __mode = "k" })
local ROW_GAP = 6
local function Read(frame, method)
	local ok, value = pcall(frame[method], frame)
	if not ok or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end
-- (An answer the game hides: taken as up.)
local function Up(frame)
	if not frame or Read(frame, "IsShown") == false then return false end
	local alpha = Read(frame, "GetAlpha")
	return alpha == nil or alpha > 0.05
end
local function Holds(frame, method)
	if not Up(frame) then return false end
	local size = Read(frame, method)
	return size == nil or size > 3 -- (an empty row is 0.8)
end
local function LayoutPart(key)
	if not (ns.PlateLayoutActive and ns.PlateLayoutActive() and ns.PlateLayoutFor and ns.PlateLayoutPart) then return nil end
	return ns.PlateLayoutPart(ns.PlateLayoutFor(ns.PlateLayoutKindOf and ns.PlateLayoutKindOf("target")), key)
end
-- (Beside the bar still: hung on nothing else, level, and not pulled in over it. way: 1 right of the bar, -1 left. within: put
-- inside the bar's end counts, as what hangs on it is still past the bar: the Layout tab's compact plate.)
local ON_BAR = { health = true, healthBar = true } -- (healthBar: Name in bar's debuffs, missed at first, run q9251)
local function Beside(key, way, within)
	local part = LayoutPart(key)
	if not part then return true end
	local there = not part.to or within and ON_BAR[part.to] and part.side == (way > 0 and "inright" or "inleft")
	return there and (tonumber(part.y) or 0) == 0 and (tonumber(part.x) or 0) * way >= 0
end
-- (Moved down there still counts: PlateRow sees whether they still reach past where the marks stand.)
local function StillOver()
	local part = LayoutPart("debuffs")
	if not part then return true end
	local over = not part.to or (part.to == "name" or ON_BAR[part.to]) and type(part.side) == "string" and part.side:find("^above")
	return over and true or false
end
local RowChanged
local function Watch(frame, plate, a, b)
	if not frame then return end
	rowPlate[frame] = plate
	if rowHooked[frame] then return end
	rowHooked[frame] = true
	pcall(ns.TimedHookScript, "Visions/RangeMarks.lua", frame, a, RowChanged)
	if b then pcall(ns.TimedHookScript, "Visions/RangeMarks.lua", frame, b, RowChanged) end
end
-- What the marks hang on instead of the bar, how far off it, and how much higher they stand for it; nil: the bar, as ever.
-- (box: a frame of ours, for its scale; gap: what they leave over the bar with no row there.)
local function PlateRow(plate, side, box, gap)
	local uf = plate.UnitFrame
	local auras = uf and uf.AurasFrame
	if not auras or Read(auras, "IsShown") == false then return nil end
	if side == "above" then
		local row = auras.DebuffListFrame
		Watch(row, plate, "OnSizeChanged")
		-- (Crowd control in the middle of the debuffs, Plates/PlateLayout.lua: bigger than the row they're in.)
		local crowd = ns.PlateCrowdHeight and ns.PlateCrowdHeight(auras)
		if not Up(row) or not StillOver() or not (crowd or Holds(row, "GetHeight")) then return nil end
		local tall = Read(row, "GetHeight") or 25
		local mine, its = Read(box, "GetEffectiveScale"), Read(row, "GetEffectiveScale")
		local scale = mine and its and mine > 0 and its / mine or 1
		local more = math.max(0, (crowd or 0) - tall) * scale
		-- (The game's own gap under the row, a setting of its nameplates.)
		local cvar = _G.NamePlateConstants and _G.NamePlateConstants.DEBUFF_PADDING_CVAR
		local pad = cvar and tonumber(GetCVar(cvar)) or 0
		-- (Moved down on the Layout tab, by 1 px too: it was taken as gone from there, 2026-12-30. Down so far that the marks
		-- clear it where they stand: the bar.)
		local part = LayoutPart("debuffs")
		local down = math.min(0, part and tonumber(part.y) or 0) * scale
		local over = (tall + pad) * scale + more + ROW_GAP - gap + down
		if down < 0 and over <= 0 then return nil end
		return row, more + ROW_GAP, math.max(0, over)
	elseif side == "right" then
		local level = Beside("level", 1, true)
		local crowd, stun = auras.CrowdControlListFrame, auras.LossOfControlFrame
		local icon = stun and stun.AuraItemFrame
		Watch(crowd, plate, "OnSizeChanged")
		Watch(icon, plate, "OnShow", "OnHide") -- (a player's: its frame keeps its size with none up)
		if not level then return nil end
		local part = LayoutPart("crowd")
		if Holds(crowd, "GetWidth") and Beside("crowd", 1) and not (part and part.center) then return crowd, ROW_GAP, 0 end
		if icon and Up(stun) and Up(icon) then return stun, ROW_GAP, 0 end
	elseif side == "left" then
		-- (Marker, elite mark, buffs: each hung on the one before, a hidden one taking no room. The buffs stand 5 off.)
		if Read(uf, "IsShowOnlyName") or not (Beside("marker", -1, true) and Beside("elite", -1, true)) then return nil end
		if Up(auras.BuffListFrame) and Beside("buffs", -1) then return auras.BuffListFrame, 4, 0 end
		if uf.ClassificationFrame then return uf.ClassificationFrame, 10, 0 end
	end
end
-- How far under the bar its cast bar reaches, 18 at least (the game's Medium; to 29 at Huge, more on a plate drawn bigger).
local function CastBelow(box, bar)
	local setup = _G.NamePlateSetupOptions
	local tall = setup and tonumber(setup.castBarHeight)
	if not tall then return 18 end
	tall = tall + (tonumber(setup.castBarToHealthBarSpacing) or 2) + (setup.spellNameInsideCastBar and 0 or tonumber(setup.castIconHeight) or 0)
	local mine, its = Read(box, "GetEffectiveScale"), Read(bar, "GetEffectiveScale")
	return math.max(18, tall * (mine and its and mine > 0 and its / mine or 1))
end
-- How wide one of the plate's frames is in ours; 0: not up.
local function Wide(box, frame)
	if not (frame and Holds(frame, "GetWidth")) then return 0 end
	local mine, its = Read(box, "GetEffectiveScale"), Read(frame, "GetEffectiveScale")
	return (Read(frame, "GetWidth") or 25) * (mine and its and mine > 0 and its / mine or 1)
end
-- Another addon's own debuffs over the bar, in place of the game's (Better Blizz Plates, Support/BetterBlizzPlates.lua): that row,
-- how high over the bar it starts, how tall a line of it is, in ours, and how many lines; nil: none. Its size is the game's
-- secret, so whether a debuff is up can't be asked: marks hung there all the time ride up as one lands.
-- Cost: as the marks are placed, a few field reads.
local THEIR_GAP = 3 -- (an empty row stands off the bar already; never lower than with no such addon, so clear of the name)
local function OwnRow(plate, box)
	local row, foot, tall, lines
	if ns.PlateOwnDebuffs then row, foot, tall, lines = ns.PlateOwnDebuffs(plate) end
	if not row then return nil end
	local mine, its = Read(box, "GetEffectiveScale"), Read(row, "GetEffectiveScale")
	local scale = mine and its and mine > 0 and its / mine or 1
	return row, foot * scale, tall * scale, lines or 1
end
-- The marks moved over the bar, dragged there or off a side: the debuffs' row while they would lie on it there, how far off it
-- they go, and how much higher that is; nil: their spot (none up, beside them, over them already, or not over the bar).
-- (A player, 2026-12-30: a dragged distance on the debuffs; then one moved off its side, B332. box.down, box.toLeft, box.toRight:
-- how far the marks reach from what they hang by, Reach below. base: what a side's marks hang on past the bar's end.)
-- Cost: as PlateRow's, and only for marks moved up over the bar.
local function FreeRow(plate, box, side, base)
	local spot, bar = spots.Plate, box.bar
	if not (bar and box.down) or spot.y <= 0 then return nil end
	local mine, its = Read(box, "GetEffectiveScale"), Read(bar, "GetEffectiveScale")
	local scale = mine and its and mine > 0 and its / mine or 1
	local top = (Read(bar, "GetHeight") or 20) * scale / 2
	local half = (Read(bar, "GetWidth") or 0) * scale / 2
	local x, y = spot.x, spot.y
	if side == "below" then y = y - top - CastBelow(box, bar) end
	if y - (side == "below" and box.down / 2 or 0) <= top then return nil end
	if side == "right" then x = x + half + 10 + (box.far ~= bar and Wide(box, box.far) or 0) + Wide(box, base)
	elseif side == "left" then
		local uf = plate.UnitFrame
		x = x - half - 10 - Wide(box, uf and uf.RaidTargetFrame) - Wide(box, uf and uf.ClassificationFrame)
			- (base and base ~= uf.ClassificationFrame and Wide(box, base) or 0)
	end
	local own, foot, tall, lines = OwnRow(plate, box)
	if own then
		-- (Another addon's: over an empty row they stand where they were put, or 3 over it, and ride up as a debuff lands; clear of
		-- one line of each already, or under the row (where the name is): left alone. How wide it is can't be asked: all along the bar.)
		local over = y - box.down - top - foot
		local high = (side == "right" or side == "left") and 2 * box.down or box.tall -- (side by side there)
		if over >= tall * lines or over + high <= 0 or half > 0 and (x + box.toRight <= -half or x - box.toLeft >= half) then return nil end
		local off = math.max(THEIR_GAP, over)
		return own, off, tall + off - over
	end
	local row, off, over = PlateRow(plate, "above", box, 0)
	if not row then return nil end
	-- (Hung on the bar, Name in bar's: no name under them. Moved up on the Layout tab: that much higher.)
	local part = LayoutPart("debuffs")
	local theirs = Read(row, "GetEffectiveScale")
	local by = mine and theirs and mine > 0 and theirs / mine or 1
	local lift = part and ON_BAR[part.to] and 0 or box.lift
	local rise = top + lift + over + math.max(0, part and tonumber(part.y) or 0) * by - (y - box.down)
	if rise <= ROW_GAP then return nil end -- (over them already)
	-- (Beside them: by the row's width and the end it's lined up with. Crowd control in it, or a width kept secret: all along
	-- the bar.)
	local wide = Read(row, "GetWidth")
	if half > 0 then
		local left, right = -half, half
		if wide and not (ns.PlateCrowdHeight and ns.PlateCrowdHeight(plate.UnitFrame.AurasFrame)) then
			local align, x = part and part.align, (part and tonumber(part.x) or 0) * by
			wide = wide * by
			if align == "center" then left = -wide / 2 elseif align == "right" then left = half - wide end
			left = left + x
			right = left + wide
		end
		if x + box.toRight <= left or x - box.toLeft >= right then return nil end
	end
	return row, off, rise
end
-- Above, with such a row: it, how far off it, how much higher the marks stand for it, with one line of debuffs in it.
local function TheirRow(plate, box)
	local row, foot, tall = OwnRow(plate, box)
	if not row then return nil end
	local rest = box.lift + box.gap
	local off = math.max(THEIR_GAP, rest - foot)
	return row, off, math.max(0, foot + tall + off - rest)
end
-- What the marks hang on now: the row (nil: the bar), how far off it, how much higher for it, whether they were lifted onto it
-- from where they were moved, and what they'd hang on past the bar's end, and how far off that.
local function RowFor(plate, box)
	local spot = spots.Plate
	local side = spot.side
	if side == "above" then
		-- (Moved down onto the bar: under the debuffs there, not on them.)
		if spot.y < 0 and box.lift + box.gap + spot.y + (box.tall or 13) / 2 <= 0 then return nil end
		local theirs, up, rise = TheirRow(plate, box)
		if theirs then return theirs, up, rise end
		return PlateRow(plate, side, box, box.gap)
	end
	local base, off
	if side == "right" or side == "left" then base, off = PlateRow(plate, side, box, box.gap) end
	local row, up, rise = FreeRow(plate, box, side, base)
	if row then return row, up, rise, true, base, off end
	return base, off, base and 0 or nil, false, base, off
end
-- The same for the looks on the plate (Visions/RangeLooks.lua): how much higher the beacon stands over your debuffs; what each
-- arrow hangs on past the bar's end (nil: the bar), and how far in it goes there. (2026-12-28: they lay on those icons.)
-- Cost: asked as they're hung on a plate, and when one of its rows changes size.
function ns.RangePlateOver(plate, holder)
	return (select(3, PlateRow(plate, "above", holder, ROW_GAP))) or 0
end
function ns.RangePlateEnd(plate, side, holder)
	local row, off = PlateRow(plate, side, holder, ROW_GAP)
	if not row then return nil, 0 end
	local buffs = side == "left" and plate.UnitFrame.AurasFrame.BuffListFrame
	if buffs then Watch(buffs, plate, "OnSizeChanged") end
	-- (Left, with nothing there: the empty row's own 6 off the bar taken back.)
	return row, side == "left" and not (row == buffs and Holds(buffs, "GetWidth")) and 10 - off or 0
end
local function PlatePlace(box)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	if not plate or not (ns.Reachable and ns.Reachable(plate)) then return false end
	local spot = spots.Plate
	if box.plate == plate and not spot.moved then return true end
	local bar, lift, far = ns.RangePlateBar(plate)
	if not bar then return false end
	box:ClearAllPoints()
	box.gap = lift > 0 and 14 or 6 -- (clear of the name: at 6 they touched it, run q1a6a)
	local side, ok = spot.side
	local dx, dy = spot.x, spot.y -- (moved from its side; free: from the bar's middle)
	box.bar, box.lift, box.far = bar, lift, far
	local row, off, over, lifted, base, baseOff = RowFor(plate, box)
	if row then
		if lifted then
			-- (Its middle is what it's hung by: over a perch on the row, as far across as you put it.)
			local perch = box.perch
			if not perch then
				perch = Hanger(box:GetParent())
				perch:SetSize(1, 1)
				perch:EnableMouse(false)
				box.perch = perch
			end
			perch:ClearAllPoints()
			-- (Off a side: that far past the same end.)
			local from, to, on, x = "LEFT", "RIGHT", bar, dx
			if side == "right" then from, on, x = "RIGHT", base or far, dx + (base and baseOff or 10)
			elseif side == "left" then to, on, x = "LEFT", base or bar, dx - (base and baseOff or 10) end
			ok = pcall(perch.SetPoint, perch, "LEFT", on, from, x, 0) and pcall(perch.SetPoint, perch, "RIGHT", on, to, from == to and x + 1 or x, 0)
				and pcall(perch.SetPoint, perch, "BOTTOM", row, "TOP", 0, off) and pcall(box.SetPoint, box, "CENTER", perch, "BOTTOM", 0, box.down)
		elseif side == "above" then
			ok = pcall(box.SetPoint, box, "LEFT", bar, "LEFT", dx, 0) and pcall(box.SetPoint, box, "RIGHT", bar, "RIGHT", dx, 0)
				and pcall(box.SetPoint, box, "BOTTOM", row, "TOP", 0, off + math.max(dy, -math.min(ROW_GAP, off))) -- (moved down: no further than onto them)
		elseif side == "left" then ok = pcall(box.SetPoint, box, "RIGHT", row, "LEFT", dx - off, dy)
		else ok = pcall(box.SetPoint, box, "LEFT", row, "RIGHT", off + dx, dy) end
		if not ok then
			row, off, over, base = nil, nil, nil, nil
			box:ClearAllPoints()
		end
	end
	box.row, box.off, box.over, box.base = row, off, over or 0, base
	if row then -- (hung above)
	elseif side == "above" then ok = pcall(box.SetPoint, box, "BOTTOM", bar, "TOP", dx, lift + box.gap + dy)
	elseif side == "below" then ok = pcall(box.SetPoint, box, "TOP", bar, "BOTTOM", dx, dy - CastBelow(box, bar)) -- (its cast bar between)
	elseif side == "left" then ok = pcall(box.SetPoint, box, "RIGHT", bar, "LEFT", dx - 10, dy)
	elseif side == "right" then ok = pcall(box.SetPoint, box, "LEFT", far, "RIGHT", 10 + dx, dy)
	else ok = pcall(box.SetPoint, box, "CENTER", bar, "CENTER", dx, dy) end
	if not ok then return false end
	box.plate, spot.moved = plate, false
	return true
end

-- How far the marks reach down and to each side of what they hang by (ns.RangeIconAt, ns.RangeWordsAt); the box placed again
-- when that changed and they're moved. (The words by their size, not their letters: "< 5 yd" to "10–15 yd" doesn't move them.)
local function Reach(box, side, all, high, words)
	if all == 0 and words == 0 then return end
	local tall = all > 0 and high + (words > 0 and 5 + words or 0) or words
	local down = all > 0 and high / 2 + (words > 0 and 4 + words or 0) or words / 2
	local half = math.max(all / 2, words * 2)
	local toLeft, toRight = half, half
	if side == "below" then down = tall
	elseif side == "right" or side == "left" then
		down = math.max(high, words) / 2
		local wide = all + (words > 0 and words * 4 + (all > 0 and GAP or 0) or 0)
		toLeft, toRight = side == "left" and wide or 0, side == "right" and wide or 0
	end
	if box.down == down and box.toLeft == toLeft and box.toRight == toRight and box.tall == tall then return end
	box.down, box.toLeft, box.toRight, box.tall = down, toLeft, toRight, tall
	if side ~= "free" and spots.Plate.y == 0 then return end
	box.plate = nil
	PlatePlace(box)
end

-- Drawing ----------------------------------------------------------------------------------------------------------------
local textures = {}
local function Icon(spell)
	local file = textures[spell]
	if not file then
		file = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell) or GetSpellTexture and GetSpellTexture(spell)
		textures[spell] = file
	end
	return file or 134400 -- (the question mark)
end
local cooldowns = false -- (a cooldown on screen now)
local near, far, known = nil, nil, false -- (how far the target was last found: Y.Bracket's)
local function Distance(family) return Y.Words(near, far, known, Get(family, "yText")) end
local markSwipe
local stats = { draws = 0, ticks = 0, slides = 0 }
ns.rangeMarksStats = stats -- (the speed bench)

-- Under you's first icon, Range Hint's own mark, is on screen: due and its Show in here, or still fading. (The rest stand
-- beside it till it's gone; it was till it was no longer due: they jumped onto it as it faded, 2026-12-28.)
local function MarkUp()
	local state, first = ns.RangeState, rows.You.spells[1]
	return first ~= nil and first == state.markRow and (state.markUp or state.out and ns.RangeVisionHere(first)) and true or false
end

-- Whether more of Under you's stands beside that first icon: another icon, or a distance.
function ns.RangeMarkBeside() return #rows.You.spells > 1 or #rows.You.yards > 0 end

-- One of Under you's further icons, drawn as the first is (or another place's with a look past the plain one): only when its
-- spell, its answer or a setting changed.
local lookStamp = 0 -- (one more at each settings change)
local plain = { plain = true }
local function DrawYou(icon, slot, px, spell, far, inside)
	if icon.stamp == lookStamp and icon.spell == spell and icon.far == far and icon.inside == inside then return end
	icon.stamp, icon.spell, icon.far, icon.inside = lookStamp, spell, far, inside -- (stamp nil: another pixel size, below)
	plain.spell, plain.far, plain.inside, plain.slot, plain.px = spell, far, inside, slot, px
	icon.wide = ns.RangeHintDraw(icon.parts, plain)
	icon.holder:SetAlpha(tonumber(ns.RangeIconSetting(slot, "alpha")) or 1)
end

-- The icons in their line. One that just came up stands in its place at once, the others slide there (the Cooldown Manager's
-- Close the gaps, at its pace). A frame's OnUpdate, up only while one moves. Cost: a point a sliding icon a frame.
local SLIDE_RATE = 12 -- (share of the way left, a second)
local sliding = {} -- [icon, or MARK for Range Hint's own] = true
local MARK = { x = 0 }
local slider
local function PutAcross(icon, x)
	icon.x = x
	if icon == MARK then return ns.RangeMarkAcross(x) end
	icon:ClearAllPoints()
	icon:SetPoint(icon.point, icon.box, icon.point, x, 0)
end
local function Slide(_, elapsed)
	stats.slides = stats.slides + 1
	local k = math.min(1, elapsed * SLIDE_RATE)
	for icon in pairs(sliding) do
		local left = icon.goal - icon.x
		if math.abs(left) < 0.5 then
			sliding[icon] = nil
			PutAcross(icon, icon.goal)
		else
			PutAcross(icon, icon.x + left * k)
		end
	end
	if not next(sliding) then slider:Hide() end
end
-- (side: its row's; moved to another, it stands there at once.)
local function GoTo(icon, point, box, x, now, side)
	local moved = icon.point ~= point or icon.box ~= box or icon.side ~= side
	icon.point, icon.box, icon.side = point, box, side
	if now or moved or not icon.x then
		sliding[icon] = nil
		icon.goal = x
		if moved or icon.x ~= x then PutAcross(icon, x) end
		return
	end
	if icon.goal == x then return end
	icon.goal = x
	if not slider then
		slider = CreateFrame("Frame")
		slider:Hide()
		ns.TimedSetScript("Visions/RangeMarks.lua", slider, "OnUpdate", Slide)
	end
	sliding[icon] = true
	slider:Show()
end
-- Range Hint's own mark back on the spot, once it's off the screen: with no row beside it.
local function MarkHome()
	if ns.RangeState.markUp then return end
	sliding[MARK] = nil
	MARK.x, MARK.goal, MARK.up = 0, 0, false
	ns.RangeMarkAcross(0)
end
-- One gap between any two, however big each is and whatever is round it. Under you: centered on the spot, Range Hint's own mark
-- one of them; a row kept from before that (rangeHintNudge): the first one up on the spot, the rest to its right. Gives how wide the row is and how tall its tallest, 0 with none up.
local function Line(family, box, spells, side, close, markOn, fresh, pixel)
	local you, markRow = family == "You", ns.RangeState.markRow
	local gap = Get(family, "gap")
	local kept = you and (tonumber(ns.GetDB().rangeHintNudge) or 0) > 0
	local all, tall, any_, first = 0, 0, false, nil
	for pass = 1, 2 do
		local along, before = 0, nil -- (before: how far the last one's border stands out)
		for i, slot in ipairs(spells) do
			local mark = you and slot == markRow
			local icon = not mark and box.icons[i] or nil
			local there = mark and markOn or icon and icon:IsShown()
			if there or not close then
				local wide, _, out = ns.RangeIconWide(slot, PX[family], pixel)
				if pass == 1 and there then any_, tall = true, math.max(tall, wide) end
				if mark and markOn then wide = ns.RangeWhole(ns.RangeState.wide or wide, pixel) end -- (with its words)
				if before then along = along + ns.RangeIconGap(gap, pixel, before, out) end
				first = first or wide
				before = out
				if pass == 2 and there then
					local point, x = ns.RangeIconAt(side, along, wide, all, pixel)
					if kept then x = along + (wide - first) / 2 end
					if mark then GoTo(MARK, point, box, x, fresh or not MARK.up)
					else
						GoTo(icon, point, box, x, fresh or icon.new, side)
						icon.new = nil
					end
				end
				along = along + wide
			end
		end
		all = along
	end
	if you then
		MARK.up = markOn
		if not markOn then MarkHome() end
	end
	if not any_ then return 0, 0 end
	return all, tall
end

-- The distance's color: its closest range you're inside (Visions/RangeDistance.lua), else the row's own two.
local function Color(line, family, from)
	local Ranges, inside = ns.RangeDistance, from.reaches == true
	local cr, cg, cb
	if Ranges.Has(family) then
		local step = Ranges.Inside(family, from)
		if step == nil and line.cr then return end -- (no answer yet: as it was)
		inside = step and true or false
		if step and not step.base then cr, cg, cb = step.r, step.g, step.b end
	end
	if cr == nil then
		if inside and Get(family, "inOwn") then cr, cg, cb = Get(family, "inR"), Get(family, "inG"), Get(family, "inB")
		elseif not inside and Get(family, "own") then cr, cg, cb = Get(family, "r"), Get(family, "g"), Get(family, "b")
		else cr, cg, cb = ns.RangeHintMarkColor(from.spell, inside) end
	end
	if cr == line.cr and cg == line.cg and cb == line.cb then return end
	line.cr, line.cg, line.cb = cr, cg, cb
	line.text:SetTextColor(cr, cg, cb)
end

-- One family's row of icons and its line of words. Gives how high it stands (the plate's beacon goes over it).
local function DrawFamily(family, foe, here)
	local r = rows[family]
	local box = (#r.spells > 0 or #r.yards > 0) and foe and here and BoxOf(family) or nil
	if box and family == "Plate" and not PlatePlace(box) then box = nil end
	if box and family == "Frame" and ns.IsLeftAlone and ns.IsLeftAlone("TargetFrame") then box = nil end
	if box and family == "Frame" then FramePlace(box) end
	local side = family ~= "You" and spots[family].side or nil
	local old = boxes[family]
	if not box then
		if old then
			-- (pairs, here and below: a row whose icon was never made, Under you's first always, is a hole that ended ipairs. The
			-- icons after it stayed up, and faded out on the next enemy: B284, 2026-12-28.)
			for _, icon in pairs(old.icons) do Put(icon, false, true) Glow(icon, false) end
			for _, words in ipairs(old.words) do Put(words, false, true) end
			old:Hide()
			old.plate = nil
		end
		if family == "You" then MarkHome() end
		return 0
	end
	local fresh = not box:IsShown()
	if family == "You" and not box.set then
		box.set = true
		box:SetPoint("CENTER", ns.RangeHintSpotFrame or _G.CinematicRangeHint or UIParent, "CENTER", 0, 0)
	end
	box:Show()
	local places, state = ns.RangeState.places, ns.RangeState
	local close, pixel = Get(family, "close"), ns.RangePixel(box)
	local markOn = family == "You" and MarkUp()
	-- (In a line, in the page's order, over the middle; those not up now leave no hole.)
	for i, slot in ipairs(r.spells) do
		local pl = places[slot]
		local icon = box.icons[i]
		local mark = family == "You" and slot == state.markRow -- (Range Hint's own)
		local show = pl.show and pl.spell and not mark and ns.RangeVisionHere(slot) and true or false
		if show and not icon then
			icon = MakeIcon(box, family)
			box.icons[i] = icon
		end
		if icon then
			if show then
				local wide, size = ns.RangeIconWide(slot, PX[family], pixel)
				if family ~= "You" then Dress(icon, ns.RangeIconFancy(slot) and true or false) end
				local room = family ~= "You" and wide or size -- (by a side, its background stands off it too)
				if icon.px ~= size or icon.room ~= room then
					icon.px, icon.room = size, room
					icon:SetSize(room, room)
				end
				if icon.pixel ~= pixel then
					icon.pixel, icon.stamp = pixel, nil
					if icon.edge then
						local out = ns.RangeLineOut(pixel)
						icon.edge:SetPoint("TOPLEFT", -out, out)
						icon.edge:SetPoint("BOTTOMRIGHT", out, -out)
					end
				end
				local red, cools = ns.RangeIconSetting(slot, "red"), ns.RangeIconSetting(slot, "cooldown")
				-- (An attack pressed too far: its row has no answer of its own.)
				local far = red and (pl.reaches == false or pl.onPress and pl.when == "pressout") or false
				if icon.parts then DrawYou(icon, slot, PX[family], pl.spell, far, pl.reaches == true)
				elseif icon.spell ~= pl.spell then
					icon.spell = pl.spell
					icon.art:SetTexture(Icon(pl.spell))
				end
				if not icon.parts and icon.far ~= far then
					icon.far = far
					if far then icon.art:SetVertexColor(RED[1], RED[2], RED[3]) else icon.art:SetVertexColor(1, 1, 1) end
				end
				icon.cools = cools
				if cools then
					if not icon.swipe then
						icon.swipe = Swipe(icon, icon.over)
						icon.swipe:SetFrameLevel(icon:GetFrameLevel() + 3)
					end
					if icon.swiped ~= size then
						icon.swiped = size
						icon.swipe:ClearAllPoints()
						icon.swipe:SetPoint("CENTER")
						icon.swipe:SetSize(size, size)
					end
					icon.swipe:SetAlpha(tonumber(ns.RangeIconSetting(slot, "alpha")) or 1)
					SetCooldown(icon.swipe, pl.spell)
				elseif icon.swipe then
					icon.swipe:Clear()
				end
				cooldowns = cooldowns or cools and true or false
			end
			if show and not icon:IsShown() then icon.new = true end
			Put(icon, show)
			if icon:IsShown() then icon.at = i end -- (one fading out keeps its place till it's gone: the others slid over it)
			ReadyGlow(icon, slot, show)
		end
	end
	for i, icon in pairs(box.icons) do
		if i > #r.spells then Put(icon, false, true) Glow(icon, false) end
	end
	local all, high = Line(family, box, r.spells, side, close, markOn, fresh, pixel)
	-- (The distance: one line however many rows show it, in the first one's color.)
	local line = box.words[1]
	local from
	for _, slot in ipairs(r.yards) do
		local pl = places[slot]
		if not from and pl.show and ns.RangeVisionHere(slot) then from = pl end
	end
	if from and not line then
		line = CreateFrame("Frame", nil, box)
		line:SetSize(1, 1)
		line:Hide()
		line.text = line:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		line.text:SetShadowOffset(1, -1)
		line.text:SetShadowColor(0, 0, 0, 1)
		Fade(line)
		box.words[1] = line
		line.file, line.px = line.text:GetFont()
	end
	if line then
		if from then
			local px = math.floor(math.min(120, (line.px or 12) * 1.1 * math.max(0.3, tonumber(Get(family, "ySize")) or 1)) + 0.5)
			if line.size ~= px then
				line.size = px
				line.text:SetFont(line.file, px, "OUTLINE")
			end
			line.from = from
			Color(line, family, from)
			line.text:SetText(Distance(family) or "")
			line.text:ClearAllPoints()
			if side then
				local point, x, y = ns.RangeWordsAt(side, all, high, Get(family, "yAlign"), px)
				line.text:SetPoint(point, box, side ~= "on" and side ~= "free" and point or "CENTER", x, y)
			-- (Under the first icon, as the page's picture has it: it was beside it, on it when long.)
			elseif MarkUp() then line.text:SetPoint("TOP", _G.CinematicRangeHint, "BOTTOM", -(tonumber(ns.GetDB().rangeHintNudge) or 0), -4)
			else line.text:SetPoint("TOP", box, "BOTTOM", 0, all > 0 and -high / 2 - 4 or 6) end
		end
		Put(line, from ~= nil)
	end
	if family == "Plate" then Reach(box, side, all, high, from and line.size or 0) end
	local tall = (all > 0 and high + 5 or 0) + (from and line.size + 3 or 0)
	if side and side ~= "above" then return 0 end -- (nothing of it over the bar)
	return tall > 0 and tall + (box.gap or 6) - 6 + (box.over or 0) + (side and math.max(0, spots[family].y) or 0) or 0
end

-- Range Hint's own mark's cooldown (Under you's first icon).
local function MarkCooldown()
	local state, parts = ns.RangeState, ns.RangeHintParts
	local on = #rows.You.spells > 0 and state.out and state.spell and parts and ns.RangeIconSetting(state.markRow, "cooldown") and true or false
	if on then
		markSwipe = markSwipe or Swipe(parts.holder, parts.shape)
		cooldowns = true
		SetCooldown(markSwipe, state.spell)
		markSwipe:Show()
	elseif markSwipe then
		markSwipe:Hide()
	end
end

-- Its ready glow, as the other icons' (it had none, so some icons flashed and the first never did, 2026-12-28). On a frame over
-- its picture, made at its first; faded with it.
local markGlow
local function MarkGlow(here)
	local state, parts = ns.RangeState, ns.RangeHintParts
	local slot = state.markRow
	local up = here and parts and rows.You.spells[1] == slot and state.out and state.spell and state.foe and ns.RangeVisionHere(slot) and true or false
	if up and came[slot] and not markGlow then
		markGlow = CreateFrame("Frame", nil, parts.holder)
		markGlow:SetAllPoints(parts.shape)
		markGlow:EnableMouse(false)
	end
	if markGlow then ReadyGlow(markGlow, slot, up) end
end

local events = CreateFrame("Frame")
local heard = {}
local function Hear(event, on)
	if (heard[event] or false) == on then return end
	heard[event] = on
	if on then pcall(events.RegisterEvent, events, event) else events:UnregisterEvent(event) end
end
local drawnAny = false
function Draw()
	if not any and not drawnAny then return end
	stats.draws = stats.draws + 1
	drawnAny = any
	cooldowns = false
	local state = ns.RangeState
	local frame = _G.CinematicRangeHint
	local here = frame ~= nil and frame:IsVisible() -- (CineMode's own row for all of Range Vision)
	if anyYards and state.foe and not known then near, far, known = Y.Bracket() end
	Arrivals()
	DrawFamily("You", state.foe, here)
	MarkCooldown()
	MarkGlow(here)
	local high = DrawFamily("Plate", state.foe, here)
	DrawFamily("Frame", state.foe, here)
	if high ~= (ns.rangeMarksUp or 0) then
		ns.rangeMarksUp = high
		if ns.RangeLooksKick then ns.RangeLooksKick() end -- (the beacon, over them)
	end
	Hear("SPELL_UPDATE_COOLDOWN", cooldowns)
	Hear("PLAYER_REGEN_ENABLED", any and not boxes.Frame and (#rows.Frame.spells > 0 or #rows.Frame.yards > 0))
end
ns.RangeMarksKick = Draw
-- One of the plate's rows changed: placed again only if that moves the marks (one more debuff in the row doesn't).
function RowChanged(frame)
	if ns.RangeLooksRow then ns.RangeLooksRow(rowPlate[frame]) end -- (the beacon and the arrows)
	local box = boxes.Plate
	if not (box and box.plate and box:IsShown()) or rowPlate[frame] ~= box.plate then return end
	local row, off, over, _, base = RowFor(box.plate, box)
	if row == box.row and base == box.base and math.abs((off or 0) - (box.off or 0)) < 0.5 and math.abs((over or 0) - box.over) < 0.5 then return end
	box.plate = nil
	Draw()
end
-- (The Layout tab moved something: the marks placed again.)
function ns.RangePlateMoved()
	if ns.RangeLooksPlateMoved then ns.RangeLooksPlateMoved() end
	if not (boxes.Plate and boxes.Plate.plate) then return end
	boxes.Plate.plate = nil
	Draw()
end
-- (Another addon set up its own debuffs on a nameplate, or took them off: Support/BetterBlizzPlates.lua.)
function ns.RangePlateTheirs(unitFrame)
	local box = boxes.Plate
	local plate = box and box.plate
	if not plate or plate.UnitFrame ~= unitFrame or spots.Plate.side ~= "above" and spots.Plate.y <= 0 or not box:IsShown() then return end
	if RowFor(plate, box) == box.row then return end
	box.plate = nil
	Draw()
end
-- (Crowd control came into the debuffs' row, or left it: Plates/PlateLayout.lua.)
function ns.RangePlateCrowd(auras) if auras.DebuffListFrame then RowChanged(auras.DebuffListFrame) end end
-- Whether the distance has to be asked (a row shows one, or would): Range Hint's slow watch then runs on.
function ns.RangeMarksTicks() return anyYards end
function ns.RangeMarksTick()
	if not (anyYards and ns.RangeState.foe) then return end
	stats.ticks = stats.ticks + 1
	Y.NextCheck(GetTime())
	-- (Its closer ranges: no event for them.)
	for _, family in ipairs(FAMILIES) do
		local line = ns.RangeDistance.Has(family) and boxes[family] and boxes[family].words[1]
		if line and line.on then Color(line, family, line.from) end
	end
	local nearNow, farNow, knownNow = Y.Bracket()
	if nearNow == near and farNow == far and knownNow == known then return end
	near, far, known = nearNow, farNow, knownNow
	for _, family in ipairs(FAMILIES) do
		local line = boxes[family] and boxes[family].words[1]
		if line and line.on then line.text:SetText(Distance(family) or "") end
	end
end
function ns.RangeMarksNewTarget()
	near, far, known = nil, nil, false
	wipe(wasIn)
	if markGlow then Glow(markGlow, false) end
	for _, family in ipairs(FAMILIES) do
		local box = boxes[family]
		if box then
			box.plate = nil
			if box.words[1] then box.words[1].cr = nil end
			for _, icon in pairs(box.icons) do Glow(icon, false) end
		end
	end
end
local hooked = false
function ns.RangeMarksRefresh()
	lookStamp = lookStamp + 1
	ns.RangeDistance.Refresh()
	ReadRows()
	if any and not hooked and _G.CinematicRangeHint then
		hooked = true
		ns.TimedHookScript("Visions/RangeMarks.lua", _G.CinematicRangeHint, "OnShow", Draw)
		ns.TimedHookScript("Visions/RangeMarks.lua", _G.CinematicRangeHint, "OnHide", Draw)
	end
	Hear("NAME_PLATE_UNIT_ADDED", anyPlate)
	Hear("NAME_PLATE_UNIT_REMOVED", anyPlate)
	Draw()
	if not any then Hear("SPELL_UPDATE_COOLDOWN", false) end
end
ns.TimedSetScript("Visions/RangeMarks.lua", events, "OnEvent", function(_, event, unit)
	if event == "SPELL_UPDATE_COOLDOWN" then
		for _, family in ipairs(FAMILIES) do
			local box = boxes[family]
			for _, icon in pairs(box and box.icons or {}) do
				if icon.on and icon.swipe and icon.cools then SetCooldown(icon.swipe, icon.spell) end
			end
		end
		if markSwipe and markSwipe:IsShown() and ns.RangeState.spell then SetCooldown(markSwipe, ns.RangeState.spell) end
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then return Draw() end
	-- (Only your target's plate matters; an answer the game hides may be it.)
	local ok, same = pcall(UnitIsUnit, unit, "target")
	if ok and (issecretvalue and issecretvalue(same) or ns.Flag(same)) then
		if boxes.Plate then boxes.Plate.plate = nil end
		Draw()
	end
end)
ns.rangeMarkBoxes = boxes -- (the tests)
function ns.RangeMarkGlow() return markGlow end
function ns.RangeMarksSlider() return slider end
end) -- (ns.Module "visions")
