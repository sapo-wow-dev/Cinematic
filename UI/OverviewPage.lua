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
	{ hub = "Camera", label = "Cameras", general = "Cameras", about = "How the camera moves and frames you.",
		holdBand = "Cameras" },
	{ hub = "Atmosphere", label = "Atmosphere", general = "Effects", about = "Color, weather, sound and screen effects." },
	{ hub = "Visions", label = "Visions", general = "Visions General", about = "Screen cues for what happens to you." },
}
ns.OVERVIEW_TILES = TILES -- (the tests')
-- Atmosphere's Tint section (2026-12-18, the user: the tint's pages under one Tint): its first page, the
-- tint's own switch and Show in, is the section's line (labelled Tint, no heading over it), and Zones and
-- Color tint are indented under it.
local LEAD_ROW = { page = "Tint", band = "Tint", label = "Tint" }
ns.OVERVIEW_LEAD = LEAD_ROW -- (the tests')

-- The demo eye (2026-12-18, the user: "could we add the demo eyes to our menu", the
-- eye before the icon, as the welcome window's; plan Tools/overview-eyes-plan.md): a row
-- whose page has a demo (ShowMe.lua's DEMOS key) has the eye, which plays it on the real
-- screen with the Settings window faded and a Stop notice at the top (UI/DemoEye.lua).
-- By the row's page name. A row with none keeps the eye's place empty, so the names line
-- up. Only a demo this client has (ns.ShowMeAvailable) gets its eye. The Screen Effects
-- row's is the vignette's. (A page of a hub that isn't on a card: none.)
local DEMO_OF = {
	["HUD:units"] = "mouseoverUnits", ["HUD:bars"] = "mouseover", ["HUD:cdm"] = "cooldowns",
	["HUD:prd"] = "mouseoverPrd", ["HUD:party"] = "mouseoverParty", ["Gamepad"] = "mouseoverGamepad", ["HUD:buffs"] = "mouseoverBuffs", ["Nameplates"] = "plates", ["Combat Text Style"] = "combatText",
	["Shoulder Cam"] = "shoulder", ["Cameras"] = "camera", ["Camera/Cameras"] = "camera", -- (Auto Cams' band switch row, by the band's id: the welcome window's Auto Cams demo)
	["Tint"] = "tint", ["Letterbox"] = "bars", ["Screen Effects"] = "screenEffects", ["Audio"] = "audio",
	["Heal Vision"] = "heal", ["Damage Vision"] = "damage", ["Vitals Vision"] = "vitals", ["Roll Vision"] = "roll",
	["Duel Vision"] = "duel", ["Death Vision"] = "deathVision", ["Teleport Vision"] = "tele", ["Emote Vision"] = "emote",
	["Card Vision"] = "cards",
}
ns.OVERVIEW_DEMOS = DEMO_OF -- (the tests')
local EYE_SIZE = 18 -- (the demo eye's size: the row icon's, which it replaces while the mouse is on the row)
ns.OVERVIEW_EYE = { size = EYE_SIZE } -- (the tests')

-- The frame the demo fades while it plays: the Settings window (the row's top-level
-- parent), as the welcome window fades itself.
local function TopOf(frame)
	local top = frame
	while top:GetParent() and top:GetParent() ~= UIParent do top = top:GetParent() end
	return top
end

-- An eye's tooltip: the demo's name and line, then why it can't play or what a click does.
local function EyeTip(eye)
	eye:Update() -- (a fight begun, a setting changed since the paint)
	local label, line = ns.DemoInfo(eye.demo)
	GameTooltip:SetOwner(eye, "ANCHOR_RIGHT")
	GameTooltip:SetText(label or eye.demo, 1, 0.82, 0)
	if line then GameTooltip:AddLine(line, 1, 1, 1, true) end
	if eye.blocked then
		GameTooltip:AddLine(eye.blocked, 1, 0.25, 0.25, true)
	else
		GameTooltip:AddLine(eye.running and L["Click to stop it."] or L["Click to see it."], 0.56, 0.72, 0.35, true)
	end
	GameTooltip:Show()
end

-- The page sits on the Unit frames panel's look (2026-12-17, the user's screenshot of it):
-- 0.12/0.12/0.13 at 90% and a gray line, the cards inset PANEL_X, PANEL_Y inside it.
local PANEL_X, PANEL_Y = 10, 8
local function MakePanel(frame)
	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.12, 0.12, 0.13, 0.9)
	local function Line(a, b, w, h)
		local line = frame:CreateTexture(nil, "BORDER")
		line:SetColorTexture(0.42, 0.42, 0.42, 1)
		if line.SetSnapToPixelGrid then line:SetSnapToPixelGrid(false) end
		if line.SetTexelSnappingBias then line:SetTexelSnappingBias(0) end
		line:SetPoint(a, frame, a)
		line:SetPoint(b, frame, b)
		if w then line:SetWidth(w) end
		if h then line:SetHeight(h) end
	end
	Line("TOPLEFT", "BOTTOMLEFT", 1)
	Line("TOPRIGHT", "BOTTOMRIGHT", 1)
	Line("TOPLEFT", "TOPRIGHT", nil, 1)
	Line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
	frame.panelFill = bg
end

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

-- The rounded dropdown (2026-12-17, B86, the user: "make it nicer. rounded"): on a
-- row whose page can work outside CineMode (ns.OutsideTicksOf), in place of
-- the pill: Off, CineMode or Always, as the hub cards had them (the same
-- writes: ns.OutsideApply). Its look is the switches' pill art cut in three
-- (both ends a half disc, the middle stretched: the art is 2:1), colored by
-- the pick: grey Off, green CineMode, blue Always. One menu for the whole
-- page, made at the first click (not at login), shown under the button
-- clicked and closed by a pick, a click elsewhere or the page hiding.
local DROP_W, DROP_H = 96, 20
local DROP_LOOK = { -- (edge, fill, text) by pick: Off and CineMode are the pill switch's own colors
	{ { 0.35, 0.35, 0.37 }, { 0.07, 0.07, 0.08 }, { 0.62, 0.62, 0.64 } },
	{ { 0.42, 0.78, 0.48 }, { 0.23, 0.56, 0.29 }, { 0.92, 0.97, 0.92 } },
	{ { 0.5, 0.74, 0.95 }, { 0.2, 0.42, 0.68 }, { 0.93, 0.96, 1 } },
	{ { 0.8, 0.66, 0.36 }, { 0.44, 0.35, 0.16 }, { 1, 0.95, 0.82 } }, -- (Mixed: some CineMode, some Always)
}
local SHAPES
local function PillArt(name)
	SHAPES = SHAPES or (ns.HELP_DISC:gsub("HelpDisc$", "Themes\\Shapes\\Switch"))
	return SHAPES .. name
end
-- One pill layer of a given art ("Pill" the edge, "Track" the fill) in three
-- textures: the left end, the right end, the bar between.
local function PillLayer(button, layer, art, inset)
	local cap = DROP_H / 2 - inset
	local parts = {}
	for i = 1, 3 do
		local t = button:CreateTexture(nil, layer)
		t:SetTexture(PillArt(art))
		if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
		if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
		parts[i] = t
	end
	parts[1]:SetTexCoord(0, 0.25, 0, 1)
	parts[1]:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
	parts[1]:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", inset, inset)
	parts[1]:SetWidth(cap)
	parts[3]:SetTexCoord(0.75, 1, 0, 1)
	parts[3]:SetPoint("TOPRIGHT", button, "TOPRIGHT", -inset, -inset)
	parts[3]:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
	parts[3]:SetWidth(cap)
	parts[2]:SetTexCoord(0.45, 0.55, 0, 1)
	parts[2]:SetPoint("TOPLEFT", parts[1], "TOPRIGHT")
	parts[2]:SetPoint("BOTTOMRIGHT", parts[3], "BOTTOMLEFT")
	function parts.Color(r, g, b, a)
		for i = 1, 3 do parts[i]:SetVertexColor(r, g, b, a or 1) end
	end
	return parts
end

local function MakeDrop(parent, onClick)
	local drop = CreateFrame("Button", nil, parent)
	drop:SetSize(DROP_W, DROP_H)
	drop.edge = PillLayer(drop, "BACKGROUND", "Pill", 0)
	drop.fill = PillLayer(drop, "BORDER", "Track", 0)
	drop.glow = PillLayer(drop, "HIGHLIGHT", "Track", 0)
	drop.glow.Color(1, 1, 1, 0.1)
	drop.label = drop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	drop.label:SetPoint("LEFT", drop, "LEFT", 11, 0)
	drop.caret = drop:CreateTexture(nil, "OVERLAY")
	drop.caret:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	drop.caret:SetDesaturated(true) -- (the art is gold: grey it, so the pick's color is the one shown)
	drop.caret:SetSize(11, 11)
	drop.caret:SetPoint("RIGHT", drop, "RIGHT", -8, -1)
	drop:SetScript("OnClick", onClick)
	-- Painted: the pick (1 Off, 2 CineMode, 3 Always, 4 Mixed) and the words on it.
	function drop.Paint(pick, text, dim)
		local look = DROP_LOOK[pick] or DROP_LOOK[2]
		drop.pick = pick
		drop.edge.Color(look[1][1], look[1][2], look[1][3])
		drop.fill.Color(look[2][1], look[2][2], look[2][3])
		drop.label:SetText(text)
		drop.label:SetTextColor(look[3][1], look[3][2], look[3][3])
		drop.caret:SetVertexColor(look[3][1], look[3][2], look[3][3])
		drop:SetAlpha(dim and 0.4 or 1)
	end
	return drop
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
	MakePanel(content)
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
			-- (A band's own switch is a row too: Camera's Auto Cams, by the band's id: Options.lua's BAND_SWITCH.)
			for id, def in pairs(ns.BAND_SWITCH or {}) do
				if def.hub == hub then
					local state = ns.BandSwitchState(id)
					if state then pages[#pages + 1] = state end
				end
			end
			for _, page in ipairs(pages) do scratch[page.name] = page end
			return scratch, pages
		end

		local function Pick(state, want)
			if not state or InertLine(state) then return end
			if (state.on and true or false) ~= want then
				if ns.BAND_SWITCH and ns.BAND_SWITCH[state.name] then ns.FlipBandSwitch(state.name) else ns.FlipPageSwitch(state.name) end
			end
			Repaint()
			PaintCine()
		end

		-- The dropdown's menu: made at the first click, one for the page. Its
		-- choices are the page's Off, CineMode and Always (a page held to
		-- CineMode in the nameplates' way, ticks.cineOnly: just Off and
		-- CineMode); one the page can't take now is dim and does nothing.
		local menu
		local CHOICE_TIPS = {
			L["This page does nothing."], L["Works only while CineMode is on."], L["Works while CineMode is off too."],
		}
		local function CloseMenu()
			if menu then menu:Hide() menu.catch:Hide() end
		end
		local function MakeMenu()
			menu = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
			menu:SetFrameStrata("FULLSCREEN_DIALOG")
			menu:SetSize(DROP_W + 12, 3 * 22 + 8)
			menu:EnableMouse(true)
			menu:Hide()
			if menu.SetBackdrop then
				menu:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
					edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
					insets = { left = 3, right = 3, top = 3, bottom = 3 } })
				menu:SetBackdropColor(0.07, 0.07, 0.08, 1)
				menu:SetBackdropBorderColor(0.54, 0.45, 0.2, 1)
			end
			menu.catch = CreateFrame("Button", nil, UIParent)
			menu.catch:SetFrameStrata("FULLSCREEN_DIALOG")
			menu.catch:SetFrameLevel(1)
			menu.catch:SetAllPoints(UIParent)
			menu.catch:Hide()
			menu.catch:SetScript("OnClick", CloseMenu)
			menu:SetFrameLevel(5)
			menu.items = {}
			for i = 1, 3 do
				local item = CreateFrame("Button", nil, menu)
				item:SetSize(DROP_W, 22)
				item:SetPoint("TOP", menu, "TOP", 0, -4 - (i - 1) * 22)
				local hover = PillLayer(item, "HIGHLIGHT", "Track", 0)
				hover.Color(1, 1, 1, 0.1)
				local mark = PillLayer(item, "BACKGROUND", "Track", 0)
				mark.Color(0, 0, 0, 0)
				item.mark = mark
				item.label = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				item.label:SetPoint("LEFT", item, "LEFT", 11, 0)
				item:SetScript("OnClick", function(self)
					local row = menu.row
					CloseMenu()
					if row and ns.OutsideApply(row.state, row.ticks, self.index) then
						Repaint()
						PaintCine()
					end
				end)
				item:SetScript("OnEnter", function(self)
					local row = menu.row
					if not row then return end
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText(self.label:GetText() or "", 1, 0.82, 0)
					GameTooltip:AddLine(row.ticks and row.ticks.cineOnly and not row.ticks.plain and self.index == 2
						and L["Works while CineMode is on, and outside it while friendly nameplates show."]
						or CHOICE_TIPS[self.index], 1, 1, 1, true)
					local why = ns.OutsideInertLine(row.state, row.ticks, self.index)
					if why then GameTooltip:AddLine(why, 1, 0.25, 0.25, true) end
					GameTooltip:Show()
				end)
				item:SetScript("OnLeave", function() GameTooltip:Hide() end)
				item.index = i
				menu.items[i] = item
			end
			menu:SetScript("OnHide", function() GameTooltip:Hide() end)
			content:HookScript("OnHide", CloseMenu)
		end
		local WORDS = { L["Off"], L["CineMode"], L["Always"], L["Mixed"] }
		local function OpenMenu(row)
			if menu and menu:IsShown() and menu.row == row then CloseMenu() return end
			if not menu then MakeMenu() end
			local state, ticks = row.state, row.ticks
			if not state then return end
			menu.row = row
			local last = ticks and not ticks.cineOnly and 3 or 2
			local first = state.fixed and not state.held and 2 or 1 -- (a page on its hub's switch: no Off)
			local pick = ns.OutsidePicked(state, ticks)
			local at = 0
			for i, item in ipairs(menu.items) do
				if i < first or i > last then
					item:Hide()
				else
					item:Show()
					item:ClearAllPoints()
					item:SetPoint("TOP", menu, "TOP", 0, -4 - at * 22)
					at = at + 1
					item.label:SetText(WORDS[i])
					local look = DROP_LOOK[i]
					item.label:SetTextColor(look[3][1], look[3][2], look[3][3])
					if i == pick then
						item.mark.Color(look[2][1], look[2][2], look[2][3], 0.55)
					else
						item.mark.Color(0, 0, 0, 0)
					end
					item:SetAlpha(ns.OutsideInertLine(state, ticks, i) and 0.4 or 1)
				end
			end
			menu:SetHeight(at * 22 + 8)
			menu:SetScale(row.drop:GetEffectiveScale() / UIParent:GetEffectiveScale())
			menu:ClearAllPoints()
			menu:SetPoint("TOPRIGHT", row.drop, "BOTTOMRIGHT", 0, -2)
			menu.catch:Show()
			menu:Show()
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
			-- (holdBand, Camera: the hub's General page is Enable Cameras, the switch in the heading with the
			-- Off / CineMode / Always dropdown (2026-12-18, the user: one switch for all cameras, in or out of
			-- CineMode). The band's pages (Scenes, Triggers, Scripts) have no row: the switch holds them, and
			-- Shoulder and Skyriding Cam; each keeps its own switch on its page.)
			for _, page in ipairs(pages) do
				if page.name ~= def.general and page.hasSwitch and not page.dev
					and not (def.holdBand and general and general.hasSwitch and page.section == def.holdBand
					and not (ns.BAND_SWITCH and ns.BAND_SWITCH[page.name])) then
					if page.name == LEAD_ROW.page and page.section == LEAD_ROW.band then
						-- (The Tint section's own line: no heading, the tint's Show in dropdown on it,
						-- its other pages indented under it.)
						rows[#rows + 1] = { name = page.name, label = L[LEAD_ROW.label], lead = true }
						-- (And the same page again as Time of day, indented with the others: its pill is the
						-- same switch as the Tint line's Off, no dropdown, no demo eye. 2026-12-18, the user:
						-- "where is time of day?")
						rows[#rows + 1] = { name = page.name, section = LEAD_ROW.band, label = L["Time of day"], twin = true }
					else
						rows[#rows + 1] = { name = page.name, section = page.section }
					end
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
				tile.general:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -18, -5) -- (right edge as the rows' controls; 16 high: centered on the 22-high heading, as the dropdown is)
				tile.general.tip = function() return InertLine(tile.generalState) end
				-- (Its dropdown as a row's, when its page has the choice: Atmosphere's General
				-- page is Effects, the vignette's and weather's Allow outside CineMode.)
				tile.generalRow = { name = def.general, frame = tile, segment = tile.general }
			end
			Divider(tile, 0, 0, -HEAD_H + 2)
			MakeList(tile)
			-- A heading over each area of the hub (its bands, as the left list has
			-- them: Combat, Nameplates, Info...), its rows tabbed in under it.
			local heads, area = {}, nil
			for _, row in ipairs(rows) do
				local section = row.section
				if section and (not area or area.section ~= section) then
					area = { section = section, label = ns.BandLabel and ns.BandLabel(section) or L[section],
						noHead = section == LEAD_ROW.band }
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
			local tabbed = false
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
				-- (The demo eye takes the icon's place while the mouse is on the row.)
				-- (A row of no section after a heading, as Quick Cams and Controls: in line with the rows over it.)
				tabbed = tabbed or row.head ~= nil
				local base = tabbed and not row.lead and 14 or 2
				row.icon:SetPoint("LEFT", base, 0)
				row.indent = base -- (the tests')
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
				-- (The demo eye, made after the name's button so it takes the mouse over it; its
				-- look round and its tip when the mouse comes on the row anywhere.)
				local demo = not row.twin and DEMO_OF[row.name] or nil
				if demo and ns.MakeDemoEye and ns.ShowMeAvailable and ns.ShowMeAvailable(demo) then
					local eye = ns.MakeDemoEye(frame, demo, { size = EYE_SIZE, notice = true,
						fade = function() return TopOf(frame) end })
					eye:SetPoint("CENTER", row.icon, "CENTER")
					-- (Above the name's button: both were made at the same level, MEDIUM/13, on every row (q712b), and
					-- the name's button took the click, so the eye could be seen but not clicked.)
					eye:SetFrameLevel(goes:GetFrameLevel() + 2)
						eye:Hide()
						-- (The eye or the icon: the eye while the mouse is on the row or its demo plays.
						-- The mouse going from the name's button onto the eye leaves the button: each
						-- asks whether the mouse is still on the other, so nothing flickers; no timer.)
						row.Sync = function()
							eye:Update()
							local show = eye.running or eye:IsMouseOver() or goes:IsMouseOver()
							eye:SetShown(show and true or false)
							row.icon:SetShown(not show)
							if show then eye:Update() end
						end
					eye.RowEnter = function() eye:LookRound() EyeTip(eye) end
					eye.RowLeave = function()
							if GameTooltip:IsOwned(eye) then GameTooltip:Hide() end
							row.Sync()
						end
					goes:HookScript("OnEnter", function()
							eye:Show()
							row.icon:Hide()
							eye:Update()
							eye:LookRound()
						end)
						goes:HookScript("OnLeave", function() row.Sync() end)
					row.eye = eye
				end
				row.segment = MakeToggle(frame, function(want) Pick(row.state, want) end)
				row.segment:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
				row.segment.tip = function() return InertLine(row.state) end
				goes:SetPoint("RIGHT", row.segment, "LEFT", -6, 0)
				row.text:SetPoint("RIGHT", goes, "RIGHT", -2, 0)
				row.dropOn = false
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
						if not head.noHead then
							head.frame:ClearAllPoints()
							head.frame:SetPoint("TOPLEFT", tile.child, "TOPLEFT", 0, -at * ROW_H)
							head.frame:SetWidth(width)
							at = at + 1
						end
					end
					row.frame:ClearAllPoints()
					row.frame:SetPoint("TOPLEFT", tile.child, "TOPLEFT", 0, -at * ROW_H)
					row.frame:SetWidth(width)
					at = at + 1
				end
			end
			for _, head in ipairs(tile.heads) do head.frame:SetShown(head.placed and not head.noHead) end
			tile.shownRows = at
			tile.child:SetSize(width, math.max(1, at * ROW_H))
		end

		-- A row whose page can work outside CineMode shows the dropdown, not
		-- the pill (made the first time one is wanted, the pill hidden then);
		-- the pill is painted all the same, the tests' read of it.
		-- Pages that keep the plain on/off pill here although they have the outside-CineMode
		-- choice (2026-12-18, the user: Nameplates "having a CineMode dropdown doesn't make
		-- sense, needs to just be on off"); the choice stays on the page itself.
		-- (Atmosphere, 2026-12-18, the user: the header's dropdown is the only Always there, its ticks all five
		-- of the hub's (Options.lua OUTSIDE.Effects); Tint, Letterbox and Audio are plain pills here and keep
		-- their own Show in on their pages.)
		-- (Visions, 2026-12-18, the user: "plain pills", the header's dropdown the one Always there, its ticks
		-- all ten of the hub's; each Vision keeps its own Show in on its page.)
		local PLAIN_PILL = { Nameplates = true, Tint = true, Letterbox = true, Audio = true,
			["Heal Vision"] = true, ["Damage Vision"] = true, ["Vitals Vision"] = true, ["Quest Vision"] = true,
			["Roll Vision"] = true, ["Teleport Vision"] = true, ["Duel Vision"] = true, ["Emote Vision"] = true,
			["Card Vision"] = true, ["Death Vision"] = true, ["Range Vision"] = true, ["Craft Vision"] = true,
			-- (Camera, 2026-12-18, the user: only the heading has Off / CineMode / Always, the rows plain pills;
			-- Shoulder and Skyriding Cam keep their own outside-CineMode tick on their pages.)
			["Shoulder Cam"] = true, ["Skyriding Cam"] = true }
		-- (Interface, 2026-12-18, the user: its heading is the dropdown like the others but only Off and
		-- CineMode, no Always: Always would show every part through CineMode. No ticks to write: a pick is
		-- the General switch alone. One shared table, nothing made per paint.)
		local INTERFACE_TICKS = { cineOnly = true, plain = true }
		local function TicksFor(name)
			if name == "HUD:hud" then return INTERFACE_TICKS end
			if PLAIN_PILL[name] or not ns.OutsideTicksOf then return nil end
			return ns.OutsideTicksOf(name)
		end
		ns.OverviewTicksOf = TicksFor -- (the tests')
		local function RowMode(row, ticks)
			row.ticks = ticks
			local want = ticks ~= nil
			if want and not row.drop then
				row.drop = MakeDrop(row.frame, function() OpenMenu(row) end)
				if row.goes then
					row.drop:SetPoint("RIGHT", row.frame, "RIGHT", -4, 0)
				else
					row.drop:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -18, -3) -- (right edge as the rows' controls; 20 high: centered on the heading, as the pill is)
				end
				row.drop.searchSkip = true
				-- (Mixed: which are which, pointed at.)
				row.drop:SetScript("OnEnter", function(self)
					if self.pick ~= 4 or not row.ticks then return end
					local cine, always = ns.OutsideMixedNames(row.ticks)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText(L["Mixed"], 1, 0.82, 0)
					GameTooltip:AddLine(L["CineMode"] .. ": " .. cine, 1, 1, 1, true)
					GameTooltip:AddLine(L["Always"] .. ": " .. always, 1, 1, 1, true)
					GameTooltip:Show()
				end)
				row.drop:SetScript("OnLeave", function() GameTooltip:Hide() end)
			end
			if row.dropOn == want then return end
			row.dropOn = want
			row.segment:SetShown(not want)
			if row.drop then row.drop:SetShown(want) end
			if row.goes then -- (a tile's heading has no row to open the page from)
				local at = want and row.drop or row.segment
				row.goes:ClearAllPoints()
				row.goes:SetPoint("TOPLEFT")
				row.goes:SetPoint("BOTTOM")
				row.goes:SetPoint("RIGHT", at, "LEFT", -6, 0)
			end
		end

		function Repaint()
			if not ns.GetDB() then return end
			for _, tile in ipairs(tiles) do
				local states = States(tile.def.hub)
				local general = states[tile.def.general]
				tile.generalState = general
				if tile.general and general then
					tile.general.Paint(general.on and not general.held, InertLine(general) ~= nil)
					local gRow = tile.generalRow
					gRow.state = general
					local gTicks = TicksFor(gRow.name)
					RowMode(gRow, gTicks)
					if gTicks then
						local pick = ns.OutsidePicked(general, gTicks)
						gRow.drop.Paint(pick, WORDS[pick], InertLine(general) ~= nil)
					end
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
						row.text:SetText(row.label or state.label or row.name)
						if state.icon then row.icon:SetTexture(state.icon) end
						row.icon:SetDesaturated(not state.on)
						row.icon:SetAlpha(state.on and 1 or 0.6)
						row.text:SetAlpha(state.on and not state.held and 1 or 0.6)
						row.segment.Paint(state.on and not state.held, InertLine(state) ~= nil)
						if row.Sync then row.Sync() end
						local ticks = state.hasSwitch ~= false and not row.twin and TicksFor(row.name) or nil
						RowMode(row, ticks)
						if ticks then
							local pick = ns.OutsidePicked(state, ticks)
							-- (A page the hub's switch holds: dim, as its pill is.)
							row.drop.Paint(pick, WORDS[pick], InertLine(state) ~= nil)
						end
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
		canvas.overviewMenu = function() return menu end -- (the dropdown's menu, once made: the tests')
		canvas.overviewCine = { switch = cineSwitch, start = startSwitch, fading = fading }
		canvas.overviewPaint = function() Repaint() PaintCine(true) end -- (the tests': a stand-in's Show runs no OnShow)

		-- Two columns of sections of one size when the page is wide (all on one
		-- screen under the CineMode card), one column when it is narrow. Again
		-- as the page's width changes or a row comes or goes.
		function Layout()
			layoutDirty = false
			local width = content:GetWidth()
			if not width or width < 300 then width = 640 end
			local inner = width - 2 * PANEL_X
			card:SetWidth(inner)
			local columns = inner >= WIDE_FROM and 2 or 1
			local colW = columns == 2 and math.floor((inner - GAP) / 2) or inner
			for i, tile in ipairs(tiles) do
				local col, line = (i - 1) % columns, math.floor((i - 1) / columns)
				tile:SetWidth(colW)
				tile:ClearAllPoints()
				tile:SetPoint("TOPLEFT", content, "TOPLEFT", PANEL_X + col * (colW + GAP), -PANEL_Y - line * (TILE_H + GAP))
				Stack(tile, colW - 14)
			end
			content:SetHeight(math.ceil(#tiles / columns) * (TILE_H + GAP) - GAP + 2 * PANEL_Y)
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

		-- The eyes: painted as a demo starts or ends (ShowMe.lua's listeners), only while the
		-- page shows; the settings closing (or this tab leaving) ends a demo it started, whose
		-- window is faded (UI/DemoEye.lua).
		if ns.ShowMeListen then
			ns.ShowMeListen(function()
				if not canvas:IsVisible() then return end
				for _, tile in ipairs(tiles) do
					for _, row in ipairs(tile.rows) do
						if row.Sync and row.frame:IsShown() then row.Sync() end
					end
				end
			end)
		end
		content:HookScript("OnHide", function() if ns.DemoEyeStop then ns.DemoEyeStop() end end)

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
