-- Cinematic: the pieces of a one-page style page (Plates/PlatePage.lua's look, 2026-12-25): boxes, columns, lines that
-- open something, a page's head, quiet lists, segments, color dots, and rows of settings. Nothing here knows
-- what a setting is: a page hands its own reading and writing to ns.RowKit.Rows.
-- Cost: frames made as a page asks for them, once; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
if not (ns.Studio and ns.Studio.C and ns.LOOK_C) then return end
local L, C = ns.L, ns.Studio.C
local LOOK = ns.LOOK_C
local WIDTH, HEAD, ROW_H, TITLE_H = 611, 36, 38, 30
local BOX_EDGE = { 0.34, 0.34, 0.36 }
local NAME_FONT, VALUE_FONT, WORD_FONT = "GameFontHighlightLarge", "GameFontHighlightMedium", "GameFontHighlight"
local BRIGHT = { 0.88, 0.88, 0.88 }
local K = { WIDTH = WIDTH, HEAD = HEAD, ROW_H = ROW_H, PART_H = 34, TITLE_H = TITLE_H, COL_W = 299, COL_X = WIDTH - 299,
	STAGE = 140, GAP = 10, NAME_FONT = NAME_FONT, VALUE_FONT = VALUE_FONT, WORD_FONT = WORD_FONT, BRIGHT = BRIGHT }
ns.RowKit = K
local function Same(a, b)
	if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.0005 end
	return a == b
end
K.Same = Same

local PALETTE = { { 196, 31, 31 }, { 230, 126, 34 }, { 255, 180, 0 }, { 232, 212, 77 }, { 70, 176, 74 }, { 47, 179, 165 },
	{ 59, 125, 216 }, { 142, 91, 208 }, { 210, 100, 168 }, { 154, 154, 162 }, { 255, 255, 255 } }
for _, color in ipairs(PALETTE) do for i = 1, 3 do color[i] = color[i] / 255 end end
K.PALETTE = PALETTE
local DISC = (ns.HELP_DISC:gsub("HelpDisc$", "Themes\\Shapes\\SwitchKnob"))
local function Dot(parent, size, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetTexture(DISC)
	t:SetSize(size, size)
	if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
	if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
	return t
end
K.Dot = Dot
-- A dot's color; with .to, a second one it turns into, left to right (a bar's gradient).
local function Tint(dot, color)
	local to = color.to
	if to and dot.SetGradient and CreateColor and pcall(dot.SetGradient, dot, "HORIZONTAL",
		CreateColor(color[1], color[2], color[3], 1), CreateColor(to[1], to[2], to[3], 1)) then return end
	dot:SetVertexColor(color[1], color[2], color[3])
end
local function Text(parent, font, words, point, x, color)
	local t = parent:CreateFontString(nil, "OVERLAY", font)
	t:SetPoint(point, parent, point, x or 0, 0)
	t:SetText(words or "")
	t:SetWordWrap(false)
	if color then t:SetTextColor(color[1], color[2], color[3]) end
	return t
end
K.Text = Text
local function Box(parent, y, h, x, w)
	local box = CreateFrame("Frame", nil, parent)
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 0, -y)
	box:SetSize(w or WIDTH, h)
	ns.RoundBox(box, LOOK.RAISED, BOX_EDGE, 8)
	return box
end
K.Box = Box
-- A column in a box: a place only. (One box round both, the user 2026-12-25: the window's see-through, and the
-- world showed in the gaps between boxes as "weird squares".)
local function Column(box, y, h, x, w)
	local column = CreateFrame("Frame", nil, box)
	column:SetPoint("TOPLEFT", box, "TOPLEFT", x, -y)
	column:SetSize(w, h)
	return column
end
K.Column = Column
-- A heading over a column.
-- The thin line over a row. (Not snapped to the screen's pixels: snapped, some of them went, by where the row
-- fell. Seen in game at a UI scale of 64%, run q506a, 2026-12-25.)
local function Hair(row)
	local t = row:CreateTexture(nil, "ARTWORK")
	t:SetPoint("TOPLEFT", 14, 0)
	t:SetPoint("TOPRIGHT", -12, 0)
	t:SetHeight(1)
	t:SetColorTexture(1, 1, 1, 0.07)
	if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
	if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
	return t
