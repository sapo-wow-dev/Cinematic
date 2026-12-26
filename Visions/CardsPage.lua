-- The Cards page (Cards.lua's), in the Visions hub: one screen (2026-12-21),
-- every card in a list and the picked one's preview and settings beside it.
-- Its parts below: the preview, the look's rows (LookGrid), a card's own
-- settings (BuildOptions), what's for every card (BuildGeneral), its sounds
-- (BuildSounds) and the page itself.

local _, ns = ...
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

local NOTE_W = 360
-- What the page shows: the card picked in its list, which of "card", "all"
-- (every card's) or "gains" is up, whether a change is this card's ("one")
-- or its card type's ("all"), and Fine-tune open.
-- ("group": a group's page, 2026-12-21: its settings are every card's of the
-- group, CARD.group its name, CARD.now the card its preview plays; CARD.find
-- and CARD.filter: what the list is narrowed to.)
local CARD = { now = "combatIn", sel = "card", scope = "one", find = "" }
-- A choice the pointer is over in a picker, by the look's field names (Place,
-- Anim, R...): shown on the preview, never saved.
local TRIAL = {}
-- The cards of a group (ids, in the list's order; the Sleeping bag, a line of
-- its own with settings of its own, left out). Made once for each.
local groupCards = {}
local function GroupCards(name)
	if not groupCards[name] then
		local list = {}
		for _, event in ipairs(ns.CardEventsGrouped()) do
			if event.group == name and event.id ~= "sleepBag" then list[#list + 1] = event.id end
		end
		groupCards[name] = list
	end
	return groupCards[name]
end
local function IsGroup() return CARD.sel == "group" end
-- The card the preview plays: the picked one, or one of the group's (CARD.view,
-- the Next button moves it on).
local function Viewed() return IsGroup() and CARD.view or CARD.now end
-- What a change on the page is written to: the group's cards, or the picked card.
local one = {}
local function Targets()
	if IsGroup() then return GroupCards(CARD.group) end
	one[1] = CARD.now
	return one
end

-- For the pages its moments used to be on: a line saying where they are
-- now, and a button there (event: the page with that one picked).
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
	button:SetScript("OnClick", function() ns.OpenCardSettings(event) end)
	button:SetPoint("LEFT", label, "RIGHT", 10, 0)
	return holder
end
-- An event's card settings opened (nil: the Card Vision page).
function ns.OpenCardSettings(event)
	if event then CARD.now = event end
	ns.OpenOptions(event and "Card Settings" or "Card Vision")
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
-- The picked card's look, one column under the preview (2026-12-21, the
-- user's mock, "think apple"): the few things you change (position, size,
-- color, animation, how long it stays), then Fine-tune for the rest. Each row
-- is an ordinary style row (ns.StyleRows), placed by the grid instead of a
-- stack. fieldOf: the event's settings or its card type's (CARD.scope). own:
-- { Is(group), Put(group), Tip() }: a setting changed here shows a gold dot,
-- and a click on it puts that one back. icon: a button for an event's own
-- icon, after the Icon tick. bagLine: the Sleeping bag line's, LINE_GROUPS'
-- rows only.
local CELL_ROW, CELL_W = 28, 372
local CELL_NAME = 82                       -- the names' width: controls start past it
local CELL_LEFT = 14                       -- (room for the dots, left of the rows)
local CELL_BOX_NUDGE = 5                   -- a number box draws this far left of where it's put
local CELL_TICK_NUDGE = 5                  -- ...and a tick's box this far right
local SWATCHES = { { 0.95, 0.88, 0.65, "Parchment" }, { 1, 0.82, 0.35, "Gold" }, { 0.89, 0.13, 0.22, "Red" },
	{ 0.35, 0.65, 1, "Blue" }, { 0.71, 0.73, 0.51, "Sage" }, { 1, 1, 1, "White" } }
------------------------------------------------------------ the pop-up picker
-- One value on a row, a click for the rest (2026-12-21, the user's mock,
-- "think apple"): ONE frame for every choice on the page, its tiles made once
-- and kept. spec = { anchor, align ("LEFT": under its left edge, else its
-- right), columns = { { title, kind, cols, tw, th, items = { { value, text,
-- ... } } } }, lit(value), pick(value), try(value) (pointed at; nil: left),
-- done() }. A tile's picture by its column's kind (an item's own overrides):
-- "spot" (item.spot), "look" (item.style, item.rgb), "color" (item.rgb), "word"
-- (item.word, item.motion, item.rgb), "item" (a line: item.rgb a dot, item.count).
local SPOT_TILES = { -- the mark's left and width over the screen's, its bottom and height up it
	{ "top", "Top bar", "Top letterbox bar", 0.2, 0.6, 0.76, 0.16 },
	{ "bottom", "Bottom bar", "Bottom letterbox bar", 0.2, 0.6, 0.08, 0.16 },
	{ "screen", "Screen center", "In the middle of the screen, or low on it for a subtitle.", 0.25, 0.5, 0.42, 0.18 },
	{ "third", "Lower third", "Lower third: low on the left of the screen, like a name caption in a movie, its line " ..
		"fading out to the right.", 0.08, 0.45, 0.2, 0.16 },
	{ "banner", "Banner", "Big words across the middle of the screen on a dark band.", 0, 1, 0.36, 0.28 },
}
local SPOT_BY = {}
for _, spot in ipairs(SPOT_TILES) do SPOT_BY[spot[1]] = spot end
------------------------------------------------------------ rounded parts
-- No square corners on this page (the user, 2026-12-21: "i hate sharp corners"): a box is
-- ns.RoundBox's (the Round panel art, its 18 textures made once for the frame, colors set again
-- after: nothing per frame). Used on boxes, buttons and tiles; the list's rows share one moving box
-- (their highlights), never one each.
local CLEAR = { 0, 0, 0, 0 }
local WELL, WELL_EDGE = { 0.07, 0.07, 0.08, 0.95 }, { 0.24, 0.24, 0.26, 0.9 }
local RAISED, RAISED_EDGE = { 0.11, 0.11, 0.12, 0.95 }, { 0.24, 0.24, 0.26, 0.8 }
local HOVER, HOVER_EDGE = { 0.15, 0.15, 0.16, 0.95 }, { 0.36, 0.36, 0.38, 0.9 }
local PICK, PICK_EDGE = { 0.24, 0.2, 0.06, 0.95 }, { 1, 0.82, 0, 0.55 }
local SHARED = { 0.16, 0.13, 0.04, 0.9 }
local function Round(frame, fill, edge, corner)
	if ns.RoundBox then return ns.RoundBox(frame, fill, edge or CLEAR, corner or 6) end
	return false
