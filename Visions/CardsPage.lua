-- Card Vision's page (Tools/card-vision-one-page-plan.md, the mock Tools/card-vision-one-page-mock.src.html): the real card
-- stays on top, over your screen with its letterbox up, and under it one of three views: home (the six groups, each with
-- its cards), a card (its look, its own settings, + More), Gains. The words on the picture drag to one of the five spots.
-- A change is the card's own; a line under it then offers it to the card's whole type or its group. Lines and boxes:
-- UI/CardKit.lua's; each card's own settings: CardOptions.lua; the card: CombatVision.lua's own code, so what's shown is
-- what you get. One set of rows for all the cards, filled for the one that's open.
-- Cost: nothing outside the open page. A change draws the picture's card once; a loop runs only while its eye plays, its
-- words are dragged or a card's row is pointed at. The looks' tiles are made the first time Look opens, a card's sound
-- rules the first time its Sound does.

local _, ns = ...
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

-- What the page shows: a view ("home", "card" or "gains") and the card that's open.
local CARD = { view = "home", now = "zone" }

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
	if event and not ns.CARD_BY_ID[event] then event = nil end -- (a card the other client has)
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

-- What each card is, on its row and its name.
local TIPS = {
	combatIn = "As a fight starts: a word (Combat), a pulse around the screen's edges and a sound.",
	combatPvp = "As a fight against players starts (in a battleground, an arena or out in the world), its own " ..
		"words and look in place of the Entering combat card.",
	combatOut = "As a fight ends: a word (Respite) and a sound. Skipped after fights shorter than the time set " ..
		"here.",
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
		"Pick which of those show, and their words.",
	cleared = "As a dungeon's or raid's last boss goes down: its name, the time since you came in and how many " ..
		"times you died.",
	discover = "A place new to you: a zone the first time you're there, a subzone as the game says you " ..
		"discovered it, a dungeon or raid the first time you go in. In place of the Zone or Subzone card.",
	newZone = "A whole zone new to you (Westfall, Duskwood) gets a card of its own: its name big in the middle of " ..
		"the screen, in place of New place discovered's. Subzones, dungeons and raids stay on New place " ..
		"discovered. Only with New place discovered ticked.",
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
	death = "A moment after you die: YOU DIED across the middle of the screen, \"wasted\" or words of your own. " ..
		"Only with Death Vision on.",
	bossDown = "As a dungeon or raid boss goes down, or a world boss you fought: VICTORY ACHIEVED in the top " ..
		"bar in gold, its name under it. Change its words.",
	felled = "As a rare you have targeted dies (yours, not someone else's): ENEMY FELLED across the middle " ..
		"of the screen in gold, its name under it. Change its words.",
	revived = "As you come back to life, resurrected or back in your body: VITALITY RESTORED across the " ..
		"middle of the screen in gold, the flip side of YOU DIED.",
}
local FIGHT_OPTS = { anyFight = true, omit = { combatShow = true, enemyShow = true, friendlyShow = true } }
local STORY_OPTS = { anyFight = true, quiet = true, omit = { enemyShow = true, friendlyShow = true } }