end
-- A row's name in the room it has: too long, as in some languages, in smaller letters, then cut with "...". (Its
-- letters touched only as that changes.)
local function Fit(text, room)
	if not text.fitFont and text:GetStringWidth() <= room then return end
	local r, g, b = text:GetTextColor()
	text:SetWidth(0)
	for _, font in ipairs({ NAME_FONT, VALUE_FONT, WORD_FONT }) do
		text:SetFontObject(font)
		text.fitFont = font ~= NAME_FONT and font or nil
		if text:GetStringWidth() <= room then break end
	end
	if text:GetStringWidth() > room then text:SetWidth(math.max(1, room)) end
	text:SetTextColor(r, g, b)
end

function K.Title(parent, x, words)
	local t = parent:CreateFontString(nil, "OVERLAY", VALUE_FONT)
	t:SetPoint("LEFT", parent, "TOPLEFT", x + 14, -(TITLE_H / 2 + 2))
	t:SetText(words)
	t:SetTextColor(1, 0.82, 0)
	return t
end
-- The shared switch, its off look brighter: on this page only.
local function Switch(parent, onSet)
	local b = C.Switch(parent, onSet)
	local set = b.SetValue
	function b:SetValue(value)
		set(self, value)
		if not value then
			self.edge:SetVertexColor(0.56, 0.56, 0.58, 1)
			self.knob:SetVertexColor(0.78, 0.78, 0.8, 1)
		end
	end
	b:SetValue(b.value)
	return b