end
-- A rounded button: lit (button.lit) gold, hovered lighter. :SetText sets its words.
local function RoundButton(parent, width, height, text)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, height)
	button.searchSkip = true
	button.pageSwitch = false
	local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", button, "LEFT", 4, 0)
	label:SetPoint("RIGHT", button, "RIGHT", -4, 0)
	label:SetWordWrap(false)
	button.label = label
	function button:SetText(words) label:SetText(words or "") end
	function button:GetText() return label:GetText() end -- (a plain Button's own would say nothing: its text is on our label)
	function button:Paint()
		if self.lit then Round(self, PICK, PICK_EDGE, 6)
		elseif self.over then Round(self, HOVER, HOVER_EDGE, 6)
		elseif self.flat then Round(self, CLEAR, CLEAR, 6)
		else Round(self, RAISED, RAISED_EDGE, 6) end
		local on = self.lit or self.over
		label:SetTextColor(on and 1 or 0.9, on and 0.85 or 0.88, on and 0.4 or 0.8)
	end
	button:HookScript("OnEnter", function(self) self.over = true self:Paint() end)
	button:HookScript("OnLeave", function(self) self.over = false self:Paint() end)
	button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
	button:SetScript("OnDisable", function(self) self:SetAlpha(0.4) end)
	button:SetText(text)
	button:Paint()
	return button
end

-- A spot's small screen: the screen's texture sized W x H, the mark where its words go.
local function DrawMini(screen, mark, W, H, spot, r, g, b)
	screen:SetSize(W, H)
	screen:SetColorTexture(0.17, 0.21, 0.26, 1)
	local at = SPOT_BY[spot]
	if not at then mark:Hide() return end
	mark:SetSize(math.max(2, W * at[5]), math.max(2, H * at[7]))
	mark:ClearAllPoints()
	mark:SetPoint("BOTTOMLEFT", screen, "BOTTOMLEFT", W * at[4], H * at[6])
	mark:SetColorTexture(r or 0.95, g or 0.75, b or 0.25, 1)
	mark:Show()
end

local picker, catcher
local MOTION_SECS = 1.6
-- An animation's tile: its word as the animation plays it (looping).
local function Motion(tile, kind, phase)
	local full = tile.full
	local text, alpha, scale = full, 1, 1
	if kind == "fade" then
		alpha = phase < 0.5 and phase * 2 or 1
	elseif kind == "reveal" then
		local half = math.floor(#full / 2)
		local k = phase < 0.6 and math.floor(phase / 0.6 * (half + 1)) or half
		text = full:sub(half - k + 1, #full - half + k)
	elseif kind == "track" then
		local gap = phase < 0.6 and math.floor((1 - phase / 0.6) * 3 + 0.5) or 0
		text = (full:gsub(".", "%0" .. string.rep(" ", gap)))
		alpha = phase < 0.2 and phase * 5 or 1
	elseif kind == "type" then
		text = full:sub(1, phase < 0.6 and math.floor(phase / 0.6 * #full + 0.5) or #full)
	elseif kind == "slam" then
		scale = phase < 0.35 and (1 + (1 - phase / 0.35) * 1.4) or 1
		alpha = phase < 0.35 and phase / 0.35 or 1
	end
	if tile.shownText ~= text then
		tile.shownText = text
		tile.word:SetText(text)
	end
	if tile.shownScale ~= scale then
		tile.shownScale = scale
		tile.holder:SetScale(scale)
	end
	tile.holder:SetAlpha(alpha)
end

local function MakeTile(parent)
	local tile = CreateFrame("Button", nil, parent)
	tile.searchSkip = true
	tile.pageSwitch = false
	-- (Rounded: gold-edged while lit, gold-tinted while pointed at.)
	function tile:Paint()
		if self.lit then Round(self, PICK, PICK_EDGE, 5)
		elseif self.over then Round(self, PICK, CLEAR, 5)
		else Round(self, CLEAR, CLEAR, 5) end
	end
	tile.screen = tile:CreateTexture(nil, "ARTWORK")
	tile.mark = tile:CreateTexture(nil, "OVERLAY")
	tile.swatch = tile:CreateTexture(nil, "ARTWORK")
	tile.holder = CreateFrame("Frame", nil, tile)
	tile.holder:SetSize(60, 20)
	tile.word = tile.holder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	tile.word:SetPoint("CENTER")
	tile.dot = tile:CreateTexture(nil, "ARTWORK")
	tile.dot:SetSize(8, 8)
	tile.label = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	tile.label:SetWordWrap(false)
	tile.count = tile:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	tile:SetScript("OnEnter", function(self)
		self.over = true
		self:Paint()
		picker.hovered = self.value
		local spec = picker.spec
		if spec and spec.try then spec.try(self.value) end
		if self.tip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	tile:SetScript("OnLeave", function(self)
		self.over = false
		self:Paint()
		GameTooltip_Hide()
		picker.hovered = nil
		local spec = picker.spec
		-- (Gone from this tile, onto the next one: no look at the card in between.)
		if spec and spec.try then
			C_Timer.After(0, function()
				if picker.spec == spec and picker.hovered == nil then spec.try(nil) end
			end)
		end
	end)
	tile:SetScript("OnClick", function(self)
		local spec = picker.spec
		local value = self.value
		if spec and spec.try then spec.try(nil) end
		picker:Hide()
		if spec and spec.pick then spec.pick(value) end
	end)
	return tile
end

-- A tile for item: its picture by kind, its name, lit while spec.lit(value).
local function FillTile(tile, item, column, spec)
	local kind = item.kind or column.kind
	local w, h = column.tw, column.th
	tile.value, tile.tip, tile.full = item.value, item.tip, item.word
	tile:SetSize(w, h)
	local lit = spec.lit and spec.lit(item.value) and true or false
	tile.lit, tile.over = lit, false
	tile:Paint()
	tile.screen:Hide()
	tile.mark:Hide()
	tile.swatch:Hide()
	tile.holder:Hide()
	tile.dot:Hide()
	tile.count:SetText("")
	tile.shownText, tile.shownScale = nil, nil
	tile.label:ClearAllPoints()
	tile.count:ClearAllPoints()
	if kind == "item" then
		tile.label:SetPoint("LEFT", tile, "LEFT", item.rgb and 20 or 8, 0)
		tile.label:SetPoint("RIGHT", tile, "RIGHT", -28, 0)
		tile.label:SetJustifyH("LEFT")
		tile.count:SetPoint("RIGHT", tile, "RIGHT", -8, 0)
		tile.count:SetText(item.count and tostring(item.count) or "")
		if item.rgb then
			tile.dot:SetColorTexture(item.rgb[1], item.rgb[2], item.rgb[3], 1)
			tile.dot:ClearAllPoints()
			tile.dot:SetPoint("LEFT", tile, "LEFT", 8, 0)
			tile.dot:Show()
		end
	else
		tile.label:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 2, 4)
		tile.label:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -2, 4)
		tile.label:SetJustifyH("CENTER")
		local pictureH = h - (item.text and item.text ~= "" and 22 or 8) -- (no name under it: the picture's tile)
		if kind == "spot" or kind == "look" then
			local rgb = item.rgb
			tile.screen:ClearAllPoints()
			tile.screen:SetPoint("TOP", tile, "TOP", 0, -5)
			DrawMini(tile.screen, tile.mark, w - 10, pictureH, item.spot, rgb and rgb[1], rgb and rgb[2], rgb and rgb[3])
			tile.screen:Show()
		elseif kind == "color" then
			tile.swatch:SetSize(math.min(pictureH, 26), math.min(pictureH, 26))
			tile.swatch:ClearAllPoints()
			tile.swatch:SetPoint("TOP", tile, "TOP", 0, -5 - (pictureH - math.min(pictureH, 26)) / 2)
			tile.swatch:SetColorTexture(item.rgb[1], item.rgb[2], item.rgb[3], 1)
			tile.swatch:Show()
		elseif kind == "word" then
			tile.holder:ClearAllPoints()
			tile.holder:SetPoint("TOP", tile, "TOP", 0, -5 - (pictureH - 20) / 2)
			tile.holder:SetScale(1)
			tile.holder:SetAlpha(1)
			tile.word:SetText(item.word or "")
			tile.word:SetTextColor(item.rgb and item.rgb[1] or 0.95, item.rgb and item.rgb[2] or 0.88,
				item.rgb and item.rgb[3] or 0.65)
			tile.holder:Show()
		end
	end
	tile.label:SetText(item.text or "")
	tile:Show()
end

local function PickerFrame()
	if picker then return picker end
	catcher = CreateFrame("Button", nil, UIParent)
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	catcher:SetFrameLevel(1)
	catcher:RegisterForClicks("AnyUp")
	catcher:Hide()
	catcher:SetScript("OnClick", function() picker:Hide() end)
	picker = CreateFrame("Frame", nil, UIParent)
	picker:SetFrameStrata("FULLSCREEN_DIALOG")
	picker:SetFrameLevel(20)
	picker:SetClampedToScreen(true)
	picker:EnableMouse(true) -- (a click in its gaps isn't the catcher's)
	picker:Hide()
	Round(picker, { 0.08, 0.08, 0.09, 0.98 }, { 0.55, 0.46, 0.12, 0.9 }, 8)
	picker.tiles, picker.heads, picker.motion = {}, {}, {}
	picker:SetScript("OnShow", function(self) self:EnableKeyboard(true) end)
	picker:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false)
			self:Hide()
		else
			self:SetPropagateKeyboardInput(true)
		end
	end)
	picker:SetScript("OnHide", function(self)
		local spec = self.spec
		self.spec = nil
		self:EnableKeyboard(false)
		self:SetScript("OnUpdate", nil)
		catcher:Hide()
		GameTooltip_Hide()
		if spec and spec.done then spec.done() end
	end)
	return picker
end
local function ClosePicker()
	if picker and picker:IsShown() then picker:Hide() end
end
local function OpenPicker(spec)
	local frame = PickerFrame()
	frame:Hide() -- (one open: the last one's done, its trial undone)
	frame.spec = spec
	local PAD, GAP = 10, 6
	local x, height, used = PAD, 0, 0
	wipe(frame.motion)
	for index, column in ipairs(spec.columns) do
		local y = PAD
		if column.title then
			local head = frame.heads[index]
			if not head then
				head = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
				frame.heads[index] = head
			end
			head:ClearAllPoints()
			head:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 4, -y)
			head:SetText(column.title)
			head:Show()
			y = y + 18
		elseif frame.heads[index] then
			frame.heads[index]:Hide()
		end
		local cols = column.cols or 1
		local tw, th = column.tw, column.th
		for i, item in ipairs(column.items) do
			used = used + 1
			local tile = frame.tiles[used]
			if not tile then
				tile = MakeTile(frame)
				frame.tiles[used] = tile
			end
			tile:ClearAllPoints()
			tile:SetPoint("TOPLEFT", frame, "TOPLEFT", x + ((i - 1) % cols) * (tw + GAP),
				-(y + math.floor((i - 1) / cols) * (th + GAP)))
			FillTile(tile, item, column, spec)
			if item.motion then frame.motion[#frame.motion + 1] = { tile, item.motion } end
		end
		local lines = math.ceil(#column.items / cols)
		height = math.max(height, y + lines * (th + GAP) - GAP)
		x = x + cols * tw + (cols - 1) * GAP + 16
	end
	for i = used + 1, #frame.tiles do frame.tiles[i]:Hide() end
	for i = #spec.columns + 1, #frame.heads do frame.heads[i]:Hide() end
	frame:SetSize(x - 16 + PAD, height + PAD)
	-- (Where it was asked for: under its button, over it with no room under.)
	local anchor = spec.anchor
	frame:SetScale(anchor:GetEffectiveScale() / UIParent:GetEffectiveScale())
	frame:ClearAllPoints()
	local low = (anchor:GetBottom() or 0) * anchor:GetEffectiveScale() / frame:GetEffectiveScale()
	local side = spec.align == "LEFT" and "LEFT" or "RIGHT"
	if low > frame:GetHeight() + 12 then
		frame:SetPoint("TOP" .. side, anchor, "BOTTOM" .. side, 0, -4)
	else
		frame:SetPoint("BOTTOM" .. side, anchor, "TOP" .. side, 0, 4)
	end
	catcher:Show()
	frame:Show()
	if #frame.motion > 0 then
		local wait = 0
		for _, each in ipairs(frame.motion) do Motion(each[1], each[2], 1) end
		frame:SetScript("OnUpdate", function(self, elapsed)
			wait = wait - elapsed
			if wait > 0 then return end
			wait = 0.05
			local phase = (GetTime() % MOTION_SECS) / MOTION_SECS
			for _, each in ipairs(self.motion) do Motion(each[1], each[2], phase) end
		end)
	end
	return frame
end
ns.CardPickerOpen = function() return picker and picker:IsShown() and picker.spec or nil end
ns.CardPickerClose = function() ClosePicker() end
ns.CardPickerFrame = function() return picker end -- (the tests click its tiles)

-- A row's one value: its picture, its words and a small arrow, a click for the
-- rest (the picker). :Set(kind, ...) draws it: ("spot", spot, text), ("look",
-- spot, text, r, g, b), ("color", r, g, b, text), ("plain", text). A spot of
-- nil (mixed, in a group) is the empty screen.
local function ValueButton(kit, parent, width)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, 24)
	-- (A rounded well; gold-lit while pointed at.)
	function button:Paint()
		if self.over and self:IsEnabled() then Round(self, PICK, PICK_EDGE, 6) else Round(self, WELL, WELL_EDGE, 6) end
	end
	button:HookScript("OnEnter", function(self) self.over = true self:Paint() end)
	button:HookScript("OnLeave", function(self) self.over = false self:Paint() end)
	button:Paint()
	local screen = button:CreateTexture(nil, "ARTWORK")
	screen:SetPoint("LEFT", button, "LEFT", 5, 0)
	local mark = button:CreateTexture(nil, "OVERLAY")
	local swatch = button:CreateTexture(nil, "ARTWORK")
	swatch:SetSize(16, 16)
	swatch:SetPoint("LEFT", button, "LEFT", 9, 0)
	local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetJustifyH("LEFT")
	text:SetWordWrap(false)
	local arrow = button:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", button, "RIGHT", -6, 0)
	arrow:SetAlpha(0.7)
	button.text = text
	function button:Set(kind, a, b, c, d, e)
		local shown
		screen:Hide()
		mark:Hide()
		swatch:Hide()
		if kind == "spot" or kind == "look" then
			DrawMini(screen, mark, 32, 18, a, c, d, e) -- (a look's mark in its color)
			screen:Show()
			shown = b
			text:SetPoint("LEFT", button, "LEFT", 44, 0)
		elseif kind == "color" then
			swatch:SetColorTexture(a, b, c, 1)
			swatch:Show()
			shown = d
			text:SetPoint("LEFT", button, "LEFT", 32, 0)
		else
			shown = a
			text:SetPoint("LEFT", button, "LEFT", 8, 0)
		end
		text:SetPoint("RIGHT", button, "RIGHT", -20, 0)
		text:SetText(shown or "")
	end
	button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
	button:SetScript("OnDisable", function(self) self:SetAlpha(0.4) end)
	kit.AddControl(button)
	return button
end

local function LookGrid(kit, content, stack, fieldOf, changed, own, icon, bagLine)
	local grid = CreateFrame("Frame", nil, content)
	grid.choosers = {}
	stack:Add(grid, "label")
	-- (The stack set it a little under its holder's top; the page measures from the holder's top, so
	-- the look's card ended 6 short of its last row and Fine-tune's sat 6 low: run q90e1, 2026-12-21.)
	grid:ClearAllPoints()
	grid:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
	-- (What the rows place themselves with, in stack's place.)
	local at = { x = CELL_LEFT, y = 0, name = CELL_NAME }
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
	local function NotBar(db) return On(db) and not BarUp() end

	-- A control's width after a row's name.
	local function Field() return CELL_W - at.name - 4 end
	-- This row's dot (the groups it stands for by their names in GROUPS),
	-- shown while any has a value of its own. only: and while this holds.
	local function Dot(names, only)
		local dot = CreateFrame("Button", nil, content)
		dot:SetSize(7, 7)
		dot:SetPoint("TOPLEFT", grid, "TOPLEFT", at.x - 13, -(at.y + 8))
		local mark = dot:CreateTexture(nil, "ARTWORK")
		mark:SetAllPoints()
		mark:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
		mark:SetVertexColor(1, 0.82, 0, 1)
		dot:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(own.Tip(), 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		dot:SetScript("OnLeave", GameTooltip_Hide)
		dot.pageSwitch = false
		dot.searchSkip = true
		dot.isDot = true -- (Tools/offline/check.lua's Card grid)
		dot.ownVisibility = true -- (the watch and the Fine-tune block)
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
	local function Narrow(dropdown, width, label)
		if not dropdown then return end
		at.last:SetSize(at.name, 24)
		if label then at.last:SetText(label) end
		if at.last.GetUnboundedStringWidth and (tonumber(at.last:GetUnboundedStringWidth()) or 0) > at.name then
			at.last:SetFontObject("GameFontHighlightSmall")
		end
		dropdown:SetWidth(width or Field())
		return dropdown
	end
	-- A number with its name at the left, its box where the controls start.
	local dimmed = {}
	local function Number(key, label, minV, maxV, step, fmt, scale, tip, test)
		local x, width = at.x, at.name
		local name = Name(label)
		at.x, at.y = at.x + width + 4 + CELL_BOX_NUDGE, at.y - CELL_ROW + 1
		local line = rows.Slider(key, "", minV, maxV, step, fmt, scale, tip, test)
		-- (Its box in a rounded well: the kit's number box is square, so its well is drawn round, a
		-- little bigger than it, behind.)
		for _, child in ipairs({ line:GetChildren() }) do
			if child.GetObjectType and child:GetObjectType() == "EditBox" and not child.roundWell then
				local well = CreateFrame("Frame", nil, line)
				child.roundWell = well
				well:SetFrameLevel(math.max(0, child:GetFrameLevel() - 1))
				well:SetPoint("TOPLEFT", child, "TOPLEFT", -8, 2)
				well:SetPoint("BOTTOMRIGHT", child, "BOTTOMRIGHT", 3, -2)
				well.searchSkip = true
				Round(well, WELL, WELL_EDGE, 6)
				-- (The kit's own square edge and fill are drawn on the box itself, over the well: clear.)
				for _, region in ipairs({ child:GetRegions() }) do
					if region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
				end
			end
		end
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
	-- A flat button, lit while lit() holds; a click does pick().
	local function Flat(width, height, text, tip, test, lit, pick)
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
			pick()
			changed()
			kit.Refresh()
		end)
		button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
		button:SetScript("OnDisable", function(self) self:SetAlpha(0.4) end)
		button.Refresh = function()
			local on = lit()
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
	-- A row of them: { value, text, tip } each, after a row's name.
	local function Buttons(name, key, list, test, width)
		width = width or Field()
		local each = (width + #list - 1) / #list -- (their edges overlap by 1)
		local holder = CreateFrame("Frame", nil, content)
		holder:SetSize(width, 22)
		holder:SetPoint("LEFT", name, "RIGHT", 4, 0)
		for i, choice in ipairs(list) do
			local button = Flat(each, 22, choice[2], choice[3], test,
				function() return Get(key) == choice[1] end, function() rows.Put(key, choice[1]) end)
			button:SetPoint("LEFT", holder, "LEFT", (i - 1) * (each - 1), 0)
		end
		return holder
	end

	-- A choice's row: its name, then the one value and the picker behind it
	-- (2026-12-21). show(button) draws what it is now; open(button) gives the
	-- picker's spec, or nil.
	local function Chooser(label, show, open)
		local name = Name(label)
		local button = ValueButton(kit, content, Field())
		button:SetPoint("LEFT", name, "RIGHT", 4, 0)
		button.searchLabel = label
		button.Refresh = show
		button:SetScript("OnClick", function(self)
			local spec = open(self)
			if spec then
				spec.anchor = self
				OpenPicker(spec)
			end
		end)
		kit.GreyUnless(button, On)
		grid.choosers[label] = button -- (the tests click them)
		return button
	end
	-- What the pointer's over, on the preview for as long.
	local function Trial(swap)
		wipe(TRIAL)
		if swap then
			for field, value in pairs(swap) do TRIAL[field] = value end
		end
		changed()
	end
	-- A setting's value over the cards a change is written to: the first's, and
	-- whether they differ (a group's).
	local function Spread(valueOf)
		local first, mixed
		for i, id in ipairs(Targets()) do
			local value = valueOf(id)
			if i == 1 then first = value elseif value ~= first then mixed = true end
		end
		return first, mixed
	end
	local function SpotValue(style, place)
		if style == "banner" then return "banner" end
		if place == "top" or place == "bottom" or place == "third" then return place end
		return "screen"
	end

	-- Position: the one spot, as a small screen with a mark where the words go.
	if not bagLine then
		Dot({ "Place", "Style" })
		local function SpotNow()
			if IsGroup() then
				return Spread(function(id) return SpotValue(ns.CardRaw(id, "Style"), ns.CardRaw(id, "Place")) end)
			end
			return SpotValue(Get("cardStyle"), Get("cardPlace")), false
		end
		Chooser(L["Position"], function(self)
			local spot, mixed = SpotNow()
			self:Set("spot", not mixed and spot or nil, mixed and L["Mixed"] or L[SPOT_BY[spot][2]])
		end, function()
			local items, now, mixed = {}, SpotNow()
			for _, tile in ipairs(SPOT_TILES) do
				items[#items + 1] = { value = tile[1], text = L[tile[2]], tip = L[tile[3]], spot = tile[1] }
			end
			return { columns = { { kind = "spot", cols = 5, tw = 78, th = 58, items = items } },
				lit = function(value) return not mixed and now == value end,
				try = function(value)
					if not value then return Trial() end
					if value == "banner" then return Trial({ Style = "banner" }) end
					Trial({ Place = value, Style = Get("cardStyle") == "banner" and "title" or nil })
				end,
				pick = function(value)
					if IsGroup() then
						local db = ns.GetDB()
						for _, id in ipairs(Targets()) do
							if value == "banner" then
								db[ns.CardKey("Style", id)] = "banner"
							else
								if ns.CardRaw(id, "Style") == "banner" then db[ns.CardKey("Style", id)] = "title" end
								db[ns.CardKey("Place", id)] = value
							end
						end
					elseif value == "banner" then
						rows.Put("cardStyle", "banner")
					else
						if Banner() then rows.Put("cardStyle", "title") end
						rows.Put("cardPlace", value)
					end
					changed()
					kit.Refresh()
				end,
				done = function() Trial() end }
		end)
	end

	-- Size: the words' own, or in a letterbox bar the share of the bar.
	local sizeParts, scaleParts = {}, {}
	local function Snapshot()
		local seen = {}
		for _, object in ipairs({ content:GetChildren() }) do seen[object] = true end
		for _, object in ipairs({ content:GetRegions() }) do seen[object] = true end
		return seen
	end
	local function Made(before, into)
		for _, object in ipairs({ content:GetChildren() }) do if not before[object] then into[#into + 1] = object end end
		for _, object in ipairs({ content:GetRegions() }) do if not before[object] then into[#into + 1] = object end end
	end
	local sizeY = at.y
	if not bagLine then
		local before = Snapshot()
		Dot({ "Size" }, function() return not BarUp() end)
		Number("cardSize", L["Size"], 14, 1000, 1, "%d", 1, L["How tall the words are."], NotBar)
		Made(before, sizeParts)
		at.y = sizeY
	end
	do
		local before = Snapshot()
		Dot({ "Letterbox scale" }, BarUp)
		Number("cardBarScale", L["Size"], 20, 100, 1, "%d%%", 100,
			L["The words' size compared to the letterbox bar."], InBar)
		Made(before, scaleParts)
	end

	-- Color: the cards' own, and the game's picker for any other.
	Dot({ "Color" })
	do
		local function Near(a, b) return math.abs((tonumber(a) or 0) - b) < 0.01 end
		local function ColorNow()
			local r, g, b = tonumber(Get("cardR")) or 0, tonumber(Get("cardG")) or 0, tonumber(Get("cardB")) or 0
			local mixed = false
			if IsGroup() then
				for _, id in ipairs(Targets()) do
					if not (Near(ns.CardRaw(id, "R"), r) and Near(ns.CardRaw(id, "G"), g) and Near(ns.CardRaw(id, "B"), b)) then
						mixed = true
					end
				end
			end
			return r, g, b, mixed
		end
		local function Pick(r, g, b)
			rows.Put("cardR", r)
			rows.Put("cardG", g)
			rows.Put("cardB", b)
			changed()
			kit.Refresh()
		end
		Chooser(L["Color"], function(self)
			local r, g, b, mixed = ColorNow()
			local text = mixed and L["Mixed"] or L["Custom"]
			if not mixed then
				for _, color in ipairs(SWATCHES) do
					if Near(r, color[1]) and Near(g, color[2]) and Near(b, color[3]) then text = L[color[4]] end
				end
			end
			if mixed then r, g, b = 0.22, 0.26, 0.32 end -- (the cards differ: no one color to show)
			self:Set("color", r, g, b, text)
		end, function()
			local r, g, b, mixed = ColorNow()
			local items = {}
			for _, color in ipairs(SWATCHES) do
				items[#items + 1] = { value = color, text = L[color[4]], rgb = color }
			end
			items[#items + 1] = { value = "more", text = L["More colors"], kind = "word", word = "...", tip =
				L["The game's color picker, for any other color."] }
			return { columns = { { kind = "color", cols = 4, tw = 78, th = 52, items = items } },
				lit = function(value)
					return not mixed and type(value) == "table" and Near(r, value[1]) and Near(g, value[2]) and Near(b, value[3])
				end,
				try = function(value)
					if type(value) == "table" then Trial({ R = value[1], G = value[2], B = value[3] }) else Trial() end
				end,
				pick = function(value)
					if type(value) == "table" then return Pick(value[1], value[2], value[3]) end
					kit.OpenColorPicker(r, g, b, function(nr, ng, nb) Pick(nr, ng, nb) end)
				end,
				done = function() Trial() end }
		end)
	end

	if not bagLine then
		Dot({ "Animation" })
		local ANIMS = {
			{ "fade", "Fade", "The card fades in and out." },
			{ "reveal", "Reveal", "The words open out from their middle." },
			{ "track", "Tracking", "The letters start spread apart and close up, like a movie title." },
			{ "type", "Type", "The words appear a letter at a time, as if typed." },
			{ "slam", "Slam", "The words start big and slam down to size." },
		}
		Chooser(L["Animation"], function(self)
			local anim, mixed = Get("cardAnim"), false
			if IsGroup() then anim, mixed = Spread(function(id) return ns.CardRaw(id, "Anim") end) end
			local text = mixed and L["Mixed"] or ""
			for _, each in ipairs(ANIMS) do
				if not mixed and each[1] == anim then text = L[each[2]] end
			end
			self:Set("plain", text)
		end, function()
			local now, mixed
			if IsGroup() then now, mixed = Spread(function(id) return ns.CardRaw(id, "Anim") end) else now = Get("cardAnim") end
			local items = {}
			for _, each in ipairs(ANIMS) do
				items[#items + 1] = { value = each[1], text = L[each[2]], tip = L[each[3]], word = L["Zone"], motion = each[1] }
			end
			return { columns = { { kind = "word", cols = 5, tw = 76, th = 52, items = items } },
				lit = function(value) return not mixed and now == value end,
				try = function(value) Trial(value and { Anim = value } or nil) end,
				pick = function(value)
					rows.Put("cardAnim", value)
					changed()
					kit.Refresh()
				end,
				done = function() Trial() end }
		end)
		Dot({ "Stays" })
		Number("cardHold", L["Stays"], 0.5, 12, 0.5, "%.1f s", 1,
			L["How long the card stays between fading in and out. With Typewriter, this starts once it's done typing."])
	end

	-- Fine-tune: the rest, a card of its own under the look's (2026-12-21, "fine tune is weird and
	-- overlaps"), folded away until asked for. Its head is one row (+ or - and its name); the page
	-- lays the two cards out again as it opens, so what's under it moves down.
	local splitY = at.y + 2 -- (the look's card ends here)
	at.y = at.y + 10 -- (a gap, then the card of its own)
	local foldTop = at.y
	local toggle = CreateFrame("Button", nil, content)
	toggle:SetSize(CELL_W + CELL_LEFT, 30)
	toggle:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -at.y)
	toggle.searchSkip = true
	toggle.pageSwitch = false
	local toggleLabel = toggle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	toggleLabel:SetPoint("LEFT", toggle, "LEFT", CELL_LEFT, 0)
	function toggle:SetText(words) toggleLabel:SetText(words or "") end
	toggle:SetScript("OnEnter", function() toggleLabel:SetTextColor(1, 1, 1) end)
	toggle:SetScript("OnLeave", function() toggleLabel:SetTextColor(1, 0.82, 0) end)
	toggle:SetScript("OnClick", function()
		CARD.fine = not CARD.fine
		kit.Refresh()
		if CARD.layout then CARD.layout() end
	end)
	at.y = at.y + 32
	local foldedEnd = at.y
	grid.splitY, grid.foldTop, grid.toggle, grid.toggleLabel = splitY, foldTop, toggle, toggleLabel
	-- A small name over a group of rows in the card.
	local function Sub(text)
		local label = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		label:SetPoint("TOPLEFT", grid, "TOPLEFT", CELL_LEFT, -(at.y + 6))
		label:SetText(text)
		at.y = at.y + 24
		return label
	end
	local fineBefore = Snapshot()
	local barParts, afterBar = {}
	Sub(L["Words"])
	if not bagLine then
		Dot({ "Style" })
		local STYLES = {
			{ "title", "Title", "Big words in the middle of the screen, the rest under them." },
			{ "subtitle", "Subtitle", "A small line low on the screen, where a movie's subtitles go." },
			{ "chapter", "Chapter", "The words over a line that draws out, as a new scene starts." },
			{ "banner", "Banner", "Big words across the middle of the screen on a dark band." },
		}
		local function StyleNow()
			if IsGroup() then return Spread(function(id) return ns.CardRaw(id, "Style") end) end
			return Get("cardStyle"), false
		end
		Chooser(L["Style"], function(self)
			local now, mixed = StyleNow()
			local text = mixed and L["Mixed"] or ""
			for _, each in ipairs(STYLES) do
				if not mixed and each[1] == now then text = L[each[2]] end
			end
			self:Set("plain", text)
		end, function()
			local now, mixed = StyleNow()
			local items = {}
			for _, each in ipairs(STYLES) do
				items[#items + 1] = { value = each[1], text = "", tip = L[each[3]], word = L[each[2]] }
			end
			return { columns = { { kind = "word", cols = 4, tw = 84, th = 34, items = items } },
				lit = function(value) return not mixed and now == value end,
				try = function(value) Trial(value and { Style = value } or nil) end,
				pick = function(value)
					rows.Put("cardStyle", value)
					changed()
					kit.Refresh()
				end,
				done = function() Trial() end }
		end)
	end
	Dot({ "Font" })
	Narrow(rows.Font("cardFont", L["Words in Russian, Korean or Chinese keep the game's font, so their letters show."],
		nil, nil, L["Font"]))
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
		Dot({ "Capitals" })
		local caps = Tick("cardCaps", L["Capitals"], L["Shows the words in capital letters."])
		if caps then caps.noSettingId = true end
		Dot({ "Word per line" })
		local stacked = Tick("cardStack", L["Word per line"], L["Puts each word on a line of its own."])
		if stacked then stacked.noSettingId = true end
		Dot({ "Icon", "Icon picture" })
		local iconCheck = Tick("cardIconShow", L["Icon"], L["Shows an icon before the words."])
		iconCheck.noSettingId = true
		if icon then icon(iconCheck) end
		Sub(L["Small lines"])
		Dot({ "Small lines' font" })
		Narrow(rows.Font("cardSmallFont", L["The small lines' font, over and under the words."], nil,
			{ "same", L["Same as the words"] }, L["Small font"]))
		Dot({ "Small lines' size" })
		Number("cardSmallSize", L["Small size"], 50, 250, 5, "%d%%", 100,
			L["Makes the small lines bigger or smaller."])
		Dot({ "Small lines' color" })
		local smallColor = Buttons(Name(L["Small color"]), "cardSmallColor", {
			{ "auto", L["Automatic"], L["Picks a matching color automatically."] },
			{ "custom", L["Custom"], L["A color of your own (the swatch), for both lines."] },
		}, nil, Field() - 28)
		rows.Swatch(smallColor, "cardSmallColor", { "cardSmallR", "cardSmallG", "cardSmallB" },
			L["Pick the small lines' color."])
		Sub(L["On the screen"])
		Dot({ "Edge pulse", "Pulse color" })
		local pulse = Number("cardPulse", L["Edge pulse"], 0, 100, 1, "%d%%", 100,
			L["How strongly the screen edges flash as the card shows. Set to 0 for no flash."])
		local pulseColor = rows.Swatch(pulse, nil, { "cardPulseR", "cardPulseG", "cardPulseB" },
			L["Pick the pulse's color."], function(db) return On(db) and (tonumber(Get("cardPulse")) or 0) > 0 end)
		pulseColor:ClearAllPoints()
		pulseColor:SetPoint("TOPLEFT", grid, "TOPLEFT", at.x + CELL_W - 18, -(at.y - CELL_ROW + 3))
		Dot({ "Position" })
		Number("cardOffsetX", L["Move across"], -50, 50, 0.5, "%.1f%%", 100,
			L["Moves the card right. Below 0 moves it left."])
		Dot({ "Position" })
		Number("cardOffsetY", L["Move up"], -50, 50, 0.5, "%.1f%%", 100,
			L["Moves the card up. Below 0 moves it down."])
	end
	-- (The bar's rows last: hidden without a bar, nothing under them to gap.)
	local plainEnd = at.y
	do
		local before = Snapshot()
		Sub(L["In the bar"])
		Dot({ "In the bar" }, BarUp)
		Buttons(Name(L["Align"]), "cardAlign", {
			{ "left", L["Left"] },
			{ "center", L["Center"] },
			{ "right", L["Right"] },
		}, InBar)
		if not bagLine then
			Dot({ "No letterbox" }, BarUp)
			Narrow(rows.Dropdown(L["No letterbox"], "cardBarFallback", List({
				{ "bar", L["Its own bar"], L["A bar as tall as your letterbox's comes in for the card."] },
				{ "words", L["Same spot, no bar"], L["The words show where the bar would be, without a bar."] },
				{ "third", L["Lower third"], L["The card shows in the lower third."] },
				{ "screen", L["Screen center"], L["The card shows in the middle of the screen."] },
				{ "none", L["Don't show"], L["The card shows only while a letterbox is up."] },
			}), L["Where the card shows while no letterbox is up."], InBar))
			-- (With no letterbox up, a bar's card moved elsewhere is sized by
			-- Size, CombatVision.lua.)
			Dot({ "Size" }, BarUp)
			Number("cardSize", L["No bar size"], 14, 1000, 1, "%d", 1,
				L["How tall the words are with no letterbox up."], InBar)
		end
		Made(before, barParts)
		afterBar = at.y
	end
	local fineParts = {}
	Made(fineBefore, fineParts)
	for _, list in ipairs({ sizeParts, scaleParts, fineParts }) do
		for _, part in ipairs(list) do part.ownVisibility = true end
	end

	local watch = CreateFrame("Frame", nil, content)
	watch:SetSize(1, 1)
	watch:Hide()
	watch.pageSwitch = false
	watch.Refresh = function()
		if not grid:IsShown() then return end
		local bar, fine = BarUp(), CARD.fine and true or false
		for _, part in ipairs(sizeParts) do part:SetShown(not bar) end
		for _, part in ipairs(scaleParts) do part:SetShown(bar) end
		for _, part in ipairs(fineParts) do part:SetShown(fine) end
		if fine then
			for _, part in ipairs(barParts) do part:SetShown(bar) end
		end
		-- (The dots among them shown again only where they're set.)
		for _, list in ipairs({ sizeParts, scaleParts, fineParts }) do
			for _, part in ipairs(list) do
				if part.searchSkip and part.Refresh and part:IsShown() then part:Refresh() end
			end
		end
		toggle:SetText((fine and "- " or "+ ") .. L["Fine-tune"])
		grid:SetHeight(not fine and foldedEnd or (bar and afterBar or plainEnd) + 8) -- (+8: room under the last row, in its card)
		for _, each in ipairs(dimmed) do each[1]:SetAlpha(each[2](ns.GetDB()) and 1 or 0.5) end
	end
	grid:SetSize(CELL_W + CELL_LEFT, foldedEnd)
	kit.AddControl(watch)
	grid.parts = {}
	Made(fineBefore, grid.parts)
	return grid
end
-- The preview on these tabs: low, so the settings fit under it. (As the screen
-- it's the page's width: the words are as big as in a taller one.)
local CARD_PREVIEW_H = 150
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
-- Events: each event's tick and Show in row.
local TIPS = {
	combatIn = "As a fight starts: a word (Combat), a pulse around the screen's edges and a sound.",
	combatPvp = "As a fight against players starts (in a battleground, an arena or out in the world), its own " ..
		"words and look in place of the Entering combat card.",
	combatOut = "As a fight ends: a word (Respite) and a sound. Skipped after fights shorter than the time set " ..
		"here under Options.",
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
		"Pick which of those show, and their words, under Options.",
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
	arrival = "As a flight lands: where it took you.",
	boatDock = "As you come to a boat dock or zeppelin tower: where its ship goes, and when it leaves or arrives " ..
		"once you've ridden that line.",
	boatDeparture = "As your boat or zeppelin leaves the dock: where it's taking you, and about how long it takes, " ..
		"once you've made the crossing. It can also show a line that fills up on the way, and a countdown at the dock.",
	boatArrival = "As your boat or zeppelin docks: where it took you.",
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
	petAbility = "A new ability for your pet: one a hunter picks up from a tamed beast, or one your pet or demon is taught.",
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
		"bar in gold, its name under it. Change its words under Options.",
	felled = "As a rare you have targeted dies (yours, not someone else's): ENEMY FELLED across the middle " ..
		"of the screen in gold, its name under it. Change its words under Options.",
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
-- The tiles' groups, one for each spot on the screen a type's words go
local SPOTS = {
	{ "top", "Top bar" }, { "bottom", "Bottom bar" }, { "screen", "Screen center" },
	{ "third", "Lower third" }, { "banner", "Banner" },
}
-- Which spot a type's words go in (its look as the cards draw it: a banner
-- across the screen whatever its place, else its place).
local function SpotOf(style)
	local look = ns.CardStyleLook(style)
	if look.combatStyle == "banner" then return "banner" end
	local place = look.combatPlace
	if place == "top" or place == "bottom" or place == "third" then return place end
	return "screen"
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
						if Now() ~= id or CARD.sel ~= "card" then
							CARD.sel, CARD.now = "card", id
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

-- A picked card's own settings (when it fires, its lines, its words), made
-- into content, each card's part shown while it's picked.
local function BuildOptions(kit, content, stack)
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
			{ "usual", L["Its card"], L["Its usual card, in its own look."] },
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
			{ "minutes", L["Minutes only"], L["\"2 min\", rounded, then \"<1 min\"."] },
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
	end)
	if ns.CARD_BY_ID.boatDeparture then
		parts.Part("boatDeparture", function()
			FightRow("boatDeparture")
			Header(L["Progress line"])
			Check("cardBoatLine", L["Show a line as you sail"],
				L["Shows a line that fills up on the way, once you've made the crossing before."])
			Check("cardBoatCountdown", L["Count down at the dock"],
				L["Shows at a dock when its boat or zeppelin arrives or leaves, once you've ridden that line."])
			stack:Note(content, L["The line goes where the Flight departure card's does, with its time format."], NOTE_W)
			stack:Note(content, L["To get times from other players, see General, Share data with other Cinematic players."],
				NOTE_W)
		end)
	end
	if ns.CARD_BY_ID.petAbility then
		parts.Part("petAbility", function()
			Header(L["When"])
			Check("cardPetAbilityYou", L["You learn one"], L["As a hunter learns an ability from a beast they tamed."])
			Check("cardPetAbilityPet", L["Your pet learns one"],
				L["As your pet is taught an ability, by Beast Training or a demon's grimoire."])
			FightRow("petAbility")
		end)
	end
	for _, id in ipairs({ "cleared", "discover", "newZone", "arrival", "rested", "levelUp", "achievement", "explore", "almost", "step",
		"reputation", "collect", "boatDock", "boatArrival",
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
			if ns.CARD_BY_ID[id] and ns.CARD_BY_ID[id].inFight then FightRow(id) end
		end)
	end
	parts.Finish()
end

-- What's for every card (All cards' row).
local function BuildGeneral(kit, content, stack)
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
end

local function BuildSounds(kit, content, stack)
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
end

-- The page (2026-12-21, the user's mock: "card vision and its style pages are
-- so hard to understand", "think apple"): one screen, no tabs. Every card in a
-- list at the left, with its switch; the picked one's preview and settings at
-- the right. "Only this card" or "All <type> cards" says what a change to its
-- look writes: the card's own setting, or its card type's (nothing new is
-- saved: the settings the old tabs wrote). "All cards" holds what's for every
-- card, Gains its own settings. (Before: Events, Card Types, Settings and
-- Gains tabs, and Settings, Style and Sounds pages for each card.)
local LIST_W, COLUMN_GAP, BAR_W = 190, 10, 22
local ROW_H, PREVIEW_H, BODY_W = 22, CARD_PREVIEW_H, 390
local FIND_H = 28 -- (the search box over the list)

-- How far below its top a frame's shown widgets reach (laid out or not yet).
local function Depth(frame)
	local top = frame:GetTop()
	if not top then return 0 end
	local lowest = top
	local function Take(object)
		if object:IsShown() then
			local bottom = object:GetBottom()
			if bottom and bottom < lowest then lowest = bottom end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		Take(child)
		if child:IsShown() then
			for _, grandchild in ipairs({ child:GetChildren() }) do Take(grandchild) end
			for _, region in ipairs({ child:GetRegions() }) do Take(region) end
		end
	end
	for _, region in ipairs({ frame:GetRegions() }) do Take(region) end
	return top - lowest
end

-- (Its old pages' names, still asked for by links and saved ones: what each
-- shows of the one page now.)
function ns.CardsOldPage(page)
	if page == "Card Styles" then CARD.sel, CARD.scope = "card", "all"
	elseif page == "Card General" then CARD.sel = "all"
	elseif page == "Card Gains" then CARD.sel = "gains"
	elseif page == "Card Settings" or page == "Card Style" or page == "Card Sounds" then CARD.sel, CARD.scope = "card", "one" end
end

function ns.CreateCardsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	title:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title,
		L["Cards that put words on your screen for moments like fights, zones and duels."])
	local switch = kit.PageSwitch(content, "cards", L["Enable Page"],
		L["Turns all cards on or off."], intro)
	-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
	local function MakeBody()
		local grid = ns.GRID_KIT
		local columns = ns.FRAME_COLUMNS
		local events = ns.CardEventsGrouped()
		local rows, drawers = {}, {}
		local Select, Repaint, Layout

		-- What the page's Reset puts back.
		for _, field in ipairs(ns.CARD_FIELDS) do
			kit.RecordKey(content, ns.CardKey(field[1]))
			for _, event in ipairs(ns.CARD_EVENTS) do kit.RecordKey(content, ns.CardKey(field[1], event.id)) end
			for _, style in ipairs(ns.CARD_STYLES) do kit.RecordKey(content, ns.CardStyleKey(field[1], style.id)) end
		end
		for _, event in ipairs(events) do
			kit.RecordKey(content, event.on)
			kit.RecordKey(content, "cardAlways_" .. event.id)
			kit.RecordKey(content, "cardBase_" .. event.id)
			for _, list in ipairs(ROW_LISTS) do
				kit.RecordKey(content, list)
				grid.RecordRow(content, list, "card:" .. event.id)
			end
		end
		kit.RecordKey(content, "cardThirdX") -- (the lower third's spot, moved in Edit Mode: Reset puts it back)
		kit.RecordKey(content, "cardThirdY")

		local function Frame(parent)
			local frame = CreateFrame("Frame", nil, parent)
			frame.recordAs = content -- (its settings are the page's: RecordKey)
			return frame
		end
		local function Scroll(parent, width)
			local scroll = ns.SkinScroll(CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate"))
			local child = Frame(scroll)
			child:SetSize(width, 1)
			scroll:SetScrollChild(child)
			scroll.depthSkip = true -- (what it scrolls doesn't lengthen the page)
			return scroll, child
		end

		local area = Frame(content)
		area:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 2, -8)
		area:SetSize(LIST_W + COLUMN_GAP + BODY_W + BAR_W, 420)

		----------------------------------------------------------------- the list
		local listScroll, list = Scroll(area, LIST_W - BAR_W)
		listScroll:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -FIND_H)
		listScroll:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT")
		listScroll:SetWidth(LIST_W - BAR_W)

		-- The search box and the filter button over it (2026-12-21): the list
		-- narrows to the cards whose name, group or card type has the words.
		local Relayout, OpenFilter
		local search
		do
			local ok, box = pcall(CreateFrame, "EditBox", nil, area, "SearchBoxTemplate")
			if not ok or not box then box = ns.SkinEditBox(CreateFrame("EditBox", nil, area, "InputBoxTemplate")) end
			search = box
			search:SetSize(LIST_W - BAR_W - 28, 20)
			search:SetPoint("TOPLEFT", area, "TOPLEFT", 6, -3)
			search:SetAutoFocus(false)
			search.searchSkip = true
			if search.Instructions then search.Instructions:SetText(L["Search"]) end
			-- (Its clear button and its words' hint are the template's: kept.)
			search:SetScript("OnTextChanged", function(self)
				local template = _G.SearchBoxTemplate_OnTextChanged
				if template then template(self) end
				local words = self:GetText():match("^%s*(.-)%s*$"):lower()
				if words == CARD.find then return end
				CARD.find = words
				Relayout()
			end)
			search:SetScript("OnEnterPressed", function(self)
				self:ClearFocus()
				for _, row in ipairs(rows) do
					if row:IsShown() and row.id ~= "all" then return Select(row.id) end
				end
			end)
			search:SetScript("OnEscapePressed", function(self)
				self:SetText("")
				self:ClearFocus()
			end)
		end
		local filterButton = RoundButton(area, 24, 22)
		filterButton:SetPoint("LEFT", search, "RIGHT", 6, 0)
		for i, width in ipairs({ 12, 8, 4 }) do -- (three lines, shorter down: a filter)
			local line = filterButton:CreateTexture(nil, "OVERLAY")
			line:SetSize(width, 2)
			line:SetPoint("TOP", filterButton, "TOP", 0, -5 - (i - 1) * 4)
			line:SetColorTexture(0.9, 0.85, 0.7, 1)
			filterButton["line" .. i] = line
		end
		kit.Tooltip(filterButton, L["Show only one group or card type."])
		filterButton:SetScript("OnClick", function(self) OpenFilter(self) end)

		-- A group's name over its cards: a click opens the group.
		local heads = {}
		-- (From the bottom up: each group's panel, the highlights, then the heads and rows. One
		-- box each for hover and pick, moved to the row: never 40 rounded rows.)
		local LEVEL = list:GetFrameLevel()
		local panels, shareBoxes = {}, {}
		local function MakeBox(level, fill, edge, corner)
			local box = CreateFrame("Frame", nil, list)
			box:SetFrameLevel(level)
			box.searchSkip = true
			Round(box, fill, edge, corner or 6)
			box:Hide()
			return box
		end
		local hoverBox, pickBox = MakeBox(LEVEL + 2, HOVER, CLEAR), MakeBox(LEVEL + 2, PICK, PICK_EDGE)
		local function Head(text, group)
			local head = CreateFrame("Button", nil, list)
			head:SetSize(LIST_W - BAR_W, 22)
			head:SetFrameLevel(LEVEL + 3)
			head:HookScript("OnEnter", function(self) self.over = true if Repaint then Repaint() end end)
			head:HookScript("OnLeave", function(self) self.over = false if Repaint then Repaint() end end)
			local label = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			label:SetPoint("LEFT", head, "LEFT", 8, 0)
			label:SetText(text)
			head.label = label
			local arrow = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			arrow:SetPoint("RIGHT", head, "RIGHT", -6, 0)
			arrow:SetText(">")
			head.searchLabel = text
			head.group = group
			head:SetScript("OnClick", function() ns.CardGroupPick(group) end)
			kit.Tooltip(head, L["Opens the group: its settings change every card in it."])
			heads[group] = head
			return head
		end
		-- A row: a dot in its card type's color, its name, its switch (key; a
		-- right click on the row flips it too).
		local function Row(id, text, key, tip, group)
			local row = CreateFrame("Button", nil, list)
			row:SetSize(LIST_W - BAR_W - 8, ROW_H)
			row:SetFrameLevel(LEVEL + 3)
			row.id, row.key, row.group = id, key, group
			row:HookScript("OnEnter", function(self)
				if pickBox.row ~= self then
					hoverBox:ClearAllPoints()
					hoverBox:SetAllPoints(self)
					hoverBox:Show()
				end
			end)
			row:HookScript("OnLeave", function() hoverBox:Hide() end)
			local dot = row:CreateTexture(nil, "ARTWORK")
			dot:SetSize(8, 8)
			dot:SetPoint("LEFT", row, "LEFT", 7, 0)
			row.dot = dot
			local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			name:SetPoint("LEFT", row, "LEFT", 21, 0)
			name:SetPoint("RIGHT", row, "RIGHT", key and -36 or -4, 0)
			name:SetJustifyH("LEFT")
			name:SetWordWrap(false)
			name:SetText(text)
			row.name = name
			row.searchLabel = text
			if key then
				-- (/cine find <the card's setting>: this row, picked and scrolled to.)
				row.settingKey = key
				row.searchEdges = { top = row, bottom = row, left = row, right = row }
				row.openSection = function() ns.CardEventFlash(id) end
				row.openWhenHidden = true
			end
			if tip then kit.Tooltip(row, tip) end
			local function Flip()
				if not key then return end
				local value = not ns.GetDB()[key]
				ns.GetDB()[key] = value
				if id == "gains" and ns.GainsSwitched then ns.GainsSwitched(value) end
				kit.Refresh()
			end
			if key then
				local pill = CreateFrame("Button", nil, row)
				ns.MakeSwitchLook(pill, 28, 14)
				pill:SetPoint("RIGHT", row, "RIGHT", -3, 0)
				pill:SetScript("OnClick", Flip)
				row.pill = pill
			end
			row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			row:SetScript("OnClick", function(_, mouse)
				if mouse == "RightButton" then return Flip() end
				Select(id)
			end)
			rows[#rows + 1] = row
			rows[id] = row
			return row
		end

		Row("all", L["All cards"], nil, L["What's for every card."])
		local group
		local groupOrder = {}
		local function GainsRow()
			Row("gains", L["Gains"], "gainsCard", L["One small card that says what you gained, once you're done."], "Progress")
		end
		local progress -- (Gains goes under Progress)
		for _, event in ipairs(events) do
			if event.group ~= group then
				if progress then GainsRow() end
				group = event.group
				progress = group == "Progress"
				Head(L[group], group)
				groupOrder[#groupOrder + 1] = group
			end
			Row(event.id, L[event.name], event.on, L[TIPS[event.id]], group)
		end
		if progress or not rows.gains then GainsRow() end

		-- Whether a card's row is in the list now: the words in its name, its
		-- group's or its card type's, and the filter's group or card type.
		local function Matches(row)
			local id = row.id
			if id == "all" then return CARD.find == "" and not CARD.filter end
			local event = ns.CARD_BY_ID[id]
			local style = event and ns.CardBase(id)
			local info = style and ns.CARD_STYLE_BY_ID[style]
			local filter = CARD.filter
			if filter then
				if filter[1] == "group" and row.group ~= filter[2] then return false end
				if filter[1] == "look" and style ~= filter[2] then return false end
			end
			local words = CARD.find
			if words == "" then return true end
			if row.name:GetText():lower():find(words, 1, true) then return true end
			if L[row.group]:lower():find(words, 1, true) then return true end
			return info ~= nil and L[info.name]:lower():find(words, 1, true) ~= nil
		end
		local empty = kit.Label(list, "GameFontDisable", L["No cards"])
		empty:SetPoint("TOP", list, "TOP", 0, -30)
		empty.searchSkip = true
		local chip = CreateFrame("Button", nil, list)
		chip:SetSize(LIST_W - BAR_W - 8, 20)
		chip:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -2)
		Round(chip, PICK, PICK_EDGE, 8)
		chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		chip.text:SetPoint("LEFT", chip, "LEFT", 8, 0)
		local chipX = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		chipX:SetPoint("RIGHT", chip, "RIGHT", -8, 0)
		chipX:SetText("x")
		chip.searchSkip = true
		chip:SetScript("OnClick", function()
			CARD.filter = nil
			CARD.scopeFilter = nil
			Relayout()
		end)
		-- The list as it is now: each group's name over the cards that are in.
		function Relayout()
			local y, shown = 0, 0
			local filter = CARD.filter
			chip:SetShown(filter ~= nil)
			if filter then
				chip.text:SetText(filter[3])
				y = 26
			end
			filterButton.lit = filter ~= nil
			filterButton:Paint()
			for i = 1, 3 do
				filterButton["line" .. i]:SetColorTexture(filter and 1 or 0.9, filter and 0.82 or 0.85, filter and 0 or 0.7, 1)
			end
			for _, panel in pairs(panels) do panel:Hide() end
			-- (Each group's cards in a rounded panel of their own, its name over it.)
			local previous, panelTop
			local function ClosePanel()
				if not (previous and panelTop) then return end
				y = y + 3
				local panel = panels[previous]
				if not panel then
					panel = MakeBox(LEVEL + 1, RAISED, RAISED_EDGE, 8)
					panels[previous] = panel
				end
				panel:ClearAllPoints()
				panel:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -panelTop)
				panel:SetSize(LIST_W - BAR_W, y - panelTop)
				panel:Show()
				panelTop = nil
			end
			for _, row in ipairs(rows) do
				local show = Matches(row)
				local key = row.group or "all"
				if key ~= previous then
					ClosePanel()
					previous = key
					local head = row.group and heads[key]
					if head then
						local any = false
						for _, each in ipairs(rows) do
							if each.group == key and Matches(each) then any = true break end
						end
						head:SetShown(any)
						if any then
							head:ClearAllPoints()
							head:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(y + 4))
							y = y + 24
						end
					end
				end
				row:SetShown(show)
				if show then
					if not panelTop then
						panelTop = y
						y = y + 3
					end
					row:ClearAllPoints()
					row:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -y)
					y = y + ROW_H
					shown = shown + 1
				end
			end
			ClosePanel()
			empty:SetShown(shown == 0)
			list:SetHeight(y + 4)
			listScroll:SetVerticalScroll(0)
			if Repaint then Repaint() end -- (the pick's box follows its row, or goes when search hides it)
		end
		Relayout()
		-- The filter's picker: the groups and the card types (each with how many
		-- cards), one at a time; the one lit again takes it off.
		function OpenFilter(anchor)
			local groups, looks = {}, {}
			for _, name in ipairs(groupOrder) do
				local count = 0
				for _, row in ipairs(rows) do
					if row.group == name then count = count + 1 end
				end
				groups[#groups + 1] = { value = { "group", name, L[name] }, text = L[name], count = count }
			end
			for _, style in ipairs(ns.CARD_STYLES) do
				local count = #ns.CardStyleUsers(style.id)
				if count > 0 then
					looks[#looks + 1] = { value = { "look", style.id, L[style.name] }, text = L[style.name], count = count,
						rgb = { TypeColor(style.id) } }
				end
			end
			local function Same(value)
				local filter = CARD.filter
				return filter ~= nil and filter[1] == value[1] and filter[2] == value[2]
			end
			OpenPicker({ anchor = anchor, align = "LEFT",
				columns = { { title = L["Group"], kind = "item", tw = 150, th = 22, items = groups },
					{ title = L["Type"], kind = "item", tw = 150, th = 22, items = looks } },
				lit = Same,
				pick = function(value)
					CARD.filter = not Same(value) and value or nil
					CARD.scopeFilter = nil
					Relayout()
				end })
		end

		--------------------------------------------------------------- the detail
		local detail = Frame(area)
		detail:SetPoint("TOPLEFT", area, "TOPLEFT", LIST_W + COLUMN_GAP, 0)
		detail:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT")
		detail.depthSkip = true
		local name = kit.Label(detail, "GameFontNormalLarge", "")
		name:SetPoint("TOPLEFT", detail, "TOPLEFT", 2, -2)
		name.searchSkip = true
		local test = RoundButton(detail, 70, 22, L["Test"])
		test:SetPoint("TOPRIGHT", detail, "TOPRIGHT", -BAR_W, 0)

		-- The preview, held above what scrolls.
		local lineLook
		-- (A choice the pointer's over in a picker: the look with it swapped in,
		-- by the settings' field names as ns.CardLookWith; Base, a card type.)
		local function WithTrial(look)
			local swapped
			for _, field in ipairs(ns.CARD_FIELDS) do
				local value = TRIAL[field[1]]
				if value ~= nil then
					swapped = swapped or {}
					for _, key in ipairs(field[2]) do swapped[key] = value end
				end
			end
			return swapped and setmetatable(swapped, { __index = look }) or look
		end
		local function PreviewLook()
			if CARD.now == "sleepBag" then
				lineLook = lineLook or ns.CardLookWith("sleepBag", { Place = "top", Style = "title", Anim = "fade", OffsetX = 0,
					OffsetY = 0, Caps = false, Stack = false, Pulse = 0, IconShow = false })
				return lineLook
			end
			if TRIAL.Base then return ns.CardStyleLook(TRIAL.Base, Viewed()) end
			if CARD.scope == "all" and not IsGroup() then
				return WithTrial(ns.CardStyleLook(ns.CardBase(CARD.now), CARD.now))
			end
			return WithTrial(ns.CardLook(Viewed()))
		end
		-- (The card rests in the preview: it fades in and stays, held for an hour, not gone a few
		-- seconds later with an empty box left. Test plays it for real, on the screen.)
		local function RestLook()
			return setmetatable({ combatHoldIn = 3600, combatHoldOut = 3600 }, { __index = PreviewLook() })
		end
		local preview = ns.MakeCardPreview(detail, BODY_W, PREVIEW_H, Viewed, RestLook,
			JumboOpts(function()
				if CARD.scope == "all" and not IsGroup() then return CardSizeShare(ns.CardBase(CARD.now)) end
				return CardSizeShare(nil, Viewed())
			end))
		preview.pageSwitch = false
		-- (A rounded stage: its scene clear, the dark box behind rounded, as the Style pages' look D.)
		preview.lookD = true
		if ns.LookDStage then ns.LookDStage(preview) end
		LowPreview(preview)
		preview:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -28)
		kit.AddControl(preview)
		local function Changed()
			if preview:IsVisible() then preview:Refresh() end
			if Repaint then Repaint() end
		end
		test:SetScript("OnClick", function()
			if CARD.sel == "gains" then
				if ns.Gains then ns.Gains.Demo() end
				return
			end
			preview:Refresh()
			ns.CardTest(Viewed())
		end)
		kit.Tooltip(test, L["Plays the card in the preview and on your screen."])
		TestStops(test, Viewed)

		-- A group's: the card the preview plays moves on to the next of the group.
		local nextCard = RoundButton(detail, 64, 22, L["Next"])
		nextCard:SetPoint("RIGHT", test, "LEFT", -4, 0)
		nextCard:SetScript("OnClick", function()
			local cards = GroupCards(CARD.group)
			for i, id in ipairs(cards) do
				if id == CARD.view then
					CARD.view = cards[i % #cards + 1]
					break
				end
			end
			preview:Refresh()
			kit.Refresh()
		end)
		kit.Tooltip(nextCard, L["The preview plays the next card of the group."])
		-- ...and its one switch for every card in it.
		local groupPill = CreateFrame("Button", nil, detail)
		ns.MakeSwitchLook(groupPill, 28, 14)
		groupPill:SetPoint("RIGHT", nextCard, "LEFT", -8, 0)
		local function GroupOn()
			for _, id in ipairs(GroupCards(CARD.group)) do
				if not ns.GetDB()[ns.CARD_BY_ID[id].on] then return false end
			end
			return true
		end
		groupPill:SetScript("OnClick", function()
			local value = not GroupOn()
			for _, id in ipairs(GroupCards(CARD.group)) do ns.GetDB()[ns.CARD_BY_ID[id].on] = value end
			kit.Refresh()
		end)
		kit.Tooltip(groupPill, L["Turns every card in the group on or off."])
		nextCard:Hide()
		groupPill:Hide()

		local bodyScroll, body = Scroll(detail, BODY_W)
		local function PlaceBody()
			bodyScroll:ClearAllPoints()
			bodyScroll:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, (CARD.sel == "card" or CARD.sel == "gains" or IsGroup()) and -(28 + PREVIEW_H + 8) or -28)
			bodyScroll:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -BAR_W, 0)
		end

		-------------------------------------------------------- a card's settings
		local card = Frame(body)
		card:SetPoint("TOPLEFT", body, "TOPLEFT")
		card:SetSize(BODY_W, 1)
		-- (The look's rows in one rounded panel, behind them: Layout sizes it.)
		local panelBox = Frame(card)
		panelBox:SetPoint("TOPLEFT", card, "TOPLEFT")
		panelBox:SetSize(BODY_W, 1)
		panelBox.searchSkip = true
		Round(panelBox, RAISED, RAISED_EDGE, 8)
		local function Block(height)
			local block = Frame(card)
			block:SetSize(BODY_W, height)
			return block
		end

		-- What a change writes: the card's own, or its card type's.
		local scope = Block(26)
		Round(scope, WELL, WELL_EDGE, 8) -- (one rounded bar, the lit half a rounded box in it)
		local function Segment(x, value)
			local button = RoundButton(scope, BODY_W / 2 - 4, 20)
			button:SetPoint("LEFT", scope, "LEFT", x + 3, 0)
			button.text = button.label
			button.flat = true
			button:Paint()
			button:SetScript("OnClick", function()
				CARD.scope = value
				-- (All of its type: the list narrows to those cards; back to this card, it opens again.)
				local style = CARD.sel == "card" and ns.CardBase(CARD.now)
				local info = style and ns.CARD_STYLE_BY_ID[style]
				if value == "all" and info then
					CARD.filter = { "look", style, L[info.name] }
					CARD.scopeFilter = true
				elseif CARD.scopeFilter then
					CARD.filter = nil
					CARD.scopeFilter = nil
				end
				if Relayout then Relayout() end
				kit.Refresh()
				Layout()
			end)
			return button
		end
		local oneButton, allButton = Segment(0, "one"), Segment(BODY_W / 2 + 1, "all")
		oneButton.text:SetText(L["Only this card"])
		kit.Tooltip(oneButton, L["A change below is this card's alone."])
		kit.Tooltip(allButton, L["A change below is for every card of this type, lit in the list. A card keeps what it was given of its own."])

		-- The card type it starts from, and how much it has of its own.
		-- (As tall as one of the look's rows, so the rows under it keep one step: 2026-12-21.)
		-- (A card of its own, under the scope bar, its edge a little gold: the one choice the rest rests on.)
		local lookRow = Block(40)
		Round(lookRow, RAISED, { 0.38, 0.3, 0.1, 0.9 }, 8)
		local lookName = kit.Label(lookRow, "GameFontHighlight", L["Type"])
		lookName:SetPoint("LEFT", lookRow, "LEFT", CELL_LEFT, 0)
		-- (For "all of its type": the type's name, plain, where the card's own Look would be.)
		local lookType = kit.Label(lookRow, "GameFontHighlight", "")
		lookType:SetPoint("LEFT", lookRow, "LEFT", CELL_LEFT + CELL_NAME + 4, 0)
		lookType.searchSkip = true
		lookType:Hide()
		-- (A choice the pointer's over: on the preview, nothing saved.)
		local function Try(swap)
			wipe(TRIAL)
			if swap then
				for field, value in pairs(swap) do TRIAL[field] = value end
			end
			Changed()
		end
		-- The card type of the cards a change is written to: the first's, and
		-- whether they differ (a group's).
		local function LookNow()
			local first, mixed
			for i, id in ipairs(Targets()) do
				local style = ns.CardBase(id)
				if i == 1 then first = style elseif style ~= first then mixed = true end
			end
			return first, mixed
		end
		local base = ValueButton(kit, lookRow, 190)
		base:SetPoint("LEFT", lookRow, "LEFT", CELL_LEFT + CELL_NAME + 4, 0)
		base.searchLabel = L["Type"]
		kit.Tooltip(base, L["The card type this card starts from."])
		base.Refresh = function(self)
			local style, mixed = LookNow()
			local info = style and ns.CARD_STYLE_BY_ID[style]
			if mixed or not info then return self:Set("look", nil, mixed and L["Mixed"] or "", 0.95, 0.75, 0.25) end
			local r, g, b = TypeColor(style)
			self:Set("look", SpotOf(style), L[info.name], r, g, b)
		end
		base:SetScript("OnClick", function(self)
			local style, mixed = LookNow()
			local items = {}
			for _, choice in ipairs(StyleChoices(not IsGroup() and CARD.now or nil)) do
				if choice.value == "follow" then
					items[#items + 1] = { value = "follow", text = L["Follows"], tip = choice.tip, kind = "word", word = "~" }
				elseif choice.value then
					local r, g, b = TypeColor(choice.value)
					items[#items + 1] = { value = choice.value, text = choice.text, kind = "look", spot = SpotOf(choice.value),
						rgb = { r, g, b } }
				end
			end
			local follows = not IsGroup() and ns.GetDB()["cardBase_" .. CARD.now] == "follow"
			OpenPicker({ anchor = self,
				columns = { { kind = "look", cols = 5, tw = 78, th = 52, items = items } },
				lit = function(value)
					if follows then return value == "follow" end
					return not mixed and value == style
				end,
				try = function(value) Try(value and value ~= "follow" and { Base = value } or nil) end,
				pick = function(value)
					for _, id in ipairs(Targets()) do ns.GetDB()["cardBase_" .. id] = value end
					Changed()
					kit.Refresh()
					Layout()
				end,
				done = function() Try() end })
		end)
		local ownReset = RoundButton(lookRow, 84, 22)
		ownReset:SetPoint("RIGHT", lookRow, "RIGHT", -6, 0)
		ownReset:SetScript("OnClick", function()
			if CARD.scope == "all" and not IsGroup() and CARD.now ~= "sleepBag" then
				local db = ns.GetDB()
				for _, field in ipairs(ns.CARD_FIELDS) do db[ns.CardStyleKey(field[1], ns.CardBase(CARD.now))] = "default" end
			else
				for _, id in ipairs(Targets()) do
					for _, each in ipairs(GROUPS) do Follow(id, each) end
				end
			end
			Changed()
			kit.Refresh()
		end)
		kit.Tooltip(ownReset, L["Puts the settings changed here back: this card's own, or your changes to its card type."])

		-- The look's rows: the card's own settings, or its type's.
		local isField = {}
		for _, field in ipairs(ns.CARD_FIELDS) do isField[field[1]] = true end
		local fields = {}
		local function All() return CARD.sel == "card" and CARD.scope == "all" and CARD.now ~= "sleepBag" end
		-- (A group's: what its first card has shows; a change goes to every card of it.)
		local function FieldOf(key)
			local field = type(key) == "string" and key:match("^card(%u%w*)$")
			if not (field and isField[field]) then return key end
			fields[field] = fields[field] or {
				get = function()
					if All() then return ns.CardStyleRaw(ns.CardBase(CARD.now), field) end
					return ns.CardRaw(CARD.now, field)
				end,
				set = function(value)
					if All() then
						ns.GetDB()[ns.CardStyleKey(field, ns.CardBase(CARD.now))] = value
					else
						for _, id in ipairs(Targets()) do ns.GetDB()[ns.CardKey(field, id)] = value end
					end
				end,
			}
			return fields[field]
		end
		local own = {
			Is = function(each)
				if not All() then
					for _, id in ipairs(Targets()) do
						if OwnGroup(id, each) then return true end
					end
					return false
				end
				local style = ns.CardBase(CARD.now)
				for _, field in ipairs(each[2]) do
					if ns.CardStyleIsOwn(style, field) then return true end
				end
				return false
			end,
			Put = function(each)
				if not All() then
					for _, id in ipairs(Targets()) do Follow(id, each) end
					return
				end
				local db, style = ns.GetDB(), ns.CardBase(CARD.now)
				for _, field in ipairs(each[2]) do db[ns.CardStyleKey(field, style)] = "default" end
			end,
			Tip = function()
				if All() then return L["Changed from the card type; click to reset it."] end
				if IsGroup() then return L["Changed for some of these cards; click to reset it for all."] end
				return L["This card's own setting; click to reset it."]
			end,
		}

		-- The icon's own picture: a button after the Icon tick opening every icon
		-- the game has (IconBrowser.lua). Right-click: back to the event's own.
		local function PutIcon(key, icon)
			if IsGroup() then
				for _, id in ipairs(Targets()) do ns.GetDB()[ns.CardKey("Icon", id)] = icon end
			else
				ns.GetDB()[key] = icon
			end
		end
		local browser = ns.IconBrowser(canvas, function(key, icon)
			PutIcon(key, icon)
			Changed()
			kit.Refresh()
		end)
		local looks = {} -- (the two grids: a card's, the Sleeping bag line's)
		local function IconButton(parent, after)
			local button = CreateFrame("Button", nil, parent)
			button:SetSize(22, 22)
			button:SetPoint("LEFT", after.Text or after.text or after, "RIGHT", 10, 0)
			local border = button:CreateTexture(nil, "BACKGROUND")
			border:SetAllPoints()
			border:SetColorTexture(0.45, 0.38, 0.2, 1)
			local icon = button:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", 2, -2)
			icon:SetPoint("BOTTOMRIGHT", -2, 2)
			icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			kit.Tooltip(button, L["Click to pick an icon; right-click to reset it."])
			button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			button:SetScript("OnClick", function(self, mouse)
				local key = All() and ns.CardStyleKey("Icon", ns.CardBase(CARD.now)) or ns.CardKey("Icon", CARD.now)
				if mouse == "RightButton" then
					PutIcon(key, "default")
					Changed()
					kit.Refresh()
					return
				end
				browser:Open(self, key, PreviewLook().combatIconIn)
			end)
			button.Refresh = function() icon:SetTexture(PreviewLook().combatIconIn) end
			button.ownVisibility = true
			kit.AddControl(button)
			return button
		end
		local function Look(bagLine)
			local holder = Block(1)
			local anchor = CreateFrame("Frame", nil, holder)
			anchor:SetSize(1, 1)
			anchor:SetPoint("TOPLEFT")
			holder.grid = LookGrid(kit, holder, kit.Stack(anchor, "label"), FieldOf, Changed, own,
				not bagLine and function(after) IconButton(holder, after) end, bagLine)
			return holder
		end
		looks.card = Look(false)
		if not ns.isRetail then looks.line = Look(true) end -- (no such bag there)

		-- Where it shows (2026-12-21, as the Tint page's): a rounded card with the name and one pill,
		-- Always or Set below; a click opens its Show in row under it, made as the card's first picked.
		local SHOW_H = 36
		local SHOW_OPEN_H = 34 + 28 + grid.headingHeight + 8
		local shows = Block(SHOW_H)
		Round(shows, RAISED, RAISED_EDGE, 8)
		local showsName = kit.Label(shows, "GameFontHighlight", L["Show in"])
		showsName:SetPoint("TOPLEFT", shows, "TOPLEFT", CELL_LEFT, -11)
		local showPill = ValueButton(kit, shows, 150)
		showPill:SetPoint("TOPRIGHT", shows, "TOPRIGHT", -8, -6)
		kit.Tooltip(showPill, L["Where and when the card shows. Click to change."])
		local function PaintShow()
			local always = ns.GetDB()["cardAlways_" .. tostring(CARD.now)]
			showPill:Set("plain", always and L["Always"] or L["Set below"])
		end
		showPill.Refresh = PaintShow
		showPill:SetScript("OnClick", function()
			CARD.showOpen = not CARD.showOpen
			kit.Refresh()
			Layout()
			C_Timer.After(0, Layout)
		end)
		local function Drawer(id)
			if drawers[id] then return drawers[id] end
			local event = ns.CARD_BY_ID[id]
			local key, alwaysKey = "card:" .. id, "cardAlways_" .. id
			local opts = event.fight and FIGHT_OPTS or STORY_OPTS
			local function Key() return key end
			local function SetAlways(value)
				ns.GetDB()[alwaysKey] = value
				PaintShow()
			end
			local parts = ns.ListRowParts(Key, columns, nil, SetAlways, opts)
			local drawer = Frame(shows)
			drawer:SetPoint("TOPLEFT", shows, "TOPLEFT", CELL_LEFT, -34)
			drawer:SetSize(BODY_W - CELL_LEFT, 28 + grid.headingHeight)
			local layout = { groups = event.fight and { ns.GRID_LOCATION } or { ns.GRID_COMBAT, ns.GRID_LOCATION }, edit = true }
			local control = ns.GridRow(grid, drawer, 0, layout, {
				band = 1,
				always = { isOn = function() return ns.GetDB()[alwaysKey] and true or false end, set = SetAlways,
					tip = L["Shows everywhere, so the other columns don't change anything."] },
				menus = parts.menus,
				rule = { key = Key, label = function() return L[event.name] end, grid = parts.grid,
					words = parts.words, apply = parts.apply },
			})
			-- (The columns' names over its menus: without them they read "-".)
			ns.GridHeadings(grid, drawer, drawer, 0, layout)
			if control and control.SetPoint then
				control:SetPoint("TOPLEFT", drawer, "TOPLEFT", 0, -grid.headingHeight - 2)
			end
			drawers[id] = drawer
			return drawer
		end

		-- The card's own settings and its sounds, each with its switch (what its
		-- Settings and Sounds pages' tabs had: "tabOn:Card:<id>:<part>"); the
		-- look's is on its own header too.
		local function PartKey(part) return ("tabOn:Card:%s:%s"):format(CARD.now, part) end
		for _, event in ipairs(ns.CARD_EVENTS) do
			for _, part in ipairs({ "settings", "style", "sounds" }) do
				local key = ("tabOn:Card:%s:%s"):format(event.id, part)
				ns.DEFAULTS[key] = true -- (on to start; /cine debug sweep: not a leak)
				if ns.db and ns.db[key] == nil then ns.db[key] = true end
				kit.RecordKey(content, key)
			end
		end
		-- A card's head: its name, its switch, and (fold) what's in it and a click that opens it.
		local function Section(text, part, tip, fold)
			local block = Block(34)
			if fold then
				local hit = CreateFrame("Button", nil, block)
				hit:SetAllPoints()
				hit.searchSkip = true
				hit.pageSwitch = false
				hit:SetScript("OnClick", function()
					if ns.CardPartOff(CARD.now, part) then return end
					CARD.soundsOpen = not CARD.soundsOpen
					kit.Refresh()
					Layout()
					C_Timer.After(0, Layout)
				end)
				block.hit = hit
			end
			local label = kit.Label(block, "GameFontNormal", text)
			label:SetPoint("LEFT", block, "LEFT", CELL_LEFT, 0)
			block.label, block.text = label, text
			local pill = CreateFrame("Button", nil, block)
			ns.MakeSwitchLook(pill, 28, 14)
			pill:SetPoint("RIGHT", block, "RIGHT", -12, 0)
			if fold then
				block.summary = kit.Label(block, "GameFontDisableSmall", "")
				block.summary:SetPoint("RIGHT", pill, "LEFT", -10, 0)
			end
			pill:SetScript("OnClick", function()
				ns.GetDB()[PartKey(part)] = ns.CardPartOff(CARD.now, part) and true or false
				Changed()
				kit.Refresh()
				Layout()
			end)
			kit.Tooltip(pill, tip)
			block.pill, block.part = pill, part
			return block
		end
		local lookHead = Section(L["Settings of its own"], "style",
			L["Off, the card looks like its card type, whatever it was given of its own."])
		local optionsHead = Section(L["Options"], "settings", L["Off, the card doesn't show."])
		local function Holder(build)
			local holder = Block(1)
			local anchor = CreateFrame("Frame", nil, holder)
			anchor:SetSize(1, 1)
			anchor:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
			local stack = kit.Stack(anchor, "header")
			build(kit, holder, stack)
			holder.stack = stack
			return holder
		end
		local options = Holder(BuildOptions)
		-- (Placed from the start: Layout shows it only if it's tall enough, and a frame
		-- never placed has no top to measure from: no card had its options, run q41da.)
		options:SetPoint("TOPLEFT", card, "TOPLEFT", 8, 0)
		-- (Each slider short enough for its value to fit the card, "10 s" was cut to "1(" in run
		-- q17b6: Layout fits them once, as soon as the page has a place.)
		for _, each in ipairs(options.stack.rows or {}) do
			if each.control.WidestValue then each.control.trailing = 10 + math.ceil(each.control.WidestValue()) end
		end
		-- Sounds start shut, whatever card is picked (the user, 2026-12-21).
		local soundsHead = Section(L["Sounds"], "sounds", L["Off, the card plays no sound."], true)
		local sounds = Holder(BuildSounds)
		-- (A rounded card round Options and one round Sounds, and one for Fine-tune: Layout sizes them.)
		local function CardBox()
			local box = Frame(card)
			box:SetFrameLevel(card:GetFrameLevel())
			box:SetPoint("TOPLEFT", card, "TOPLEFT")
			box:SetSize(BODY_W, 1)
			box.searchSkip = true
			Round(box, RAISED, RAISED_EDGE, 8)
			box:Hide()
			return box
		end
		local fineBox, optionsBox, soundsBox = CardBox(), CardBox(), CardBox()

		------------------------------------------------- every card's, and Gains
		local every = Frame(body)
		every:SetPoint("TOPLEFT", body, "TOPLEFT")
		every:SetSize(BODY_W, 1)
		do
			local anchor = CreateFrame("Frame", nil, every)
			anchor:SetSize(1, 1)
			anchor:SetPoint("TOPLEFT")
			local stack = kit.Stack(anchor, "header")
			-- (One font for every card type at once.)
			local function Mixed()
				local first
				for n, style in ipairs(ns.CARD_STYLES) do
					local value = tostring(ns.CardStyleRaw(style.id, "Font"))
					if n == 1 then first = value elseif value ~= first then return true end
				end
				return false
			end
			local font = ns.StyleFontChoices and kit.Dropdown(every, {
				get = function() if Mixed() then return "mixed" end return ns.CardStyleRaw(ns.CARD_STYLES[1].id, "Font") end,
				set = function(value)
					if value == "mixed" then return end
					for _, style in ipairs(ns.CARD_STYLES) do ns.GetDB()[ns.CardStyleKey("Font", style.id)] = value end
				end,
			}, function()
				local choices = {}
				if Mixed() then choices[1] = { value = "mixed", text = L["Mixed"] } end
				local general = ns.GeneralStyleValue and ns.GeneralStyleValue("cardFont")
				if general ~= nil then
					choices[#choices + 1] = { value = "general",
						text = ns.SharedStyleSource("cardFont") .. " (" .. ns.StyleFontName(general) .. ")" }
				end
				for _, choice in ipairs(ns.StyleFontChoices()) do choices[#choices + 1] = choice end
				return choices
			end, 220)
			if font then
				local label = stack:Add(kit.Label(every, "GameFontHighlight", L["Font"]), "label")
				label:SetSize(90, 30)
				label:SetJustifyV("MIDDLE")
				font:SetPoint("LEFT", label, "RIGHT", 4, 0)
				kit.Tooltip(font, L["The words' font, for every card type."])
			end
			BuildGeneral(kit, every, stack)
		end
		local gains = Frame(body)
		gains:SetPoint("TOPLEFT", body, "TOPLEFT")
		gains:SetSize(BODY_W, 1)
		-- (2026-12-21: Gains' page as every card's: what it shows and its items in rounded cards, its spot a
		-- row of its own with the others' look; its drawing is its own file's.)
		local gainsBoxes, gainsSpot, gainsStage, PaintGainsStage = {}
		do
			if ns.Gains then ns.Gains.page = canvas end
			for _, key in ipairs({ "gainsCard", "gainsQuality", "gainsHideChat" }) do kit.RecordKey(gains, key) end
			-- The stage over it, as every card's has: the card's lines as they sit on the screen (a sample;
			-- Test plays the real one).
			gainsStage = CreateFrame("Frame", nil, detail)
			gainsStage:SetSize(BODY_W, PREVIEW_H)
			gainsStage:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -28)
			gainsStage.searchSkip = true
			if ns.LookDStage then ns.LookDStage(gainsStage) end
			local function Lane(parent) return parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight") end
			local lineA, metaA, lineB = Lane(gainsStage), Lane(gainsStage), Lane(gainsStage)
			lineA:SetPoint("BOTTOMRIGHT", gainsStage, "BOTTOMRIGHT", -18, 22)
			metaA:SetPoint("RIGHT", lineA, "LEFT", -10, 0)
			lineB:SetPoint("RIGHT", metaA, "LEFT", -26, 0)
			function PaintGainsStage()
				local look = ns.CardLook and ns.CardLook()
				local r, g, b = look and look.combatInR or 1, look and look.combatInG or 0.82, look and look.combatInB or 0
				lineA:SetText(_G.GetCoinText and _G.GetCoinText(21400, " ") or "2g 14s")
				metaA:SetText(L["Money"])
				lineB:SetText(L["Skinning"] .. " 74")
				for _, text in ipairs({ lineA, lineB }) do text:SetTextColor(r, g, b) end
				metaA:SetTextColor(0.8, 0.8, 0.8)
			end
			gainsStage:Hide()
			-- What it shows: a switch each, in one rounded card with the quality of the items (one value,
			-- a click for the rest), as a card's own rows.
			local ROW = CELL_ROW
			local valueX = CELL_LEFT + CELL_NAME + 4
			local shownCard = CreateFrame("Frame", nil, gains)
			shownCard:SetFrameLevel(gains:GetFrameLevel())
			shownCard:SetSize(BODY_W, 10 + (#ns.GAINS_ROWS + 1) * ROW)
			shownCard.searchSkip = true
			Round(shownCard, RAISED, RAISED_EDGE, 8)
			local function Rowed(card, y, text)
				local name = kit.Label(card, "GameFontHighlight", text)
				name:SetPoint("TOPLEFT", card, "TOPLEFT", CELL_LEFT, -(y + 7))
				return name
			end
			local function Switch(card, y, key, tip, x, right)
				local pill = CreateFrame("Button", nil, card)
				ns.MakeSwitchLook(pill, 28, 14)
				if right then pill:SetPoint("RIGHT", card, "RIGHT", -12, 0) else pill:SetPoint("TOPLEFT", card, "TOPLEFT", x, -(y + 7)) end
				pill.searchSkip = true
				pill.Refresh = function(self) ns.PaintSwitchLook(self, ns.GetDB()[key] and true or false) end
				pill:SetScript("OnClick", function(self)
					local value = not ns.GetDB()[key]
					if key == "gainsHideChat" then ns.GainsChat(value) else ns.GetDB()[key] = value end
					kit.Refresh()
				end)
				kit.Tooltip(pill, tip)
				kit.AddControl(pill)
				card.pills = card.pills or {}
				card.pills[key] = pill
				return pill
			end
			for i, row in ipairs(ns.GAINS_ROWS) do
				local y = 4 + (i - 1) * ROW
				Rowed(shownCard, y, L[row[2]])
				Switch(shownCard, y, row[1], L[row[3]], valueX)
				kit.RecordKey(gains, row[1])
			end
			local qualityY = 4 + #ns.GAINS_ROWS * ROW
			Rowed(shownCard, qualityY, L["Item quality"])
			local quality = ValueButton(kit, shownCard, 190)
			quality:SetPoint("TOPLEFT", shownCard, "TOPLEFT", valueX, -(qualityY + 2))
			quality.searchLabel = L["Item quality"]
			kit.Tooltip(quality, L["The lowest quality of the items it shows."])
			quality.Refresh = function(self)
				local now = ns.GetDB().gainsQuality or 0
				for _, each in ipairs(ns.GAINS_QUALITY) do
					if each[1] == now then self:Set("plain", L[each[2]]) end
				end
				self:SetEnabled(ns.GetDB().gainsItems and true or false)
			end
			quality:SetScript("OnClick", function(self)
				local items = {}
				for _, each in ipairs(ns.GAINS_QUALITY) do items[#items + 1] = { value = each[1], text = L[each[2]] } end
				OpenPicker({ anchor = self,
					columns = { { kind = "item", tw = 170, th = 22, items = items } },
					lit = function(value) return value == (ns.GetDB().gainsQuality or 0) end,
					pick = function(value)
						ns.GetDB().gainsQuality = value
						kit.Refresh()
					end })
			end)
			-- Its chat lines: a card of its own, the name and one switch (as Show in's).
			local chatCard = CreateFrame("Frame", nil, gains)
			chatCard:SetFrameLevel(gains:GetFrameLevel())
			chatCard:SetSize(BODY_W, 36)
			chatCard.searchSkip = true
			Round(chatCard, RAISED, RAISED_EDGE, 8)
			local chatName = kit.Label(chatCard, "GameFontHighlight", L["Keep these lines out of chat"])
			chatName:SetPoint("LEFT", chatCard, "LEFT", CELL_LEFT, 0)
			Switch(chatCard, 0, "gainsHideChat", L["The chat lines for what the card shows aren't printed."], nil, true)
			gainsBoxes[1], gainsBoxes[2] = shownCard, chatCard
			shownCard.quality = quality
			-- The spot: its row, as the card pages' own (Move it, or back to the default).
			gainsSpot = Frame(gains)
			gainsSpot:SetSize(BODY_W, 40)
			Round(gainsSpot, RAISED, RAISED_EDGE, 8)
			local spotName = kit.Label(gainsSpot, "GameFontHighlight", L["Position"])
			spotName:SetPoint("LEFT", gainsSpot, "LEFT", CELL_LEFT, 0)
			local function Moving() return ns.Gains and ns.Gains.State().moving end
			local back = RoundButton(gainsSpot, 100, 22, L["Default spot"])
			back:SetPoint("RIGHT", gainsSpot, "RIGHT", -8, 0)
			local move = RoundButton(gainsSpot, 110, 22, L["Move the card"])
			move:SetPoint("RIGHT", back, "LEFT", -6, 0)
			local function PaintMove()
				move.lit = Moving() and true or false
				move:SetText(move.lit and L["Done"] or L["Move the card"])
				move:Paint()
			end
			move:SetScript("OnClick", function()
				ns.Gains.Moving(not Moving())
				PaintMove()
			end)
			back:SetScript("OnClick", function()
				ns.GetDB().gainsSpot = nil
				if Moving() then ns.Gains.Moving(true) end
			end)
			kit.Tooltip(move, L["Drag the card where you want it."])
			-- (Left as dragged once its settings are away: another row picked, or the page shut.)
			gains:HookScript("OnHide", function()
				if Moving() then
					ns.Gains.Moving(false)
					PaintMove()
				end
			end)
			gainsSpot.moveButton, gainsSpot.backButton = move, back
		end

		----------------------------------------------------------------- painting
		function Layout()
			local y = 0
			local function Put(block, height, inset)
				block:ClearAllPoints()
				block:SetPoint("TOPLEFT", card, "TOPLEFT", inset or 0, -y)
				if inset then block:SetWidth(BODY_W - inset) end -- (inside its card's right edge too)
				block:Show()
				if height then block:SetHeight(height) end
				y = y + block:GetHeight() + 4
			end
			if CARD.sel == "card" or IsGroup() then
				-- (A group: the look's rows for all its cards, and nothing of a card's alone.)
				local grouped = IsGroup()
				local bag = not grouped and CARD.now == "sleepBag"
				local styleOff = not grouped and ns.CardPartOff(CARD.now, "style")
				if bag or grouped then scope:Hide() else Put(scope) end
				-- (The Sleeping bag's line has no card type: its card is only the Reset, and only when it has changes.)
				if bag and #OwnNames(CARD.now) == 0 then lookRow:Hide() else Put(lookRow) end
				local boxTop = y -- (the settings' card starts under the Type card)
				-- (Its Look is of the card, not of "all of its type".)
				local ownLook = grouped or CARD.scope ~= "all"
				base:SetShown(ownLook and not bag)
				lookName:SetShown(not bag)
				lookType:SetShown(not ownLook and not bag)
				-- (Its switch only when there's something for it to switch off.)
				if not grouped and (styleOff or #OwnNames(CARD.now) > 0) then Put(lookHead) else lookHead:Hide() y = y + 3 end
				local lookHolder, holderY
				for kind, holder in pairs(looks) do
					local shown = not styleOff and (kind == "line") == bag
					if shown then
						lookHolder, holderY = holder, y
						Put(holder, holder.grid:GetHeight())
					else
						holder:Hide()
					end
				end
				-- (One rounded panel round the look's rows, from Look to Stays; Fine-tune's its own, under it.)
				panelBox:ClearAllPoints()
				panelBox:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -boxTop)
				if lookHolder then
					local foldAt = holderY + lookHolder.grid.foldTop
					panelBox:SetSize(BODY_W, math.max(1, holderY + lookHolder.grid.splitY - boxTop))
					fineBox:ClearAllPoints()
					fineBox:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -foldAt)
					fineBox:SetSize(BODY_W, math.max(1, y - 4 - foldAt))
					fineBox:Show()
				else
					panelBox:SetSize(BODY_W, math.max(1, y - 4 - boxTop))
					fineBox:Hide()
				end
				panelBox:Show()
				if grouped then
					shows:Hide()
					optionsHead:Hide()
					options:Hide()
					optionsBox:Hide()
					soundsHead:Hide()
					sounds:Hide()
					soundsBox:Hide()
				else
					Put(shows, CARD.showOpen and SHOW_OPEN_H or SHOW_H)
					-- (No settings of its own: no header, unless switched off before.)
					local optionsDeep = Depth(options)
					if optionsDeep < 2 and not ns.CardPartOff(CARD.now, "settings") then
						optionsHead:Hide()
						options:Hide()
						optionsBox:Hide()
					else
						local top = y
						Put(optionsHead)
						Put(options, optionsDeep + 6, 8) -- (room under its last line)
						if not options.fitted and options:GetLeft() then
							options.fitted = true
							options.stack:FitInline()
						end
						optionsBox:ClearAllPoints()
						optionsBox:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -top)
						optionsBox:SetSize(BODY_W, math.max(1, y - 4 - top))
						optionsBox:Show()
					end
					-- (A card with no sound rules of its own has no Sounds card, as with no Options.)
					local noSounds = ns.CardSoundCount and ns.CardSoundCount(CARD.now) == nil
						and not ns.CardPartOff(CARD.now, "sounds")
					if bag or noSounds then soundsHead:Hide() sounds:Hide() soundsBox:Hide() else
						local top = y
						Put(soundsHead)
						-- (Shut to start: its rules come only as the head is opened, and not while it's switched off.)
						if ns.CardPartOff(CARD.now, "sounds") or not CARD.soundsOpen then
							sounds:Hide()
						else
							Put(sounds, math.max(1, Depth(sounds)), 8)
						end
						soundsBox:ClearAllPoints()
						soundsBox:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -top)
						soundsBox:SetSize(BODY_W, math.max(1, y - 4 - top))
						soundsBox:Show()
					end
				end
				card:SetHeight(y)
				body:SetHeight(y + 8)
			else
				panelBox:Hide()
				if CARD.sel == "gains" then
					-- (Each part in a rounded card, a step apart; then its spot's row.)
					local gy = 0
					for _, box in ipairs(gainsBoxes) do
						box:ClearAllPoints()
						box:SetPoint("TOPLEFT", gains, "TOPLEFT", 0, -gy)
						box:Show()
						gy = gy + box:GetHeight() + 4
					end
					gainsSpot:ClearAllPoints()
					gainsSpot:SetPoint("TOPLEFT", gains, "TOPLEFT", 0, -gy)
					gy = gy + gainsSpot:GetHeight() + 4
					gains:SetHeight(gy)
					body:SetHeight(gy + 8)
				else
					every:SetHeight(math.max(1, Depth(every)))
					body:SetHeight(every:GetHeight() + 8)
				end
			end
		end

		CARD.layout = Layout -- (Fine-tune's head lays the cards out again as it opens)

		function Repaint()
			local db = ns.GetDB()
			local base2 = CARD.sel == "card" and CARD.scope == "all" and ns.CardBase(CARD.now)
			local grouped = IsGroup()
			for group, head in pairs(heads) do
				local lit = (grouped and CARD.group == group) or head.over
				head.label:SetTextColor(lit and 1 or 0.5, lit and 0.82 or 0.5, lit and 0 or 0.5)
			end
			pickBox.row = nil
			for _, row in ipairs(rows) do
				local picked = (CARD.sel == "card" and row.id == CARD.now) or row.id == CARD.sel
				local event = ns.CARD_BY_ID[row.id]
				local shared = base2 and event and ns.CardBase(row.id) == base2 or grouped and row.group == CARD.group
				if picked and row:IsShown() then
					pickBox:ClearAllPoints()
					pickBox:SetAllPoints(row)
					pickBox.row = row
					hoverBox:Hide()
				end
				-- (The cards the change reaches: a faint rounded box each, made the first time.)
				local share = shareBoxes[row]
				if shared and not picked and row:IsShown() then
					if not share then
						share = MakeBox(LEVEL + 2, SHARED, CLEAR)
						shareBoxes[row] = share
					end
					share:ClearAllPoints()
					share:SetAllPoints(row)
					share:Show()
				elseif share then
					share:Hide()
				end
				if event then
					row.dot:SetColorTexture(TypeColor(ns.CardBase(row.id)))
				else
					row.dot:SetColorTexture(1, 0.82, 0, 1)
				end
				local on = not row.key or db[row.key] and (not (event and event.needs) or db[ns.CARD_BY_ID[event.needs].on])
				row.name:SetAlpha(on and 1 or 0.45)
				if row.pill then ns.PaintSwitchLook(row.pill, db[row.key] and true or false) end
			end
			pickBox:SetShown(pickBox.row ~= nil)
			if grouped then
				local count = 0
				for _, each in ipairs(GROUPS) do
					if own.Is(each) then count = count + 1 end
				end
				ownReset:SetShown(count > 0)
				ownReset:SetText(L["Reset (%d)"]:format(count))
				ns.PaintSwitchLook(groupPill, GroupOn())
				return
			end
			if CARD.sel ~= "card" then return end
			local style = ns.CardBase(CARD.now)
			local info = ns.CARD_STYLE_BY_ID[style]
			local typeName = info and L[info.name] or L["Lower third"]
			local users = #ns.CardStyleUsers(style)
			allButton.text:SetText(L["All %s cards (%d)"]:format(typeName, users))
			lookType:SetText(typeName)
			for _, button in ipairs({ oneButton, allButton }) do
				local on = (button == allButton) == (CARD.scope == "all")
				button.lit = on
				button:Paint()
			end
			local count = 0
			if CARD.scope == "all" and CARD.now ~= "sleepBag" then
				for _, each in ipairs(GROUPS) do
					for _, field in ipairs(each[2]) do
						if ns.CardStyleIsOwn(style, field) then count = count + 1 break end
					end
				end
			else
				count = #OwnNames(CARD.now)
			end
			ownReset:SetShown(count > 0)
			ownReset:SetText(L["Reset (%d)"]:format(count))
			for _, head in ipairs({ lookHead, optionsHead, soundsHead }) do
				ns.PaintSwitchLook(head.pill, not ns.CardPartOff(CARD.now, head.part))
			end
			-- (Sounds: a + or - on its name, and what's in it, or Off.)
			local soundsOff = ns.CardPartOff(CARD.now, "sounds")
			soundsHead.label:SetText((CARD.soundsOpen and not soundsOff and "- " or "+ ") .. soundsHead.text)
			local rules = ns.CardSoundCount and ns.CardSoundCount(CARD.now)
			soundsHead.summary:SetText(soundsOff and L["Off"] or rules and
				(rules == 1 and L["1 rule"] or L["%d rules"]:format(rules)) or "")
		end

		function Select(id)
			ClosePicker()
			if id == "all" or id == "gains" then
				CARD.sel = id
			else
				-- (A card's Show in and Sounds start shut, whichever was open before.)
				if CARD.now ~= id then CARD.showOpen, CARD.soundsOpen = false, false end
				CARD.sel, CARD.now = "card", id
			end
			bodyScroll:SetVerticalScroll(0)
			kit.Refresh()
			Layout()
			C_Timer.After(0, Layout)
		end
		-- A group's page (2026-12-21): the first of its cards plays in the preview.
		local function SelectGroup(name)
			ClosePicker()
			local cards = GroupCards(name)
			if not cards[1] then return end
			CARD.sel, CARD.group, CARD.scope = "group", name, "one"
			CARD.showOpen, CARD.soundsOpen = false, false
			CARD.now, CARD.view = cards[1], cards[1]
			bodyScroll:SetVerticalScroll(0)
			kit.Refresh()
			Layout()
			C_Timer.After(0, Layout)
		end
		ns.CardGroupPick = SelectGroup

		-- Last of the page's refreshes: which part shows, and each at its height.
		local watch = CreateFrame("Frame", nil, content)
		watch:SetSize(1, 1)
		watch:Hide()
		watch.pageSwitch = false
		watch.Refresh = function()
			local grouped = IsGroup()
			local isCard = CARD.sel == "card" or grouped
			card:SetShown(isCard)
			every:SetShown(CARD.sel == "all")
			gains:SetShown(CARD.sel == "gains")
			gainsStage:SetShown(CARD.sel == "gains")
			if CARD.sel == "gains" then PaintGainsStage() end
			preview:SetShown(isCard)
			test:SetShown(isCard or CARD.sel == "gains") -- (Gains plays its own, on the screen)
			nextCard:SetShown(grouped)
			groupPill:SetShown(grouped)
			PlaceBody()
			if grouped then
				name:SetText(("%s (%d)"):format(L[CARD.group], #GroupCards(CARD.group)))
				for _, drawer in pairs(drawers) do drawer:Hide() end
			elseif isCard then
				local event = ns.CARD_BY_ID[CARD.now] or ns.CARD_EVENTS[1]
				CARD.now = event.id
				name:SetText(L[event.name])
				-- (Its Show in row only while the Show in pill is open.)
				Drawer(event.id)
				for id, drawer in pairs(drawers) do drawer:SetShown(id == event.id and CARD.showOpen == true) end
				PaintShow()
			else
				name:SetText(CARD.sel == "gains" and L["Gains"] or L["All cards"])
			end
			Repaint()
			Layout()
		end
		kit.AddControl(watch)

		-- (As tall as the window shows: the list and the settings scroll, not the page.)
		local function Fit()
			local scroll = content:GetParent()
			local top, mine = content:GetTop(), area:GetTop()
			local view = scroll and scroll:GetHeight() or 0
			if not (top and mine and view > 0) then return end
			-- (The page is its lowest widget plus 16: under that, no page scroll.)
			area:SetHeight(math.max(360, view - (top - mine) - 24))
		end
		local function Show()
			Fit()
			kit.Refresh()
			C_Timer.After(0, function()
				Fit()
				Layout()
			end)
		end

		-- (A row shown and scrolled to: links, /cine find and the tests.)
		function ns.CardEventFlash(id)
			-- (Its row is in the list: whatever the list was narrowed to is let go.)
			if (CARD.find ~= "" or CARD.filter) and rows[id] and not rows[id]:IsShown() then
				CARD.filter = nil
				search:SetText("")
				CARD.find = ""
				Relayout()
			end
			Select(id)
			local row = rows[id]
			if row then
				local _, _, _, _, y = row:GetPoint(1)
				local room = math.max(0, list:GetHeight() - listScroll:GetHeight())
				listScroll:SetVerticalScroll(math.max(0, math.min(room, -(y or 0) - 40)))
			end
		end
		-- (What the page tests read.)
		ns.cardEventsPage = { rows = rows, list = list, area = area, preview = preview, scope = scope,
			one = oneButton, all = allButton, look = base, looks = looks, options = options, sounds = sounds,
			listScroll = listScroll, bodyScroll = bodyScroll, canvas = canvas,
			Pick = function(id) Select(id) end, Picked = function() return CARD.sel == "card" and CARD.now or CARD.sel end,
			Scope = function() return CARD.scope end,
			SetScope = function(value) CARD.scope = value kit.Refresh() end,
			Fine = function(value) CARD.fine = value kit.Refresh() Layout() end,
			-- (2026-12-21: Fine-tune, Show in and Sounds as cards of their own.)
			fineBox = fineBox, optionsBox = optionsBox, soundsBox = soundsBox, shows = shows, showPill = showPill,
			soundsHead = soundsHead, optionsHead = optionsHead,
			ShowIn = function(value) CARD.showOpen = value kit.Refresh() Layout() end,
			Sounds = function(value) CARD.soundsOpen = value kit.Refresh() Layout() end,
			Drawers = drawers,
			StyleChoices = StyleChoices, SpotOf = SpotOf, FieldOf = FieldOf,
			-- (2026-12-21: the search, the filter, the groups and the pickers.)
			heads = heads, search = search, filterButton = filterButton, nextCard = nextCard, groupPill = groupPill,
			-- (2026-12-21: the rounded boxes.)
			panels = panels, pickBox = pickBox, hoverBox = hoverBox, panelBox = panelBox, test = test, scopeBar = scope,
			-- (The words typed; its script run once more: the same words do nothing.)
			Find = function(words)
				search:SetText(words or "")
				local typed = search:GetScript("OnTextChanged")
				if typed then typed(search) end
			end,
			Filter = function(kind, id)
				CARD.filter = kind and { kind, id, id } or nil
				Relayout()
			end,
			FilterNow = function() return CARD.filter end, lookType = lookType, typeBox = lookRow,
			Relayout = Relayout, OpenFilter = OpenFilter, PickGroup = SelectGroup,
			Group = function() return IsGroup() and CARD.group or nil end,
			-- (2026-12-21: Gains' page.)
			gains = gains, gainsStage = gainsStage, gainsBoxes = gainsBoxes, gainsSpot = gainsSpot,
			Viewed = Viewed, Targets = function() return { unpack(Targets()) } end, Trial = TRIAL }

		canvas:SetScript("OnShow", kit.PageShown(Show, content))
		canvas:HookScript("OnHide", ClosePicker)
	end
	ns.LazyPageBody(canvas, "Card Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card Vision")
end

end) -- (ns.Module "visions")
