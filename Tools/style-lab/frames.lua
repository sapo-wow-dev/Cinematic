-- Real layout for the offline stand-in (Tools/offline/wow.lua): frames keep
-- their anchors, sizes, textures, fonts and colors, and work out where they
-- are as the game would, so the addon's own preview code can be run outside
-- the game and what it drew read back (Dump). For Tools/style-lab, not the
-- addon. Install(wow) before the addon's files load.

local F = {}

local UI_W, UI_H = 1920, 1080

-- The game's font objects the addon asks for by name: file, size, color.
local FRIZ, ARIALN = "Fonts\\FRIZQT__.TTF", "Fonts\\ARIALN.TTF"
local GOLD, WHITE, GREY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.5, 0.5, 0.5 }
local FONTS = {
	GameFontNormal = { FRIZ, 12, GOLD }, GameFontNormalSmall = { FRIZ, 10, GOLD },
	GameFontNormalLarge = { FRIZ, 16, GOLD }, GameFontNormalHuge = { FRIZ, 20, GOLD },
	GameFontNormalMed3 = { FRIZ, 14, GOLD }, GameFontNormalMed2 = { FRIZ, 14, GOLD },
	GameFontHighlight = { FRIZ, 12, WHITE }, GameFontHighlightSmall = { FRIZ, 10, WHITE },
	GameFontHighlightLarge = { FRIZ, 16, WHITE }, GameFontHighlightMedium = { FRIZ, 14, WHITE },
	GameFontHighlightHuge = { FRIZ, 20, WHITE }, GameFontHighlightOutline = { FRIZ, 12, WHITE, "OUTLINE" },
	GameFontDisable = { FRIZ, 12, GREY }, GameFontDisableSmall = { FRIZ, 10, GREY },
	GameFontDisableLarge = { FRIZ, 16, GREY }, GameFontWhite = { FRIZ, 12, WHITE },
	GameFontRed = { FRIZ, 12, { 1, 0.1, 0.1 } }, GameFontGreen = { FRIZ, 12, { 0.1, 1, 0.1 } },
	GameTooltipHeaderText = { FRIZ, 14, WHITE }, GameTooltipText = { FRIZ, 12, WHITE },
	GameTooltipTextSmall = { FRIZ, 10, WHITE }, NumberFontNormal = { ARIALN, 14, WHITE, "OUTLINE" },
	NumberFontNormalSmall = { ARIALN, 12, WHITE, "OUTLINE" }, ChatFontNormal = { ARIALN, 14, WHITE },
	SystemFont_Shadow_Med1 = { FRIZ, 12, WHITE }, QuestFont = { FRIZ, 13, { 0.1, 0.07, 0.03 } },
	SubZoneTextFont = { FRIZ, 26, GOLD }, ZoneTextFont = { FRIZ, 32, GOLD },
}

local gen = 0 -- (layout changed: every worked-out rect is stale)
local function Dirty() gen = gen + 1 end

-- Another UI size (UIParent's, the screen's): 1366 x 768 is UI scale 1 at
-- 16:9. Back with F.SetUISize(1920, 1080).
function F.SetUISize(w, h)
	UI_W, UI_H = w, h
	Dirty()
end

-- How wide text is, near enough, without its font. (Measured in game on
-- Forever, FRIZQT, CDM grid run 25, 2026-11-22: "Open world" 63.3 at 10, 70 at
-- 12; 10 M 109.2/125.8; 10 i 34.2/35. The old flat guess ran ~20% short, so
-- the lab passed chips the game cut. Within ~5% now; sizes past 10 grow
-- slower than the number says.)
local function CharWidth(c)
	if c:find("[il%.,'!|:;j]") then return 0.34
	elseif c:find("[frt]") then return 0.42
	elseif c == " " then return 0.32
	elseif c:find("[MW]") then return 1.09
	elseif c:find("[mw]") then return 0.95
	elseif c:find("[OQDGC]") then return 0.86
	elseif c:find("%u") then return 0.72
	elseif c:find("[bdghnopqu]") then return 0.62
	end
	return 0.56
end
local function TextWidth(text, size, font)
	-- (F.atlasText, the Emote Vision lab's: an inline atlas as its markup's width
	-- at 12 pt, bigger with the font. A little over the game's, so a problem shows
	-- here first: 24 and 36 against 21.7 and 34.1 at 100% and 150%, run q367d.)
	local atlas = 0
	if F.atlasText then
		text = tostring(text or ""):gsub("|A:[^:|]+:%d+:(%d+)[^|]*|a", function(w)
			atlas = atlas + tonumber(w) * size / 12
			return ""
		end)
	end
	size = size <= 10 and size or 10 + (size - 10) * 0.75
	text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  ")
	local width, line = 0, 0
	for i = 1, #text do
		local c = text:sub(i, i)
		if c == "\n" then
			width = math.max(width, line)
			line = 0
		elseif c:byte() >= 0xE3 and c:byte() <= 0xEF then
			-- (A Chinese, Japanese or Korean character, or full-width punctuation:
			-- three bytes, as wide as the font is high, as those fonts draw them.
			-- Counted as an average Latin letter before, they came out half as
			-- wide: koKR/zhCN showed 8 states with findings to English's 11,
			-- 2026-12-06. Not measured in game. U+2000-2FFF ("...", "·") stays
			-- below: lead byte 0xE2.)
			line = line + size * 1.06
		elseif c:byte() < 128 or c:byte() >= 192 then
			line = line + size * 1.06 * CharWidth(c) -- (1.06: a little wide, so a cut shows here first)
		end
	end
	-- (F.fontFit: a lab's own factors by font file, as { arialn = 0.75 }: the
	-- narrow fonts a lab has measured in game. Unset: none, every lab as it was.)
	local fit = 1
	if F.fontFit and font then
		local low = tostring(font):lower()
		for key, factor in pairs(F.fontFit) do
			if low:find(key, 1, true) then fit = factor end
		end
	end
	return math.max(width, line) * fit + atlas
end

local function Scale(o)
	local s = 1
	while o do
		s = s * (rawget(o, "_scale") or 1)
		o = rawget(o, "_parent")
	end
	return s
end
local function Alpha(o)
	local a = 1
	while o do
		a = a * (rawget(o, "_alpha") or 1)
		o = rawget(o, "_parent")
	end
	return a
end
local function Visible(o)
	while o do
		if rawget(o, "_shown") == false then return false end
		o = rawget(o, "_parent")
	end
	return true
end
F.Alpha, F.Visible, F.Scale = Alpha, Visible, Scale