local W, HEIGHT, HEAD = ns.CARD_WIDTH, 220, 40 -- (the picture, and a card's name under it)
local AT, INNER = 200, 552 -- (where a line's control starts, a box's inside: UI/CardKit.lua's)
local BAR = 30 -- (the picture's letterbox bars: always up, and tall enough for a bar card's words to be read)
local ZOOM = 1.5 -- (the picture's words, over how big they'd be on a screen its size: to read them)
local GOLD, NONE = { 1, 0.82, 0, 1 }, { 0, 0, 0, 0 }
local SCENES = { Combat = "arathi", ["Bosses and rares"] = "dungeon", Places = "forest", Travel = "forest",
	["Your story"] = "monastery", Progress = "winter", ["Player vs. player"] = "arathi" }
-- (A card's name in a word, for its group's line.)
local SHORT = { combatIn = "Entering", combatPvp = "PvP", combatOut = "Leaving", error = "Errors", departure = "Flights" }
local SWATCHES = { { 0.95, 0.88, 0.65, "Parchment" }, { 1, 0.82, 0.35, "Gold" }, { 0.89, 0.13, 0.22, "Red" },
	{ 0.35, 0.65, 1, "Blue" }, { 0.71, 0.73, 0.51, "Sage" }, { 1, 1, 1, "White" } }
-- The five spots: name, tip; the mark on a 46 x 26 screen; its place on the picture as the words are dragged.
local SPOTS = {
	{ "top", "Top bar", "Top letterbox bar", { 8, 2, 30, 4 }, { 100, 2, 360, 26 } },
	{ "screen", "Screen center", "In the middle of the screen, or low on it for a subtitle.", { 11, 10, 24, 6 }, { 130, 78, 300, 64 } },
	{ "banner", "Banner", "Big words across the middle of the screen on a dark band.", { 1, 9, 44, 8 }, { 4, 84, 552, 52 } },
	{ "third", "Lower third", "Lower third: low on the left of the screen, like a name caption in a movie, its line " ..
		"fading out to the right.", { 4, 15, 20, 4 }, { 26, 140, 240, 44 } },
	{ "bottom", "Bottom bar", "Bottom letterbox bar", { 8, 20, 30, 4 }, { 100, 192, 360, 26 } },
}
-- The types shown first, the rest under More looks.
local FIRST = { "milestone", "rare", "place", "headline", "danger", "respite", "triumph", "ticker", "victory", "death" }
local ROW_LISTS_FIGHT = { "combatIn", "combatPvp", "combatOut" } -- (one sound list between them)
-- What a card can have of its own, as one thing to a player: { name, its look's settings }.
local OWN = {
	{ "Position", { "Place", "Style" } }, { "Color", { "R", "G", "B" } }, { "Size", { "Size" } }, { "Size in the bar", { "BarScale" } },
	{ "Stays for", { "Hold" } }, { "Animation", { "Anim" } }, { "Font", { "Font" } }, { "Outline", { "Outline" } },
	{ "Outline color", { "OutlineR", "OutlineG", "OutlineB" } }, { "Shadow", { "Shadow" } }, { "Capitals", { "Caps" } },
	{ "Word per line", { "Stack" } }, { "Icon", { "IconShow" } }, { "Icon picture", { "Icon" } }, { "Small font", { "SmallFont" } },
	{ "Small size", { "SmallSize" } }, { "Small color", { "SmallColor", "SmallR", "SmallG", "SmallB" } },
	{ "Edge pulse", { "Pulse" } }, { "Pulse color", { "PulseR", "PulseG", "PulseB" } }, { "Move across", { "OffsetX" } },
	{ "Move up", { "OffsetY" } }, { "Align", { "Align" } }, { "With no letterbox", { "BarFallback" } },
}
-- (The Sleeping bag is a line in the top bar, not a card: only these do anything there.)
local BAG = { R = true, G = true, B = true, BarScale = true, Font = true, Outline = true, Shadow = true, Align = true }

local function DB() return ns.GetDB() end
local function Near(a, b) return math.abs((tonumber(a) or 0) - (tonumber(b) or 0)) < 0.0005 end
local function Same(a, b) return a == b or type(a) == "number" and type(b) == "number" and Near(a, b) end
local function Raw(field, id) return ns.CardRaw(id or CARD.now, field) end
-- A look setting of a card's own. The same as it has without one: none, so it still follows its type.
local function Put(field, value, id)
	local key = ns.CardKey(field, id or CARD.now)
	DB()[key] = ns.DEFAULTS[key]
	if not Same(Raw(field, id), value) then DB()[key] = value end
end
local function IsOwn(fields, id)
	id = id or CARD.now
	for _, field in ipairs(fields) do
		if (id ~= "sleepBag" or BAG[field]) and ns.CardIsOwn(id, field) then return true end
	end
	return false
end
local function Clear(fields, id)
	for _, field in ipairs(fields) do
		local key = ns.CardKey(field, id or CARD.now)
		DB()[key] = ns.DEFAULTS[key]
	end
end
local function OwnNames(id)
	local names = {}
	for _, each in ipairs(OWN) do if IsOwn(each[2], id) then names[#names + 1] = L[each[1]] end end
	return names
end
local function Spot(style, place)
	if style == "banner" then return "banner" end
	return (place == "top" or place == "bottom" or place == "third") and place or "screen"
end
local function SpotNow() return Spot(Raw("Style"), Raw("Place")) end
local function Bag() return CARD.now == "sleepBag" end
local function InBar()
	local spot = SpotNow()
	return Bag() or spot == "top" or spot == "bottom"
end
-- (Its whole card a souls banner: that has a look of its own, so none of the card's does anything.)
local function Souled() return (CARD.now == "cleared" or CARD.now == "streak") and DB()["cardSouls_" .. CARD.now] == "souls" end
local SHIPPED = { revived = 0.15 } -- (v2.1.73 and v2.1.74's start, kept for their players: Migrations.lua's cardSpotsKeptV1)
local function PutSpot(value)
	-- (A card that shipped higher than its spot, Vitality restored: from there no more. B221.)
	local shipped = SHIPPED[CARD.now] or ns.DEFAULTS[ns.CardKey("OffsetY", CARD.now)]
	if value ~= SpotNow() and type(shipped) == "number" and shipped ~= 0 and Near(Raw("OffsetY"), shipped) then Put("OffsetY", 0) end
	if value == "banner" then
		Put("Style", "banner")
	else
		if Raw("Style") == "banner" then Put("Style", "title") end
		Put("Place", value)
	end
end

-- The cards of a group, in the list's order (made once). all: the Sleeping bag too.
local groups
local function Groups()
	if groups then return groups end
	groups = {}
	local byName = {}
	for _, group in ipairs(ns.CARD_GROUPS) do
		byName[group.name] = { name = group.name, all = {}, cards = {} }
		groups[#groups + 1] = byName[group.name]
	end
	for _, event in ipairs(ns.CardEventsGrouped()) do
		local group = byName[event.group]
		group.all[#group.all + 1] = event
		if event.id ~= "sleepBag" then group.cards[#group.cards + 1] = event end
	end
	return groups
end
local function GroupOf(id)
	for _, group in ipairs(Groups()) do
		if id == "gains" and group.name == "Progress" then return group end
		for _, event in ipairs(group.all) do if event.id == id then return group end end
	end
end
local function TypeUsers(style)
	local n = 0
	for _, event in ipairs(ns.CardStyleUsers(style)) do if event.id ~= "sleepBag" then n = n + 1 end end
	return n
end

-- The three buttons under a changed card. Its own values onto its type (then off the card, unless without them it'd show
-- something else: a card that follows another's); onto its group's cards; off.
local function OwnFields()
	local fields = {}
	for _, each in ipairs(OWN) do
		if IsOwn(each[2]) then
			for _, field in ipairs(each[2]) do fields[#fields + 1] = { field, Raw(field) } end
		end
	end
	return fields
end
local function ToType()
	local style, fields = ns.CardBase(CARD.now), OwnFields()
	for _, each in ipairs(fields) do
		DB()[ns.CardStyleKey(each[1], style)] = Same(ns.CardStyleRaw(style, each[1], true), each[2]) and "default" or each[2]
	end
	for _, each in ipairs(fields) do
		local key = ns.CardKey(each[1], CARD.now)
		DB()[key] = "default"
		if not Same(Raw(each[1]), each[2]) then DB()[key] = each[2] end
	end
end
local function ToGroup()
	local fields = OwnFields()
	for _, event in ipairs(GroupOf(CARD.now).cards) do
		for _, each in ipairs(fields) do
			Put(each[1], each[2], event.id)
			-- (One that follows another's look: its own all the same, or a Reset on that one would take it back here.)
			if event.parent and Same(Raw(each[1], event.id), each[2]) then DB()[ns.CardKey(each[1], event.id)] = each[2] end
		end
	end
end
local function ResetCard()
	for _, each in ipairs(OWN) do Clear(each[2]) end
end
local function TypeChanged(style)
	for _, field in ipairs(ns.CARD_FIELDS) do if ns.CardStyleIsOwn(style, field[1]) then return true end end
	return false
end
local function ResetType(style)
	for _, field in ipairs(ns.CARD_FIELDS) do DB()[ns.CardStyleKey(field[1], style)] = "default" end
end

-- A font's list, Visions Style's first by the font it gives. first: another first choice, { value, text }.
local function Fonts(key, first)
	return function()
		local list = { first }
		local general = ns.GeneralStyleValue and ns.GeneralStyleValue(key)
		if general ~= nil then
			list[#list + 1] = { value = "general", text = ns.SharedStyleSource(key) .. " (" .. ns.StyleFontName(general) .. ")" }
		end
		for _, choice in ipairs(ns.StyleFontChoices()) do list[#list + 1] = choice end
		return list
	end
end

-- (Its old pages' names, still asked for by links and saved ones: what each showed, on the one page.)
function ns.CardsOldPage(page)
	local view = page == "Card Gains" and "gains" or (page == "Card Settings" or page == "Card Style" or page == "Card Sounds") and "card"
		or (page == "Card General" or page == "Card Styles") and "home"
	if not view then return end
	CARD.view, CARD.more = view, page == "Card General"
	if CARD.Go then CARD.Go(view, nil, CARD.more) end
end

function ns.CreateCardsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Card Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local titleSpot = CreateFrame("Frame", nil, content)
	titleSpot:SetSize(1, 18)
	titleSpot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = titleSpot, title
	kit.PageSwitch(content, "cards", L["Enable Page"], L["Turns all cards on or off."], title)

	ns.LazyPageBody(canvas, "Card Vision", function()
	local C = ns.CardColors()
	local hover, trial -- (a card's row pointed at; a look not picked yet: { Base = } or settings by name)
	local play, drag, Draw, Go
	local spec = { key = "cards" }
	local P = ns.CardPage(kit, canvas, content, spec)
	local Words, Lit = P.Words, P.Lit
	local function Home() return CARD.view == "home" end
	local function InCard() return CARD.view == "card" end
	local function InGains() return CARD.view == "gains" end
	local function Looks() return not Souled() end
	-- (Its look under Enable Style, off: for who had it off before 2026-12-25, Core.lua's StyleHoldsOwn.)
	local function LookHeld() return P.On() and not ns.StyleOn("cards") end
	local function HasMore() return InCard() and Looks() and not LookHeld() end
	local function InMore() return HasMore() and P.moreOpen and true or false end
	local function Card() return not Bag() and not Souled() end
	local function Viewed() return hover or InGains() and "gains" or CARD.now end
	local function Changed()
		P.Touched()
		kit.Refresh()
	end

	-- What the page's Reset puts back.
	for _, field in ipairs(ns.CARD_FIELDS) do
		kit.RecordKey(content, ns.CardKey(field[1]))
		for _, event in ipairs(ns.CARD_EVENTS) do kit.RecordKey(content, ns.CardKey(field[1], event.id)) end
		for _, style in ipairs(ns.CARD_STYLES) do kit.RecordKey(content, ns.CardStyleKey(field[1], style.id)) end
	end
	for _, event in ipairs(ns.CARD_EVENTS) do
		kit.RecordKey(content, "cardBase_" .. event.id)
		kit.RecordKey(content, "tabOn:Card:" .. event.id .. ":sounds")
		if event.inFight then kit.RecordKey(content, "cardFight_" .. event.id) end
		if ns.DEFAULTS["cardSounds_" .. event.id] ~= nil then kit.RecordKey(content, "cardSounds_" .. event.id) end
		P.RowKeys("card:" .. event.id, "cardAlways_" .. event.id)
	end
	kit.RecordKey(content, "cardThirdX") -- (the lower third's spot, moved in Edit Mode: Reset puts it back)
	kit.RecordKey(content, "cardThirdY")
	kit.RecordKey(content, "combatSounds") -- (the fights' and the bosses' sound rules; Time of day's)
	kit.RecordKey(content, "cardTimeSounds")

	-- The picture -----------------------------------------------------------------------------------------------------
	local stage, bars, gainsWords
	local function HandOver() return P.On() and InCard() and Card() end
	local function Group() return CARD.group or GroupOf(CARD.now).name end
	-- What the eye plays: the card that's open, else its group's cards that are on.
	local function Playing()
		if trial or not Home() then return { Viewed() } end
		local list = {}
		for _, group in ipairs(Groups()) do
			if group.name == Group() then
				for _, event in ipairs(group.all) do if DB()[event.on] then list[#list + 1] = event.id end end
				if group.name == "Progress" and DB().gainsCard then list[#list + 1] = "gains" end
			end
		end
		return list
	end
	local picture = P.Picture({ height = HEIGHT, scene = "forest", key = "card_picture", name = L["Card Vision"],
		tip = L["Plays the card here."],
		seconds = function()
			local all = 3
			for _, id in ipairs(Playing()) do all = all + (tonumber(id ~= "gains" and Raw("Hold", id)) or 3) + 5 end
			return all
		end,
		made = function(made)
			made.scene:SetVertexColor(0.8, 0.8, 0.8)
			bars = {}
			for i, side in ipairs({ "TOP", "BOTTOM" }) do
				bars[i] = made.fx:CreateTexture(nil, "ARTWORK")
				bars[i]:SetColorTexture(0, 0, 0, 1)
				bars[i]:SetHeight(BAR)
				bars[i]:SetPoint(side .. "LEFT")
				bars[i]:SetPoint(side .. "RIGHT")
			end
			stage = CreateFrame("Frame", nil, made)
			stage:SetSize(W, HEIGHT)
			stage:SetPoint("TOPLEFT")
		end,
		draw = function(_, t) return Draw(t) end })
	-- Gains' words: its line where it comes up on your screen (B253).
	gainsWords = CreateFrame("Frame", nil, picture)
	gainsWords:SetAllPoints()
	do
		local line = CreateFrame("Frame", nil, gainsWords)
		line:SetSize(1, 16)
		local money, small, skill = Words(line, "GameFontHighlight", "RIGHT"), Words(line, "GameFontHighlightSmall", "RIGHT"),
			Words(line, "GameFontHighlight", "RIGHT")
		P.gainsLine = line -- (the tests')
		local function Wide(text) return tonumber(text:GetStringWidth()) or 0 end
		-- The real line's spot, as a share of the screen. No room left of it: smaller, then moved right.
		local function PutLine()
			if not ns.Gains then return end
			local x, y, rule = ns.Gains.Spot()
			local left, floor_, width, height = ns.ScreenRect()
			local right = (x - left) / width * W
			-- (In the bottom bar, unless you dragged it or it's over your action bars.)
			local mid = (rule == "yours" or rule == "above") and (y - floor_ + 12) / height * HEIGHT or BAR / 2
			local long = math.max(Wide(money) + 10 + Wide(small) + 26 + Wide(skill), 1)
			local k = math.min(1, math.max(0.6, (right - 6) / long))
			right = math.min(math.max(right, long * k + 6), W - 6)
			mid = math.min(math.max(mid, 10), HEIGHT - 10)
			line:SetScale(k)
			line:ClearAllPoints()
			line:SetPoint("RIGHT", gainsWords, "BOTTOMLEFT", right / k, mid / k)
		end
		small:ClearAllPoints()
		small:SetPoint("RIGHT", money, "LEFT", -10, 0)
		skill:ClearAllPoints()
		skill:SetPoint("RIGHT", small, "LEFT", -26, 0)
		small:SetTextColor(0.8, 0.8, 0.8)
		function gainsWords.Paint()
			local look = ns.CardLook()
			for _, text in ipairs({ money, skill }) do text:SetTextColor(look.combatInR, look.combatInG, look.combatInB) end
			money:SetText(_G.GetCoinText and _G.GetCoinText(21400, " ") or "2g 14s")
			small:SetText(L["Money"])
			skill:SetText(L["Skinning"] .. " 74")
			PutLine()
		end
	end

	-- A card's look as the picture draws it: what's tried out swapped in.
	local bagLook
	local function LookOf(id)
		if id == "sleepBag" then
			bagLook = bagLook or ns.CardLookWith("sleepBag", { Place = "top", Style = "title", Anim = "fade", OffsetX = 0,
				OffsetY = 0, Caps = false, Stack = false, Pulse = 0, IconShow = false })
			return bagLook
		end
		if not trial or id ~= CARD.now then return ns.CardLook(id) end
		if trial.Base then return ns.CardStyleCardLook(trial.Base, id) end
		return ns.CardLookWith(id, trial)
	end
	local function Sample(id)
		local card = ns.CardSample(id)
		card.sound = nil
		return card, not trial and card.look or LookOf(id)
	end
	local function Scale() return math.min(0.99, W / math.max(UIParent:GetWidth(), 1) * ZOOM) end
	-- A card put in the picture by draw (ns.StillCard, ns.PlayCard). Too long for it, as it wouldn't be for your screen: smaller.
	local function Fitted(draw, look, card, done)
		draw(stage, look, W, HEIGHT, Scale(), card, done)
		local wide = stage.cue.text:GetStringWidth()
		if type(wide) ~= "number" or issecretvalue and issecretvalue(wide) or wide <= W - 40 then return end
		local fit = (W - 40) / wide
		-- (In a bar its size is the bar's, whatever the scale: card.fit.)
		if stage.cue.barSide then draw(stage, look, W, HEIGHT, Scale(), setmetatable({ fit = fit }, { __index = card }), done)
		else draw(stage, look, W, HEIGHT, Scale() * fit, card, done) end
	end
	local grab
	local rounded, sceneNow = false, "forest"
	local function Still()
		local id = Viewed()
		local scene = SCENES[GroupOf(id).name] or "forest"
		if sceneNow ~= scene then
			sceneNow = scene
			ns.PreviewScene(picture.scene, scene, W / HEIGHT)
		end
		gainsWords:SetShown(id == "gains")
		if id == "gains" then
			ns.ClearCard(stage)
			gainsWords.Paint()
			gainsWords:SetAlpha(P.On() and DB().gainsCard and 1 or 0.35)
			return grab:Hide()
		end
		local card, look = Sample(id)
		look = setmetatable({ combatHoldIn = 3600, combatHoldOut = 3600, pictureBar = BAR }, { __index = look })
		Fitted(ns.StillCard, look, card)
		if not rounded then
			rounded = true
			picture.Round(stage)
		end
		stage:SetAlpha(P.On() and DB()[ns.CARD_BY_ID[id].on] and 1 or 0.35)
		local l, r, b, t = CardBounds(stage)
		grab:SetShown(l ~= nil and P.On() and (HandOver() or Home()) and true or false)
		if l then
			grab:ClearAllPoints()
			grab:SetPoint("BOTTOMLEFT", picture, "BOTTOMLEFT", math.max(l - 6, 0), math.max(b - 4, 0))
			grab:SetPoint("TOPRIGHT", picture, "BOTTOMLEFT", math.min(r + 6, W), math.min(t + 4, HEIGHT))
		end
	end
	local function Start(id)
		play.over, play.since = false, GetTime()
		gainsWords:SetShown(id == "gains")
		grab:Hide()
		stage:SetAlpha(1)
		if id == "gains" then
			ns.ClearCard(stage)
			gainsWords.Paint()
			gainsWords:SetAlpha(1)
			return
		end
		local mine, card, look = play, Sample(id)
		Fitted(ns.PlayCard, setmetatable({ pictureBar = BAR }, { __index = look }), card, function() mine.over = true end)
	end
	-- t: nil, the still picture; else the seconds its eye has played (true: played them all).
	function Draw(t)
		if not t then
			play = nil
			return Still()
		end
		if not play then
			play = { list = Playing(), at = 1 }
			if not play.list[1] then return true end
			Start(play.list[1])
		elseif play.over or play.list[play.at] == "gains" and GetTime() - play.since > 4 then
			play.at = play.at + 1
			if not play.list[play.at] then return true end
			Start(play.list[play.at])
		end
	end
	local function StopPlaying()
		if not picture.Playing() then return end
		ns.StopShowMe()
		picture.Stop()
	end
	-- Shown in the picture, nothing saved: a card's row pointed at, a look or a spot. moving: played.
	local function Point(id, try, moving)
		if hover == id and trial == try then return end
		hover, trial = id, try
		if moving then
			play = nil
			return picture.Play()
		end
		StopPlaying()
		Draw()
	end

	-- The words dragged to a spot: the five come up, the nearest lit.
	local spots = {}
	local mover = CreateFrame("Frame", nil, picture) -- (its loop: only while they're dragged)
	mover:Hide()
	local function Cursor()
		local x, y = GetCursorPosition()
		local scale = picture:GetEffectiveScale()
		return x / scale - (picture:GetLeft() or 0), (picture:GetTop() or 0) - y / scale
	end
	local function NearestSpot(x, y)
		if y < 34 then return "top" elseif y > HEIGHT - 34 then return "bottom" end
		if x < 266 and y > 140 then return "third" end -- (its box's, SPOTS)
		return x > 130 and x < 430 and "screen" or "banner"
	end
	ns.SetOnUpdate(mover, function()
		local x, y = Cursor()
		stage:SetPoint("TOPLEFT", x - drag.x, drag.y - y)
		local to = NearestSpot(x, y)
		drag.nowX, drag.nowY = x, y
		if to == drag.to then return end
		drag.to = to
		for id, box in pairs(spots) do
			ns.CardBox(box, id == to and { 1, 0.82, 0, 0.13 } or NONE, id == to and GOLD or { 1, 1, 1, 0.35 }, 7)
		end
	end)
	local function LetGo()
		local was = drag
		drag = nil
		mover:Hide()
		for _, box in pairs(spots) do box:Hide() end
		stage:ClearAllPoints()
		stage:SetPoint("TOPLEFT")
		stage:SetAlpha(1)
		return was
	end
	grab = CreateFrame("Button", nil, picture)
	grab:SetFrameLevel(picture:GetFrameLevel() + 26) -- (over the card, under the eye)
	grab:RegisterForDrag("LeftButton")
	grab.searchSkip = true
	grab:SetScript("OnEnter", function(self)
		if drag then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(Home() and L["Click to change this card."] or L["Drag it to another spot."], 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	grab:SetScript("OnLeave", GameTooltip_Hide)
	grab:SetScript("OnClick", function() if Home() then Go("card", Viewed()) end end)
	grab:SetScript("OnDragStart", function()
		if not HandOver() or play then return end
		GameTooltip:Hide()
		local x, y = Cursor()
		drag = { x = x, y = y }
		for _, each in ipairs(SPOTS) do
			local box, at = spots[each[1]], each[5]
			if not box then
				box = CreateFrame("Frame", nil, picture)
				box:SetFrameLevel(picture:GetFrameLevel() + 1)
				box:SetPoint("TOPLEFT", at[1], -at[2])
				box:SetSize(at[3], at[4])
				spots[each[1]] = box
			end
			box:Show()
		end
		stage:SetAlpha(0.75)
		mover:Show()
	end)
	grab:SetScript("OnDragStop", function()
		if not drag then return end
		local was = LetGo()
		P.dropped = was -- (the in-game test's)
		if was.to then PutSpot(was.to) end
		Changed()
	end)
	picture:HookScript("OnHide", function() if drag then LetGo() end end)

	-- A card's name, under the picture: back, the card, its switch ------------------------------------------------------
	local head = CreateFrame("Frame", nil, canvas)
	head:SetSize(W, HEAD - 8)
	head:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -(10 + HEIGHT + 6))
	local back = CreateFrame("Button", nil, head)
	back:SetSize(30, 26)
	back:SetPoint("LEFT")
	ns.CardBox(back, C.RAISED, C.EDGE, 7)
	Lit(back)
	Words(back, "GameFontNormal", "CENTER", 0, "<")
	kit.Tooltip(back, L["Back"])
	local function SwitchKey() return InGains() and "gainsCard" or ns.CARD_BY_ID[CARD.now].on end
	local function Turn(key, on)
		DB()[key] = on
		if key == "gainsCard" and ns.GainsSwitched then ns.GainsSwitched(on) end
	end
	local headName = Words(head, "GameFontNormalLarge", "LEFT", 42)
	headName:SetWidth(W - 110)
	headName:SetJustifyH("LEFT")
	local function NeedsOff(event) return event and event.needs and not DB()[ns.CARD_BY_ID[event.needs].on] and ns.CARD_BY_ID[event.needs] or nil end
	local function CardTip(event)
		local tip = L[TIPS[event.id]]
		if event.id == "rare" and ns.AddOnWillLoad("RareScanner") then
			tip = tip .. "\n\n" .. L["Whether a rare RareScanner finds shows this card or RareScanner's own button is set on its row " ..
				"on Addons > Conflicts."]
		end
		return tip
	end
	local headTip = CreateFrame("Frame", nil, head)
	headTip:SetPoint("TOPLEFT", 42, 0)
	headTip:SetPoint("BOTTOMRIGHT", -70, 0)
	headTip:EnableMouse(true)
	headTip:SetScript("OnEnter", function(self)
		if InGains() then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText(L[ns.CARD_BY_ID[CARD.now].name], 1, 0.82, 0)
		GameTooltip:AddLine(CardTip(ns.CARD_BY_ID[CARD.now]), 1, 1, 1, true)
		GameTooltip:Show()
	end)
	headTip:SetScript("OnLeave", GameTooltip_Hide)
	local headSwitch = CreateFrame("Button", nil, head)
	ns.MakeSwitchLook(headSwitch, 36, 18)
	headSwitch:SetPoint("RIGHT", -14, 0)
	headSwitch.searchSkip = true -- (the one on its home row is found)
	function headSwitch:Refresh() ns.PaintSwitchLook(self, DB()[SwitchKey()] and true or false) end
	headSwitch:SetScript("OnClick", function()
		if not P.On() then return end
		Turn(SwitchKey(), not DB()[SwitchKey()])
		Changed()
	end)
	kit.AddControl(headSwitch)
	head:Hide()

	local lookLine, soundLine
	function Go(view, id, more)
		if id and not ns.CARD_BY_ID[id] then view, id = "home", nil end -- (a card the other client has)
		StopPlaying()
		if ns.Gains and ns.Gains.State().moving then ns.Gains.Moving(false) end
		if id and id ~= CARD.now or view ~= "card" then
			if lookLine then lookLine.list.open = nil end
			if soundLine then soundLine.list.open = nil end
		end
		CARD.view, CARD.now = view, id or CARD.now
		hover, trial, P.moreOpen = nil, nil, more and true or false
		canvas.PinTop(picture, HEIGHT + (Home() and 0 or HEAD), 16)
		head:SetShown(not Home())
		headName:SetText(InGains() and L["Gains"] or L[ns.CARD_BY_ID[CARD.now].name])
		canvas.scroll:SetVerticalScroll(0)
		P.Layout()
		kit.Refresh()
	end
	CARD.Go = Go
	back:SetScript("OnClick", function() Go("home") end)

	-- A line held back: greyed, with why on it. test: it may be used. (One cover over it, made with it.)
	local function Held(row, test, why)
		local cover = CreateFrame("Button", nil, row)
		cover:SetAllPoints()
		cover:SetFrameLevel(row:GetFrameLevel() + 12)
		cover:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
			GameTooltip:SetText(type(why) == "function" and why() or why, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		cover:SetScript("OnLeave", GameTooltip_Hide)
		function row.fit(self)
			local ok = test() and true or false
			cover:SetShown(not ok)
			if self.switch then self.switch:SetEnabled(ok) end
			self:SetAlpha(ok and 1 or 0.45)
			return 36
		end
		return row
	end

	-- Home: the groups, one open at a time ----------------------------------------------------------------------------
	local rowEye = P.HoverEye("card_row", 18, L["Shows the real card on your screen."], function(row)
		if row.cardId == "gains" then return ns.Gains.Demo() end
		ns.CardTest(row.cardId)
	end, function() Point(nil, nil) end)
	local list = P.Card({ when = Home })
	-- The names a line has room for, then how many more: "Zone, Subzone +5".
	local function Fitting(line, names)
		local room, words = INNER - 12 - line.text:GetStringWidth() - 24 - 36, line.value
		for n = #names, 1, -1 do
			local text = table.concat(names, ", ", 1, n) .. (n < #names and " +" .. (#names - n) or "")
			words:SetText(text)
			if n == 1 or words:GetStringWidth() <= room then return text end
		end
	end
	local rows, groupLines = {}, {}
	for _, group in ipairs(Groups()) do
		local gains = group.name == "Progress"
		local function Keys()
			local keys = {}
			for i, event in ipairs(group.all) do keys[i] = event.on end
			if gains then keys[#keys + 1] = "gainsCard" end
			return keys
		end
		local function AllOn()
			for _, key in ipairs(Keys()) do if not DB()[key] then return false end end
			return true
		end
		local line
		line = list:Line(L[group.name], { opens = true, opensOff = true,
			switch = { get = AllOn, set = function(on) for _, key in ipairs(Keys()) do Turn(key, on) end end,
				tip = L["Turns every card in the group on or off."] },
			value = function()
				if list.open == line then return "" end
				local on = {}
				for _, event in ipairs(group.all) do if DB()[event.on] then on[#on + 1] = L[SHORT[event.id] or event.name] end end
				if gains and DB().gainsCard then on[#on + 1] = L["Gains"] end
				return #on > 0 and Fitting(line, on) or L["None"]
			end })
		line.switch.searchSkip, line.group = true, group
		groupLines[#groupLines + 1] = line
		line.sub.host.openSection = function()
			if not Home() then Go("home") end
			P.Open(line, true)
		end
		local function Row(id, name, key, tip, event)
			local row = line.sub:Line(name, { go = function() Go(id == "gains" and "gains" or "card", id ~= "gains" and id or nil) end,
				switch = { key = key, set = function(on) Turn(key, on) end, tip = tip } })
			row.cardId = id
			rows[id] = row
			function row.fit(self)
				local on = DB()[key] and not NeedsOff(event)
				self.text:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.52)
				return 36
			end
			row:HookScript("OnEnter", function(self)
				rowEye.On(self, "RIGHT", -84)
				Point(id, nil)
			end)
			return row
		end
		for _, event in ipairs(group.all) do Row(event.id, L[event.name], event.on, CardTip(event), event) end
		if gains then Row("gains", L["Gains"], "gainsCard", L["What you gained, in one line once you're done: items, money, skills..."]) end
	end
	function spec.opened(row)
		if not row.group then return end
		CARD.group = row.group.name
		for _, event in ipairs(row.group.all) do
			if event.id == CARD.now then return end
		end
		CARD.now = row.group.all[1].id
	end

	-- Home: one font for every card type, and what's for every card.
	local function MixedFont()
		local first
		for n, style in ipairs(ns.CARD_STYLES) do
			local value = tostring(ns.CardStyleRaw(style.id, "Font"))
			if n == 1 then first = value elseif value ~= first then return true end
		end
		return false
	end
	local every = P.Card({ when = Home, gap = 12 })
	every:Line(L["Font"], { at = true, button = P.Drop({
		get = function() return MixedFont() and "mixed" or ns.CardStyleRaw(ns.CARD_STYLES[1].id, "Font") end,
		set = function(value)
			if value == "mixed" then return end
			for _, style in ipairs(ns.CARD_STYLES) do DB()[ns.CardStyleKey("Font", style.id)] = value end
		end }, function() return Fonts("cardFont", MixedFont() and { value = "mixed", text = L["Mixed"] } or nil)() end,
		L["The words' font, for every card type."]) })
	local general = P.More({ when = Home })
	general:Line(L["Keep clear of the chat"], { switch = { key = "cardClearChat", tip = L["Moves lower third cards up so they don't cover the chat."] } })
	Held(general:Line(L["Keep clear of the camera notch"], { switch = { key = "cardNotchClear", tip = L["Moves top bar cards beside a Mac's camera notch when the game's Notch Mode lets the screen run under it. Only on a screen with a camera notch."] } }),
		function() return ns.NotchPresent and ns.NotchPresent() end, L["Only on a screen with a camera notch."])
	local function Leatrix(key)
		return function(value)
			DB()[key] = value
			if ns.RefreshLeatrixBar then ns.RefreshLeatrixBar() end
		end
	end
	-- (Retail's Leatrix Plus has no flight bar.)
	local function HasLeatrix() return not ns.isRetail and ns.AddonUp("Leatrix_Plus") end
	Held(general:Line(L["Use Leatrix Plus flight times"], { switch = { key = "cardDepartureLeatrix", set = Leatrix("cardDepartureLeatrix"), tip = L["On a route you haven't flown, the Flight departure card and its line use the time on Leatrix Plus's flight bar. Needs Show flight times turned on in Leatrix Plus."] } }),
		HasLeatrix, L["Only with Leatrix Plus, on WoW Forever."])
	Held(general:Line(L["Hide Leatrix Plus's flight bar"], { switch = { key = "cardDepartureLeatrixHide", set = Leatrix("cardDepartureLeatrixHide"),
		tip = L["Keeps its flight bar out of sight. Its flight times are still used."] } }),
		function() return HasLeatrix() and DB().cardDepartureLeatrix end, L["Only with Leatrix Plus's flight times in use."])

	-- A card: its look --------------------------------------------------------------------------------------------------
	-- A row for a look setting: its name gold while the card has its own, a right-click on it puts that back.
	local owned = {}
	local function Owned(row, fields, tip)
		local name = CreateFrame("Button", nil, row)
		name:SetPoint("TOPLEFT")
		name:SetSize(AT - 8, 36)
		name:SetFrameLevel(row:GetFrameLevel() + 3)
		name:RegisterForClicks("RightButtonUp")
		name.searchSkip = true
		name:SetScript("OnClick", function()
			if not (P.On() and IsOwn(fields)) then return end
			GameTooltip:Hide()
			Clear(fields)
			Changed()
		end)
		name:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(row.label, 1, 0.82, 0)
			if tip then GameTooltip:AddLine(tip, 1, 1, 1, true) end
			if IsOwn(fields) then GameTooltip:AddLine(L["This card's own. Right-click to reset it."], 0.7, 0.7, 0.7, true) end
			GameTooltip:Show()
		end)
		name:SetScript("OnLeave", GameTooltip_Hide)
		row.ownName, row.ownFields = name, fields
		owned[#owned + 1] = row
		return row
	end
	local function Slide(box, label, field, how)
		how.get, how.set = function() return Raw(field) end, function(value) Put(field, value) end
		how.label = label
		local row = box:Line(label, { when = how.when, slider = how })
		row.slider.noSettingId = true -- (the open card's: no one setting for /cine find, which opens a card's by its own id)
		return Owned(row, { field }, how.tip)
	end
	local function Tick(box, label, field, tip, when)
		return Owned(box:Line(label, { when = when, switch = { tip = tip, get = function() return Raw(field) == true end,
			set = function(value) Put(field, value) end } }), { field }, tip)
	end
	-- (moving: pointing at one plays it.)
	local function Pick(box, label, field, choices, tip, when, moving)
		local row = box:Line(label, { when = when, picks = { choices = choices, tip = tip, get = function() return Raw(field) end,
			set = function(value) Put(field, value) end } })
		for _, button in ipairs(row.picks.buttons) do
			button:HookScript("OnEnter", function(self) if P.On() then Point(nil, { [field] = self.value }, moving) end end)
			button:HookScript("OnLeave", function()
				Point(nil, nil)
				StopPlaying()
			end)
		end
		return Owned(row, { field }, tip)
	end
	local function Drop(box, label, field, choices, tip, when)
		return Owned(box:Line(label, { at = true, when = when, button = P.Drop({ get = function() return Raw(field) end,
			set = function(value) Put(field, value) end }, choices, tip) }), { field }, tip)
	end
	local function Dot(parent, size, r, g, b, layer)
		local disc = parent:CreateTexture(nil, layer or "ARTWORK")
		disc:SetTexture(ns.HELP_DISC)
		disc:SetSize(size, size)
		disc:SetPoint("CENTER")
		disc:SetVertexColor(r, g, b)
		if disc.SetSnapToPixelGrid then disc:SetSnapToPixelGrid(false) end
		if disc.SetTexelSnappingBias then disc:SetTexelSnappingBias(0) end
		return disc
	end
	-- One round button in the color it has now; a click opens the game's colors. fields: its three settings.
	local function ColorDot(row, x, fields, tip)
		local button = CreateFrame("Button", nil, row)
		button:SetSize(24, 24)
		button:SetPoint("LEFT", row, "LEFT", x, 0)
		button:SetFrameLevel(row:GetFrameLevel() + 2)
		button.searchSkip = true
		button.ring = Dot(button, 24, 0.5, 0.5, 0.52, "BACKGROUND")
		Dot(button, 20, 0.1, 0.1, 0.11, "BORDER")
		local color = Dot(button, 16, 1, 1, 1)
		function button:Refresh() color:SetVertexColor(Raw(fields[1]) or 1, Raw(fields[2]) or 1, Raw(fields[3]) or 1) end
		button:SetScript("OnClick", function()
			if not P.On() then return end
			local id = CARD.now
			kit.OpenColorPicker(Raw(fields[1]) or 1, Raw(fields[2]) or 1, Raw(fields[3]) or 1, function(r, g, b)
				if CARD.now ~= id then return end -- (another card open since)
				Put(fields[1], r)
				Put(fields[2], g)
				Put(fields[3], b)
				Changed()
			end)
		end)
		kit.Tooltip(button, tip)
		kit.AddControl(button)
		button.Wanted = function() return true end
		return button
	end

	local look = P.Card({ when = function() return InCard() and Looks() end })
	-- Look: the card types, each a small screen, opening under the line.
	local function BaseName()
		local style = ns.CARD_STYLE_BY_ID[ns.CardBase(CARD.now)]
		return style and L[style.name] or ""
	end
	lookLine = look:Line(L["Look"], { when = Card, opens = true, value = function()
		local event = ns.CARD_BY_ID[CARD.now]
		if DB()["cardBase_" .. CARD.now] == "follow" and event.parent then
			return L["Same as %s"]:format(L[ns.CARD_BY_ID[event.parent].name]) .. " " .. ns.DOT .. " " .. BaseName()
		end
		return BaseName()
	end })
	local tiles = lookLine.sub:Part(CreateFrame("Frame", nil, lookLine.sub.host))
	local TILE_W, TILE_H, COLUMNS = 102, 72, 5
	tiles.made = {}
	local function Tile(value)
		local tile = tiles.made[value]
		if tile then return tile end
		tile = CreateFrame("Button", nil, tiles)
		tile:SetSize(TILE_W, TILE_H)
		tile.value = value
		tile.searchSkip = true
		local screen = CreateFrame("Frame", nil, tile)
		screen:SetSize(92, 46)
		screen:SetPoint("TOP", 0, -5)
		ns.CardBox(screen, { 0.15, 0.19, 0.23, 1 }, NONE, 5)
		for _, side in ipairs({ "TOP", "BOTTOM" }) do
			local bar = screen:CreateTexture(nil, "BORDER")
			bar:SetColorTexture(0, 0, 0, 1)
			bar:SetHeight(9)
			bar:SetPoint(side .. "LEFT", 1, 0)
			bar:SetPoint(side .. "RIGHT", -1, 0)
		end
		local band = screen:CreateTexture(nil, "BORDER")
		band:SetColorTexture(0, 0, 0, 0.65)
		band:SetHeight(18)
		band:SetPoint("LEFT", 1, 0)
		band:SetPoint("RIGHT", -1, 0)
		local word = screen:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		word.searchSkip = true
		local file = word:GetFont()
		local name = Words(tile, "GameFontHighlightSmall", "BOTTOM", 0)
		name:SetPoint("BOTTOM", 0, 4)
		name:SetWidth(TILE_W)
		local changed = tile:CreateTexture(nil, "OVERLAY")
		changed:SetTexture(ns.HELP_DISC)
		changed:SetSize(7, 7)
		changed:SetPoint("TOPRIGHT", -8, -8)
		changed:SetVertexColor(1, 0.82, 0)
		function tile.Style() return value == "follow" and ns.CardBase(ns.CARD_BY_ID[CARD.now].parent) or value end
		function tile.Paint()
			local style = tile.Style()
			local how = ns.CardStyleLook(style)
			local spot = P.SpotOf(style)
			local r, g, b = tonumber(how.combatInR) or 1, tonumber(how.combatInG) or 1, tonumber(how.combatInB) or 1
			-- (A touch lighter: Death's dark red reads on the dark tile.)
			word:SetTextColor(r * 0.75 + 0.25, g * 0.75 + 0.25, b * 0.75 + 0.25)
			local bar = spot == "top" or spot == "bottom"
			word:SetFont(file, bar and 8 or spot == "third" and 9 or spot == "banner" and 13 or math.min(18, 8 + (tonumber(how.combatSize) or 36) / 8), "")
			word:SetText(how.combatCaps == true and L["Zone"]:upper() or L["Zone"])
			word:ClearAllPoints()
			if bar then
				local side, align = spot == "top" and "TOP" or "BOTTOM", how.combatAlign
				local edge = align == "left" and "LEFT" or align == "right" and "RIGHT" or ""
				word:SetPoint(edge ~= "" and edge or "CENTER", screen, side .. edge, edge == "LEFT" and 5 or edge == "RIGHT" and -5 or 0, side == "TOP" and -4.5 or 4.5)
			elseif spot == "third" then
				word:SetPoint("BOTTOMLEFT", screen, "BOTTOMLEFT", 8, 13)
			else
				word:SetPoint("CENTER")
			end
			band:SetShown(spot == "banner")
			local picked = DB()["cardBase_" .. CARD.now] == value
			ns.CardBox(tile, picked and { 0.24, 0.2, 0.06 } or NONE, picked and GOLD or NONE, 8)
			name:SetTextColor(picked and 1 or 0.8, picked and 0.82 or 0.8, picked and 0 or 0.8)
			name:SetText(value == "follow" and L["Same as %s"]:format(L[ns.CARD_BY_ID[ns.CARD_BY_ID[CARD.now].parent].name])
				or L[ns.CARD_STYLE_BY_ID[value].name])
			changed:SetShown(value ~= "follow" and TypeChanged(value))
		end
		Lit(tile)
		tile:SetScript("OnEnter", function(self) if P.On() then Point(nil, { Base = self.Style() }) end end)
		tile:SetScript("OnLeave", function() Point(nil, nil) end)
		tile:SetScript("OnClick", function()
			if not P.On() then return end
			DB()["cardBase_" .. CARD.now] = value
			trial = nil
			Changed()
		end)
		tiles.made[value] = tile
		return tile
	end
	local function Link(parent, onClick)
		local button = CreateFrame("Button", nil, parent)
		button:SetHeight(22)
		button.words = Words(button, "GameFontNormalSmall", "CENTER")
		button.searchSkip = true
		Lit(button)
		function button.Say(text)
			button.words:SetText(text)
			button:SetWidth(math.ceil(button.words:GetStringWidth()) + 14)
		end
		button:SetScript("OnClick", function() if P.On() then onClick() end end)
		return button
	end
	local moreLooks = Link(tiles, function()
		tiles.all = true
		P.Layout()
	end)
	moreLooks:SetPoint("BOTTOMLEFT", 8, 6)
	moreLooks.Say(L["More looks"])
	local resetType = Link(tiles, function()
		ResetType(ns.CardBase(CARD.now))
		Changed()
	end)
	resetType:SetPoint("BOTTOMRIGHT", -10, 6)
	kit.Tooltip(resetType, L["Puts this look back to how it comes, for every card that has it."])
	local first = {}
	for _, id in ipairs(FIRST) do first[id] = true end
	function tiles.fit()
		if look.open ~= lookLine then return 1 end
		local now, order = DB()["cardBase_" .. CARD.now], {}
		if ns.CARD_BY_ID[CARD.now].parent then order[1] = "follow" end
		for _, id in ipairs(FIRST) do order[#order + 1] = id end
		local all = tiles.all or now ~= "follow" and not first[now]
		if all then
			for _, style in ipairs(ns.CARD_STYLES) do if not first[style.id] then order[#order + 1] = style.id end end
		end
		for _, tile in pairs(tiles.made) do tile:Hide() end
		for i, value in ipairs(order) do
			local tile = Tile(value)
			tile:ClearAllPoints()
			tile:SetPoint("TOPLEFT", 10 + (i - 1) % COLUMNS * (TILE_W + 5), -4 - math.floor((i - 1) / COLUMNS) * (TILE_H + 4))
			tile.Paint()
			tile:Show()
		end
		local style = ns.CardBase(CARD.now)
		local mine = TypeChanged(style)
		moreLooks:SetShown(not all)
		resetType:SetShown(mine)
		if mine then resetType.Say(L["Reset %s"]:format(L[ns.CARD_STYLE_BY_ID[style].name])) end
		return 4 + math.ceil(#order / COLUMNS) * (TILE_H + 4) + ((not all or mine) and 28 or 4)
	end

	-- Position: five little screens.
	local spotButtons = {}
	Owned(look:Line(L["Position"], { when = Card, at = true, button = function(row)
		local x = AT
		for _, each in ipairs(SPOTS) do
			local button = CreateFrame("Button", nil, row)
			button:SetSize(46, 26)
			button:SetPoint("LEFT", row, "LEFT", x, 0)
			button:SetFrameLevel(row:GetFrameLevel() + 2)
			button.searchSkip = true
			local mark = button:CreateTexture(nil, "ARTWORK")
			mark:SetPoint("TOPLEFT", each[4][1], -each[4][2])
			mark:SetSize(each[4][3], each[4][4])
			function button:Refresh()
				local picked = SpotNow() == each[1]
				ns.CardBox(self, { 0.15, 0.19, 0.23, 1 }, picked and GOLD or { 0.29, 0.29, 0.31, 1 }, 5)
				mark:SetColorTexture(picked and 1 or 0.72, picked and 0.82 or 0.72, picked and 0 or 0.72, 1)
			end
			button:SetScript("OnClick", function()
				if not P.On() then return end
				trial = nil
				PutSpot(each[1])
				Changed()
			end)
			kit.Tooltip(button, L[each[2]] .. "\n" .. L[each[3]])
			button:HookScript("OnEnter", function()
				if not P.On() then return end
				Point(nil, each[1] == "banner" and { Style = "banner" }
					or { Place = each[1], Style = Raw("Style") == "banner" and "title" or nil })
			end)
			button:HookScript("OnLeave", function() Point(nil, nil) end)
			kit.AddControl(button)
			spotButtons[each[1]] = button
			x = x + 52
		end
		local holder = CreateFrame("Frame", nil, row)
		holder.Wanted = function() return true end
		return holder
	end }), { "Place", "Style" }, L["Or drag the words in the picture."])

	-- Color: the cards' own six, and any other.
	local dots = {}
	Owned(look:Line(L["Color"], { at = true, button = function(row)
		local function Now(color) return Near(Raw("R"), color[1]) and Near(Raw("G"), color[2]) and Near(Raw("B"), color[3]) end
		for i, color in ipairs(SWATCHES) do
			local dot = CreateFrame("Button", nil, row)
			dot:SetSize(24, 24)
			dot:SetPoint("LEFT", row, "LEFT", AT + (i - 1) * 28, 0)
			dot:SetFrameLevel(row:GetFrameLevel() + 2)
			dot.searchSkip = true
			local ring = Dot(dot, 24, 1, 0.82, 0, "BACKGROUND")
			local gap = Dot(dot, 20, 0.1, 0.1, 0.11, "BORDER")
			Dot(dot, 16, color[1], color[2], color[3])
			function dot:Refresh()
				local on = Now(color)
				ring:SetShown(on)
				gap:SetShown(on)
			end
			dot:SetScript("OnClick", function()
				if not P.On() then return end
				trial = nil
				for k, field in ipairs({ "R", "G", "B" }) do Put(field, color[k]) end
				Changed()
			end)
			kit.Tooltip(dot, L[color[4]])
			dot:HookScript("OnEnter", function() if P.On() then Point(nil, { R = color[1], G = color[2], B = color[3] }) end end)
			dot:HookScript("OnLeave", function() Point(nil, nil) end)
			kit.AddControl(dot)
			dots[i] = dot
		end
		local any = ColorDot(row, AT + #SWATCHES * 28 + 8, { "R", "G", "B" }, L["Any color"])
		local refresh = any.Refresh
		function any:Refresh()
			refresh(self)
			local known = false
			for _, color in ipairs(SWATCHES) do known = known or Now(color) end
			self.ring:SetVertexColor(known and 0.5 or 1, known and 0.5 or 0.82, known and 0.52 or 0)
		end
		dots.any = any
		return any
	end }), { "R", "G", "B" })

	Slide(look, L["Size"], "Size", { min = 14, max = 1000, step = 1, fmt = "%d", tip = L["How tall the words are."], when = function() return not InBar() end })
	Slide(look, L["Size"], "BarScale", { min = 20, max = 100, step = 1, scale = 100, tip = L["The words' size compared to the letterbox bar."], when = InBar })
	Slide(look, L["Stays for"], "Hold", { min = 0.5, max = 12, step = 0.5, fmt = "%.1f s", when = Card,
		tip = L["How long the card stays between fading in and out. With Typewriter, this starts once it's done typing."] })

	-- A card changed: the same for its whole type, or its group, or back.
	local function HasOwn() return InCard() and Looks() and #OwnNames() > 0 end
	local also = P.Card({ when = HasOwn, bare = true }):Part(CreateFrame("Frame", nil, content))
	also:SetParent(also.list.host)
	local alsoName = Words(also, "GameFontDisableSmall", "TOPLEFT")
	alsoName:SetText(L["Also change"])
	local function AlsoButton(onClick, tip)
		local button = Link(also, function()
			onClick()
			Changed()
		end)
		ns.CardBox(button, C.RAISED, C.EDGE, 7)
		button.words:SetFontObject("GameFontHighlightSmall")
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(table.concat(OwnNames(), ", "), 1, 0.82, 0, 1, true)
			GameTooltip:AddLine(tip, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", GameTooltip_Hide)
		return button
	end
	local toType = AlsoButton(ToType, L["Gives every card with this look what you changed here. A card with its own setting keeps it."])
	local toGroup = AlsoButton(ToGroup, L["Gives every card of the group what you changed here."])
	local reset = AlsoButton(ResetCard, L["Puts this card's look back to how it comes."])
	reset.Say(L["Reset"])
	function also.fit()
		local bag = Bag()
		alsoName:SetShown(not bag)
		toType:SetShown(not bag)
		toGroup:SetShown(not bag)
		for _, button in ipairs({ toType, toGroup, reset }) do button:ClearAllPoints() end
		reset:SetPoint("TOPRIGHT", -8, -6)
		if bag then return 32 end
		local style, group = ns.CardBase(CARD.now), GroupOf(CARD.now)
		toType.Say(L["All %s cards (%d)"]:format(L[ns.CARD_STYLE_BY_ID[style].name], TypeUsers(style)))
		toGroup.Say(L["All %s cards (%d)"]:format(L[group.name], #group.cards))
		alsoName:ClearAllPoints()
		alsoName:SetPoint("TOPLEFT", 8, -11)
		local x = 8 + math.ceil(alsoName:GetStringWidth()) + 10
		toType:SetPoint("TOPLEFT", x, -6)
		-- (Too long side by side, as in some languages: one under the other.)
		local two = x + toType:GetWidth() + 6 + toGroup:GetWidth() + 10 + reset:GetWidth() + 8 > INNER
		if two then toGroup:SetPoint("TOPLEFT", x, -32) else toGroup:SetPoint("LEFT", toType, "RIGHT", 6, 0) end
		return two and 58 or 32
	end

	-- A card: its own settings, where it shows, its sound --------------------------------------------------------------
	local mine = P.Card({ when = InCard, gap = 12 })
	local options = {}
	for _, o in ipairs(ns.CARD_OPTIONS) do
		local cards = type(o[1]) == "table" and o[1] or { o[1] }
		local here, known = {}, nil
		for _, id in ipairs(cards) do
			if ns.CARD_BY_ID[id] then here[id], known = true, known or id end
		end
		if known then
			local kind, key, label, tip = o[2], o[3], L[o[4]], L[o[5]]
			local how = { at = kind ~= "switch" or nil, when = function() return here[CARD.now] and (not o.when or o.when(DB())) and true or false end }
			local choices
			if o.words then
				choices = {}
				for i, each in ipairs(ns.SOULS_WORDS[o.words]) do choices[i] = { value = each[1], text = L[each[2]]:format(L["<NAME>"]) } end
				choices[#choices + 1] = { value = "custom", text = L["Custom"], tip = L["Your own words."] }
			elseif o.choices then
				choices = {}
				for i, each in ipairs(o.choices) do
					local text = L[each[2]]
					if each.you then text = text:format(UnitName("player") or "...") end
					choices[i] = kind == "picks" and { each[1], text, each[3] and L[each[3]] } or { value = each[1], text = text, tip = each[3] and L[each[3]] }
				end
			end
			if kind == "switch" then
				how.switch = { key = key, tip = tip }
			elseif kind == "slider" then
				local fmt = o.fmt
				how.slider = { key = key, min = o.min, max = o.max, step = o.step, tip = tip,
					fmt = o.off and function(value) return value <= 0 and L["Off"] or fmt:format(value) end or fmt }
			elseif kind == "picks" then
				how.picks = { key = key, choices = choices, tip = tip }
			elseif kind == "list" then
				how.button = P.Drop(key, function() return choices end, tip)
			else
				kit.RecordKey(content, key)
				how.button = function(row)
					local default = ns.DEFAULTS[key]
					local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
					if ns.SkinEditBox then ns.SkinEditBox(box) end
					box:SetSize(220, 22)
					box:SetPoint("LEFT", row, "LEFT", AT + 8, 0)
					box:SetFrameLevel(row:GetFrameLevel() + 2)
					box:SetAutoFocus(false)
					box:SetMaxLetters(40)
					P.Rounded(box)
					kit.Tooltip(box, tip)
					box.settingKey, box.searchLabel, box.searchEdges = key, label, row.edges
					local function Shown() return default == "" and (DB()[key] or "") or ns.CardWords(key) end
					local function Save(self)
						local words = (self:GetText() or ""):match("^%s*(.-)%s*$")
						words = (default ~= "" and words == L[default]) and default or words
						if DB()[key] ~= words then
							DB()[key] = words
							P.Touched()
						end
						self:ClearFocus()
					end
					box:SetScript("OnEnterPressed", Save)
					box:SetScript("OnEditFocusLost", Save)
					box:SetScript("OnEscapePressed", function(self)
						self:SetText(Shown())
						self:ClearFocus()
					end)
					function box:Refresh() if not self:HasFocus() then self:SetText(Shown()) end end
					box.Wanted = function() return true end
					kit.AddControl(box)
					P.controls[key] = box
					return box
				end
			end
			local row = mine:Line(label, how)
			row.openSection = function() if not (InCard() and here[CARD.now]) then Go("card", known) end end
			row.openWhenHidden, row.cardId = true, known
			options[key] = row
		end
	end
	local function ShowIn(fight, opts)
		mine:Line(L["Show in"], { at = true, when = function() return (ns.CARD_BY_ID[CARD.now].fight or false) == fight end,
			button = P.RuleBox(function() return "card:" .. CARD.now end, function() return "cardAlways_" .. CARD.now end,
				function() return L[ns.CARD_BY_ID[CARD.now].name] end, opts) })
	end
	ShowIn(true, FIGHT_OPTS)
	ShowIn(false, STORY_OPTS)
	mine:Line(L["In a fight"], { when = function() return ns.CARD_BY_ID[CARD.now].inFight ~= nil end, picks = {
		get = function() return DB()["cardFight_" .. CARD.now] end, set = function(value) DB()["cardFight_" .. CARD.now] = value end,
		choices = { { "show", L["Show it now"] },
			{ "wait", L["Wait till after"], L["Waits until you've been out of the fight for 5 seconds."] },
			{ "skip", L["Skip it"], L["Not shown at all in a fight, or in the 5 seconds after one."] } },
		tip = L["What this card does if it comes while you're in a fight, or in the 5 seconds after one."] } })
	-- Sound: a card's silence is its own even where its rules are shared (the fights' three have one list).
	local SHARED = {}
	for _, id in ipairs(ROW_LISTS_FIGHT) do SHARED[id] = "fight" end
	local function SoundKey() return "tabOn:Card:" .. CARD.now .. ":sounds" end
	soundLine = mine:Line(L["Sound"], { opens = true, wide = true, when = function() return ns.CardSoundCount(CARD.now) ~= nil end,
		value = function() return ns.CardSoundWords(CARD.now) end,
		switch = { get = function() return DB()[SoundKey()] ~= false end, set = function(on) DB()[SoundKey()] = on end,
			tip = L["The card's sound. The fight cards' sound rules are one list."] } })
	soundLine.switch.searchSkip = true
	soundLine.sub:Line(L["Cue volume"], { slider = { key = "combatCueVolume", min = 0, max = 100, step = 5, scale = 100,
		tip = L["How loud the sounds are, compared to your sound effects volume. Never quieter than your Ambience volume."] } })
	local rules = soundLine.sub:Part(CreateFrame("Frame", nil, soundLine.sub.host))
	rules.made = {}
	function rules.fit()
		if mine.open ~= soundLine then return 1 end
		local which = SHARED[CARD.now] or CARD.now
		local holder = rules.made[which]
		for _, each in pairs(rules.made) do each:SetShown(each == holder) end
		if not holder then
			holder = CreateFrame("Frame", nil, rules)
			holder.recordAs = content
			holder:SetPoint("TOPLEFT", 28, -4)
			holder:SetSize(INNER - 40, 10)
			local anchor = CreateFrame("Frame", nil, holder)
			anchor:SetSize(1, 1)
			anchor:SetPoint("TOPLEFT")
			-- (Its height changed by a rule added or gone: the page laid out again.)
			local tall
			local own = setmetatable({ FitContentHeight = function()
				local now = holder.box and holder.box:GetHeight()
				if now == tall then return end
				tall = now
				P.Layout()
			end }, { __index = kit })
			rules.made[which] = holder
			local what = which == "boss" and true or which ~= "fight" and which or nil
			holder.box = ns.CombatSoundRulesSection(own, holder, kit.Stack(anchor, "label"), what, true)
		end
		holder:SetHeight(holder.box:GetHeight())
		return holder.box:GetHeight() + 14
	end

	-- A card, + More: the rest of its look ------------------------------------------------------------------------------
	local more = P.More({ when = HasMore })
	Pick(more, L["Animation"], "Anim", { { "fade", L["Fade"], L["The card fades in and out."] },
		{ "reveal", L["Reveal"], L["The words open out from their middle."] },
		{ "track", L["Tracking"], L["The letters start spread apart and close up, like a movie title."] },
		{ "type", L["Type"], L["The words appear a letter at a time, as if typed."] },
		{ "slam", L["Slam"], L["The words start big and slam down to size."] } }, nil, Card, true)
	Drop(more, L["Font"], "Font", Fonts("cardFont"), L["Words in Russian, Korean or Chinese keep the game's font, so their letters show."])
	Pick(more, L["Layout"], "Style", { { "title", L["Title"], L["Big words in the middle of the screen, the rest under them."] },
		{ "subtitle", L["Subtitle"], L["A small line low on the screen, where a movie's subtitles go."] },
		{ "chapter", L["Chapter"], L["The words over a line that draws out, as a new scene starts."] },
		{ "banner", L["Banner"], L["Big words across the middle of the screen on a dark band."] } }, nil, Card)
	Pick(more, L["Outline"], "Outline", { { -1, L["General"], ns.SharedStyleSource("cardOutline") }, { 0, L["None"] }, { 1, L["Thin"] }, { 2, L["Thick"] } },
		L["A border around the letters."])
	local function Color(box, label, fields, tip, when)
		return Owned(box:Line(label, { at = true, when = when, button = function(row) return ColorDot(row, AT, fields, tip) end }), fields, tip)
	end
	Color(more, L["Outline color"], { "OutlineR", "OutlineG", "OutlineB" }, L["Pick the outline's color."], function()
		local value = Raw("Outline")
		if value == -1 then value = ns.GeneralStyleValue("cardOutline") end
		return Card() and (tonumber(value) or 0) > 0
	end)
	Pick(more, L["Shadow"], "Shadow", { { "general", L["General"], ns.SharedStyleSource("cardShadow") }, { "game", L["The game's"] },
		{ "on", L["Shadow"], L["A dark shadow behind the letters, down and to the right."] }, { "none", L["None"] } })
	Tick(more, L["Capitals"], "Caps", L["Shows the words in capital letters."], Card)
	Tick(more, L["Word per line"], "Stack", L["Puts each word on a line of its own."], Card)
	Tick(more, L["Icon"], "IconShow", L["Shows an icon before the words."], Card)
	local browser = ns.IconBrowser(canvas, function(_, icon)
		Put("Icon", icon)
		Changed()
	end)
	Owned(more:Line(L["Icon picture"], { at = true, when = function() return Card() and Raw("IconShow") == true end, button = function(row)
		local button = CreateFrame("Button", nil, row)
		button:SetSize(24, 24)
		button:SetPoint("LEFT", row, "LEFT", AT, 0)
		button:SetFrameLevel(row:GetFrameLevel() + 2)
		button.searchSkip = true
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		function button:Refresh() icon:SetTexture(ns.CardLook(CARD.now).combatIconIn) end
		button:SetScript("OnClick", function(self)
			if P.On() then browser:Open(self, ns.CardKey("Icon", CARD.now), ns.CardLook(CARD.now).combatIconIn) end
		end)
		kit.Tooltip(button, L["Click to pick an icon."])
		kit.AddControl(button)
		button.Wanted = function() return true end
		P.iconButton = button
		return button
	end }), { "Icon" })
	local function BagAlign() return Bag() end
	local ALIGN = { { "left", L["Left"] }, { "center", L["Center"] }, { "right", L["Right"] } }
	Pick(more, L["Align"], "Align", ALIGN, nil, BagAlign)

	local function Titled(name)
		local box = P.Card({ when = function() return InMore() and Card() end, gap = 12 })
		local caption = box:Part(CreateFrame("Frame", nil, box.host))
		Words(caption, "GameFontDisableSmall", "LEFT", 12, name)
		function caption.fit() return 22 end
		return box
	end
	local small = Titled(L["Small lines"])
	Drop(small, L["Small font"], "SmallFont", Fonts("cardFont", { value = "same", text = L["Same as the words"] }),
		L["The small lines' font, over and under the words."])
	Slide(small, L["Small size"], "SmallSize", { min = 50, max = 250, step = 5, scale = 100, tip = L["Makes the small lines bigger or smaller."] })
	Pick(small, L["Small color"], "SmallColor", { { "auto", L["Automatic"], L["Picks a matching color automatically."] }, { "custom", L["Custom"] } })
	Color(small, L["Custom color"], { "SmallR", "SmallG", "SmallB" }, L["Pick the small lines' color."], function() return Raw("SmallColor") == "custom" end)
	local place = Titled(L["On the screen"])
	Slide(place, L["Edge pulse"], "Pulse", { min = 0, max = 100, step = 1, scale = 100,
		tip = L["How strongly the screen edges flash as the card shows. Set to 0 for no flash."] })
	Color(place, L["Pulse color"], { "PulseR", "PulseG", "PulseB" }, L["Pick the pulse's color."], function() return (tonumber(Raw("Pulse")) or 0) > 0 end)
	Slide(place, L["Move across"], "OffsetX", { min = -50, max = 50, step = 0.5, scale = 100, fmt = "%.1f%%", tip = L["Moves the card right. Below 0 moves it left."] })
	Slide(place, L["Move up"], "OffsetY", { min = -50, max = 50, step = 0.5, scale = 100, fmt = "%.1f%%", tip = L["Moves the card up. Below 0 moves it down."] })
	Pick(place, L["Align"], "Align", ALIGN, nil, InBar)
	Drop(place, L["With no letterbox"], "BarFallback", function()
		return { { value = "bar", text = L["Its own bar"], tip = L["A bar as tall as your letterbox's comes in for the card."] },
			{ value = "words", text = L["Same spot, no bar"], tip = L["The words show where the bar would be, without a bar."] },
			{ value = "third", text = L["Lower third"], tip = L["The card shows in the lower third."] },
			{ value = "screen", text = L["Screen center"], tip = L["The card shows in the middle of the screen."] },
			{ value = "none", text = L["Don't show"], tip = L["The card shows only while a letterbox is up."] } }
	end, L["Where the card shows while no letterbox is up."], InBar)
	-- (With no letterbox up, a bar's card moved elsewhere is sized by Size: CombatVision.lua.)
	Slide(place, L["No bar size"], "Size", { min = 14, max = 1000, step = 1, fmt = "%d", tip = L["How tall the words are with no bars up."], when = InBar })

	-- Gains -------------------------------------------------------------------------------------------------------------
	if ns.Gains then ns.Gains.page, ns.Gains.placed = canvas, P.Layout end
	kit.RecordKey(content, "gainsQuality")
	local kinds = P.Card({ when = InGains })
	for _, row in ipairs(ns.GAINS_ROWS or {}) do kinds:Line(L[row[2]], { switch = { key = row[1], tip = L[row[3]] } }) end
	kinds:Line(L["Item quality"], { at = true, when = function() return DB().gainsItems end, button = P.Drop("gainsQuality", function()
		local all = {}
		for i, each in ipairs(ns.GAINS_QUALITY) do all[i] = { value = each[1], text = L[each[2]] } end
		return all
	end, L["The lowest quality of the items it shows."]) })
	local spot = P.Card({ when = InGains, gap = 12 })
	local function Moving() return ns.Gains and ns.Gains.State().moving and true or false end
	spot:Line(L["Position"], { button = function(row)
		local move = ns.PanelButton(row)
		move:SetSize(90, 22)
		move:SetPoint("RIGHT", -12, 0)
		move:SetFrameLevel(row:GetFrameLevel() + 2)
		kit.Tooltip(move, L["Drag the card where you want it."])
		local putBack = Link(row, function()
			DB().gainsSpot = nil
			if Moving() then ns.Gains.Moving(true) end
			P.Layout()
		end)
		putBack:SetPoint("RIGHT", move, "LEFT", -6, 0)
		putBack:SetFrameLevel(row:GetFrameLevel() + 2)
		putBack.Say(L["Reset"])
		kit.Tooltip(putBack, L["Puts the card back in its starting spot."])
		move:SetScript("OnClick", function()
			if not P.On() then return end
			ns.Gains.Moving(not Moving())
			P.Layout()
		end)
		move.Wanted = function()
			move:SetText(Moving() and L["Done"] or L["Move"])
			putBack:SetShown(DB().gainsSpot ~= nil)
			return true
		end
		P.moveGains, P.resetGains = move, putBack -- (the tests')
		return move
	end })
	spot:Line(L["Keep these lines out of chat"], { switch = { key = "gainsHideChat", set = function(on) ns.GainsChat(on) end,
		tip = L["The chat lines for what the card shows aren't printed."] } })
	-- (Left as dragged once the page is shut.)
	content:HookScript("OnHide", function() if Moving() then ns.Gains.Moving(false) end end)

	-- What a search finds in a view: that view opened first.
	for _, each in ipairs({ { every }, { general, true } }) do
		each[1].frame.searchAlways = true
		each[1].frame.openSection = function() Go("home", nil, each[2]) end
	end
	list.frame.searchAlways = true
	for _, each in ipairs({ { look }, { mine }, { more, true }, { small, true }, { place, true } }) do
		each[1].frame.searchAlways = true
		each[1].frame.openSection = function() if not InCard() or each[2] and not P.moreOpen then Go("card", nil, each[2]) end end
	end
	for _, box in ipairs({ kinds, spot }) do
		box.frame.searchAlways = true
		box.frame.openSection = function() if not InGains() then Go("gains") end end
	end

	-- What a card turned off, or one whose own needs another, keeps from clicks.
	local cover = CreateFrame("Button", nil, content)
	cover:SetFrameLevel(content:GetFrameLevel() + 60)
	cover:SetPoint("TOPLEFT")
	cover:SetPoint("BOTTOMRIGHT")
	cover.depthSkip = true
	cover:Hide()
	cover:SetScript("OnEnter", function(self)
		if not self.why then return end
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
		GameTooltip:SetText(self.why, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	cover:SetScript("OnLeave", GameTooltip_Hide)
	local lookCover = CreateFrame("Button", nil, look.frame) -- (its look held by a switch over it: Enable Style's, for who had it off)
	lookCover:SetAllPoints()
	lookCover:SetFrameLevel(look.frame:GetFrameLevel() + 40)
	lookCover:Hide()
	lookCover:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
		GameTooltip:SetText(ns.HeldSwitchLine("cards"), 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	lookCover:SetScript("OnLeave", GameTooltip_Hide)
	function spec.paint(on)
		for _, line in ipairs(groupLines) do line.switch:SetShown(list.open == line) end
		if InCard() then
			for _, row in ipairs(owned) do
				if row:IsShown() then
					local own = IsOwn(row.ownFields)
					row.text:SetTextColor(1, own and 0.82 or 1, own and 0 or 1)
				end
			end
		end
		local needs = InCard() and NeedsOff(ns.CARD_BY_ID[CARD.now])
		local rest = not Home() and (not on or needs or not DB()[SwitchKey()])
		cover.why = on and needs and L["Only with %s on."]:format(L[needs.name]) or nil
		cover:SetShown(rest and true or false)
		local held = InCard() and LookHeld()
		lookCover:SetShown(held and true or false)
		more.more:SetAlpha(rest and 0.4 or 1)
		for _, box in ipairs(P.cards) do
			if box.frame:IsShown() and (rest or held and box == look) then box.frame:SetAlpha(0.4) end
		end
		head:SetAlpha(on and 1 or 0.45)
		headSwitch:Refresh()
	end

	-- A card opened on its own page: links, /cine find and the tests.
	function ns.CardEventFlash(id) Go(id == "gains" and "gains" or "card", id ~= "gains" and id or nil) end
	P.Go, P.Point, P.PutSpot, P.ToType, P.ToGroup, P.ResetCard, P.rows, P.groupLines = Go, Point, function(value) PutSpot(value) Changed() end,
		function() ToType() Changed() end, function() ToGroup() Changed() end, function() ResetCard() Changed() end, rows, groupLines
	P.look, P.mine, P.more, P.small, P.place, P.lookLine, P.soundLine, P.tiles, P.spotButtons, P.dots, P.options = look, mine, more, small, place,
		lookLine, soundLine, tiles, spotButtons, dots, options
	P.also, P.toType, P.toGroup, P.resetCard, P.resetType, P.grab, P.stage, P.cover, P.back, P.headSwitch, P.rules = also, toType, toGroup, reset,
		resetType, grab, stage, cover, back, headSwitch, rules
	function P.View() return CARD.view, CARD.now end
	function P.cardNow() return CARD.now end
	function P.SpotOfCard() return SpotNow() end
	P.SpotOf = function(style)
		local how = ns.CardStyleLook(style)
		return Spot(how.combatStyle, how.combatPlace)
	end
	P.Done("Card Vision")
	if not Home() or CARD.more then Go(CARD.view, nil, CARD.more) end
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Card Vision")
end

end) -- (ns.Module "visions")
