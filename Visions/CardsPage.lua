-- The Cards page (Cards.lua's), in the Visions hub under one icon with two
-- folder tabs. Events: a row for each event, its tick and its Show in row
-- (GridRows.lua), as the frames pages' grids, and under each the style it
-- uses, with buttons to its own pages. Card Types: the styles the cards start
-- from, each changed for every card using it. An event's own pages, opened
-- from its row (no tabs on the page's: their own three, and a way back):
-- Settings, what's its alone (when it fires, its lines, its words); Style,
-- its look (the style it starts from, each setting following it until it's
-- given its own); Sounds.

local _, ns = ...
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

local NOTE_W = 440
-- The event an event's own pages show (the buttons under the Events tab's
-- rows and the links on other pages pick one), and the style the Card Types
-- tab shows.
local CARD = { now = "combatIn", style = "third" }

-- The page's tabs, picked 1 to 3. title: the page's, put under them.
local function CardTabs(content, title, picked)
	local panel = ns.PageTabs(content, {
		{ L["Events"], "Card Vision", L["Each event's card on or off, and where it shows."] },
		{ L["Card Types"], "Card Styles", L["The card types cards start from. A change to one applies to every card using it."] },
		{ L["Settings"], "Card General", L["Settings for every card."] },
		{ L["Gains"], "Card Gains", L["One small card for what you gain."] },
	}, picked)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -14)
end
ns.CardTabs = CardTabs -- (GainsCard.lua's tab)

-- An event's own pages' top: the page's two tabs, Events lit (it's under
-- it; a click goes back to it), the event's icon and name as the title, and
-- under them a row of smaller folder tabs, one for each of its three pages
-- (picked 1 to 3). Gives a frame to put the page under (kit.PageIntro's
-- under).
local PAGES = {
	{ "Settings", "Card Settings", "Settings for this card only: when it shows, its lines and its words." },
	{ "Style", "Card Style", "How this card looks, with a preview." },
	{ "Sounds", "Card Sounds", "What this card plays as it shows." },
}
local function CardTop(kit, content, title, picked)
	local panel = ns.PageTabs(content, {
		{ L["Events"], "Card Vision", L["Back to every card's row."], true },
		{ L["Card Types"], "Card Styles", L["The card types cards start from. A change to one applies to every card using it."] },
	}, 1)
	local icon = content:CreateTexture(nil, "ARTWORK")
	icon:SetSize(24, 24)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -10)
	title:ClearAllPoints()
	title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	local list = {}
	for i, page in ipairs(PAGES) do list[i] = { L[page[1]], L[page[3]] } end
	local sub, subTabs, ShowSub, subBase, subH = ns.FolderTabs(content, list, function(i)
		if i ~= picked then ns.ShowHubPage(PAGES[i][2]) end
	end)
	-- (Each tab a container for the event shown, 2026-11-17: its own switch
	-- per event, "tabOn:Card:<id>:<part>": off, no card, its card type's
	-- look, or no sound (Cards.lua's ns.CardPartOff); this page greyed with it.)
	local PARTS = { "settings", "style", "sounds" }
	local checks = {}
	local function PartKey(id, i) return ("tabOn:Card:%s:%s"):format(id, PARTS[i]) end
	local function PartSwitches(id)
		for i, tab in ipairs(subTabs) do
			local key = PartKey(id, i)
			if not checks[key] then
				local frame = CreateFrame("Frame", nil, content)
				frame:SetSize(1, 1)
				checks[key] = kit.PageSwitch(frame, key, L["Enable Page"], L["Turns this tab of the card on or off."], frame)
				ns.SetPageMaster({ key }, "cards")
				ns.DEFAULTS[key] = true -- (on to start; /cine debug sweep: not a leak)
				if ns.db and ns.db[key] == nil then ns.db[key] = true end
			end
			tab:SetFlip(key)
		end
		ns.SetPageGate(content, PartKey(id, picked))
	end
	subBase:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, -(44 + subH))
	sub:SetPoint("TOPLEFT", subBase, "TOPLEFT")
	sub:SetPoint("RIGHT", content, "RIGHT", -8, 0)
	sub:SetHeight(1) -- (just its top edge, a line under the tabs)
	ShowSub(picked)
	local under = CreateFrame("Frame", nil, content)
	under:SetSize(1, 1)
	under:SetPoint("TOPLEFT", subBase, "TOPLEFT", 8, -6)
	local holder = CreateFrame("Frame", nil, content)
	holder:SetSize(1, 1)
	holder:Hide()
	holder.pageSwitch = false
	holder.Refresh = function()
		local event = ns.CARD_BY_ID[CARD.now] or ns.CARD_EVENTS[1]
		icon:SetTexture(event.icon)
		title:SetText(L[event.name])
		PartSwitches(event.id)
	end
	kit.AddControl(holder)
	return under
end

-- For the pages its moments used to be on: a line saying where they are
-- now, and a button there (event: the Settings tab with that one picked).
-- A frame holding both, to anchor or stack.
function ns.CardsLink(content, text, event)
	local kit = ns.lowHealthKit
	local holder = CreateFrame("Frame", nil, content)
	holder:SetSize(420, 22)
	local label = kit.Label(holder, "GameFontHighlightSmall", text)
	label:SetPoint("LEFT", 2, 0)
	local button = ns.PanelButton(holder)
	button:SetSize(110, 22)
	button:SetText(L["Card Vision"])
	kit.Tooltip(button, L["Opens the Card Vision page."])
	button:SetScript("OnClick", function()
		if event then CARD.now = event end
		ns.OpenOptions(event and "Card Settings" or "Card Vision")
	end)
	button:SetPoint("LEFT", label, "RIGHT", 10, 0)
	return holder
end

-- Where a played card's parts are on its stage (from its bottom left), left
-- right bottom top; nil with none. Parts nearly the stage's size (a screen
-- edge pulse, a full-width bar) aren't counted: they'd hide how small it is.
local function CardBounds(stage)
	local sl, sb, ss = stage:GetLeft(), stage:GetBottom(), stage:GetEffectiveScale()
	if not (sl and sb and ss and ss > 0) then return end
	local W, H = stage:GetSize()
	local l, r, b, t
	local function Take(object, k)
		if not object:IsVisible() then return end
		local ol, orr, ob, ot = object:GetLeft(), object:GetRight(), object:GetBottom(), object:GetTop()
		if not (ol and orr and ob and ot) then return end
		ol, orr, ob, ot = ol * k - sl, orr * k - sl, ob * k - sb, ot * k - sb
		local w, h = orr - ol, ot - ob
		if w <= 0 or h <= 0 or w > W * 0.8 or h > H * 0.8 then return end
		l, r = math.min(l or ol, ol), math.max(r or orr, orr)
		b, t = math.min(b or ob, ob), math.max(t or ot, ot)
	end
	local function Walk(frame, depth)
		local k = frame:GetEffectiveScale() / ss
		for _, region in ipairs({ frame:GetRegions() }) do Take(region, k) end
		if depth < 4 then
			for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
		end
	end
	Walk(stage, 0)
	return l, r, b, t
end