end
-- A row that opens something: name, a summary, maybe a switch, ">".
local function Line(box, i, h, name, onOpen, onSwitch)
	local row = CreateFrame("Button", nil, box)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * h)
	row:SetSize(box:GetWidth(), h)
	row.line = Hair(row)
	row.line:SetShown(i > 1)
	row.name = Text(row, NAME_FONT, name, "LEFT", 14)
	row.arrow = Text(row, VALUE_FONT, ">", "RIGHT", -12, LOOK.SOFT)
	row:SetScript("OnEnter", function(self)
		self.name:SetTextColor(1, 0.82, 0)
		if self.onHover then self.onHover(true) end
	end)
	row:SetScript("OnLeave", function(self)
		self.name:SetTextColor(1, 1, 1)
		if self.onHover then self.onHover(false) end
	end)
	row:SetScript("OnClick", onOpen)
	if onSwitch then
		row.switch = Switch(row, onSwitch)
		row.switch:SetPoint("RIGHT", -30, 0)
		row.switch:HookScript("OnEnter", function() if row.onHover then row.onHover(true) end end)
		row.switch:HookScript("OnLeave", function() if row.onHover then row.onHover(false) end end)
	end
	row.sum = Text(row, VALUE_FONT, "", "RIGHT", onSwitch and -74 or -30, BRIGHT)
	-- (dots: after its words, a color each. row.inset: its name further in, past an icon.)
	row.dots = {}
	function row:SetSummary(words, colors)
		local x = onSwitch and -74 or -30
		for n = math.max(#self.dots, colors and #colors or 0), 1, -1 do
			local color = colors and colors[n]
			local dot = self.dots[n]
			if color and not dot then
				dot = Dot(self, 12)
				self.dots[n] = dot
			end
			if dot then dot:SetShown(color and true or false) end
			if color then
				Tint(dot, color)
				dot:ClearAllPoints()
				dot:SetPoint("RIGHT", x, 0)
				x = x - 16
			end
		end
		self.sum:ClearAllPoints()
		x = x - (x ~= (onSwitch and -74 or -30) and 2 or 0)
		self.sum:SetPoint("RIGHT", x, 0)
		local from = self.inset or 14
		Fit(self.name, self:GetWidth() + x - from - 8 - ((words or "") ~= "" and (self.sumRoom or 60) or 0))
		-- (Too long beside its name, as some languages': smaller letters, then cut with "...".)
		local room = math.max(1, self:GetWidth() + x - from - self.name:GetStringWidth() - 8)
		local function Letters(font)
			self.sum:SetFontObject(font)
			self.sum:SetTextColor(BRIGHT[1], BRIGHT[2], BRIGHT[3])
			self.sumFont = font
		end
		if self.sumFont then Letters(VALUE_FONT) self.sum:SetWidth(0) self.sumFont = nil end
		self.sum:SetText(words or "")
		if self.sum:GetStringWidth() > room then
			Letters(WORD_FONT)
			if self.sum:GetStringWidth() > room then self.sum:SetWidth(room) end
		end
	end
	return row
end
K.Line = Line
-- The bar over an opened page: "<" and its name (Back), then a picker and a switch at the right.
local function Head(frame, onBack)
	local head = CreateFrame("Frame", nil, frame)
	head:SetPoint("TOPLEFT")
	head:SetSize(WIDTH, HEAD - 2)
	local back = CreateFrame("Button", nil, head)
	back:SetPoint("LEFT")
	back:SetHeight(HEAD - 2)
	head.arrow = Text(back, "GameFontNormalLarge", "<", "LEFT", 4)
	head.title = Text(back, "GameFontHighlightHuge", "", "LEFT", 20)
	back:SetScript("OnClick", onBack)
	back:SetScript("OnEnter", function() head.title:SetTextColor(1, 0.82, 0) end)
	back:SetScript("OnLeave", function() head.title:SetTextColor(1, 1, 1) end)
	head.back = back
	head.switch = Switch(head, function(on) if head.onSwitch then head.onSwitch(on) end end)
	head.switch:SetPoint("RIGHT", -14, 0)
	head.note = Text(head, WORD_FONT, "", "RIGHT", -54, BRIGHT)
	function head:Set(title, on, note)
		self.title:SetText(title)
		back:SetWidth(24 + self.title:GetStringWidth())
		self.switch:SetShown(on ~= nil)
		if on ~= nil then self.switch:SetValue(on) end
		self.note:SetText(note or "")
	end
	return head
end
K.Head = Head
-- A quiet list: the value's name and a small arrow, no box.
local function Picker(parent, onOpen, font)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(80, 22)
	b.words = Text(b, font or VALUE_FONT, "", "RIGHT", -16, LOOK.SOFT)
	b.arrow = C.DownArrow(b)
	b.arrow:SetPoint("RIGHT", 0, -1)
	b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
	b:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
	b:SetScript("OnClick", onOpen)
	function b:SetWords(words)
		self.words:SetText(words)
		self:SetWidth(math.max(40, math.min(330, self.words:GetStringWidth() + 20)))
	end
	return b
end
K.Picker = Picker

-- One segment bar: a dark well, the picked one raised.
local WELL, PICKED = { 0.06, 0.06, 0.07 }, { 0.23, 0.23, 0.25 }
local CLEAR = { 0, 0, 0, 0 }
local function Segments(parent, onPick)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(26)
	ns.RoundBox(bar, WELL, WELL, 7)
	bar.buttons = {}
	function bar:SetOptions(options, value)
		local x = 2
		for i, option in ipairs(options) do
			local b = self.buttons[i]
			if not b then
				b = CreateFrame("Button", nil, self)
				b:SetHeight(22)
				b.words = Text(b, WORD_FONT, "", "CENTER", 0)
				b:SetScript("OnEnter", function(btn) if not btn.on then btn.words:SetTextColor(1, 0.82, 0) end end)
				b:SetScript("OnLeave", function(btn) btn:Paint() end)
				b:SetScript("OnClick", function(btn) onPick(btn.value) end)
				function b.Paint(btn)
					local tone = btn.on and 1 or 0.7
					btn.words:SetTextColor(tone, tone, tone)
					ns.RoundBox(btn, btn.on and PICKED or CLEAR, btn.on and PICKED or CLEAR, 6)
				end
				self.buttons[i] = b
			end
			b.value = option[1]
			b.on = Same(option[1], value) and value ~= nil
			b.words:SetText(option[2])
			b:SetWidth(b.words:GetStringWidth() + 24)
			b:ClearAllPoints()
			b:SetPoint("LEFT", x, 0)
			x = x + b:GetWidth() + 2
			b:Paint()
			b:Show()
		end
		for i = #options + 1, #self.buttons do self.buttons[i]:Hide() end
		self:SetWidth(x)
	end
	return bar
end

-- The color dots: the leads (none, the game's, class), the palette, then one more for any other color.
local function Swatches(parent, onPick)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(24)
	bar.dots = {}
	local function One(i)
		local b = bar.dots[i]
		if b then return b end
		b = CreateFrame("Button", nil, bar)
		b:SetSize(24, 24)
		b.ring = Dot(b, 22, "BACKGROUND")
		b.ring:SetPoint("CENTER")
		b.hole = Dot(b, 19, "BORDER")
		b.hole:SetPoint("CENTER")
		b.hole:SetVertexColor(LOOK.RAISED[1], LOOK.RAISED[2], LOOK.RAISED[3])
		b.color = Dot(b, 15)
		b.color:SetPoint("CENTER")
		b.word = Text(b, WORD_FONT, "", "CENTER", 0, LOOK.SOFT)
		b:SetScript("OnEnter", function(self)
			if not self.on then self.ring:SetVertexColor(0.5, 0.5, 0.52) self.ring:Show() self.hole:Show() end
			if self.tip then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(self.tip)
				GameTooltip:Show()
			end
		end)
		b:SetScript("OnLeave", function(self) self:Paint() GameTooltip:Hide() end)
		b:SetScript("OnClick", function(self)
			if not self.more then return onPick(self.value) end
			local now = self.value or { 1, 1, 1 }
			ns.OpenColorPicker(now[1], now[2], now[3], function(r, g, b1) onPick({ r, g, b1 }) end)
		end)
		function b:Paint()
			self.ring:SetVertexColor(1, 0.82, 0)
			self.ring:SetShown(self.on)
			self.hole:SetShown(self.on)
		end
		bar.dots[i] = b
		return b
	end
	function bar:SetValue(row, value)
		local n, found = 0, false
		local function Put(v, color, tip, word, more)
			n = n + 1
			local b = One(n)
			b.value, b.tip, b.more = v, tip, more
			b.on = false
			if more then
				b.on = value ~= nil and not found
			elseif type(v) == "table" then
				b.on = type(value) == "table" and math.abs(v[1] - value[1]) + math.abs(v[2] - value[2]) + math.abs(v[3] - value[3]) < 0.02
			else
				b.on = v == value
			end
			found = found or b.on
			b.color:SetShown(color ~= nil)
			if color then Tint(b.color, color) end
			-- (row.rim: a line round a color as dark as the box, tooltips' own backs.)
			local rim = row.rim and color and color[1] + color[2] + color[3] < 0.4
			if rim and not b.rim then
				b.rim = Dot(b, 17, "BORDER")
				b.rim:SetPoint("CENTER")
				b.rim:SetDrawLayer("BORDER", 2)
				b.rim:SetVertexColor(0.5, 0.5, 0.52)
			end
			if b.rim then b.rim:SetShown(rim and true or false) end
			b.word:SetText(word or "")
			b:SetPoint("LEFT", (n - 1) * 25, 0)
			b:Paint()
		end
		for _, lead in ipairs(row.lead or {}) do
			if lead == "none" or lead == "off" then
				Put(lead, nil, L["None"], "–")
			else
				Put(lead, row.leadColor and row.leadColor(lead),
					row.leadTip and row.leadTip(lead) or lead == "class" and L["Class"] or L["Default"])
			end
		end
		if not row.only then -- (only: its leads are all there is to pick)
			for _, color in ipairs(PALETTE) do Put(color, color) end
			local other = type(value) == "table" and not found and value or nil
			Put(other, other, L["Another color"], not other and "+" or nil, true)
		end
		self:SetWidth(n * 25)
	end
	return bar
end

K.Switch, K.Segments, K.Swatches, K.Hair, K.Fit = Switch, Segments, Swatches, Hair, Fit
-- The gold dot at a row's left: it has a setting of its own; clicked, it goes back to the usual.
function K.Own(frame, tip, onClick)
	local own = CreateFrame("Button", nil, frame)
	own:SetSize(14, 20)
	own:SetPoint("LEFT", 0, 0)
	own.dot = Dot(own, 7)
	own.dot:SetPoint("CENTER")
	own.dot:SetVertexColor(1, 0.82, 0)
	own:SetScript("OnClick", onClick)
	C.Tip(own, tip)
	own:Hide()
	return own
end

-- Rows of settings. A row: { t = slide, seg, sw, sel, col or nav, l = its name (English) }, and by kind min, max,
-- step, scale, unit; options(); yes, no; lead, leadColor, leadTip; sum(). The page's own say, in api:
--   Now(row), Default(row)      what it's set to, what it starts as
--   Pick(row, value, words)     set, one step; Slid(row, value or nil) a slider dragged, nothing saved
--   Has(row)                    shown at all; Off(row) grey
--   Own(row), Follow(row)       a dot, and what a click on it does (ownTip)
--   controls                    more kinds: name = function(frame, row) -> control, Show(value)
--   clicks                      the kinds besides nav that open something
-- A bar's gradient as one row of dots: a color row of the page's own made to pick what the bar fades to. None, a
-- darker one of its color (and lighter, on nameplates), or a color (its setting then says row.on). base(): the bar's
-- color now. plates: nameplates' own words for them.
local SHADE, PLATE_SHADE, PLATE_LIGHT = 0.35, 0.3, 0.6 -- (as the bars: UnitStyle.lua's SHADE, PlateHealthStyle.lua's Shade)
function K.FadeTo(how, c)
	if how == "lighter" then
		return { c[1] + (1 - c[1]) * PLATE_LIGHT, c[2] + (1 - c[2]) * PLATE_LIGHT, c[3] + (1 - c[3]) * PLATE_LIGHT }
	end
	local by = how == "darker" and PLATE_SHADE or SHADE
	return { c[1] * by, c[2] * by, c[3] * by }
end
function K.Fades(row, base, plates)
	row.on = plates and "custom" or "on"
	row.lead = plates and { "none", "darker", "lighter" } or { "off", "shade" }
	row.searchTip = L["Gradient"]
	function row.leadColor(lead)
		local c = base() or { 0.7, 0.7, 0.7 }
		return { c[1], c[2], c[3], to = K.FadeTo(lead, c) }
	end
	function row.leadTip(lead)
		return (lead == "none" or lead == "off") and L["None"] or lead == "lighter" and L["Lighter"] or L["Darker"]
	end
	return row
end

function K.Rows(api)
	local Make = {}
	function Make.slide(frame, row)
		local s = C.Slider(frame, 300, { min = row.min, max = row.max, step = row.step, scale = row.scale, unit = row.unit },
			function(value) api.Pick(row, row.step and math.floor(value / row.step + 0.5) * row.step or value) end,
			function(value) api.Slid(row, value) end)
		s.edit:SetFontObject(WORD_FONT)
		-- (The box as wide as its widest number, the track shorter for it: "200 px" lost its end, run q1c03.)
		local words = s.edit:CreateFontString(nil, "OVERLAY", WORD_FONT)
		local room = s.edit:GetWidth()
		for _, most in ipairs({ row.min or 0, row.max or 0 }) do
			words:SetText(("%d %s"):format(most * (row.scale or 1), row.unit or ""))
			room = math.max(room, math.ceil(words:GetStringWidth() or 0) + 14)
		end
		words:Hide()
		if room > s.edit:GetWidth() then
			s.slider:SetWidth(s.slider:GetWidth() - (room - s.edit:GetWidth()))
			s.edit:SetWidth(room)
		end
		return s, function(value) s:SetValue(value, api.Default(row)) end
	end
	function Make.seg(frame, row)
		local bar = Segments(frame, function(value)
			if row.onPick and row.onPick(value) then return end
			api.Pick(row, value)
		end)
		return bar, function(value)
			local options = row.options()
			-- (A value the row doesn't offer, set elsewhere: shown as its own, picked.)
			if row.lone and value == row.lone then options[#options + 1] = { row.lone, L[row.loneName] } end
			bar:SetOptions(options, value)
		end
	end
	function Make.sw(frame, row)
		local s = Switch(frame, function(on)
			if on then api.Pick(row, row.yes) else api.Pick(row, row.no) end
		end)
		return s, function(value) s:SetValue(value == row.yes and value ~= nil) end
	end
	function Make.sel(frame, row)
		local function List()
			local list = {}
			if row.first then
				local value, text = row.first()
				list[1] = { value = value, text = text }
			end
			for _, option in ipairs(row.options()) do
				local value = option.value
				if value == nil then value = option[1] end
				list[#list + 1] = { value = value, text = option.text or option[2], texture = option.texture, atlas = option.atlas,
					font = option.font, color = option.color, tint = option.tint }
			end
			return list
		end
		local picker = Picker(frame, function(self)
			C.OpenList(self, List(), api.Now(row), function(value)
				local words
				for _, option in ipairs(List()) do if option.value == value then words = option.text end end
				api.Pick(row, value, words or "")
			end)
		end)
		return picker, function(now)
			local words
			for _, option in ipairs(List()) do if Same(option.value, now) then words = option.text end end
			picker:SetWords(words or tostring(now or L["Default"]))
		end
	end
	function Make.col(frame, row)
		local bar = Swatches(frame, function(value) api.Pick(row, value) end)
		return bar, function(value) bar:SetValue(row, value) end
	end
	function Make.nav(frame, row)
		local arrow = Text(frame, VALUE_FONT, ">", "RIGHT", -12, LOOK.SOFT)
		local sum = Text(frame, VALUE_FONT, "", "RIGHT", -30, BRIGHT)
		return arrow, function() sum:SetText(row.sum and row.sum() or "") end
	end
	for kind, make in pairs(api.controls or {}) do Make[kind] = make end

	-- A page of rows. rows: the list (rows.high: how high each is, ROW_H unless said); onOpen(row): one that opens something clicked; hover(row, on).
	return function(parent, y, rows, onOpen, hover)
		local high = rows.high or ROW_H
		local box = Box(parent, y, high)
		local top = rows.title and TITLE_H or 0 -- (title: a heading over them)
		if rows.title then box.title = K.Title(box, 0, L[rows.title]) end
		local made = {}
		for i, row in ipairs(rows) do
			local clicks = row.t == "nav" or api.clicks and api.clicks[row.t]
			local frame = CreateFrame(clicks and "Button" or "Frame", nil, box)
			frame:SetSize(WIDTH, row.high or high) -- (row.high: a row of pictures)
			frame.line = Hair(frame)
			frame.name = Text(frame, NAME_FONT, L[row.l], "LEFT", 14)
			frame.row = row
			local control, Show = Make[row.t](frame, row)
			if row.t ~= "nav" then control:SetPoint("RIGHT", -12, 0) end
			frame.control, frame.Show1 = control, Show
			frame.own = K.Own(frame, api.ownTip, function() api.Follow(row) end)
			if clicks then
				frame:SetScript("OnClick", function() onOpen(row) end)
				frame:SetScript("OnEnter", function(self) self.name:SetTextColor(1, 0.82, 0) end)
				frame:SetScript("OnLeave", function(self) self.name:SetTextColor(1, 1, 1) end)
			elseif hover then
				frame:SetScript("OnEnter", function() hover(row, true) end)
				frame:SetScript("OnLeave", function() hover(row, false) end)
				if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
			end
			made[i] = frame
		end
		box.rows = made
		function box:Refresh(dim)
			local n, down = 0, top
			for _, frame in ipairs(made) do
				local row = frame.row
				local show = api.Has(row)
				frame:SetShown(show)
				if show then
					n = n + 1
					frame:ClearAllPoints()
					frame:SetPoint("TOPLEFT", 0, -down)
					down = down + (row.high or high)
					frame.line:SetShown(n > 1)
					frame.Show1(api.Now(row))
					if row.t ~= "nav" and row.t ~= "sel" then Fit(frame.name, WIDTH - 12 - (frame.control:GetWidth() or 0) - 14 - 8) end
					frame.own:SetShown(api.Own(row) and true or false)
					local off = dim or api.Off(row)
					frame:SetAlpha(off and 0.4 or 1)
					if not frame.shield then
						frame.shield = CreateFrame("Button", nil, frame) -- (grey: its control can't be clicked)
						frame.shield:SetAllPoints()
						frame.shield:SetFrameLevel(frame:GetFrameLevel() + 30)
					end
					frame.shield:SetShown(off and true or false)
				end
			end
			self:SetHeight(math.max(down, top + high))
			self:SetShown(n > 0)
			return n
		end
		return box
	end
end

-- Keys heard while a page asks (keys: a frame, up with it): On() and Off(); onKey(key) gives true for a key it took.
-- The rest go on to the game. Never touched in a fight.
function K.Keys(keys, onKey)
	local function Off()
		if InCombatLockdown() then return end
		pcall(keys.SetScript, keys, "OnKeyDown", nil)
		pcall(keys.EnableKeyboard, keys, false)
	end
	local function PassOn()
		if not InCombatLockdown() then keys:SetPropagateKeyboardInput(true) end
	end
	local function OnKey(self, key)
		if InCombatLockdown() then return end
		if onKey(key) then
			self:SetPropagateKeyboardInput(false)
			C_Timer.After(0, PassOn)
		else
			self:SetPropagateKeyboardInput(true)
		end
	end
	local function On()
		if InCombatLockdown() or not keys.SetPropagateKeyboardInput then return end
		keys:SetPropagateKeyboardInput(true)
		keys:SetScript("OnKeyDown", OnKey)
		keys:EnableKeyboard(true)
	end
	return On, Off
end
end) -- (ns.Module "style")
