-- The Style hub's Personal Resource Style page: how the game's personal resource
-- display (the bars under your character) looks. Its health and power bars'
-- texture, border and background, the health bar's color, each bar's
-- width and height, and your class resource's size. When the bars come up: the UI
-- Manager's Personal Resources page and the Standard Frames grid
-- (PersonalResources.lua, Frames.lua).
-- Its parts are found by their fields (they differ a little between
-- clients); /cine debug plates lists them.

local _, ns = ...
local CreateFrame, hooksecurefunc = ns.TimedFile("Style/PersonalStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.prdStyle = false            -- the page's switch (off: these defaults, whatever it's set to; off to start, the game's look: StylePages.lua's STYLE_GAME_OFF)
DEFAULTS.prdTexture = "general"      -- the bars' fill: "game" or a texture (ns.StyleTexturePath; general: General's)
DEFAULTS.prdBorder = "general"       -- their border: "game", "none", "thin", "thick", "custom" (general: General's)
DEFAULTS.prdBorderSize = 1           -- ...the line's thickness, in pixels
DEFAULTS.prdBorderR, DEFAULTS.prdBorderG, DEFAULTS.prdBorderB = 0, 0, 0 -- ...its color
DEFAULTS.prdBack = 0.5               -- ...the dark behind them, with a border of ours (thin, none)
DEFAULTS.prdHealthColor = "game"     -- the health bar: "game", "class" or "custom" (prdHealthR/G/B)
DEFAULTS.prdHealthR, DEFAULTS.prdHealthG, DEFAULTS.prdHealthB = 0.2, 0.8, 0.4
DEFAULTS.prdGradient = "off"         -- the health bar's gradient: "off", "shade" (a darker one of its color) or "on" (prdGradR/G/B)
DEFAULTS.prdGradR, DEFAULTS.prdGradG, DEFAULTS.prdGradB = 0.1, 0.1, 0.1
DEFAULTS.prdGradDir = "right"        -- ...which way it goes: "right" (its color at the left), "left" or "down" (at the top)
DEFAULTS.prdPowerGradient = "off"    -- the power bar's, as prdGradient (prdPowerGradR/G/B, prdPowerGradDir)
DEFAULTS.prdPowerGradR, DEFAULTS.prdPowerGradG, DEFAULTS.prdPowerGradB = 0.05, 0.05, 0.2
DEFAULTS.prdPowerGradDir = "right"
DEFAULTS.prdManaGradient = "off"     -- the mana bar's own (ours on retail, a druid's second one on WoW Forever): the power bar's till 2026-12-25 (Migrations.lua's personalManaGradV1)
DEFAULTS.prdManaGradR, DEFAULTS.prdManaGradG, DEFAULTS.prdManaGradB = 0.05, 0.05, 0.2
DEFAULTS.prdManaGradDir = "right"
DEFAULTS.prdHealthHeight = 1         -- the health bar's height, times the game's
DEFAULTS.prdPowerHeight = 1          -- the power bar's, times the game's
DEFAULTS.prdHealthWidth = 1          -- the health bar's width, times the game's, about its middle
DEFAULTS.prdPowerWidth = 1           -- the power bar's, times the game's
DEFAULTS.prdManaWidth = 1            -- our mana bar's, times the game's power bar's
DEFAULTS.prdFormMana = true          -- a druid's second mana bar (WoW Forever, in a form) dressed as the others; off for who had the page on before it was (Migrations.lua's personalFormV1)
DEFAULTS.prdFormHeight = 1           -- ...its height, times the game's
DEFAULTS.prdFormWidth = 1            -- ...its width, times the game's
-- (Each width in pixels on screen instead, its Unit "px": <key>Px.)
for _, key in ipairs({ "prdHealthWidth", "prdPowerWidth", "prdManaWidth", "prdFormWidth" }) do
	DEFAULTS[key .. "Unit"] = "pct"
	DEFAULTS[key .. "Px"] = 0
end
DEFAULTS.prdPiecesScale = 1          -- your class resource (combo points, holy power, runes...), times its size
DEFAULTS.prdManaColor = "game"       -- our mana bar's color (on: prdMana, PersonalResources.lua): "game" or "custom" (prdManaR/G/B)
DEFAULTS.prdManaR, DEFAULTS.prdManaG, DEFAULTS.prdManaB = 0, 0.55, 1
DEFAULTS.prdManaHeight = 0.65        -- ...its height, times the power bar's

local function Look()
	return ns.StyleLook("prdStyle")
end

