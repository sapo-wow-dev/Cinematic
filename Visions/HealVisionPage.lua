-- Cinematic: Heal Vision's settings page (2026-12-25), as Craft Vision's: one
-- page, a picture at the top, few settings on it and the rest a click in.
-- Tools/heal-vision-menu-mock.src.html draws it. The home: a health bar for each
-- kind of member, whose line you drag (they show below it; the dots are the
-- picture's own members), Critical glow, and rows leading to Hidden members,
-- Party and raid frames and Nameplates; + More holds what few change. The same
-- settings as the page before it (the tabs' switches too), nothing moved.
-- Cost: made as the page first opens; the picture's loop (HealVisionFrames.lua)
-- moves the dots, only while the page shows.
local _, ns = ...
local CreateFrame = ns.TimedFile("Visions/HealVisionPage.lua")
local L = ns.L

local CARD_W, ROW_H = 560, 34
local GOLD, SOFT = { 1, 0.82, 0 }, { 0.69, 0.67, 0.58 }
local FILL = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill"
local ROLE_ART = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ICONS = {
	tank = { ROLE_ART, 0, 19 / 64, 22 / 64, 41 / 64 },
	healer = { ROLE_ART, 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
	dps = { ROLE_ART, 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
	pet = { "Interface\\Icons\\Ability_Hunter_BeastCall", 0.07, 0.93, 0.07, 0.93 },
	group = { "Interface\\Icons\\INV_Misc_GroupNeedMore", 0.07, 0.93, 0.07, 0.93 },
	others = { "Interface\\Icons\\INV_Misc_GroupLooking", 0.07, 0.93, 0.07, 0.93 },
	dead = { "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", 0, 1, 0, 1 },
	offline = { "Interface\\CharacterFrame\\Disconnect-Icon", 0.19, 0.81, 0.19, 0.81 },
	far = { "Interface\\Icons\\INV_Misc_Spyglass_03", 0.07, 0.93, 0.07, 0.93 },
}
ICONS.pets = ICONS.pet

-- A health line's slider runs 0 to 104: 0 never, 1 to 99 that share of health,
-- 100 to 102 any damage (saved 99.9%), 103 and up always (saved 100%).
local LINE_MAX = 104
local function LineToSaved(at)
	if at >= 103 then return 1 elseif at >= 100 then return 0.999 end
	return at / 100
end
local function SavedToLine(value)
	value = tonumber(value) or 0
	if value >= 1 then return LINE_MAX elseif value > 0.99 then return 101 end
	return math.floor(value * 100 + 0.5)
end
local function LineWords(at)
	if at >= 103 then return L["Always"] elseif at >= 100 then return L["Any damage"] elseif at <= 0 then return L["Never"] end
	return ("< %d%%"):format(at)
end
ns.HealVisionLine = { ToSaved = LineToSaved, FromSaved = SavedToLine, Words = LineWords } -- (Tools/offline/healpage.lua)

function ns.CreateHealVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Heal Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	local function ApplyFrames() if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end end
	local function ApplyPlates() if ns.ApplyHealVisionPlates then ns.ApplyHealVisionPlates() end end
	kit.PageSwitch(content, "handleHealVision", L["Enable Page"],
		L["Turns Heal Vision on or off."], title, ApplyFrames)

	local function MakeBody()
	local TABS = ns.HEAL_VISION_TABS
	local LC = ns.LOOK_C or { RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 }, PICK = { 0.24, 0.2, 0.06 },
		PICK_EDGE = { 1, 0.82, 0, 0.55 }, GROUND = { 0.07, 0.07, 0.08 } }
	local role -- (whose settings the page shows: nil every role's, else "TANK", "HEALER" or "DAMAGER")
	local view, moreOpen = "home", false
	local views, bars, byId = {}, {}, {} -- (byId: each control by its setting, the tests')
	local Show, Relayout

	-- ---- settings ----
	local function Own(key) return ns.GetDB()["healVisionOwn_" .. key] and true or false end
	-- (A role's own value while the page shows that role's, else every role's.)
	local function Field(key, apply)
		for _, each in ipairs(ns.HEAL_VISION_ROLES) do kit.RecordKey(content, key .. "_" .. each) end
		kit.RecordKey(content, key)
		local roleKeys = {}
		for _, each in ipairs(ns.HEAL_VISION_ROLES) do roleKeys[each] = key .. "_" .. each end
		return { key = key, apply = apply or ApplyFrames,
			get = function()
				local db = ns.GetDB()
				local value = db[role and roleKeys[role] or key]
				if value == nil then value = ns.DEFAULTS[role and roleKeys[role] or key] end
				return value
			end,
			set = function(value) ns.GetDB()[role and roleKeys[role] or key] = value end }
	end
	local function PlainField(key, apply)
		kit.RecordKey(content, key)
		return { key = key, apply = apply or ApplyFrames,
			get = function()
				local value = ns.GetDB()[key]
				if value == nil then value = ns.DEFAULTS[key] end
				return value
			end,
			set = function(value) ns.GetDB()[key] = value end }
	end
	-- (ns.PageSetting, not ns.Setting: that's off out of CineMode too, and greyed the whole page: run q54d8.)
	local function PageOn() return ns.PageSetting("handleHealVision") and true or false end
	-- (Party and raid frames: its own switch and the shown role's, which the
	-- old page's role tabs had: off, it's off here, and turning this on turns it on.)
	local function RoleTab() return TABS[role or "DEFAULT"] end
	local function FramesOn() return ns.GetDB()[TABS.FRAMES] ~= false and ns.GetDB()[RoleTab()] ~= false end
	local function PlatesOn() return ns.GetDB()[TABS.PLATES] == true end
	-- (On/off switches: Reset page leaves them as they are.)
	ns.resetKeepsSwitches = ns.resetKeepsSwitches or {}
	for _, key in pairs(TABS) do
		kit.RecordKey(content, key)
		ns.resetKeepsSwitches[key] = true
	end
	for _, each in ipairs(ns.HEAL_VISION_ROLES) do kit.RecordKey(content, "healVisionOwn_" .. each) end

	-- ---- parts ----
	local function Box(frame, fill, edge, corner)
		if ns.RoundBox then ns.RoundBox(frame, fill, edge, corner) return end
		if not frame.flat then
			frame.flat = frame:CreateTexture(nil, "BACKGROUND")
			frame.flat:SetAllPoints()
		end
		frame.flat:SetColorTexture(fill[1], fill[2], fill[3], 1)
	end
	local function Card(parent, rows)
		local card = CreateFrame("Frame", nil, parent)
		card:SetSize(CARD_W, rows * ROW_H + 8)
		Box(card, LC.RAISED, LC.EDGE, 10)
		return card
	end
	local function Words(parent, font, text)
		local words = parent:CreateFontString(nil, "OVERLAY", font)
		words:SetText(text or "")
		words.searchSkip = true -- (the search goes by the controls' own names)
		return words
	end
	local function Row(card, n, label, icon, kind)
		local row = CreateFrame(kind or "Frame", nil, card)
		row:SetHeight(ROW_H)
		row:SetPoint("TOPLEFT", 4, -(4 + (n - 1) * ROW_H))
		row:SetPoint("TOPRIGHT", -4, -(4 + (n - 1) * ROW_H))
		if n > 1 then
			local line = row:CreateTexture(nil, "ARTWORK")
			line:SetColorTexture(1, 1, 1, 0.07)
			line:SetHeight(1)
			line:SetPoint("TOPLEFT", 10, 0)
			line:SetPoint("TOPRIGHT", -10, 0)
		end
		local x = 12
		if icon then
			local art = row:CreateTexture(nil, "ARTWORK")
			art:SetSize(18, 18)
			art:SetPoint("LEFT", x, 0)
			art:SetTexture(icon[1])
			art:SetTexCoord(icon[2], icon[3], icon[4], icon[5])
			x = x + 28
		end
		row.words = Words(row, "GameFontHighlight", label)
		row.words:SetPoint("LEFT", x, 0)
		return row
	end
	-- A label beside a bar: its own width, a longer language's on two lines.
	local function Narrow(row, width)
		row.words:SetWidth(width)
		row.words:SetJustifyH("LEFT")
		row.words:SetWordWrap(true)
		row.words:SetMaxLines(2)
	end
	local function Known(control, id, name)
		control.settingKey, control.searchLabel = id, name
		control.searchEdges = { top = control, bottom = control, left = control, right = control }
		byId[id] = control
		kit.AddControl(control)
		return control
	end
	-- An on/off switch at a row's right. greyed(): held off by another setting.
	local function Switch(row, id, name, get, set, tip, greyed, right)
		local switch = CreateFrame("Button", nil, row)
		ns.MakeSwitchLook(switch, 36, 18)
		switch:SetPoint("RIGHT", row, "RIGHT", right or -12, 0)
		switch:SetFrameLevel(row:GetFrameLevel() + 3)
		local function Held() return not PageOn() or (greyed and greyed()) or false end
		function switch:Refresh() ns.PaintSwitchLook(self, get(), Held()) end
		switch:SetScript("OnClick", function()
			if Held() then return end
			set(not get())
			kit.Refresh()
		end)
		if tip then kit.Tooltip(switch, tip) end
		return Known(switch, id, name)
	end
	local function FieldSwitch(row, field, name, tip, greyed)
		return Switch(row, field.key, name, function() return field.get() and true or false end,
			function(on) field.set(on) field.apply() end, tip, greyed)
	end
	local function FramesOff() return not FramesOn() end
	local function PlatesOff() return not PlatesOn() end
	-- A plain slider, its value at the right.
	local function SliderRow(card, n, label, icon, id, field, words, tip, off, onChange)
		local row = Row(card, n, label, icon)
		local slider = kit.Slider(content, field, "", 0, 100, 1, words, 100, function(value)
			if onChange then onChange(value) end
			field.apply()
		end)
		slider.valueOnly = true
		slider:SetParent(row)
		slider:SetWidth(236)
		slider:ClearAllPoints()
		slider:SetPoint("LEFT", row, "LEFT", 200, 0)
		slider.title:ClearAllPoints()
		slider.title:SetPoint("RIGHT", row, "RIGHT", -12, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		slider.settingKey, slider.searchLabel = id, label
		if tip then kit.Tooltip(slider, tip) end
		kit.GreyUnless(slider, function() return PageOn() and not off() end)
		byId[id] = slider
		return slider, row
	end

	-- The health bar whose line you drag: bright up to the line, fading over the
	-- Fade in gradually range, then as faint as its hidden members are. Its dots
	-- are the picture's members. The game's own slider, its thumb the line.
	local BAR_W = 280
	local UNIT = BAR_W / LINE_MAX
	local function LineBar(row, id, name, field, opts)
		local slider = CreateFrame("Slider", nil, row)
		slider:SetOrientation("HORIZONTAL")
		slider:SetSize(BAR_W, 18)
		slider:SetPoint("RIGHT", row, "RIGHT", -104, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
		local thumb = slider:GetThumbTexture()
		thumb:SetSize(16, 26) -- (wider than the line, to catch it)
		thumb:SetAlpha(0)
		slider:SetMinMaxValues(opts.min or 0, opts.max or LINE_MAX)
		slider:SetValueStep(1)
		if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
		if slider.SetHitRectInsets then slider:SetHitRectInsets(0, 0, -5, -5) end
		local ground = slider:CreateTexture(nil, "BACKGROUND")
		ground:SetPoint("TOPLEFT", -1, 1)
		ground:SetPoint("BOTTOMRIGHT", 1, -1)
		ground:SetColorTexture(0.045, 0.045, 0.05, 1)
		local r, g, b = 0.18, 0.65, 0.27
		if opts.red then r, g, b = 0.84, 0.2, 0.16 end
		local function Piece()
			local piece = slider:CreateTexture(nil, "BORDER")
			piece:SetTexture(FILL)
			piece:SetHeight(18)
			piece:SetVertexColor(r, g, b)
			return piece
		end
		local full, rest = Piece(), Piece()
		local blend = slider:CreateTexture(nil, "BORDER", nil, 1) -- (the fade: the dark coming in over the full bar)
		blend:SetHeight(18)
		blend:SetTexture("Interface\\Buttons\\WHITE8X8")
		local line = slider:CreateTexture(nil, "OVERLAY", nil, 2)
		line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
		line:SetSize(4, 26)
		local value = Words(row, "GameFontNormal")
		value:SetPoint("RIGHT", -12, 0)
		value:SetWidth(86)
		value:SetJustifyH("RIGHT")
		value:SetWordWrap(false)
		slider.valueText = value
		local dots = {}
		local at = 0
		local function Place(piece, from, to)
			piece:SetShown(to > from)
			if to <= from then return end
			piece:ClearAllPoints()
			piece:SetPoint("LEFT", slider, "LEFT", from * UNIT, 0)
			piece:SetWidth((to - from) * UNIT)
			piece:SetTexCoord(from / LINE_MAX, to / LINE_MAX, 0, 1)
		end
		function slider:Paint()
			local span = opts.max and opts.max - (opts.min or 0) or LINE_MAX
			local x = (at - (opts.min or 0)) / span * BAR_W
			line:ClearAllPoints()
			line:SetPoint("CENTER", self, "LEFT", math.max(2, math.min(BAR_W - 2, x)), 0)
			value:SetText(opts.words(at))
			if opts.red then
				full:ClearAllPoints()
				full:SetPoint("LEFT")
				full:SetWidth(math.max(1, x))
				rest:Hide()
				blend:Hide()
				return
			end
			local floor = math.max(0.12, math.min(1, tonumber(opts.alpha.get()) or 0))
			local always = at >= 103
			local fade = (not always and at > 0) and math.max(0, math.min(1, tonumber(opts.fade.get()) or 0)) * 100 or 0
			local to = math.min(LINE_MAX, at + fade)
			Place(full, 0, always and LINE_MAX or to)
			Place(rest, always and LINE_MAX or to, LINE_MAX)
			rest:SetAlpha(floor)
			blend:SetShown(to > at and not always)
			if to > at and not always then
				blend:ClearAllPoints()
				blend:SetPoint("LEFT", self, "LEFT", at * UNIT, 0)
				blend:SetWidth((to - at) * UNIT)
				blend:SetVertexColor(1, 1, 1, 1)
				local ok = blend.SetGradient and CreateColor and pcall(blend.SetGradient, blend, "HORIZONTAL",
					CreateColor(0.045, 0.045, 0.05, 0), CreateColor(0.045, 0.045, 0.05, 1 - floor))
				if not ok then blend:SetVertexColor(0.045, 0.045, 0.05, (1 - floor) / 2) end
			end
		end
		slider:SetScript("OnValueChanged", function(self, new)
			new = math.floor(new + 0.5)
			at = new
			if self.refreshing then return end
			field.set(opts.save(new))
			if opts.changed then opts.changed(field.get()) end
			self:Paint()
			field.apply()
		end)
		function slider:Refresh()
			local on = PageOn() and not opts.off()
			self.refreshing = true
			at = opts.load(field.get())
			self:SetValue(at)
			self.refreshing = false
			self:SetEnabled(on)
			self:SetAlpha(on and 1 or 0.4)
			value:SetTextColor(on and GOLD[1] or 0.5, on and GOLD[2] or 0.5, on and GOLD[3] or 0.5)
			self:Paint()
		end
		-- (The dots, moved by the picture's loop.)
		function slider:Dots(preview, kind, plates)
			for i, member in ipairs(preview:Kind(kind)) do
				local dot = self:CreateTexture(nil, "OVERLAY", nil, 1)
				dot:SetTexture(ns.HELP_DISC)
				dot:SetSize(7, 7)
				dots[i] = { dot, member }
			end
			self.MoveDots = function()
				if preview:OnPlates() ~= plates then return end
				for _, each in ipairs(dots) do
					each[1]:SetPoint("CENTER", self, "LEFT", preview:Health(each[2], plates) * 100 * UNIT, 0)
					each[1]:SetAlpha(math.max(0.35, preview:Look(each[2]) or 1))
				end
			end
		end
		if ns.PadSliderSteps then ns.PadSliderSteps(slider) end
		if opts.tip then kit.Tooltip(slider, opts.tip) end
		bars[#bars + 1] = slider
		return Known(slider, id, name)
	end

	-- A few picks side by side, small rounded buttons.
	local function Pill(parent, text)
		local pill = CreateFrame("Button", nil, parent)
		pill.words = Words(pill, "GameFontHighlightSmall", text)
		pill.words:SetPoint("CENTER")
		pill:SetSize(math.max(44, math.ceil(pill.words:GetStringWidth() or 0) + 22), 22)
		function pill:Paint(on, dim)
			Box(self, on and LC.PICK or LC.GROUND, on and LC.PICK_EDGE or LC.EDGE, 7)
			self.words:SetTextColor(on and 1 or 0.65, on and 0.82 or 0.65, on and 0 or 0.67)
			self:SetAlpha(dim and 0.4 or 1)
		end
		return pill
	end

	-- ---- the picture ----
	-- (It stays at the page's top as the rest scrolls, a view's name under it.)
	local HEIGHT, HEAD = 176, 34
	local preview
	if ns.MakeHealVisionPreview then
		preview = ns.MakeHealVisionPreview(content, CARD_W, function(key, plateKey)
			local db = ns.GetDB()
			if not db then return nil end
			if role and not plateKey and db[key .. "_" .. role] ~= nil then return db[key .. "_" .. role] end
			return db[key]
		end)
		preview.OnPaint = function()
			for _, bar in ipairs(bars) do if bar.MoveDots then bar.MoveDots() end end
		end
	end
	local function Watch(row, id, plates) if preview then preview:Watch(row, id, plates) end end

	-- A view: the home, or a page a row leads to. (searchAlways: /cine find
	-- reads them hidden too, and opens the one it finds something on.)
	local function View(id, name, back)
		local frame = CreateFrame("Frame", nil, content)
		frame:SetSize(CARD_W, 10)
		frame:SetPoint("TOPLEFT", content, "TOPLEFT", 16, name and -6 or -2) -- (the page's name and switch are on the top line)
		frame.searchAlways = true
		frame.openSection = function() Show(id) end
		frame.y = 0
		function frame:Place(piece, gap, x)
			piece:ClearAllPoints()
			piece:SetPoint("TOPLEFT", self, "TOPLEFT", x or 0, -self.y)
			self.y = self.y + piece:GetHeight() + (gap or 10)
			self:SetHeight(math.max(1, self.y))
		end
		if name then
			local head = CreateFrame("Frame", nil, canvas)
			head:SetSize(CARD_W, HEAD - 6)
			head:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -(10 + (preview and HEIGHT or 0) + 6))
			head:Hide()
			head.searchAlways, head.openSection = true, frame.openSection
			local button = CreateFrame("Button", nil, head)
			button.words = Words(button, "GameFontNormalLarge", "< " .. name)
			button.words:SetPoint("LEFT", 4, 0)
			button:SetPoint("LEFT")
			button:SetSize(math.ceil(button.words:GetStringWidth() or 100) + 12, 26)
			local over = button:CreateTexture(nil, "HIGHLIGHT")
			over:SetAllPoints()
			over:SetColorTexture(1, 1, 1, 0.05)
			button:SetScript("OnClick", function() Show(back or "home") end)
			frame.role = Words(head, "GameFontDisable")
			frame.role:SetPoint("LEFT", button, "RIGHT", 6, 0)
			frame.head, frame.back = head, button
		end
		views[id] = frame
		return frame
	end
	-- A row leading to a view, with its state in words.
	local function Nav(card, n, name, to)
		local row = Row(card, n, name, nil, "Button")
		local over = row:CreateTexture(nil, "HIGHLIGHT")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.04)
		local mark = Words(row, "GameFontNormal", ">")
		mark:SetPoint("RIGHT", -14, 0)
		row.state = Words(row, "GameFontHighlight")
		row.state:SetPoint("RIGHT", -36, 0)
		row:SetScript("OnClick", function() Show(to) end)
		return row
	end

	-- ---- the settings, by kind ----
	local fade = Field("healVisionFadeRange")
	local function Percent(value) return ("%d%%"):format(value) end
	local KINDS = {
		{ "tank", L["Tanks"], "healVisionTankBelow", "healVisionTankAlpha", L["A tank shows once their health drops below this."],
			L["How much of a hidden tank still shows."] },
		{ "healer", L["Healers"], "healVisionHealerBelow", "healVisionHealerAlpha",
			L["A healer shows once their health drops below this."], L["How much of a hidden healer still shows."] },
		-- (Anyone without a role goes by these, and the group titles' opacity.)
		{ "dps", L["Damage"], "healVisionShowBelow", "healVisionMinAlpha",
			L["A damage dealer shows once their health drops below this."],
			L["How much of a hidden damage dealer and the group titles still show."] },
		{ "pet", L["Pets"], "healVisionPetBelow", "healVisionPetAlpha", L["A pet shows once its health drops below this."],
			L["How much of a hidden pet still shows."] },
	}
	local PLATE_KINDS = {
		{ "group", L["Your group"], "healVisionPlateGroupBelow", "healVisionPlateGroupAlpha",
			L["A group member's plate shows once their health drops below this."],
			L["How much of a hidden group member's plate still shows."] },
		{ "others", L["Other players"], "healVisionPlateOthersBelow", "healVisionPlateOthersAlpha",
			L["Another player's plate shows once their health drops below this."],
			L["How much of a hidden player's plate still shows."] },
		{ "pets", L["Pets and minions"], "healVisionPlatePetBelow", "healVisionPlatePetAlpha",
			L["A pet's or minion's plate shows once its health drops below this."],
			L["How much of a hidden pet's plate still shows."] },
	}
	for _, kind in ipairs(KINDS) do kind.below, kind.alpha = Field(kind[3]), Field(kind[4]) end
	for _, kind in ipairs(PLATE_KINDS) do
		kind.below, kind.alpha = PlainField(kind[3], ApplyPlates), PlainField(kind[4], ApplyPlates)
	end
	-- (The line and the opacity: neither goes past the other, one set past pushes the other along.)
	local function KindBar(card, n, kind, plates)
		local row = Row(card, n, kind[2], ICONS[kind[1]])
		Narrow(row, 120)
		local bar = LineBar(row, kind[3], kind[2] .. ": " .. L["Show below health"], kind.below, {
			words = LineWords, load = SavedToLine, save = LineToSaved, alpha = kind.alpha, fade = fade, tip = kind[5],
			off = plates and PlatesOff or FramesOff,
			changed = function(value) if value < (tonumber(kind.alpha.get()) or 0) then kind.alpha.set(value) end end })
		if preview then bar:Dots(preview, kind[1], plates and true or false) end
		Watch(row, kind[1], plates)
	end

	-- "All of them", then each one's own opacity. extra: { id, name, key, tip } with no line of their own.
	local function OpacityCards(frame, list, extra, plates, off)
		local fields, sliders = {}, {}
		for _, kind in ipairs(list) do fields[#fields + 1] = kind.alpha end
		for _, each in ipairs(extra) do
			each.alpha = Field(each[3])
			fields[#fields + 1] = each.alpha
		end
		local function Mixed()
			local first = tonumber(fields[1].get()) or 0
			for i = 2, #fields do if math.abs((tonumber(fields[i].get()) or 0) - first) > 0.004 then return true end end
			return false
		end
		local all
		local function Push(kind, value) -- (above its line: the line goes up with it)
			if kind.below and value > (tonumber(kind.below.get()) or 0) then kind.below.set(value) end
		end
		local allCard = Card(frame, 1)
		all = SliderRow(allCard, 1, L["All of them"], nil, plates and "healVisionPlateAllAlpha" or "healVisionAllAlpha", {
			apply = plates and ApplyPlates or ApplyFrames,
			get = function()
				local most = 0
				for _, field in ipairs(fields) do most = math.max(most, tonumber(field.get()) or 0) end
				return most
			end,
			set = function(value)
				for _, field in ipairs(fields) do field.set(value) end
				for _, kind in ipairs(list) do Push(kind, value) end
			end }, function(value) return Mixed() and L["Mixed"] or Percent(value) end, nil, off, function()
			for _, slider in ipairs(sliders) do slider:Refresh() end
			all:Refresh()
		end)
		all.noSettingId = true -- (no one setting of its own)
		frame:Place(allCard)
		local card = Card(frame, #fields)
		local n = 0
		local function Each(id, name, field, tip, kind)
			n = n + 1
			local slider, row = SliderRow(card, n, name, ICONS[id], field.key, field, Percent, tip, off, function(value)
				if kind then Push(kind, value / 100) end
				all:Refresh()
			end)
			slider.searchLabel = name .. ": " .. L["Opacity while hidden"]
			sliders[n] = slider
			Watch(row, id, plates)
		end
		for _, kind in ipairs(list) do Each(kind[1], kind[2], kind.alpha, kind[6], kind) end
		for _, each in ipairs(extra) do Each(each[1], each[2], each.alpha, each[4]) end
		frame:Place(card)
		return function() return Mixed() and L["Mixed"] or Percent(math.floor((tonumber(fields[1].get()) or 0) * 100 + 0.5)) end
	end

	-- ---- the home ----
	local home = View("home")
	local caption = CreateFrame("Frame", nil, home)
	caption:SetSize(CARD_W, 24)
	local captionWords = Words(caption, "GameFontNormalSmall", L["Show below"])
	captionWords:SetPoint("LEFT", 6, 0)
	captionWords:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
	local ROLE_NAMES = { TANK = L["Tank"], HEALER = L["Healer"], DAMAGER = L["Damage"] }
	local rolePills = {}
	for i, each in ipairs({ "", "TANK", "HEALER", "DAMAGER" }) do
		local pill = Pill(caption, each == "" and L["Every role"] or ROLE_NAMES[each])
		pill.role = each ~= "" and each or nil
		pill:SetScript("OnClick", function() role = pill.role Relayout() end)
		rolePills[i] = pill
	end
	local lines = Card(home, #KINDS + 2)
	for i, kind in ipairs(KINDS) do KindBar(lines, i, kind, false) end
	local critical, criticalAt = Field("healVisionCritical"), Field("healVisionCriticalBelow")
	local criticalRow = Row(lines, #KINDS + 1, L["Critical glow"])
	local criticalSwitch = FieldSwitch(criticalRow, critical, L["Critical glow"],
		L["Members below this health pulse red, hidden ones too."], FramesOff)
	criticalSwitch:ClearAllPoints()
	criticalSwitch:SetPoint("LEFT", criticalRow, "LEFT", 108, 0)
	local criticalBar = LineBar(criticalRow, "healVisionCriticalBelow", L["Critical glow"] .. ": " .. L["Show below health"],
		criticalAt, { red = true, min = 5, max = 95, off = FramesOff,
			words = function(at) return ("< %d%%"):format(at) end,
			load = function(value) return math.floor((tonumber(value) or 0.35) * 100 + 0.5) end,
			save = function(at) return at / 100 end, tip = L["Members below this health pulse red, hidden ones too."] })
	Narrow(criticalRow, 94)
	local hiddenRow = Nav(lines, #KINDS + 2, L["Hidden members"], "hidden")
	local places = Card(home, 2)
	local function SetFrames(on)
		local db = ns.GetDB()
		db[TABS.FRAMES] = on
		if on then db[RoleTab()] = true end
		ApplyFrames()
	end
	local LOCKED = L["Nameplates and Names don't work in dungeons and raids: the game locks friendly nameplates from " ..
		"addons there. Heal Vision on your party and raid frames still works there."]
	local function SetPlates(on) ns.GetDB()[TABS.PLATES] = on ApplyPlates() end
	Switch(Nav(places, 1, L["Party and raid frames"], "frames"), TABS.FRAMES, L["Party and raid frames"], FramesOn, SetFrames,
		L["Heal Vision on your party and raid frames."], nil, -36)
	Switch(Nav(places, 2, L["Nameplates"], "plates"), TABS.PLATES, L["Nameplates"], PlatesOn, SetPlates, LOCKED, nil, -36)
	local more = CreateFrame("Button", nil, home)
	more.words = Words(more, "GameFontNormal", "+ " .. L["More"])
	more.words:SetPoint("LEFT", 4, 0)
	more:SetSize(math.ceil(more.words:GetStringWidth() or 50) + 20, 24)
	local moreCard = Card(home, 3)
	moreCard.searchAlways = true
	moreCard.openSection = function() moreOpen = true Show("home") end
	local ownRow = Row(moreCard, 1, L["Separate settings as"])
	local right = -12
	for i = #ns.HEAL_VISION_ROLES, 1, -1 do
		local each = ns.HEAL_VISION_ROLES[i]
		local pill = Pill(ownRow, ROLE_NAMES[each])
		pill:SetPoint("RIGHT", ownRow, "RIGHT", right, 0)
		right = right - pill:GetWidth() - 6
		pill:SetFrameLevel(ownRow:GetFrameLevel() + 3)
		function pill:Refresh() self:Paint(Own(each), not PageOn()) end
		pill:SetScript("OnClick", function()
			if not PageOn() then return end
			local on = not Own(each)
			ns.GetDB()["healVisionOwn_" .. each] = on
			role = on and each or nil
			ApplyFrames()
			Relayout()
		end)
		kit.Tooltip(pill, L["Heal Vision has settings of its own while you're this role."])
		Known(pill, "healVisionOwn_" .. each, L["Separate settings as"] .. ": " .. ROLE_NAMES[each])
	end
	local _, fadeRow = SliderRow(moreCard, 2, L["Fade in gradually"], nil, "healVisionFadeRange", fade,
		function(value) return value <= 0 and L["Off"] or Percent(value) end,
		L["Members fade in gradually as their health nears the line instead of popping in."],
		function() return FramesOff() and PlatesOff() end, function()
			ApplyPlates()
			for _, bar in ipairs(bars) do bar:Paint() end
		end)
	Watch(fadeRow, "fade")
	FieldSwitch(Row(moreCard, 3, L["Count heals on the way"]), Field("healVisionCountHeals"), L["Count heals on the way"],
		L["Members hide as soon as a heal being cast will take them past their line."], FramesOff)

	-- ---- Hidden members ----
	local hidden = View("hidden", L["Hidden members"])
	local HiddenWords = OpacityCards(hidden, KINDS, {
		{ "dead", L["Dead"], "healVisionDeadAlpha", L["How much of a dead member still shows."] },
		{ "offline", L["Offline"], "healVisionOfflineAlpha", L["How much of offline members still shows."] },
		{ "far", L["Far away"], "healVisionFarAlpha", L["How much of members out of your healing range still shows."] },
	}, false, FramesOff)
	local keep = Card(hidden, 2)
	local keepRow = Row(keep, 1, L["Keep debuffs in sight"])
	FieldSwitch(keepRow, Field("healVisionKeepAuras"), L["Keep debuffs in sight"],
		L["Hidden members still show their aura icons and dispel glow."], FramesOff)
	Watch(keepRow, "debuff")
	keepRow = Row(keep, 2, L["Keep ready checks in sight"])
	FieldSwitch(keepRow, Field("healVisionReadyCheck"), L["Keep ready checks in sight"],
		L["Shows ready check marks on hidden members too."], FramesOff)
	Watch(keepRow, "ready")
	hidden:Place(keep)

	-- ---- Works in: a row of the Show in kind, its rule and its Edit ----
	local LAYOUT = { edit = true }
	local function SetKey(key, value)
		ns.GetDB()[key] = value
		ApplyFrames()
		kit.Refresh()
	end
	-- (The old ticks (before a row had a rule): still what decides with no rule, and what the editor starts from.)
	local TICKS = { { "healVisionInCombat", "combat" }, { "healVisionCalm", "calm" }, { "healVisionTargetEnemy", "enemy" },
		{ "healVisionTargetFriendly", "friendly" }, { "healVisionInWorld", "world" }, { "healVisionInCities", "city" },
		{ "healVisionInBGs", "bg" }, { "healVisionInDungeons", "dungeon" }, { "healVisionInRaids", "raid" },
		{ "healVisionInParty", "group" }, { "healVisionInRaid", "group" } }
	kit.RecordKey(content, "healVision")
	for _, tick in ipairs(TICKS) do kit.RecordKey(content, tick[1]) end
	kit.RecordKey(content, "frameRules")
	local function TicksRule()
		local db, words, seen = ns.GetDB(), {}, {}
		if db.healVision then return "always" end
		for _, tick in ipairs(TICKS) do
			if db[tick[1]] and not seen[tick[2]] then
				seen[tick[2]] = true
				words[#words + 1] = tick[2]
			end
		end
		return #words > 0 and table.concat(words, " or ") or "never"
	end
	local function WorksIn(card, rowKey, name, changed)
		local row = Row(card, 1, L["Works in"])
		if kit.RecordRow then kit.RecordRow(content, "frameRules", rowKey) end
		local function Tick(label, key) return { label, function() return ns.GetDB()[key] and true or false end,
			function() SetKey(key, not ns.GetDB()[key]) end } end
		local spec = { liveRule = TicksRule, rule = { key = function() return rowKey end,
			label = function() return L["Heal Vision"] .. ": " .. name end, changed = changed } }
		if rowKey == "healVision" then
			spec.always = { isOn = function() return ns.GetDB().healVision end,
				set = function(value) SetKey("healVision", value) end, tip = L["Heal Vision everywhere."] }
			spec.menus = {
				[ns.GRID_COMBAT] = { Tick(L["In combat"], "healVisionInCombat"), Tick(L["Calm Timer"], "healVisionCalm") },
				[ns.GRID_TARGET] = { Tick(L["Enemy targeted"], "healVisionTargetEnemy"),
					Tick(L["Friend targeted"], "healVisionTargetFriendly") },
				[ns.GRID_LOCATION] = { Tick(L["Open world"], "healVisionInWorld"), Tick(L["Cities"], "healVisionInCities"),
					Tick(L["BGs & arenas"], "healVisionInBGs"), Tick(L["Party"], "healVisionInParty"),
					Tick(L["Raid"], "healVisionInRaid"), Tick(L["Dungeons"], "healVisionInDungeons"),
					Tick(L["Raids"], "healVisionInRaids") } }
		end
		local grid = ns.GridRow(ns.GRID_KIT, row, 0, LAYOUT, spec)
		grid:SetPoint("RIGHT", row, "RIGHT", -8, 0)
		row.grid = grid
		return row
	end

	-- ---- Party and raid frames ----
	local frames = View("frames", L["Party and raid frames"])
	Switch(frames.head, "heal:frames", L["Party and raid frames"], FramesOn, SetFrames,
		L["Heal Vision on your party and raid frames."]).noSettingId = true
	local worksCard = Card(frames, 1)
	local framesWorks = WorksIn(worksCard, "healVision", L["Unit Frames"], function() ApplyFrames() end)
	frames:Place(worksCard)
	local who = Card(frames, 3)
	local youRow = Row(who, 1, L["You, always shown"])
	FieldSwitch(youRow, Field("healVisionYou"), L["You, always shown"], L["Your own frame never hides."], FramesOff)
	Watch(youRow, "you")
	local function AtLeast(least)
		return function(value)
			if value <= 0 then return L["Off"] elseif least and value >= 100 then return L["Always"] end
			return L["At least %d%%"]:format(value)
		end
	end
	local _, whoRow = SliderRow(who, 2, L["Your target"], nil, "healVisionTargetAlpha", Field("healVisionTargetAlpha"), AtLeast(true),
		L["Your target always shows at least this much."], FramesOff)
	Watch(whoRow, "target")
	_, whoRow = SliderRow(who, 3, L["Under the mouse"], nil, "healVisionMouseoverAlpha", Field("healVisionMouseoverAlpha"),
		AtLeast(), L["The member under your mouse shows at least this much; 0% turns it off."], FramesOff)
	Watch(whoRow, "mouse")
	frames:Place(who)

	-- ---- Nameplates ----
	local plates = View("plates", L["Nameplates"])
	Switch(plates.head, "heal:plates", L["Nameplates"], PlatesOn, SetPlates, LOCKED).noSettingId = true
	worksCard = Card(plates, 3)
	local platesWorks = WorksIn(worksCard, ns.HEAL_VISION_PLATE_ROW, L["Nameplates"], function() ApplyFrames() end)
	local showRow = Row(worksCard, 2, L["Show"])
	local show = PlainField("healVisionPlatesShow", ApplyPlates)
	local showPills = {}
	right = -12
	for _, each in ipairs({ { "names", L["Names"], L["A friendly player's name shows once they're hurt; the rest of their plate stays as it is."] },
		{ "plates", L["Nameplates"], L["The whole plate shows once they're hurt, as your nameplate style has it."] } }) do
		local pill = Pill(showRow, each[2])
		pill:SetPoint("RIGHT", showRow, "RIGHT", right, 0)
		right = right - pill:GetWidth() - 6
		pill:SetFrameLevel(showRow:GetFrameLevel() + 3)
		function pill:Refresh() self:Paint(show.get() == each[1], not PageOn() or PlatesOff()) end
		pill:SetScript("OnClick", function()
			if not PageOn() or PlatesOff() then return end
			show.set(each[1])
			ApplyPlates()
			kit.Refresh()
		end)
		kit.Tooltip(pill, each[3])
		showPills[each[1]] = Known(pill, "healVisionPlatesShow", L["Nameplates"] .. ": " .. each[2])
	end
	FieldSwitch(Row(worksCard, 3, L["Names drain with health"]), PlainField("healVisionNameFill", ApplyPlates),
		L["Names drain with health"], L["Names grey out as health is lost, like a health bar."], PlatesOff)
	plates:Place(worksCard)
	local plateCaption = CreateFrame("Frame", nil, plates)
	plateCaption:SetSize(CARD_W, 20)
	captionWords = Words(plateCaption, "GameFontNormalSmall", L["Show below"])
	captionWords:SetPoint("LEFT", 6, 0)
	captionWords:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
	plates:Place(plateCaption, 4)
	local plateLines = Card(plates, #PLATE_KINDS + 1)
	for i, kind in ipairs(PLATE_KINDS) do KindBar(plateLines, i, kind, true) end
	local plateHiddenRow = Nav(plateLines, #PLATE_KINDS + 1, L["Hidden nameplates"], "platehidden")
	plates:Place(plateLines)

	-- ---- Hidden nameplates ----
	local plateHidden = View("platehidden", L["Hidden nameplates"], "plates")
	local PlateHiddenWords = OpacityCards(plateHidden, PLATE_KINDS, {}, true, PlatesOff)

	-- ---- what shows ----
	function Relayout()
		if role and not Own(role) then role = nil end
		for id, frame in pairs(views) do
			frame:SetShown(id == view)
			if frame.head then frame.head:SetShown(id == view) end
			if frame.role then
				frame.role:SetText((id == "hidden" or id == "frames") and role and ROLE_NAMES[role] or "")
			end
		end
		-- (The home, laid out afresh: the role picks with a role on its own, the glow's bar with the glow on.)
		home.y = 0
		home:Place(caption, 4)
		local any, x = false, 0
		for _, each in ipairs(ns.HEAL_VISION_ROLES) do any = any or Own(each) end
		for i = #rolePills, 1, -1 do
			local pill = rolePills[i]
			local shown = any and (not pill.role or Own(pill.role))
			pill:SetShown(shown)
			if shown then
				pill:ClearAllPoints()
				pill:SetPoint("RIGHT", caption, "RIGHT", x, 0)
				x = x - pill:GetWidth() - 5
				pill:Paint(pill.role == role)
			end
		end
		criticalBar:SetShown(critical.get() and true or false)
		criticalBar.valueText:SetShown(critical.get() and true or false)
		home:Place(lines)
		home:Place(places)
		home:Place(more, 2)
		more.words:SetText((moreOpen and "- " or "+ ") .. L["More"])
		moreCard:SetShown(moreOpen)
		if moreOpen then home:Place(moreCard) end
		local atHome = view == "home"
		if preview and canvas.pinnedAt ~= atHome then
			canvas.pinnedAt = atHome
			canvas.PinTop(preview, HEIGHT + (atHome and 0 or HEAD), 16)
		end
		if preview and preview:OnPlates() ~= (view == "plates" or view == "platehidden") then
			preview:SetMode(view == "plates" or view == "platehidden")
		end
		kit.Refresh()
		if kit.FitContentHeight then kit.FitContentHeight(content) end
	end
	function Show(id)
		view = id
		canvas.scroll:SetVerticalScroll(0)
		Relayout()
	end
	more:SetScript("OnClick", function() moreOpen = not moreOpen Relayout() end)
	-- (Painted with every Refresh: the states in words, and what a switch opened.)
	local painter = CreateFrame("Frame", nil, content)
	function painter:Refresh()
		hiddenRow.state:SetText(HiddenWords())
		plateHiddenRow.state:SetText(PlateHiddenWords())
		local lit = critical.get() and true or false
		if criticalBar:IsShown() ~= lit then
			criticalBar:SetShown(lit)
			criticalBar.valueText:SetShown(lit)
		end
	end
	kit.AddControl(painter)
	-- (For the tests: /cine debug hvpreview, healpage, Tools/offline/healpage.lua.)
	ns.healVisionPage = { preview = preview, canvas = canvas, content = content, views = views, Show = Show,
		Control = function(id) return byId[id] end, showPills = showPills, more = more, hiddenRow = hiddenRow,
		rows = { framesWorks, platesWorks }, View = function() return view end, Role = function() return role end,
		SetRole = function(each) role = each Relayout() end, OpenMore = function(on) moreOpen = on Relayout() end }
	-- (Opened: the home, and your role's settings if it has its own.)
	canvas:SetScript("OnShow", kit.PageShown(function()
		local yours = ns.PlayerRole()
		role = yours and Own(yours) and yours or nil
		view = "home"
		Relayout()
	end, content))
	Relayout()
	end
	ns.LazyPageBody(canvas, "Heal Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Heal Vision")
end