-- The animation groups playing (Play to Stop), and the lab's clock for them.
F.anims = {}
local function OrderSpans(group)
	-- Each order's start and length (its longest delay + duration + end delay).
	local spans, orders = {}, {}
	for _, anim in ipairs(group._anims) do
		local o = anim._order or 1
		local len = (anim._delay or 0) + (anim._dur or 0) + (anim._endDelay or 0)
		if not spans[o] then
			spans[o] = 0
			orders[#orders + 1] = o
		end
		spans[o] = math.max(spans[o], len)
	end
	table.sort(orders)
	local starts, total = {}, 0
	for _, o in ipairs(orders) do
		starts[o] = total
		total = total + spans[o]
	end
	return starts, total
end
-- Moves every playing group on by dt seconds. A group that ends (NONE) stops
-- and its OnFinished runs.
function F.StepAnimations(dt)
	local done = {}
	for group in pairs(F.anims) do
		if not rawget(group, "_paused") then
			local _, total = OrderSpans(group)
			group._t = (group._t or 0) + dt
			if (group._loop or "NONE") == "NONE" and group._t >= total then done[#done + 1] = group end
		end
	end
	for _, group in ipairs(done) do
		F.anims[group] = nil
		group._t = 0
		local fn = group._scripts and group._scripts.OnFinished
		if fn then pcall(fn, group) end
	end
end
local function Smoothed(p, how)
	if how == "IN" then return p * p end
	if how == "OUT" then return 1 - (1 - p) * (1 - p) end
	if how == "IN_OUT" then return p < 0.5 and 2 * p * p or 1 - 2 * (1 - p) * (1 - p) end
	return p
end
-- What o's playing groups do to it now: x, y offset (its own units), x, y
-- scale, degrees turned, alpha times, the scale's origin ({ point, x, y });
-- nil if none plays.
-- (Only with F.playAnimations on, the Range Vision lab's: the Style and
-- Menu Labs never step the clock, and drew what's under an animation as it
-- rests; their shots and baselines stay as they were.)
F.playAnimations = false
function F.AnimOf(o)
	if not F.playAnimations then return nil end
	local groups = rawget(o, "_groups")
	if not groups then return nil end
	local tx, ty, sx, sy, deg, am, origin, any = 0, 0, 1, 1, 0, 1, nil, false
	for _, group in ipairs(groups) do
		if F.anims[group] then
			any = true
			local starts, total = OrderSpans(group)
			local t = group._t or 0
			if total > 0 then
				if group._loop == "REPEAT" then
					t = t % total
				elseif group._loop == "BOUNCE" then
					t = t % (2 * total)
					if t > total then t = 2 * total - t end
				else
					t = math.min(t, total)
				end
			end
			for _, anim in ipairs(group._anims) do
				local from = starts[anim._order or 1] + (anim._delay or 0)
				local dur = anim._dur or 0
				local p = dur > 0 and math.max(0, math.min(1, (t - from) / dur)) or (t >= from and 1 or 0)
				local s = Smoothed(p, anim._smooth)
				local kind = anim._type
				if kind == "Translation" then
					tx, ty = tx + (anim._dx or 0) * s, ty + (anim._dy or 0) * s
				elseif kind == "Scale" then
					local a, b = anim._fromS or { 1, 1 }, anim._toS
					if anim._byS then a, b = { 1, 1 }, anim._byS end
					b = b or { 1, 1 }
					sx = sx * (a[1] + (b[1] - a[1]) * s)
					sy = sy * (a[2] + (b[2] - a[2]) * s)
					origin = origin or anim._origin
				elseif kind == "Rotation" then
					deg = deg + (anim._deg or 0) * s
					origin = origin or anim._origin
				elseif kind == "Alpha" and t >= from then
					-- (The latest started one says it: a later Alpha sets, not times.)
					local a0 = anim._fromA or 1
					local a1 = anim._toA or (a0 + (anim._changeA or 0))
					am = a0 + (a1 - a0) * s
				end
			end
		end
	end
	if not any then return nil end
	return tx, ty, sx, sy, deg, am, origin
end

local Rect

local function TextHeight(o)
	local text, size = o._text, o._fontSize or 12
	if not text or text == "" then return 0 end
	local lines = 1
	for _ in tostring(text):gmatch("\n") do lines = lines + 1 end
	local width = rawget(o, "_w") or rawget(o, "_anchorW")
	if width and width > 0 and rawget(o, "_wrap") ~= false then
		lines = math.max(lines, math.ceil(TextWidth(text, size) / width))
	end
	-- (F.fontHeight: a lab that measured the game's own: a line is as high as its font.)
	return lines * (size + (rawget(o, "_spacing") or 0) + (F.fontHeight and 0 or 1))
end

-- Natural size: what it was given, or a text's own.
local function Natural(o)
	local w, h = rawget(o, "_w"), rawget(o, "_h")
	if o._kind == "FontString" then
		w = (w and w > 0) and w or TextWidth(o._text, rawget(o, "_fontSize") or 12, rawget(o, "_font"))
		h = (h and h > 0) and h or TextHeight(o)
	end
	return w or 0, h or 0
end

local PX = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5, TOPRIGHT = 1, RIGHT = 1,
	BOTTOMRIGHT = 1 }
local PY = { TOPLEFT = 1, TOP = 1, TOPRIGHT = 1, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5, BOTTOMLEFT = 0, BOTTOM = 0,
	BOTTOMRIGHT = 0 }

-- The rect, in screen units, y up: left, bottom, width, height (nil: no anchors,
-- not drawn; a loop of anchors comes out nil too).
function Rect(o)
	if rawget(o, "_rectGen") == gen then
		local r = rawget(o, "_rect")
		if r then return r[1], r[2], r[3], r[4] end
		return nil
	end
	if rawget(o, "_inRect") then return nil end
	o._inRect = true
	local left, bottom, width, height
	local scale = Scale(o)
	local fillOf = rawget(o, "_fillOf")
	if o._name == "UIParent" or o._name == "WorldFrame" then
		left, bottom, width, height = 0, 0, UI_W, UI_H
	elseif fillOf then
		-- (A status bar's fill: as long as its value.)
		local bar = fillOf
		local l, b, w, h = Rect(bar)
		if l then
			local lo, hi = rawget(bar, "_min") or 0, rawget(bar, "_max") or 1
			local value = rawget(bar, "_value") or 0
			local part = hi > lo and math.max(0, math.min(1, (value - lo) / (hi - lo))) or 0
			if rawget(bar, "_orient") == "VERTICAL" then
				left, bottom, width, height = l, b, w, h * part
			elseif rawget(bar, "_reverse") then
				left, bottom, width, height = l + w * (1 - part), b, w * part, h
			else
				left, bottom, width, height = l, b, w * part, h
			end
		end
	else
		local points = rawget(o, "_points")
		if points and #points > 0 then
			local nw, nh = Natural(o)
			nw, nh = nw * scale, nh * scale
			local xl, xr, xc, yb, yt, yc
			for _, p in ipairs(points) do
				local rel = p[2]
				if type(rel) == "string" then rel = _G[rel] end
				if type(rel) ~= "table" or not rawget(rel, "_kind") then rel = rawget(o, "_parent") end
				local l, b, w, h
				if rel then l, b, w, h = Rect(rel) end
				if l then
					local x = l + w * PX[p[3]] + (p[4] or 0) * scale
					local y = b + h * PY[p[3]] + (p[5] or 0) * scale
					local fx, fy = PX[p[1]], PY[p[1]]
					if fx == 0 then xl = x elseif fx == 1 then xr = x else xc = x end
					if fy == 0 then yb = y elseif fy == 1 then yt = y else yc = y end
				end
			end
			if xl and xr then
				left, width = xl, xr - xl
			elseif xl then
				left, width = xl, nw
			elseif xr then
				left, width = xr - nw, nw
			elseif xc then
				left, width = xc - nw / 2, nw
			end
			if yb and yt then
				bottom, height = yb, yt - yb
			elseif yb then
				bottom, height = yb, nh
			elseif yt then
				bottom, height = yt - nh, nh
			elseif yc then
				bottom, height = yc - nh / 2, nh
			end
			if left and not bottom then bottom, height = 0, nh end
			if bottom and not left then left, width = 0, nw end
			-- (A text between two anchors wraps to them: taller than one line.)
			if o._kind == "FontString" and left and xl and xr and not (yb and yt) then
				o._anchorW = width / scale
				local h2 = TextHeight(o) * scale
				if yt then bottom = yt - h2 elseif yc then bottom = yc - h2 / 2 elseif yb then bottom = yb end
				height = h2
			end
		end
	end
	o._inRect = nil
	o._rectGen = gen
	if left then
		o._rect = { left, bottom, width, height }
		return left, bottom, width, height
	end
	o._rect = nil
	return nil
end
F.Rect = Rect

function F.Install(wow)
	local M = wow.Methods
	local NewObject = wow.NewObject
	local order = 0
	local function Next()
		order = order + 1
		return order
	end

	local function Set(name, fn) M[name] = fn end

	-- Anchors and size.
	local function Point(self, point, a, b, c, d)
		local relative, relPoint, x, y
		if type(a) == "number" then
			x, y = a, b
		elseif type(b) == "number" then
			relative, x, y = a, b, c
		else
			relative, relPoint, x, y = a, b, c, d
		end
		point = tostring(point):upper()
		relPoint = relPoint and tostring(relPoint):upper() or point
		if not PX[point] or not PX[relPoint] then return end
		local points = rawget(self, "_points")
		if not points then
			points = {}
			self._points = points
		end
		for i, each in ipairs(points) do
			if each[1] == point then
				table.remove(points, i)
				break
			end
		end
		points[#points + 1] = { point, relative or rawget(self, "_parent"), relPoint, tonumber(x) or 0, tonumber(y) or 0 }
		Dirty()
	end
	Set("SetPoint", Point)
	Set("ClearAllPoints", function(self)
		self._points = nil
		Dirty()
	end)
	Set("SetAllPoints", function(self, relative)
		if relative == true or relative == nil then relative = rawget(self, "_parent") end
		self._points = { { "TOPLEFT", relative, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", relative, "BOTTOMRIGHT", 0, 0 } }
		Dirty()
	end)
	Set("GetNumPoints", function(self)
		local points = rawget(self, "_points")
		return points and #points or 0
	end)
	Set("GetPoint", function(self, i)
		local points = rawget(self, "_points")
		local p = points and points[i or 1]
		if p then return p[1], p[2], p[3], p[4], p[5] end
	end)
	local function Size(self, w, h)
		-- (A stub's "number", from a game frame that isn't here: nothing.)
		if type(w) ~= "number" then w = 0 end
		if type(h) ~= "number" then h = h == nil and w or 0 end
		self._w, self._h = w, h
		Dirty()
		local script = self._scripts and self._scripts.OnSizeChanged
		if script and not rawget(self, "_inSize") then
			self._inSize = true
			pcall(script, self, self._w, self._h)
			self._inSize = nil
		end
	end
	Set("SetSize", Size)
	Set("SetWidth", function(self, w) Size(self, w, rawget(self, "_h") or 0) end)
	Set("SetHeight", function(self, h) Size(self, rawget(self, "_w") or 0, h) end)
	Set("SetScale", function(self, s)
		self._scale = s
		Dirty()
	end)
	Set("GetScale", function(self) return rawget(self, "_scale") or 1 end)
	Set("GetEffectiveScale", function(self) return Scale(self) end)
	Set("SetParent", function(self, parent)
		local old = rawget(self, "_parent")
		if old and rawget(old, "_children") then
			for i, child in ipairs(old._children) do
				if child == self then
					table.remove(old._children, i)
					break
				end
			end
		end
		-- (A texture or text moves with its list too: hiding the new parent hides it.)
		local region = false
		if old and rawget(old, "_regions") then
			for i, each in ipairs(old._regions) do
				if each == self then
					table.remove(old._regions, i)
					region = true
					break
				end
			end
		end
		-- (Engine rule all.editbox.regions-stay: the game crashes at the next /reload.)
		if region and parent ~= old and rawget(old, "_kind") == "EditBox" then
			error("an EditBox's region given another parent: crashes the game at the next /reload", 2)
		end
		self._parent = parent
		if parent and rawget(parent, "_children") then table.insert(parent._children, self) end
		if region and parent and rawget(parent, "_regions") then table.insert(parent._regions, self) end
		Dirty()
	end)
	local function Own(self, fn)
		local l, b, w, h = Rect(self)
		if not l then return nil end
		local s = Scale(self)
		return fn(l / s, b / s, w / s, h / s)
	end
	Set("GetLeft", function(self) return Own(self, function(l) return l end) end)
	Set("GetRight", function(self) return Own(self, function(l, _, w) return l + w end) end)
	Set("GetBottom", function(self) return Own(self, function(_, b) return b end) end)
	Set("GetTop", function(self) return Own(self, function(_, b, _, h) return b + h end) end)
	Set("GetCenter", function(self)
		local l, b, w, h = Rect(self)
		if not l then return nil end
		local s = Scale(self)
		return (l + w / 2) / s, (b + h / 2) / s
	end)
	local function Width(self)
		local l, _, w = Rect(self)
		if l then return w / Scale(self) end
		return (Natural(self))
	end
	local function Height(self)
		local l, _, _, h = Rect(self)
		if l then return h / Scale(self) end
		return select(2, Natural(self))
	end
	Set("GetWidth", Width)
	Set("GetHeight", Height)
	Set("GetSize", function(self) return Width(self), Height(self) end)
	Set("GetRect", function(self)
		local l, b, w, h = Rect(self)
		if not l then return nil end
		local s = Scale(self)
		return l / s, b / s, w / s, h / s
	end)

	-- (Frames only, as the game's: the stand-in keeps textures and text in
	-- _children too, and a preview's fit (StylePages.lua ApplyFit) zoomed
	-- its own title 2x off the page. Menu Lab, Style Themes, 2026-12-06.)
	local REGION = { Texture = true, FontString = true, AnimationGroup = true, Animation = true }
	Set("GetChildren", function(self)
		local list = {}
		for _, child in ipairs(rawget(self, "_children") or {}) do
			if not REGION[child._kind] then list[#list + 1] = child end
		end
		return unpack(list)
	end)
	Set("GetNumChildren", function(self) return select("#", self:GetChildren()) end)

	-- Shown, alpha, levels.
	Set("SetAlpha", function(self, a)
		self._alpha = a
		local color = rawget(self, "_vc")
		if color then color[4] = 1 end
	end)
	Set("GetAlpha", function(self) return rawget(self, "_alpha") or 1 end)
	Set("GetEffectiveAlpha", function(self) return Alpha(self) end)
	Set("IsVisible", function(self) return Visible(self) end)
	local function Fire(self, script)
		local fn = self._scripts and self._scripts[script]
		if fn then pcall(fn, self) end
	end
	Set("Show", function(self)
		local was = rawget(self, "_shown")
		self._shown = true
		if not was then Fire(self, "OnShow") end
	end)
	Set("Hide", function(self) self._shown = false end)
	Set("SetShown", function(self, shown)
		if shown then self:Show() else self:Hide() end
	end)
	Set("SetFrameLevel", function(self, level) self._level = level end)
	Set("GetFrameLevel", function(self)
		local level = rawget(self, "_level")
		if level then return level end
		local parent = rawget(self, "_parent")
		return parent and parent.GetFrameLevel and parent:GetFrameLevel() + 1 or 0
	end)
	Set("SetFrameStrata", function(self, strata) self._strata = strata end)
	Set("GetFrameStrata", function(self) return rawget(self, "_strata") or "MEDIUM" end)
	Set("SetClipsChildren", function(self, on) self._clips = on end)

	-- Regions.
	local function Region(self, kind, name, layer, sub)
		local r = NewObject(kind, name, self)
		table.insert(self._regions, r)
		r._layer, r._sub = layer or (kind == "FontString" and "OVERLAY" or "ARTWORK"), sub or 0
		r._order = Next()
		return r
	end
	Set("CreateTexture", function(self, name, layer, _, sub) return Region(self, "Texture", name, layer, sub) end)
	Set("CreateMaskTexture", function(self, name, layer, _, sub)
		local r = Region(self, "Texture", name, layer, sub)
		r._isMask = true
		return r
	end)
	Set("CreateLine", function(self, name, layer)
		local r = Region(self, "Texture", name, layer)
		r._isLine = true
		return r
	end)
	Set("CreateFontString", function(self, name, layer, template)
		local r = Region(self, "FontString", name, layer)
		r._wrap = true
		if template then r:SetFontObject(template) end
		return r
	end)
	Set("GetDrawLayer", function(self) return self._layer, self._sub end)
	Set("SetDrawLayer", function(self, layer, sub) self._layer, self._sub = layer, sub or 0 end)

	-- Textures.
	Set("SetTexture", function(self, file)
		self._file, self._atlas, self._color = file, nil, nil
		return true
	end)
	Set("GetTexture", function(self) return rawget(self, "_file") or rawget(self, "_atlas") end)
	Set("SetAtlas", function(self, atlas)
		self._atlas, self._file, self._color = atlas, nil, nil
		return true
	end)
	Set("GetAtlas", function(self) return rawget(self, "_atlas") end)
	Set("SetColorTexture", function(self, r, g, b, a)
		self._color, self._file, self._atlas = { r or 0, g or 0, b or 0, a or 1 }, nil, nil
	end)
	Set("SetVertexColor", function(self, r, g, b, a)
		-- (Its opacity and SetAlpha's are one, the last set wins; a gradient's gone, as in the game.)
		if a and rawget(self, "_alpha") then self._alpha = 1 end
		self._vc, self._grad = { r or 1, g or 1, b or 1, a or 1 }, nil
	end)
	Set("GetVertexColor", function(self)
		local c = rawget(self, "_vc") or { 1, 1, 1, 1 }
		return c[1], c[2], c[3], c[4]
	end)
	Set("SetTexCoord", function(self, ...) self._coord = { ... } end)
	Set("GetTexCoord", function(self)
		local c = rawget(self, "_coord")
		if c then return unpack(c) end
		return 0, 1, 0, 1
	end)
	Set("SetHorizTile", function(self, on) self._tile = on end)
	Set("SetVertTile", function() end)
	Set("SetDesaturated", function(self, on) self._desat = on and true or false end)
	-- (0 to 1 in the game; drawn here gray past the half.)
	Set("SetDesaturation", function(self, share) self._desat = (tonumber(share) or 0) > 0.5 end)
	Set("SetBlendMode", function(self, mode) self._blend = mode end)
	Set("GetBlendMode", function(self) return rawget(self, "_blend") or "BLEND" end)
	Set("SetRotation", function(self, angle) self._rot = angle end)
	Set("SetGradient", function(self, orient, a, b)
		if type(a) == "table" and type(b) == "table" then
			self._grad = { orient, { a.r or a[1], a.g or a[2], a.b or a[3], a.a or a[4] or 1 },
				{ b.r or b[1], b.g or b[2], b.b or b[3], b.a or b[4] or 1 } }
		end
	end)
	Set("SetGradientAlpha", function(self, orient, r1, g1, b1, a1, r2, g2, b2, a2)
		self._grad = { orient, { r1, g1, b1, a1 }, { r2, g2, b2, a2 } }
	end)
	-- (Cut in nine: the corners this many of the picture's pixels, as many units on screen. All 0: whole again.)
	Set("SetTextureSliceMargins", function(self, left, top, right, bottom)
		self._slice = (left > 0 or top > 0 or right > 0 or bottom > 0) and { left, top, right, bottom } or nil
	end)
	Set("ClearTextureSlice", function(self) self._slice = nil end)
	Set("AddMaskTexture", function(self, mask) self._mask = mask end)
	Set("RemoveMaskTexture", function(self) self._mask = nil end)

	-- Text.
	local function FontFrom(self, source)
		if type(source) == "string" then source = _G[source] end
		local info = type(source) == "table" and rawget(source, "_fontInfo")
		if not info then return end
		-- (The object's font as it is now: the Tooltips page sets the game's own.)
		self._font, self._fontSize, self._tall = rawget(source, "_font"), rawget(source, "_fontSize"), nil
		self._fontFlags = rawget(source, "_fontFlags") or ""
		self._textColor = { info[3][1], info[3][2], info[3][3], 1 }
		self._fontObject = source
	end
	Set("SetFontObject", function(self, source)
		FontFrom(self, source)
		Dirty()
	end)
	Set("GetFontObject", function(self) return rawget(self, "_fontObject") end)
	Set("SetFont", function(self, file, size, flags)
		self._font, self._fontSize, self._fontFlags, self._tall = file, size, flags or "", nil
		Dirty()
		return true
	end)
	Set("GetFont", function(self)
		return rawget(self, "_font") or FRIZ, rawget(self, "_fontSize") or 12, rawget(self, "_fontFlags") or ""
	end)
	Set("SetText", function(self, text)
		if self._kind == "Button" then
			self:GetFontString()._text = text
		else
			self._text = text
		end
		Dirty()
	end)
	Set("GetText", function(self)
		if self._kind == "Button" then
			local label = rawget(self, "_label")
			return label and label._text
		end
		-- (An edit box gives "" with nothing typed, as in the game.)
		return rawget(self, "_text") or (self._kind == "EditBox" and "" or nil)
	end)
	Set("SetFormattedText", function(self, fmt, ...) self:SetText(fmt:format(...)) end)
	Set("SetTextColor", function(self, r, g, b, a) self._textColor = { r or 1, g or 1, b or 1, a or 1 } end)
	Set("GetTextColor", function(self)
		local c = rawget(self, "_textColor") or { 1, 1, 1, 1 }
		return c[1], c[2], c[3], c[4]
	end)
	Set("SetShadowColor", function(self, r, g, b, a) self._shadowColor = { r, g, b, a or 1 } end)
	Set("GetShadowColor", function(self)
		local c = rawget(self, "_shadowColor") or { 0, 0, 0, 1 }
		return c[1], c[2], c[3], c[4]
	end)
	Set("SetShadowOffset", function(self, x, y) self._shadow = { x or 0, y or 0 } end)
	Set("GetShadowOffset", function(self)
		local s = rawget(self, "_shadow") or { 0, 0 }
		return s[1], s[2]
	end)
	Set("SetJustifyH", function(self, how) self._justH = how end)
	Set("GetJustifyH", function(self) return rawget(self, "_justH") or "CENTER" end)
	Set("SetJustifyV", function(self, how) self._justV = how end)
	Set("GetJustifyV", function(self) return rawget(self, "_justV") or "MIDDLE" end)
	Set("SetWordWrap", function(self, on) self._wrap = on end)
	Set("SetSpacing", function(self, n) self._spacing = n end)
	Set("SetMaxLines", function(self, n) self._maxLines = n end)
	-- (Text scale: widths follow it, as the game's GetStringWidth does (engine
	-- rule all.fontstring.scale-steps-by-font-size). 2026-12-10.)
	Set("SetTextScale", function(self, scale) self._textScale = scale end)
	-- (Drawn that tall for now, till its font's set again: a crit's pop.)
	Set("SetTextHeight", function(self, height) self._tall = height end)
	Set("GetTextScale", function(self) return rawget(self, "_textScale") or 1 end)
	Set("GetStringWidth", function(self)
		return TextWidth(rawget(self, "_text"), rawget(self, "_fontSize") or 12, rawget(self, "_font")) * (rawget(self, "_textScale") or 1)
	end)
	Set("GetUnboundedStringWidth", function(self)
		return TextWidth(rawget(self, "_text"), rawget(self, "_fontSize") or 12, rawget(self, "_font")) * (rawget(self, "_textScale") or 1)
	end)
	Set("GetStringHeight", function(self) return TextHeight(self) end)
	Set("GetLineHeight", function(self) return (rawget(self, "_fontSize") or 12) + 1 end)
	Set("GetNumLines", function(self)
		return math.max(1, math.floor(TextHeight(self) / ((rawget(self, "_fontSize") or 12) + 1)))
	end)

	-- Status bars.
	local function Fill(self)
		local fill = rawget(self, "_fill")
		if not fill then
			fill = self:CreateTexture(nil, "ARTWORK")
			fill._fillOf = self
			self._fill = fill
		end
		return fill
	end
	Set("SetStatusBarTexture", function(self, file)
		local fill = Fill(self)
		if type(file) == "table" then
			fill._file, fill._atlas, fill._color = rawget(file, "_file"), rawget(file, "_atlas"), rawget(file, "_color")
		else
			fill._file, fill._atlas, fill._color = file, nil, nil
		end
		return true
	end)
	Set("GetStatusBarTexture", function(self) return Fill(self) end)
	Set("SetStatusBarColor", function(self, r, g, b, a) Fill(self)._vc = { r or 1, g or 1, b or 1, a or 1 } end)
	Set("GetStatusBarColor", function(self)
		local c = rawget(Fill(self), "_vc") or { 1, 1, 1, 1 }
		return c[1], c[2], c[3], c[4]
	end)
	Set("SetMinMaxValues", function(self, lo, hi)
		self._min, self._max = lo, hi
		Dirty()
	end)
	Set("GetMinMaxValues", function(self) return rawget(self, "_min") or 0, rawget(self, "_max") or 1 end)
	Set("SetValue", function(self, value)
		self._value = value
		Dirty()
	end)
	Set("GetValue", function(self) return rawget(self, "_value") or 0 end)
	Set("SetOrientation", function(self, how)
		self._orient = how
		Dirty()
	end)
	Set("SetReverseFill", function(self, on)
		self._reverse = on
		Dirty()
	end)
	Set("SetFillStyle", function(self, how)
		self._reverse = how == "REVERSE"
		Dirty()
	end)

	-- Buttons.
	local function ButtonPiece(key)
		return function(self, file)
			local piece = rawget(self, key)
			if not piece then
				piece = self:CreateTexture(nil, key == "_highlightTex" and "HIGHLIGHT" or "ARTWORK")
				piece:SetAllPoints()
				self[key] = piece
				if key == "_pushedTex" or key == "_disabledTex" then piece._shown = false end
			end
			if type(file) == "table" then
				piece._file, piece._atlas = rawget(file, "_file"), rawget(file, "_atlas")
			else
				piece._file = file
			end
		end
	end
	local function ButtonGet(key)
		return function(self) return rawget(self, key) end
	end
	for name, key in pairs({ Normal = "_normalTex", Pushed = "_pushedTex", Disabled = "_disabledTex",
		Highlight = "_highlightTex", Checked = "_checkedTex" }) do
		Set("Set" .. name .. "Texture", ButtonPiece(key))
		Set("Get" .. name .. "Texture", ButtonGet(key))
	end
	Set("GetFontString", function(self)
		local label = rawget(self, "_label")
		if not label then
			label = self:CreateFontString(nil, "OVERLAY", rawget(self, "_normalFont") or "GameFontNormal")
			label:SetPoint("CENTER")
			self._label = label
		end
		return label
	end)
	Set("SetFontString", function(self, label) self._label = label end)
	Set("SetNormalFontObject", function(self, source)
		self._normalFont = source
		self:GetFontString():SetFontObject(source)
	end)
	Set("SetEnabled", function(self, on) self._disabled = not on end)
	Set("Enable", function(self) self._disabled = false end)
	Set("Disable", function(self) self._disabled = true end)
	Set("IsEnabled", function(self) return not rawget(self, "_disabled") end)
	Set("GetThumbTexture", function(self) return rawget(self, "_thumb") end)
	Set("SetThumbTexture", function(self, file)
		local thumb = rawget(self, "_thumb") or self:CreateTexture(nil, "OVERLAY")
		thumb._file = file
		self._thumb = thumb
	end)

	-- Backdrops.
	Set("SetBackdrop", function(self, info) self.backdropInfo = info end)
	Set("SetBackdropColor", function(self, r, g, b, a) self._bdColor = { r, g, b, a or 1 } end)
	Set("GetBackdropColor", function(self)
		local c = rawget(self, "_bdColor") or { 1, 1, 1, 1 }
		return c[1], c[2], c[3], c[4]
	end)
	Set("SetBackdropBorderColor", function(self, r, g, b, a) self._bdEdge = { r, g, b, a or 1 } end)
	Set("GetBackdropBorderColor", function(self)
		local c = rawget(self, "_bdEdge") or { 1, 1, 1, 1 }
		return c[1], c[2], c[3], c[4]
	end)

	-- Lines (CreateLine): two ends, each a point of a frame, and a thickness.
	-- Dump draws them as a "line" item. (The Range Vision lab's click line.)
	local function LineEnd(self, key, point, relative, x, y)
		if type(relative) == "number" then relative, x, y = rawget(self, "_parent"), relative, x end
		self[key] = { tostring(point):upper(), relative or rawget(self, "_parent"), tonumber(x) or 0, tonumber(y) or 0 }
	end
	Set("SetStartPoint", function(self, point, relative, x, y) LineEnd(self, "_lineA", point, relative, x, y) end)
	Set("SetEndPoint", function(self, point, relative, x, y) LineEnd(self, "_lineB", point, relative, x, y) end)
	Set("SetThickness", function(self, px) self._thick = px end)
	Set("GetThickness", function(self) return rawget(self, "_thick") or 1 end)

	-- Animation groups, played on the lab's clock (F.StepAnimations): their
	-- Translation, Scale, Rotation and Alpha, in order, with delays, smoothing
	-- and looping as the game's do. What a group does now is read by Dump
	-- (F.AnimOf), drawn over the region's own place: like the game, it never
	-- moves the layout. Off the clock (no F.StepAnimations), nothing moves.
	local function Kind(self) return rawget(self, "_kind") end
	Set("CreateAnimationGroup", function(self)
		local group = NewObject("AnimationGroup", nil, self)
		group._owner, group._anims, group._loop, group._t, group._dir = self, {}, "NONE", 0, 1
		local list = rawget(self, "_groups")
		if not list then
			list = {}
			self._groups = list
		end
		list[#list + 1] = group
		return group
	end)
	local frameSetScale, frameCreateAnimation = M.SetScale, M.CreateAnimation
	Set("CreateAnimation", function(self, kind)
		if Kind(self) ~= "AnimationGroup" then return frameCreateAnimation(self, kind) end
		local anim = NewObject("Animation", nil, self)
		anim._type, anim._dur, anim._order, anim._delay, anim._endDelay = tostring(kind), 0, 1, 0, 0
		anim._group = self
		self._anims[#self._anims + 1] = anim
		return anim
	end)
	Set("SetLooping", function(self, how) self._loop = how or "NONE" end)
	Set("GetLooping", function(self) return rawget(self, "_loop") or "NONE" end)
	Set("Play", function(self)
		if Kind(self) ~= "AnimationGroup" then return end
		if not F.anims[self] then
			self._t, self._dir = 0, 1
			F.anims[self] = true
		end
		self._paused = nil
	end)
	Set("Stop", function(self)
		if Kind(self) ~= "AnimationGroup" then return end
		F.anims[self] = nil
		self._t, self._paused = 0, nil
	end)
	Set("Pause", function(self) self._paused = true end)
	Set("Finish", function(self) F.anims[self] = nil end)
	Set("IsPlaying", function(self) return F.anims[self] == true and not rawget(self, "_paused") end)
	Set("IsPaused", function(self) return rawget(self, "_paused") == true end)
	Set("GetAnimations", function(self) return unpack(rawget(self, "_anims") or {}) end)
	Set("SetDuration", function(self, s) self._dur = s end)
	Set("GetDuration", function(self) return rawget(self, "_dur") or 0 end)
	Set("SetOrder", function(self, n) self._order = n end)
	Set("SetStartDelay", function(self, s) self._delay = s end)
	Set("SetEndDelay", function(self, s) self._endDelay = s end)
	Set("SetSmoothing", function(self, how) self._smooth = how end)
	Set("SetOffset", function(self, x, y) self._dx, self._dy = x, y end)
	Set("SetDegrees", function(self, d) self._deg = d end)
	Set("SetRadians", function(self, r) self._deg = math.deg(r) end)
	Set("SetOrigin", function(self, point, x, y) self._origin = { tostring(point):upper(), x or 0, y or 0 } end)
	Set("SetFromAlpha", function(self, a) self._fromA = a end)
	Set("SetToAlpha", function(self, a) self._toA = a end)
	Set("SetChange", function(self, a) self._changeA = a end)
	Set("SetScaleTo", function(self, x, y) self._toS = { x, y or x } end)
	Set("SetScaleFrom", function(self, x, y) self._fromS = { x, y or x } end)
	Set("SetFromScale", function(self, x, y) self._fromS = { x, y or x } end)
	Set("SetToScale", function(self, x, y) self._toS = { x, y or x } end)
	Set("SetScale", function(self, x, y)
		if Kind(self) == "Animation" then
			self._byS = { x, y or x }
			return
		end
		return frameSetScale(self, x)
	end)

	-- Font objects and the things the stand-in's stub would swallow.
	for name, info in pairs(FONTS) do
		local object = NewObject("Font", name)
		object._fontInfo = info
		object._font, object._fontSize, object._fontFlags = info[1], info[2], info[4] or ""
		-- (Font:GetTextColor, its own color: the left list's labels put it back.)
		object._textColor = { info[3][1], info[3][2], info[3][3], 1 }
		_G[name] = object
	end
	_G.GetScreenWidth = function() return UI_W end
	_G.GetScreenHeight = function() return UI_H end
	-- (Hooks on a frame run; hooks on the game's functions are nothing here.)
	_G.hooksecurefunc = function(a, b, c)
		if type(a) ~= "table" or not rawget(a, "_kind") then return end
		local old = a[b]
		-- (Its returns passed on without a table: the game's hooks make no
		-- garbage, so a test weighing a hook's garbage weighs ours alone.
		-- Six returns, more than any hooked method gives. 2026-12-03.)
		rawset(a, b, function(...)
			local r1, r2, r3, r4, r5, r6 = old(...)
			c(...)
			return r1, r2, r3, r4, r5, r6
		end)
	end
	_G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
	-- (What the game's templates would have given a new frame.)
	local TEMPLATES = { UIPanelButtonTemplate = { 120, 22 }, WowStyle1DropdownTemplate = { 150, 26 },
		UICheckButtonTemplate = { 26, 26 }, OptionsSliderTemplate = { 144, 17 }, InputBoxTemplate = { 100, 20 },
		UIPanelCloseButton = { 24, 24 } }
	local create = _G.CreateFrame
	_G.CreateFrame = function(kind, name, parent, template)
		local frame = create(kind, name, parent, template)
		local size = type(template) == "string" and TEMPLATES[template]
		if size then frame._w, frame._h = size[1], size[2] end
		if template == "UICheckButtonTemplate" and frame.Text then
			frame.Text:SetFontObject("GameFontHighlight")
			frame.Text:SetPoint("LEFT", frame, "RIGHT", 2, 0)
		end
		if template == "OptionsSliderTemplate" then
			frame:SetThumbTexture("")
			frame._thumb:SetSize(16, 16)
			frame._thumb:SetPoint("CENTER", frame, "LEFT", 72, 0)
		end
		return frame
	end
	Set("SetDefaultText", function(self, text) self:SetText(text) end)
	Set("OverrideText", function(self, text) self:SetText(text) end)
	-- (The modern atlases: there, as on retail.)
	_G.C_Texture = { GetAtlasInfo = function(name) return { file = name, width = 64, height = 64 } end }
end

-- Everything drawn under root, back to front, relative to root's top left:
-- { k, x, y, w, h, ... } each, in screen units, y down.
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7,
	TOOLTIP = 8 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

function F.Dump(root)
	local items, seq = {}, 0
	local rl, rb, rw, rh = Rect(root)
	if not rl then return items, 0, 0 end
	local function Top(y) return rb + rh - y end
	local function Clip(frame, clip)
		if not rawget(frame, "_clips") then return clip end
		local l, b, w, h = Rect(frame)
		if not l then return clip end
		local box = { l - rl, Top(b + h), w, h }
		if clip then
			local x2 = math.min(box[1] + box[3], clip[1] + clip[3])
			local y2 = math.min(box[2] + box[4], clip[2] + clip[4])
			box[1], box[2] = math.max(box[1], clip[1]), math.max(box[2], clip[2])
			box[3], box[4] = x2 - box[1], y2 - box[2]
		end
		return box
	end
	-- (Each region's id, the same from dump to dump: the Range Vision lab
	-- follows a piece from frame to frame. tag: a name the caller gave it.)
	local function Ident(region, item)
		local id = rawget(region, "_labId")
		if not id then
			F.lastId = (F.lastId or 0) + 1
			id = F.lastId
			region._labId = id
		end
		item.id = id
		item.tag = rawget(region, "_labTag")
	end
	-- A point of a frame, from the dump's root's top left, y down.
	local function PointOf(frame, point, x, y)
		local l, b, w, h = Rect(frame)
		if not l then return nil end
		local s = Scale(frame)
		return l + w * PX[point] + x * s - rl, Top(b + h * PY[point] + y * s)
	end
	local function Emit(region, clip, strata, level, move)
		if rawget(region, "_isMask") or region._layer == "HIGHLIGHT" then return end
		if rawget(region, "_shown") == false then return end
		if rawget(region, "_isLine") then
			local A, B = rawget(region, "_lineA"), rawget(region, "_lineB")
			local alpha = Alpha(region) * (move and move[3] or 1)
			if not (A and B) or alpha <= 0.002 then return end
			local x1, y1 = PointOf(A[2], A[1], A[3], A[4])
			local x2, y2 = PointOf(B[2], B[1], B[3], B[4])
			if not (x1 and x2) then return end
			seq = seq + 1
			local item = { k = "line", x1 = x1, y1 = y1, x2 = x2, y2 = y2, thick = (rawget(region, "_thick") or 1) * Scale(region),
				a = alpha, clip = clip, file = rawget(region, "_file"), color = rawget(region, "_color"), vc = rawget(region, "_vc"), blend = rawget(region, "_blend"),
				x = math.min(x1, x2), y = math.min(y1, y2), w = math.abs(x2 - x1), h = math.abs(y2 - y1),
				z = { strata, level, LAYER[region._layer] or 3, region._sub or 0, seq } }
			Ident(region, item)
			items[#items + 1] = item
			return
		end
		local l, b, w, h = Rect(region)
		if not l or w <= 0 or h <= 0 then return end
		local alpha = Alpha(region)
		-- (Its animations, and its frames': drawn moved, as the game draws them.)
		local s = Scale(region)
		if move then
			l, b = l + move[1] * s, b + move[2] * s
			alpha = alpha * move[3]
		end
		local tx, ty, sx, sy, deg, am, origin = F.AnimOf(region)
		if tx then
			local o = origin or { "CENTER", 0, 0 }
			local ox, oy = l + w * PX[o[1]] + o[2] * s, b + h * PY[o[1]] + o[3] * s
			l, b, w, h = ox + (l - ox) * sx, oy + (b - oy) * sy, w * sx, h * sy
			l, b = l + tx * s, b + ty * s
			alpha = alpha * am
		end
		if alpha <= 0.002 or w <= 0 or h <= 0 then return end
		seq = seq + 1
		local item = { x = l - rl, y = Top(b + h), w = w, h = h, a = alpha, clip = clip,
			z = { strata, level, LAYER[region._layer] or 3, region._sub or 0, seq } }
		Ident(region, item)
		if deg and deg ~= 0 then item.turn = math.rad(deg) end
		local get = function(key) return rawget(region, key) end
		if region._kind == "FontString" then
			local text = get("_text")
			if not text or text == "" then return end
			item.k = "text"
			item.text = tostring(text)
			item.font = get("_font") or FRIZ
			item.size = (get("_tall") or get("_fontSize") or 12) * Scale(region) * (get("_textScale") or 1)
			item.flags = get("_fontFlags") or ""
			item.color = get("_textColor") or { 1, 1, 1, 1 }
			item.shadow = get("_shadow")
			item.shadowColor = get("_shadowColor")
			item.justH = get("_justH")
			item.justV = get("_justV")
			item.wrap = get("_wrap")
			item.spacing = get("_spacing")
			-- (No height of its own: it grows from its anchor too, whatever its lines come to.)
			local top = get("_points") and get("_points")[1]
			if top and (get("_h") or 0) <= 0 and PY[top[1]] == 1 then item.justV = "TOP" end
			-- (No width of its own: it grows from its anchor, whatever the font's width.)
			local points = get("_points")
			if (get("_w") or 0) <= 0 and points and #points == 1 then
				local side = PX[points[1][1]]
				item.ax = side == 0 and "l" or side == 1 and "r" or "c"
			end
		else
			if not (get("_file") or get("_atlas") or get("_color") or get("_grad")) then return end
			item.k = "tex"
			local file = get("_file")
			item.file = type(file) == "string" and file or nil
			item.fileId = type(file) == "number" and file or nil
			item.atlas = get("_atlas")
			item.color = get("_color")
			item.vc = get("_vc")
			item.coord = get("_coord")
			item.desat = get("_desat")
			item.blend = get("_blend")
			item.tile = get("_tile") and true or nil
			item.rot = get("_rot")
			item.grad = get("_grad")
			item.slice = get("_slice")
			local bar = get("_fillOf")
			if bar then
				local lo, hi = rawget(bar, "_min") or 0, rawget(bar, "_max") or 1
				local value = rawget(bar, "_value") or 0
				item.part = hi > lo and math.max(0, math.min(1, (value - lo) / (hi - lo))) or 0
			end
			local mask = get("_mask")
			if mask then
				item.mask, item.maskSlice = rawget(mask, "_file"), rawget(mask, "_slice")
				local ml, mb, mw, mh = Rect(mask)
				if ml then item.maskRect = { ml - rl, Top(mb + mh), mw, mh } end
			end
		end
		items[#items + 1] = item
	end
	local SKIP = { Texture = true, FontString = true, AnimationGroup = true, Animation = true }
	local function Walk(frame, clip, strata, level, move)
		if rawget(frame, "_shown") == false or rawget(frame, "_alpha") == 0 then return end
		-- (A frame's own animations move all it holds: its offset and alpha.)
		local tx, ty, _, _, _, am = F.AnimOf(frame)
		if tx then move = { (move and move[1] or 0) + tx, (move and move[2] or 0) + ty, (move and move[3] or 1) * am } end
		strata = STRATA[rawget(frame, "_strata") or ""] or strata
		-- (The frame's own level, as the game works it out: one set by
		-- SetFrameLevel(parent:GetFrameLevel()) was compared with levels
		-- counted from the dump's root, and drew over its siblings' children.
		-- CDM lab, 2026-11-22.)
		level = frame.GetFrameLevel and frame:GetFrameLevel() or rawget(frame, "_level") or level + 1
		local inner = Clip(frame, clip)
		local info = rawget(frame, "backdropInfo")
		if info then
			local l, b, w, h = Rect(frame)
			if l then
				seq = seq + 1
				items[#items + 1] = { k = "backdrop", x = l - rl, y = Top(b + h), w = w, h = h, a = Alpha(frame),
					clip = inner, bg = info.bgFile, edge = info.edgeFile, edgeSize = info.edgeSize, insets = info.insets and { info.insets.left, info.insets.right, info.insets.top, info.insets.bottom } or nil,
					bgColor = rawget(frame, "_bdColor"), edgeColor = rawget(frame, "_bdEdge"),
					z = { strata, level, 0, 0, seq } }
			end
		end
		local round = rawget(frame, "_round")
		local rl2, rb2, rw2, rh2 = Rect(frame)
		if round and rl2 then
			seq = seq + 1
			items[#items + 1] = { k = "round", x = rl2 - rl, y = Top(rb2 + rh2), w = rw2, h = rh2, a = Alpha(frame),
				clip = inner, fill = round.fill, edge = round.edge, corner = round.corner, z = { strata, level, 0, 0, seq } }
		end
		for _, region in ipairs(frame._regions or {}) do Emit(region, inner, strata, level, move) end
		for _, child in ipairs(frame._children or {}) do
			if not SKIP[child._kind] then Walk(child, inner, strata, level, move) end
		end
	end
	Walk(root, nil, 3, 0)
	table.sort(items, function(a, b)
		for i = 1, 5 do
			if a.z[i] ~= b.z[i] then return a.z[i] < b.z[i] end
		end
		return false
	end)
	for _, item in ipairs(items) do item.z = nil end
	return items, rw, rh
end

-- UTF-8 watch (B134): string.sub cutting a whole multibyte text into half a letter, and upper/lower
-- on text that is already broken, each noted with the place (file:line) that called it. Engine
-- independent: the game's own upper() may damage a lone lead byte or may not, a cut is wrong either way.
-- F.Utf8Watch() installs it once; F.Utf8Calls() hands over (and clears) the notes.
local utf8Notes, utf8Seen = {}, {}
local function Utf8Whole(text)
	if not text:find("[\128-\255]") then return true end
	local i, n = 1, #text
	while i <= n do
		local b = text:byte(i)
		local more = b < 0x80 and 0 or (b >= 0xC2 and b <= 0xDF) and 1 or (b >= 0xE0 and b <= 0xEF) and 2
			or (b >= 0xF0 and b <= 0xF4) and 3 or nil
		if not more then return false end
		for k = 1, more do
			local c = text:byte(i + k)
			if not c or c < 0x80 or c > 0xBF then return false end
		end
		i = i + more + 1
	end
	return true
end
local function Utf8Note(what)
	local info = debug.getinfo(3, "Sl")
	local src = info and (info.short_src or "?"):gsub("\\", "/") or "?"
	-- (The labs' own display cuts are not the addon's.)
	if src:find("style-lab/frames.lua", 1, true) or src:find("style-lab/menu_dump.lua", 1, true) then return end
	local where = ("%s:%d"):format(src, info and info.currentline or 0)
	local key = what .. where
	if not utf8Seen[key] then
		utf8Seen[key] = true
		utf8Notes[#utf8Notes + 1] = ("%s at %s"):format(what, where)
	end
end
function F.Utf8Watch()
	if F.utf8Watching then return end
	F.utf8Watching = true
	-- luacheck: push ignore 122
	local sub, upper, lower = string.sub, string.upper, string.lower
	-- (The game's upper and lower know only A to Z: this PC's Lua goes by Windows' code page and broke
	-- the bytes of Chinese and Korean letters, a finding the game doesn't have.)
	local function Up(c) return upper(c) end
	local function Low(c) return lower(c) end
	string.sub = function(text, ...)
		local out = sub(text, ...)
		if type(text) == "string" and type(out) == "string" and out ~= text and out:find("[\128-\255]")
			and Utf8Whole(text) and not Utf8Whole(out) then
			Utf8Note("string.sub cut a letter in half")
		end
		return out
	end
	string.upper = function(text)
		if type(text) == "string" and not Utf8Whole(text) then Utf8Note("string.upper on half a letter") end
		return (string.gsub(text, "[a-z]+", Up))
	end
	string.lower = function(text)
		if type(text) == "string" and not Utf8Whole(text) then Utf8Note("string.lower on half a letter") end
		return (string.gsub(text, "[A-Z]+", Low))
	end
	-- luacheck: pop
end
function F.Utf8Calls()
	local list = utf8Notes
	utf8Notes = {}
	return list
end

return F