-- On but at the game's look costs what off does (the user, 2026-12-03: "if I
-- have styling on but everything defaulted to game, that should have no
-- effect on performance"; Tools/inert-plan.md). Live(): whether anything the
-- page sets on the game's bars isn't the game's; kept (Core.lua's
-- ns.SettingsGate). While it's no the page is as off: no look, no hooks set.
-- (Our mana bar's own height, 0.65 of the power bar's, is the bar's: not asked.)
-- Fix card Tools/audits/2026-12-03-inert-unit-styles.md.
local SCALES = { "prdHealthHeight", "prdPowerHeight", "prdHealthWidth", "prdPowerWidth", "prdManaWidth", "prdPiecesScale" }
if not ns.isRetail then
	SCALES[#SCALES + 1] = "prdFormHeight"
	SCALES[#SCALES + 1] = "prdFormWidth"
end
local function LookChanged()
	if not ns.StyleOn("prdStyle") then return false end
	local look = Look()
	if look.prdTexture ~= "game" or look.prdBorder ~= "game" or look.prdHealthColor ~= "game"
		or look.prdManaColor == "custom" then return true end
	for _, key in ipairs({ "prdGradient", "prdPowerGradient" }) do
		if look[key] == "on" or look[key] == "shade" then return true end
	end
	-- (The mana bar's: only where there is one.)
	if (look.prdManaGradient == "on" or look.prdManaGradient == "shade") and (ns.db.prdMana or ns.PersonalFormMana()) then return true end
	for _, key in ipairs(SCALES) do
		if (tonumber(look[key]) or 1) ~= 1 then return true end
		if look[key .. "Unit"] == "px" and (tonumber(look[key .. "Px"]) or 0) > 0 then return true end
	end
	-- (Our mana bar's height moved off its own 65%: dressed, so it's used.
	-- Release review 2026-12-03: it fell back to 65% with the rest the game's.)
	if ns.db.prdMana and (tonumber(look.prdManaHeight) or DEFAULTS.prdManaHeight) ~= DEFAULTS.prdManaHeight then
		return true
	end
	return false
end
local Live, LiveAgain
if ns.SettingsGate then
	Live, LiveAgain = ns.SettingsGate(LookChanged)
else
	Live, LiveAgain = LookChanged, function() end
end
ns.PersonalStyleLive = Live -- (for the offline matrix)
-- (The page's look while it's on and not the game's; else nil, as off.)
local function LiveLook()
	return ns.StyleOn("prdStyle") and Live() and Look() or nil
end

-- The class's color (yours).
local function ClassColor()
	local _, class = UnitClass("player")
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if color then return color.r, color.g, color.b end
	return 0.2, 0.8, 0.4
end

local function HealthColor(look)
	if look.prdHealthColor == "class" then
		return ClassColor()
	elseif look.prdHealthColor == "custom" then
		return look.prdHealthR, look.prdHealthG, look.prdHealthB
	end
end

-- The power bar's, while your power is mana: the mana color's (a theme's), so it
-- matches your unit frame's and our own mana bar. Other powers keep the game's.
local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
local function PowerColor(look)
	if not (look and look.prdManaColor == "custom") then return nil end
	local ok, kind = pcall(UnitPowerType, "player")
	if not (ok and kind == MANA) then return nil end
	return look.prdManaR, look.prdManaG, look.prdManaB
end

-- The parts: the health bar (in its holder), the power bar, the class
-- resource. Any can be missing.
local function Parts()
	local root = _G.PersonalResourceDisplayFrame
	if not root or not ns.Reachable(root) then return end
	local holder = root.HealthBarsContainer
	local health = holder and holder.healthBar or root.healthbar or root.healthBar
	return root, holder or health, health, root.PowerBar, root.ClassFrameContainer
end

-- A druid on WoW Forever has a second mana bar from the game, under the power bar, while in a form
-- (its AlternatePowerBar; the only class with one there). Dressed with the others since 2026-12-26.
function ns.PersonalFormMana()
	if ns.isRetail then return false end
	local _, class = UnitClass("player")
	return class == "DRUID"
end
local function FormBar()
	local root = _G.PersonalResourceDisplayFrame
	local bar = root and ns.PersonalFormMana() and ns.Reachable(root) and root.AlternatePowerBar
	return type(bar) == "table" and bar.SetStatusBarColor and bar or nil, root
end

-- The game's own look, as first seen (put back with the look's as the
-- game's): each bar's fill texture and height, its border and background
-- pieces' alpha. Sizes are read once (a size read back is pixel-snapped).
local own = setmetatable({}, { __mode = "k" })
local function OwnOf(frame)
	local saved = own[frame]
	if not saved then
		saved = { height = frame:GetHeight(), width = frame:GetWidth() }
		if frame.GetStatusBarTexture then
			local fill = frame:GetStatusBarTexture()
			saved.file = fill and fill:GetTexture()
			saved.atlas = fill and fill.GetAtlas and fill:GetAtlas()
		end
		own[frame] = saved
	end
	return saved
end
-- (The mana bar's height to start from: the power bar's own.)
function ns.PersonalOwnHeight(frame)
	local height = OwnOf(frame).height
	return type(height) == "number" and height > 0 and height or nil
end

-- A frame's border and background pieces: its fields named so, and its own
-- textures drawn in such art (retail's bars have no field for theirs: one
-- unnamed UI-HUD-CoolDownManager-Bar-BG behind each, its outline in it;
-- /cine debug prdtextures).
local function Trim(frame)
	local pieces = {}
	if type(frame) ~= "table" then return pieces end
	local fill = frame.GetStatusBarTexture and frame:GetStatusBarTexture()
	local found = {}
	-- (Copies of another bar's, on our mana bar: CopyTrim.)
	for _, piece in ipairs(rawget(frame, "cineTrim") or {}) do
		pieces[#pieces + 1] = piece
		found[piece] = true
	end
	for key, value in pairs(frame) do
		if type(key) == "string" and type(value) == "table" and value.SetAlpha and value ~= frame then
			local lower = key:lower()
			if lower:find("border") or lower:find("background") or lower == "bg" then
				pieces[#pieces + 1] = value
				found[value] = true
			end
		end
	end
	if frame.GetRegions then
		for _, region in ipairs({ frame:GetRegions() }) do
			if region ~= fill and not found[region] and region:GetObjectType() == "Texture" then
				local ok, atlas = pcall(function() return region.GetAtlas and region:GetAtlas() end)
				if ok and type(atlas) == "string" and not (issecretvalue and issecretvalue(atlas)) then
					local lower = atlas:lower()
					if lower:find("%-bg$") or lower:find("border") or lower:find("background") then
						pieces[#pieces + 1] = region
					end
				end
			end
		end
	end
	return pieces
end

-- The game's border and background art from one bar onto another (the
-- power bar's onto our mana bar, which has none of its own): each texture
-- piece again, in its art, layer and place. Once.
local function CopyTrim(from, to)
	if not (from and to) or to.cineTrim then return end
	to.cineTrim = {}
	for _, piece in ipairs(Trim(from)) do
		if piece.GetObjectType and piece:GetObjectType() == "Texture" then
			local ok, atlas, file, layer, sublevel = pcall(function()
				local layerNow, sublevelNow = piece:GetDrawLayer()
				return piece.GetAtlas and piece:GetAtlas(), piece:GetTexture(), layerNow, sublevelNow
			end)
			local readable = ok and not (issecretvalue and (issecretvalue(atlas) or issecretvalue(file)))
			if readable and (atlas or file) then
				local copy = to:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
				if type(atlas) == "string" and atlas ~= "" then copy:SetAtlas(atlas) else copy:SetTexture(file) end
				pcall(function() copy:SetVertexColor(piece:GetVertexColor()) end)
				-- (Its points, on ours; placed by any other frame or unreadable: our size.)
				local placed = pcall(function()
					for i = 1, ns.NumPoints(piece) do
						local point, relativeTo, relPoint, x, y = piece:GetPoint(i)
						if relativeTo ~= from then error("placed by another frame") end
						copy:SetPoint(point, to, relPoint, x, y)
					end
				end)
				if not placed or ns.NumPoints(copy) == 0 then
					copy:ClearAllPoints()
					copy:SetAllPoints()
				end
				to.cineTrim[#to.cineTrim + 1] = copy
			end
		end
	end
end

-- Our border and background, for any border but the game's: a dark ground
-- and a line round the bar (ns.StyleBorder: its thickness and color).
local function MakeSkin(bar)
	local skin = CreateFrame("Frame", nil, bar)
	skin:SetAllPoints()
	skin:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
	skin.back = skin:CreateTexture(nil, "BACKGROUND", nil, -8)
	skin.back:SetAllPoints()
	skin.back:SetColorTexture(0, 0, 0, 1)
	skin.border = ns.MakeStyleEdges(skin)
	-- (As the unit frames' bars: a style theme's light, and a fade to the bar's end.)
	skin.sheen = bar:CreateTexture(nil, "OVERLAY", nil, -2)
	skin.sheen:SetAllPoints()
	skin.sheen:SetTexture(ns.THEME_SHEEN)
	skin.depth = bar:CreateTexture(nil, "OVERLAY", nil, -3)
	return skin
end
ns.MakePersonalSkin = MakeSkin
-- (Off: its light and fade are the bar's own, not the skin's, so hiding the
-- skin alone left them, and the fill cut to the theme's shape, till a
-- /reload. Fix card Tools/audits/2026-12-12-style-off-leftovers.md.)
local function UndressSkin(skin)
	ns.DressBarShape(skin:GetParent(), skin.back, true)
	skin.sheen:Hide()
	skin.depth:Hide()
	skin:Hide()
end

local function DressSkin(skin, look)
	local kind, size, r, g, b = ns.StyleBorder(look, "prdBorder")
	skin:SetShown(kind ~= "game")
	skin.back:SetAlpha(tonumber(look.prdBack) or 0.5)
	-- (The style theme's bar shape: a straight border can't follow it.)
	local shaped = ns.DressBarShape(skin:GetParent(), skin.back)
	local bar = skin:GetParent()
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	local depth = fill and ns.ThemeBarDepth()
	local tall = bar:GetHeight()
	local thick = type(tall) == "number" and not (issecretvalue and issecretvalue(tall)) and tall >= 8
	skin.sheen:SetShown(depth and thick and true or false)
	skin.depth:SetShown(depth and thick and true or false)
	if depth then
		skin.depth:ClearAllPoints()
		skin.depth:SetAllPoints(fill)
		ns.ThemeGradient(skin.depth, depth[1], depth[2], depth[3], depth[4], 0)
	end
	ns.MaskBarExtras(bar, shaped, { skin.sheen, skin.depth })
	skin.border:SetShown(kind == "line" and not shaped)
	if kind == "line" and not shaped then ns.DressStyleEdges(skin.border, size, r, g, b, 1, true) end
end

-- The space between two bars with a border of ours: their lines (just
-- outside each) a pixel apart, never over each other; no border: a pixel.
-- nil: the game's own border (its own spacing). And how far the line
-- reaches out of a bar (for what's under the last: the cast bar).
function ns.PersonalBarGap(look)
	if look == nil then look = ns.StyleOn("prdStyle") and Look() or nil end
	if not look then return end
	local kind, size = ns.StyleBorder(look, "prdBorder")
	if kind == "game" then return end
	if kind == "none" then return 1, 0 end
	return size * 2 + 1, size
end

-- The bars' points, moved while ours (a width of ours; the power bar under
-- the health bar at the gap above, for a border of ours) and the game's put
-- back after: frame -> { own = its points, ours = the points we gave it }.
local placed = setmetatable({}, { __mode = "k" })

local function Points(frame)
	local points = {}
	for i = 1, ns.NumPoints(frame) do points[i] = { frame:GetPoint(i) } end
	return points
end

local function SamePoints(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do
		for j = 1, 5 do if a[i][j] ~= b[i][j] then return false end end
	end
	return true
end

local function SetPoints(frame, points)
	if not (points and points[1]) then return end -- (none read: left alone, audit 2026-11-22)
	frame:ClearAllPoints()
	for _, p in ipairs(points) do frame:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end

-- Shift(own): the points to give it from its own, or nil for its own.
local function PlaceFrame(frame, Shift)
	local ok, now = pcall(Points, frame)
	if not ok then return end
	local own, was = now, placed[frame]
	if was then
		-- (Moved since by the game: its own spot is the new one.)
		local same, alike = pcall(SamePoints, now, was.ours)
		if same and alike then own = was.own end
		placed[frame] = nil
	end
	local ours = #own > 0 and Shift(own)
	if ours then
		SetPoints(frame, ours)
		placed[frame] = { own = own, ours = Points(frame) }
	elseif own ~= now then
		SetPoints(frame, own)
	end
end

local function Plain(v)
	return type(v) == "number" and not (issecretvalue and issecretvalue(v))
end

-- Pixels on screen to a frame's own units, and back: by its scale and the
-- screen's (768 units tall at scale 1). nil: not readable.
local function PixelRatio(frame)
	local get = _G.GetPhysicalScreenSize
	if not get then return end
	local _, tall = get()
	local ok, scale = pcall(frame.GetEffectiveScale, frame)
	if not (ok and Plain(scale) and scale > 0 and Plain(tall) and tall > 0) then return end
	return tall * scale / 768
end
function ns.PixelsToUnits(frame, px)
	local ratio = frame and PixelRatio(frame)
	return ratio and px / ratio
end
function ns.UnitsToPixels(frame, units)
	local ratio = frame and PixelRatio(frame)
	return ratio and units * ratio
end

-- A width setting (key, times the game's; key.."Unit" "px": key.."Px"
-- pixels on screen instead) for frame, its own width own: in its units.
local function TargetWidth(look, key, frame, own)
	look = look or ns.DEFAULTS
	if look[key .. "Unit"] == "px" then
		local px = tonumber(look[key .. "Px"])
		local units = px and px > 0 and ns.PixelsToUnits(frame, px)
		if units then return units end
	end
	return own * (tonumber(look[key]) or 1)
end

local widened = setmetatable({}, { __mode = "k" }) -- frame -> true, while at a width of ours (SetWidth)

-- One bar's width (key: times its own) and, with gap, the power bar's space
-- under holder. Pinned at both sides, each side moves in by half the change
-- (less what the frame it's pinned to grew by: grown, those sized here
-- first); else its width is set, about the point it hangs from.
local function SizeWidth(frame, look, key, grown, holder, gap)
	if not frame then return end
	local saved = OwnOf(frame)
	if not (Plain(saved.width) and saved.width > 0) and not widened[frame] then
		local ok, width = pcall(frame.GetWidth, frame)
		if ok and Plain(width) and width > 0 then saved.width = width end
	end
	local width = Plain(saved.width) and saved.width > 0 and saved.width or nil
	local target = width and TargetWidth(look, key, frame, width)
	local changed = target and math.abs(target - width) > 0.01
	grown[frame] = target and target - width or 0
	local pinned = false
	PlaceFrame(frame, function(own)
		local left, right = false, false
		for _, p in ipairs(own) do
			if type(p[1]) == "string" then
				if p[1]:find("LEFT") then left = true end
				if p[1]:find("RIGHT") then right = true end
			end
		end
		pinned = left and right
		local ours, moved = {}, false
		for i, p in ipairs(own) do
			local x, y = p[4], p[5]
			if pinned and target and Plain(x) then
				local d = (width + (grown[p[2]] or 0) - target) / 2
				if math.abs(d) > 0.01 then
					if p[1]:find("LEFT") then x, moved = x + d, true end
					if p[1]:find("RIGHT") then x, moved = x - d, true end
				end
			end
			-- (The power bar: only its points under the holder, top to its bottom.)
			if gap and p[2] == holder and type(p[1]) == "string" and p[1]:find("^TOP") and type(p[3]) == "string"
				and p[3]:find("^BOTTOM") then
				y, moved = -gap, true
			end
			ours[i] = { p[1], p[2], p[3], x, y }
		end
		return moved and ours or nil
	end)
	if pinned then
		if widened[frame] and width then pcall(frame.SetWidth, frame, width) end
		widened[frame] = nil
	elseif width and (changed or widened[frame]) then
		pcall(frame.SetWidth, frame, target)
		widened[frame] = changed or nil
	end
end

-- Our mana bar against the power bar it's pinned to: how far in each side
-- goes, and its width hung on its own (the page's Mana width: times the
-- power bar's own, or pixels; nil: not known, the power bar's now).
function ns.PersonalManaInset(power)
	local look = ns.StyleOn("prdStyle") and Look()
	if not (look and power) then return 0 end
	local own = OwnOf(power).width
	if not (Plain(own) and own > 0) then return 0 end
	local ours, theirs = TargetWidth(look, "prdManaWidth", power, own), TargetWidth(look, "prdPowerWidth", power, own)
	return (theirs - ours) / 2, ours
end

-- A bar's width on screen now, in whole pixels (the page fills a px box
-- with it when picked): "health", "power" or "mana".
function ns.PersonalBarPixels(which)
	local _, holder, _, power = Parts()
	local frame = which == "health" and holder or which == "power" and power
		or which == "mana" and ns.PersonalManaBar and ns.PersonalManaBar() or which == "form" and FormBar()
	if not frame then return end
	local ok, width = pcall(frame.GetWidth, frame)
	local px = ok and Plain(width) and width > 0 and ns.UnitsToPixels(frame, width)
	return px and math.floor(px + 0.5)
end

local faded = setmetatable({}, { __mode = "k" }) -- piece -> true, while faded out
local skins = setmetatable({}, { __mode = "k" })
local textured = setmetatable({}, { __mode = "k" }) -- bar -> true, while in a fill of ours
local sized = setmetatable({}, { __mode = "k" }) -- holder -> true, while at a height of ours
local colored = setmetatable({}, { __mode = "k" }) -- bar -> true, while in a color of ours
local gameColor = setmetatable({}, { __mode = "k" }) -- bar -> { r, g, b }, the game's last
local secretColor = setmetatable({}, { __mode = "k" }) -- bar -> the game's, read secret: only handed back
local dressing = false -- (our own setters: not the game's, for the hooks)

-- One bar (and its holder: the frame whose height it takes, and whose
-- pieces are its border) as look says; look nil: as the game had it.
local function DressBar(bar, holder, look, heightKey, color)
	if not bar then return end
	holder = holder or bar
	local saved = OwnOf(holder)
	local fillSaved = OwnOf(bar)
	dressing = true
	-- Its fill.
	-- (The game's: left alone unless we'd changed it, the power bar's being
	-- set again by the game as your power changes.)
	-- (A full-color fill, Sunset's, as it is on health only: power and mana take its
	-- grey twin, tinted their colors. ns.StyleTextureFull.)
	if look and ns.SetBarTexture(bar, look.prdTexture, heightKey == "prdHealthHeight") then
		textured[bar] = true
	elseif textured[bar] then
		textured[bar] = nil
		local fill = fillSaved.atlas or fillSaved.file
		if fill then bar:SetStatusBarTexture(fill) end
		local now = bar:GetStatusBarTexture()
		if now and now.SetDesaturated then now:SetDesaturated(false) end
	end
	-- Its color: ours, or the game's put back once ours is dropped (a theme
	-- or pick going back to "game": nothing else sets it again till a reload).
	if color then
		if not colored[bar] then
			colored[bar] = true
			local r, g, b = bar:GetStatusBarColor()
			if Plain(r) and Plain(g) and Plain(b) then
				gameColor[bar] = { r, g, b }
			else
				-- (Secret, WoW Forever's: kept as it is, only to hand back. Seen
				-- 2026-11-19, gradtest: the bar stayed in our color after.)
				secretColor[bar] = { r, g, b }
			end
		end
		bar:SetStatusBarColor(color[1], color[2], color[3])
	elseif colored[bar] then
		colored[bar] = nil
		local c = gameColor[bar] or secretColor[bar]
		if c then pcall(bar.SetStatusBarColor, bar, c[1], c[2], c[3]) end
	end
	-- Its height.
	-- (Left alone at the game's height unless we'd changed it: Edit Mode's
	-- own changes stay.)
	-- (No look: the defaults', the game's own height but for our mana bar.)
	local scale = tonumber((look or ns.DEFAULTS)[heightKey]) or 1
	if type(saved.height) == "number" and saved.height > 0 and (scale ~= 1 or sized[holder]) then
		holder:SetHeight(saved.height * scale)
		sized[holder] = scale ~= 1 or nil
	end
	-- Its border and background: the game's, or ours.
	local ours = look and look.prdBorder ~= "game"
	for _, piece in ipairs(Trim(holder)) do
		if ours then
			faded[piece] = true
			piece:SetAlpha(0)
		elseif faded[piece] then
			faded[piece] = nil
			piece:SetAlpha(1)
		end
	end
	if holder ~= bar then
		for _, piece in ipairs(Trim(bar)) do
			if ours then
				faded[piece] = true
				piece:SetAlpha(0)
			elseif faded[piece] then
				faded[piece] = nil
				piece:SetAlpha(1)
			end
		end
	end
	local skin = skins[bar]
	if not skin and ours then
		skin = MakeSkin(bar)
		skins[bar] = skin
	end
	if skin then
		if ours then DressSkin(skin, look) else UndressSkin(skin) end
	end
	dressing = false
end

-- A bar's gradient (fade: ns.UnitStyleFade's, nil: flat again), from its
-- color now: ours, else the game's (kept, else read). The game's art keeps
-- its own color under it (retail's green health): the gradient tints it.
-- (2026-11-19.)
local shaded = setmetatable({}, { __mode = "k" })
local function Shade(bar, fade, color)
	local fill = bar and bar:GetStatusBarTexture()
	if not fill then return end
	-- (Ours: the fill in it, the fade over it. The game's: the fade alone over
	-- whatever color it has, read or not: it's secret on WoW Forever, and the
	-- whole-bar layer needs none. gradtest 2026-11-19: the power bar stayed flat.)
	if fade and color and ns.UnitStyleSetFade and ns.UnitStyleSetFade(fill, color[1], color[2], color[3], fade) then
		shaded[bar] = color
	elseif fade and ns.UnitStyleFadeOnly and ns.UnitStyleFadeOnly(fill, fade) then
		shaded[bar] = true
	elseif shaded[bar] then
		-- (Flat again: the bar's own color on its fill, handed straight on,
		-- secret or not: never the color it faded from, which may be ours.)
		shaded[bar] = nil
		if ns.UnitStyleClearFade then ns.UnitStyleClearFade(fill) end
		pcall(function() fill:SetVertexColor(bar:GetStatusBarColor()) end)
	end
end
-- (stem: "prd", the health bar's, "prdPower" or "prdMana".)
local FADE_DIR = { prd = "prdGradDir", prdPower = "prdPowerGradDir", prdMana = "prdManaGradDir" }
local function FadeOf(look, stem)
	if not (look and ns.UnitStyleFade) then return nil end
	return ns.UnitStyleFade(look, stem, FADE_DIR[stem])
end

-- The druid's second mana bar: its fill, color, height and border as the others', then its place, under
-- whatever the game hung it from at the border's gap. The game hangs it anew each time it shows or hides
-- (a form change), so it's placed again right after (formHooked). Cost: a form change, nothing between.
local formHooked = false
local function FormLook(look)
	return look and look.prdFormMana ~= false and look or nil
end
local fightEnd -- (listens only while a place is held back)
local function PlaceForm(bar, look)
	-- (Placed by the game itself mid-fight, so not protected; should that change, left be till after.)
	if InCombatLockdown() and bar.IsProtected and ns.Flag(bar:IsProtected()) then
		if not fightEnd then
			fightEnd = CreateFrame("Frame")
			fightEnd:SetScript("OnEvent", function(self)
				self:UnregisterEvent("PLAYER_REGEN_ENABLED")
				ns.RefreshPersonalStyle()
			end)
		end
		fightEnd:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	local ok, _, above = pcall(bar.GetPoint, bar, 1)
	SizeWidth(bar, look, "prdFormWidth", {}, ok and above or nil, ns.PersonalBarGap(look or false))
end
local function FormColor(look)
	if look and look.prdManaColor == "custom" then return { look.prdManaR, look.prdManaG, look.prdManaB } end
end
local function DressForm(look, LookNow)
	local bar, root = FormBar()
	if not bar then return end
	look = FormLook(look)
	if not look and not own[bar] then return end
	local color = FormColor(look)
	DressBar(bar, nil, look, "prdFormHeight", color)
	Shade(bar, FadeOf(look, "prdMana"), color)
	PlaceForm(bar, look)
	if formHooked or not look then return end
	formHooked = true
	-- (The game colors it again on every form change.)
	hooksecurefunc(bar, "SetStatusBarColor", function(self, r, g, b)
		if dressing then return end
		local now = FormLook(LookNow())
		if not (now or colored[self] or shaded[self]) then return end
		if Plain(r) and Plain(g) and Plain(b) then
			local c = gameColor[self]
			if c then c[1], c[2], c[3] = r, g, b else gameColor[self] = { r, g, b } end
		end
		local ours = FormColor(now)
		dressing = true
		if ours then
			colored[self] = true
			self:SetStatusBarColor(ours[1], ours[2], ours[3])
		end
		Shade(self, FadeOf(now, "prdMana"), ours)
		dressing = false
	end)
	if type(root.UpdateAdditionalBarAnchors) == "function" then
		hooksecurefunc(root, "UpdateAdditionalBarAnchors", function()
			local now = FormLook(LookNow())
			local at = now and FormBar()
			if at then PlaceForm(at, now) end
		end)
	end
end

local healthHooked, powerHooked = false, false
local greyed = false -- (the power bar's game fill greyed by us, for our color)
local appliedLive = false -- (whether the last Apply had a look of the page's)
local loader, loaderHearing = nil, false -- (below: its power and spec events, while appliedLive)
local Apply -- (below)
-- (A settings bump (a profile, a theme, the settings window shut) that turns
-- the page's look on or back to the game's: dressed or put back.)
if ns.Listen then
	ns.Listen("SETTINGS_CHANGED", function()
		if ns.db and (LiveLook() ~= nil) ~= appliedLive and Apply then Apply() end
	end)
end
-- (The game's last color, kept in place: a new table on each of its sets was garbage.)
local function KeepColor(list, bar, r, g, b)
	local c = list[bar]
	if c then c[1], c[2], c[3] = r, g, b else list[bar] = { r, g, b } end
end

-- Every part again (the page's settings changing, the bars set up again).
function Apply()
	local root, holder, health, power, pieces = Parts()
	if not root then return end
	-- (The mana bar: shown or not as the page says now, made if it's wanted.)
	if ns.UpdatePersonalMana then ns.UpdatePersonalMana(true) end
	-- (Its cost and the mana after it, on the bars as they are now: PersonalManaCost.lua.)
	if ns.UpdateManaCost then ns.UpdateManaCost() end
	-- (At the game's look: as off, nothing of the page's written. 2026-12-03.)
	local look = LiveLook()
	appliedLive = look ~= nil
	if loader and appliedLive ~= loaderHearing then
		loaderHearing = appliedLive
		if appliedLive then
			loader:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
			loader:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
		else
			loader:UnregisterEvent("UNIT_DISPLAYPOWER")
			loader:UnregisterEvent("PLAYER_SPECIALIZATION_CHANGED")
		end
	end
	local mana = ns.PersonalManaBar and ns.PersonalManaBar()
	if not look and not next(own) and not mana then return end
	local r, g, b
	if look then r, g, b = HealthColor(look) end
	DressBar(health, holder, look, "prdHealthHeight", r and { r, g, b } or nil)
	local pr, pg, pb = PowerColor(look)
	DressBar(power, nil, look, "prdPowerHeight", pr and { pr, pg, pb } or nil)
	Shade(health, FadeOf(look, "prd"), r and { r, g, b } or nil)
	Shade(power, FadeOf(look, "prdPower"), pr and { pr, pg, pb } or nil)
	-- (The game's mana fill is blue in its art: grey under our color, so it takes it.)
	-- (Written only to grey it for our color, or to put that back: at the game's
	-- look the game's fill is left be. 2026-12-03.)
	local powerFill = power and power:GetStatusBarTexture()
	if powerFill and powerFill.SetDesaturated and not textured[power] and (pr ~= nil or greyed) then
		powerFill:SetDesaturated(pr ~= nil)
		greyed = pr ~= nil
	end
	-- (Their widths, the health bar's first: the power bar may hang off it.)
	local grown = {}
	SizeWidth(holder, look, "prdHealthWidth", grown)
	SizeWidth(power, look, "prdPowerWidth", grown, holder, ns.PersonalBarGap(look or false))
	if mana then
		CopyTrim(power, mana)
		DressBar(mana, nil, look, "prdManaHeight")
		ns.ColorPersonalMana(look)
		Shade(mana, FadeOf(look, "prdMana"))
	end
	DressForm(look, LiveLook)
	local pieceScale = look and tonumber(look.prdPiecesScale) or 1
	if pieces and pieces.SetScale and (pieceScale ~= 1 or sized[pieces]) then
		pieces:SetScale(pieceScale)
		sized[pieces] = pieceScale ~= 1 or nil
	end
	-- The game sets the health bar's color, and the power bar's fill as your
	-- power changes (a druid's form): ours again after it.
	-- (Set the first time the page has a look of its own, not at the game's.
	-- Each then out first unless the page is live or has its color or fade on
	-- the bar to keep. 2026-12-03.)
	if not look then return end
	if health and not healthHooked and health.SetStatusBarColor then
		healthHooked = true
		hooksecurefunc(health, "SetStatusBarColor", function(self, r, g, b)
			if dressing then return end
			local now = LiveLook()
			if not (now or colored[self]) then return end
			-- (The game's own, kept to put back.)
			if Plain(r) and Plain(g) and Plain(b) then KeepColor(gameColor, self, r, g, b) end
			if not now then return end
			local cr, cg, cb = HealthColor(now)
			dressing = true
			if cr then self:SetStatusBarColor(cr, cg, cb) end
			-- (Its gradient again, from the color it has now.)
			Shade(self, FadeOf(now, "prd"), cr and { cr, cg, cb } or nil)
			dressing = false
		end)
	end
	if power and not powerHooked and power.SetStatusBarColor then
		hooksecurefunc(power, "SetStatusBarColor", function(self, cr, cg, cb)
			if dressing then return end
			local now = LiveLook()
			if not (now or colored[self] or shaded[self]) then return end
			if Plain(cr) and Plain(cg) and Plain(cb) then
				KeepColor(gameColor, self, cr, cg, cb)
				secretColor[self] = nil
			else
				KeepColor(secretColor, self, cr, cg, cb) -- (Forever's secret: only handed back, as DressBar keeps it)
			end
			local mr, mg, mb = PowerColor(now)
			dressing = true
			-- (Marked as ours, so turning the page off puts the game's back:
			-- unmarked, a form change's color stayed ours, 2026-11-23.)
			if mr then
				colored[self] = true
				self:SetStatusBarColor(mr, mg, mb)
			end
			Shade(self, FadeOf(now, "prdPower"), mr and { mr, mg, mb } or nil)
			dressing = false
		end)
	end
	if power and not powerHooked and power.SetStatusBarTexture then
		powerHooked = true
		hooksecurefunc(power, "SetStatusBarTexture", function(self, fill)
			if dressing then return end
			-- (The game's newest fill is the one to put back: a druid's form
			-- swaps it. Only the first was kept, so Bear's rage bar got the
			-- caster form's mana fill back. As UnitStyle's power bars. Audit
			-- 2026-11-22.)
			local saved = own[self]
			if saved and (type(fill) == "string" or type(fill) == "number")
				and not (issecretvalue and issecretvalue(fill)) then
				saved.atlas, saved.file = fill, nil
			end
			local now = LiveLook()
			if not now then return end
			if ns.StyleTexturePath(now.prdTexture) then
				dressing = true
				ns.SetBarTexture(self, now.prdTexture)
				dressing = false
			elseif PowerColor(now) then
				-- (Our color on the game's new fill: grey under it, as Apply does.)
				local newFill = self:GetStatusBarTexture()
				if newFill and newFill.SetDesaturated then
					newFill:SetDesaturated(true)
					greyed = true
				end
			end
		end)
	end
end
function ns.RefreshPersonalStyle()
	LiveAgain() -- (a row written: asked again, Core.lua's ns.SettingsGate)
	Apply() -- (the mana bar too)
end

-- For /cine debug themecheck: the bars' color, fill, height and border
-- pieces' alpha, as text to compare (a theme and back must leave the game's).
function ns.PersonalStyleSpots()
	local out = {}
	local root, holder, health, power = Parts()
	if not root then return out end
	local function Near(v)
		if v == nil then return "nil" end
		if not Plain(v) then return type(v) == "number" and "secret" or tostring(v) end
		return ("%.2f"):format(v)
	end
	for key, bar in pairs({ health = health or false, power = power or false, form = FormBar() or false }) do
		if bar then
			local words = {}
			if bar.GetStatusBarColor then
				local r, g, b = bar:GetStatusBarColor()
				words[#words + 1] = "color " .. Near(r) .. " " .. Near(g) .. " " .. Near(b)
			end
			local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
			if fill then
				local atlas = fill.GetAtlas and fill:GetAtlas()
				local file = fill:GetTexture()
				words[#words + 1] = "fill " .. ((Plain(atlas) or type(atlas) == "string") and tostring(atlas) or "?")
					.. " " .. ((type(file) == "string" or Plain(file)) and tostring(file) or "?")
				if fill.IsDesaturated then words[#words + 1] = "desat " .. tostring(fill:IsDesaturated()) end
			end
			local sizer = key == "health" and holder or bar
			words[#words + 1] = "height " .. Near(sizer:GetHeight())
			for i, piece in ipairs(Trim(sizer)) do words[#words + 1] = "trim" .. i .. " " .. Near(piece:GetAlpha()) end
			out["PRD " .. key] = table.concat(words, "; ")
		end
	end
	return out
end

-- (Login always; your power or spec changing only while the page has a look
-- of its own: at the game's they dressed nothing. Our mana bar and Mana text
-- hear those themselves. 2026-12-03.)
loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function() Apply() end)

-- The page's preview: your health and power bars and class resource,
-- dressed as the look says (drawn here: the game's are hidden out of fights).
local PREVIEW_PIECES = { ROGUE = 5, PALADIN = 5, WARLOCK = 5, DEATHKNIGHT = 6, MONK = 5, EVOKER = 5, DRUID = 5,
	MAGE = 4 }
local PREVIEW_POWER = { 0, 0.55, 1 } -- (mana's blue)
local PREVIEW_WIDTH = 200

function ns.MakePersonalPreview(parent, width)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 150)
	if holder.SetClipsChildren then holder:SetClipsChildren(true) end
	local caption = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetPoint("TOPLEFT", 6, -5)
	caption:SetText(L["Preview"])
	caption.searchSkip = true
	local function Bar(value)
		local bar = CreateFrame("StatusBar", nil, holder)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(value)
		bar:SetWidth(PREVIEW_WIDTH)
		bar.game = bar:CreateTexture(nil, "BACKGROUND")
		bar.game:SetPoint("TOPLEFT", -2, 2)
		bar.game:SetPoint("BOTTOMRIGHT", 2, -2)
		bar.game:SetColorTexture(0.1, 0.1, 0.1, 0.8)
		bar.skin = MakeSkin(bar)
		return bar
	end
	local health, power, mana = Bar(0.72), Bar(0.55), Bar(0.8)
	health:SetPoint("TOP", holder, "TOP", 0, -54)
	power:SetPoint("TOP", health, "BOTTOM", 0, -3)
	mana:SetPoint("TOP", power, "BOTTOM", 0, -3)
	local pieces = CreateFrame("Frame", nil, holder)
	pieces:SetSize(200, 18)
	pieces.dots = {}
	local _, class = UnitClass("player")
	local count = PREVIEW_PIECES[class or ""] or 5
	for i = 1, count do
		local dot = pieces:CreateTexture(nil, "ARTWORK")
		dot:SetSize(14, 14)
		dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
		dot:SetPoint("CENTER", pieces, "CENTER", (i - (count + 1) / 2) * 18, 0)
		pieces.dots[i] = dot
	end
	-- The game's fills, from the real bars if they're there.
	local function GameFill(bar)
		local saved = bar and own[bar]
		if saved then return saved.atlas, saved.file end
		local fill = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
		if fill then return fill.GetAtlas and fill:GetAtlas(), fill:GetTexture() end
	end
	function holder:Refresh()
		ns.StyleScene(self, 0.62, 0.85)
		local look = Look()
		local _, _, realHealth, realPower = Parts()
		-- (The mana bar while it's ticked: a third bar, under the power bar, in
		-- the power bar's game fill.)
		local withMana = ns.PERSONAL_MANA and ns.db.prdMana and ns.PersonalResourcesOn(nil, "prdmana") and true or false
		mana:SetShown(withMana)
		-- (Spaced for the border: ns.PersonalBarGap.)
		local gap, reach = ns.PersonalBarGap(look)
		power:SetPoint("TOP", health, "BOTTOM", 0, -(gap or 3))
		mana:SetPoint("TOP", power, "BOTTOM", 0, -(gap or 3))
		pieces:SetPoint("TOP", withMana and mana or power, "BOTTOM", 0, -6 - (reach or 0))
		for _, info in ipairs({ { health, realHealth, "prdHealthHeight", 10, "prdHealthWidth" },
			{ power, realPower, "prdPowerHeight", 8, "prdPowerWidth" },
			{ mana, realPower, "prdManaHeight", 8, "prdManaWidth" } }) do
			local bar = info[1]
			if not ns.SetBarTexture(bar, look.prdTexture, info[3] == "prdHealthHeight") then
				local atlas, file = GameFill(info[2])
				bar:SetStatusBarTexture(atlas or file or "Interface\\TargetingFrame\\UI-StatusBar")
				bar:GetStatusBarTexture():SetDesaturated(false)
			end
			bar:SetHeight(info[4] * (tonumber(look[info[3]]) or 1))
			bar:SetWidth(TargetWidth(look, info[5], bar, PREVIEW_WIDTH))
			bar.game:SetShown(look.prdBorder == "game")
			DressSkin(bar.skin, look)
		end
		local r, g, b = HealthColor(look)
		health:SetStatusBarColor(r or 0, g or 0.8, b or 0)
		-- (The power bar a Maelstrom-like purple beside the mana bar, else mana's blue.)
		if withMana then
			power:SetStatusBarColor(0.6, 0.3, 1)
		else
			power:SetStatusBarColor(unpack(PREVIEW_POWER))
		end
		if look.prdManaColor == "custom" then
			mana:GetStatusBarTexture():SetDesaturated(true)
			mana:SetStatusBarColor(look.prdManaR or 0, look.prdManaG or 0, look.prdManaB or 0)
		else
			mana:SetStatusBarColor(unpack(PREVIEW_POWER))
		end
		-- (Their gradients, else flat: the color on the fill itself clears one.)
		for _, each in ipairs({ { health, FadeOf(look, "prd") }, { power, FadeOf(look, "prdPower") }, { mana, FadeOf(look, "prdMana") } }) do
			local bar, fade = each[1], each[2]
			local fill = bar:GetStatusBarTexture()
			local cr, cg, cb = bar:GetStatusBarColor()
			ns.UnitStyleSetFade(fill, cr, cg, cb, fade)
		end
		local scale = tonumber(look.prdPiecesScale) or 1
		local cr, cg, cb = ClassColor()
		for i, dot in ipairs(pieces.dots) do
			dot:SetSize(14 * scale, 14 * scale)
			dot:ClearAllPoints()
			dot:SetPoint("CENTER", pieces, "CENTER", (i - (#pieces.dots + 1) / 2) * 18 * scale, 0)
			if i <= 3 then dot:SetVertexColor(cr, cg, cb) else dot:SetVertexColor(0.35, 0.35, 0.35) end
		end
	end
	holder:SetScript("OnShow", holder.Refresh)
	return holder
end

-- The page's own sample (Style/PersonalPage.lua, which is the page itself): the display as the game builds it
-- (Blizzard_PersonalResourceDisplay.xml), its bars' art and size read from the real ones where they can be.
local BAR_ART, BAR_BACK = "UI-HUD-CoolDownManager-Bar", "UI-HUD-CoolDownManager-Bar-BG"
local BAR_W, BAR_H = 200, 15
local POWER_BLUE, SECOND_BLUE = { 0.1, 0.25, 1 }, { 0, 0, 1 } -- (its power bar's mana, its second mana bar's)
-- Each class's resource: its art empty, full and in it, how many, from one to the next, how far under the bars.
local POINTS = {
	ROGUE = { "uf-roguecp-bg-dis", "uf-roguecp-bg", "uf-roguecp-icon-red", 5, 24, 10 },
	DRUID = { "UF-DruidCP-BG-Dis", "UF-DruidCP-BG-Active", "UF-DruidCP-Icon", 5, 24, ns.isRetail and 8 or 10 },
	PALADIN = { runes = { 27, 51.6, 76.5, 99.5, 121.2 }, 0, 0, 0, 5, 0, 14 },
	MONK = { "uf-chi-bg", "uf-chi-bg-active", "uf-chi-icon", 5, 23, 8 },
	MAGE = { "UF-Arcane-BG", "UF-Arcane-BG", "UF-Arcane-Icon", 4, 31, 8 },
	WARLOCK = { "UF-SoulShard-Holder", "UF-SoulShard-Holder", "UF-SoulShard-Icon", 5, 24, 8 },
	DEATHKNIGHT = { "UF-DKRunes-BGDis", "UF-DKRunes-BGActive", "UF-DKRunes-Blood-SkullActive", 6, 23, 10 },
	EVOKER = { "UF-Essence-BG", "UF-Essence-BG-Active", "UF-Essence-Icon-Active", 5, 25, 12 },
}
-- Whether yours has one now (a mage's and a monk's by spec).
function ns.PersonalHasPieces()
	local _, class = UnitClass("player")
	if not ns.isRetail then return class == "ROGUE" or class == "DRUID" end
	if class == "MAGE" or class == "MONK" then
		local get = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or _G.GetSpecialization
		return get and get() == (class == "MAGE" and 1 or 3) or false
	end
	return POINTS[class] ~= nil
end
local function ArtSize(atlas, w, h)
	local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
	local aw, ah = info and info.width, info and info.height
	if Plain(aw) and Plain(ah) and aw > 4 and ah > 4 and aw <= 42 and ah <= 42 then return aw, ah end
	return w, h
end
-- (A real bar's game fill, if it's its art's name or file, readable.)
local function GameArt(bar)
	local saved, art = bar and own[bar]
	if saved then
		art = saved.atlas or saved.file
	else
		local fill = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
		art = fill and (fill.GetAtlas and fill:GetAtlas() or fill:GetTexture())
	end
	if issecretvalue and issecretvalue(art) then return BAR_ART end
	return (type(art) == "string" and art ~= "" or type(art) == "number") and art or BAR_ART
end
local function GameSize(frame, w, h)
	local saved = frame and own[frame]
	local width, height = saved and saved.width, saved and saved.height
	if frame and not saved then width, height = frame:GetWidth(), frame:GetHeight() end
	if not (Plain(width) and width >= 80 and width <= 500) then width = w end
	if not (Plain(height) and height >= 6 and height <= 60) then height = h end
	return width, height
end
-- show (Dress): token, the power shown ("MANA", "ENERGY"...); form, mana, pieces: those there too.
function ns.MakePersonalSample(parent)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetPoint("TOPLEFT")
	local function Bar(value)
		local bar = CreateFrame("StatusBar", nil, holder)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(value)
		bar.game = bar:CreateTexture(nil, "BACKGROUND")
		bar.game:SetPoint("TOPLEFT", -2, 3)
		bar.game:SetPoint("BOTTOMRIGHT", 6, -7)
		bar.game:SetAtlas(BAR_BACK)
		bar.skin = MakeSkin(bar)
		return bar
	end
	holder.health, holder.power, holder.form, holder.mana = Bar(0.72), Bar(0.55), Bar(1), Bar(0.8)
	local pieces = CreateFrame("Frame", nil, holder)
	holder.pieces = pieces
	pieces.points = {}
	local function MakePoints(class)
		local info = POINTS[class]
		pieces.class = class
		if info.runes then
			pieces.back = pieces:CreateTexture(nil, "BACKGROUND")
			pieces.back:SetAtlas("uf-holypower-runeholder")
		end
		for i = 1, info[4] do
			local point = {}
			if not info.runes then
				point.ring = pieces:CreateTexture(nil, "BACKGROUND")
				point.ring:SetAtlas(info[i <= 3 and 2 or 1])
			end
			if i <= 3 then
				point.icon = pieces:CreateTexture(nil, "ARTWORK")
				point.icon:SetAtlas(info.runes and "uf-holypower-rune" .. i .. "-active" or info[3])
			end
			pieces.points[i] = point
		end
	end
	local function PlacePoints(scale)
		local info = POINTS[pieces.class]
		if pieces.back then
			pieces.back:SetPoint("CENTER")
			pieces.back:SetSize(136.5 * scale, 28.5 * scale)
		end
		for i, point in ipairs(pieces.points) do
			local x = info.runes and info.runes[i] - 75 or (i - (info[4] + 1) / 2) * info[5]
			if point.ring then
				local w, h = ArtSize(info[1], 22, 21)
				point.ring:SetPoint("CENTER", x * scale, 0)
				point.ring:SetSize(w * scale, h * scale)
			end
			if point.icon then
				local w, h = 18, 19
				if not info.runes then w, h = ArtSize(info[3], 15, 16) end
				point.icon:SetPoint("CENTER", x * scale, 0)
				point.icon:SetSize(w * scale, h * scale)
			end
		end
	end
	-- Everything as the settings say now. Its width and height.
	function holder:Dress(show)
		local look = Look()
		local root, realHolder, realHealth, realPower = Parts()
		local gap = ns.PersonalBarGap(look)
		local space = 0
		if root and type(root.GetBarPadding) == "function" then
			local ok, padding = pcall(root.GetBarPadding, root)
			if ok and Plain(padding) and padding >= 0 and padding <= 20 then space = padding end
		end
		local below = gap or space
		local healthW, healthH = GameSize(realHolder, BAR_W, BAR_H)
		local powerW, powerH = GameSize(realPower, BAR_W, BAR_H)
		local formLook = FormLook(look)
		local hr, hg, hb = HealthColor(look)
		local mana = FormColor(look)
		local color = POWER_BLUE
		if show.token ~= "MANA" then
			local info = _G.PowerBarColor and _G.PowerBarColor[show.token]
			color = type(info) == "table" and info.r and { info.r, info.g, info.b } or { 1, 1, 0 }
		end
		local manaFade = FadeOf(look, "prdMana")
		local y, wide = 0, 0
		local function Place(bar, on, sheet, key, w, h, width, art, c, fade, real, under)
			bar.base = c -- (its color, for the page's gradient dots)
			bar:SetShown(on and true or false)
			if not on then return end
			if not (sheet and ns.SetBarTexture(bar, sheet.prdTexture, bar == self.health)) then
				bar:SetStatusBarTexture(art)
				local fill = bar:GetStatusBarTexture()
				if fill and fill.SetDesaturated then fill:SetDesaturated(false) end
			end
			h = h * (tonumber((sheet or DEFAULTS)[key]) or 1)
			w = TargetWidth(sheet, width, real or bar, w)
			bar:SetSize(w, math.max(1, h))
			y = y + under
			bar:ClearAllPoints()
			bar:SetPoint("TOP", self, "TOP", 0, -y)
			y, wide = y + h, math.max(wide, w)
			bar:SetStatusBarColor(c[1], c[2], c[3])
			ns.UnitStyleSetFade(bar:GetStatusBarTexture(), c[1], c[2], c[3], fade)
			bar.game:SetShown(not sheet or sheet.prdBorder == "game")
			if sheet then DressSkin(bar.skin, sheet) else UndressSkin(bar.skin) end
		end
		Place(self.health, true, look, "prdHealthHeight", healthW, healthH, "prdHealthWidth", GameArt(realHealth),
			hr and { hr, hg, hb } or { 0, 0.8, 0 }, FadeOf(look, "prd"), realHolder, 0)
		Place(self.power, true, look, "prdPowerHeight", powerW, powerH, "prdPowerWidth", GameArt(realPower),
			show.token == "MANA" and mana or color, FadeOf(look, "prdPower"), realPower, below)
		Place(self.form, show.form, formLook, "prdFormHeight", powerW, powerH, "prdFormWidth", BAR_ART,
			formLook and mana or SECOND_BLUE, formLook and manaFade or nil, realPower, formLook and below or space)
		pieces:SetShown(show.pieces and true or false)
		if show.pieces then
			local _, class = UnitClass("player")
			if not pieces.class then MakePoints((ns.isRetail or ns.PersonalHasPieces()) and POINTS[class] and class or "ROGUE") end
			local info, scale = POINTS[pieces.class], tonumber(look.prdPiecesScale) or 1
			y = y + (info[6] + space) * scale
			pieces:SetSize(math.max(1, (info.runes and 137 or info[4] * info[5]) * scale), math.max(1, 15 * scale))
			pieces:ClearAllPoints()
			pieces:SetPoint("TOP", self, "TOP", 0, -y)
			PlacePoints(scale)
			y, wide = y + 15 * scale, math.max(wide, pieces:GetWidth())
		end
		local manaArt = ns.PersonalManaArt and ns.PersonalManaArt() or BAR_ART
		Place(self.mana, show.mana, look, "prdManaHeight", powerW, powerH, "prdManaWidth", manaArt,
			mana or ns.PersonalManaArt and select(2, ns.PersonalManaArt(ns.StyleTexturePath(look.prdTexture) ~= nil)) or SECOND_BLUE, manaFade, realPower, gap or 2)
		if show.mana and mana and not ns.StyleTexturePath(look.prdTexture) then
			local fill = self.mana:GetStatusBarTexture()
			if fill and fill.SetDesaturated then fill:SetDesaturated(true) end
		end
		self:SetSize(math.max(1, wide), math.max(1, y))
		return wide, y
	end
	return holder
end
end) -- (ns.Module "style")