-- The preview: the screen's shape (or a height given), the scene behind, a
-- card played on it, the event which() gives (nil: the Zone's, the zone
-- you're in), in the look lookOf() gives (nil: the event's). The General
-- page's screen too. Zoomed in on the card (2026-11-17: it's drawn the size
-- it is on your screen, a sliver in the preview): up to CARD_ZOOM times, till
-- it's half the preview's width or height, as near its middle as the stage
-- still covering the preview allows.
-- opts: { zoom, share } in place of those two; loop = true: the card plays
-- again after it's gone; zoomBy(): the card's size next to how it comes, so
-- the zoom fits the card as it comes and a bigger one shows bigger;
-- noCaption = true: no "Preview" in its corner.
local CARD_ZOOM, CARD_SHARE = 2, 0.5
function ns.MakeCardPreview(parent, width, fixedH, which, lookOf, opts)
	opts = opts or {}
	local maxZoom, share = opts.zoom or CARD_ZOOM, opts.share or CARD_SHARE
	local preview = CreateFrame("Frame", nil, parent)
	preview:SetSize(width, fixedH or 270)
	if preview.SetClipsChildren then preview:SetClipsChildren(true) end
	-- (The lens: the preview's window onto the stage, clipping it. The stage
	-- zoomed is the screen's size times the zoom, nearly all of it cut off;
	-- but a scroll frame's length counts what's cut off too (the Events tab's
	-- jumbotron scrolled 600 past its last row, and let go as it moved to the
	-- hub's corner, the length coming back with it, 2026-11-18). So on a
	-- scrolling page the lens is the scroll frame's, not in what it scrolls,
	-- laid over the preview, its level, alpha and showing kept to the
	-- preview's; elsewhere (held in the hub's corner, popped out) the
	-- preview's own.)
	local lens = CreateFrame("Frame", nil, preview)
	lens:SetAllPoints(preview)
	if lens.SetClipsChildren then lens:SetClipsChildren(true) end
	local stage = CreateFrame("Frame", nil, lens)
	stage:SetAllPoints()
	local function ScrollOf()
		local each = preview:GetParent()
		while each and each ~= UIParent do
			if each.GetObjectType and each:GetObjectType() == "ScrollFrame" then return each end
			each = each:GetParent()
		end
	end
	-- (A scroll frame cuts off only what it scrolls: the lens goes on a frame
	-- over its view that cuts off the rest, one for each scroll frame.)
	local function ViewClip(scroll)
		local clip = scroll.cardLensClip
		if not clip then
			clip = CreateFrame("Frame", nil, scroll)
			clip:SetAllPoints(scroll)
			if clip.SetClipsChildren then clip:SetClipsChildren(true) end
			clip.searchSkip = true
			scroll.cardLensClip = clip
		end
		return clip
	end
	-- (The screen's own buttons: its zoomSkip children (arrows, lock, pop out,
	-- zoom, Test), a jumbotron's (holder.prevArrow: GeneralStyle.lua) or the
	-- preview's own, listed on it once it has some, as they move off it.)
	local holder
	local function Buttons()
		holder = holder or (preview:GetParent().prevArrow and preview:GetParent() or preview)
		if not holder.lensButtons or #holder.lensButtons == 0 then
			holder.lensButtons = {}
			for _, child in ipairs({ holder:GetChildren() }) do
				if child.zoomSkip and child ~= preview then table.insert(holder.lensButtons, child) end
			end
		end
		return holder.lensButtons
	end
	local function Host()
		local scroll = ScrollOf()
		local host = scroll and ViewClip(scroll) or preview
		if lens:GetParent() ~= host then
			lens:SetParent(host)
			lens:ClearAllPoints()
			lens:SetAllPoints(preview)
		end
		if host ~= preview then
			-- (A clipping frame's children draw at its own level among its
			-- siblings, whatever theirs: the clip made at the scroll frame's
			-- level drew the card under the page, the preview's scene over it,
			-- 2026-11-18. So the clip is kept over the preview; it takes no
			-- clicks.)
			local over = preview:GetFrameLevel() + 2
			if host:GetFrameLevel() < over then host:SetFrameLevel(over) end
			if host:GetFrameStrata() ~= preview:GetFrameStrata() then host:SetFrameStrata(preview:GetFrameStrata()) end
			lens:SetFrameStrata(preview:GetFrameStrata())
			lens:SetFrameLevel(preview:GetFrameLevel() + 2)
			lens:SetAlpha(preview:GetEffectiveAlpha() / math.max(host:GetEffectiveAlpha(), 0.01))
			-- (The screen's own buttons (a jumbotron's arrows, lock, pop out and
			-- zoom: zoomSkip) kept over the card: what a scroll frame scrolls
			-- draws as one layer, under the clip, so raising them there did
			-- nothing. They go on the clip too while the lens is on it, over
			-- it, shown and faded with their screen.)
			local top = host:GetFrameLevel()
			local function Deepest(frame, depth)
				local level = frame:GetFrameLevel()
				if level > top then top = level end
				if depth < 4 then
					for _, child in ipairs({ frame:GetChildren() }) do Deepest(child, depth + 1) end
				end
			end
			Deepest(lens, 0)
			local buttons = Buttons()
			if #buttons > 0 then
				local carrier = holder.lensCarrier
				if not carrier then
					carrier = CreateFrame("Frame", nil, host)
					carrier:SetAllPoints(holder)
					holder.lensCarrier = carrier
				end
				if carrier:GetParent() ~= host then
					carrier:SetParent(host)
					carrier:ClearAllPoints()
					carrier:SetAllPoints(holder)
				end
				carrier:SetFrameStrata(preview:GetFrameStrata())
				if carrier:GetFrameLevel() <= top then carrier:SetFrameLevel(top + 1) end
				carrier:SetAlpha(holder:GetEffectiveAlpha() / math.max(host:GetEffectiveAlpha(), 0.01))
				carrier:SetShown(holder:IsVisible())
				for _, button in ipairs(buttons) do
					if button:GetParent() ~= carrier then button:SetParent(carrier) end
					if button:GetFrameLevel() <= carrier:GetFrameLevel() then button:SetFrameLevel(carrier:GetFrameLevel() + 5) end
				end
			end
		else
			lens:SetFrameLevel(preview:GetFrameLevel() + 2)
			lens:SetAlpha(1)
			-- (Its screen's buttons back on it, over the card.)
			for _, button in ipairs(Buttons()) do
				if button:GetParent() ~= holder then button:SetParent(holder) end
				button:SetFrameLevel(holder:GetFrameLevel() + 30)
			end
			if holder.lensCarrier then holder.lensCarrier:Hide() end
		end
		lens:SetShown(preview:IsVisible())
	end
	-- (/cine debug cardpage: where the lens is and how it's drawn.)
	function preview.LensState()
		local host = lens:GetParent()
		local function Box(f)
			local l, b, w, h = f:GetRect()
			return l and ("%.0f,%.0f %.0fx%.0f"):format(l, b, w, h) or "none"
		end
		return ("lens on %s lvl %d/%s, shown %s visible %s alpha %.2f; host lvl %d/%s; preview lvl %d/%s %s; stage %s x%.2f, %d parts")
			:format(host == preview and "preview" or "scroll clip", lens:GetFrameLevel(), lens:GetFrameStrata(),
			tostring(lens:IsShown()), tostring(lens:IsVisible()), lens:GetEffectiveAlpha(), host:GetFrameLevel(),
			host:GetFrameStrata(), preview:GetFrameLevel(), preview:GetFrameStrata(), Box(preview), Box(stage),
			stage:GetScale(), select("#", stage:GetChildren()) + select("#", stage:GetRegions()))
	end
	-- (Kept up each frame while the preview shows: a jumbotron fades its
	-- screens in and out, and the sticky preview moves to the hub and back.)
	local watch = CreateFrame("Frame", nil, preview)
	watch:SetSize(1, 1)
	watch:SetScript("OnShow", Host)
	watch:SetScript("OnHide", function()
		lens:Hide()
		-- (Only with the whole screen: the next card's lens shows them again.)
		if holder and holder.lensCarrier and not holder:IsVisible() then holder.lensCarrier:Hide() end
	end)
	ns.SetOnUpdate(watch, Host)
	if not opts.noCaption then
		local caption = preview:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		caption:SetText(L["Preview"])
		caption:SetPoint("TOPLEFT", 6, -5)
		caption.searchSkip = true
	end
	local fitting = false -- (in ns.FitStylePreview: its Refresh after resizing plays, not fits again)
	function preview:Refresh()
		-- (Not before the settings exist: the pages are made at load and ns.PlayCard reads
		-- ns.db, CombatVision.lua:321; known.lua studio-stage-at-load, seen again 2026-11-25.)
		if not ns.db or not self:IsVisible() then
			return -- (the kit refreshes every page's controls)
		end
		-- (Once, not again from the Refresh it calls: a size that didn't stick
		-- fitted and refreshed for ever, a stack overflow on the offline
		-- stand-in once the page was made with the settings there, 2026-12-03.)
		if not fitting then
			fitting = true
			local ok, resized = pcall(ns.FitStylePreview, self)
			fitting = false
			if not ok then error(resized, 0) end
			if resized then return end -- (resized: it played from there)
		end
		Host() -- (the lens in place and shown first: the card's measured on it)
		local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
		local previewH = fixedH or math.floor(width * screenH / math.max(screenW, 1) + 0.5)
		self:SetHeight(previewH)
		ns.StyleScene(self)
		local id = which and which() or "zone"
		local card = ns.CardSample(id)
		if id == "zone" and not card.name then card.name = GetRealZoneText and GetRealZoneText() or "Darkshore" end
		card.sound = nil
		local look = lookOf and lookOf() or ns.CardLook(id)
		stage:SetScale(1)
		stage:ClearAllPoints()
		stage:SetAllPoints()
		local W = self:GetWidth()
		-- (opts.loop: played again a moment after it's gone, while it's on
		-- screen, so it's there whenever you look; one cut short by a new
		-- play doesn't call this.)
		-- (A play started in the wait, by Test or a change, cancels the replay.)
		local after
		if opts.loop then
			self.playId = (self.playId or 0) + 1
			local playId = self.playId
			after = function()
				C_Timer.After(1.2, function()
					if self.playId == playId and self:IsVisible() then self:Refresh() end
				end)
			end
		end
		ns.PlayCard(stage, look, W, previewH, previewH / math.max(screenH, 1), card, after)
		local l, r, b, t = CardBounds(stage)
		if not l then return end
		local fit = math.min(W * share / math.max(r - l, 1), previewH * share / math.max(t - b, 1))
		-- (zoomBy's share is the card's size next to how it comes: the fit
		-- times it is the fit of the card as it comes, so a card made bigger
		-- shows bigger. Capped after.)
		if opts.zoomBy then fit = fit * math.max(opts.zoomBy(), 0.05) end
		local f = math.max(1, math.min(maxZoom, fit))
		if f <= 1.01 then return end
		-- (Its top left, down from the preview's. The card's middle stays where
		-- it is on the screen (2026-11-18: a lower third in the bottom left, not
		-- pulled to the middle), moved in only as far as keeps it a margin
		-- inside, its left and top first; no edge of the stage showing.)
		local function Place(size, near, far)
			local margin = size * 0.1
			local o = (near + far) / 2 * (1 - f)
			o = math.min(o, size - margin - far * f)
			o = math.max(o, margin - near * f)
			return math.max(size - size * f, math.min(0, o))
		end
		local ox = Place(W, l, r)
		local od = Place(previewH, previewH - t, previewH - b)
		stage:ClearAllPoints()
		stage:SetSize(W, previewH)
		stage:SetScale(f)
		stage:SetPoint("TOPLEFT", self, "TOPLEFT", ox / f, -od / f)
	end
	return preview
end

-- (Dropdowns: { value, text, tip } each, read as it opens.)
local function List(choices)
	return function()
		local list = {}
		for i, choice in ipairs(choices) do list[i] = { value = choice[1], text = choice[2], tip = choice[3] } end
		return list
	end
end

-- The settings an event can have of its own, as the Style tab lists them.
local GROUPS = {
	{ "Place", { "Place" } }, { "Position", { "OffsetX", "OffsetY" } }, { "In the bar", { "Align" } }, { "Letterbox scale", { "BarScale" } },
	{ "No letterbox", { "BarFallback" } }, { "Style", { "Style" } }, { "Animation", { "Anim" } },
	{ "Font", { "Font" } }, { "Size", { "Size" } }, { "Capitals", { "Caps" } }, { "Word per line", { "Stack" } },
	{ "Outline", { "Outline" } },
	{ "Outline color", { "OutlineR", "OutlineG", "OutlineB" } }, { "Shadow", { "Shadow" } },
	{ "Color", { "R", "G", "B" } }, { "Small lines' font", { "SmallFont" } }, { "Small lines' size", { "SmallSize" } },
	{ "Small lines' color", { "SmallColor", "SmallR", "SmallG", "SmallB" } },
	{ "Stays", { "Hold" } }, { "Edge pulse", { "Pulse" } },
	{ "Pulse color", { "PulseR", "PulseG", "PulseB" } }, { "Icon", { "IconShow" } }, { "Icon picture", { "Icon" } },
}
local function OwnGroup(id, group)
	for _, field in ipairs(group[2]) do
		if ns.CardIsOwn(id, field) then return true end
	end
	return false
end
local function Follow(id, group)
	local db = ns.GetDB()
	for _, field in ipairs(group[2]) do
		local key = ns.CardKey(field, id)
		-- (The Sleeping bag line starts in the middle, not where its type has
		-- it: reset to follow that, it jumped to the left. Checkup 2026-12-12.)
		db[key] = id == "sleepBag" and ns.DEFAULTS[key] or "default"
	end
end
-- What of them the Sleeping bag line follows: it's a line of its own
-- (SleepingBag.lua), not a card, so the rest did nothing on its Style tab (a
-- player, 2026-12-11, had changed four of those looking for its place).
local LINE_GROUPS = { ["In the bar"] = true, ["Letterbox scale"] = true, Font = true, Outline = true, Shadow = true,
	Color = true }
-- The names of an event's own settings, in the list's order.
local function OwnNames(id)
	local names = {}
	for _, group in ipairs(GROUPS) do
		if (id ~= "sleepBag" or LINE_GROUPS[group[1]]) and OwnGroup(id, group) then names[#names + 1] = L[group[1]] end
	end
	return names
end

-- The look's settings on one screen, for the Style and Card Types tabs: two
-- columns of small groups under the preview, each setting's choices in sight.
-- Each row is an ordinary style row (ns.StyleRows), placed by the grid instead
-- of a stack. fieldOf: the tab's (the picked event's or style's settings). own:
-- { Is(group), Put(group), tip }: a setting changed here shows a gold dot, and
-- a click on it puts that one back. icon: a button for an event's own icon,
-- after the Icon tick. bagLine: the Sleeping bag line's, LINE_GROUPS' rows only.
local CELL_ROW, CELL_W, CELL_GAP = 28, 280, 26
local CELL_NAMES = { 78, 66 }              -- the names' width in each column: controls start past it
local CELL_LEFT = 12                       -- (room for the dots, left of each column)
local CELL_RIGHT = CELL_LEFT + CELL_W + CELL_GAP
local CELL_PAD, CELL_HEAD = 7, 22          -- a group's panel round it, its name's height
local CELL_SPLIT = 6                       -- the gap between two groups' panels
local CELL_BOX_NUDGE = 5                   -- a number box draws this far left of where it's put
local CELL_TICK_NUDGE = 5                  -- ...and a tick's box this far right
local CELL_SECOND_X, CELL_SECOND_W = 136, 66 -- a second number on a row: its name's place and width
local function LookGrid(kit, content, stack, fieldOf, changed, own, icon, bagLine)
	local grid = CreateFrame("Frame", nil, content)
	stack:Add(grid, "label")
	-- (What the rows place themselves with, in stack's place.)
	local at = { x = CELL_LEFT, y = CELL_PAD, name = CELL_NAMES[1] }
	function at:Add(control)
		control:SetPoint("TOPLEFT", grid, "TOPLEFT", self.x, -self.y)
		self.last = control
		self.y = self.y + CELL_ROW
		return control
	end
	local rows = ns.StyleRows(kit, content, at, changed, "cards", fieldOf)
	local On, Get = rows.On, rows.Get
	local function Banner() return Get("cardStyle") == "banner" end
	local function BarUp()
		if bagLine then return true end -- (always the top bar, whatever the place says)
		local place = Get("cardPlace")
		return not Banner() and (place == "top" or place == "bottom")
	end
	local function InBar(db) return On(db) and BarUp() end

	-- A group's name and, later, the panel behind it (on the page itself:
	-- under every control).
	local function Head(text)
		local head = kit.Label(content, "GameFontNormal", text)
		head:SetPoint("TOPLEFT", grid, "TOPLEFT", at.x, -at.y)
		at.y = at.y + CELL_HEAD
		return head
	end
	local function Panel(x, top, bottom)
		local panel = content:CreateTexture(nil, "BACKGROUND")
		panel:SetPoint("TOPLEFT", grid, "TOPLEFT", x - CELL_LEFT + 1, -(top - CELL_PAD))
		panel:SetSize(CELL_W + CELL_LEFT + 8, bottom - top + CELL_PAD * 2)
		panel:SetColorTexture(1, 1, 1, 0.045)
		panel.top = top
		return panel
	end
	local function PanelTo(panel, bottom) panel:SetHeight(bottom - panel.top + CELL_PAD * 2) end
	-- A control's width after a row's name, in the column it's in.
	local function Field() return CELL_W - at.name - 4 end
	-- This row's dot (the groups it stands for by their names in GROUPS),
	-- shown while any has a value of its own. only: and while this holds.
	local function Dot(names, only)
		local dot = CreateFrame("Button", nil, content)
		-- (Clear of the row's name: one 9 wide, 3 off, touched it.)
		dot:SetSize(7, 7)
		dot:SetPoint("TOPLEFT", grid, "TOPLEFT", at.x - 13, -(at.y + 8))
		local mark = dot:CreateTexture(nil, "ARTWORK")
		mark:SetAllPoints()
		mark:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
		mark:SetVertexColor(1, 0.82, 0, 1)
		kit.Tooltip(dot, own.tip)
		dot.pageSwitch = false
		dot.searchSkip = true
		dot.ownVisibility = true -- (Parts, below)
		local function Each(fn)
			for _, group in ipairs(GROUPS) do
				for _, name in ipairs(names) do
					if group[1] == name and fn(group) then return true end
				end
			end
		end
		dot:SetScript("OnClick", function()
			Each(function(group) own.Put(group) end)
			changed()
			kit.Refresh()
		end)
		dot.Refresh = function(self)
			self:SetShown((not only or only()) and Each(own.Is) or false)
		end
		kit.AddControl(dot)
		return dot
	end
	local function Name(label)
		local name = at:Add(kit.Label(content, "GameFontHighlight", label))
		name:SetSize(at.name, 24)
		name:SetJustifyH("LEFT")
		name:SetJustifyV("MIDDLE")
		-- (Wider than its box: a size smaller, "Ausrichtung" cut, run qd552.)
		if (tonumber(name:GetUnboundedStringWidth()) or 0) > at.name then name:SetFontObject("GameFontHighlightSmall") end
		return name
	end
	-- A row's name as a style row left it, narrowed; dropdown: its dropdown.
	-- label: the name, where the row has its own way of writing it.
	local function Narrow(dropdown, width, label)
		if not dropdown then return end
		at.last:SetSize(at.name, 24)
		if label then at.last:SetText(label) end
		-- (Wider than its box: a size smaller, "Animation" cut in German, run qd552.)
		if at.last.GetUnboundedStringWidth and (tonumber(at.last:GetUnboundedStringWidth()) or 0) > at.name then
			at.last:SetFontObject("GameFontHighlightSmall")
		end
		dropdown:SetWidth(width or Field())
		return dropdown
	end
	-- A number with its name at the left, its box where the column's controls
	-- start. second: the second on the row just made, in a place of its own,
	-- so the numbers line up from row to row. Gives its line and name.
	local dimmed = {}
	local function Number(key, label, minV, maxV, step, fmt, scale, tip, test, second)
		local x, width = at.x, at.name
		if second then
			at.x, at.y, width = x + CELL_SECOND_X, at.y - CELL_ROW, CELL_SECOND_W
		end
		local name = Name(label)
		name:SetWidth(width)
		-- (Wider than its box: a size smaller, on up to two lines. One long
		-- word ran out with "...", "Hinüberbewegen" in German, run qd552.)
		if (tonumber(name:GetUnboundedStringWidth()) or 0) > width then name:SetFontObject("GameFontHighlightSmall") end
		if second then name:SetJustifyH("RIGHT") end
		at.x, at.y = at.x + width + 4 + CELL_BOX_NUDGE, at.y - CELL_ROW + 1
		local line = rows.Slider(key, "", minV, maxV, step, fmt, scale, tip, test)
		at.x, at.y = x, at.y - 1
		if test then dimmed[#dimmed + 1] = { name, test } end
		return line, name
	end
	-- A tick, its box in line with the rows' names.
	local function Tick(key, label, tip, test)
		at.x = at.x - CELL_TICK_NUDGE
		local check = rows.Check(key, label, tip, test)
		at.x = at.x + CELL_TICK_NUDGE
		return check
	end
	-- A flat button for one value of key, lit while it's picked.
	local function Flat(width, height, key, value, text, tip, test)
		local button = CreateFrame("Button", nil, content)
		button:SetSize(width, height)
		local level = button:GetFrameLevel()
		local edge = button:CreateTexture(nil, "BACKGROUND")
		edge:SetAllPoints()
		local fill = button:CreateTexture(nil, "BORDER")
		fill:SetPoint("TOPLEFT", 1, -1)
		fill:SetPoint("BOTTOMRIGHT", -1, 1)
		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints(fill)
		glow:SetColorTexture(1, 1, 1, 0.08)
		local label = kit.Label(button, "GameFontHighlightSmall", text)
		label:SetPoint("BOTTOMLEFT", 2, 5)
		label:SetPoint("BOTTOMRIGHT", -2, 5)
		label:SetJustifyH("CENTER")
		label:SetWordWrap(false)
		label.searchSkip = true
		button.searchLabel = text
		if tip then kit.Tooltip(button, tip) end
		button:SetScript("OnClick", function()
			rows.Put(key, value)
			changed()
			kit.Refresh()
		end)
		button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
		button:SetScript("OnDisable", function(self) self:SetAlpha(0.4) end)
		button.Refresh = function()
			local on = Get(key) == value
			button:SetFrameLevel(level + (on and 1 or 0)) -- (over its neighbors, whose edges overlap its)
			edge:SetColorTexture(on and 1 or 0.34, on and 0.82 or 0.29, on and 0 or 0.2, 1)
			fill:SetColorTexture(on and 0.3 or 0, on and 0.23 or 0, on and 0.05 or 0, 0.85)
			local r, g, b = 0.75, 0.72, 0.65
			if on then r, g, b = 1, 0.85, 0.4 end
			label:SetTextColor(r, g, b, 1)
			label:SetVertexColor(r, g, b, 1) -- (one and the same on Forever)
		end
		kit.GreyUnless(button, test or On)
		kit.AddControl(button)
		return button
	end
	-- A row of them: { value, text, tip } each, after a row's name. Gives what
	-- to put more after, and its buttons.
	local function Buttons(name, key, list, test, width)
		width = width or Field()
		local each = (width + #list - 1) / #list -- (their edges overlap by 1)
		local holder = CreateFrame("Frame", nil, content)
		holder:SetSize(width, 22)
		holder:SetPoint("LEFT", name, "RIGHT", 4, 0)
		local made = {}
		for i, choice in ipairs(list) do
			made[i] = Flat(each, 22, key, choice[1], choice[2], choice[3], test)
			made[i]:SetPoint("LEFT", holder, "LEFT", (i - 1) * (each - 1), 0)
		end
		return holder, made
	end

	-- Left: where it goes.
	local top, timingEnd, timingPanel = at.y, 0, nil
	if not bagLine then
		Head(L["Where"])
		Dot({ "Place" })
		local TILE_H, TILE_GAP = 52, 5
		local tileW = (CELL_W - TILE_GAP * 3) / 4
		-- { value, name, tip, the picture's bar: left and width of the screen, up its height, its height }
		local tiles = {
			{ "screen", L["Screen"], L["In the middle of the screen, or low on it for a subtitle."], 0.3, 0.4, 0.42, 0.16 },
			{ "top", L["Top bar"], L["Top letterbox bar"], 0, 1, 0.76, 0.24 },
			{ "bottom", L["Bottom bar"], L["Bottom letterbox bar"], 0, 1, 0, 0.24 },
			{ "third", L["Lower third"], L["Low on the left of the screen, like a name caption in a movie, its line fading out to the " ..
				"right."], 0.08, 0.42, 0.2, 0.16 },
		}
		local function PlaceOn(db) return On(db) and not Banner() end
		local SCREEN_H = 28
		for i, tile in ipairs(tiles) do
			local button = Flat(tileW, TILE_H, "cardPlace", tile[1], tile[2], tile[3], PlaceOn)
			button:SetPoint("TOPLEFT", grid, "TOPLEFT", at.x + (i - 1) * (tileW + TILE_GAP), -at.y)
			local screen = button:CreateTexture(nil, "ARTWORK")
			screen:SetPoint("TOPLEFT", 5, -5)
			screen:SetPoint("TOPRIGHT", -5, -5)
			screen:SetHeight(SCREEN_H)
			screen:SetColorTexture(0.17, 0.21, 0.26, 1)
			local spot = button:CreateTexture(nil, "OVERLAY")
			local wide = tileW - 10
			spot:SetSize(wide * tile[5], SCREEN_H * tile[7])
			spot:SetPoint("BOTTOMLEFT", screen, "BOTTOMLEFT", wide * tile[4], SCREEN_H * tile[6])
			spot:SetColorTexture(0.95, 0.75, 0.25, 1)
		end
		at.y = at.y + TILE_H + 6
		Dot({ "Position" })
		Number("cardOffsetX", L["Move across"], -50, 50, 0.5, "%.1f%%", 100,
			L["Moves the card right. Below 0 moves it left."])
		Number("cardOffsetY", L["Move up"], -50, 50, 0.5, "%.1f%%", 100,
			L["Moves the card up. Below 0 moves it down."],
			nil, true)
		Panel(at.x, top, at.y - 4)

		-- ...how long, and what comes with it.
		at.y = at.y + CELL_PAD * 2 + CELL_SPLIT
		top = at.y
		Head(L["Timing and extras"])
		Dot({ "Stays", "Edge pulse", "Pulse color" })
		Number("cardHold", L["Stays"], 0.5, 12, 0.5, "%.1f s", 1,
			L["How long the card stays between fading in and out. With Typewriter, this starts once it's done typing."])
		local pulse = Number("cardPulse", L["Edge pulse"], 0, 100, 1, "%d%%", 100,
			L["How strongly the screen edges flash as the card shows. Set to 0 for no flash."], nil, true)
		-- (At the column's end, where the Text column's swatches are at theirs.)
		local pulseColor = rows.Swatch(pulse, nil, { "cardPulseR", "cardPulseG", "cardPulseB" },
			L["Pick the pulse's color."], function(db) return On(db) and (tonumber(Get("cardPulse")) or 0) > 0 end)
		pulseColor:ClearAllPoints()
		pulseColor:SetPoint("TOPLEFT", grid, "TOPLEFT", at.x + CELL_W - 18, -(at.y - CELL_ROW + 3))
		Dot({ "Icon", "Icon picture" })
		local iconCheck = Tick("cardIconShow", L["Icon"], L["Shows an icon before the words."])
		iconCheck.noSettingId = true -- (the picked style's: no one setting for /cine find)
		if icon then icon(iconCheck) end
		timingEnd = at.y - 4
		timingPanel = Panel(at.x, top, timingEnd)

		at.y = at.y + CELL_PAD * 2 + CELL_SPLIT
	end
	-- ...and in a bar, with a bar picked: its group goes with it.
	top = at.y
	local barParts = { Head(L["In the bar"]) }
	Dot({ "In the bar" }, BarUp)
	local barName = Name(L["Align"])
	local barAlign, barButtons = Buttons(barName, "cardAlign", {
		{ "left", L["Left"] },
		{ "center", L["Center"] },
		{ "right", L["Right"] },
	}, InBar)
	Dot({ "Letterbox scale" }, BarUp)
	local barScale, barScaleName = Number("cardBarScale", L["Scale"], 20, 100, 1, "%d%%", 100,
		L["The words' size compared to the letterbox bar."], InBar)
	local barFallback, barFallbackName
	if not bagLine then
		Dot({ "No letterbox" }, BarUp)
		barFallback = Narrow(rows.Dropdown(L["No letterbox"], "cardBarFallback", List({
			{ "bar", L["Its own bar"], L["A bar as tall as your letterbox's comes in for the card."] },
			{ "words", L["Same spot, no bar"], L["The words show where the bar would be, without a bar."] },
			{ "third", L["Lower third"], L["The card shows in the lower third."] },
			{ "screen", L["Screen center"], L["The card shows in the middle of the screen."] },
			{ "none", L["Don't show"], L["The card shows only while a letterbox is up."] },
		}), L["Where the card shows while no letterbox is up."], InBar))
		barFallbackName = at.last
	end
	local barEnd = at.y - 4
	local barPanel = Panel(at.x, top, barEnd)
	for _, part in ipairs({ barPanel, barName, barAlign, barScale, barScaleName, barFallback, barFallbackName }) do
		barParts[#barParts + 1] = part
	end
	for _, part in ipairs(barButtons) do barParts[#barParts + 1] = part end
	for _, part in ipairs(barParts) do part.ownVisibility = true end -- (Parts, below)

	-- Right: the words.
	at.x, at.y, at.name = CELL_RIGHT, CELL_PAD, CELL_NAMES[2]
	Head(L["Text"])
	if not bagLine then
		Dot({ "Style" })
		Buttons(Name(L["Style"]), "cardStyle", {
			{ "title", L["Title"], L["Big words in the middle of the screen, the rest under them."] },
			{ "subtitle", L["Subtitle"], L["A small line low on the screen, where a movie's subtitles go."] },
			{ "chapter", L["Chapter"], L["The words over a line that draws out, as a new scene starts."] },
			{ "banner", L["Banner"], L["Big words across the middle of the screen on a dark band."] },
		})
		Dot({ "Animation" })
		-- (Two rows of them: five buttons on one cut their names short.)
		Buttons(Name(L["Animation"]), "cardAnim", {
			{ "fade", L["Fade"], L["The card fades in and out."] },
			{ "reveal", L["Reveal"], L["The words open out from their middle."] },
			{ "track", L["Tracking"], L["The letters start spread apart and close up, like a movie title."] },
		})
		Buttons(Name(""), "cardAnim", {
			{ "type", L["Type"], L["The words appear a letter at a time, as if typed."] },
			{ "slam", L["Slam"], L["The words start big and slam down to size."] },
		}, nil, (Field() + 2) * 2 / 3 - 1)
	end
	Dot({ "Font" })
	Narrow(rows.Font("cardFont", L["Words in Russian, Korean or Chinese keep the game's font, so their letters show."],
		nil, nil, L["Font"]))
	if not bagLine then
		Dot({ "Size" })
		Number("cardSize", L["Size"], 14, 1000, 1, "%d", 1,
			L["How tall the words are."], function(db) return On(db) and not BarUp() end)
		Dot({ "Capitals" })
		local caps = Tick("cardCaps", L["Capitals"], L["Shows the words in capital letters."])
		if caps then caps.noSettingId = true end
		Dot({ "Word per line" })
		local stacked = Tick("cardStack", L["Word per line"], L["Puts each word on a line of its own."])
		if stacked then stacked.noSettingId = true end
	end
	-- (On Word per line's row, its swatch under the row's end, over the
	-- Outline's. The line's: a row of its own.)
	local colorName = bagLine and at.name or 60
	if not bagLine then at.x, at.y = CELL_RIGHT + CELL_W - 28 - colorName, at.y - CELL_ROW end
	Dot({ "Color" })
	rows.Color(L["Color"], { "cardR", "cardG", "cardB" },
		L["The words' color. The small lines with them use a lighter shade."])
	at.last:SetSize(colorName, 24)
	at.last:SetJustifyH(bagLine and "LEFT" or "RIGHT")
	at.last:SetJustifyV("MIDDLE")
	at.x = CELL_RIGHT
	Dot({ "Outline", not bagLine and "Outline color" or nil })
	local outline = Narrow(rows.Outline("cardOutline", L["Outline"], 2, { [0] = L["None"], L["Thin"], L["Thick"] },
		L["A border around the letters."]), Field() - (bagLine and 0 or 28), L["Outline"])
	if outline and not bagLine then
		local after = CreateFrame("Frame", nil, content)
		after:SetSize(1, 1)
		after:SetPoint("LEFT", outline, "RIGHT", 0, 0)
		rows.Swatch(after, nil, { "cardOutlineR", "cardOutlineG", "cardOutlineB" }, L["Pick the outline's color."],
			function(db)
				local value = Get("cardOutline")
				if value == -1 then value = ns.GeneralStyleValue("cardOutline") end
				return On(db) and (tonumber(value) or 0) > 0
			end)
	end
	Dot({ "Shadow" })
	Narrow(rows.Dropdown(L["Shadow"], "cardShadow", function()
		return {
			{ value = "general", text = ns.SharedStyleSource("cardShadow") },
			{ value = "game", text = L["The game's"] },
			{ value = "on", text = L["Shadow"], tip = L["A dark shadow behind the letters, down and to the right."] },
			{ value = "none", text = L["None"] },
		}
	end))
	if not bagLine then
		at.y = at.y + 6
		Head(L["Small lines"])
		Dot({ "Small lines' font" })
		Narrow(rows.Font("cardSmallFont", L["The small lines' font, over and under the words."], nil,
			{ "same", L["Same as the words"] }, L["Font"]))
		Dot({ "Small lines' size" })
		Number("cardSmallSize", L["Size"], 50, 250, 5, "%d%%", 100,
			L["Makes the small lines bigger or smaller."])
		Dot({ "Small lines' color" })
		local smallColor = Buttons(Name(L["Color"]), "cardSmallColor", {
			{ "auto", L["Automatic"], L["Picks a matching color automatically."] },
			{ "custom", L["Custom"], L["A color of your own (the swatch), for both lines."] },
		}, nil, Field() - 28)
		rows.Swatch(smallColor, "cardSmallColor", { "cardSmallR", "cardSmallG", "cardSmallB" },
			L["Pick the small lines' color."])
	end
	local textEnd = at.y - 4
	local textPanel = Panel(at.x, CELL_PAD, textEnd)

	grid:SetSize(CELL_RIGHT + CELL_W, math.max(barEnd, textEnd) + CELL_PAD * 2)
	-- (The bar's group, only with a bar: at the column's bottom, so no gap's
	-- left. The two columns' panels end level, whichever's longer.)
	local watch = CreateFrame("Frame", nil, content)
	watch:SetSize(1, 1)
	watch:Hide()
	watch.pageSwitch = false
	watch.Refresh = function()
		local shown = BarUp()
		for _, part in ipairs(barParts) do part:SetShown(shown) end
		local bottom = math.max(textEnd, shown and barEnd or timingEnd)
		PanelTo(textPanel, bottom)
		PanelTo(barPanel, bottom)
		if timingPanel then PanelTo(timingPanel, shown and timingEnd or bottom) end
		grid:SetHeight(bottom + CELL_PAD * 2)
		for _, each in ipairs(dimmed) do each[1]:SetAlpha(each[2](ns.GetDB()) and 1 or 0.5) end
	end
	kit.AddControl(watch)
end

-- "2 of its own" and a button putting them all back, after after (x past it).
-- Count(): how many; Text(count): the words; All(): puts them back.
local function OwnLine(kit, content, after, x, width, Count, Text, All, tip, changed, On)
	local label = kit.Label(content, "GameFontHighlightSmall", "")
	label:SetWidth(width)
	label:SetJustifyH("LEFT")
	label:SetWordWrap(false)
	label:SetPoint("LEFT", after, "RIGHT", x, 0)
	local reset = ns.PanelButton(content)
	reset:SetSize(80, 22)
	reset:SetText(L["Reset all"])
	reset:SetPoint("LEFT", label, "RIGHT", 6, 0)
	reset.pageSwitch = false
	kit.Tooltip(reset, tip)
	reset:SetScript("OnClick", function()
		All()
		changed()
		kit.Refresh()
	end)
	label.pageSwitch = false
	label.Refresh = function(self)
		local count = Count()
		self:SetText(Text(count))
		reset:SetShown(count > 0)
		reset:SetEnabled(On(ns.GetDB()))
	end
	kit.AddControl(label)
end

-- The preview on these tabs: low, so the settings fit under it. (As the screen
-- it's the page's width: the words are as big as in a taller one.)
local CARD_PREVIEW_H = 170
-- A card's Size next to the size its type comes with: a style's (Card Types),
-- or with id an event's own (its Card Style tab). The previews zoom in on the
-- card as it comes and times this, so a Size changed shows bigger or smaller.
local function CardSizeShare(style, id)
	if id == "sleepBag" then return 1 end -- (the top bar's size, whatever its Size says)
	if id then style = ns.CardBase(id) end
	local shipped = tonumber(ns.CardStyleRaw(style, "Size", true)) or 36
	local size = id and ns.CardValue(id, "Size") or ns.CardStyleRaw(style, "Size")
	return (tonumber(size) or shipped) / math.max(shipped, 1)
end
-- (As the Card Vision Events tab's jumbotron screens: up to 6 times, till the
-- card's 70% of the screen, no "Preview" in the corner, played again.)
local function JumboOpts(zoomBy)
	return { zoom = 6, share = 0.7, loop = true, zoomBy = zoomBy, noCaption = true }
end
local function LowPreview(preview)
	local refresh = preview.Refresh
	preview.headHeight = CARD_PREVIEW_H - ns.StylePreviewHeight()
	function preview.Refresh(self)
		self.headHeight = CARD_PREVIEW_H - ns.StylePreviewHeight()
		return refresh(self)
	end
end

-- The style an event starts from, by name: a ready-made one (Cards.lua's
-- CARD_STYLES), or for a subzone following the zone, the zone's.
local function BaseName(id)
	local event = ns.CARD_BY_ID[id]
	local db = ns.GetDB()
	if event and event.parent and (db["cardBase_" .. id] or "follow") == "follow" then
		return L["Follows %s"]:format(L[ns.CARD_BY_ID[event.parent].name])
	end
	local base = ns.CardBase(id)
	local style = ns.CARD_STYLE_BY_ID[base]
	return style and L[style.name] or L["Lower third"]
end

-- An event's starting style as a setting, for a dropdown.
local function BaseField(id)
	local key = "cardBase_" .. id
	return { get = function() return ns.GetDB()[key] end, set = function(value) ns.GetDB()[key] = value end }
end

-- Events: each event's tick and Show in row.
local TIPS = {
	combatIn = "As a fight starts: a word (Combat), a pulse around the screen's edges and a sound.",
	combatPvp = "As a fight against players starts (in a battleground, an arena or out in the world), its own " ..
		"words and look in place of the Entering combat card.",
	combatOut = "As a fight ends: a word (Respite) and a sound. Skipped after fights shorter than the time set " ..
		"on the Settings tab.",
	error = "The game's red error line (\"Ability is not ready yet.\") in the letterbox, in its place. Only " ..
		"the newest; with no letterbox up, the game's line shows.",
	boss ="A boss's name as its fight starts, or earlier as you first target it or get near it, with the " ..
		"dungeon under it and \"Boss 2 of 3\" over it. Once per boss each run, in place of the Entering " ..
		"combat card.",
	zone = "As you come into a new zone, its name as a card in place of the game's own. At login it also " ..
		"shows the time of day.",
	subzone = "As you come into a subzone too (a town, a camp, a landing), with the zone's name small under " ..
		"it. Needs Zone ticked.",
	login = "On a real login (not a reload), what you did last time you played: where you spent the most " ..
		"time, quests done, a level reached and bosses killed. It lists only what happened and shows " ..
		"nothing if nothing did. Never in a fight, or after more than two weeks away.",
	time = "When the time of day changes during play (not in combat), its name with a fitting sound: a rooster " ..
		"at dawn, a horse in the morning, your faction's bell at midday, frogs in the evening, an owl at dusk and " ..
		"a wolf at night.",
	attack = "When the LocalDefense channel says a place is under attack (\"Dun Algaz is under attack!\"), with " ..
		"your faction's city bell. The same place at most once every 90 seconds.",
	duel = "Your own duels: as you challenge someone or they challenge you, as it starts, and who won. " ..
		"Pick which of those show, and their words, on the Settings tab.",
	cleared = "As a dungeon's or raid's last boss goes down: its name, the time since you came in and how many " ..
		"times you died.",
	discover = "A place new to you: a zone the first time you're there, a subzone as the game says you " ..
		"discovered it, a dungeon or raid the first time you go in. In place of the Zone or Subzone card.",
	newZone = "A whole zone new to you (Westfall, Duskwood) gets a card of its own: its name big in the middle of " ..
		"the screen, in place of Discovered's. Subzones, dungeons and raids stay on Discovered. Only with " ..
		"Discovered ticked.",
	departure = "As a flight takes off: where it's taking you, and about how long it takes, where that's " ..
		"known. It can also show a line along the top or bottom of the screen that fills up on " ..
		"the way.",
	arrival = "As a flight lands: where it took you, and how long the flight took.",
	rested = "As you come into an inn or a city (not at login, not in a fight): the place's name. The same " ..
		"place at most once every 10 minutes.",
	sleepBag = "While you lie in a sleeping bag: your Well-Rested stacks in the top bar, a bar filling up to 3/3.",
	levelUp = "As you reach a new level (after the fight, if you're in one): the level, the zone and how long " ..
		"it took this session. Max level at the cap.",
	achievement = "An achievement you earn: its name and points.",
	explore = "How much of a zone you've explored (\"The Barrens: 7 of 25 explored\"), as you discover one of its " ..
		"areas and as you come into it (once a session, until it's all done). At most once every 10 minutes.",
	almost = "An achievement with one step left after you do one: which step it is (\"1 left: Camp Taurajo\"). At most once every 10 minutes.",
	step = "A step of an achievement done (a dungeon for Classic Dungeoneer, a quest for a zone's quests): " ..
		"the achievement, the step and how many are done. Explore achievements' areas go on Explore " ..
		"progress. At most once every 10 minutes.",
	reputation = "As your standing with a faction changes (\"Honored\", with the faction under it), a Renown level " ..
		"or a friendship's rank. Small in the top bar, but big like Level up for Exalted, Hated, the " ..
		"last Renown level and a friendship's top rank.",
	collect = "A new mount in your collection shows big, like Level up; a new pet shows small in the top bar.",
	profession = "A profession learned, or its cap raised (Journeyman, Expert...).",
	quest = "As you turn in a story quest (campaign, important or legendary) or a dungeon, raid or elite one: " ..
		"its title.",
	questProgress = "As a quest's objective counts up (\"Handful of Oats 5/8\"): small in the top bar's left " ..
		"end, in place of the game's yellow line.",
	rare = "A rare's name as you first target it, point at it or (out of fights) its nameplate shows. Once " ..
		"per rare each session.",
	battleground = "A battleground's or arena's name as the gates open, then Victory or Defeat.",
	streak = "Other players you kill without dying, at 2, 3, 5 and every 5 after.",
	death = "Shortly after the death camera starts: YOU DIED across the middle of the screen, \"wasted\" or " ..
		"words of your own. Only with the death camera on (the Die row on the Scenes page).",
	bossDown = "As a dungeon or raid boss goes down, or a world boss you fought: VICTORY ACHIEVED in the top " ..
		"bar in gold, its name under it. Change its words on the Settings tab.",
	felled = "As a rare you have targeted dies (yours, not someone else's): ENEMY FELLED across the middle " ..
		"of the screen in gold, its name under it. Change its words on the Settings tab.",
	revived = "As you come back to life, resurrected or back in your body: VITALITY RESTORED across the " ..
		"middle of the screen in gold, the flip side of YOU DIED.",
}
local FIGHT_OPTS = { anyFight = true, omit = { combatShow = true, enemyShow = true, friendlyShow = true } }
local STORY_OPTS = { anyFight = true, quiet = true, omit = { enemyShow = true, friendlyShow = true } }

-- The lists a Show in row's ticks are kept in (its Always: cardAlways_<id>).
local ROW_LISTS = { "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow",
	"worldShow", "cityShow", "groupShow", "instanceShow", "frameRules" }

-- A Test button says Stop while its card's moments play in turn (Now: its
-- event's id).
local function TestStops(button, Now)
	local wait = 0
	ns.HookOnUpdate(button, function(self, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		wait = 0.2
		self:SetText(ns.CardTestRunning(Now()) and L["Stop"] or L["Test"])
	end)
end

-- The Events tab's sections, one for each card type (2026-11-18): the nine
-- families always, in this order, each with a line on where and how it
-- shows; the other ready-made types only while an event uses them.
local TYPE_ORDER = { "danger", "respite", "ticker", "milestone", "place", "rare", "triumph", "victory", "death" }
local TYPE_LINES = {
	danger = "The top bar's middle, in red: a fight or a threat.",
	respite = "The top bar's middle, calm: a fight is over.",
	ticker = "The top bar's left end, small: news as you play.",
	milestone = "The middle of the screen, in gold: a big moment.",
	place = "The lower third, pale gold: where you are.",
	rare = "The middle of the screen, in blue: a rare.",
	triumph = "The top bar's middle, in gold: a win on the way.",
	victory = "Across the screen, in gold: a big win.",
	death = "Across the screen, in red: you died.",
}
local function TypeSections()
	local users, sections, listed = {}, {}, {}
	for _, event in ipairs(ns.CardEventsGrouped()) do
		local base = ns.CardBase(event.id)
		users[base] = users[base] or {}
		table.insert(users[base], event.id)
	end
	local function Add(id, always)
		local style = ns.CARD_STYLE_BY_ID[id]
		if listed[id] or not style or not (always or users[id]) then return end
		listed[id] = true
		sections[#sections + 1] = { key = id, title = L[style.name], ids = users[id] or {} }
	end
	for _, id in ipairs(TYPE_ORDER) do Add(id, true) end
	for _, style in ipairs(ns.CARD_STYLES) do Add(style.id) end
	return sections
end
-- The card a type's preview and Test play: the first event using it, else
-- the first that starts in it, else the zone's.
local function TypeSample(style)
	local users = ns.CardStyleUsers(style)
	if users[1] then return users[1].id end
	for _, event in ipairs(ns.CARD_EVENTS) do
		if ns.DEFAULTS["cardBase_" .. event.id] == style then return event.id end
	end
	return "zone"
end

-- The Events tab's card type tiles (2026-11-23, the user's pick from three
-- mockups): each type a small screen with a mark where its words go, in their
-- color, its name and how many cards use it. A click picks it.
-- (Grouped by spot since 2026-12-11, as the mockup: narrow enough that the
-- top bar's four and the screen center's three sit side by side: 590 of
-- the 600, Tools/offline/cardspots.lua. 78 made 604, the center wrapped.)
local TILE_W, TILE_H, TILE_GAP = 76, 56, 6
local SCREEN_W, SCREEN_H = 60, 34
-- The tiles' groups, one for each spot on the screen a type's words go
-- (2026-12-11, the user's pick of the mockups: "if i want to change all
-- cards that appear in letterbox its a bit hard"): a click on a group's
-- name picks every type in it, and the panel under them changes them all
-- at once. Each group as wide as its tiles; groups go side by side in this
-- order (the mockup's), a new row once one doesn't fit.
local SPOTS = {
	{ "top", "Top bar" }, { "bottom", "Bottom bar" }, { "screen", "Screen center" },
	{ "third", "Lower third" }, { "banner", "Banner" },
}
local GROUP_PAD, GROUP_HEAD, GROUP_GAP, GROUP_ROW_GAP = 5, 24, 8, 8
local GROUPS_W = 600 -- (the page's width for them, the list's rows' and the panel's too)
local ICON_W, ICON_H = 20, 12 -- (a group's small screen, its spot marked)
-- Which spot a type's words go in (its look as the cards draw it: a banner
-- across the screen whatever its place, else its place).
local function SpotOf(style)
	local look = ns.CardStyleLook(style)
	if look.combatStyle == "banner" then return "banner" end
	local place = look.combatPlace
	if place == "top" or place == "bottom" or place == "third" then return place end
	return "screen"
end
local function SpotName(key)
	if key == "all" then return L["All card types"] end -- (every type picked at once: the All button)
	for _, spot in ipairs(SPOTS) do
		if spot[1] == key then return L[spot[2]] end
	end
	return key
end
-- The styles an event can start from, for a dropdown: for a subzone its
-- zone's first, then the ready-made ones under their spot's name (a
-- { title = } row), in SPOTS' order as the tiles' groups (2026-12-11: one
-- flat list of 20 was hard to find a type in). Built when a menu opens.
local function StyleChoices(id)
	local list = {}
	local event = ns.CARD_BY_ID[id]
	if event and event.parent then
		list[#list + 1] = { value = "follow", text = L["Follows %s"]:format(L[ns.CARD_BY_ID[event.parent].name]),
			tip = L["Whatever card type that event starts from."] }
	end
	local bySpot = {}
	for _, style in ipairs(ns.CARD_STYLES) do
		local spot = SpotOf(style.id)
		bySpot[spot] = bySpot[spot] or {}
		local into = bySpot[spot]
		into[#into + 1] = { value = style.id, text = L[style.name] }
	end
	for _, spot in ipairs(SPOTS) do
		local styles = bySpot[spot[1]]
		if styles then
			list[#list + 1] = { title = L[spot[2]] }
			for _, choice in ipairs(styles) do list[#list + 1] = choice end
		end
	end
	return list
end
-- (Its words' color a touch lighter: the dark red of Death reads on the dark tile.)
local function Lift(value)
	value = tonumber(value) or 1
	return value + (1 - value) * 0.25
end
local function TypeColor(style)
	local look = ns.CardStyleLook(style)
	return Lift(look.combatInR), Lift(look.combatInG), Lift(look.combatInB)
end
-- A row's chip naming its card type, in that type's color.
local function TypeChip(style)
	local r, g, b = TypeColor(style)
	return { 0.1, 0.1, 0.11, r, g, b }
end
-- Where a type's words go, as shares of the screen: left, top, width, height,
-- then whether the top bar, the bottom bar and a banner's band are drawn.
local function TypeSpot(style)
	local look = ns.CardStyleLook(style)
	local place, align = look.combatPlace, look.combatAlign
	if look.combatStyle == "banner" then return 0.2, 0.45, 0.6, 0.1, false, false, true end
	if place == "top" or place == "bottom" then
		local x = align == "left" and 0.06 or align == "right" and 0.7 or 0.38
		return x, place == "top" and 0.05 or 0.87, 0.24, 0.08, place == "top", place == "bottom", false
	end
	if place == "third" then return 0.08, 0.74, 0.34, 0.08, false, false, false end
	local size = tonumber(look.combatSize) or 36
	local h = math.min(0.44, math.max(0.08, size / 220))
	local w = math.min(0.7, 0.2 + size / 250)
	return (1 - w) / 2, 0.5 - h / 2, w, h, false, false, false
end
local function TypeTile(parent, onClick)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(TILE_W, TILE_H)
	tile.searchSkip = true
	tile.back = tile:CreateTexture(nil, "BACKGROUND")
	tile.back:SetAllPoints()
	local hover = tile:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.06)
	tile.edges = {}
	for n, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
		{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = tile:CreateTexture(nil, "BORDER")
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		if n <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
		tile.edges[n] = edge
	end
	local screen = CreateFrame("Frame", nil, tile)
	screen:SetSize(SCREEN_W, SCREEN_H)
	screen:SetPoint("TOP", tile, "TOP", 0, -5)
	tile.screen = screen
	local function Layer(level, r, g, b, a)
		local texture = screen:CreateTexture(nil, "ARTWORK", nil, level)
		texture:SetColorTexture(r, g, b, a)
		return texture
	end
	local sky = Layer(0, 0.27, 0.31, 0.37, 1)
	sky:SetPoint("TOPLEFT")
	sky:SetPoint("TOPRIGHT")
	sky:SetHeight(SCREEN_H * 0.55)
	local ground = Layer(0, 0.12, 0.13, 0.15, 1)
	ground:SetPoint("BOTTOMLEFT")
	ground:SetPoint("BOTTOMRIGHT")
	ground:SetHeight(SCREEN_H * 0.45)
	tile.top = Layer(1, 0, 0, 0, 1)
	tile.top:SetPoint("TOPLEFT")
	tile.top:SetPoint("TOPRIGHT")
	tile.top:SetHeight(SCREEN_H * 0.18)
	tile.bottom = Layer(1, 0, 0, 0, 1)
	tile.bottom:SetPoint("BOTTOMLEFT")
	tile.bottom:SetPoint("BOTTOMRIGHT")
	tile.bottom:SetHeight(SCREEN_H * 0.18)
	tile.band = Layer(1, 0, 0, 0, 0.65)
	tile.band:SetPoint("TOPLEFT", screen, "TOPLEFT", 0, -SCREEN_H * 0.36)
	tile.band:SetPoint("TOPRIGHT", screen, "TOPRIGHT", 0, -SCREEN_H * 0.36)
	tile.band:SetHeight(SCREEN_H * 0.28)
	tile.mark = Layer(2, 1, 1, 1, 1)
	tile.name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	tile.name:SetPoint("TOP", screen, "BOTTOM", 0, -4)
	tile.name.searchSkip = true
	tile:SetScript("OnClick", function(self) onClick(self.style) end)
	tile:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local info = ns.CARD_STYLE_BY_ID[self.style]
		GameTooltip:SetText(info and L[info.name] or tostring(self.style), 1, 1, 1)
		if TYPE_LINES[self.style] then GameTooltip:AddLine(L[TYPE_LINES[self.style]], 0.8, 0.8, 0.8, true) end
		local names = {}
		for _, event in ipairs(ns.CardStyleUsers(self.style)) do names[#names + 1] = L[event.name] end
		if #names > 0 then GameTooltip:AddLine(table.concat(names, ", "), 1, 0.82, 0, true) end
		GameTooltip:AddLine(L["Click to show its cards below and change its look."], 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	tile:SetScript("OnLeave", GameTooltip_Hide)
	return tile
end
-- (inSpot: its group picked, the tile edged in a dimmer gold.)
local function PaintTile(tile, style, on, count, inSpot)
	tile.style, tile.on, tile.count, tile.inSpot = style, on, count, inSpot
	if on then tile.back:SetColorTexture(0.3, 0.25, 0.05, 0.9) else tile.back:SetColorTexture(0.08, 0.08, 0.09, 0.9) end
	for _, edge in ipairs(tile.edges) do
		if on then edge:SetColorTexture(1, 0.82, 0, 1)
		elseif inSpot then edge:SetColorTexture(0.62, 0.5, 0.18, 1)
		else edge:SetColorTexture(0.25, 0.25, 0.25, 1) end
	end
	local info = ns.CARD_STYLE_BY_ID[style]
	tile.name:SetText(("%s |cff999999%d|r"):format(info and L[info.name] or tostring(style), count))
	if on then tile.name:SetTextColor(1, 0.82, 0) else tile.name:SetTextColor(0.9, 0.9, 0.9) end
	local x, y, w, h, top, bottom, band = TypeSpot(style)
	tile.top:SetShown(top)
	tile.bottom:SetShown(bottom)
	tile.band:SetShown(band)
	tile.mark:ClearAllPoints()
	tile.mark:SetPoint("TOPLEFT", tile.screen, "TOPLEFT", x * SCREEN_W, -y * SCREEN_H)
	tile.mark:SetSize(math.max(1, w * SCREEN_W), math.max(1, h * SCREEN_H))
	tile.mark:SetColorTexture(TypeColor(style))
end
-- A spot's group round its tiles: a panel with its name and card count at
-- the top; a click on it (not on a tile) picks the spot.
local function SpotGroup(parent, onClick)
	local group = CreateFrame("Button", nil, parent)
	group.back = group:CreateTexture(nil, "BACKGROUND")
	group.back:SetAllPoints()
	local hover = group:CreateTexture(nil, "HIGHLIGHT")
	hover:SetPoint("TOPLEFT")
	hover:SetPoint("TOPRIGHT")
	hover:SetHeight(GROUP_HEAD)
	hover:SetColorTexture(1, 1, 1, 0.06)
	group.edges = {}
	for n, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
		{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = group:CreateTexture(nil, "BORDER")
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		if n <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
		group.edges[n] = edge
	end
	-- (Its small screen, the spot marked gold: the mockup's.)
	group.icon = group:CreateTexture(nil, "ARTWORK")
	group.icon:SetSize(ICON_W, ICON_H)
	group.icon:SetPoint("TOPLEFT", group, "TOPLEFT", GROUP_PAD + 1, -6)
	group.icon:SetColorTexture(0.32, 0.35, 0.4, 1)
	group.mark = group:CreateTexture(nil, "OVERLAY")
	group.name = group:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	group.name:SetPoint("LEFT", group.icon, "RIGHT", 6, 0)
	group.name.searchSkip = true
	group:SetScript("OnClick", function(self) onClick(self.spot) end)
	group:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(SpotName(self.spot), 1, 1, 1)
		GameTooltip:AddLine(self.spot == "all" and L["Picks every card type, to change their font at once."]
			or L["Picks every card type here, to change them all at once."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	group:SetScript("OnLeave", GameTooltip_Hide)
	return group
end
local function PaintGroup(group, spot, on, count)
	group.spot = spot
	group.back:SetColorTexture(on and 0.2 or 0.05, on and 0.16 or 0.05, on and 0.03 or 0.06, 0.85)
	for _, edge in ipairs(group.edges) do
		if on then edge:SetColorTexture(1, 0.82, 0, 1) else edge:SetColorTexture(0.2, 0.2, 0.22, 1) end
	end
	group.name:SetText(("%s |cff999999%d|r"):format(SpotName(spot), count))
	if on then group.name:SetTextColor(1, 0.82, 0) else group.name:SetTextColor(0.9, 0.9, 0.9) end
	-- (The mark: a bar along the top or bottom, a line low down for the
	-- lower third, a band across for a banner, a dash in the middle else.)
	local mark = group.mark
	mark:ClearAllPoints()
	mark:SetColorTexture(1, 0.82, 0, 1)
	if spot == "top" or spot == "bottom" then
		mark:SetPoint(spot == "top" and "TOPLEFT" or "BOTTOMLEFT", group.icon)
		mark:SetPoint(spot == "top" and "TOPRIGHT" or "BOTTOMRIGHT", group.icon)
		mark:SetHeight(3)
	elseif spot == "third" then
		mark:SetPoint("BOTTOMLEFT", group.icon, "BOTTOMLEFT", 2, 2)
		mark:SetSize(8, 2)
	elseif spot == "banner" then
		mark:SetPoint("LEFT", group.icon, "LEFT", 0, 0)
		mark:SetPoint("RIGHT", group.icon, "RIGHT", 0, 0)
		mark:SetHeight(3)
	elseif spot == "all" then -- (every spot: the whole small screen gold)
		mark:SetPoint("TOPLEFT", group.icon, "TOPLEFT", 2, -2)
		mark:SetPoint("BOTTOMRIGHT", group.icon, "BOTTOMRIGHT", -2, 2)
	else
		mark:SetPoint("CENTER", group.icon, "CENTER", 0, 0)
		mark:SetSize(8, 3)
	end
end
-- A type's name as a chip in its color (the panel's line of them).
local function TypeChipFrame(parent)
	local chip = CreateFrame("Frame", nil, parent)
	chip:SetHeight(18)
	chip.back = chip:CreateTexture(nil, "BACKGROUND")
	chip.back:SetAllPoints()
	chip.back:SetColorTexture(0.1, 0.1, 0.11, 0.95)
	chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	chip.text:SetPoint("CENTER")
	chip.text.searchSkip = true
	return chip
end
-- Events (2026-11-23; as the mockup the user picked, 2026-12-11): the card
-- type tiles in their spots' groups, a panel under them with what the
-- picked type's or spot's settings change, then one list of their cards, a
-- row for each as the Scenes page's: its tick, name and situation, and
-- chips (its card type in that type's color, its own settings over the
-- type, and where it shows when not everywhere), an arrow to give it
-- another type, and its settings in a drawer under it (When: its Show in
-- row; Style: the one it starts from, Style, Sounds and Test). (Before: a
-- preview, and a folder tab for each situation, each a switch for its
-- cards; before that, a section per card type.)
function ns.CreateCardsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	CardTabs(content, title, 1)
	local intro = kit.PageIntro(content, title,
		L["Cards that put words on your screen for moments like fights, zones and duels."])
	local switch = kit.PageSwitch(content, "cards", L["Enable Page"],
		L["Turns all cards on or off."], intro)
	-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
	local function MakeBody()
		local stack = kit.Stack(switch, "check")
		kit.RecordKey(content, "cardThirdX") -- (the lower third's spot, moved in Edit Mode: Reset puts it back)
		kit.RecordKey(content, "cardThirdY")
		stack:Header(content, L["Card Types"])
		local grid = ns.GRID_KIT
		local columns = ns.FRAME_COLUMNS
		-- (Every event, in the situations' order (Cards.lua's groups), each
		-- row's name followed by its situation's: one list since 2026-12-11,
		-- showing the picked type's or spot's. groups: each situation's.)
		local groups, items = {}, {}
		local rowList -- (the list of the picked type's or spot's cards)
		local Repaint -- (the tiles, the panel and the list, after a type's picked or given)
		local Reveal -- (an event's row brought into the list: its type picked)
		-- (An event given another type: the tiles and list follow, its row
		-- flashed, its new type picked if the list held its old one only.)
		local function Moved(id)
			kit.Refresh()
			Repaint()
			if rowList then rowList:Flash(id) end -- (its type picked first if need be: Reveal)
		end
		local function SetBase(id, value)
			ns.GetDB()["cardBase_" .. id] = value
			Moved(id)
		end
		for _, event in ipairs(ns.CardEventsGrouped()) do
			local group = groups[#groups]
			if not group or group.name ~= event.group then
				group = { name = event.group, items = {} }
				groups[#groups + 1] = group
			end
			local id, key, alwaysKey = event.id, "card:" .. event.id, "cardAlways_" .. event.id
			local opts = event.fight and FIGHT_OPTS or STORY_OPTS
			local function Key() return key end
			local function SetAlways(value) ns.GetDB()[alwaysKey] = value end
			local parts = ns.ListRowParts(Key, columns, nil, SetAlways, opts)
			-- (What the page's Reset puts back.)
			kit.RecordKey(content, alwaysKey)
			kit.RecordKey(content, "cardBase_" .. id)
			for _, list in ipairs(ROW_LISTS) do
				kit.RecordKey(content, list)
				grid.RecordRow(content, list, key)
			end
			local item = {
				id = id, label = L[event.name], on = event.on, suffix = L[event.group],
				-- (Its own settings over its type named in its tip: the "+2 own" chip's meaning.)
				tip = function()
					local own, tip = OwnNames(id), L[TIPS[id]]
					if #own > 0 then
						tip = tip .. "\n\n" .. L["Its own settings over its card type: %s."]:format(table.concat(own, ", "))
					end
					return tip
				end,
				onTip = L["Shows this card."],
				dim = function()
					return not (ns.GetDB()[event.on] and (not event.needs or ns.GetDB()[ns.CARD_BY_ID[event.needs].on]))
				end,
				menuTip = L["Moves this card to another card type."],
				menu = MenuUtil and MenuUtil.CreateContextMenu and function(button)
					ns.ContextMenu(button, function(_, root)
						for _, choice in ipairs(StyleChoices(id)) do
							if choice.title then
								ns.MenuTitle(root, choice.title) -- (each spot's name over its types: StyleChoices)
							else
								root:CreateRadio(choice.text, function() return ns.GetDB()["cardBase_" .. id] == choice.value end,
									function() SetBase(id, choice.value) end)
							end
						end
					end)
				end or nil,
				chips = function()
					local db = ns.GetDB()
					local own = OwnNames(id)
					-- (Its card type first, in the type's color; then for a follower
					-- whose it follows, and its own settings over the type, named:
					-- "Own: Size, Font", the mockup's, 2026-12-11.)
					local base = ns.CardBase(id)
					local style = ns.CARD_STYLE_BY_ID[base]
					local list = { { style and L[style.name] or L["Lower third"], TypeChip(base) } }
					if event.parent and (db["cardBase_" .. id] or "follow") == "follow" then
						list[#list + 1] = { BaseName(id), ns.ROW_CHIP.plain }
					end
					if #own > 0 then
						-- (Two named at most, so the chip fits: its tip names them all.)
						local words = #own > 2 and ("%s, %s +%d"):format(own[1], own[2], #own - 2) or table.concat(own, ", ")
						list[#list + 1] = { L["Own: %s"]:format(words), ns.ROW_CHIP.gold }
					end
					local rule = db.frameRules and db.frameRules[key]
					if type(rule) == "string" and rule:find("%S") then
						list[#list + 1] = { rule, ns.ROW_CHIP.when }
					elseif not db[alwaysKey] then
						local names = {}
						for c = 2, #columns do
							if not opts.omit[columns[c][3]] and columns[c][2](key) then names[#names + 1] = columns[c][1] end
						end
						if opts.quiet and ns.IsQuietShowOn(key) then names[#names + 1] = L["Out of combat"] end
						list[#list + 1] = #names == 0 and { L["Never"], ns.ROW_CHIP.never }
							or { table.concat(names, ", "), ns.ROW_CHIP.when }
					end
					return list
				end,
				lines = {
					{ name = L["When"], build = function(drawer, At)
						local layout = { groups = event.fight and { ns.GRID_LOCATION } or { ns.GRID_COMBAT, ns.GRID_LOCATION },
							edit = true }
						At(ns.GridRow(grid, drawer, 0, layout, {
							band = 1,
							always = { isOn = function() return ns.GetDB()[alwaysKey] and true or false end, set = SetAlways,
								tip = L["Shows everywhere, so the other columns don't change anything."] },
							menus = parts.menus,
							rule = { key = Key, label = function() return L[event.name] end, grid = parts.grid,
								words = parts.words, apply = parts.apply },
						}))
					end },
					{ name = L["Style"], build = function(drawer, At)
						local base = kit.Dropdown(drawer, BaseField(id), function() return StyleChoices(id) end, 170,
							function() Moved(id) end)
						if base then
							At(base)
							kit.Tooltip(base, L["The card type this card starts from."])
						end
						-- (Buttons to it on the Settings, Style and Sounds tabs.)
						for n, link in ipairs({ { L["Settings"], "Card Settings",
							L["Opens the Settings tab with this event picked."] },
							{ L["Style"], "Card Style", L["Opens the Style tab with this event picked."] },
							{ L["Sounds"], "Card Sounds", L["Opens the Sounds tab with this event picked."] } }) do
							-- (Sleeping bag plays no sound: no Sounds button, its place left empty.)
							if not (id == "sleepBag" and link[2] == "Card Sounds") then
								local button = ns.PanelButton(drawer)
								button:SetSize(70, 22)
								button:SetText(link[1])
								At(button, ns.ROW_LIST_LABEL_W + 180 + (n - 1) * 76)
								kit.Tooltip(button, link[3])
								button:SetScript("OnClick", function()
									CARD.now = id
									ns.ShowHubPage(link[2])
								end)
							end
						end
						local test = ns.PanelButton(drawer)
						test:SetSize(60, 22)
						test:SetText(L["Test"])
						At(test, ns.ROW_LIST_LABEL_W + 408)
						kit.Tooltip(test, ns.CardSequences[id]
							and L["Shows each of its cards in turn; close the settings to see them."]
							or L["Shows its card now, to see how it looks (close the settings to see it)."])
						test:SetScript("OnClick", function() ns.CardTest(id) end)
						TestStops(test, function() return id end)
					end },
				},
			}
			group.items[#group.items + 1] = item
			items[#items + 1] = item
		end
		-- The card type tiles (TypeTile) in their spots' groups (SpotGroup),
		-- a panel under them saying what the picked type's or spot's settings
		-- change, then one list of their cards: the mockup the user picked,
		-- 2026-12-11. The type picked, or a whole spot (then picked is its
		-- first type), kept while the game runs (CARD.pick, CARD.spot).
		local picked = CARD.pick or "danger"
		local spot = CARD.spot
		local ownOnly = false -- ("Show which": the list cut to the cards keeping their own)
		local ownSet = {} -- (those cards, by id: RefreshPanel)
		local tiles, spotGroups = {}, {}
		local tileBox = CreateFrame("Frame", nil, content)
		tileBox:SetSize(GROUPS_W, TILE_H)
		tileBox.pageSwitch = false
		stack:Add(tileBox, "label")
		local Pick, PickSpot
		-- (What the list and the panel follow: the picked type, or every type
		-- in the picked spot.)
		local spotOf = {} -- (each listed type's spot, as Repaint last read them)
		local function InScope(style)
			if spot == "all" then return true end
			if spot then return (spotOf[style] or SpotOf(style)) == spot end
			return style == picked
		end
		-- (No preview since 2026-12-11, the user: "Drop the preview". Before,
		-- a jumbotron of each type's card beside the picked type's settings.)
		-- The panel under the tiles (the mockup's), as wide as them: its header
		-- names what its settings change, "changes this card type only" or
		-- "changes all 4 types here" with the types as chips (the user, of the
		-- mockups: "settings and if it just for that one type card or not" was
		-- the confusing part). In a bar the words' size is the bar's share
		-- (Letterbox scale: CombatVision.lua sizes them off the bar, Size only
		-- counting with the letterbox 0 tall), else Size; then Font. A setting
		-- the spot's types differ in says Mixed till it's moved. Each writes
		-- each type's own setting, as the Card Types tab does: nothing new is
		-- saved. Under them how many cards keep their own, "Show which" cutting
		-- the list to them. (Its controls have no setting of their own: left
		-- out of /cine find and the page search; the Card Types tab's are found.)
		local PAD, NAME_W = 10, 120
		local scopeTypes = {} -- (the picked type, or the spot's types in the tiles' order: Repaint)
		local RefreshPanel, RetouchTiles
		local function Bar()
			local where = spot or spotOf[picked] or SpotOf(picked)
			return where == "top" or where == "bottom"
		end
		local function Mixed(field)
			local first
			for n, style in ipairs(scopeTypes) do
				local value = tostring(ns.CardStyleRaw(style, field))
				if n == 1 then first = value elseif value ~= first then return true end
			end
			return false
		end
		local function SetAll(field, value)
			local db = ns.GetDB()
			for _, style in ipairs(scopeTypes) do db[ns.CardStyleKey(field, style)] = value end
		end
		-- (A slider moved or a font picked: the panel's words and the tiles'
		-- marks again, not the list: it says nothing of a type's look.)
		local function Changed()
			RefreshPanel()
			RetouchTiles()
		end
		local panel = CreateFrame("Frame", nil, content)
		panel:SetSize(GROUPS_W, 120)
		panel.pageSwitch = false
		-- (No fill: it sits on the game's own window as the page does, a thin
		-- grey edge round it. The user, 2026-12-11, of its brown fill and gold
		-- edge: "i dont like this background color".)
		for n, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
			{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
			local edge = panel:CreateTexture(nil, "BORDER")
			edge:SetPoint(side[1])
			edge:SetPoint(side[2])
			if n <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
			edge:SetColorTexture(0.3, 0.3, 0.32, 1)
		end
		stack:Add(panel, "label")
		local title = kit.Label(panel, "GameFontNormal", "")
		title:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD - 2)
		title.searchSkip = true
		local scope = kit.Label(panel, "GameFontDisableSmall", "")
		scope:SetPoint("LEFT", title, "RIGHT", 6, 0)
		scope.searchSkip = true
		local chips = {}
		local line = kit.Label(panel, "GameFontHighlightSmall", "") -- (a type's line, saying where it shows)
		line:SetWidth(GROUPS_W - 2 * PAD)
		line:SetJustifyH("LEFT")
		line.searchSkip = true
		-- (A type picked: Test and Edit card type at the header's right.)
		local edit = ns.PanelButton(panel)
		edit:SetSize(130, 22)
		edit:SetText(L["Edit card type"])
		edit:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -PAD + 2)
		kit.Tooltip(edit, L["Opens the Card Types tab with this type picked."])
		edit:SetScript("OnClick", function()
			CARD.style = picked
			-- (In the Style hub since 2026-11-17: ShowHubPage stays in this one.)
			ns.OpenOptions("Card Styles")
		end)
		local test = ns.PanelButton(panel)
		test:SetSize(70, 22)
		test:SetText(L["Test"])
		test:SetPoint("RIGHT", edit, "LEFT", -6, 0)
		kit.Tooltip(test, L["Plays a card of this type on your screen."])
		test:SetScript("OnClick", function()
			local id = TypeSample(picked)
			local card = ns.CardSample(id)
			if id == "zone" and not card.name then card.name = GetRealZoneText and GetRealZoneText() or "Darkshore" end
			card.look = ns.CardStyleLook(picked, id)
			ns.Cards.Fire(id, card, true)
		end)
		-- Its rows: a name at the left, the control after it.
		local function RowName(text)
			local name = kit.Label(panel, "GameFontHighlight", text)
			name.searchSkip = true
			return name
		end
		local function PanelSlider(field, minV, maxV, scale, fmt, tip)
			local slider = kit.Slider(panel, {
				get = function() return tonumber(scopeTypes[1] and ns.CardStyleRaw(scopeTypes[1], field)) or minV / scale end,
				set = function(value) SetAll(field, value) end,
			}, "", minV, maxV, 1, function(value)
				return Mixed(field) and L["Mixed"] or fmt:format(value)
			end, scale, Changed)
			slider.valueOnly = true
			slider:SetWidth(300)
			slider.title:ClearAllPoints()
			slider.title:SetPoint("LEFT", slider, "RIGHT", 12, 0)
			slider.searchLabel, slider.searchEdges = nil, nil
			slider.title.searchSkip = true
			kit.Tooltip(slider, tip)
			return slider
		end
		local sizeName = RowName("")
		local scaleSlider = PanelSlider("BarScale", 20, 100, 100, "%d%%",
			L["The words' size, as a share of the letterbox bar's height."])
		local sizeSlider = PanelSlider("Size", 14, 140, 1, "%d",
			L["How big the words are (a bar's cards: with no letterbox up)."])
		local barSizeName = RowName(L["Size"])
		-- (Card Vision's Reset puts back what this panel changes, each type's;
		-- the Card Types tab records them for its own page too.)
		for _, field in ipairs({ "Size", "BarScale", "Font" }) do
			for _, style in ipairs(ns.CARD_STYLES) do kit.RecordKey(content, ns.CardStyleKey(field, style.id)) end
		end
		local fontName = RowName(L["Font"])
		-- (The fonts as the Card Types tab lists them: General's, then each.
		-- Style left out, no font list: no Font here.)
		local fontDrop = ns.StyleFontChoices and kit.Dropdown(panel, {
			get = function()
				if Mixed("Font") then return "mixed" end
				return scopeTypes[1] and ns.CardStyleRaw(scopeTypes[1], "Font")
			end,
			set = function(value) if value ~= "mixed" then SetAll("Font", value) end end,
		}, function()
			local list = {}
			if Mixed("Font") then list[1] = { value = "mixed", text = L["Mixed"] } end
			local general = ns.GeneralStyleValue and ns.GeneralStyleValue("cardFont")
			if general ~= nil then
				list[#list + 1] = { value = "general", text = ns.SharedStyleSource("cardFont") .. " (" .. ns.StyleFontName(general) .. ")" }
			end
			for _, choice in ipairs(ns.StyleFontChoices()) do list[#list + 1] = choice end
			return list
		end, 220, Changed) -- (160 cut "Visions Style (The game's)" short: q4dcc's shots)
		if fontDrop then
			kit.Tooltip(fontDrop, L["The words' font."])
		else
			fontName:Hide()
		end
		local own = kit.Label(panel, "GameFontHighlightSmall", "")
		own:SetTextColor(0.9, 0.78, 0.48)
		own.searchSkip = true
		-- ("Show which": the list cut to the cards keeping their own; again, all.)
		local which = CreateFrame("Button", nil, panel)
		which:SetHeight(16)
		which.text = which:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		which.text:SetPoint("LEFT")
		which.text:SetTextColor(0.45, 0.72, 1)
		which.text.searchSkip = true
		which.searchSkip = true
		which:SetScript("OnClick", function()
			ownOnly = not ownOnly
			RefreshPanel()
			if rowList then rowList.Refresh() end
		end)
		kit.Tooltip(which, L["Shows only the cards keeping their own settings below, or all of them again."])
		local note = kit.Label(panel, "GameFontDisableSmall",
			L["Same as changing each type's own settings: picking one type shows the new value too."])
		note:SetWidth(GROUPS_W - 2 * PAD)
		note:SetJustifyH("LEFT")
		note.searchSkip = true
		-- (Laid out top down, each part at its height: its words decide them.)
		local function At(region, x, top)
			region:ClearAllPoints()
			region:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -top)
		end
		local function Height(region, least)
			return math.max(least, math.ceil(region:GetStringHeight() or 0))
		end
		function RefreshPanel()
			local cards = 0
			for _, style in ipairs(scopeTypes) do cards = cards + #ns.CardStyleUsers(style) end
			local info = not spot and ns.CARD_STYLE_BY_ID[picked]
			title:SetText(spot and SpotName(spot) or (info and L[info.name] or tostring(picked)))
			if not spot then
				scope:SetText(L["· changes this card type only (%d cards)"]:format(cards))
			elseif spot == "all" then
				scope:SetText(L["· changes every card type (%d types, %d cards)"]:format(#scopeTypes, cards))
			elseif #scopeTypes == 1 then
				scope:SetText(L["· changes its one type here (%d cards):"]:format(cards))
			else
				scope:SetText(L["· changes all %d types here (%d cards):"]:format(#scopeTypes, cards))
			end
			test:SetShown(not spot)
			edit:SetShown(not spot)
			-- (The spot's types as chips after the header, a new line once
			-- one doesn't fit.)
			local top = PAD
			local x = PAD + math.ceil(title:GetStringWidth() or 0) + 6 + math.ceil(scope:GetStringWidth() or 0) + 8
			-- (Every type picked: no chips, the tiles all lit say which.)
			local chipped = spot and spot ~= "all"
			for c, style in ipairs(chipped and scopeTypes or {}) do
				local chip = chips[c] or TypeChipFrame(panel)
				chips[c] = chip
				local kind = ns.CARD_STYLE_BY_ID[style]
				chip.text:SetText(kind and L[kind.name] or tostring(style))
				chip.text:SetTextColor(TypeColor(style))
				local w = math.ceil(chip.text:GetStringWidth() or 0) + 12
				if x + w > GROUPS_W - PAD then x, top = PAD, top + 22 end
				chip:SetWidth(w)
				At(chip, x, top)
				chip:Show()
				x = x + w + 4
			end
			for c = (chipped and #scopeTypes or 0) + 1, #chips do chips[c]:Hide() end
			top = top + 26
			-- (A type's line, where it shows: a type picked.)
			line:SetShown(not spot)
			if not spot then
				line:SetText(L[TYPE_LINES[picked] or "A ready-made card type."])
				At(line, PAD, top)
				top = top + Height(line, 12) + 10
			end
			-- Size (or Letterbox scale, in a bar), then Font.
			-- (Every type picked: Font alone. Bars size by Letterbox scale, the
			-- rest by Size: no one size setting for all, the user 2026-12-11:
			-- "if anything just to change font".)
			-- (A bar's types: Letterbox scale, then Size too, what they use with
			-- no letterbox up: in the lower third or screen center, or a bar of
			-- their own, CombatVision.lua. The release review, 2026-12-11.)
			local all = spot == "all"
			local bar = Bar()
			local slider = bar and scaleSlider or sizeSlider
			scaleSlider:SetShown(bar and not all)
			sizeSlider:SetShown(not all)
			sizeName:SetShown(not all)
			barSizeName:SetShown(bar and not all)
			if not all then
				sizeName:SetText(bar and L["Letterbox scale"] or L["Size"])
				At(sizeName, PAD, top + 2)
				slider:ClearAllPoints()
				slider:SetPoint("LEFT", sizeName, "LEFT", NAME_W, 0)
				slider:Refresh()
				top = top + 30
				if bar then
					At(barSizeName, PAD, top + 2)
					sizeSlider:ClearAllPoints()
					sizeSlider:SetPoint("LEFT", barSizeName, "LEFT", NAME_W, 0)
					sizeSlider:Refresh()
					top = top + 30
				end
			end
			if fontDrop then
				At(fontName, PAD, top + 6)
				fontDrop:ClearAllPoints()
				fontDrop:SetPoint("LEFT", fontName, "LEFT", NAME_W - 16, 0)
				if fontDrop.Refresh then fontDrop:Refresh() end
				top = top + 34
			end
			-- How many cards keep their own (of these two), and Show which.
			for id in pairs(ownSet) do ownSet[id] = nil end
			local parts = {}
			local fontField = { "Font", L["Font"] }
			local sizeField = { "Size", L["Size"] }
			local fields = all and { fontField } -- (no size row: Font's own alone)
				or bar and { { "BarScale", L["Letterbox scale"] }, sizeField, fontField }
				or { sizeField, fontField }
			-- (One list for every field: a slider's drag repaints the panel.)
			local grouped = ns.CardEventsGrouped()
			for _, field in ipairs(fields) do
				local n = 0
				for _, event in ipairs(grouped) do
					if InScope(ns.CardBase(event.id)) and ns.CardIsOwn(event.id, field[1]) then
						n = n + 1
						ownSet[event.id] = true
					end
				end
				if n > 0 then parts[#parts + 1] = L["%d keep their own %s"]:format(n, field[2]) end
			end
			if #parts == 0 then ownOnly = false end
			own:SetShown(#parts > 0)
			which:SetShown(#parts > 0)
			if #parts > 0 then
				own:SetText(table.concat(parts, ", ") .. ".")
				At(own, PAD, top)
				which.text:SetText(ownOnly and L["Show all"] or L["Show which"])
				which:SetWidth(math.ceil(which.text:GetStringWidth() or 0) + 4)
				which:ClearAllPoints()
				which:SetPoint("LEFT", own, "RIGHT", 8, 0)
				top = top + 20
			end
			-- (Same as each type's own: a spot picked.)
			note:SetShown(spot ~= nil)
			if spot then
				At(note, PAD, top + 2)
				top = top + Height(note, 12) + 6
			end
			panel:SetHeight(top + PAD)
		end

		function Pick(style)
			if not style then return end
			picked, spot, ownOnly = style, nil, false
			CARD.pick, CARD.spot = style, nil
			Repaint()
		end
		-- (picked: the spot's first type.)
		function PickSpot(key)
			local first
			for _, section in ipairs(TypeSections()) do
				if key == "all" or SpotOf(section.key) == key then first = section.key break end
			end
			if not first then return end
			picked, spot, ownOnly = first, key, false
			CARD.pick, CARD.spot = first, key
			Repaint()
		end

		-- The list under the panel: every event, the picked type's or spot's
		-- shown (in the situation tabs' place, 2026-12-11), each row's
		-- situation after its name. A row found or flashed of another type
		-- picks that type first; one Show which hides, shows all again.
		rowList = ns.RowList(kit, content, items, { fitTo = content,
			shown = function(id) return InScope(ns.CardBase(id)) and (not ownOnly or ownSet[id] == true) end,
			reveal = function(id) Reveal(id) end })
		rowList.pageSwitch = false
		stack:Add(rowList, "label")
		function Reveal(id)
			if not id then return end
			local base = ns.CardBase(id)
			if not InScope(base) then
				Pick(base)
			elseif ownOnly and not ownSet[id] then
				ownOnly = false
				Repaint()
			end
		end

		function Repaint()
			-- (A type no event uses any more has no tile: the first one picked.)
			local sections, found = TypeSections(), false
			for _, section in ipairs(sections) do
				if section.key == picked then found = true end
			end
			if not found and sections[1] then
				picked = sections[1].key
				CARD.pick = picked
			end
			-- Each type in its spot's group (a type moved to another place on the
			-- Card Types tab goes with it), the groups side by side in SPOTS'
			-- order, a new row once one doesn't fit.
			local bySpot = {}
			for _, section in ipairs(sections) do
				local key = SpotOf(section.key)
				spotOf[section.key] = key
				bySpot[key] = bySpot[key] or {}
				table.insert(bySpot[key], section)
			end
			if spot and spot ~= "all" and not bySpot[spot] then -- (no type there any more: back to the one picked)
				spot = nil
				CARD.spot = nil
			end
			local level = tileBox:GetFrameLevel()
			local x, y, rowH, placed, shownGroups = 0, 0, 0, 0, {}
			for _, each in ipairs(SPOTS) do
				local key, list = each[1], bySpot[each[1]]
				if list then
					local group = spotGroups[key] or SpotGroup(tileBox, function(which) PickSpot(which) end)
					spotGroups[key] = group
					shownGroups[key] = true
					local cards = 0
					for _, section in ipairs(list) do cards = cards + #section.ids end
					PaintGroup(group, key, spot == key or spot == "all", cards)
					-- (Each tile as wide as its name and count, TILE_W at least:
					-- French's "Bandeau défilant 10" ran into Triomphe's and
					-- Répit's, the Menu Lab 2026-12-11. Measured as the tiles are
					-- painted, with the page's refresh.)
					local tileX = GROUP_PAD
					for _, section in ipairs(list) do
						placed = placed + 1
						local tile = tiles[placed] or TypeTile(tileBox, function(style) Pick(style) end)
						tiles[placed] = tile
						-- (In its group: drawn over it, and the group's no control
						-- beside it, the kit's r:Overlaps.)
						tile:SetParent(group)
						tile:SetFrameLevel(level + 3)
						PaintTile(tile, section.key, not spot and section.key == picked, #section.ids, spot == key or spot == "all")
						local tileW = math.max(TILE_W, math.ceil((tile.name:GetStringWidth() or 0) + 8))
						tile:SetWidth(tileW)
						tile:ClearAllPoints()
						tile:SetPoint("TOPLEFT", group, "TOPLEFT", tileX, -GROUP_HEAD)
						tile:Show()
						tileX = tileX + tileW + TILE_GAP
					end
					-- (As wide as its tiles, or its icon and name if wider: Lower
					-- third's one tile ran its name into Banner, the Menu Lab.)
					local w = math.max(tileX - TILE_GAP + GROUP_PAD,
						math.ceil(GROUP_PAD + 1 + ICON_W + 6 + (group.name:GetStringWidth() or 0) + GROUP_PAD + 2))
					local h = GROUP_HEAD + TILE_H + GROUP_PAD
					if x > 0 and x + w > GROUPS_W then
						x, y = 0, y + rowH + GROUP_ROW_GAP
						rowH = 0
					end
					group:SetFrameLevel(level + 1)
					group:ClearAllPoints()
					group:SetPoint("TOPLEFT", tileBox, "TOPLEFT", x, -y)
					group:SetSize(w, h)
					group:Show()
					x = x + w + GROUP_GAP
					rowH = math.max(rowH, h)
				end
			end
			for m = placed + 1, #tiles do tiles[m]:Hide() end
			for key, group in pairs(spotGroups) do
				if not shownGroups[key] then group:Hide() end
			end
			-- (All card types: a group's header alone, after the groups; every
			-- type picked at once, for one Font. The user, 2026-12-11.)
			local allGroup = spotGroups.all or SpotGroup(tileBox, function(which) PickSpot(which) end)
			spotGroups.all = allGroup
			local total = 0
			for _, section in ipairs(sections) do total = total + #section.ids end
			PaintGroup(allGroup, "all", spot == "all", total)
			local allW = math.ceil(GROUP_PAD + 1 + ICON_W + 6 + (allGroup.name:GetStringWidth() or 0) + GROUP_PAD + 2)
			if x > 0 and x + allW > GROUPS_W then
				x, y = 0, y + rowH + GROUP_ROW_GAP
				rowH = 0
			end
			allGroup:SetFrameLevel(level + 1)
			allGroup:ClearAllPoints()
			allGroup:SetPoint("TOPLEFT", tileBox, "TOPLEFT", x, -y)
			allGroup:SetSize(allW, GROUP_HEAD)
			allGroup:Show()
			rowH = math.max(rowH, GROUP_HEAD)
			tileBox:SetHeight(math.max(1, y + rowH))
			-- The panel: the picked type, the picked spot's types, or all.
			for i = #scopeTypes, 1, -1 do scopeTypes[i] = nil end
			if spot == "all" then
				for _, each in ipairs(SPOTS) do
					local list = bySpot[each[1]]
					if list then
						for _, section in ipairs(list) do scopeTypes[#scopeTypes + 1] = section.key end
					end
				end
			elseif spot then
				for _, section in ipairs(bySpot[spot]) do scopeTypes[#scopeTypes + 1] = section.key end
			else
				scopeTypes[1] = picked
			end
			RefreshPanel()
			if rowList then rowList.Refresh() end
		end
		-- (The tiles' marks again, a type's Size changed: no new layout.)
		function RetouchTiles()
			for _, tile in ipairs(tiles) do
				if tile:IsShown() then PaintTile(tile, tile.style, tile.on, tile.count, tile.inSpot) end
			end
		end
		-- (An event's row shown, opened, scrolled to and flashed, its type
		-- picked first if need be: Dev/PvpCardTest.lua, Dev/CardPageTest.lua.)
		function ns.CardEventFlash(id)
			rowList:Flash(id)
		end
		-- (What the page test reads: the tiles, the list, the type or spot
		-- picked and the panel's parts.)
		ns.cardEventsPage = { tiles = tiles, list = rowList, items = items, groups = groups,
			Pick = function(style) Pick(style) end, Picked = function() return picked end,
			spotGroups = spotGroups, PickSpot = function(key) PickSpot(key) end, Spot = function() return spot end,
			SpotOf = SpotOf, StyleChoices = StyleChoices, panel = panel, OwnOnly = function() return ownOnly end,
			Shown = function(id) return InScope(ns.CardBase(id)) and (not ownOnly or ownSet[id] == true) end,
			-- (What the panel's Font dropdown does with a font picked: tests.)
			SetAll = function(field, value) SetAll(field, value) Changed() end,
			parts = { title = title, scope = scope, chips = chips, line = line, sizeName = sizeName, barSizeName = barSizeName,
				scale = scaleSlider,
				size = sizeSlider, fontName = fontName, font = fontDrop, own = own, which = which, note = note,
				test = test, edit = edit } }

		canvas:SetScript("OnShow", kit.PageShown(function()
			kit.Refresh()
			Repaint()
		end, content))
		Repaint()

		-- (/cine debug cardpage: its height, the scroll, and the lowest shown
		-- widgets, to find what stretches its scroll: 600 past its last row in
		-- the game, the sticky jumbotron let go as it fitted again, 2026-11-18.
		-- Printed and logged.)
		function ns.CardPageDepth()
			local top = content:GetTop()
			if not top then ns.Print("Card Vision: not laid out yet (open its Events tab first)") return end
			local function Say(text)
				ns.Print(text)
				ns.Log("cardpage", text)
			end
			local found = {}
			local function Consider(object, path)
				if object.IsShown and object:IsShown() and object.GetBottom and object:GetBottom() then
					found[#found + 1] = { top - object:GetBottom(), path, object }
				end
			end
			local function Named(object)
				local text = object.GetText and object:GetText()
				return (object:GetName() or object:GetObjectType()) .. (text and (" '" .. tostring(text):sub(1, 30) .. "'") or "")
			end
			for c, child in ipairs({ content:GetChildren() }) do
				local name = c .. " " .. Named(child)
				Consider(child, name)
				if child:IsShown() then
					for g, grand in ipairs({ child:GetChildren() }) do Consider(grand, name .. " > " .. g .. " " .. Named(grand)) end
					for _, region in ipairs({ child:GetRegions() }) do Consider(region, name .. " > " .. Named(region)) end
				end
			end
			for _, region in ipairs({ content:GetRegions() }) do Consider(region, Named(region)) end
			table.sort(found, function(a, b) return a[1] > b[1] end)
			local scroll = content:GetParent()
			Say(("Card Vision: content %.0f tall, list %.0f, panel %.0f, scroll %s of %s, view %s; %d shown")
				:format(content:GetHeight(), rowList:GetHeight(), panel:GetHeight(),
				scroll.GetVerticalScroll and ("%.0f"):format(scroll:GetVerticalScroll()) or "-",
				scroll.GetVerticalScrollRange and ("%.0f"):format(scroll:GetVerticalScrollRange()) or "-",
				scroll.GetHeight and ("%.0f"):format(scroll:GetHeight()) or "-", #found))
			for i = 1, math.min(10, #found) do
				local f = found[i]
				local w, h = f[3]:GetSize()
				Say(("  %.0f down: %s (%.0f x %.0f)"):format(f[1], f[2], w or 0, h or 0))
			end
		end
	end
	ns.LazyPageBody(canvas, "Card Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card Vision")
end

-- What a page builds for each event, shown only while it's the one picked
-- (Now()): Part(id, build) then Finish() once the page is built. Each part
-- starts where the first began. A control that shows and hides itself
-- (ownVisibility) is left to do so on its event. A search match on a part's
-- control picks its event first (ShowMatch's openSection): /cine find
-- cardDepartureLineEdges opened the page on Entering combat, the glow on an
-- empty spot, 2026-11-25.
-- groups: the parts aren't each an event's (the Style tab's two grids).
local function Parts(kit, content, stack, Now, groups)
	local owner, hidden, start = {}, {}, nil
	local function Each(fn)
		for _, object in ipairs({ content:GetChildren() }) do fn(object) end
		for _, object in ipairs({ content:GetRegions() }) do fn(object) end
	end
	local parts = {}
	function parts.Part(id, build)
		if start then stack:Continue(start[1], start[2]) else start = { stack.last, stack.kind } end
		local before = {}
		Each(function(object) before[object] = true end)
		build()
		Each(function(object)
			if not before[object] then
				owner[object] = id
				if not (groups or object.openSection) then
					object.openSection = function()
						if Now() ~= id then
							CARD.now = id
							kit.Refresh()
						end
					end
				end
			end
		end)
	end
	function parts.Finish()
		local apply = CreateFrame("Frame", nil, content)
		apply:SetSize(1, 1)
		apply:Hide()
		apply.pageSwitch = false
		apply.Refresh = function()
			local now = Now()
			Each(function(object)
				local id = owner[object]
				if id == now then
					if hidden[object] then
						hidden[object] = nil
						if not object.ownVisibility then object:Show() end
					end
				elseif id and object:IsShown() then
					hidden[object] = true
					object:Hide()
				end
			end)
		end
		kit.AddControl(apply)
	end
	return parts
end

-- A row with an edit box for words (key: "" for none; the defaults shown
-- and kept as such in any language).
local function WordsRow(kit, content, stack, key, label, tip)
	local name = stack:Add(kit.Label(content, "GameFontHighlight", label), "label")
	name:SetSize(150, 22)
	local box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
	if ns.SkinEditBox then ns.SkinEditBox(box) end
	box:SetSize(180, 22)
	box:SetAutoFocus(false)
	box:SetMaxLetters(40)
	box:SetPoint("LEFT", name, "LEFT", 160, 0)
	kit.Tooltip(box, tip)
	kit.RecordKey(content, key)
	local default = ns.DEFAULTS[key]
	local function Save(self)
		local words = (self:GetText() or ""):match("^%s*(.-)%s*$")
		ns.GetDB()[key] = (default ~= "" and words == L[default]) and default or words
		self:ClearFocus()
	end
	box:SetScript("OnEnterPressed", Save)
	box:SetScript("OnEditFocusLost", Save)
	box:SetScript("OnEscapePressed", function(self)
		self:SetText(ns.CardWords(key))
		self:ClearFocus()
	end)
	box.Refresh = function(self)
		if not self:HasFocus() then self:SetText(default == "" and (ns.GetDB()[key] or "") or ns.CardWords(key)) end
	end
	kit.AddControl(box)
	return box
end

-- Style: an event's look (opened from its row).
function ns.CreateCardStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	local under = CardTop(kit, content, title, 2)
	local intro = kit.PageIntro(content, title,
		L["How this card looks."], under)
	local preview
	local function Changed()
		if preview then preview:Refresh() end
	end
	local switch = kit.PageSwitch(content, "cards", L["Enable Page"],
		L["Turns all cards on or off."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")

	-- The look's rows edit the picked event's own settings (showing what
	-- shows: its own, else what it follows; a change makes it its own).
	local isField = {}
	for _, field in ipairs(ns.CARD_FIELDS) do isField[field[1]] = true end
	local fields = {}
	local function FieldOf(key)
		local name = type(key) == "string" and key:match("^card(%u%w*)$")
		if not (name and isField[name]) then return key end
		fields[name] = fields[name] or {
			get = function() return ns.CardRaw(CARD.now, name) end,
			set = function(value) ns.GetDB()[ns.CardKey(name, CARD.now)] = value end,
		}
		return fields[name]
	end
	for _, field in ipairs(ns.CARD_FIELDS) do
		kit.RecordKey(content, ns.CardKey(field[1]))
		for _, event in ipairs(ns.CARD_EVENTS) do kit.RecordKey(content, ns.CardKey(field[1], event.id)) end
	end
	for _, event in ipairs(ns.CARD_EVENTS) do kit.RecordKey(content, "cardBase_" .. event.id) end
	local rows = ns.StyleRows(kit, content, stack, Changed, "cards", FieldOf)

	-- (The Sleeping bag line's: in the top bar, one plain line, whatever its
	-- card type says of those.)
	local lineLook
	local function PreviewLook()
		if CARD.now ~= "sleepBag" then return ns.CardLook(CARD.now) end
		lineLook = lineLook or ns.CardLookWith("sleepBag", { Place = "top", Style = "title", Anim = "fade", OffsetX = 0,
			OffsetY = 0, Caps = false, Stack = false, Pulse = 0, IconShow = false })
		return lineLook
	end
	preview = ns.MakeCardPreview(content, 480, CARD_PREVIEW_H, function() return CARD.now end, PreviewLook,
		JumboOpts(function() return CardSizeShare(nil, CARD.now) end))
	preview.pageSwitch = false
	LowPreview(preview)
	stack:Add(preview, "label")
	ns.StylePopout(preview, kit.Tooltip) -- (StylePages.lua)
	kit.AddControl(preview)
	local styleTest = ns.StylePreviewTest(preview, kit, L["Plays the card in the preview and on your screen."], function()
			preview:Refresh()
			ns.CardTest(CARD.now)
		end)
	TestStops(styleTest, function() return CARD.now end)

	-- The style the event starts from, and a button to change that style
	-- itself (the Card Types tab, it picked).
	local base = rows.Dropdown(L["Starts from"], { get = function() return ns.GetDB()["cardBase_" .. CARD.now] end,
		set = function(value) ns.GetDB()["cardBase_" .. CARD.now] = value end },
		function() return StyleChoices(CARD.now) end,
		L["The card type this card starts from."])
	if base then
		stack.last:SetSize(84, 30)
		base:SetWidth(170)
		local edit = ns.PanelButton(content)
		edit:SetSize(110, 22)
		edit:SetText(L["Edit card type"])
		edit:SetPoint("LEFT", base, "RIGHT", 10, 0)
		edit.pageSwitch = false
		kit.Tooltip(edit, L["Opens this card type on the Card Types tab: a change there is for every card using it."])
		edit:SetScript("OnClick", function()
			CARD.style = ns.CardBase(CARD.now)
			ns.OpenOptions("Card Styles") -- (another hub's: ShowHubPage stays in this one)
		end)
		-- How many it has of its own (each with a gold dot beside it), and all back.
		OwnLine(kit, content, edit, 12, 110, function() return #OwnNames(CARD.now) end, function(count)
			return count == 0 and L["None of its own"] or L["%d of its own"]:format(count)
		end, function()
			for _, group in ipairs(GROUPS) do Follow(CARD.now, group) end
		end, L["Resets this card's own settings so they come from its card type again."], Changed, rows.On)
	end

	-- The icon's own picture: a button after the Icon tick opening every icon
	-- the game has (IconBrowser.lua). Right-click: back to the event's own.
	local browser = ns.IconBrowser(canvas, function(key, icon)
		ns.GetDB()[key] = icon
		Changed()
		kit.Refresh()
	end)
	local function IconButton(after)
		local button = CreateFrame("Button", nil, content)
		button:SetSize(22, 22)
		button:SetPoint("LEFT", after.Text or after.text or after, "RIGHT", 10, 0)
		local border = button:CreateTexture(nil, "BACKGROUND")
		border:SetAllPoints()
		border:SetColorTexture(0.45, 0.38, 0.2, 1)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 2, -2)
		icon:SetPoint("BOTTOMRIGHT", -2, 2)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local hl = button:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints(icon)
		hl:SetColorTexture(1, 1, 1, 0.2)
		kit.Tooltip(button, L["Click to pick an icon; right-click to reset it."])
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetScript("OnClick", function(self, mouse)
			local key = ns.CardKey("Icon", CARD.now)
			if mouse == "RightButton" then
				ns.GetDB()[key] = "default"
				Changed()
				kit.Refresh()
				return
			end
			browser:Open(self, key, ns.CardLook(CARD.now).combatIconIn)
		end)
		button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
		button:SetScript("OnDisable", function(self) self:SetAlpha(0.4) end)
		button.Refresh = function()
			icon:SetTexture(ns.CardLook(CARD.now).combatIconIn)
		end
		kit.GreyUnless(button, function(db) return rows.On(db) and ns.CardRaw(CARD.now, "IconShow") end)
		kit.AddControl(button)
	end
	local own = {
		Is = function(group) return OwnGroup(CARD.now, group) end,
		Put = function(group) Follow(CARD.now, group) end,
		tip = L["This card's own setting; click to reset it."],
	}
	-- (Two grids, the picked card's shown: the Sleeping bag line's has only
	-- what it follows.)
	local parts = Parts(kit, content, stack, function() return CARD.now == "sleepBag" and "line" or "card" end, true)
	parts.Part("card", function() LookGrid(kit, content, stack, FieldOf, Changed, own, IconButton) end)
	if not ns.isRetail then -- (no such bag there)
		parts.Part("line", function() LookGrid(kit, content, stack, FieldOf, Changed, own, nil, true) end)
	end
	parts.Finish()

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content)) -- (its refresh plays the preview)
	end
	ns.LazyPageBody(canvas, "Card Style", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card Style", L["Card Vision"])
end

-- Card Types: a style picked from a dropdown and its look, for every card that
-- starts from it (each card's own settings over it).
function ns.CreateCardStylesPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	CardTabs(content, title, 2)
	local intro = kit.PageIntro(content, title,
		L["The card types that cards start from."])
	local preview
	local function Changed()
		if preview then preview:Refresh() end
	end
	local switch = kit.PageSwitch(content, "cards", L["Enable Page"],
		L["Turns all cards on or off."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")

	-- The look's rows edit the picked style (showing what shows: your change,
	-- else how it comes; a change is yours).
	local isField = {}
	for _, field in ipairs(ns.CARD_FIELDS) do isField[field[1]] = true end
	local fields = {}
	local function FieldOf(key)
		local name = type(key) == "string" and key:match("^card(%u%w*)$")
		if not (name and isField[name]) then return key end
		fields[name] = fields[name] or {
			get = function() return ns.CardStyleRaw(CARD.style, name) end,
			set = function(value) ns.GetDB()[ns.CardStyleKey(name, CARD.style)] = value end,
		}
		return fields[name]
	end
	for _, field in ipairs(ns.CARD_FIELDS) do
		for _, style in ipairs(ns.CARD_STYLES) do kit.RecordKey(content, ns.CardStyleKey(field[1], style.id)) end
	end
	local rows = ns.StyleRows(kit, content, stack, Changed, "cards", FieldOf)

	-- The settings changed from how the style comes, by the list's names.
	local function Changes(style)
		local names = {}
		for _, group in ipairs(GROUPS) do
			for _, field in ipairs(group[2]) do
				if ns.CardStyleIsOwn(style, field) then
					names[#names + 1] = L[group[1]]
					break
				end
			end
		end
		return names
	end
	-- The card it plays: the first one using it, else the zone's.
	local function Sample()
		local users = ns.CardStyleUsers(CARD.style)
		return users[1] and users[1].id or "zone"
	end

	-- What it shows: "Editing", the dropdown and a line saying which cards
	-- use it.
	local bar = CreateFrame("Frame", nil, content)
	bar:SetSize(480, 30)
	stack:Add(bar, "label")
	local editing = kit.Label(bar, "GameFontNormalLarge", L["Editing"])
	editing:SetPoint("LEFT", 2, 0)
	local barLine = kit.Label(bar, "GameFontHighlightSmall", "")
	barLine:SetWidth(320)
	barLine:SetJustifyH("LEFT")
	barLine:SetWordWrap(false)
	-- (Under their spot's names, as the Events tab's (2026-12-11). Built when
	-- the menu opens; ns.cardStylesPicker is what Tools/offline/cardspots.lua
	-- reads.)
	local function PickerChoices() return StyleChoices() end
	ns.cardStylesPicker = PickerChoices
	local picker = kit.Dropdown(content, { get = function() return CARD.style end,
		set = function(id) CARD.style = id end }, PickerChoices, 200, function() kit.Refresh() end)
	if picker then
		picker:SetPoint("LEFT", editing, "RIGHT", 12, 0)
		picker:SetFrameLevel(bar:GetFrameLevel() + 3)
		picker.pageSwitch = false
		kit.Tooltip(picker, L["The card type this tab shows and sets."])
		barLine:SetPoint("LEFT", picker, "RIGHT", 12, 0)
	else
		barLine:SetPoint("LEFT", editing, "RIGHT", 12, 0)
	end
	bar.pageSwitch = false
	bar.Refresh = function()
		local names = {}
		for _, event in ipairs(ns.CardStyleUsers(CARD.style)) do names[#names + 1] = L[event.name] end
		barLine:SetText(#names > 0 and L["Used by: %s"]:format("|cffffd100" .. table.concat(names, ", ") .. "|r")
			or L["No card uses it yet."])
	end
	kit.AddControl(bar)

	preview = ns.MakeCardPreview(content, 480, CARD_PREVIEW_H, Sample,
		function() return ns.CardStyleLook(CARD.style, Sample()) end,
		JumboOpts(function() return CardSizeShare(CARD.style) end))
	preview.pageSwitch = false
	LowPreview(preview)
	stack:Add(preview, "label")
	ns.StylePopout(preview, kit.Tooltip) -- (StylePages.lua)
	kit.AddControl(preview)
	ns.StylePreviewTest(preview, kit, L["Plays a card in this style in the preview and on your screen."], function()
			preview:Refresh()
			local id = Sample()
			local card = ns.CardSample(id)
			if id == "zone" and not card.name then card.name = GetRealZoneText and GetRealZoneText() or "Darkshore" end
			card.look = ns.CardStyleLook(CARD.style, id)
			ns.Cards.Fire(id, card, true)
		end)

	-- How many are changed from how it comes (each with a gold dot beside it),
	-- and all back.
	local function PutBack(group)
		local db = ns.GetDB()
		for _, field in ipairs(group[2]) do db[ns.CardStyleKey(field, CARD.style)] = "default" end
	end
	local ownRow = CreateFrame("Frame", nil, content)
	ownRow:SetSize(1, 22)
	stack:Add(ownRow, "label")
	OwnLine(kit, content, ownRow, 0, 200, function() return #Changes(CARD.style) end, function(count)
		return count == 0 and L["As it comes: nothing changed."] or L["%d changed"]:format(count)
	end, function()
		for _, group in ipairs(GROUPS) do PutBack(group) end
	end, L["Puts all your changes to this card type back to the defaults."], Changed, rows.On)

	LookGrid(kit, content, stack, FieldOf, Changed, {
		Is = function(group)
			for _, field in ipairs(group[2]) do
				if ns.CardStyleIsOwn(CARD.style, field) then return true end
			end
			return false
		end,
		Put = PutBack,
		tip = L["Changed from the card type; click to reset it."],
	})

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content)) -- (its refresh plays the preview)
	end
	ns.LazyPageBody(canvas, "Card Styles", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card Styles", L["Card Vision"])
end

-- Settings: what's an event's alone (opened from its row): when it fires,
-- its lines, its words.
function ns.CreateCardSettingsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	local under = CardTop(kit, content, title, 1)
	local intro = kit.PageIntro(content, title,
		L["This card's own settings and words."], under)
	local switch = kit.PageSwitch(content, "cards", L["Enable Page"],
		L["Turns all cards on or off."], intro)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local function Now() return CARD.now end

	-- What's each event's alone.
	local parts = Parts(kit, content, stack, Now)
	local function Check(key, label, tip, test)
		local check = stack:Add(kit.Check(content, key, label, tip), "check")
		if test then kit.GreyUnless(check, test) end
		return check
	end
	local function Header(text) stack:Header(content, text) end
	-- Zone's and Subzone's gap: one setting, on both their tabs.
	local function GapRow()
		local gap = stack:Add(kit.Slider(content, "storyZoneGap", L["Not again within"], 0, 30, 1, "%d s"), "slider")
		kit.Tooltip(gap, L["No new Zone or Subzone card for this long after one. Set to 0 to show one every time."])
	end
	-- In a fight (or just out of one): shown now, held till after, or not at
	-- all. (Not for the fight's own cards.)
	local function FightRow(id)
		if not (ns.CARD_BY_ID[id] and ns.CARD_BY_ID[id].inFight) then return end
		Header(L["In a fight"])
		local choice = kit.Dropdown(content, "cardFight_" .. id, List({
			{ "show", L["Show it now"] },
			{ "wait", L["Wait till after"], L["Waits until you've been out of the fight for 5 seconds."] },
			{ "skip", L["Skip it"], L["Not shown at all in a fight, or in the 5 seconds after one."] },
		}), 200)
		if choice then
			local name = stack:Add(kit.Label(content, "GameFontHighlight", L["In a fight:"]), "label")
			name:SetSize(150, 30)
			name:SetJustifyV("MIDDLE")
			choice:SetPoint("LEFT", name, "RIGHT", 4, 0)
			kit.Tooltip(choice, L["What this card does if it comes while you're in a fight, or in the 5 seconds " ..
				"after one."])
		end
	end
	parts.Part("combatIn", function()
		Header(L["Words"])
		WordsRow(kit, content, stack, "combatTextIn", L["Words:"],
			L["The words as you go into a fight; leave empty for none."])
	end)
	parts.Part("combatPvp", function()
		Header(L["Words"])
		WordsRow(kit, content, stack, "combatTextPvp", L["Words:"],
			L["The words as you go into a fight against players; leave empty for none."])
	end)
	parts.Part("combatOut", function()
		Header(L["Words"])
		WordsRow(kit, content, stack, "combatTextOut", L["Words:"],
			L["The words as you leave a fight; leave empty for none."])
		Header(L["When"])
		local minFight = stack:Add(kit.Slider(content, "combatMinFight", L["Not after fights under"], 0, 10, 1,
			"%d s"), "slider")
		kit.Tooltip(minFight, L["No card after fights shorter than this. Set to 0 for every fight."])
	end)
	parts.Part("boss", function()
		Header(L["When"])
		Check("combatBossPull", L["Boss pulled"], L["Shows the boss's name as its fight starts."])
		Check("combatBossTarget", L["Boss targeted"], L["Shows the boss's name when you first target it."])
		Check("combatBossNear", L["Boss nearby"], L["Shows the boss's name when you first get near it."])
		Header(L["Lines"])
		Check("combatBossSub", L["Dungeon line"],
			L["Shows the dungeon or raid and its difficulty under the boss's name."])
		if EJ_GetInstanceForMap and EJ_GetEncounterInfoByIndex then
			Check("combatBossCount", L["Boss number"],
				L["Shows \"Boss 2 of 3\" over the name."])
		end
	end)
	parts.Part("zone", function()
		Header(L["Lines"])
		Check("storyZoneTerritory", L["Territory"], L["Shows the zone's type under its name, such as Sanctuary."])
		Check("timeOfDayMessage", L["Time of day at login"], L["Shows the time of day when you log in."])
		Header(L["When"])
		GapRow()
		Check("storyZoneNotFlying", L["Not on flights"], L["No Zone or Subzone cards while on a flight path."])
		FightRow("zone")
	end)
	parts.Part("subzone", function()
		stack:Note(content, L["Needs Zone ticked, which takes away the game's zone text. It looks like Zone's card until you " ..
			"give it its own look here, and uses Zone's lines."], NOTE_W)
		Header(L["When"])
		GapRow()
		FightRow("subzone")
	end)
	parts.Part("login", function()
		Header(L["Where"])
		Check("storyRecapUnder", L["Under the zone name"], L["Shows one line under the game's zone name instead of a card."])
		stack:Add(kit.Slider(content, "storyRecapDelay", L["After"], 0, 8, 0.5, "%.1f s"), "slider")
		Header(L["Details"])
		local heading = kit.Dropdown(content, "storyRecapHeading", List({
			{ "lasttime", L["Last time"] },
			{ "previously", L["Previously"] },
			{ "previouslyon", L["Previously, on %s"]:format(UnitName("player") or "...") },
			{ "sofar", L["Your story so far"] },
			{ "none", L["None"] },
		}), 200)
		if heading then
			local name = stack:Add(kit.Label(content, "GameFontHighlight", L["Heading:"]), "label")
			name:SetSize(150, 30)
			name:SetJustifyV("MIDDLE")
			heading:SetPoint("LEFT", name, "RIGHT", 4, 0)
			kit.Tooltip(heading, L["The opening words (on a card, over the zone name)."])
		end
		for _, pair in ipairs({
			{ "storyRecapZone", L["Zone"], L["The zone you spent the most time in (on a card, its big name)."] },
			{ "storyRecapPlayed", L["Time played"], L["How long the session was."] },
			{ "storyRecapQuests", L["Quests done"], L["How many quests you turned in."] },
			{ "storyRecapLevel", L["Level reached"], L["The level you reached, if you went up."] },
			{ "storyRecapBosses", L["Bosses down"], L["How many dungeon or raid bosses you killed."] },
			{ "storyRecapDeaths", L["Deaths"], L["How many times you died."] },
			{ "storyRecapGold", L["Gold earned"], L["How much richer you came out, if you did."] },
			{ "storyRecapIcons", L["Icons"], L["A little icon before each detail: a map, a watch, a quest mark, a " ..
				"skull, coins..."] },
		}) do
			Check(pair[1], pair[2], pair[3])
		end
		stack:Note(content, L["It shows only if something happened that's ticked here: quests, a level, bosses, " ..
			"deaths or gold. The zone and time played come with it."], NOTE_W)
		FightRow("login")
	end)
	parts.Part("attack", function()
		stack:Note(content, L["The same place shows at most once every 90 seconds."], NOTE_W)
	end)
	-- A dropdown on a row of its own, its label before it.
	local function PickRow(key, label, items, tip)
		local box = kit.Dropdown(content, key, List(items), 200)
		if not box then return end
		local name = stack:Add(kit.Label(content, "GameFontHighlight", label), "label")
		name:SetSize(150, 30)
		name:SetJustifyV("MIDDLE")
		box:SetPoint("LEFT", name, "RIGHT", 4, 0)
		kit.Tooltip(box, tip)
	end
	-- A win's (and loss's) card as it was or as a souls banner (Cards.lua's
	-- ns.SoulsCard).
	local function SoulsRow(id, tip)
		Header(L["Banner"])
		PickRow("cardSouls_" .. id, L["Shows as:"], {
			{ "usual", L["Its card"], L["Its usual card, in its own look (the Style tab)."] },
			{ "souls", L["Souls banner"], L["Big words across the middle of the screen, like YOU DIED."] },
		}, tip)
	end
	-- Boss defeated's, Rare felled's and Revived's words (SOULS_WORDS, or your
	-- own).
	local function SoulsWordsRows(id)
		Header(L["Words"])
		local items = {}
		for _, entry in ipairs(ns.SOULS_WORDS[id]) do
			items[#items + 1] = { entry[1], L[entry[2]]:format(L["<NAME>"]) }
		end
		items[#items + 1] = { "custom", L["Custom"], L["Your own words."] }
		PickRow(id .. "Words", L["Banner words:"], items,
			L["The big words across the screen."])
		local box = WordsRow(kit, content, stack, id .. "Text", L["Your words:"],
			L["Your own words for the banner."])
		kit.GreyUnless(box, function(db) return db[id .. "Words"] == "custom" end)
	end
	-- (The wins that can show as a souls banner, and their Banner's tooltip.)
	local SOULS_TIPS = {
		cleared = "Shows the dungeon's end as its card or as a souls banner: VICTORY ACHIEVED across the middle " ..
			"of the screen, with its name, the time and deaths under it (in place of the last boss's own " ..
			"card).",
		battleground = "Shows the result as its card in the top bar or as a souls banner: VICTORY ACHIEVED or DEFEATED " ..
			"across the middle of the screen (the game's scoreboard may cover it).",
		streak = "Shows it as its card or as a souls banner: PREY SLAUGHTERED across the middle of the screen, " ..
			"with the count and who you killed under it.",
	}
	parts.Part("duel", function()
		Header(L["When"])
		Check("cardDuelAsk", L["You challenge"], L["The other player's name as you challenge them to a duel."])
		Check("cardDuelAsked", L["You're challenged"], L["The other player's name as they challenge you to a duel."])
		Check("cardDuelStart", L["Duel starts"], L["Both names as the duel is accepted and its countdown starts."])
		Check("cardDuelResult", L["Result"], L["Whether you won or lost (or someone fled) as the duel ends."])
		Header(L["Words"])
		local start = WordsRow(kit, content, stack, "duelTextStart", L["Starts:"],
			L["The words under both names as the duel starts."])
		kit.GreyUnless(start, function(db) return db.cardDuelStart end)
		for _, row in ipairs({ { "duelTextWon", L["Won:"], L["The big words as you win a duel."] },
			{ "duelTextLost", L["Lost:"], L["The big words as you lose a duel."] } }) do
			local box = WordsRow(kit, content, stack, row[1], row[2], row[3])
			kit.GreyUnless(box, function(db) return db.cardDuelResult end)
		end
		SoulsRow("duel", L["Shows the result as its card or as a big banner."])
	end)
	for _, id in ipairs({ "bossDown", "felled", "revived" }) do
		parts.Part(id, function()
			SoulsWordsRows(id)
			if ns.CARD_BY_ID[id].inFight then FightRow(id) end
			stack:Note(content, id == "bossDown"
				and L["Its look is the Triumph card type's (the Style tab), its sound on the Sounds tab."]
				or L["Its look is the Victory card type's (the Style tab), its sound on the Sounds tab."], NOTE_W)
		end)
	end
	parts.Part("death", function()
		Header(L["Words"])
		local banner = kit.Dropdown(content, "deathBannerStyle", List({
			{ "youdied", L["YOU DIED"] },
			{ "wasted", L["wasted"], L["A picture in its own colors: red with a dark outline on a flat black band."] },
			{ "custom", L["Custom"], L["Your own words."] },
		}), 200)
		if banner then
			local name = stack:Add(kit.Label(content, "GameFontHighlight", L["Death banner:"]), "label")
			name:SetSize(150, 30)
			name:SetJustifyV("MIDDLE")
			banner:SetPoint("LEFT", name, "RIGHT", 4, 0)
			kit.Tooltip(banner, L["YOU DIED, \"wasted\" (a picture) or words of your own."])
		end
		local box = WordsRow(kit, content, stack, "deathBannerText", L["Your words:"],
			L["Your own words for the banner; blank shows YOU DIED."])
		kit.GreyUnless(box, function(db) return db.deathBannerStyle == "custom" end)
		stack:Note(content, L["Only with the death camera on (the Die row on the Scenes page)."], NOTE_W)
	end)
	parts.Part("time", function()
		FightRow("time")
		stack:Note(content, L["Its look is on the Style tab, a sound for each time of day on the Sounds tab."], NOTE_W)
	end)
	parts.Part("departure", function()
		FightRow("departure")
		Header(L["Progress line"])
		Check("cardDepartureLine", L["Show a line as you fly"],
			L["Shows a line that fills up as you fly, when the flight's time is known."])
		local where = kit.Dropdown(content, "cardDepartureLinePlace", List({
			{ "top", L["Top bar"] },
			{ "bottom", L["Bottom bar"] },
		}), 200)
		if where then
			local name = stack:Add(kit.Label(content, "GameFontHighlight", L["Where:"]), "label")
			name:SetSize(150, 30)
			name:SetJustifyV("MIDDLE")
			where:SetPoint("LEFT", name, "RIGHT", 4, 0)
			kit.Tooltip(where, L["The letterbox bar the line and its time go in, or that edge of the screen when no letterbox is " ..
				"up."])
			kit.GreyUnless(where, function(db) return db.cardDepartureLine end)
		end
		-- (0 reads Off: the limit's off, the line up the whole way. "0 s" read as
		-- never shown, 2026-11-25.)
		local edges = stack:Add(kit.Slider(content, "cardDepartureLineEdges", L["Only at the start and end"], 0, 30, 1,
			function(value) return value <= 0 and L["Off"] or ("%d s"):format(value) end), "slider")
		kit.Tooltip(edges, L["Shows the line only this long at the start and end. All the way left (Off) shows it the whole way."])
		kit.GreyUnless(edges, function(db) return db.cardDepartureLine end)
		local clock = kit.Dropdown(content, "cardDepartureClock", List({
			{ "minutes", L["Minutes only"], L["\"2 min\", rounded up, then \"under a minute\"."] },
			{ "clock", L["Minutes and seconds"], L["\"1:12\", counting down."] },
			{ "none", L["Don't show"], L["Just the line."] },
		}), 200)
		if clock then
			local name = stack:Add(kit.Label(content, "GameFontHighlight", L["Time left:"]), "label")
			name:SetSize(150, 30)
			name:SetJustifyV("MIDDLE")
			clock:SetPoint("LEFT", name, "RIGHT", 4, 0)
			kit.Tooltip(clock, L["The time left at the line's end."])
			kit.GreyUnless(clock, function(db) return db.cardDepartureLine end)
		end
		stack:Note(content, L["Its look is on the Style tab, its sound on the Sounds tab."], NOTE_W)
	end)
	parts.Part("sleepBag", function()
		stack:Note(content, L["Shows in the top bar while you're in a sleeping bag, at 3/3 too, and fades as you " ..
			"get up. Its font and color are on the Style tab; it plays no sound."], NOTE_W)
	end)
	for _, id in ipairs({ "cleared", "discover", "newZone", "arrival", "rested", "levelUp", "achievement", "explore", "almost", "step",
		"reputation", "collect",
		"profession", "quest", "questProgress", "error", "rare", "battleground", "streak" }) do
		parts.Part(id, function()
			if SOULS_TIPS[id] then SoulsRow(id, L[SOULS_TIPS[id]]) end
			-- (Whose alert a rare RareScanner finds shows as: only with it
			-- loaded. Support/RareScanner.lua.)
			if id == "rare" and ns.AddOnWillLoad("RareScanner") then
				Header(L["RareScanner"])
				stack:Note(content, L["Whether a rare RareScanner finds shows this card or RareScanner's own button is set on its row " ..
					"on Addons > Conflicts."], NOTE_W)
			end
			if ns.CARD_BY_ID[id] and ns.CARD_BY_ID[id].inFight then
				FightRow(id)
				stack:Note(content, L["Its look is on the Style tab, its sound on the Sounds tab."], NOTE_W)
			else
				stack:Note(content, L["Nothing of its own here: its look is on the Style tab, its sound on the Sounds " ..
					"tab."], NOTE_W)
			end
		end)
	end
	parts.Finish()

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Card Settings", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card Settings", L["Card Vision"])
end

-- Settings (2026-11-18): what's for every card, not one event or type: Move
-- cards clear of the chat (from the Events tab's top).
function ns.CreateCardGeneralPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	CardTabs(content, title, 3)
	local intro = kit.PageIntro(content, title, L["Settings for every card."])
	local switch = kit.PageSwitch(content, "cards", L["Enable Page"],
		L["Turns all cards on or off."], intro)
	-- (Made the first time the page is needed, not at login: Options.lua's lazyPages, 2026-12-03.)
	ns.LazyPageBody(canvas, "Card General", function()
		local stack = kit.Stack(switch, "check")
		stack:Add(kit.Check(content, "cardClearChat", L["Move cards clear of the chat"],
			L["Moves lower third cards up so they don't cover the chat."]), "check")
		-- (Shown everywhere, greyed without a notched screen: the user,
		-- 2026-12-11, "show the setting even without a notch but make it look
		-- disabled". Cards.lua's rows.)
		local notch = stack:Add(kit.Check(content, "cardNotchClear", L["Keep cards clear of the camera notch"],
			L["Moves top bar cards beside a Mac's camera notch when the game's Notch Mode lets the screen run under it. Only on a screen with a camera notch."]), "check")
		kit.GreyUnless(notch, function() return ns.NotchPresent and ns.NotchPresent() end)
		local function PutLeatrix(key, value)
			ns.GetDB()[key] = value
			if ns.RefreshLeatrixBar then ns.RefreshLeatrixBar() end
			kit.Refresh()
		end
		local leatrix = stack:Add(kit.Check(content, "cardDepartureLeatrix", L["Use Leatrix Plus flight times"],
			L["On a route you haven't flown, the Flight departure card and its line use the time on Leatrix Plus's flight bar. Needs Show flight times turned on in Leatrix Plus."],
			function(value) PutLeatrix("cardDepartureLeatrix", value) end), "check")
		-- (Retail's Leatrix Plus has no flight bar.)
		kit.GreyUnless(leatrix, function() return not ns.isRetail and ns.AddonUp("Leatrix_Plus") end)
		local hide = stack:Add(kit.Check(content, "cardDepartureLeatrixHide", L["Hide Leatrix Plus's flight bar"],
			L["Keeps its flight bar out of sight. Its flight times are still used."],
			function(value) PutLeatrix("cardDepartureLeatrixHide", value) end), "check", 16)
		kit.GreyUnless(hide, function(db)
			return not ns.isRetail and db.cardDepartureLeatrix and ns.AddonUp("Leatrix_Plus")
		end)
		canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card General", L["Card Vision"])
end

-- Sounds: an event's sounds (opened from its row).
function ns.CreateCardSoundsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	local under = CardTop(kit, content, title, 3)
	local intro = kit.PageIntro(content, title, L["What this card plays as it shows."], under)
	local switch = kit.PageSwitch(content, "cards", L["Enable Page"],
		L["Turns all cards on or off."], intro)
	-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
	local function MakeBody()
		local stack = kit.Stack(switch, "check")

		-- (Each event's sound rules: CombatSoundRules.lua. Entering and Leaving
		-- combat's one list, shown on both; Boss's its own; Time of day's a rule for each time; the rest's
		-- own, read as the card shows.)
		local parts = Parts(kit, content, stack, function() return CARD.now end)
		parts.Part("combatIn", function() ns.CombatSoundRulesSection(kit, content, stack) end)
		parts.Part("combatPvp", function() ns.CombatSoundRulesSection(kit, content, stack) end)
		parts.Part("combatOut", function() ns.CombatSoundRulesSection(kit, content, stack) end)
		parts.Part("boss", function() ns.CombatSoundRulesSection(kit, content, stack, true) end)
		parts.Part("time", function() ns.CombatSoundRulesSection(kit, content, stack, "time") end)
		for _, id in ipairs(ns.CARD_SOUND_LISTS) do
			parts.Part(id, function() ns.CombatSoundRulesSection(kit, content, stack, id) end)
		end
		parts.Finish()

		canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Card Sounds", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card Sounds", L["Card Vision"])
end
end) -- (ns.Module "visions")
