-- The Overview page (2026-12-17, Tools/menu-simplify-plan.md, design in
-- Tools/menu-overview-design.md): the first line under Cinematic in the left
-- list. A CineMode card (its switch, Start in CineMode, a link to its fading
-- settings) and a card for each of Interface, Camera, Atmosphere and Visions.
-- A card holds its hub's General switch in its heading, a line on
-- what the part is, and every page of the part as a row: the page's icon and
-- name (a click opens the page) and its own switch. Every switch here is one
-- a page already has (ns.FlipPageSwitch, the CineMode banner's, db.fadeUI): no
-- new setting, no new saved key.
--
-- Look (2026-12-17, the user: "2x2 scrolling tiles"): four sections of one
-- size in two columns, the page itself fits one screen. A section's rows
-- scroll inside it (the wheel or its thumb, a whole row at a time, so none
-- is ever cut), seven showing at once. One column under 560 wide, where the
-- page scrolls. Switches are the menus' green on/off pill.
--
-- Made the first time the page shows (ns.LazyPageBody); the rows made once and
-- painted again after: as it shows, after a click, and as the options' Refresh
-- runs while it's visible (four ns.HubCardPages walks, the states the hubs'
-- tabs read). A half-second tick while it shows paints the CineMode card only
-- (the banner's way), no table made. A row that comes or goes moves the rows
-- under it, and the cards, once, not per paint.
local _, ns = ...
local L = ns.L

local GAP = 12
local ROW_H = 24
local LIST_ROWS = 8 -- (rows a section shows at once; the rest scroll, a whole row at a time)
local HEAD_H = 32 -- (a section: its title (a link to the hub) and General switch)
local FOOT_H = 0 -- (nothing under the list: the heading is the link)
local TILE_H = HEAD_H + LIST_ROWS * ROW_H + FOOT_H
local HERO_H = 0
local WIDE_FROM = 560 -- (a page this wide: two columns, all on one screen; narrower: one column, the page scrolls)

-- Each card: its hub (as ns.HubCardPages names it), the heading it shows, the
-- hub's General page (the switch in its heading), and a line on what it is.
-- Its rows are the hub's other pages that have a switch (not the Dev ones), in
-- the hub's order, taken where this client has the page.
local TILES = {
	{ hub = "UI Manager", label = "Interface", general = "HUD:hud", about = "The parts of your screen CineMode fades." },
	{ hub = "Camera", label = "Camera", general = "Cameras", about = "How the camera moves and frames you." },
	{ hub = "Atmosphere", label = "Atmosphere", general = "Effects", about = "Color, weather, sound and screen effects." },
	{ hub = "Visions", label = "Visions", general = "Visions General", about = "Screen cues for what happens to you." },
}
ns.OVERVIEW_TILES = TILES -- (the tests')

local DIVIDER = { 0.55, 0.45, 0.2, 0.6 } -- (the game's heading line, as Combat's on the Interface page)

-- A thin line under a heading (one texture), as the pages' section headings have.
local function Divider(parent, left, right, y)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", parent, "TOPLEFT", left, y)
	line:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -right, y)
	line:SetColorTexture(DIVIDER[1], DIVIDER[2], DIVIDER[3], DIVIDER[4])
	return line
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

-- The menus' one on/off switch (ns.MakeSwitchLook: the green pill with a round
-- knob, as the CineMode page's), 32 x 16 in the rows and the heading, bigger
-- (2:1) for CineMode's.
local function MakeToggle(parent, onPick, big)
	local toggle = CreateFrame("Button", nil, parent)
	ns.MakeSwitchLook(toggle, big and 48 or 32, big and 24 or 16)
	toggle.Pick = onPick
	toggle:SetScript("OnClick", function(self) onPick(not self.painted) end)
	toggle:SetScript("OnEnter", Tip)
	toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function toggle.Paint(on, inert)
		toggle.painted, toggle.inert = on and true or false, inert and true or false
		ns.PaintSwitchLook(toggle, toggle.painted, toggle.inert)
	end
	return toggle
end

-- A link in the gold of the game's own: a button with its text, white pointed at.
local function MakeLink(parent, text, onClick)
	local link = CreateFrame("Button", nil, parent)
	link.text = link:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	link.text:SetPoint("RIGHT")
	link.text:SetText(text)
	link:SetSize(math.ceil(link.text:GetStringWidth()) + 4, 16)
	link:SetScript("OnClick", onClick)
	link:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	link:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
	return link
end

-- Why a row can't be flipped from here (a page held by its hub's General
-- switch, as the hubs' tabs say it), or nil.
local function InertLine(state)
	if not state then return nil end
	if state.held then return ns.HeldSwitchLine(state.key) end
	if state.fixed then return L["On and off with the General page's switch."] end
end

-- The Overview tab's body, made into the Cinematic page's tab frame the first
-- time the tab is picked (Options.lua's FillOverview): the frame it gives has
-- Refresh() (paints it as the settings are now) and is the tests' door
-- (overviewTiles, overviewCard, overviewCine, overviewPaint).
function ns.MakeOverviewInto(parent, kit)
	local content = CreateFrame("Frame", nil, parent)
	local canvas = content -- (what the tests read the fields off)
	content:SetHeight(2 * (TILE_H + GAP))
	content:SetWidth(math.max(300, parent:GetWidth() or 0))
	local function MakeBody()
		local tiles = {}
		local Repaint, PaintCine, Layout -- (below)
		local layoutDirty = true

		-- The CineMode card ---------------------------------------------
		local card = CreateFrame("Frame", nil, content)
		card:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
		card:SetHeight(HERO_H)
		card:Hide() -- (a duplicate of the page's CineMode status block, the user)
		card.searchSkip = true -- (the settings' own pages are what search finds)
		local status = kit.Label(card, "GameFontNormalLarge", L["CineMode"])
		status:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -4)
		local cineSwitch = MakeToggle(card, function(want)
			if want ~= (ns.IsCineModeOn() and true or false) and Cinematic_ToggleCineMode then
				Cinematic_ToggleCineMode()
			end
			PaintCine(true)
		end, true)
		cineSwitch:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -2)

		-- Inside it: Start in CineMode (db.fadeUI as the Settings tab's box has
		-- it), then the link to the fading settings, which stay on the Settings tab.
		local startLabel = kit.Label(card, "GameFontHighlight", L["Start in CineMode"])
		startLabel:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -36)
		local startSwitch = MakeToggle(card, function(want)
			local db = ns.GetDB()
			if db then db.fadeUI = want end
			if kit.Refresh then kit.Refresh() end
			PaintCine(true)
		end)
		startSwitch:SetPoint("LEFT", startLabel, "RIGHT", 10, 0)
		local startHit = CreateFrame("Frame", nil, card)
		startHit:SetPoint("TOPLEFT", startLabel, "TOPLEFT", 0, 0)
		startHit:SetPoint("BOTTOMRIGHT", startLabel, "BOTTOMRIGHT", 0, 0)
		startHit:EnableMouse(true)
		kit.Tooltip(startHit, L["CineMode turns on by itself between fights and fades the UI."])
		local fading = MakeLink(card, L["Fading, Calm Timer and more »"], function()
			if ns.OpenCineModeSettings then ns.OpenCineModeSettings() end
		end)
		fading:SetPoint("RIGHT", cineSwitch, "LEFT", -14, 0)
		card.startSwitch = startSwitch
		-- (Start in CineMode: hidden for now, 2026-12-17, the user. Made, so its
		-- saved key and the tests' press still reach it; the Settings tab has the box.)
		startLabel:Hide()
		startSwitch:Hide()
		startHit:Hide()
		fading:Hide() -- (the link to the fading settings: hidden too, the user)
		startSwitch.searchSkip, startLabel.searchSkip, fading.searchSkip, startHit.searchSkip = true, true, true, true

		local shownCine, shownOn, shownStart
		function PaintCine(force)
			local db = ns.GetDB()
			if not db then return end
			local lit, on, start = ns.lastCinematic and true or false, ns.IsCineModeOn() and true or false,
				db.fadeUI and true or false
			if not force and lit == shownCine and on == shownOn and start == shownStart then return end
			shownCine, shownOn, shownStart = lit, on, start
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

		-- The list's scroll: the wheel and the thumb move it a whole row at a time.
		local function MakeList(tile)
			local list = CreateFrame("ScrollFrame", nil, tile)
			list:SetPoint("TOPLEFT", tile, "TOPLEFT", 0, -HEAD_H)
			list:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -10, FOOT_H) -- (TILE_H: seven rows between)
			local child = CreateFrame("Frame", nil, list)
			child:SetSize(1, 1)
			list:SetScrollChild(child)
			local track = tile:CreateTexture(nil, "ARTWORK")
			track:SetColorTexture(1, 1, 1, 0.06)
			track:SetWidth(4)
			track:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -2, -HEAD_H)
			track:SetHeight(LIST_ROWS * ROW_H)
			local thumb = CreateFrame("Button", nil, tile)
			thumb:SetWidth(8)
			local fill = thumb:CreateTexture(nil, "OVERLAY")
			fill:SetPoint("TOPLEFT", 2, 0)
			fill:SetPoint("BOTTOMRIGHT", -2, 0)
			fill:SetColorTexture(0.75, 0.62, 0.25, 0.9)
			local function Thumb()
				local range = list:GetVerticalScrollRange() or 0
				if range <= 0 then thumb:Hide() track:Hide() return end
				local height = LIST_ROWS * ROW_H
				local size = math.max(18, height * height / (range + height))
				thumb:SetHeight(size)
				thumb:ClearAllPoints()
				thumb:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -0, -HEAD_H - (list:GetVerticalScroll() / range) * (height - size))
				thumb:Show()
				track:Show()
			end
			local snapping
			list:SetScript("OnVerticalScroll", function(self, offset)
				local snapped = math.floor(offset / ROW_H + 0.5) * ROW_H
				if snapped ~= offset and not snapping then
					snapping = true
					self:SetVerticalScroll(snapped)
					snapping = nil
				end
				Thumb()
			end)
			list:SetScript("OnScrollRangeChanged", Thumb)
			list:EnableMouseWheel(true)
			list:SetScript("OnMouseWheel", function(self, delta)
				local range = self:GetVerticalScrollRange() or 0
				local want = math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * ROW_H))
				self:SetVerticalScroll(want)
			end)
			-- (The thumb dragged: the pointer's height maps to the scroll, only while held.)
			thumb:SetScript("OnMouseDown", function(self)
				local _, y = GetCursorPosition()
				self.fromY, self.fromScroll = y, list:GetVerticalScroll() or 0
				self:SetScript("OnUpdate", function(button)
					local range = list:GetVerticalScrollRange() or 0
					local height = LIST_ROWS * ROW_H
					local travel = height - button:GetHeight()
					if range <= 0 or travel <= 0 then return end
					local _, now = GetCursorPosition()
					local moved = (button.fromY - now) / (button:GetEffectiveScale() or 1)
					list:SetVerticalScroll(math.max(0, math.min(range, button.fromScroll + moved / travel * range)))
				end)
			end)
			thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
			thumb:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
			tile.list, tile.child, tile.thumb = list, child, thumb
		end

		local function MakeTile(def)
			local states, pages = States(def.hub)
			local general = states[def.general]
			local rows = {}
			for _, page in ipairs(pages) do
				if page.name ~= def.general and page.hasSwitch and not page.dev then
					rows[#rows + 1] = { name = page.name, section = page.section }
				end
			end
			if not general and #rows == 0 then return nil end
			local tile = CreateFrame("Frame", nil, content)
			tile.def, tile.rows = def, rows
			tile.searchSkip = true
			tile:SetHeight(TILE_H)
			-- (The heading is a link to the hub: gold, white pointed at.)
			local open = CreateFrame("Button", nil, tile)
			open.text = open:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			open.text:SetPoint("LEFT")
			open.text:SetText(L[def.label])
			open:SetSize(math.ceil(open.text:GetStringWidth()) + 6, 22)
			open:SetPoint("TOPLEFT", tile, "TOPLEFT", 2, -2)
			open:SetScript("OnClick", function() ns.OpenOptions(def.hub) end)
			open:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
			open:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
			tile.open = open
			if general and general.hasSwitch then
				tile.general = MakeToggle(tile, function(want) Pick(tile.generalState, want) end)
				tile.general:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -2, -2)
				tile.general.tip = function() return InertLine(tile.generalState) end
			end
			Divider(tile, 0, 0, -HEAD_H + 2)
			MakeList(tile)
			-- A heading over each area of the hub (its bands, as the left list has
			-- them: Combat, Nameplates, Info...), its rows tabbed in under it.
			local heads, area = {}, nil
			for _, row in ipairs(rows) do
				local section = row.section
				if section and (not area or area.section ~= section) then
					area = { section = section, label = ns.BandLabel and ns.BandLabel(section) or L[section] }
					area.frame = CreateFrame("Frame", nil, tile.child)
					area.frame:SetHeight(ROW_H)
					area.text = area.frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					area.text:SetPoint("LEFT", 2, -2)
					area.text:SetText(area.label)
					heads[#heads + 1] = area
				elseif not section then
					area = nil
				end
				row.head = area
			end
			tile.heads = heads
			for _, row in ipairs(rows) do
				local frame = CreateFrame("Frame", nil, tile.child)
				frame:SetHeight(ROW_H)
				local hover = frame:CreateTexture(nil, "HIGHLIGHT")
				hover:SetAllPoints()
				hover:SetColorTexture(1, 1, 1, 0.05)
				-- (The icon and name on the row, not on its button: a button's text wider
				-- than the button reads as cut to the layout check.)
				row.icon = frame:CreateTexture(nil, "ARTWORK")
				row.icon:SetSize(18, 18)
				row.icon:SetPoint("LEFT", row.head and 14 or 2, 0)
				row.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
				row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
				row.text:SetJustifyH("LEFT")
				row.text:SetHeight(ROW_H) -- (a long name in another language wraps to a second line)
				row.text:SetMaxLines(2)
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
				row.segment = MakeToggle(frame, function(want) Pick(row.state, want) end)
				row.segment:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
				row.segment.tip = function() return InertLine(row.state) end
				goes:SetPoint("RIGHT", row.segment, "LEFT", -6, 0)
				row.text:SetPoint("RIGHT", goes, "RIGHT", -2, 0)
			end
			return tile
		end

		-- The rows that show, one under the other in the list: made again only
		-- when a row came or went (layoutDirty), not on every paint.
		local function Stack(tile, width)
			for _, head in ipairs(tile.heads) do head.placed = false end
			local at = 0
			for _, row in ipairs(tile.rows) do
				if row.frame:IsShown() then
					local head = row.head
					if head and not head.placed then
						head.placed = true
						head.frame:ClearAllPoints()
						head.frame:SetPoint("TOPLEFT", tile.child, "TOPLEFT", 0, -at * ROW_H)
						head.frame:SetWidth(width)
						at = at + 1
					end
					row.frame:ClearAllPoints()
					row.frame:SetPoint("TOPLEFT", tile.child, "TOPLEFT", 0, -at * ROW_H)
					row.frame:SetWidth(width)
					at = at + 1
				end
			end
			for _, head in ipairs(tile.heads) do head.frame:SetShown(head.placed) end
			tile.shownRows = at
			tile.child:SetSize(width, math.max(1, at * ROW_H))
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
				for _, row in ipairs(tile.rows) do
					local state = states[row.name]
					row.state = state
					local shown = state ~= nil
					if row.frame:IsShown() ~= shown then
						row.frame:SetShown(shown)
						layoutDirty = true
					end
					if state then
						row.text:SetText(state.label or row.name)
						if state.icon then row.icon:SetTexture(state.icon) end
						row.icon:SetDesaturated(not state.on)
						row.icon:SetAlpha(state.on and 1 or 0.6)
						row.text:SetAlpha(state.on and not state.held and 1 or 0.6)
						row.segment.Paint(state.on and not state.held, InertLine(state) ~= nil)
					end
				end
			end
			if layoutDirty then Layout() end
		end

		for _, def in ipairs(TILES) do
			local tile = MakeTile(def)
			if tile then tiles[#tiles + 1] = tile end
		end
		canvas.overviewTiles, canvas.overviewCard = tiles, card -- (the tests')
		canvas.overviewCine = { switch = cineSwitch, start = startSwitch, fading = fading }
		canvas.overviewPaint = function() Repaint() PaintCine(true) end -- (the tests': a stand-in's Show runs no OnShow)

		-- Two columns of sections of one size when the page is wide (all on one
		-- screen under the CineMode card), one column when it is narrow. Again
		-- as the page's width changes or a row comes or goes.
		function Layout()
			layoutDirty = false
			local width = content:GetWidth()
			if not width or width < 300 then width = 640 end
			local inner = width
			card:SetWidth(inner)
			local columns = inner >= WIDE_FROM and 2 or 1
			local colW = columns == 2 and math.floor((inner - GAP) / 2) or inner
			for i, tile in ipairs(tiles) do
				local col, line = (i - 1) % columns, math.floor((i - 1) / columns)
				tile:SetWidth(colW)
				tile:ClearAllPoints()
				tile:SetPoint("TOPLEFT", content, "TOPLEFT", col * (colW + GAP), -line * (TILE_H + GAP))
				Stack(tile, colW - 14)
			end
			content:SetHeight(math.ceil(#tiles / columns) * (TILE_H + GAP))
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

		-- (No tick: the CineMode card is hidden, the page's own status block above shows it.)
		canvas.Refresh = function() Repaint() Layout() PaintCine(true) end
		canvas:HookScript("OnShow", (function()
			Repaint()
			Layout()
			PaintCine(true)
		end))
	end
	MakeBody()
	return content
end
