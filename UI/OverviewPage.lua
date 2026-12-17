-- The Overview page (2026-12-17, Tools/menu-simplify-plan.md, design in
-- Tools/menu-overview-design.md, redrawn as cards 2026-12-17 from
-- Tools/menu-overview-facelift-mock.html view A2): the first line under
-- Cinematic in the left list. A CineMode band (its switch, Start in CineMode,
-- a link to its fading settings) and four cards of one size, Interface,
-- Camera, Atmosphere and Visions. A card holds its hub's General switch as a
-- pill, a line on what the part is, and every page of the part as a row in a
-- list that scrolls inside the card: the page's icon and name (a click opens
-- the page) and a dot (a click flips the page's own switch). Every switch
-- here is one a page already has (ns.FlipPageSwitch, the CineMode banner's,
-- db.fadeUI): no new setting, no new saved key.
--
-- Made the first time the page shows (ns.LazyPageBody); the rows made once and
-- painted again after: as it shows, after a click, and as the options' Refresh
-- runs while it's visible (four ns.HubCardPages walks, the states the hubs'
-- tabs read). A half-second tick while it shows paints the CineMode band only
-- (the banner's way), no table made.
local _, ns = ...
local L = ns.L

local PAD, GAP = 16, 12
local ROW_H = 24
local CARD_H = 270
local HERO_H, LINE_H = 66, 22
local LIST_TOP, FOOT_H = 60, 26 -- (a card: its head and line over the list, its link under)
local SEG_H = 18

-- Each card: its hub (as ns.HubCardPages names it), the heading it shows, the
-- hub's General page (the pill in its heading), and a line on what it is. Its
-- rows are the hub's other pages that have a switch (not the Dev ones), in the
-- hub's order, taken where this client has the page.
local TILES = {
	{ hub = "UI Manager", label = "Interface", general = "HUD:hud", about = "The parts of your screen CineMode fades." },
	{ hub = "Camera", label = "Camera", general = "Cameras", about = "How the camera moves and frames you." },
	{ hub = "Atmosphere", label = "Atmosphere", general = "Effects", about = "Color, weather, sound and screen effects." },
	{ hub = "Visions", label = "Visions", general = "Visions General", about = "Screen cues for what happens to you." },
}
ns.OVERVIEW_TILES = TILES -- (the tests')

local OFF_COLOR, ON_COLOR = { 0.42, 0.13, 0.11 }, { 0.15, 0.3, 0.52 }
local EDGE, FILL = { 0.42, 0.33, 0.15, 0.9 }, { 0.09, 0.08, 0.06, 0.9 }

-- A box with a one-pixel edge (two textures), the band's and the cards'.
local function Box(frame)
	local edge = frame:CreateTexture(nil, "BACKGROUND")
	edge:SetAllPoints()
	edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], EDGE[4])
	local fill = frame:CreateTexture(nil, "BORDER")
	fill:SetPoint("TOPLEFT", 1, -1)
	fill:SetPoint("BOTTOMRIGHT", -1, 1)
	fill:SetColorTexture(FILL[1], FILL[2], FILL[3], FILL[4])
	return fill
end

-- What a switch built here has for the tests and the tips: painted (the state
-- shown), inert (dimmed: the page can't be flipped from here), Pick(want) (what
-- a click does), tip (a function giving the line over it while inert).
local function Tip(self)
	local line = self.tip and self.tip()
	if not line then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(line, 1, 1, 1, 1, true)
	GameTooltip:Show()
end

-- Off | On, two flat buttons side by side (the CineMode band's big switch).
local function MakeSegment(parent, onPick)
	local box = CreateFrame("Frame", nil, parent)
	box:SetHeight(SEG_H + 6)
	local names = { L["Off"], L["On"] }
	box.buttons = {}
	local width = 0
	for i = 1, 2 do
		local button = CreateFrame("Button", nil, box)
		button:SetHeight(SEG_H + 6)
		button.edge = button:CreateTexture(nil, "BACKGROUND")
		button.edge:SetAllPoints()
		button.edge:SetColorTexture(0.35, 0.35, 0.37, 1)
		button.bg = button:CreateTexture(nil, "BORDER")
		button.bg:SetPoint("TOPLEFT", 1, -1)
		button.bg:SetPoint("BOTTOMRIGHT", -1, 1)
		local hover = button:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints(button.bg)
		hover:SetColorTexture(1, 1, 1, 0.08)
		button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		button.label:SetPoint("CENTER", 0, 0)
		button.label:SetText(names[i])
		local w = math.max(40, math.ceil(button.label:GetStringWidth()) + 24)
		button:SetWidth(w)
		button:SetPoint("LEFT", box, "LEFT", width, 0)
		width = width + w - 1
		button:SetScript("OnClick", function() onPick(i == 2) end)
		button:SetScript("OnEnter", function(self) Tip(box) end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		box.buttons[i] = button
	end
	box:SetWidth(width + 1)
	box.Pick = onPick
	function box.Paint(on, inert)
		box.painted, box.inert = on and true or false, inert and true or false
		for i, button in ipairs(box.buttons) do
			local picked = (i == 2) == box.painted
			local color = picked and (i == 2 and ON_COLOR or OFF_COLOR) or nil
			if color then
				button.bg:SetColorTexture(color[1], color[2], color[3], 1)
			else
				button.bg:SetColorTexture(0.06, 0.06, 0.07, 1)
			end
			local tone = picked and 1 or 0.7
			button.label:SetTextColor(tone, tone, tone)
			button:SetAlpha(inert and (picked and 0.7 or 0.35) or 1)
		end
	end
	return box
end

-- A pill switch (a track and a knob): a card's General switch, Start in CineMode.
local function MakePill(parent, onPick)
	local pill = CreateFrame("Button", nil, parent)
	pill:SetSize(34, 18)
	pill.edge = pill:CreateTexture(nil, "BACKGROUND")
	pill.edge:SetAllPoints()
	pill.edge:SetColorTexture(0.35, 0.3, 0.2, 1)
	pill.track = pill:CreateTexture(nil, "BORDER")
	pill.track:SetPoint("TOPLEFT", 1, -1)
	pill.track:SetPoint("BOTTOMRIGHT", -1, 1)
	pill.knob = pill:CreateTexture(nil, "ARTWORK")
	pill.knob:SetSize(12, 12)
	pill.Pick = onPick
	pill:SetScript("OnClick", function(self) onPick(not self.painted) end)
	pill:SetScript("OnEnter", Tip)
	pill:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function pill.Paint(on, inert)
		pill.painted, pill.inert = on and true or false, inert and true or false
		pill.knob:ClearAllPoints()
		if pill.painted then
			pill.track:SetColorTexture(ON_COLOR[1], ON_COLOR[2], ON_COLOR[3], 1)
			pill.knob:SetPoint("RIGHT", pill, "RIGHT", -3, 0)
			pill.knob:SetColorTexture(1, 1, 1, 1)
		else
			pill.track:SetColorTexture(0.1, 0.09, 0.07, 1)
			pill.knob:SetPoint("LEFT", pill, "LEFT", 3, 0)
			pill.knob:SetColorTexture(0.55, 0.52, 0.46, 1)
		end
		pill:SetAlpha(inert and 0.5 or 1)
	end
	return pill
end

-- A status dot that is a row's switch.
local function MakeDot(parent, onPick)
	local dot = CreateFrame("Button", nil, parent)
	dot:SetSize(ROW_H - 4, ROW_H - 4)
	dot.icon = dot:CreateTexture(nil, "ARTWORK")
	dot.icon:SetSize(10, 10)
	dot.icon:SetPoint("CENTER")
	dot.Pick = onPick
	dot:SetScript("OnClick", function(self) onPick(not self.painted) end)
	dot:SetScript("OnEnter", Tip)
	dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function dot.Paint(on, inert)
		dot.painted, dot.inert = on and true or false, inert and true or false
		if dot.painted then dot.icon:SetColorTexture(0.44, 0.75, 0.45, 1) else dot.icon:SetColorTexture(0.3, 0.28, 0.24, 1) end
		dot:SetAlpha(inert and 0.5 or 1)
	end
	return dot
end

-- Why a row can't be flipped from here (a page held by its hub's General
-- switch, as the hubs' tabs say it), or nil.
local function InertLine(state)
	if not state then return nil end
	if state.held then return ns.HeldSwitchLine(state.key) end
	if state.fixed then return L["On and off with the General page's switch."] end
end

function ns.CreateOverviewPage(kit)
	local canvas, content = kit.CreateScrollPage(true)
	local title = kit.Label(content, "GameFontNormalLarge", L["Overview"])
	title:SetPoint("TOPLEFT", PAD, -PAD)
	local intro = kit.PageIntro(content, title, L["CineMode, and the parts of Cinematic one by one."])

	-- (Everything below is made the first time the page is needed, as the
	-- other pages' bodies are: lazyPages.)
	local function MakeBody()
		local tiles = {}
		local Repaint, PaintCine -- (below)

		-- The CineMode band ----------------------------------------------
		local card = CreateFrame("Frame", nil, content)
		Box(card)
		card:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -12)
		card:SetHeight(HERO_H)
		card.searchSkip = true -- (the settings' own pages are what search finds)
		local status = kit.Label(card, "GameFontNormalLarge", "")
		status:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
		local note = kit.Label(card, "GameFontHighlightSmall", "")
		note:SetTextColor(0.65, 0.62, 0.55)
		note:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
		local cineSwitch = MakeSegment(card, function(want)
			if want ~= (ns.IsCineModeOn() and true or false) and Cinematic_ToggleCineMode then
				Cinematic_ToggleCineMode()
			end
			PaintCine(true)
		end)
		cineSwitch:SetPoint("RIGHT", card, "RIGHT", -14, 0)
		note:SetPoint("RIGHT", cineSwitch, "LEFT", -12, 0)
		note:SetJustifyH("LEFT")
		note:SetJustifyV("TOP")
		note:SetHeight(26) -- (two lines of room: a longer language wraps)

		-- Under it: Start in CineMode (db.fadeUI as the Settings tab's box has it)
		-- and the link to the fading settings, which stay on the Settings tab.
		local startSwitch = MakePill(content, function(want)
			local db = ns.GetDB()
			if db then db.fadeUI = want end
			if kit.Refresh then kit.Refresh() end
			PaintCine(true)
		end)
		startSwitch:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 6, -8)
		local startLabel = kit.Label(content, "GameFontHighlight", L["Start in CineMode"])
		startLabel:SetPoint("LEFT", startSwitch, "RIGHT", 8, 0)
		local startHit = CreateFrame("Frame", nil, content)
		startHit:SetAllPoints(startLabel)
		startHit:EnableMouse(true)
		kit.Tooltip(startHit, L["CineMode turns on by itself between fights and fades the UI."])
		local fading = CreateFrame("Button", nil, content)
		fading.text = fading:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fading.text:SetPoint("RIGHT")
		fading.text:SetText(L["Fading, Calm Timer and more »"])
		fading:SetSize(math.ceil(fading.text:GetStringWidth()) + 4, 16)
		fading:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", -2, -9)
		fading:SetScript("OnClick", function()
			if ns.OpenCineModeSettings then ns.OpenCineModeSettings() end
		end)
		fading:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
		fading:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
		startSwitch.searchSkip, startLabel.searchSkip, fading.searchSkip = true, true, true

		local shownCine, shownOn, shownStart
		function PaintCine(force)
			local db = ns.GetDB()
			if not db then return end
			local lit, on, start = ns.lastCinematic and true or false, ns.IsCineModeOn() and true or false,
				db.fadeUI and true or false
			if not force and lit == shownCine and on == shownOn and start == shownStart then return end
			shownCine, shownOn, shownStart = lit, on, start
			status:SetText(lit and L["CineMode is on"] or L["CineMode is off"])
			if lit then status:SetTextColor(0.56, 0.89, 0.6) else status:SetTextColor(1, 0.5, 0.5) end
			note:SetText(lit and L["Your interface fades away but comes back when you need it to."]
				or L["Nothing fades right now."])
			cineSwitch.Paint(on)
			startSwitch.Paint(start)
		end

		-- The cards -------------------------------------------------------
		local scratch = {} -- (a hub's states by page name, filled again each paint)
		local function States(hub)
			for key in pairs(scratch) do scratch[key] = nil end
			local pages = ns.HubCardPages(hub) or {}
			for _, page in ipairs(pages) do scratch[page.name] = page end
			return scratch, pages
		end

		local function Pick(state, want)
			if not state or InertLine(state) then return end
			if (state.on and true or false) ~= want then ns.FlipPageSwitch(state.name) end
			Repaint()
			PaintCine()
		end

		-- The list's scroll: the wheel moves it, at an end the page's own scroll
		-- takes the turn; a thin thumb shows where it is.
		local function MakeList(tile)
			local list = CreateFrame("ScrollFrame", nil, tile)
			list:SetPoint("TOPLEFT", tile, "TOPLEFT", 6, -LIST_TOP)
			list:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -14, FOOT_H + 4)
			local child = CreateFrame("Frame", nil, list)
			child:SetSize(1, 1)
			list:SetScrollChild(child)
			local thumb = tile:CreateTexture(nil, "OVERLAY")
			thumb:SetColorTexture(0.42, 0.33, 0.15, 1)
			thumb:SetWidth(4)
			local function Thumb()
				local range, height = list:GetVerticalScrollRange() or 0, list:GetHeight() or 0
				if range <= 0 or height <= 0 then thumb:Hide() return end
				local total = range + height
				local size = math.max(16, height * height / total)
				thumb:SetHeight(size)
				thumb:ClearAllPoints()
				thumb:SetPoint("TOPRIGHT", list, "TOPRIGHT", 10, -(list:GetVerticalScroll() / range) * (height - size))
				thumb:Show()
			end
			list:SetScript("OnVerticalScroll", function(self, offset)
				self:SetVerticalScroll(offset)
				Thumb()
			end)
			list:SetScript("OnScrollRangeChanged", Thumb)
			list:EnableMouseWheel(true)
			list:SetScript("OnMouseWheel", function(self, delta)
				local range, now = self:GetVerticalScrollRange() or 0, self:GetVerticalScroll() or 0
				local want = math.max(0, math.min(range, now - delta * ROW_H * 2))
				if want ~= now then
					self:SetVerticalScroll(want)
				elseif canvas.scroll and canvas.scroll.GetVerticalScroll then
					local page = canvas.scroll
					local top = math.max(0, math.min(page:GetVerticalScrollRange() or 0, page:GetVerticalScroll() - delta * 40))
					page:SetVerticalScroll(top)
				end
			end)
			tile.list, tile.child = list, child
		end

		local function MakeTile(def)
			local states, pages = States(def.hub)
			local general = states[def.general]
			local rows = {}
			for _, page in ipairs(pages) do
				if page.name ~= def.general and page.hasSwitch and not page.dev then rows[#rows + 1] = { name = page.name } end
			end
			if not general and #rows == 0 then return nil end
			local tile = CreateFrame("Frame", nil, content)
			tile.def, tile.rows = def, rows
			tile.searchSkip = true
			tile:SetHeight(CARD_H)
			Box(tile)
			local head = kit.Label(tile, "GameFontNormalLarge", L[def.label])
			head:SetPoint("TOPLEFT", 12, -10)
			if general and general.hasSwitch then
				tile.general = MakePill(tile, function(want) Pick(tile.generalState, want) end)
				tile.general:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -12, -12)
				tile.general.tip = function() return InertLine(tile.generalState) end
			end
			tile.count = kit.Label(tile, "GameFontDisableSmall", "")
			if tile.general then tile.count:SetPoint("RIGHT", tile.general, "LEFT", -8, 0)
			else tile.count:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -12, -14) end
			local about = kit.Label(tile, "GameFontHighlightSmall", L[def.about])
			about:SetTextColor(0.65, 0.62, 0.55)
			about:SetPoint("TOPLEFT", tile, "TOPLEFT", 12, -34)
			about:SetPoint("RIGHT", tile, "RIGHT", -12, 0)
			about:SetJustifyH("LEFT")
			about:SetJustifyV("TOP")
			about:SetHeight(24) -- (two lines of room)
			MakeList(tile)
			for i, row in ipairs(rows) do
				local frame = CreateFrame("Frame", nil, tile.child)
				frame:SetHeight(ROW_H)
				frame:SetPoint("TOPLEFT", tile.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
				frame:SetPoint("RIGHT", tile.child, "RIGHT", 0, 0)
				local back = frame:CreateTexture(nil, "BACKGROUND")
				back:SetPoint("TOPLEFT", 0, 0)
				back:SetPoint("BOTTOMRIGHT", 0, 1)
				back:SetColorTexture(0.13, 0.11, 0.08, i % 2 == 0 and 0.6 or 0.9)
				-- (The icon and name on the row, not on its button: a button's text wider
				-- than the button reads as cut to the layout check.)
				row.icon = frame:CreateTexture(nil, "ARTWORK")
				row.icon:SetSize(16, 16)
				row.icon:SetPoint("LEFT", 4, 0)
				row.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
				row.text:SetJustifyH("LEFT")
				row.text:SetWordWrap(false)
				local goes = CreateFrame("Button", nil, frame)
				goes:SetPoint("TOPLEFT")
				goes:SetPoint("BOTTOM")
				goes:SetScript("OnClick", function() ns.OpenOptions(row.name) end)
				-- (A name cut short in a longer language: the whole of it in a tip.)
				goes:SetScript("OnEnter", function(self)
					row.text:SetTextColor(1, 0.82, 0)
					if row.text:IsTruncated() then
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						GameTooltip:SetText(row.text:GetText() or "", 1, 1, 1)
						GameTooltip:Show()
					end
				end)
				goes:SetScript("OnLeave", function()
					row.text:SetTextColor(1, 1, 1)
					GameTooltip:Hide()
				end)
				row.frame, row.goes = frame, goes
				row.segment = MakeDot(frame, function(want) Pick(row.state, want) end)
				row.segment:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
				row.segment.tip = function() return InertLine(row.state) end
				goes:SetPoint("RIGHT", row.segment, "LEFT", -4, 0)
				row.text:SetPoint("RIGHT", goes, "RIGHT", -2, 0)
			end
			tile.child:SetHeight(math.max(1, #rows * ROW_H))
			local open = CreateFrame("Button", nil, tile)
			open.text = open:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			open.text:SetPoint("RIGHT")
			open.text:SetText(L["Open %s »"]:format(L[def.label]))
			open:SetSize(math.ceil(open.text:GetStringWidth()) + 4, 16)
			open:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -12, 8)
			open:SetScript("OnClick", function() ns.OpenOptions(def.hub) end)
			open:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
			open:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
			tile.open = open
			return tile
		end

		function Repaint()
			if not ns.GetDB() then return end
			for _, tile in ipairs(tiles) do
				local states = States(tile.def.hub)
				local general = states[tile.def.general]
				tile.generalState = general
				if tile.general and general then
					tile.general.Paint(general.on and not general.held, InertLine(general) ~= nil)
				end
				local count, on = 0, 0
				for _, row in ipairs(tile.rows) do
					local state = states[row.name]
					row.state = state
					row.frame:SetShown(state ~= nil)
					if state then
						count = count + 1
						if state.on and not state.held then on = on + 1 end
						row.text:SetText(state.label or row.name)
						if state.icon then row.icon:SetTexture(state.icon) end
						row.icon:SetDesaturated(not state.on)
						row.icon:SetAlpha(state.on and 1 or 0.6)
						row.text:SetAlpha(state.on and not state.held and 1 or 0.6)
						row.segment.Paint(state.on and not state.held, InertLine(state) ~= nil)
					end
				end
				tile.count:SetText(L["%d of %d on"]:format(on, count))
			end
		end

		for _, def in ipairs(TILES) do
			local tile = MakeTile(def)
			if tile then tiles[#tiles + 1] = tile end
		end
		canvas.overviewTiles, canvas.overviewCard = tiles, card -- (the tests')
		canvas.overviewCine = { switch = cineSwitch, start = startSwitch, fading = fading }
		canvas.overviewPaint = function() Repaint() PaintCine(true) end -- (the tests': a stand-in's Show runs no OnShow)

		-- Two columns of cards of one size, the band across the top. Again as
		-- the page's width changes.
		local function Layout()
			local width = content:GetWidth()
			if not width or width < 300 then width = 640 end
			local inner = width - 2 * PAD
			card:SetWidth(inner)
			local colW = math.floor((inner - GAP) / 2)
			local top = HERO_H + 8 + LINE_H + 8 -- (under the band and its line)
			for i, tile in ipairs(tiles) do
				local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
				tile:SetWidth(colW)
				tile:ClearAllPoints()
				tile:SetPoint("TOPLEFT", card, "BOTTOMLEFT", col * (colW + GAP), -(LINE_H + 16) - line * (CARD_H + GAP))
				tile.child:SetWidth(math.max(1, colW - 20))
			end
			content.overviewBottom = top + math.ceil(#tiles / 2) * (CARD_H + GAP) + 12
		end
		content:HookScript("OnSizeChanged", Layout)
		Layout()

		-- (The options' Refresh while the page shows: a switch flipped elsewhere.)
		local control = CreateFrame("Frame", nil, content)
		control:SetSize(1, 1)
		control.Refresh = function()
			if canvas:IsVisible() then
				Repaint()
				PaintCine(true)
			end
		end
		control.searchSkip = true
		kit.AddControl(control)

		-- (Twice a second while it shows: CineMode comes and goes with fights.)
		local since = 0
		ns.SetOnUpdate(canvas, function(_, elapsed)
			since = since + elapsed
			if since < 0.5 then return end
			since = 0
			PaintCine()
		end)
		canvas:SetScript("OnShow", kit.PageShown(function()
			Layout()
			Repaint()
			PaintCine(true)
		end, content))
	end
	ns.LazyPageBody(canvas, "Overview", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Overview", L["Overview"])
	ns.overviewCanvas = canvas
end
