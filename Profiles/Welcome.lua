-- The welcome window: the first time Cinematic runs, it asks the player to
-- pick a level (Subtle, Balanced, Cinema: each a built-in profile), so they
-- start from a setup they chose. Until they pick one, Cinematic does nothing
-- and this comes back at each login (Decide later), unless they turn
-- Cinematic off from it. Picking one switches to its profile at once, behind
-- the window, so they can try each in turn; the X, Escape or Done keep it.
-- Customize has pages that change one part of it. /cine welcome and the
-- minimap button (with no profile picked) bring it back. Everything's drawn
-- flat (its own buttons, X and descriptions, no Blizzard templates or
-- tooltip), so the old and new styles don't mix.

local ADDON_NAME, ns = ...
local CreateFrame = ns.TimedFile("Profiles/Welcome.lua")
local L = ns.L

-- (A card per level, 3 to a 560 wide window; each one more, 120 wider.)
local COLS = math.max(3, #ns.WELCOME_LEVELS)
local WIDTH, PAD, GAP = 560 + (COLS - 3) * 120, 22, 14
local CARD_W = (WIDTH - 2 * PAD - (COLS - 1) * GAP) / COLS
local MASK = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RoundIcon" -- soft rounded corners

-- Colours: the window, an edge, a lit edge (hovered), gold (picked, the main
-- button) and text greys.
local BG = { 0.07, 0.07, 0.08 }
local RAISED = { 0.11, 0.11, 0.12 }
local EDGE = { 0.24, 0.24, 0.26 }
local LIT = { 0.55, 0.55, 0.58 }
local GOLD = { 1, 0.82, 0 }
local BUTTON, BUTTON_LIT = { 0.5, 0.38, 0.05 }, { 0.62, 0.48, 0.08 }
local WHITE, SOFT, DIM = { 1, 1, 1 }, { 0.78, 0.78, 0.78 }, { 0.5, 0.5, 0.52 }

-- The levels (ns.WELCOME_LEVELS), and each slot's question and
-- choices (ns.SLOT_CHOICES, ns.SlotChoices): ProfileChoices.lua.
local LEVELS = ns.WELCOME_LEVELS

-- The Customize pages: a slot's (its question and choices), or just a question.
-- (the profile of your own a change on a built-in starts: in your language here)
local OWN_PROFILE = "My setup"
local SECTIONS = {}
local VISIONS = { label = "Visions", page = "Heal Vision", question = "Which Visions do you want?",
	about = "Helpers you turn on: each one only shows up when you need it.", visions = true }
-- (The Style hub's themes, a row each: StyleThemes.lua. Not a slot: a theme is
-- its own set of settings, which no slot's choices touch.)
local THEMES = { label = "Theme", page = "Style Themes", question = "How should your UI look?",
	about = "A ready-made look for your frames, bars and fonts, in one click.", themes = true }
-- What each Vision does, in a line (the vision wheel's list: MarkerWheel.lua).
local VISION_LINES = {
	heal = "Party and raid frames show only who needs healing",
	quest = "Quest mobs keep their nameplates, with a quest mark",
	duel = "Watch duels near you: the duelists' health shows",
	roll = "Group loot rolls in a window: who picked what",
	vitals = "The screen's edges close in as your health drops",
	tele = "A portal opens around you as you hearth or teleport",
	emote = "A card shows who buffed you or emoted at you",
	damage = "Your race with the top of the meter, in dungeons and raids",
}
-- (Visions the vision wheel doesn't have, ticked here as the wheel's are:
-- their setting on or off. The profiles turn them on: ProfileChoices.lua.)
-- (A slot with no choices on this client isn't listed: Layout on retail.)
for _, slot in ipairs({ "frames", "layout", "bars", "camera", "vfx", "themes", "visions", "chat", "sound" }) do
	if slot == "visions" then
		tinsert(SECTIONS, VISIONS)
	elseif slot == "themes" then
		tinsert(SECTIONS, THEMES)
	elseif ns.SlotChoices(slot) then
		tinsert(SECTIONS, setmetatable({ slot = slot }, { __index = ns.SLOT_CHOICES[slot] }))
	end
end
ns.OnLanguage(function()
	OWN_PROFILE = L[OWN_PROFILE]
	ns.TranslateFields({ VISIONS, THEMES }, "label", "question", "about")
	for key, line in pairs(VISION_LINES) do VISION_LINES[key] = L[line] end
end)

local window, pages, status, about, demoRow
local cards = {} -- profile name -> its card
local levelOf = {} -- profile name -> its level
-- A profile's level: a built-in's own, or for one of your own the built-in it
-- started from (Customize makes "My setup": page 1 showed nothing picked,
-- the welcome audit 2026-11-22).
local function LevelFor(profile)
	if not profile then return nil end
	return levelOf[profile] or levelOf[ns.ProfileFrom and ns.ProfileFrom(profile) or ""]
end

-- (Forever keeps a FontString's text and vertex colour as one: set both.)
local function Color(s, c)
	s:SetTextColor(c[1], c[2], c[3])
	s:SetVertexColor(c[1], c[2], c[3])
end

local FLAT = { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }
-- (Its edge one whole screen pixel, and its pieces not snapped to the pixel
-- grid: snapped, an edge that thin can round to nothing where it lands
-- between two pixels, so some boxes and buttons lost a side: the cards' and
-- See it first buttons' tops, the description box's bottom.)
local FLAT_BY_SIZE = {}
local BACKDROP_PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
	"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center" }
local function NoSnap(frame)
	for _, key in ipairs(BACKDROP_PIECES) do
		local piece = frame[key]
		if piece and piece.SetSnapToPixelGrid then
			piece:SetSnapToPixelGrid(false)
			if piece.SetTexelSnappingBias then piece:SetTexelSnappingBias(0) end
		end
	end
end
local function Flat(frame, bg, edge)
	local size = 1
	if PixelUtil and PixelUtil.GetNearestPixelSize then
		size = PixelUtil.GetNearestPixelSize(1, frame:GetEffectiveScale(), 1)
	end
	local backdrop = FLAT_BY_SIZE[size]
	if not backdrop then
		backdrop = { bgFile = FLAT.bgFile, edgeFile = FLAT.edgeFile, edgeSize = size }
		FLAT_BY_SIZE[size] = backdrop
	end
	frame:SetBackdrop(backdrop)
	NoSnap(frame)
	frame.cineFlat = backdrop
	frame:SetBackdropColor(unpack(bg or RAISED))
	frame:SetBackdropBorderColor(unpack(edge or EDGE))
end

-- SD (the menu look, Skin.lua), for the Profiles settings page: a Flat frame
-- with the game's tooltip edge and background instead, the colours given for
-- the flat look standing in for the game's: gold stays gold, a lit edge is
-- white, any other a soft grey. plain: no edge (a list's row: the one shown
-- tinted gold). The welcome window itself is always flat.
local SD_EDGED = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
	insets = { left = 3, right = 3, top = 3, bottom = 3 } }
local SD_PLAIN = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background" }
local function Is(c, r, g, b) return c[1] == r and c[2] == g and c[3] == b end
local function Skinnable(frame, plain)
	local SetBg, SetEdge = frame.SetBackdropColor, frame.SetBackdropBorderColor
	local bg, edge = { frame:GetBackdropColor() }, { frame:GetBackdropBorderColor() }
	local sd, applying
	-- (Applying a backdrop, the game sets its colours white through these:
	-- not ours, so they're passed by, and ours put back after.)
	local Apply = frame.ApplyBackdrop
	if Apply then
		function frame:ApplyBackdrop(...)
			applying = true
			Apply(self, ...)
			applying = false
			self:SetBackdropColor(unpack(bg))
			self:SetBackdropBorderColor(unpack(edge))
		end
	end
	function frame:SetBackdropColor(r, g, b, a)
		if applying then return end
		bg = { r, g, b, a or 1 }
		if not sd then
			SetBg(self, r, g, b, a or 1)
		elseif Is(RAISED, r, g, b) then
			SetBg(self, unpack(plain and { GOLD[1], GOLD[2], GOLD[3], 0.18 } or { 0.1, 0.1, 0.1, 0.85 }))
		else
			SetBg(self, 0, 0, 0, plain and 0 or 0.55)
		end
	end
	function frame:SetBackdropBorderColor(r, g, b, a)
		if applying then return end
		edge = { r, g, b, a or 1 }
		if not sd then
			SetEdge(self, r, g, b, a or 1)
		elseif Is(GOLD, r, g, b) or Is(LIT, r, g, b) then
			SetEdge(self, unpack(Is(GOLD, r, g, b) and GOLD or WHITE))
		else
			SetEdge(self, 0.6, 0.6, 0.6)
		end
	end
	ns.OnMenuSkin(frame, function(self, skin)
		sd = skin ~= "HD"
		self:SetBackdrop(not sd and (self.cineFlat or FLAT) or plain and SD_PLAIN or SD_EDGED)
		if not sd then NoSnap(self) end
		self:SetBackdropColor(unpack(bg))
		self:SetBackdropBorderColor(unpack(edge))
	end)
	return frame
end

local function Text(parent, font, text, color, width)
	local s = parent:CreateFontString(nil, "OVERLAY", font)
	s:SetJustifyH("LEFT")
	s:SetJustifyV("TOP")
	if width then s:SetWidth(width) end
	s:SetText(text)
	Color(s, color or WHITE)
	return s
end

-- Labels side by side (a page's card titles, its row names), each with the
-- width it has (s.fitW) and the lines (s.fitLines, else one): where one runs
-- past them (a translation,
-- German's long words), all of them take the next smaller of the game's fonts
-- given, together, till each fits; past the last, cut as before. The same size
-- for all, so a long one doesn't sit small beside its neighbours. Font
-- objects, never SetFont, so Cyrillic and CJK keep their letters, and the text
-- set again after each (a font changed under set text shows boxes:
-- Locales.lua). Cost: once per label as the window's built.
local function Wide(s)
	return s.GetUnboundedStringWidth and s:GetUnboundedStringWidth() or s:GetStringWidth()
end
-- (Two lines: the whole a little under twice the width, as words wrap whole,
-- and its longest word within one line.)
local function Fits(s)
	local lines = s.fitLines or 1
	if lines == 1 then return Wide(s) <= s.fitW end
	if Wide(s) > s.fitW * lines * 0.85 then return false end
	local text, fits = s:GetText(), true
	for word in text:gmatch("%S+") do
		s:SetText(word)
		if Wide(s) > s.fitW then fits = false break end
	end
	s:SetText(text)
	return fits
end
local function FitTogether(labels, ...)
	for i = 1, select("#", ...) do
		local fits = true
		for _, s in ipairs(labels) do
			if not Fits(s) then fits = false break end
		end
		if fits then return end
		for _, s in ipairs(labels) do
			local text, r, g, b = s:GetText(), s:GetTextColor()
			s:SetFontObject(select(i, ...))
			s:SetText(text)
			Color(s, { r, g, b })
		end
	end
end

local function Rounded(parent, texture)
	if not parent.CreateMaskTexture then return end
	local mask = parent:CreateMaskTexture()
	mask:SetAllPoints(texture)
	mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	texture:AddMaskTexture(mask)
end

-- A flat button: "main" gold, "box" outlined (the other buttons beside it),
-- otherwise just text that lights up.
local function FlatButton(parent, text, style, onClick)
	local main = style == "main" or style == "box"
	local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate")
	local s = Text(b, main and "GameFontHighlight" or "GameFontHighlightSmall", text,
		style == "main" and WHITE or style == "box" and SOFT or DIM)
	s:SetPoint("CENTER")
	b.text = s
	if style == "main" then
		b:SetSize(120, 30)
		Flat(b, BUTTON, BUTTON)
		b:SetScript("OnEnter", function() if b:IsEnabled() then b:SetBackdropColor(unpack(BUTTON_LIT)) end end)
		b:SetScript("OnLeave", function() if b:IsEnabled() then b:SetBackdropColor(unpack(BUTTON)) end end)
		-- (a plain box, as Settings beside it, while it can't be used: Next
		-- before a level's picked; gold once it can)
		function b:SetUsable(on)
			b:SetEnabled(on)
			Flat(b, on and BUTTON or RAISED, on and BUTTON or EDGE)
			Color(s, on and WHITE or SOFT)
		end
	elseif style == "box" then
		b:SetSize(120, 30)
		Flat(b, RAISED, EDGE)
		b:SetScript("OnEnter", function()
			if not b:IsEnabled() then return end
			b:SetBackdropBorderColor(unpack(LIT))
			Color(s, WHITE)
		end)
		b:SetScript("OnLeave", function()
			if not b:IsEnabled() then return end
			b:SetBackdropBorderColor(unpack(EDGE))
			Color(s, SOFT)
		end)
	else
		b:SetSize(s:GetStringWidth() + 6, 20)
		b:SetScript("OnEnter", function() Color(s, WHITE) end)
		b:SetScript("OnLeave", function() Color(s, DIM) end)
	end
	b:SetScript("OnClick", onClick)
	function b:SetLabel(label)
		s:SetText(label)
		if not main then b:SetWidth(s:GetStringWidth() + 6) end
	end
	return b
end

-- The same look for the Profiles settings page (Options.lua).
ns.FlatStyle = {
	Flat = Flat, Skinnable = Skinnable, Text = Text, Color = Color, Rounded = Rounded, Button = FlatButton,
	BG = BG, RAISED = RAISED, EDGE = EDGE, LIT = LIT, GOLD = GOLD, WHITE = WHITE, SOFT = SOFT, DIM = DIM,
}

-- The close X, two thin lines.
local function CloseX(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(28, 28)
	local lines = {}
	if b.CreateLine then
		for i, ends in ipairs({ { 9, 9, 19, 19 }, { 9, 19, 19, 9 } }) do
			local line = b:CreateLine(nil, "OVERLAY")
			line:SetThickness(2)
			line:SetStartPoint("BOTTOMLEFT", b, ends[1], ends[2])
			line:SetEndPoint("BOTTOMLEFT", b, ends[3], ends[4])
			line:SetColorTexture(unpack(DIM))
			lines[i] = line
		end
	else
		local s = Text(b, "GameFontHighlightLarge", "x", DIM)
		s:SetPoint("CENTER")
		b:SetScript("OnEnter", function() Color(s, WHITE) end)
		b:SetScript("OnLeave", function() Color(s, DIM) end)
	end
	if lines[1] then
		b:SetScript("OnEnter", function() for _, l in ipairs(lines) do l:SetColorTexture(unpack(WHITE)) end end)
		b:SetScript("OnLeave", function() for _, l in ipairs(lines) do l:SetColorTexture(unpack(DIM)) end end)
	end
	b:SetScript("OnClick", function() parent:Hide() end)
	return b
end

-- What the description box says: the hovered level's, else the picked one's.
local function Describe(level)
	if demoRow then demoRow:Update(level) end
	if level then
		about:SetText("|cffffd100" .. level.label .. "|r   " .. level.tip .. (level.note and ("  " .. level.note) or ""))
	else
		-- (And what it changes in the game, said before anything's picked: a
		-- player's report 2026-11-17 found settings and layouts left after
		-- removing the addon. Reset addon puts them back.)
		about:SetText(L["Pick a level to try it now. You can change it any time, here or on the Profiles page."]
			.. "\n" .. L["A level may change some game settings, like nameplates and names, which go back when you " ..
			"log out, and add an Edit Mode layout, which Reset addon on the main settings page deletes."])
	end
end

local function Active()
	return ns.ProfileChosen() and ns.db.enabled and ns.ActiveProfile()
end

-- Back to the level's words as the mouse leaves something, a moment later and
-- only if nothing else has put its own words up meanwhile: going from one
-- button to the next, the default text flashed between them (2026-11-20).
local LEAVE_WAIT = 0.15 -- seconds
local function DescribeSoon()
	local was = about and about:GetText()
	C_Timer.After(LEAVE_WAIT, function()
		if about and about:GetText() == was then Describe(LevelFor(Active())) end
	end)
end

local primary, finish, settings, off, back

-- Gold edge on the level being tried, the lines saying so, and the way out:
-- Decide later (none picked yet) or Done.
local function UpdatePicked()
	local active = Active()
	-- (Your own profile: its built-in's card, as that's where it started.)
	local from = active and not levelOf[active] and ns.ProfileFrom and ns.ProfileFrom(active)
	for name, card in pairs(cards) do
		card.active = name == active or name == from
		card:SetBackdropBorderColor(unpack(card.active and GOLD or EDGE))
	end
	if active then
		local name = levelOf[active] and levelOf[active].label or ns.ProfileLabel(active)
		status:SetText("|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t "
			.. L["Trying %s. Close this window to keep it."]:format("|cffffd100" .. name .. "|r"))
	elseif not ns.db.enabled then
		status:SetText(L["Cinematic is off. Pick a level, or Turn on, to start it again."])
	else
		status:SetText(L["Nothing runs until you pick one."])
	end
	finish:SetLabel(ns.ProfileChosen() and L["See Profile"] or L["Decide later"])
	-- (Next only once a level's picked: Customize changes a level. Not for
	-- one with noCustomize, Blank Slate: its parts are all off.)
	local level = LevelFor(active)
	if pages[1]:IsShown() then primary:SetUsable(active and not (level and level.noCustomize) and true or false) end
	Describe(LevelFor(active))
end

local function Pick(name, level)
	if InCombatLockdown() then ns.ProfileSwitchBlocked() return end -- (says so)
	-- (The first pick asks about game settings first; Continue picks it again.)
	if ns.GameSettingsAgreed and not ns.GameSettingsAgreed(function() Pick(name, level) end) then return end
	if not ns.db.enabled then ns.SetEnabled(true) end
	-- (The Shoulder Cam's card: picking it is the yes to its one-time
	-- question, the card's line saying why. Before and after the switch: the
	-- profile's settings are loaded over db.)
	-- (Written here, not only by ns.ShoulderCamAgree: with Cameras left out
	-- that's not loaded, and the yes was lost, so the game's question came
	-- after the reload anyway; the welcome audit 2026-11-22.)
	if level and level.shoulderCam then
		ns.db.shoulderCamNoticed = true
		if ns.ShoulderCamAgree then ns.ShoulderCamAgree() end
	end
	ns.SetProfile(name)
	if level and level.shoulderCam then
		ns.db.shoulderCamNoticed = true
		if ns.ShoulderCamAgree then ns.ShoulderCamAgree() end
	end
	-- (Auto-Hide UI, Blank Slate: no Visions; asks to reload. The reload
	-- brings this window back: the user, 2026-11-22. Not a pick on the
	-- Profiles page or /cine profile: only from here.)
	-- (Where the window is too: back in that spot, not the middle, the user
	-- 2026-11-22.)
	-- (Any reason in our Reload box, an Edit Mode layout's too: it came back
	-- in the middle for those, the welcome audit 2026-11-22.)
	ns.ProfilePartsPicked(name)
	if ns.ReloadBoxText and ns.ReloadBoxText() then
		local point, _, relativePoint, x, y = window:GetPoint(1)
		CinematicDB.welcomeAfterReload = { at = time(), point = point and { point, relativePoint, x, y } or nil }
	end
	-- (your switches on the tiles, kept over the level picked)
	if demoRow and demoRow.LevelPicked then demoRow:LevelPicked(level) end
	-- (the strength dragged before the first pick, kept; then the profile's on the slider)
	if demoRow and demoRow.pendingStrength then
		ns.db.tintStrength = demoRow.pendingStrength
		demoRow.pendingStrength = nil
		if ns.SaveProfile then ns.SaveProfile() end
		if ns.RefreshTint then ns.RefreshTint() end
	end
	if demoRow and demoRow.ShowStrength then demoRow.ShowStrength() end
	if ns.RestartTimers then ns.RestartTimers() end
	ns.PreviewProfile(name)
	-- (Cinema: Vitals Vision's screen edges for a moment, too. Another level
	-- ends that look at once.)
	if ns.StopVitalsFlash then ns.StopVitalsFlash() end
	if level and level.flash == "vitals" and ns.FlashVitals then ns.FlashVitals(2) end
	UpdatePicked()
end

-- A level's card: its profile's icon, the level's name and a short line.
local function Card(parent, profile, level)
	local card = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate")
	card:SetSize(CARD_W, 124)
	Flat(card)
	local icon = card:CreateTexture(nil, "ARTWORK")
	icon:SetSize(44, 44)
	icon:SetPoint("TOP", 0, -16)
	icon:SetTexture(profile.icon)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	Rounded(card, icon)
	local title = Text(card, "GameFontHighlightLarge", level.label)
	title:SetPoint("TOP", icon, "BOTTOM", 0, -8)
	-- (A longer name, in German or Russian: smaller to fit the card, not into
	-- the next one; the welcome audit 2026-11-22.)
	local room = CARD_W - 12
	local need = title.GetUnboundedStringWidth and title:GetUnboundedStringWidth() or title:GetStringWidth()
	if type(need) == "number" and need > room and title.SetTextScale then
		title:SetTextScale(math.max(0.7, room / need))
	end
	title:SetWidth(room)
	title:SetJustifyH("CENTER")
	title:SetWordWrap(false)
	local sub = Text(card, "GameFontHighlightSmall", level.line, SOFT, CARD_W - 20)
	sub:SetJustifyH("CENTER")
	sub:SetSpacing(2)
	sub:SetPoint("TOP", title, "BOTTOM", 0, -4)
	-- (how tall the card needs to be for its line, with room under it)
	card.need = 16 + 44 + 8 + title:GetStringHeight() + 4 + sub:GetStringHeight() + 14
	card:SetScript("OnEnter", function(self)
		if not self.active then self:SetBackdropBorderColor(unpack(LIT)) end
		Describe(level)
	end)
	card:SetScript("OnLeave", function(self)
		if not self.active then self:SetBackdropBorderColor(unpack(EDGE)) end
		-- (The feature tags go back to the picked level at once: from a card
		-- straight onto a feature, that feature's words put theirs up first,
		-- so DescribeSoon left the hovered level's tags on, 2026-11-20.)
		if demoRow then demoRow:Update(LevelFor(Active())) end
		DescribeSoon()
	end)
	card:SetScript("OnClick", function() Pick(profile.name, level) end)
	return card
end

-- See it first: a row of demos under the level cards, each a few seconds
-- of one look (ShowMe.lua), Stop while it runs. Under each, when the
-- level hovered (else the one picked) shows it (In CineMode, 4 scenes, Off:
-- ns.ShowMeWhen), and hovered, that in words in the description box. A Vision's test plays with
-- its switch off too: trying it is the point. Its last slot, See all, opens
-- the shelf in place (docs/design/welcome-shelf.md): every feature with
-- something to play, by the settings hub it's in.
local DEMO_ROW = {
	-- (each its settings page's icon, or its Vision's; tip: the description
	-- box's words while it's hovered; group: its hub on the shelf)
	-- (Fading UI: CineMode itself, the first thing a player expects. The HUD's
	-- icon is your faction's banner: Lesser Invisibility here, the UI going.)
	{ key = "fadeUI", label = "Fading UI", icon = "Interface\\Icons\\Spell_Magic_LesserInvisibilty", group = "ui",
		tip = "Your UI fades away between fights and comes back when you need it." },
	{ key = "bars", label = "Letterbox", icon = "Interface\\Icons\\Spell_Shadow_ShadesOfDarkness", group = "atmo",
		tip = "Black bars at the top and bottom of the screen, like in a movie." },
	{ key = "tint", label = "Tint", icon = "Interface\\Icons\\INV_Misc_Gem_Variety_02", group = "atmo",
		tip = "The world's colors shift with the time of day and the zone, with darker edges and weather to " ..
			"match." },
	{ key = "camera", label = "Camera", icon = "Interface\\Icons\\INV_Misc_Spyglass_03", group = "cam",
		tip = "The camera moves on its own at quiet moments: on flights, when you go AFK, by a campfire. " ..
			"This shows a half turn around you; move the camera yourself to stop it." },
	{ key = "vitals", label = "Vitals", icon = "Interface\\Icons\\Spell_Shadow_LifeDrain02", group = "vis",
		tip = "As your health drops, the screen's edges close in, so you feel a fight without watching " ..
			"your health bar." },
	-- (Its test turns it on for a few seconds, whatever the level: ShowMe.lua's
	-- "shoulder". Running it is the Shoulder Cam's one-time question's yes,
	-- its tip says why.)
	{ key = "shoulder", label = "Shoulder Cam", icon = "Interface\\Icons\\INV_Shoulder_02", group = "cam",
		tip = "The camera moves over your shoulder, with you to one side of the screen. This glides in, swaps " ..
			"shoulders once and glides back. It uses one of Blizzard's experimental camera settings: trying it " ..
			"agrees to that, and your own camera settings come back after." },
	-- (Emote Vision in Teleport's place, the user's pick 2026-11-20: Teleport
	-- on the shelf.)
	{ key = "emote", label = "Emote Vision", icon = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude", group = "vis",
		tip = "A card pops up when someone emotes at you or buffs you, so you can answer in one click." },
}
-- The shelf's groups, the settings hubs, each in its hub's band color
-- (Options.lua's HUBS); a group with nothing to play is left out.
-- (In the settings' order, Options.lua menu.order: Interface, Cameras,
-- Atmosphere, Visions, Style; the user 2026-11-22, order 2026-12-06.
-- Tools/offline/shelforder.lua checks they stay in step.)
local SHELF_GROUPS = {
	{ key = "ui", label = "Interface", color = { 0.35, 0.7, 0.45 }, hub = "UI Manager" },
	{ key = "cam", label = "Cameras", color = { 0.35, 0.6, 0.9 }, hub = "Camera" },
	{ key = "atmo", label = "Atmosphere", color = { 0.65, 0.45, 0.9 }, hub = "Atmosphere" },
	{ key = "vis", label = "Visions", color = { 0.85, 0.3, 0.25 }, hub = "Visions" },
	{ key = "style", label = "Style", color = { 0.85, 0.55, 0.25 }, hub = "Style" },
}
-- The shelf's tiles besides the row's: only what plays (each feature's own
-- Test, ShowMe.lua). Tips one sentence: they're translated.
local SHELF_MORE = {
	{ key = "timeTitle", label = "Time of day title", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", group = "vis",
		tip = "A title card as dusk or dawn comes in." },
	{ key = "audio", label = "Audio", icon = "Interface\\Icons\\INV_Misc_Drum_01", group = "atmo",
		tip = "Music fades in as a camera starts in CineMode, and out as your UI returns." },
	{ key = "afk", label = "AFK Cam", icon = "Interface\\Icons\\Spell_Nature_Sleep", group = "cam",
		tip = "Go AFK and the camera slowly circles you." },
	{ key = "questCam", label = "Quest Cam", icon = "Interface\\Icons\\INV_Misc_Note_01", group = "cam",
		tip = "The camera frames you and the quest giver as you talk, like in a cutscene." },
	{ key = "flight", label = "Flight Cam", icon = "Interface\\Icons\\Ability_Hunter_EagleEye", group = "cam",
		tip = "Wide, slow shots of the land as you fly a flight path." },
	{ key = "cozy", label = "Cozy Cam", icon = "Interface\\Icons\\Spell_Fire_Fire", group = "cam",
		tip = "Sit by a campfire and the camera settles in close." },
	{ key = "vista", label = "Vista Cam", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", group = "cam",
		tip = "Stare at a view and the camera pulls back to take it in." },
	{ key = "fish", label = "Fish Cam", icon = "Interface\\Icons\\Trade_Fishing", group = "cam",
		tip = "The camera moves in on your bobber while you fish." },
	{ key = "deathCam", label = "Death Cam", icon = "Interface\\Icons\\Ability_Rogue_FeignDeath", group = "cam",
		tip = "The camera pulls up and away from you when you die." },
	{ key = "walk", label = "RP Walk Cam", icon = "Interface\\Icons\\INV_Boots_01", group = "cam",
		tip = "A walking shot as you auto-walk through a town." },
	{ key = "run", label = "Auto-run Cam", icon = "Interface\\Icons\\Ability_Rogue_Sprint", group = "cam",
		tip = "A tracking shot that follows you as you auto-run." },
	{ key = "heal", label = "Heal Vision", icon = "Interface\\Icons\\Spell_Holy_FlashHeal", group = "vis",
		tip = "Party and raid frames show only who needs healing, so a healer can keep the UI hidden." },
	{ key = "damage", label = "Damage Vision", icon = "Interface\\Icons\\Ability_Warrior_Rampage", group = "vis",
		tip = "Your race with the top of the damage meter, live through a fight." },
	{ key = "recap", label = "Fight Recap", icon = "Interface\\Icons\\INV_Scroll_03", group = "vis",
		tip = "After a boss or a dungeon, a short card of who did what." },
	{ key = "deathVision", label = "Death Vision", icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", group = "vis",
		tip = "The world dims and goes cold while you're dead." },
	{ key = "roll", label = "Roll Vision", icon = "Interface\\Icons\\INV_Misc_Dice_01", group = "vis",
		tip = "Group loot rolls in a window: who picked what." },
	{ key = "tele", label = "Teleport", icon = "Interface\\Icons\\Spell_Arcane_TeleportStormWind", group = "vis",
		tip = "As you cast your Hearthstone or a teleport, a portal opens around you and the screen fades out " ..
			"as you leave." },
	{ key = "cards", label = "Card Vision", icon = "Interface\\Icons\\INV_Misc_Book_09", group = "vis",
		tip = "Title cards when you enter a new zone, level up or start a fight." },
	{ key = "plates", label = "Nameplates", icon = "Interface\\Icons\\Ability_Hunter_SniperShot", group = "ui",
		tip = "Nameplates show only when you need them: your target, a mob attacking you, a friend who needs help." },
	{ key = "bubbles", label = "Chat Bubbles", icon = "Interface\\Icons\\Ability_Warrior_BattleShout", group = "ui",
		tip = "Chat bubbles get a cleaner look, so you can still read them with your UI hidden." },
	{ key = "combatText", label = "Combat Text", icon = "Interface\\Icons\\Ability_Warrior_Riposte", group = "style",
		tip = "Damage and heal numbers in a cleaner style." },
	-- (Style's pages as tiles, each a theme on your frames for a moment
	-- (StyleDemos.lua); they were links, the user 2026-11-22.)
	{ key = "styleThemes", label = "Themes", icon = "Interface\\Icons\\INV_Misc_Gear_08", group = "style",
		tip = "One look for your whole UI: fonts, borders, colors." },
	{ key = "unitStyle", label = "Unit Frames Style", icon = "Interface\\Icons\\INV_Misc_Head_Human_01", group = "style",
		tip = "Restyles your player, target and focus frames." },
	{ key = "plateStyle", label = "Nameplate Style", icon = "Interface\\Icons\\Ability_Marksmanship", group = "style",
		tip = "Shapes, bars and cast bars for nameplates." },
	-- (the Mouseover page's own icon, a pointing hand)
	{ key = "mouseover", label = "Mouseover", icon = "Interface\\Cursor\\Point", group = "ui",
		tip = "Mouse over the spot where a faded frame sits and it comes back, along with its group." },
	-- (The whole Cooldown Manager page, not its Flash alone: "Cooldown Flash"
	-- was a bad name for a part of it, the user 2026-11-22. Its demo flashes the icons.)
	{ key = "cooldowns", label = "Cooldown Manager", icon = "Interface\\Icons\\Spell_Nature_TimeStop", group = "ui",
		tip = "Your Cooldown Manager's spells show when they matter, and flash as they come off cooldown." },
	{ key = "speech", label = "Speech", icon = "Interface\\Icons\\Ability_Warrior_RallyingCry", group = "ui",
		tip = "What's said behind you shows as a bubble, so you don't miss it." },
}
-- While one plays, the notice at the top of the screen says what it is in a
-- line (the plan's, docs/design/welcome-shelf.md; others: their tip's first
-- sentence).
local NOTICE_LINES = {
	fadeUI = "Your UI fades away between fights and comes back when you need it.",
	bars = "Black bars at the top and bottom, like in a movie.",
	tint = "The world's colors shift with the time of day, the zone and the weather.",
	afk = "Go AFK and the camera slowly circles you.",
	shoulder = "The camera sits over your shoulder, with you to one side.",
	vitals = "The screen's edges close in as your health drops.",
	emote = "A card pops up when someone emotes at you or buffs you, so you can answer in one click.",
	cards = "Title cards when you enter a new zone, level up or start a fight.",
	tele = "A portal opens as you hearth or teleport, and the screen fades out.",
}
-- The tour, in the plan's order: the highlights one after another. Emote
-- Vision's card stays up till it goes (up to 60 s): 15 here. The Shoulder Cam
-- only once you've said yes to its experimental setting: a tour mustn't say
-- it for you. (Quest and Damage Vision left out on purpose: few use them.)
local TOUR = { { key = "fadeUI" }, { key = "bars" }, { key = "tint" }, { key = "afk" }, { key = "shoulder" },
	{ key = "vitals" }, { key = "emote", seconds = 15 }, { key = "cards" }, { key = "tele" } }
local TOUR_FULL = #TOUR -- (fewer: parts left out, below; the 1½ min no longer true)
-- The features with nothing to play: a line of links under the grid, "Also
-- in Cinematic", each opening its settings page (by its English name, as
-- ns.OpenOptions takes it) over the welcome window, closing back to it. The
-- one waiting for a demo of its own (Skyriding Cam) is here till it has one.
local SHELF_LINKS = {
	{ page = "Graphics+", label = "Graphics Boost", group = "atmo",
		tip = "Raises the game's view distance and shadows in quiet moments, and lowers them for a fight." },
	{ page = "Skyriding Cam", label = "Skyriding Cam", group = "cam",
		tip = "Pulls the camera back and widens the view as you pick up speed skyriding." },
	{ page = "Camera Scripts", label = "Camera Scripts", group = "cam",
		tip = "Chains of camera moves you write and play back." },
	{ page = "My Shots", label = "My Shots", group = "cam",
		tip = "Your own saved camera shots, played from a key or a wheel." },
	{ page = "Quest Vision", label = "Quest Vision", group = "vis",
		tip = "Quest mobs keep their nameplates, with a quest mark." },
	{ page = "Duel Vision", label = "Duel Vision", group = "vis",
		tip = "In CineMode, the nameplates of players dueling near you show, every duel at once." },
	{ page = "Tooltips", label = "Tooltips", group = "ui", tip = "Which parts of a tooltip show, and where it sits." },
	{ page = "Cursor Hide", label = "Cursor Hide", group = "ui", tip = "Hides the mouse cursor when you aren't using it." },
	{ page = "Your wheels", label = "Wheels", group = "qol",
		tip = "Radial menus on a key: cameras, menus, raid markers, Visions." },
	{ page = "Keyboard Map", label = "Keyboard Map", group = "qol",
		tip = "Your keybinds drawn on a keyboard, to see what's free." },
	{ page = "Fishing", label = "Fishing", group = "qol", tip = "Fish with one key, with louder splashes." },
	{ page = "Hunter", label = "Hunter", group = "qol", tip = "Pet and ammo reminders for hunters." },
	{ page = "Druid", label = "Druid", group = "qol", tip = "Cat Form and Prowl on one key." },
}
-- Each demo by key (the notice's name and line).
local DEMO_BY_KEY = {}
for _, demo in ipairs(DEMO_ROW) do DEMO_BY_KEY[demo.key] = demo end
for _, demo in ipairs(SHELF_MORE) do DEMO_BY_KEY[demo.key] = demo end
-- (Visions, Cameras, Style, Atmosphere or Quality of Life left out, Modules.lua: none of them
-- anywhere here: their section (Visions, the Camera slot, Themes), the shelf's tiles and links of
-- their group (a group with none left goes too), the tour's stops.)
for part, group in pairs({ visions = "vis", cameras = "cam", style = "style", atmosphere = "atmo", qol = "qol" }) do
	ns.ModuleLeftOut(part, function()
		local gone = {}
		for _, list in ipairs({ DEMO_ROW, SHELF_MORE, SHELF_LINKS }) do
			for i = #list, 1, -1 do
				if list[i].group == group then
					if list[i].key then gone[list[i].key], DEMO_BY_KEY[list[i].key] = true, nil end
					table.remove(list, i)
				end
			end
		end
		for i = #TOUR, 1, -1 do
			if gone[TOUR[i].key] then table.remove(TOUR, i) end
		end
		for i = #SECTIONS, 1, -1 do
			-- (Atmosphere's Look and Sound too: with it out they did nothing,
			-- the welcome audit 2026-11-22.)
			local slot = SECTIONS[i].slot
			if (part == "visions" and SECTIONS[i] == VISIONS) or (part == "cameras" and slot == "camera")
				or (part == "style" and SECTIONS[i] == THEMES)
				or (part == "atmosphere" and (slot == "vfx" or slot == "sound")) then
				table.remove(SECTIONS, i)
			end
		end
	end)
end
-- The steps for keys (a tour), the Shoulder Cam left out until it's had its yes.
local function TourSteps(steps)
	local out = {}
	for _, step in ipairs(steps) do
		out[#out + 1] = { key = step.key, seconds = step.seconds,
			skip = step.key == "shoulder" and not (ns.db and ns.db.shoulderCamNoticed) or nil }
	end
	return out
end

-- The notice: what's playing, at the top of the screen, over the faded window
-- and the world: its name, "n of N" in a tour, its line, and Stop. Not a
-- child of UIParent: the Fading UI demo fades all of that.
local notice
local function UpdateNotice()
	-- (not "a and f()": that keeps only the first of its returns)
	local key, n, total
	if ns.ShowMeNow then key, n, total = ns.ShowMeNow() end
	local demo = key and DEMO_BY_KEY[key]
	if not (demo and window and window:IsShown()) then
		if notice then notice:Hide() end
		return
	end
	if not notice then
		notice = CreateFrame("Frame", nil, nil, BackdropTemplateMixin and "BackdropTemplate")
		notice:SetFrameStrata("FULLSCREEN_DIALOG")
		notice:SetPoint("TOP", UIParent, "TOP", 0, -60)
		Flat(notice, BG, GOLD)
		notice.title = Text(notice, "GameFontNormal", "", WHITE)
		notice.title:SetPoint("TOPLEFT", 14, -10)
		notice.line = Text(notice, "GameFontHighlightSmall", "", SOFT)
		notice.line:SetPoint("TOPLEFT", notice.title, "BOTTOMLEFT", 0, -5)
		notice.stop = FlatButton(notice, L["Stop"], "box", function() ns.StopShowMe() end)
		notice.stop:SetSize(72, 24)
		notice.stop:SetPoint("RIGHT", -12, 0)
	end
	notice:SetScale(UIParent:GetEffectiveScale())
	local name = "|cffffd100" .. L[demo.label] .. "|r"
	notice.title:SetText(n and (L["Playing %s, %d of %d"]):format(name, n, total) or (L["Playing %s"]):format(name))
	local line = NOTICE_LINES[key] and L[NOTICE_LINES[key]] or (L[demo.tip]:match("^(.-[%.!])%s") or L[demo.tip])
	notice.line:SetWidth(0)
	notice.line:SetText(line)
	local w = math.max(notice.title:GetStringWidth(), math.min(460, notice.line:GetStringWidth()))
	notice.line:SetWidth(w)
	notice:SetSize(w + 14 + 12 + 72 + 16, notice.title:GetStringHeight() + notice.line:GetStringHeight() + 25)
	notice:Show()
end

local OpenPageFromWelcome -- (below, with the window's close: a settings page over it, and back)
local DEMO_ROW_H = 74
local SHELF_H = 222   -- the shelf open: the grid scrolls inside it
local TILE_H, TILE_GAP = 38, 6
local function BuildDemoRow(page, width)
	local row = CreateFrame("Frame", nil, page, BackdropTemplateMixin and "BackdropTemplate")
	row:SetSize(width, DEMO_ROW_H)
	Flat(row, BG)
	local head = Text(row, "GameFontNormalSmall", L["Feature List: Click to preview"], GOLD)
	head:SetPoint("TOPLEFT", 12, -9)
	-- (On the right, only in a fight: why they're all grey. The header says
	-- to click, 2026-11-20: "Click one to see it for a few seconds" dropped.)
	local hint = Text(row, "GameFontHighlightSmall", "", DIM)
	hint:SetJustifyH("RIGHT")
	hint:SetPoint("TOPRIGHT", -12, -9)
	-- Watch the tour, on the right of the header: there before the shelf's
	-- open (Stop the tour while it plays; gone in a fight, the hint says why).
	-- (Parts left out: the stops left, by name, and no time; one stop or none,
	-- no tour. It promised Shoulder Cam and Vitals with only Fading UI left,
	-- the welcome audit 2026-11-22.)
	local function TourLabel()
		return #TOUR == TOUR_FULL and L["Watch the tour \194\183 1\194\189 min"] or L["Watch the tour"]
	end
	local function TourWords()
		if #TOUR == TOUR_FULL then
			return L["The highlights one after another: your UI fading, the letterbox and tint, a camera, the Shoulder Cam if " ..
				"you've said yes to it, Vitals, Emote and Card Visions, a teleport. Stop any time."]
		end
		local names = {}
		for _, stop in ipairs(TOUR) do
			local demo = DEMO_BY_KEY[stop.key]
			if demo then names[#names + 1] = L[demo.label] end
		end
		return L["The highlights one after another: %s. Stop any time."]:format(table.concat(names, ", "))
	end
	local tourButton = FlatButton(row, TourLabel(), nil, function()
		if ns.ShowMeTouring and ns.ShowMeTouring() then
			ns.StopShowMe()
		elseif ns.ShowMeTour then
			ns.ShowMeTour(TourSteps(TOUR), window)
		end
	end)
	tourButton:SetPoint("TOPRIGHT", -8, -4)
	Color(tourButton.text, GOLD)
	tourButton:SetScript("OnEnter", function(self)
		Color(self.text, WHITE)
		about:SetText("|cffffd100" .. L["Watch the tour"] .. "|r   " .. TourWords())
	end)
	tourButton:SetScript("OnLeave", function(self)
		Color(self.text, GOLD)
		DescribeSoon()
	end)
	-- (Five on the row at most, the rest under See all: seven left each tile
	-- too narrow, "Out..." for Out of fights and "Shoulder C..."; the welcome
	-- audit 2026-11-22.)
	local ROW_MAX = 5
	local list, all = {}, {}
	for _, demo in ipairs(DEMO_ROW) do
		if ns.ShowMeAvailable and ns.ShowMeAvailable(demo.key) then
			if #list < ROW_MAX then list[#list + 1] = demo end
			all[#all + 1] = demo
		end
	end
	for _, demo in ipairs(SHELF_MORE) do
		if ns.ShowMeAvailable and ns.ShowMeAvailable(demo.key) then all[#all + 1] = demo end
	end
	-- (Saved for the account: open or closed, the last group. Not a setting.)
	local saved = type(ns.db.welcomeShelf) == "table" and ns.db.welcomeShelf or {}
	ns.db.welcomeShelf = saved
	-- (your switches and their Undo: below, with the tiles)
	local mine, undo = {}, {}
	local undoFor -- (the profile the Undo is for)
	-- Under the buttons, a line of settings. On the left, Start in CineMode:
	-- the level's the tags are for (hovered, else picked), a tick to change
	-- for the one picked (a hovered card has the mouse: its own is only
	-- shown). None hovered or picked: dim and empty till one is (hidden, the
	-- strength sat alone on the right).
	local strengthH = 24
	local start = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate")
	start:SetSize(14, 14)
	start:SetPoint("BOTTOMLEFT", 12, 10)
	Flat(start, BG, EDGE)
	start.tick = start:CreateTexture(nil, "ARTWORK")
	start.tick:SetColorTexture(unpack(GOLD))
	start.tick:SetPoint("TOPLEFT", 3, -3)
	start.tick:SetPoint("BOTTOMRIGHT", -3, 3)
	start.label = Text(start, "GameFontHighlightSmall", L["Start in CineMode"], SOFT)
	start.label:SetPoint("LEFT", start, "RIGHT", 8, 0)
	-- (the words click too)
	start:SetHitRectInsets(0, -(start.label:GetStringWidth() + 8), -4, -4)
	local startFor -- (the profile it shows: nil for none)
	local function StartOn()
		if not startFor then return false end
		if startFor == Active() then return ns.db.fadeUI ~= false end
		return ns.ProfileSettings(startFor).fadeUI ~= false
	end
	local function ShowStart()
		start.tick:SetShown(StartOn())
		Color(start.label, startFor and SOFT or DIM)
	end
	start:SetScript("OnClick", function()
		-- (Nothing picked: both nil, and it wrote fadeUI with nothing to show;
		-- the welcome audit 2026-11-22.)
		if not startFor or startFor ~= Active() then return end
		ns.db.fadeUI = not StartOn()
		if ns.RestartTimers then ns.RestartTimers() end
		-- (and the Fading UI button's tag, which goes by it)
		row:Update(nil, true)
	end)
	start:SetScript("OnEnter", function(self)
		if startFor then self:SetBackdropBorderColor(unpack(LIT)) end
		about:SetText("|cffffd100" .. L["Start in CineMode"] .. "|r   " ..
			L["When on, CineMode comes in by itself between fights and fades your UI. When off, your UI stays " ..
			"as it is unless a camera brings CineMode on."] .. (startFor and "" or " " .. L["Pick a profile first."]))
	end)
	start:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(unpack(EDGE))
		DescribeSoon()
	end)
	-- On the right, with the Tint demo: the tint's strength (the
	-- profile's). Dragging it plays the Tint demo, or keeps
	-- it playing, so you see the strength you pick.
	if ns.ShowMeAvailable and ns.ShowMeAvailable("tint") and ns.db then
		local value = Text(row, "GameFontHighlightSmall", "", SOFT)
		value:SetJustifyH("LEFT")
		value:SetWidth(40)
		value:SetPoint("BOTTOMRIGHT", -12, 12)
		local slider = CreateFrame("Slider", nil, row)
		slider:SetOrientation("HORIZONTAL")
		slider:SetHeight(14)
		-- (short: a full-width line made small changes look like nothing)
		slider:SetWidth(200)
		slider:SetPoint("RIGHT", value, "LEFT", -10, 0)
		local label = Text(row, "GameFontHighlightSmall", L["Tint strength"], SOFT)
		label:SetPoint("RIGHT", slider, "LEFT", -12, 0)
		local track = slider:CreateTexture(nil, "BACKGROUND")
		track:SetColorTexture(unpack(EDGE))
		track:SetHeight(4)
		track:SetPoint("LEFT")
		track:SetPoint("RIGHT")
		local thumb = slider:CreateTexture(nil, "OVERLAY")
		thumb:SetColorTexture(unpack(GOLD))
		thumb:SetSize(8, 14)
		slider:SetThumbTexture(thumb)
		slider:SetMinMaxValues(5, 100)
		slider:SetValueStep(1)
		if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
		slider:EnableMouseWheel(true)
		local setting -- (set from the setting: not a drag, so no demo)
		local function Show()
			setting = true
			slider:SetValue(math.floor((ns.db.tintStrength or 1) * 100 + 0.5))
			setting = false
			value:SetText(("%d%%"):format(slider:GetValue()))
		end
		slider:SetScript("OnValueChanged", function(_, v)
			v = math.floor(v + 0.5)
			value:SetText(("%d%%"):format(v))
			if setting then return end
			ns.db.tintStrength = v / 100
			-- (Nothing picked yet: the first pick loads its own and the slider
			-- jumped back; kept and put on the pick, Pick. The welcome audit
			-- 2026-11-22.)
			if not ns.ProfileChosen() then row.pendingStrength = v / 100 end
			if ns.RefreshTint then ns.RefreshTint() end
			if ns.ShowMeRunning("tint") then
				ns.ShowMeKeep("tint", 3)
			elseif not ns.ShowMeBlocked("tint", true) then
				ns.ShowMe("tint", window, true)
			end
		end)
		slider:SetScript("OnMouseWheel", function(self, delta)
			self:SetValue(math.max(5, math.min(100, self:GetValue() + delta)))
		end)
		slider:SetScript("OnEnter", function()
			thumb:SetColorTexture(unpack(WHITE))
			about:SetText("|cffffd100" .. L["Tint strength"] .. "|r   " ..
				L["How strongly the tint colors the world."])
		end)
		slider:SetScript("OnLeave", function()
			thumb:SetColorTexture(unpack(GOLD))
			DescribeSoon()
		end)
		row.ShowStrength = Show
		Show()
	end
	-- In the middle of that line, once you've used a switch: how many, and
	-- Undo (back as the level has them).
	local yours = Text(row, "GameFontHighlightSmall", "", SOFT)
	local undoButton = FlatButton(row, L["Undo"], nil, function()
		if ns.ShowMeUnswitch(undo) then
			wipe(undo)
			wipe(mine)
			row:Update(nil, true)
		end
	end)
	yours:SetPoint("RIGHT", undoButton, "LEFT", -4, 0)
	undoButton:SetScript("OnEnter", function(self)
		Color(self.text, GOLD)
		about:SetText("|cffffd100" .. L["Undo"] .. "|r   " ..
			L["Puts the features you switched here back as the profile you're trying has them."])
	end)
	undoButton:SetScript("OnLeave", function(self)
		Color(self.text, DIM)
		DescribeSoon()
	end)
	local function ShowYours()
		local n = 0
		for _ in pairs(mine) do n = n + 1 end
		local on = n > 0 and next(undo) ~= nil and Active() ~= nil
		yours:SetText(on and (n == 1 and L["1 switch of yours"] or (L["%d switches of yours"]):format(n)) or "")
		yours:SetShown(on)
		undoButton:SetShown(on)
		undoButton:SetEnabled(not InCombatLockdown())
		-- (centered, the two together)
		undoButton:ClearAllPoints()
		undoButton:SetPoint("BOTTOM", row, "BOTTOM", (yours:GetStringWidth() + 4) / 2, 7)
	end
	local closedH = DEMO_ROW_H + strengthH
	row:SetHeight(closedH)
	local gap = 6
	-- (the See all button narrower: two short words, no icon)
	local moreW = 74
	-- (No wider than a few side by side: with parts left out one Fading UI
	-- tile ran across the row, the welcome audit 2026-11-22.)
	local buttonW = math.min(150, math.floor((width - 24 - moreW - gap * #list) / math.max(1, #list)))
	local buttons = {}
	local show -- (the level the tags are for: Describe's, nil for none)
	-- Your switches (the tiles'): key -> on, kept over each level picked
	-- while the window's open (the user's pick, 2026-11-20), and what they
	-- changed, for Undo (ns.ShowMeSwitch's: setting -> value before, the first
	-- kept; anew on each level picked, as that loads its own).
	local function Remember(changed)
		for id, was in pairs(changed or {}) do
			if undo[id] == nil then undo[id] = was end
		end
	end
	-- The level the switches are for: the one picked, none hovered (a hovered
	-- card's tags are only shown). Blank Slate too: turning on only the parts
	-- you want is its point.
	local function SwitchLevel()
		local active = Active()
		local level = active and LevelFor(active)
		if not level or show ~= level then return nil end
		return active
	end
	-- A tile's switch: small, at its bottom right beside when it shows, on
	-- (green, the knob right) or off, for the level picked: the feature on or
	-- off in it now (ns.ShowMeSwitch). Its own click: the tile's plays.
	-- Shown once a level's picked and its tags are up; grey in a fight.
	local SWITCH_W, SWITCH_H = 24, 12
	local SWITCH_ON = { 0.3, 0.55, 0.35 }
	local function SwitchOn(b, demo)
		local sw = CreateFrame("Button", nil, b)
		sw:SetSize(SWITCH_W, SWITCH_H)
		sw:SetPoint("BOTTOMRIGHT", -6, 5)
		sw:SetHitRectInsets(-4, -4, -4, -4)
		sw.track = sw:CreateTexture(nil, "ARTWORK")
		sw.track:SetAllPoints()
		sw.knob = sw:CreateTexture(nil, "OVERLAY")
		sw.knob:SetSize(SWITCH_H - 4, SWITCH_H - 4)
		function sw:Paint(on, usable)
			self.on = on
			-- (on: a muted green, the user's pick 2026-11-20: gold fought the gold words)
			self.track:SetColorTexture(unpack(on and SWITCH_ON or EDGE))
			self.knob:SetColorTexture(unpack(on and WHITE or SOFT))
			self.knob:ClearAllPoints()
			self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
			self:SetEnabled(usable)
			self:SetAlpha(usable and 1 or 0.4)
		end
		sw:SetScript("OnClick", function(self)
			local want = not self.on
			local changed = ns.ShowMeSwitch(demo.key, want)
			if not changed then return end
			undoFor = Active()
			Remember(changed)
			mine[demo.key] = want
			row:Update(nil, true)
			self:GetScript("OnEnter")(self)
		end)
		sw:SetScript("OnEnter", function(self)
			-- (a tile's border lit; a page link has none: its words)
			if b.SetBackdropBorderColor then b:SetBackdropBorderColor(unpack(LIT)) end
			if b.text then Color(b.text, GOLD) end
			local level = LevelFor(Active())
			local text = (self.on and L["Turn %s off"] or L["Turn %s on"]):format(L[demo.label])
			local line = (self.on and L["Takes it out of %s, the profile you're trying."]
				or L["Adds it to %s, the profile you're trying."]):format(level and level.label or "")
			-- (The Shoulder Cam's experimental setting: turning it on is the yes, as its card's.)
			if demo.key == "shoulder" and not self.on and not (ns.db and ns.db.shoulderCamNoticed) then
				line = line .. " " ..
					L["It uses one of Blizzard's experimental camera settings: turning it on agrees to that."]
			end
			about:SetText("|cffffd100" .. text .. "|r   " .. line)
		end)
		sw:SetScript("OnLeave", function()
			if b.SetBackdropBorderColor then
				b:SetBackdropBorderColor(unpack(ns.ShowMeRunning(demo.key) and GOLD or EDGE))
			end
			if b.text then Color(b.text, SOFT) end
			DescribeSoon()
		end)
		sw:Hide()
		b.switch = sw
	end
	-- One demo's button: the row's, or a tile on the shelf (the same). Its
	-- icon, rounded as the level cards' are; its name and when it shows
	-- beside it; its switch.
	local function DemoButton(parent, demo, w)
		local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate")
		b:SetSize(w, TILE_H)
		Flat(b, RAISED, EDGE)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(24, 24)
		b.icon:SetPoint("LEFT", 6, 0)
		b.icon:SetTexture(demo.icon)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		Rounded(b, b.icon)
		b.name = Text(b, "GameFontHighlightSmall", L[demo.label], SOFT, w - 38)
		b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 6, 0)
		b.name:SetWordWrap(false)
		b.tag = Text(b, "GameFontDisableSmall", "", DIM, w - 38)
		b.tag:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3)
		b.tag:SetWordWrap(false)
		b:SetScript("OnClick", function() ns.ShowMe(demo.key, window, true) end)
		if ns.ShowMeCanSwitch and ns.ShowMeCanSwitch(demo.key) then SwitchOn(b, demo) end
		b:SetScript("OnEnter", function(self)
			if self:IsEnabled() then self:SetBackdropBorderColor(unpack(LIT)) end
			-- (and when it shows in the level the tags are for)
			local when
			if show then
				local _, _, sentence = ns.ShowMeWhen(demo.key, show.profile)
				if mine[demo.key] ~= nil and SwitchLevel() then
					sentence = mine[demo.key] and L["You turned it on."] or L["You turned it off."]
				end
				when = sentence and "\n|cffffd100" .. (L["In %s"]):format(show.label) .. ":|r " .. sentence
			end
			about:SetText("|cffffd100" .. L[demo.label] .. "|r   " .. L[demo.tip] .. (when or ""))
			-- (Why it can't play, on its own: not in a fight, which the shelf
			-- and the row's hint say for all of them at once.)
			local why = not InCombatLockdown() and ns.ShowMeBlocked(demo.key, true)
			if why then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(why, 1, 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		b:SetScript("OnLeave", function(self)
			self:SetBackdropBorderColor(unpack(ns.ShowMeRunning(demo.key) and GOLD or EDGE))
			GameTooltip:Hide()
			DescribeSoon()
		end)
		b.demo = demo
		b.width = w
		buttons[#buttons + 1] = b
		return b
	end
	local rowButtons = {}
	for i, demo in ipairs(list) do
		local b = DemoButton(row, demo, buttonW)
		b:SetPoint("TOPLEFT", 12 + (i - 1) * (buttonW + gap), -26)
		rowButtons[i] = b
	end

	-- See all: the row's last slot, dashed gold (an edge of gold dashes), its
	-- count and "n more" under it; open, Fewer.
	local more = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate")
	more:SetSize(moreW, TILE_H)
	more:SetPoint("TOPLEFT", 12 + #list * (buttonW + gap), -26)
	Flat(more, BG, BG)
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local across = side == "TOP" or side == "BOTTOM"
		local steps = math.floor((across and moreW or TILE_H) / 8)
		for n = 0, steps - 1 do
			local dash = more:CreateTexture(nil, "BORDER")
			dash:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.7)
			if across then
				dash:SetSize(4, 1)
				dash:SetPoint(side .. "LEFT", n * 8 + 2, 0)
			else
				dash:SetSize(1, 4)
				dash:SetPoint("TOP" .. side, 0, -(n * 8 + 2))
			end
		end
	end
	more.name = Text(more, "GameFontHighlightSmall", "", GOLD, moreW - 8)
	more.name:SetJustifyH("CENTER")
	more.name:SetPoint("TOP", 0, -7)
	more.tag = Text(more, "GameFontDisableSmall", "", DIM, moreW - 8)
	more.tag:SetJustifyH("CENTER")
	more.tag:SetPoint("TOP", more.name, "BOTTOM", 0, -3)
	more:SetScript("OnEnter", function(self)
		self:SetBackdropColor(unpack(RAISED))
		about:SetText("|cffffd100" .. L["See all"] .. "|r   " ..
			L["Everything Cinematic can show you, by where you'll find it in the settings. Click any to see it."])
	end)
	more:SetScript("OnLeave", function(self)
		self:SetBackdropColor(unpack(BG))
		DescribeSoon()
	end)

	-- The shelf: the groups down the left (All, then each hub with something
	-- to play, in its color), a search box over the grid, the grid of tiles
	-- (a fixed height, scrolling). In a fight, one line in the search's place.
	local shelf = CreateFrame("Frame", nil, row)
	shelf:SetPoint("TOPLEFT", 12, -26 - TILE_H - 10)
	shelf:SetSize(width - 24, SHELF_H)
	shelf:Hide()
	local rule = shelf:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(unpack(EDGE))
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT")
	rule:SetPoint("TOPRIGHT")
	local NAV_W = 132
	local groups, groupButtons = {}, {}
	local count = {}
	for _, demo in ipairs(all) do count[demo.group] = (count[demo.group] or 0) + 1 end
	groups[1] = { key = "all", label = "All", color = GOLD }
	for _, group in ipairs(SHELF_GROUPS) do
		if count[group.key] then groups[#groups + 1] = group end
	end
	count.all = #all
	local groupOf = {}
	for _, group in ipairs(groups) do groupOf[group.key] = group end
	if not groupOf[saved.group or ""] then saved.group = "all" end
	local Layout -- (below: the grid for the group picked or the words searched)
	for i, group in ipairs(groups) do
		local g = CreateFrame("Button", nil, shelf, BackdropTemplateMixin and "BackdropTemplate")
		g:SetSize(NAV_W, 24)
		g:SetPoint("TOPLEFT", 0, -10 - (i - 1) * 26)
		Flat(g, BG, BG)
		local swatch = g:CreateTexture(nil, "ARTWORK")
		swatch:SetColorTexture(unpack(group.color))
		swatch:SetSize(3, 16)
		swatch:SetPoint("LEFT", 6, 0)
		g.label = Text(g, "GameFontHighlightSmall", L[group.label], SOFT)
		g.label:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
		g.n = Text(g, "GameFontDisableSmall", tostring(count[group.key]), DIM)
		g.n:SetJustifyH("RIGHT")
		g.n:SetPoint("RIGHT", -8, 0)
		g:SetScript("OnClick", function()
			saved.group = group.key
			Layout()
		end)
		g:SetScript("OnEnter", function(self) if saved.group ~= group.key then self:SetBackdropColor(unpack(RAISED)) end end)
		g:SetScript("OnLeave", function(self) if saved.group ~= group.key then self:SetBackdropColor(unpack(BG)) end end)
		g.group = group
		groupButtons[i] = g
	end
	local gridX = NAV_W + 12
	local gridW = width - 24 - gridX
	-- (The search box: flat, a grey hint inside while empty.)
	-- (Play all, on the search's right: the tour for All, the group's tiles in
	-- turn for a group, or the ones found by a search. Stop the tour meanwhile.)
	local PLAY_W = 168
	local play = FlatButton(shelf, "", "box", function() end)
	play:SetSize(PLAY_W, 22)
	play:SetPoint("TOPRIGHT", 0, -10)
	local search = CreateFrame("EditBox", nil, shelf, BackdropTemplateMixin and "BackdropTemplate")
	search:SetSize(gridW - PLAY_W - 8, 22)
	search:SetPoint("TOPLEFT", gridX, -10)
	Flat(search, RAISED, EDGE)
	search:SetFontObject("GameFontHighlightSmall")
	search:SetTextInsets(8, 8, 0, 0)
	search:SetAutoFocus(false)
	search:SetMaxLetters(40)
	local searchHint = Text(search, "GameFontDisableSmall", L["Find a feature: fishing, duel, camera..."], DIM)
	searchHint:SetPoint("LEFT", 8, 0)
	search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	search:SetScript("OnTextChanged", function(self)
		searchHint:SetShown(self:GetText() == "")
		if Layout then Layout() end
	end)
	local fightLine = Text(shelf, "GameFontHighlightSmall", L["You're in a fight. The demos come back when it ends."], GOLD)
	fightLine:SetPoint("LEFT", search, "LEFT", 8, 0)
	fightLine:Hide()
	-- The grid: tiles 3 across (2 on a narrow window), each group's under its
	-- name when more than one shows; the wheel scrolls it, a thin thumb on
	-- its right says where.
	local scroll = CreateFrame("ScrollFrame", nil, shelf)
	scroll:SetPoint("TOPLEFT", gridX, -10 - 22 - 8)
	scroll:SetSize(gridW - 8, SHELF_H - 10 - 22 - 8 - 4)
	local grid = CreateFrame("Frame", nil, scroll)
	grid:SetSize(gridW - 8, 1)
	scroll:SetScrollChild(grid)
	local bar = shelf:CreateTexture(nil, "ARTWORK")
	bar:SetColorTexture(unpack(EDGE))
	bar:SetWidth(3)
	local function ScrollTo(y)
		local most = math.max(0, grid:GetHeight() - scroll:GetHeight())
		y = math.max(0, math.min(most, y))
		scroll:SetVerticalScroll(y)
		bar:SetShown(most > 0)
		if most > 0 then
			local viewH = scroll:GetHeight()
			local h = math.max(16, viewH * viewH / grid:GetHeight())
			bar:SetHeight(h)
			bar:ClearAllPoints()
			bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 8, -(viewH - h) * (y / most))
		end
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(_, delta)
		ScrollTo(scroll:GetVerticalScroll() - delta * (TILE_H + TILE_GAP))
	end)
	local cols = gridW >= 520 and 3 or 2
	local tileW = math.floor((gridW - 8 - TILE_GAP * (cols - 1)) / cols)
	local tiles, labels = {}, {}
	for _, demo in ipairs(all) do
		local b = DemoButton(grid, demo, tileW)
		b:Hide()
		tiles[#tiles + 1] = b
	end
	for _, group in ipairs(SHELF_GROUPS) do
		local label = Text(grid, "GameFontNormalSmall", L[group.label], group.color)
		label:Hide()
		labels[group.key] = label
	end
	local empty = Text(grid, "GameFontHighlightSmall", "", DIM, gridW - 16)
	empty:SetPoint("TOPLEFT", 4, -6)
	-- Also in Cinematic: a link per page, flowed across the grid's width.
	local alsoHead = Text(grid, "GameFontNormalSmall", L["Also in Cinematic:"], GOLD)
	alsoHead:Hide()
	local links = {}
	for _, link in ipairs(SHELF_LINKS) do
		local a = CreateFrame("Button", nil, grid)
		a.text = Text(a, "GameFontHighlightSmall", L[link.label], SOFT)
		a.text:SetPoint("LEFT")
		a:SetSize(a.text:GetStringWidth() + 2, 16)
		a:SetScript("OnClick", function() if OpenPageFromWelcome then OpenPageFromWelcome(link.page) end end)
		a:SetScript("OnEnter", function(self)
			Color(self.text, GOLD)
			about:SetText("|cffffd100" .. L[link.label] .. "|r   " .. L[link.tip] .. "\n" ..
				L["Nothing to play: click to open its settings. Closing them brings you back here."])
		end)
		a:SetScript("OnLeave", function(self)
			Color(self.text, SOFT)
			DescribeSoon()
		end)
		-- (Its switch: the page's Enable, right of its name, as a tile's;
		-- shown once a level's picked, for a page that has one.)
		a.demo = { key = "page:" .. link.page, label = link.label }
		SwitchOn(a, a.demo)
		a.switch:ClearAllPoints()
		a.switch:SetPoint("LEFT", a.text, "RIGHT", 5, 0)
		a.link = link
		a:Hide()
		links[#links + 1] = a
	end
	-- (the words searched, in this language, against each tile's name and tip)
	-- Whether a demo can play here: anything that can't, for a reason that
	-- lasts (no Cooldown Manager on this level, Mouseover with nothing faded,
	-- Cinematic off), isn't shown at all: "why would anything be here and not
	-- working", the user, 2026-11-20 (their rule: what can't be used is
	-- hidden, not greyed). A fight passes: then they all grey together.
	local function Playable(demo)
		return InCombatLockdown() or not ns.ShowMeBlocked(demo.key, true)
	end
	local function Matches(demo, words)
		if words == "" then return saved.group == "all" or demo.group == saved.group end
		return (L[demo.label] .. " " .. L[demo.tip]):lower():find(words, 1, true) ~= nil
	end
	function Layout()
		local words = (search:GetText() or ""):match("^%s*(.-)%s*$"):lower()
		for _, g in ipairs(groupButtons) do
			local on = words == "" and saved.group == g.group.key
			g:SetBackdropColor(unpack(on and RAISED or BG))
			Color(g.label, on and WHITE or SOFT)
		end
		-- (The groups: each with something it can play, in order, its count;
		-- one picked that has none: All.)
		local slot = 0
		for _, g in ipairs(groupButtons) do
			local n = 0
			for _, b in ipairs(tiles) do
				if (g.group.key == "all" or b.demo.group == g.group.key) and Playable(b.demo) then n = n + 1 end
			end
			g.n:SetText(tostring(n))
			local keep = n > 0 or g.group.key == "all"
			g:SetShown(keep)
			if keep then
				g:ClearAllPoints()
				g:SetPoint("TOPLEFT", 0, -10 - slot * 26)
				slot = slot + 1
			elseif saved.group == g.group.key then
				saved.group = "all"
			end
		end
		for _, label in pairs(labels) do label:Hide() end
		local y, shown = 0, 0
		local several = words ~= "" or saved.group == "all"
		for _, group in ipairs(SHELF_GROUPS) do
			local n = 0
			for _, b in ipairs(tiles) do
				if b.demo.group == group.key and Matches(b.demo, words) and Playable(b.demo) then
					if n == 0 and several then
						local label = labels[group.key]
						label:ClearAllPoints()
						label:SetPoint("TOPLEFT", 2, -y - 2)
						label:Show()
						y = y + 18
					end
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", (n % cols) * (tileW + TILE_GAP), -y - math.floor(n / cols) * (TILE_H + TILE_GAP))
					b:Show()
					n = n + 1
				end
			end
			for _, b in ipairs(tiles) do
				if b.demo.group == group.key and not (Matches(b.demo, words) and Playable(b.demo)) then b:Hide() end
			end
			if n > 0 then
				y = y + math.ceil(n / cols) * (TILE_H + TILE_GAP) + 4
				shown = shown + n
			end
		end
		-- (the links that match, after the tiles; pages this client has)
		alsoHead:Hide()
		local x, linkCount = 0, 0
		for _, a in ipairs(links) do
			local fits = Matches(a.link, words) and (not ns.HasOptionsPage or ns.HasOptionsPage(a.link.page))
			a:SetShown(fits and true or false)
			-- (room for its switch, a level picked or not: the links don't
			-- jump about as one's picked)
			a.hasSwitch = ns.ShowMeCanSwitch and ns.ShowMeCanSwitch(a.demo.key) or false
			a:SetWidth(a.text:GetStringWidth() + 2 + (a.hasSwitch and SWITCH_W + 5 or 0))
			if fits then
				if linkCount == 0 then
					y = y + (shown > 0 and 6 or 24)
					alsoHead:ClearAllPoints()
					alsoHead:SetPoint("TOPLEFT", 2, -y)
					alsoHead:Show()
					x = alsoHead:GetStringWidth() + 10
				end
				if x + a:GetWidth() > gridW - 12 then
					x, y = 2, y + 18
				end
				a:ClearAllPoints()
				a:SetPoint("TOPLEFT", x, -y)
				x = x + a:GetWidth() + 14
				linkCount = linkCount + 1
			end
		end
		if linkCount > 0 then y = y + 22 end
		empty:SetText(shown > 0 and "" or linkCount > 0 and L["Nothing to play for that: it's a setting, below."]
			or (L["Nothing called \"%s\" plays here."]):format(search:GetText() or ""))
		grid:SetHeight(math.max(1, y))
		ScrollTo(0)
		if row.Update then row:Update(nil, true) end
	end

	-- (The notice follows every demo, the window's row shown or not.)
	if ns.ShowMeListen then ns.ShowMeListen(UpdateNotice) end
	play:SetScript("OnClick", function()
		if ns.ShowMeTouring and ns.ShowMeTouring() then
			ns.StopShowMe()
			return
		end
		local words = (search:GetText() or ""):match("^%s*(.-)%s*$")
		-- (The tour only with two stops or more: parts left out, every tile
		-- shown, "Play all"; it played Fading UI alone, profileparts run 9.)
		if words == "" and saved.group == "all" and #TOUR >= 2 then
			ns.ShowMeTour(TourSteps(TOUR), window)
			return
		end
		local steps = {}
		for _, b in ipairs(tiles) do
			if b:IsShown() then steps[#steps + 1] = { key = b.demo.key } end
		end
		ns.ShowMeTour(TourSteps(steps), window)
	end)
	play:SetScript("OnEnter", function(self)
		if self:IsEnabled() then self:SetBackdropBorderColor(unpack(LIT)) Color(self.text, WHITE) end
		about:SetText("|cffffd100" .. self.text:GetText() .. "|r   " ..
			L["Plays each in turn, a few seconds each. Stop any time."])
	end)
	play:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(unpack(EDGE))
		Color(self.text, SOFT)
		DescribeSoon()
	end)

	local function Paint(b)
		local key = b.demo.key
		local running = ns.ShowMeRunning(key)
		local blocked = not running and ns.ShowMeBlocked(key, true)
		b:SetEnabled(not blocked)
		b.name:SetText(running and L["Stop"] or L[b.demo.label])
		Color(b.name, blocked and DIM or running and GOLD or SOFT)
		b.icon:SetDesaturated(blocked and true or false)
		b.icon:SetAlpha(blocked and 0.5 or 1)
		b:SetBackdropBorderColor(unpack(running and GOLD or EDGE))
		-- (when it shows in that level: In CineMode, 4 scenes, Off...; turned
		-- on here: says so)
		local tag, has = nil, nil
		if show then tag, has = ns.ShowMeWhen(key, show.profile) end
		b.tag:SetText(tag or "")
		if tag then Color(b.tag, has and GOLD or DIM) end
		-- (The switch: for the level picked, as it is live; grey in a fight.)
		if b.switch then
			local level = SwitchLevel()
			b.switch:SetShown(level ~= nil and tag ~= nil)
			if level then b.switch:Paint(ns.ShowMeOn(key), not InCombatLockdown()) end
			b.tag:SetWidth(b.width - 38 - (b.switch:IsShown() and SWITCH_W + 6 or 0))
		end
	end
	-- The row's buttons that can play, side by side, See all after them, and
	-- its counts; again whenever what can play changes (a level picked, a
	-- demo's state), the shelf with it.
	local playableWas
	local function Recount()
		local sig, rowN, allN = {}, 0, 0
		for _, b in ipairs(tiles) do
			if Playable(b.demo) then
				allN = allN + 1
				sig[#sig + 1] = b.demo.key
			end
		end
		for _, b in ipairs(rowButtons) do
			if Playable(b.demo) then rowN = rowN + 1 end
		end
		local text = table.concat(sig, " ")
		if text == playableWas then return end
		playableWas = text
		local i = 0
		for _, b in ipairs(rowButtons) do
			local on = Playable(b.demo)
			b:SetShown(on)
			if on then
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", 12 + i * (buttonW + gap), -26)
				i = i + 1
			end
		end
		more:ClearAllPoints()
		more:SetPoint("TOPLEFT", 12 + i * (buttonW + gap), -26)
		more.counts = { allN, allN - rowN }
		if not shelf:IsShown() then
			more.name:SetText((L["See all %d"]):format(allN))
			more.tag:SetText((L["%d more"]):format(allN - rowN))
		elseif Layout then
			Layout()
		end
	end
	-- keep: the same level as last time (a demo started or ended, a fight).
	function row:Update(level, keep)
		if not keep then show = level end
		startFor = show and (show.profile or ns.DEFAULT_PROFILE) or nil
		-- (Your own profile from this level: the tick is its own, to change.)
		if show and Active() and show == LevelFor(Active()) then startFor = Active() end
		ShowStart()
		local fight = InCombatLockdown()
		hint:SetText(fight and L["In a fight: demos wait till it ends."] or "")
		fightLine:SetShown(fight)
		search:SetShown(not fight)
		-- (the tour buttons: Stop the tour while one plays; none in a fight)
		local touring = ns.ShowMeTouring and ns.ShowMeTouring()
		tourButton:SetShown(not fight and (touring or #TOUR >= 2))
		tourButton:SetLabel(touring and L["Stop the tour"] or TourLabel())
		play:SetShown(not fight)
		local words = (search:GetText() or ""):match("^%s*(.-)%s*$")
		local group = groupOf[saved.group]
		play:SetLabel(touring and L["Stop the tour"] or words ~= "" and L["Play these"]
			or (not group or group.key == "all") and (#TOUR >= 2 and L["Watch the tour"] or L["Play all"])
			or (L["Play all in %s"]):format(L[group.label]))
		UpdateNotice()
		ShowYours()
		Recount()
		for _, b in ipairs(buttons) do
			if b:IsShown() then Paint(b) end
		end
		-- (the links' switches: for the level picked, as a tile's; grey in a fight)
		local picked = SwitchLevel()
		for _, a in ipairs(links) do
			a.switch:SetShown(a:IsShown() and a.hasSwitch and picked ~= nil or false)
			if a.switch:IsShown() then a.switch:Paint(ns.ShowMeOn(a.demo.key), not fight) end
		end
	end
	-- A new level picked: your switches again, over its settings (its own
	-- card's Shoulder Cam wins over yours: picking it is asking for it). Undo
	-- then puts back this level's.
	-- (The same card again: its Undo kept, undoFor above.)
	function row:LevelPicked(level)
		if undoFor ~= Active() then wipe(undo) end
		undoFor = Active()
		if level and level.shoulderCam then mine.shoulder = nil end
		if next(mine) then
			for key, on in pairs(mine) do Remember(ns.ShowMeSwitch(key, on, true)) end
			ns.ShowMeSwitched()
		end
		row:Update(nil, true)
	end
	-- (The window closed: kept as they are, the switches done.)
	function row:ForgetSwitches()
		wipe(mine)
		wipe(undo)
	end
	-- (for Dev/ShelfTest.lua)
	row.Switches = function() return mine, undo end
	row.RowButtons = function() return rowButtons end
	row.UndoButton = undoButton
	-- Open or closed (saved): the row grows by the shelf, the window with it
	-- (row.OnHeight, the levels page's).
	local function SetOpen(open)
		local was = shelf:IsShown()
		shelf:SetShown(open)
		saved.open = open or nil
		local counts = more.counts or { #all, #all - #list }
		more.name:SetText(open and L["Fewer"] or (L["See all %d"]):format(counts[1]))
		more.tag:SetText(open and "" or (L["%d more"]):format(counts[2]))
		local h = closedH + (open and SHELF_H + 10 or 0)
		row:SetHeight(h)
		if open then
			if not search:HasFocus() then search:SetText("") end
			Layout()
		else
			search:ClearFocus()
		end
		if was ~= open and row.OnHeight then row.OnHeight(open and SHELF_H + 10 or -(SHELF_H + 10)) end
		row:Update(nil, true)
	end
	more:SetScript("OnClick", function() SetOpen(not shelf:IsShown()) end)
	row.SetShelfOpen = SetOpen
	row.ShelfTiles = function() return tiles end
	-- (for Dev/ShelfTest.lua: the tour's buttons, its keys, the notice, the links)
	row.TourButton, row.PlayButton, row.ShelfLinks = tourButton, play, links
	row.TourKeys = function()
		local keys = {}
		for _, step in ipairs(TourSteps(TOUR)) do
			if not step.skip and ns.ShowMeAvailable(step.key) and not ns.ShowMeBlocked(step.key, true) then
				keys[#keys + 1] = step.key
			end
		end
		return keys
	end
	row.Notice = function() return notice end
	SetOpen(saved.open == true)

	local function Recheck() if row:IsVisible() then row:Update(nil, true) end end
	if ns.ShowMeListen then ns.ShowMeListen(Recheck) end
	row:RegisterEvent("PLAYER_REGEN_DISABLED")
	row:RegisterEvent("PLAYER_REGEN_ENABLED")
	-- (PLAYER_REGEN_DISABLED comes before the lock: a moment on, the fight's begun)
	row:SetScript("OnEvent", function() C_Timer.After(0.1, Recheck) end)
	row:SetScript("OnShow", function()
		-- (the strength changed on the Tint page meanwhile)
		if row.ShowStrength then row.ShowStrength() end
		Recheck()
	end)
	row:SetScript("OnHide", function() if ns.StopShowMe then ns.StopShowMe() end end)
	return row
end

-- Page 1: the levels.
local function BuildLevels(page)
	local title = Text(page, "GameFontNormalHuge", L["Welcome to Cinematic"], GOLD)
	title:SetPoint("TOPLEFT")
	local sub = Text(page, "GameFontHighlight", L["Select a profile that suits you."], SOFT)
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

	local byName = {}
	for _, profile in ipairs(ns.BUILTIN_PROFILES) do byName[profile.name] = profile end
	-- (All cards as tall as the one with the longest line, in this language,
	-- so no line runs into a card's bottom edge.)
	local cardH = 124
	for i, level in ipairs(LEVELS) do
		local profile = byName[level.profile or ns.DEFAULT_PROFILE]
		if profile then
			local card = Card(page, profile, level)
			card:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", (i - 1) * (CARD_W + GAP), -18)
			cards[profile.name], levelOf[profile.name] = card, level
			cardH = math.max(cardH, math.ceil(card.need))
		end
	end
	for _, card in pairs(cards) do card:SetHeight(cardH) end

	-- See it first, then the description box, under the cards.
	local rowH = 0
	if ns.ShowMe then
		demoRow = BuildDemoRow(page, WIDTH - 2 * PAD)
		demoRow:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -18 - cardH - 12)
		rowH = demoRow:GetHeight() + 12
	end
	local box = CreateFrame("Frame", nil, page, BackdropTemplateMixin and "BackdropTemplate")
	-- (under the row: it grows as See all opens its shelf, the window with it)
	if demoRow then
		box:SetPoint("TOPLEFT", demoRow, "BOTTOMLEFT", 0, -12)
		demoRow.OnHeight = function(delta)
			page.height = page.height + delta
			if window and window.page == 1 then
				window:SetHeight(page.height)
			end
		end
	else
		box:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -18 - cardH - 12)
	end
	box:SetSize(WIDTH - 2 * PAD, 56)
	Flat(box, BG)
	about = Text(box, "GameFontHighlightSmall", "", SOFT, WIDTH - 2 * PAD - 24)
	about:SetPoint("TOPLEFT", 12, -10)
	about:SetSpacing(2)
	-- (As tall as the longest description, in this language, so none runs
	-- out of it; the window grows to match.)
	local tallest = 0
	for _, level in ipairs(LEVELS) do
		Describe(level)
		tallest = math.max(tallest, about:GetStringHeight())
	end
	Describe(nil)
	tallest = math.max(tallest, about:GetStringHeight())
	local boxH = math.max(56, math.ceil(tallest) + 20)
	box:SetHeight(boxH)

	status = Text(page, "GameFontHighlightSmall", "", SOFT)
	status:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -10)
	page.height = 380 + boxH - 56 + rowH + cardH - 124
end

-- The Customize panel: a list of parts on the left and the one shown on the
-- right, width wide. The welcome window's Customize page has it, and so does
-- the Profiles settings page (Options.lua). onChange runs when the player
-- changes something or shows another part. Its frame has :Refresh() (the
-- choices as the live settings have them now), :Next() (the part after this
-- one, false on the last), :IsLast() and :SettingsPage(). skinned: in the
-- menu look, SD too (the Profiles page; Skinnable above).
function ns.CustomizePanel(parent, width, onChange, skinned)
	-- (Rows past the panel's height scroll: the Visions page has more than fit.)
	local NAV_W, PANEL_H, FOOT_H = 140, 360, 36
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, PANEL_H)
	local rows, question, about, soon, saved, panel, scroll, list
	local options = {} -- the choices shown, as rows
	local panelW = width - NAV_W - GAP
	local shown -- (the section shown)
	local function Changed() if onChange then onChange() end end

	-- Gold edge on the choice the live settings match (none: your own mix),
	-- or on each Vision that's on, and which profile a change goes in.
	local building = true
	local function UpdateChoices()
		-- (built before the settings load, at the language, or with the
		-- window: the page's refresh as it's shown does it. Matching every
		-- choice is slow, too much on top of the build on a slower client.)
		if not ns.db or building then return end
		-- (A theme since changed: its row stays gold, and the note says it's a mix.)
		local any = shown.visions or shown.themes and not ns.StyleThemeEdited()
		for _, option in ipairs(options) do
			local vision = option.choice and option.choice.vision
			if vision then
				option.active = option:IsShown() and ns.VisionOn(vision)
			elseif option.choice.theme then
				option.active = option:IsShown() and option.choice.theme == ns.ActiveStyleTheme().key
			elseif option.choice.custom then
				-- (Custom, last: shown and gold only when no choice matches)
				option.active = not any
				option:SetShown(option.active)
			else
				-- (the first that matches: two parts can set a slot the same way)
				option.active = not any and option:IsShown() and ns.SlotPartMatches(shown.slot, option.choice.part)
				any = any or option.active
			end
			option:SetBackdropBorderColor(unpack(option.active and GOLD or EDGE))
		end
		local active = ns.ActiveProfile()
		if not shown.slot and not shown.visions and not shown.themes then
			saved:SetText("")
		elseif ns.IsBuiltinProfile(active) then
			saved:SetText(L["A change here starts a profile of your own, %s."]:format(OWN_PROFILE))
		else
			saved:SetText((any and L["Changes go in your profile %s."]
				or L["Changes go in your profile %s. This part is a mix of its own."])
				:format("|cffffd100" .. active .. "|r"))
		end
		-- (Show me: Stop while its demo runs, greyed while it can't run)
		for _, option in ipairs(options) do
			if option.demo and option:IsShown() then
				local running = ns.ShowMeRunning(option.demo)
				local blocked = not running and ns.ShowMeBlocked(option.demo, true)
				option.show:SetLabel(running and L["Stop"] or L["Show me"])
				option.show:SetEnabled(not blocked)
				Color(option.show.text, blocked and DIM or running and GOLD or SOFT)
			end
		end
	end

	-- The Edit Mode layout of Cinematic's a choice switches to (its layout
	-- module's), nil for none.
	local function MadeLayout(choice)
		for _, key in ipairs(choice.modules or {}) do
			if type(key) == "table" then key = key[ns.CLIENT] end
			local module = key and ns.GetModule(key)
			if module and ns.EDIT_MODE_LAYOUTS[module.editMode or ""] then return module.editMode end
		end
	end

	-- A choice's row: an icon, its name and a line, gold when it's the live one.
	local function Option(i)
		local option = CreateFrame("Button", nil, list, BackdropTemplateMixin and "BackdropTemplate")
		option:SetSize(panelW - 28, 40)
		Flat(option, BG)
		if skinned then Skinnable(option) end
		option.icon = option:CreateTexture(nil, "ARTWORK")
		option.icon:SetSize(28, 28)
		option.icon:SetPoint("LEFT", 8, 0)
		option.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		Rounded(option, option.icon)
		option.name = Text(option, "GameFontHighlight", "")
		option.name:SetPoint("TOPLEFT", 10, -6)
		option.name:SetWordWrap(false)
		-- (a layout Cinematic makes for you: a gold tag beside its name)
		option.tag = Text(option, "GameFontHighlightSmall", "Cinematic", GOLD)
		option.tag:SetPoint("LEFT", option.name, "RIGHT", 8, 0)
		option.line = Text(option, "GameFontHighlightSmall", "", SOFT, panelW - 28 - 60)
		option.line:SetPoint("TOPLEFT", option.name, "BOTTOMLEFT", 0, -3)
		option.line:SetWordWrap(true) -- (wrapped: the row grows to fit it)
		option.line:SetJustifyH("LEFT")
		-- (a theme's colors, at the end of its name's line)
		option.chips = {}
		for j = 1, 3 do
			local chip = option:CreateTexture(nil, "ARTWORK")
			chip:SetSize(16, 5)
			chip:SetPoint("TOPRIGHT", -10 - (3 - j) * 19, -11)
			option.chips[j] = chip
		end
		-- (and once it's in Edit Mode, Regenerate: made again from the code,
		-- Edit Mode then back on the profile's layout if this isn't it)
		option.regenerate = FlatButton(option, L["Regenerate"], "box", function()
			local name = option.layout
			if not (name and ns.RegenerateLayout(name)) then return end
			if (ns.db.editModeLayout or "") ~= name then
				ns.chardb.layoutPending = nil
				ns.ApplyProfileLayout()
			end
			Changed()
		end)
		option.regenerate:SetSize(96, 24)
		option.regenerate:SetPoint("RIGHT", -8, 0)
		if skinned then Skinnable(option.regenerate) end
		option.regenerate:HookScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L["Rebuilds this layout, undoing your Edit Mode changes to it."], 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		option.regenerate:HookScript("OnLeave", function() GameTooltip:Hide() end)
		-- (Show me: the choice tried for a few seconds, Stop while it runs;
		-- greyed, with why, while it can't run: ShowMe.lua)
		option.show = FlatButton(option, L["Show me"], "box", function()
			-- (The welcome window steps aside for a camera; the Settings
			-- window stays, as on the Cameras page's Test buttons.)
			local top
			if not skinned then
				top = holder
				while top:GetParent() and top:GetParent() ~= UIParent do top = top:GetParent() end
			end
			ns.ShowMe(option.demo, top, true)
		end)
		option.show:SetSize(84, 24)
		option.show:SetPoint("RIGHT", -8, 0)
		if skinned then Skinnable(option.show) end
		option.show:HookScript("OnEnter", function(self)
			local why = option.demo and ns.ShowMeBlocked(option.demo, true)
			if not why then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(why, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		option.show:HookScript("OnLeave", function() GameTooltip:Hide() end)
		option:SetScript("OnEnter", function(self)
			if not self.active then self:SetBackdropBorderColor(unpack(LIT)) end
		end)
		option:SetScript("OnLeave", function(self)
			if not self.active then self:SetBackdropBorderColor(unpack(EDGE)) end
		end)
		option:SetScript("OnClick", function(self)
			-- (Not in a fight: a profile switched halfway, as the cards; the
			-- welcome audit 2026-11-22.)
			if InCombatLockdown() then ns.ProfileSwitchBlocked() return end
			local vision = self.choice.vision
			if vision then
				-- (A Vision: on or off, any number of them, in a profile of your own.)
				ns.EnsureOwnProfile(OWN_PROFILE)
				ns.ToggleVision(vision, true)
				ns.SaveProfile()
				UpdateChoices()
				Changed()
				return
			end
			local theme = self.choice.theme
			if theme then
				if self.active then return end
				if not ns.db.enabled then ns.SetEnabled(true) end
				ns.EnsureOwnProfile(OWN_PROFILE)
				ns.ApplyStyleTheme(theme)
				ns.SaveProfile()
				UpdateChoices()
				Changed()
				ns.PlayThemeCard()
				return
			end
			if self.active or self.choice.custom then return end -- (already so: no profile of your own for nothing)
			if not ns.db.enabled then ns.SetEnabled(true) end
			ns.ApplyPart(shown.slot, self.choice.part, OWN_PROFILE)
			UpdateChoices()
			Changed() -- (a profile's picked now: Done, not Decide later)
		end)
		options[i] = option
		return option
	end

	local Lay -- (below: the rows laid out)
	local function Show(i, quiet)
		for j, row in ipairs(rows) do
			row.on = i == j
			row:SetBackdropColor(unpack(row.on and RAISED or BG))
			Color(row.text, row.on and WHITE or SOFT)
		end
		shown = SECTIONS[i]
		question:SetText(shown.question)
		about:SetText(shown.about or "")
		local choices = shown.slot and ns.SlotChoices(shown.slot) or {}
		if shown.visions then
			-- (each a row that's ticked on or off, its icon as the vision wheel has it)
			choices = {}
			for _, vision in ipairs(ns.VISION_LIST or {}) do
				if not vision.notWelcome then
					choices[#choices + 1] = { vision = vision, label = L[vision.label], icon = vision.icon,
						line = VISION_LINES[vision.key] }
				end
			end
		elseif shown.themes then
			choices = {}
			for _, theme in ipairs(ns.StyleThemeList()) do
				choices[#choices + 1] = { theme = theme.key, label = theme.name, line = theme.tip, swatch = theme.swatch }
			end
		elseif #choices > 0 then
			-- (and Custom, for settings none of them has)
			local own = {}
			for j, choice in ipairs(choices) do own[j] = choice end
			own[#own + 1] = { custom = true, label = L["Custom"], line = L["Your own mix of this part's settings"] }
			choices = own
		end
		soon:SetShown(#choices == 0)
		-- (rows under the question, each as tall as its line wrapped needs;
		-- when they don't all fit, the list scrolls and its bar takes room
		-- off the rows' right: laid out again that much narrower)
		local fits = PANEL_H - 14 - math.ceil(question:GetStringHeight()) - 4 - math.ceil(about:GetStringHeight())
			- 12 - FOOT_H
		local total = Lay(choices, panelW - 28)
		local overflow = total > fits
		if overflow then total = Lay(choices, panelW - 28 - 22) end
		scroll:ClearAllPoints()
		scroll:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -12)
		scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -14 - (overflow and 22 or 0), FOOT_H)
		if scroll.ScrollBar then scroll.ScrollBar:SetShown(overflow) end
		list:SetSize(panelW - 28 - (overflow and 22 or 0), math.max(1, total))
		scroll:SetVerticalScroll(0)
		for j = #choices + 1, #options do options[j]:Hide() end
		UpdateChoices()
		if not quiet then Changed() end
	end
	-- The choices' rows, rowW wide, one under another; their height in all.
	function Lay(choices, rowW)
		local y = 0
		for j, choice in ipairs(choices) do
			local option = options[j] or Option(j)
			option:SetWidth(rowW)
			option:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
			option.choice = choice
			-- (an icon when the choice has one, the text beside it)
			option.icon:SetTexture(choice.icon)
			option.icon:SetShown(choice.icon ~= nil)
			local nameX = choice.icon and 46 or 10
			option.name:SetPoint("TOPLEFT", nameX, -6)
			option.name:SetWidth(0)
			option.name:SetText(choice.label)
			-- (Not beside the layout called Cinematic: its name says it.)
			local tagged = choice.made == true and choice.label ~= "Cinematic"
			option.tag:SetShown(tagged)
			-- (The swatch's first color is the theme's panel: the rest are what show on it.)
			for k, chip in ipairs(option.chips) do
				local color = choice.swatch and choice.swatch[k + 1]
				if color then chip:SetColorTexture(color[1], color[2], color[3], 1) end
				chip:SetShown(color ~= nil)
			end
			option.layout = choice.made and MadeLayout(choice) or nil
			local regenerate = option.layout ~= nil and ns.LayoutState(option.layout) ~= nil
			option.regenerate:SetShown(regenerate)
			-- (Regenerate as wide as its word, and the name cut short before the
			-- tag would slip under it)
			local regenW = math.max(64, math.ceil(option.regenerate.text:GetStringWidth()) + 20)
			option.regenerate:SetWidth(regenW)
			local room = rowW - nameX - (regenerate and regenW + 16 or 8)
				- (tagged and math.ceil(option.tag:GetStringWidth()) + 8 or 0)
			if option.name:GetStringWidth() > room then option.name:SetWidth(room) end
			option.demo = not regenerate and ns.ShowMeFor and ns.ShowMeFor(shown.slot, choice) or nil
			option.show:SetShown(option.demo ~= nil)
			if option.demo then room = room - 92 end
			if option.name:GetStringWidth() > room then option.name:SetWidth(room) end
			option.line:SetWidth(rowW - (choice.icon and 56 or 20) - (regenerate and regenW + 8 or 0)
				- (option.demo and 92 or 0))
			option.line:SetText(choice.line or "")
			local height = math.max(40, math.ceil(6 + option.name:GetStringHeight() + 3
				+ (choice.line and option.line:GetStringHeight() or 0) + 7))
			option:SetHeight(height)
			option:Show()
			y = y + height + 4
		end
		return math.max(0, y - 4)
	end
	function holder:Refresh() if shown then Show(shown.index, true) end end
	function holder:Next()
		if shown.index >= #SECTIONS then return false end
		Show(shown.index + 1)
		return true
	end
	function holder:IsLast() return shown.index >= #SECTIONS end
	function holder:SettingsPage() return shown and shown.page end
	-- (Taller, to fill the room it has: the Profiles page's Customize tab
	-- reaches the bottom of the window. Never less than it's made.)
	function holder:SetPanelHeight(height)
		height = math.max(360, math.floor(height))
		if height == PANEL_H then return end
		PANEL_H = height
		holder:SetHeight(height)
		panel:SetHeight(height)
		if shown then Show(shown.index, true) end
	end
	rows = {}
	for i, section in ipairs(SECTIONS) do
		section.index = i
		local row = CreateFrame("Button", nil, holder, BackdropTemplateMixin and "BackdropTemplate")
		row:SetSize(NAV_W, 26)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
		Flat(row, BG, BG)
		if skinned then Skinnable(row, true) end
		row.text = Text(row, "GameFontHighlight", section.label, SOFT)
		row.text:SetPoint("LEFT", 10, 0)
		row:SetScript("OnEnter", function() if not row.on then Color(row.text, WHITE) end end)
		row:SetScript("OnLeave", function() if not row.on then Color(row.text, SOFT) end end)
		row:SetScript("OnClick", function() Show(i) end)
		rows[i] = row
	end

	panel = CreateFrame("Frame", nil, holder, BackdropTemplateMixin and "BackdropTemplate")
	panel:SetPoint("TOPLEFT", NAV_W + GAP, 0)
	panel:SetSize(panelW, PANEL_H)
	Flat(panel)
	if skinned then Skinnable(panel) end
	question = Text(panel, "GameFontHighlightLarge", "", WHITE, panelW - 28)
	question:SetPoint("TOPLEFT", 14, -14)
	-- (under the question, a line on what the section does)
	about = Text(panel, "GameFontHighlightSmall", "", DIM, panelW - 28)
	about:SetPoint("TOPLEFT", question, "BOTTOMLEFT", 0, -4)
	scroll = ns.SkinScroll(CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate"))
	list = CreateFrame("Frame", nil, scroll)
	list:SetSize(1, 1)
	scroll:SetScrollChild(list)
	soon = Text(panel, "GameFontHighlightSmall", L["Its choices come next."], DIM)
	soon:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -8)
	saved = Text(panel, "GameFontHighlightSmall", "", DIM, panelW - 28)
	saved:SetPoint("BOTTOMLEFT", 14, 12)
	Show(1, true)
	building = false
	-- (Show me's buttons kept up to date: a demo starting or ending, a
	-- fight; and a demo stops as the panel goes)
	local function Recheck() if holder:IsVisible() then UpdateChoices() end end
	if ns.ShowMeListen then ns.ShowMeListen(Recheck) end
	holder:RegisterEvent("PLAYER_REGEN_DISABLED")
	holder:RegisterEvent("PLAYER_REGEN_ENABLED")
	holder:SetScript("OnEvent", Recheck)
	holder:HookScript("OnHide", function() if ns.StopShowMe then ns.StopShowMe() end end)
	return holder
end

-- Page 2: Customize, the panel above.
local function BuildCustomize(page)
	local title = Text(page, "GameFontNormalHuge", L["Customize"], GOLD)
	title:SetPoint("TOPLEFT")
	local sub = Text(page, "GameFontHighlight", L["Change one part of your level. Each change shows straight away."],
		SOFT)
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	local panel = ns.CustomizePanel(page, WIDTH - 2 * PAD, function()
		if page.OnShow then page.OnShow() end
	end)
	panel:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -18)
	page.Refresh = function()
		panel:Refresh()
		if page.OnShow then page.OnShow() end
	end
	page.Next = function() return panel:Next() end
	page.IsLast = function() return panel:IsLast() end
	page.settingsPage = function() return panel:SettingsPage() end
	page.height = 536 -- (the Customize panel's 360, and the title above it)
end

local function ShowPage(n)
	for i, page in ipairs(pages) do page:SetShown(i == n) end
	if n == 1 then
		primary:SetLabel(L["Next"])
		finish:Show()
		UpdatePicked()
	elseif pages[n].Refresh then
		pages[n].Refresh()
	end
	off:SetShown(n == 1)
	off:SetLabel(ns.db.enabled and L["Turn off"] or L["Turn on"])
	back:SetShown(n > 1)
	window.page = n
	window:SetHeight(pages[n].height)
end

-- Closed (the X, Escape, Done or Decide later): what's on now, in chat.
-- (Not on the way to the settings: those say it.)
local toSettings, afterClose

-- The shelf's page links: the welcome window closes onto that settings page
-- (no chat line, as for Settings), with a Back button over its top-left;
-- Back, or closing the settings any way, brings the welcome window back.
local backButton, backTo
local roundTrip -- (closing for a shelf link: back after, so nothing forgotten)
function OpenPageFromWelcome(page)
	if InCombatLockdown() or not window then return end
	local panel = SettingsPanel or InterfaceOptionsFrame
	toSettings = true
	roundTrip = true
	window:Hide()
	ns.OpenOptions(page)
	if not (panel and ns.Flag(panel:IsShown())) then
		ns.ShowWelcome() -- (it didn't open: straight back)
		return
	end
	if not backButton then
		backButton = FlatButton(nil, L["< Back to the welcome window"], "box", function()
			if panel.Close then panel:Close(true) else HideUIPanel(panel) end
		end)
		backButton:SetFrameStrata("FULLSCREEN_DIALOG")
		backButton:SetSize(backButton.text:GetStringWidth() + 28, 26)
		panel:HookScript("OnHide", function()
			if not backTo then return end
			backTo = false
			backButton:Hide()
			C_Timer.After(0, function() if not InCombatLockdown() then ns.ShowWelcome() end end)
		end)
	end
	backButton:SetScale(UIParent:GetEffectiveScale()) -- (no parent: the UI's scale, as the test box takes it)
	backButton:ClearAllPoints()
	backButton:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 6)
	backTo = true
	backButton:Show()
end
local function OnHide()
	-- (A shelf link's page, Back brings this window back: your switches,
	-- their Undo, the reload mark and a window waiting its turn all kept for
	-- then. They went, and the conflicts window opened over the settings
	-- page; the welcome audit 2026-11-22.)
	local trip = roundTrip
	roundTrip = false
	if not trip then
		CinematicDB.welcomeAfterReload = nil -- (closed: not back after a reload)
		if demoRow and demoRow.ForgetSwitches then demoRow:ForgetSwitches() end
	end
	-- (A window waiting its turn, the conflicts one: opened once this has
	-- closed, a moment on so See Profile's settings open first.)
	if afterClose and not trip then
		local fn = afterClose
		afterClose = nil
		C_Timer.After(0.2, function() fn() end)
	end
	if toSettings then
		toSettings = false
	elseif not ns.db.enabled then -- (closed after Turn off)
		ns.Print(L["turned off. /cine welcome brings this window back to pick a profile."])
	elseif not ns.ProfileChosen() then
		ns.Print(L["off until you pick a profile. This window comes back next login, or now with /cine welcome."])
	else
		ns.Print(L["profile: %s. Change it any time on the Profiles settings page, or with /cine profile."]
			:format(ns.ProfileLabel(ns.ActiveProfile())))
	end
end

local function CreateWindow()
	window = CreateFrame("Frame", "CinematicWelcome", UIParent, BackdropTemplateMixin and "BackdropTemplate")
	window:SetWidth(WIDTH)
	window:SetPoint("CENTER", 0, 60)
	-- (One layer under the game's boxes, DIALOG: a box opens over the window
	-- and the window stays put. It moved down under each box, and the user
	-- said no, 2026-11-22: "the cine welcome windows moves down each time a
	-- popup shows". Settings hides the window before it opens.)
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	-- (kept on the screen: taller with the shelf open, at a big UI scale its top went off it)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
	end)
	window:SetScript("OnHide", OnHide)
	Flat(window, { BG[1], BG[2], BG[3], 0.97 })
	tinsert(UISpecialFrames, "CinematicWelcome") -- Escape closes it, as the X does

	-- The X keeps the level picked (and with none, Cinematic stays off).
	CloseX(window):SetPoint("TOPRIGHT", -8, -8)

	pages = {}
	for i, build in ipairs({ BuildLevels, BuildCustomize }) do
		local page = CreateFrame("Frame", nil, window)
		page:SetPoint("TOPLEFT", PAD, -PAD)
		page:SetPoint("BOTTOMRIGHT", -PAD, PAD)
		build(page)
		pages[i] = page
	end
	-- On Customize the main button steps through the parts: Next, then Done
	-- (or Decide later) on the last.
	pages[2].OnShow = function()
		local out = ns.ProfileChosen() and L["See Profile"] or L["Decide later"]
		local last = pages[2].IsLast()
		primary:SetUsable(true)
		primary:SetLabel(last and out or L["Next"])
		-- (the quiet way out too, but not twice on the last)
		finish:SetLabel(out)
		finish:SetShown(not last)
	end

	-- Footer: a quiet link on the left (Turn off, or Back); on the right
	-- Next, the way on: from the levels to Customize, then through its parts,
	-- Done on the last. Beside it Settings (Cinematic's main page) and, quietly, Done (or
	-- Decide later): out at any point, keeping what's picked, as the X does.
	-- See Profile (once one's picked) closes onto the CineMode page's
	-- Overview: everything the profile turned on, page by page.
	local function Finish()
		if ns.ProfileChosen() then
			-- (the chat line naming the profile still prints: the Overview
			-- doesn't name it)
			window:Hide()
			if ns.OpenCineModeOverview then ns.OpenCineModeOverview() else ns.OpenOptions("CineMode") end
		else
			window:Hide()
		end
	end
	primary = FlatButton(window, L["Next"], "main", function()
		if window.page == 1 then
			ShowPage(2)
		elseif not pages[2].Next() then
			Finish()
		end
	end)
	primary:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	finish = FlatButton(window, L["See Profile"], nil, Finish)
	-- (Settings: Cinematic's main page, on its first tab, from any step.)
	settings = FlatButton(window, L["Settings"], "box", function()
		toSettings = true
		window:Hide()
		if ns.OpenCineModeOverview then ns.OpenCineModeOverview() else ns.OpenOptions() end
	end)
	settings:SetPoint("RIGHT", primary, "LEFT", -8, 0)
	finish:SetPoint("RIGHT", settings, "LEFT", -12, 0)
	-- Turn off (or on again): Cinematic, not the window, which stays open to
	-- pick a level.
	off = FlatButton(window, L["Turn off"], nil, function()
		local on = not ns.db.enabled
		ns.SetEnabled(on)
		off:SetLabel(on and L["Turn off"] or L["Turn on"])
		UpdatePicked()
	end)
	off:SetPoint("BOTTOMLEFT", PAD - 3, PAD + 5)
	back = FlatButton(window, L["< Back"], nil, function() ShowPage(1) end)
	back:SetPoint("BOTTOMLEFT", PAD - 3, PAD + 5)
end

function ns.ShowWelcome()
	-- (A build an error stopped halfway: thrown away and made again.)
	if window and not back then
		window:SetScript("OnHide", nil)
		window:Hide()
		window = nil
	end
	if not window then CreateWindow() end
	window:Show()
	ShowPage(1)
end

-- Runs fn once the welcome window closes (Customize included), instead of
-- over it. False when it isn't open: the caller goes ahead now.
function ns.AfterWelcome(fn)
	if not (window and window:IsShown()) then return false end
	afterClose = fn
	return true
end

-- The level cards in their order (the Demo Hub's welcome tour clicks them).
function ns.WelcomeCards()
	local list = {}
	for _, level in ipairs(LEVELS) do
		local card = cards[level.profile or ns.DEFAULT_PROFILE]
		if card then list[#list + 1] = card end
	end
	return list
end

-- At login (and /reload), until a profile's been picked.
local WELCOME_BACK_SECONDS = 600 -- (a pick's reload later than this: not back)
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function(_, _, isLogin, isReload)
	-- (Or a reload a pick here asked for, a moment ago: back where you were.)
	-- (Only a login or reload uses it up: a portal or dungeon on the way
	-- kept it, the welcome audit 2026-11-22.)
	if not (isLogin or isReload) then return end
	local back = CinematicDB and CinematicDB.welcomeAfterReload
	if CinematicDB then CinematicDB.welcomeAfterReload = nil end
	if isReload and type(back) == "table" and type(back.at) == "number" and time() - back.at < WELCOME_BACK_SECONDS then
		C_Timer.After(1, function()
			ns.ShowWelcome()
			local spot = back.point
			if window and type(spot) == "table" and spot[1] then
				window:ClearAllPoints()
				window:SetPoint(spot[1], UIParent, spot[2] or spot[1], tonumber(spot[3]) or 0, tonumber(spot[4]) or 0)
			end
		end)
	elseif (isLogin or isReload) and ns.db and not ns.db.profileChosen and ns.db.enabled then
		C_Timer.After(1, ns.ShowWelcome)
	end
end)

-- ===========================================================================
-- The new welcome window (the revamp, 2026-12-07, made on WoW Forever):
-- every Forever and retail player's since 2026-12-08, Classic Era's only with
-- /cine welcome demo (ns.ShowWelcomeNew, below). Two pages of the same shape: three cards side by side, the
-- same height, each row a name, a play button (its demo on the real screen,
-- ShowMe.lua, the window stepping aside) and a switch; what a row does is in
-- its tooltip, and one quiet line sits over the buttons (the user
-- 2026-12-07: "less is more").
--   Page 1: Interface (Auto-hide UI: Full or off; Cinematic layout),
--     Cameras (Shoulder Cam, Auto Cams), Atmosphere (Tint, Letterbox). No
--     card switches: Cameras or Atmosphere with both rows off is a part off.
--   Page 2: the nine Visions in three cards.
-- Every switch reads the live settings and writes them at once, into a
-- profile of the player's own (a built-in's first change makes "My setup",
-- as Customize does), so a player on Subtle, Balanced or Cinema sees their
-- setup, not a reset. A new player starts on "My setup" from the defaults:
-- page 1 on but the Shoulder Cam, Auto Cams with every camera on, every Vision off
-- but Teleport and Death Vision.
-- (Quality of Life: a new install starts without it, Modules.lua.)
-- Closing (the X, Escape, Done) keeps what's shown. Then a part with nothing
-- on (no Vision; Cameras or Atmosphere with both rows switched off here) is left out from the
-- next login, no reload asked; one brought back asks to reload (Modules.lua's
-- box). The Shoulder Cam's experimental-camera question comes then, only if
-- it was switched on without it. With the gamepad UI on, the window is handed
-- to the controller (rule forever.gamepad.addon-frameshown) and the Shoulder
-- Cam row is greyed: the game keeps the character centered.
-- Cost: built once at the first show; a switch's click writes a few settings
-- and runs ns.SettingsChanged once (a click, not a frame); hovering shows
-- the game's tooltip. Nothing runs while it's closed.
-- ===========================================================================
do
	local W = 760
	local CW = math.floor((W - 2 * PAD - 2 * GAP) / 3)
	local ROW_W = CW - 24
	-- (The game's own play triangle, its Audio settings' test-sound button:
	-- the chat frame's arrow read as "this row opens", the user 2026-12-07.)
	local PLAY = "Interface\\OptionsFrame\\VoiceChat-Play"
	-- (The eye: the game's green group finder eye, its ring and all, the user
	-- 2026-12-08 ("i like the default green eye"; the objective tracker's grey
	-- one read as a dot, gold boxes were too much). Its flipbooks, as the game's
	-- LFGEyeTemplate plays them (Blizzard_LFGUtil/Mainline/LFGEye.xml): a look
	-- round when pointed at, the searching loop while its demo plays. Looked up
	-- once; a client without them keeps the play triangle.)
	local EYE = "groupfinder-eye-single"
	local EYE_HOVER = { atlas = "groupfinder-eye-flipbook-mouseover", rows = 1, cols = 12, frames = 12, seconds = 0.4 }
	local EYE_LOOP = { atlas = "groupfinder-eye-flipbook-searching", rows = 8, cols = 11, frames = 80, seconds = 2 }
	local eyeKnown
	local function EyeAtlas()
		if eyeKnown == nil then
			local info = C_Texture and C_Texture.GetAtlasInfo
			eyeKnown = (info and info(EYE) and info(EYE_HOVER.atlas) and info(EYE_LOOP.atlas)) and true or false
		end
		return eyeKnown
	end
	local PLAY_W = 20 -- (the eye's size; the names start 7 after it)
	local RETAIL_INSPIRED, SHOULDER_LAYOUT = "Retail Inspired", "Shoulder Cam"
	-- (A module's keys, from its apply or its settings: the Fade only choice.)
	local advKeys
	local function AdvKeys()
		if advKeys then return advKeys end
		advKeys = {}
		local module = ns.GetModule and ns.GetModule("advanced-pages-off")
		if module and module.apply then
			module.apply(function(key, value) if type(value) ~= "table" then advKeys[#advKeys + 1] = key end end, ns.CLIENT)
		elseif module and module.settings then
			for key in pairs(module.settings) do advKeys[#advKeys + 1] = key end
		end
		return advKeys
	end

	local S = {}       -- what the switches show: read from the live settings as the window opens
	local UI = {}      -- the window's frames
	local rows = {}    -- key -> row (both pages)
	local OWN = "My setup"
	ns.OnLanguage(function() OWN = L[OWN] end)

	-- The Visions page: each one's setting, card, demo and words. (Roll only
	-- where the game has a loot history. Duel's demo is a pretend duel of its
	-- own, ShowMe.lua, since 2026-12-08.) The cards and
	-- their order are the settings' Visions hub's sections (Options.lua:
	-- Combat, World, Moments), the user 2026-12-08; Card Vision in Quest Vision's
	-- place (Quest Vision stays in the settings, off as it starts).
	local VISION_ROWS = {
		{ key = "heal", setting = "handleHealVision", card = 1, label = "Heal Vision", demo = "heal",
			tip = "For healers who want a clean screen. Party and raid frames show only who needs healing, " ..
				"and stay out of the way when no one does." },
		{ key = "damage", setting = "damageVision", card = 1, label = "Damage Vision", demo = "damage",
			-- (It sits over the game's damage meter, which CineMode hides till
			-- you point at it: the user 2026-12-08, the tip should say so.)
			tip = "For damage dealers who want to focus on the fight. Your race up the meter sits over the game's " ..
				"damage meter, which hides until you point at it." },
		{ key = "vitals", setting = "lowHealth", card = 1, label = "Vitals Vision", demo = "vitals",
			tip = "Know you're in trouble without watching your health bar. As health drops, edges themed to " ..
				"your spec creep in and a heartbeat quickens." },
		{ key = "roll", setting = "rollWindow", card = 2, label = "Roll Vision", demo = "roll", needsRoll = true,
			tip = "No more reading loot rolls in chat. A window shows each item rolled on, everyone's pick and " ..
				"roll, and the winner on top." },
		{ key = "duel", setting = "duelPlates", card = 2, label = "Duel Vision", demo = "duel",
			tip = "Watch duels near you in CineMode, where nameplates are hidden. The two players get their " ..
				"nameplates back, each duel with its own color." },
		{ key = "death", setting = "deathScreen", card = 2, label = "Death Vision", demo = "deathVision",
			tip = "Makes dying feel like it matters. While you're dead, the world dims and goes cold, with dark " ..
				"edges around the screen." },
		{ key = "tele", setting = "teleportVision", card = 3, label = "Teleport Vision", demo = "tele",
			tip = "Makes your Hearthstone feel like magic. As you cast it or a teleport, a portal opens around " ..
				"you, then the screen goes black as you leave." },
		{ key = "emote", setting = "emoteVision", card = 3, label = "Emote Vision", demo = "emote",
			tip = "Never miss a wave, buff or summon. A small card shows who it was, with emotes to answer in " ..
				"one click." },
		{ key = "card", setting = "cards", card = 3, label = "Card Vision", demo = "cards",
			tip = "Makes your big moments feel like a movie. A title card shows for a new zone, a level up, a " ..
				"dungeon cleared, a new mount and more." },
	}
	local VISION_CARDS = { "Combat", "World", "Moments" }

	local function Ensure()
		if not ns.db.enabled then ns.SetEnabled(true) end
		ns.EnsureOwnProfile(OWN)
	end
	local function Commit()
		ns.SaveProfile()
		-- (One switch, not a profile: no snap, the minimap stays up. 2026-12-08.)
		if ns.SettingsChanged then ns.SettingsChanged(true) end
		if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
	end
	local function PadUI()
		local input = _G.InputUtil
		if input and input.IsGamepadUIEnabled then
			local ok, on = pcall(input.IsGamepadUIEnabled)
			if ok then return on and true or false end
		end
		return ns.IsGamePadOn and ns.IsGamePadOn() or false
	end
	local function Agreed() return ns.db.shoulderCamNoticed == true end
	-- (Retail Inspired is Forever's (its choice's client): retail has no row,
	-- its own Edit Mode already sits the bars along the bottom. Retail's row
	-- switched, writing nothing, 2026-12-08's retail run.)
	local function HasLayout()
		if not (C_EditMode ~= nil and C_EditMode.GetLayouts ~= nil and ns.GetChoice ~= nil) then return false end
		local choice = ns.GetChoice("layout", "retail")
		return choice ~= nil and (not choice.client or choice.client == ns.CLIENT)
	end

	-- (The Shoulder Cam alone on retail: your own layout with the personal
	-- resource display, its ownprd choice. Below.)
	local HasOwnPrd
	local SelfTextWith -- (with ApplyLayout, below)
	-- The Cinematic layout row: where there's an Edit Mode layout of ours
	-- (Forever) or retail's own (the user 2026-12-09: the row on retail too,
	-- Cinema's frames and bars without a layout).
	local function LayoutRow() return HasLayout() or HasOwnPrd() end
	-- Cinema's UI Auto Fade choice as it was picked (Almost always, or its
	-- Shoulder Cam twin with the personal resource display in fights), else
	-- nil: another choice, or one of them changed by you.
	-- The switch writes their twins without Ultra responsive nameplates
	-- (cinelayout, cinelayoutprd: Smart Style as a new install has it, the
	-- user 2026-12-09); Cinema's own, picked elsewhere, read on too and stay.
	-- Cost: up to four walks of the frames slot's settings (a few hundred,
	-- kept values, no garbage past the walk), at a window open or a click.
	local FRAMES_CINE = { "cinelayout", "cinelayoutprd", "pure", "prd" }
	-- Whether the personal resource display's twin (prd, cinelayoutprd).
	local FRAMES_PRD = { cinelayoutprd = true, prd = true }
	local function FramesCine()
		for _, part in ipairs(FRAMES_CINE) do
			if ns.SlotPartMatches("frames", part) then return part end
		end
	end

	-- The live settings, as the switches show them.
	local function Read()
		local db = ns.db
		S.iface = db.fadeUI ~= false and db.handleFrames ~= false
		if HasLayout() then
			S.layout = (db.editModeLayout == RETAIL_INSPIRED or db.editModeLayout == SHOULDER_LAYOUT) and "cine" or "default"
		else
			-- (No layout of ours: Cinema's frames say it, as the switch writes them.)
			S.layout = (LayoutRow() and FramesCine()) and "cine" or "default"
		end
		-- (No card switches since 2026-12-07: a part's rows read off while the
		-- part is, and the part is on while any of its rows is. S.cams and
		-- S.atmo follow the rows; touched: a part a row was switched on here,
		-- the only ones closing leaves out or loads.)
		local cams = ns.ModuleWanted("cameras") and db.cameraModes ~= false
		S.shoulder = cams and db.shoulderCam == true
		S.auto = cams and not ns.SlotPartMatches("camera", "off")
		local atmo = ns.ModuleWanted("atmosphere") and db.visualEffects ~= false
		S.tint = atmo and db.tintPage ~= false
		S.letterbox = atmo and db.letterboxPage ~= false and db.letterbox ~= false
		S.cams = S.shoulder or S.auto
		S.atmo = S.tint or S.letterbox
		S.touched = {}
		S.vis = {}
		for _, v in ipairs(VISION_ROWS) do S.vis[v.key] = ns.ModuleWanted("visions") and db[v.setting] == true end
		-- (The layout as the switches have it now: changed only when that changes.)
		S.layoutPair = (S.layout == "cine" and "cine" or "default") .. "|"
			.. tostring(S.cams and S.shoulder and Agreed())
	end

	-- The Edit Mode layout for Layout and the Shoulder Cam together (Forever):
	-- Cinematic = Retail Inspired, with the Shoulder Cam its layout; off =
	-- your own, Shoulder Cam or not: no personal resource display, your
	-- portrait (the user 2026-12-09: "with no cinematic layout we should not
	-- turn on PRD"). (Its own switch, not Auto-hide UI's: no card switch over
	-- both since 2026-12-07.)
	-- (Retail, no layout of ours: Cinematic with the Shoulder Cam is retail's
	-- Shoulder Cam profile's: your own layout, the personal resource display
	-- on and up in fights (its ownprd choice, retail's). Off: your own.)
	-- (The personal resource display only for a player who has it on already,
	-- both clients (the user 2026-12-13: "a lot of people are getting confused
	-- by the shoulder cam layout if they don't use PRD"): ns.OwnPrdOn, asked as
	-- a switch flips. Without it the pair is the Cinematic layout alone's,
	-- Retail Inspired and your portrait, Frames follow you and Text on You on.)
	function HasOwnPrd()
		local choice = ns.GetChoice and ns.GetChoice("layout", "ownprd")
		return choice ~= nil and choice.client == ns.CLIENT
	end
	-- (The Shoulder Cam's layouts bring the personal resource display up in
	-- fights; in place of your portrait is the UI Auto Fade choice's, which the
	-- Shoulder Cam profile picks and this window doesn't, so fights showed
	-- both: the user's shot 2026-12-09. With it: your portrait down in fights
	-- and with an enemy targeted, not kept up while you recover. Leaving it:
	-- your portrait back as the defaults have it.)
	local function PortraitInFights(on)
		if not on then
			ns.ApplyModulesLive({ "follow-no-portrait" }, OWN)
			return
		end
		for _, key in ipairs({ "combatShow", "enemyShow" }) do
			if type(ns.db[key]) == "table" then ns.db[key].player = nil end -- (nil: the row's default)
		end
		-- (Written here: "recovering" as a module writes nothing, its rows
		-- being the defaults' own.)
		local function Set(key, value) ns.db[key] = value end
		ns.SetKeepUp(Set, "prHealthPlayer", unpack(ns.KEEP_UP_HEALTH))
		ns.SetKeepUp(Set, "prPowerPlayer", unpack(ns.KEEP_UP_POWER))
		Commit()
	end
	-- Cinema's frames with the switch (the user 2026-12-09: "make cinematic layout have a lot of these cinema
	-- profile settings, like buffs"): UI Auto Fade's Almost always, Cinema's (its buffs, frames, minimap,
	-- target frame, nameplates and tooltips), or with the Shoulder Cam its twin, the Shoulder Cam profile's.
	-- Switched on: written. The Shoulder Cam switched with it on: the twin, while it's still as picked.
	-- Switched off: Between fights (the default), only while it's still as picked (your own changes stay).
	-- now: FramesCine() before this click's writes (the portrait's rows are in the frames slot too).
	-- Cost: once per flip, one choice's writes (a few hundred) and the refresh ApplyPart runs.
	-- prd: the personal resource display's twin (ApplyLayout's).
	local function ApplyFrames(cine, prd, wasCine, now)
		if cine then
			-- (Cinema's own or the switch's twin, whichever's on: kept.)
			if (now == nil and wasCine) or (now ~= nil and (FRAMES_PRD[now] == true) == (prd and true or false)) then return end
			-- (The twin in its own family: Cinema's own (pure, prd) keep Ultra
			-- responsive nameplates' rows, checkup 2026-12-09; the switch's otherwise.)
			if now == "pure" or now == "prd" then
				ns.ApplyPart("frames", prd and "prd" or "pure", OWN)
			else
				ns.ApplyPart("frames", prd and "cinelayoutprd" or "cinelayout", OWN)
			end
		elseif wasCine and now then
			-- (Between fights keeps your portrait up, Shoulder Cam or not: no
			-- display without the layout.)
			ns.ApplyPart("frames", "standard", OWN)
		end
	end
	-- Text on You with the Cinematic layout and the Shoulder Cam together (the
	-- user 2026-12-09: "turn on Combat text on you when cinematic layout and
	-- shoulder cam are on"): its page on, its defaults the game's own text
	-- mirrored where the Shoulder Cam puts you (SelfTextStyle.lua). Off with
	-- either, only if this window turned it on and it's still on (a page you
	-- turned on yourself stays; its settings are never touched). WoW Forever
	-- only: retail has no Text on You. Cost: once per flip, one setting and
	-- its refresh.
	-- (The mark isn't a profile's (not in ns.DEFAULTS), Text on You is: the
	-- profile it was turned on on is kept with it, welcomeSelfTextProfile, and
	-- it's turned off only there. On another, where you may have turned it on
	-- yourself, the mark just goes. A mark from before it: as before. Audit 2026-12-09.)
	function SelfTextWith(on)
		if ns.isRetail or not ns.RefreshSelfTextStyle then return end
		local db = ns.db
		if on then
			if db.selfTextStyle == true then return end
			db.selfTextStyle = true
			db.welcomeSelfTextOn = true
			db.welcomeSelfTextProfile = ns.ActiveProfile and ns.ActiveProfile() or nil
		elseif db.welcomeSelfTextOn then
			local where = db.welcomeSelfTextProfile
			db.welcomeSelfTextOn, db.welcomeSelfTextProfile = nil, nil
			if where ~= nil and ns.ActiveProfile and where ~= ns.ActiveProfile() then return end
			if db.selfTextStyle == true then db.selfTextStyle = false end
		else
			return
		end
		ns.RefreshSelfTextStyle()
	end
	-- The gamepad's action bars with the Cinematic layout (the user 2026-12-10: "the action bars are also
	-- showing with gamepad mode on"): down in fights and with an enemy targeted, as the layout has the
	-- bars that aren't the Cooldown Manager's; a button press still brings them up (gamepadPressReveal).
	-- Off: back to the rows' defaults, only while they're still as this wrote them. WoW Forever only (retail
	-- has no gamepad bars). Cost: once per flip, four rows.
	local function PadBarsWith(cine, wasCine)
		if ns.isRetail then return end
		for _, key in ipairs({ "combatShow", "enemyShow" }) do
			local list = ns.db[key]
			if type(list) ~= "table" then
				list = {}
				ns.db[key] = list
			end
			if cine then
				list.gamepadbars = false
			elseif wasCine and list.gamepadbars == false then
				list.gamepadbars = nil
			end
		end
	end
	local function ApplyLayout()
		local rows = HasLayout()
		if not LayoutRow() then return end
		local cine = S.layout == "cine"
		local shoulder = S.shoulder and ns.db.shoulderCam == true and Agreed()
		local pair = (cine and "cine" or "default") .. "|" .. tostring(shoulder)
		if pair == S.layoutPair then return end
		local wasShoulder = S.layoutPair ~= nil and S.layoutPair:find("|true", 1, true) ~= nil
		local wasCine = S.layoutPair ~= nil and S.layoutPair:find("cine|", 1, true) == 1
		S.layoutPair = pair
		-- (What's written below is the mouse's: in the gamepad UI the game's own layout's on, your
		-- portrait up Shoulder Cam or not, the user 2026-12-10. The gamepad's copy kept, synced back at
		-- the end: Profiles.lua ns.PadValuesSync.)
		local padBefore = ns.PadValuesBegin and ns.PadValuesBegin() -- (the ApplyPart calls below nest in it)
		local now = FramesCine()
		-- (An Edit Mode layout of ours only where there's one: retail's is yours.
		-- The personal resource display only with Cinematic and the Shoulder Cam,
		-- and only yours: asked before the writes below, which can turn it on.
		-- wasPrd: the pair as it was had it (prdOn, its layout's or ownprd's).)
		local layoutCine = rows and cine
		local prd = cine and shoulder and ns.OwnPrdOn()
		local wasPrd = wasCine and wasShoulder and ns.db.prdOn == true
		local part = layoutCine and (prd and "shoulder" or "retail") or (prd and "ownprd" or "own")
		ns.ApplyPart("layout", part, OWN)
		if prd then
			PortraitInFights(false)
		elseif wasPrd then
			PortraitInFights(true)
		end
		-- (After the portrait's writes: Cinema's own player rows win while it's on.)
		ApplyFrames(cine, prd, wasCine, now)
		-- (Frames follow you, the Shoulder Cam's frames sliding with you, only
		-- with the Cinematic layout: the user 2026-12-09, "we should also only
		-- use the shoulder cam anchor feature when cinematic layout is on".
		-- Last, so no part written above puts it back. Once per flip.)
		ns.db.shoulderCamFrames = cine
		PadBarsWith(cine, wasCine)
		if ns.PadValuesEnd then ns.PadValuesEnd(padBefore) end
		if ns.ShoulderUpdateFollow then ns.ShoulderUpdateFollow() end
		SelfTextWith(cine and shoulder)
		Commit()
	end

	-- Each switch's change, written at once.
	local Refresh, LayAgree -- (below)
	local SET = {}
	-- Auto-hide UI: Full or nothing (the user 2026-12-07: "just full or
	-- nothing"; Fade only is in the settings). On: the fading and every part
	-- Cinematic looks after, as the defaults have them. A player on Fade only
	-- reads on, and is left so till they switch it.
	function SET.fade(on)
		S.iface = on
		ns.db.fadeUI = on
		if on then
			-- (Cinema's frames, the Cinematic layout's, as picked: written again
			-- after the reset, which puts its Tooltips page off. Once per click.)
			local cine = FramesCine()
			ns.db.handleFrames = true
			for _, key in ipairs(AdvKeys()) do ns.db[key] = ns.DEFAULTS[key] end
			if cine then ns.ApplyPart("frames", cine, OWN) end
		else
			-- (Effects only show in CineMode unless ticked to show outside it:
			-- with the UI not fading, CineMode comes only with a camera.)
			if S.atmo and S.tint then ns.db.outsideCineTint = true end
			if S.atmo and S.letterbox then ns.db.outsideCineLetterbox = true end
		end
		Commit()
	end
	-- The hover groups that go with it (the user 2026-12-08): on, Retail
	-- group (the bars, the micro menu and bags, and the XP bars each a group
	-- of their own, as Retail Inspired puts the menus in the corner, and fights
	-- bring up just the bars); off, Classic group. A player on Always show or
	-- Cooldown Manager keeps theirs; with Bartender4 or Dominos, Classic group
	-- stays (the choice's barAddon).
	-- Retail (no layout of ours, the user 2026-12-09): Cinema's own there, the
	-- Cooldown Manager in fights (where the game has one); off, retail's
	-- Retail group, only while it's still the Cooldown Manager as picked.
	local function ApplyBarGroups(cine)
		if ns.BarAddonRuns and ns.BarAddonRuns() and cine then return end
		if ns.SlotPartMatches("bars", "always") then return end
		if not HasLayout() then
			if cine then
				if ns.HasCooldownManager and ns.HasCooldownManager() then ns.ApplyPart("bars", "pure", OWN) end
			elseif ns.SlotPartMatches("bars", "pure") then
				ns.ApplyPart("bars", "standard", OWN)
			end
			return
		end
		if ns.SlotPartMatches("bars", "pure") then return end
		ns.ApplyPart("bars", cine and "split" or "grouped", OWN)
	end
	-- The nameplates with it (the user 2026-12-09: "make the cinematic layout in the welcome screen also
	-- apply the cinematic nameplate quick settings"): on, Quick Settings' Cinematic theme; off, The game's,
	-- only while they're still Cinematic's as it was picked (your own changes to them stay). Worked out
	-- from the game's own plate numbers, no Quick tab needed (PlateQuickPage.lua's GameDebuffsHang).
	-- Cost: once per flip, a theme's writes (about 20 settings) and one refresh of the plates.
	local function ApplyPlateTheme(on)
		if not (ns.PlateQuickPickTheme and ns.PlateQuickThemeNow) then return end
		if on then
			ns.PlateQuickPickTheme("cinematic")
			return
		end
		local key, edited = ns.PlateQuickThemeNow()
		if key == "cinematic" and not edited then ns.PlateQuickPickTheme("game") end
	end
	-- Your cast bar with it (the user 2026-12-09, "yes, add it"): its Quick section's Cinematic theme, the
	-- spell's name in the bar (PlateCastStyle.lua); off, The game's, only while it's still Cinematic's as
	-- picked. Both clients: its rows have no Layout part. Cost: once per flip, three settings and one
	-- refresh of your cast bars.
	local function ApplyCastTheme(on)
		if not (ns.CastQuickPickTheme and ns.CastQuickThemeNow) then return end
		if on then
			ns.CastQuickPickTheme("cinematic")
			return
		end
		local key, edited = ns.CastQuickThemeNow()
		if key == "cinematic" and not edited then ns.CastQuickPickTheme("game") end
	end
	-- The letterbox in fights goes with the layout (the user 2026-12-09: "no
	-- cinematic layout > letterbox fades in combat, cinematic layout >
	-- letterbox stays up always"): its Show in row Always with it, the default
	-- Out of fights without. Written whenever the layout flips with the
	-- Letterbox switch on, yours or not (one key: no telling who set it).
	-- Cost: one setting per flip.
	local function LetterboxInFights(cine)
		if S.letterbox then ns.db.letterboxAlways = cine and true or false end
	end
	-- The Style pages the layout's looks are on: the nameplates' Quick theme
	-- (Nameplates) and your cast bar's (Unit Frames, its Your Cast Bar tab).
	-- Both start off since 2026-12-10, as the game's look (StylePages.lua's
	-- STYLE_GAME_OFF): on with the layout, marked (welcomeStyleOn, not a
	-- profile's setting, with the profile it was on). Off with it: only one it
	-- turned on, on the same profile, and only while it's back at the game's
	-- look (ns.SettleStyleToGame: a page you dressed since stays). A page you
	-- turned on yourself is never touched. Cost: once per flip, two settings.
	local LAYOUT_PAGES = { "handlePlateStyle", "ufStyle" }
	-- (plates: the Quick theme's written, WoW Forever's Edit Mode layout of ours.)
	local function LayoutPagesOn(plates)
		local db = ns.db
		for _, key in ipairs(LAYOUT_PAGES) do
			if (plates or key ~= "handlePlateStyle") and ns.DEFAULTS[key] ~= nil and db[key] == false then
				db[key] = true
				db.welcomeStyleOn = type(db.welcomeStyleOn) == "table" and db.welcomeStyleOn or {}
				db.welcomeStyleOn[key] = ns.ActiveProfile and ns.ActiveProfile() or true
			end
		end
	end
	local function LayoutPagesOff()
		local db = ns.db
		local marks = type(db.welcomeStyleOn) == "table" and db.welcomeStyleOn or nil
		if not marks then return end
		-- (Kept while the settle can't run, as its own gate: Enable Style off or
		-- Style left out (each page reads off then anyway), or a fight. The next
		-- time the layout goes off, they go. Audit 2026-12-10.)
		if not (ns.SettleStyleToGame and ns.StyleOn and db.styleGeneral ~= false and ns.StyleOn(nil, db))
			or (InCombatLockdown and InCombatLockdown()) then
			return
		end
		local here, only = ns.ActiveProfile and ns.ActiveProfile() or true, nil
		for key, where in pairs(marks) do
			if where == here then
				only = only or {}
				only[key] = true
			end
		end
		db.welcomeStyleOn = nil
		if only and ns.SettleStyleToGame then ns.SettleStyleToGame("welcome layout off", only) end
	end
	-- Layout: Cinematic's Edit Mode layout on, or your own.
	function SET.layout(on)
		S.layout = on and "cine" or "default"
		LetterboxInFights(on)
		ApplyLayout()
		if LayoutRow() then ApplyBarGroups(on) end
		if on then LayoutPagesOn(HasLayout()) end
		-- (The Quick tab's theme: Forever's, retail has none of its rows.)
		if HasLayout() then ApplyPlateTheme(on) end
		ApplyCastTheme(on)
		-- (After the themes went back to the game's: a page left at its look goes off.)
		if not on then LayoutPagesOff() end
	end
	-- A part's master as its rows have it: on while any row is (a part off
	-- coming on: its other row written off first, as it reads, so it doesn't
	-- come back on with it); off with both, as the card switch did.
	local function CamsFollow(wasOn)
		if S.cams and not wasOn then
			if not S.shoulder then ns.db.shoulderCam = false end
			if not S.auto then ns.ApplyPart("camera", "off", OWN) end
		end
		ns.db.cameraModes = S.cams and true or false
		S.touched.cameras = true
	end
	local function AtmoFollow(wasOn)
		if S.atmo and not wasOn then
			if not S.tint then ns.db.tintPage = false end
			if not S.letterbox then ns.db.letterboxPage = false end
		end
		ns.db.visualEffects = S.atmo and true or false
		S.touched.atmosphere = true
	end
	local function WriteShoulder(on)
		local was = S.cams
		S.shoulder = on
		S.cams = S.shoulder or S.auto
		CamsFollow(was)
		ns.db.shoulderCam = on
		Commit()
		ApplyLayout()
	end
	-- (The Shoulder Cam's own words, ShoulderCam.lua's: its experimental
	-- setting. Asked the moment its switch goes on, not at the close: the user
	-- 2026-12-08, a switch that waits for the close "isn't doing anything".
	-- Agree: on and written; Cancel: the switch stays off.)
	local function AskShoulder()
		StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER = {
			text = L["The Shoulder Cam uses one of Blizzard's experimental camera settings. The game would " ..
				"warn about it every time you log in, so Cinematic keeps that warning away while the Shoulder " ..
				"Cam is on. If the camera ever acts up, turn the Shoulder Cam off and your own camera " ..
				"settings come back."],
			button1 = L["Agree"], button2 = _G.CANCEL or L["Cancel"],
			OnAccept = function()
				if InCombatLockdown() then ns.ProfileSwitchBlocked() return end
				-- (The window closed under it: the close has decided Cameras, so
				-- nothing written now. OnClose hides this box too.)
				if not (UI.window and UI.window:IsShown()) then
					ns.Log("state", "welcome: Shoulder Cam box answered after the close: nothing written")
					return
				end
				ns.db.shoulderCamNoticed = true
				if ns.ShoulderCamAgree then ns.ShoulderCamAgree() end
				Ensure()
				WriteShoulder(true)
				ns.Log("state", "welcome: Shoulder Cam agreed and on")
				Refresh()
			end,
			OnCancel = function() ns.Log("state", "welcome: Shoulder Cam not agreed, stays off") end,
			timeout = 0, whileDead = true, hideOnEscape = true,
		}
		ns.ShowPopup("CINEMATIC_WELCOME_SHOULDER")
	end
	function SET.shoulder(on)
		if on and not Agreed() then
			AskShoulder()
			return
		end
		WriteShoulder(on)
	end
	function SET.auto(on)
		local was = S.cams
		S.auto = on
		S.cams = S.shoulder or S.auto
		CamsFollow(was)
		ns.ApplyPart("camera", on and "all" or "off", OWN)
		Commit()
		ApplyLayout()
	end
	function SET.tint(on)
		local was = S.atmo
		S.tint = on
		S.atmo = S.tint or S.letterbox
		AtmoFollow(was)
		ns.db.tintPage = on
		if on and not S.iface then ns.db.outsideCineTint = true end
		Commit()
	end
	function SET.letterbox(on)
		local was = S.atmo
		S.letterbox = on
		S.atmo = S.tint or S.letterbox
		AtmoFollow(was)
		ns.db.letterboxPage = on
		if on then
			ns.db.letterbox = true
			-- (Up in fights too only with the Cinematic layout: LetterboxInFights.)
			ns.db.letterboxAlways = S.layout == "cine"
			if not S.iface then ns.db.outsideCineLetterbox = true end
		end
		Commit()
	end
	local VISION_APPLY = {}
	local function SetVision(v, on)
		S.vis[v.key] = on
		S.touched.visions = true
		ns.db[v.setting] = on
		if not next(VISION_APPLY) then
			for _, each in ipairs(ns.VISION_LIST or {}) do VISION_APPLY[each.setting] = each.Apply or false end
		end
		Commit()
		local apply = VISION_APPLY[v.setting]
		if apply then pcall(apply) end
	end
	-- (Not in a fight: a profile's settings changing halfway, as the old cards.)
	local function Change(key, value)
		if InCombatLockdown() then ns.ProfileSwitchBlocked() return end
		Ensure()
		if SET[key] then
			SET[key](value)
		else
			for _, v in ipairs(VISION_ROWS) do
				if v.key == key then SetVision(v, value) end
			end
		end
		ns.Log("state", ("welcome: %s %s on %s"):format(key, tostring(value), ns.ActiveProfile()))
		Refresh()
	end

	-- (No quiet line over the buttons since 2026-12-08: the user, "as simple
	-- as possible". A row's words are its tooltip.)
	-- A tooltip: the name, then its words. (fn: worked out as the mouse
	-- comes, they change with the state; it returns the name and the words.)
	local function Tip(frame, name, text)
		GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
		GameTooltip:SetText(name, GOLD[1], GOLD[2], GOLD[3])
		GameTooltip:AddLine(text, 1, 1, 1, true)
		GameTooltip:Show()
	end
	local function Hover(frame, fn)
		frame:HookScript("OnEnter", function(self) Tip(self, fn()) end)
		frame:HookScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
	end
	-- The title's tooltip: page 1, what Cinematic is; page 2, what a Vision is
	-- (both the user's words, 2026-12-08).
	local function TitleTip()
		if UI.page <= 1 then
			return "Cinematic", L["Fades your UI between fights and adds cameras, letterbox bars, screen effects "
				.. "and Visions. Turn on what you want here."]
		end
		return L["Visions"], L["Each Vision changes what you see when something happens: a heal needed, a hit, "
			.. "low health, a loot roll, a duel, your death, a teleport, an emote. The rest of the time it stays "
			.. "out of the way."]
	end

	-- A switch: the addon's one switch look (ns.MakeSwitchLook, the CineMode
	-- page's: green on, dark off), faded while it can't be used. The user
	-- 2026-12-07: "use green" (it was a gold pill of its own).
	local function Switch(parent, onClick)
		local b = CreateFrame("Button", nil, parent)
		ns.MakeSwitchLook(b)
		function b:Set(on, usable)
			self.usable = usable ~= false
			ns.PaintSwitchLook(self, on, not self.usable)
		end
		b:SetScript("OnClick", function(self)
			if self.usable then onClick(not self.on) end
		end)
		return b
	end
	-- One of the eye's flipbooks: a texture over the eye, hidden till played,
	-- and its animation (the engine turns the frames: no Lua per frame).
	-- Nil where the client can't make a FlipBook animation.
	local function EyeFlipBook(b, def, loop)
		local tex = b:CreateTexture(nil, "OVERLAY")
		tex:SetAllPoints(b.icon)
		tex:SetAtlas(def.atlas)
		tex:Hide()
		local group = tex:CreateAnimationGroup()
		local ok, anim = pcall(group.CreateAnimation, group, "FlipBook")
		if not (ok and anim and anim.SetFlipBookFrames) then return nil end
		anim:SetFlipBookRows(def.rows)
		anim:SetFlipBookColumns(def.cols)
		anim:SetFlipBookFrames(def.frames)
		anim:SetFlipBookFrameWidth(0)
		anim:SetFlipBookFrameHeight(0)
		anim:SetDuration(def.seconds)
		group:SetLooping(loop and "REPEAT" or "NONE")
		group.tex = tex
		return group
	end
	-- A demo's button: the game's green eye in its ring (the bare grey triangle
	-- read as "this row opens", the user 2026-12-08). Pointed at, it looks
	-- round once; while its demo plays it keeps searching (a click stops it);
	-- greyed and faint while it can't play. (b.eye: false where the client has
	-- no eye atlas, the play triangle then.)
	local function PlayButton(parent, demo)
		local b = CreateFrame("Button", nil, parent)
		b:SetSize(PLAY_W, PLAY_W)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("CENTER")
		b.eye = EyeAtlas()
		if b.eye then
			b.icon:SetAtlas(EYE)
			b.icon:SetSize(PLAY_W, PLAY_W)
			b.hoverAnim = EyeFlipBook(b, EYE_HOVER, false)
			b.loopAnim = EyeFlipBook(b, EYE_LOOP, true)
			if b.hoverAnim then
				-- (Its look round over: the still eye again, unless it plays now.)
				b.hoverAnim:SetScript("OnFinished", function(group)
					group.tex:Hide()
					if not b.running then b.icon:Show() end
				end)
			end
		else
			b.icon:SetTexture(PLAY)
			b.icon:SetSize(12, 12)
		end
		b.demo = demo
		function b:Update()
			local running = ns.ShowMeRunning and ns.ShowMeRunning(demo)
			local blocked = not running and ns.ShowMeBlocked and ns.ShowMeBlocked(demo, true)
			self.running, self.blocked = running and true or false, blocked
			if not self.eye then
				local c = blocked and DIM or running and GOLD or SOFT
				self.icon:SetVertexColor(c[1], c[2], c[3])
				return
			end
			self.icon:SetDesaturated(blocked and true or false)
			self.icon:SetAlpha(blocked and 0.4 or 1)
			local loop = self.loopAnim
			if running and loop then
				if self.hoverAnim then self.hoverAnim:Stop() self.hoverAnim.tex:Hide() end
				self.icon:Hide()
				loop.tex:Show()
				if not loop:IsPlaying() then loop:Play() end
			else
				if loop then loop:Stop() loop.tex:Hide() end
				if not (self.hoverAnim and self.hoverAnim:IsPlaying()) then self.icon:Show() end
			end
		end
		b:SetScript("OnClick", function(self)
			if self.blocked then return end
			ns.ShowMe(demo, UI.window, true, nil, true) -- (every demo fades the window)
		end)
		-- Its look round: when the mouse comes onto its row, anywhere on it (the
		-- user 2026-12-08: the eye alone was too small a spot). Row's Lit calls it.
		function b:LookRound()
			if not self.eye then
				if not self.blocked then self.icon:SetVertexColor(WHITE[1], WHITE[2], WHITE[3]) end
			elseif self.hoverAnim and not (self.blocked or self.running or self.hoverAnim:IsPlaying()) then
				self.icon:Hide()
				self.hoverAnim.tex:Show()
				self.hoverAnim:Play()
			end
		end
		b:SetScript("OnEnter", function(self)
			if self.RowEnter then self.RowEnter() else self:LookRound() end
		end)
		-- (No tooltip of its own since 2026-12-08, the user: "players should
		-- understand that". Its row's tooltip and band: RowEnter/RowLeave, set
		-- by Row, called from its own scripts so GetScript runs them too.)
		b:SetScript("OnLeave", function(self)
			self:Update()
			if self.RowLeave then self.RowLeave() end
		end)
		return b
	end

	-- A row: [play] name, its switch on the right; its words in its tooltip.
	-- (row.line: empty but for a state to say (the Shoulder Cam paused by the
	-- gamepad UI, till 2026-12-10; none now).)
	-- (indent: the name after a play button's spot even with none, so it lines
	-- up with the card's other names: Layout under Auto-hide UI.)
	local function Row(card, def, indent)
		local row = CreateFrame("Frame", nil, card)
		row:SetWidth(ROW_W)
		row:EnableMouse(true)
		row.def = def
		if def.demo and ns.ShowMeAvailable and ns.ShowMeAvailable(def.demo) then
			row.play = PlayButton(row, def.demo)
			row.play:SetPoint("TOPLEFT", 0, 0)
		end
		-- (No play button and none beside it: the name from the left edge.)
		local x = (row.play or indent) and (PLAY_W + 7) or 0
		row.name = Text(row, "GameFontHighlight", L[def.label], WHITE)
		row.name:SetPoint("TOPLEFT", x, -3)
		row.name:SetWordWrap(false)
		row.control = Switch(row, function(on) Change(def.key, on) end)
		row.control:SetPoint("TOPRIGHT", 0, -2)
		row.name:SetWidth(ROW_W - x - 40)
		row.name.fitW = ROW_W - x - 40
		row.line = Text(row, "GameFontHighlightSmall", "", SOFT, ROW_W - x)
		row.line:SetSpacing(1)
		-- The feature's tooltip over the whole row: its name, its switch and its
		-- eye all show it, held by the row so it stays put as the mouse moves
		-- along. (Where its demo can't play now, why goes last: the eye has no
		-- tooltip of its own.)
		local function RowTip()
			local name, words = row.Tip()
			local why = row.play and ns.ShowMeBlocked and not (ns.ShowMeRunning and ns.ShowMeRunning(def.demo))
				and ns.ShowMeBlocked(def.demo, true)
			Tip(row, name, why and (words .. "  " .. why) or words)
		end
		local function RowTipGone()
			if GameTooltip:IsOwned(row) and not row:IsMouseOver() then GameTooltip:Hide() end
		end
		-- Hovered: the settings list's own hover band (Options_List_Hover,
		-- Blizzard_CategoryList.lua), the user 2026-12-08: "the same way we do
		-- with our nav panel". Shown while the mouse is on the row or its
		-- switch or play button (a Frame has no HIGHLIGHT layer; moving onto a
		-- child leaves the row). Cost: a Show/Hide per enter/leave, no garbage.
		row.lit = row:CreateTexture(nil, "BACKGROUND")
		row.lit:SetAtlas("Options_List_Hover")
		row.lit:SetPoint("TOPLEFT", -8, 4)
		row.lit:SetPoint("BOTTOMRIGHT", 8, -4)
		row.lit:Hide()
		-- (Coming onto the row, its band not lit yet: the eye looks round once.
		-- Moving on to its switch or eye keeps the band lit, so no second look.)
		local function Lit()
			if not row.lit:IsShown() and row.play then row.play:LookRound() end
			row.lit:Show()
			RowTip()
		end
		local function Unlit()
			if not row:IsMouseOver() then
				row.lit:Hide()
				if row.play and not row.play.eye then row.play:Update() end -- (the triangle's color back)
			end
			RowTipGone()
		end
		for _, f in ipairs({ row, row.control }) do
			f:HookScript("OnEnter", Lit)
			f:HookScript("OnLeave", Unlit)
		end
		if row.play then
			row.play.RowEnter, row.play.RowLeave = Lit, Unlit
			-- A click anywhere on the row plays its demo, as the eye does (the
			-- user 2026-12-08: "clicking the row should too"). The switch is a
			-- Button of its own and keeps its clicks. Cost: per click only.
			row:SetScript("OnMouseUp", function(self, button)
				if button == "LeftButton" and self:IsMouseOver() then self.play:Click() end
			end)
		end
		-- (Off as its page goes: not still lit when the page comes back.)
		row:HookScript("OnHide", function() row.lit:Hide() end)
		rows[def.key] = row
		return row
	end

	-- Rounded corners for the window and its cards (the user 2026-12-08:
	-- the square 1 px boxes looked cheap): the themes' Round panel art
	-- (ns.DressThemeSlice), its 16 px corner drawn at 8, so a ~6.5 px curve and
	-- a 1 px line, the line a little softer than EDGE. (First the Soft art at
	-- 10, a ~4 px curve: "one size rounder", the user saw it as only a hint.)
	-- Nine fill and nine line textures a frame, made once at Build: nothing
	-- per frame. Where the art can't be drawn, the flat square box as before.
	local SOFT_EDGE = { EDGE[1], EDGE[2], EDGE[3], 0.8 }
	local function Round(frame, fill, edge)
		frame.themeSliceCorner = 8
		if not (ns.DressThemeSlice and ns.DressThemeSlice(frame, fill[1], fill[2], fill[3], fill[4] or 1,
			edge[1], edge[2], edge[3], edge[4] or 1, "round")) then
			Flat(frame, fill, edge)
		end
	end
	-- A card: its title and its rows, laid out by Lay. No switch of its own
	-- (the user 2026-12-07): a part's card (Cameras, Atmosphere) with every
	-- row off has its title dimmed (card.off). (No "Not loaded" note under
	-- it: it pushed the rows down, and players needn't know, the user 2026-12-07.)
	local function Card(page, title)
		local card = CreateFrame("Frame", nil, page, BackdropTemplateMixin and "BackdropTemplate")
		card:SetWidth(CW)
		Round(card, RAISED, SOFT_EDGE)
		card:EnableMouse(true)
		card.title = Text(card, "GameFontNormalLarge", L[title], GOLD)
		card.title:SetPoint("TOPLEFT", 12, -12)
		card.title:SetWordWrap(false)
		card.title:SetWidth(CW - 24)
		card.title.fitW = CW - 24
		card.rows = {}
		return card
	end
	-- The rows one under another, each as tall as it needs now (a line
	-- shown or not); the cards of a page all as tall as the tallest.
	local function Lay(cards)
		local tallest = 0
		for _, card in ipairs(cards) do
			local y = 42
			for _, row in ipairs(card.rows) do
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -y)
				local h = 22
				local text = row.line:GetText()
				if text and text ~= "" then
					row.line:ClearAllPoints()
					row.line:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
					row.line:Show()
					h = math.max(h, 3 + math.ceil(row.name:GetStringHeight()) + 3
						+ math.ceil(row.line:GetStringHeight()) + 2)
				else
					row.line:Hide()
				end
				row:SetHeight(h)
				-- The switch takes clicks over its row's whole hover band, above
				-- and below it (the user 2026-12-08: the 16 px pill was a small
				-- spot): the band is the row 4 out, the switch 2 down and 16 tall,
				-- 8 out on the right. The rows stay 10 apart, so 2 px between.
				-- Cost: one call per row per layout.
				local sw = row.control
				sw:SetHitRectInsets(-6, -8, -6, -(h - 2 - sw:GetHeight() + 4))
				y = y + h + 10
			end
			tallest = math.max(tallest, y + 4)
		end
		for _, card in ipairs(cards) do card:SetHeight(tallest) end
		return tallest
	end

	-- The Cinematic layout row's line in the gamepad UI, when the Gamepad Frames page puts a layout on
	-- there (nil: none, a mouse, or the page leaves it as it is). Cost: a few reads, at a refresh.
	local function PadLayoutLine()
		if not (ns.GamepadUIOn and ns.GamepadUIOn() and ns.PadLayoutWanted) then return nil end
		local want = ns.PadLayoutWanted()
		if not want then return nil end
		if want == (ns.PadPresetName and ns.PadPresetName()) then return L["Gamepad UI: the game's Gamepad layout is used"] end
		return L["Gamepad UI: your %s layout is used"]:format(want)
	end
	-- Every switch as the state has it (the Shoulder Cam no longer greyed with
	-- the gamepad UI on: it works there since 2026-12-10); a part's card
	-- dimmed with every row off; the play buttons' colors; the window's height.
	function Refresh()
		if not UI.window then return end
		-- (Page 0: no switches yet, nothing read; its height only.)
		if UI.page == 0 then
			UI.window:SetHeight(LayAgree())
			return
		end
		-- (Greyed in a fight: a click there only said it can't, as the play
		-- buttons grey. The fight's start and end call Refresh: the window's
		-- events. The welcome audit 2026-12-09.)
		local free = not (UI.fight or InCombatLockdown())
		local function Set(key, value, usable)
			local row = rows[key]
			if row then row.control:Set(value, usable and free) end
		end
		Set("fade", S.iface, true)
		Set("layout", S.layout == "cine", true)
		Set("shoulder", S.shoulder, true)
		Set("auto", S.auto, true)
		Set("tint", S.tint, true)
		Set("letterbox", S.letterbox, true)
		for _, v in ipairs(VISION_ROWS) do Set(v.key, S.vis[v.key], true) end
		for _, card in ipairs(UI.cards1) do
			card.off = card.part and not S[card.part] or false
			Color(card.title, card.off and DIM or GOLD)
		end
		-- (The Cinematic layout row stays usable in the gamepad UI, the rest of it (Cinema's frames,
		-- plates, the gamepad bars down in fights) still applying there; its line says whose Edit Mode
		-- layout's on, the Gamepad Frames page's pick. The user 2026-12-10.)
		if rows.layout then rows.layout.line:SetText(PadLayoutLine() or "") end
		for _, row in pairs(rows) do
			if row.play then row.play:Update() end
		end
		local h1, h2 = Lay(UI.cards1), Lay(UI.cards2)
		UI.pages[1].height, UI.pages[2].height = UI.top + h1 + UI.bottom, UI.top + h2 + UI.bottom
		UI.window:SetHeight(UI.pages[UI.page or 1].height)
	end

	-- The controller (Forever's gamepad UI): the window joins it as it shows
	-- and leaves it as it hides, out of combat (rule forever.gamepad.addon-frameshown;
	-- hidden alone, the manager kept it listed with the UI still focused).
	local padIn, padLeave
	local padFrame = CreateFrame("Frame")
	local function Manager() return _G.GamepadMode and _G.GamepadMode.FrameControlsManager end
	local function PadJoin()
		if padIn or InCombatLockdown() or not PadUI() then return end
		local m = Manager()
		if not (m and m.FrameShown) then return end
		local ok, err = pcall(m.FrameShown, m, UI.window)
		padIn = ok
		ns.Log("state", "welcome: handed to the controller " .. (ok and "ok" or tostring(err)))
	end
	local function PadLeave()
		if not padIn then return end
		if InCombatLockdown() then
			padLeave = true
			padFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
			return
		end
		local m = Manager()
		if m and m.FrameHidden then pcall(m.FrameHidden, m, UI.window) end
		padIn, padLeave = false, false
	end
	padFrame:SetScript("OnEvent", function(self)
		self:UnregisterEvent("PLAYER_REGEN_ENABLED")
		if padLeave and UI.window and not UI.window:IsShown() then PadLeave() end
	end)

	-- The notice while a demo plays, in the window's top right, beside the
	-- title (the user 2026-12-08: the box over the screen and the Tint's box
	-- under it "look bad"): one rounded box, the cards' corners with a soft
	-- gold line, "Playing <name>" and Stop, a thin gold line along its foot
	-- that empties as the demo runs (ns.ShowMeLeft), and for the Tint a
	-- second line: a round swatch of the color drawn now (Tint.lua's
	-- ns.tintDrawn), the time of day the sweep is on and the strength.
	-- Pinned to the window's corner but not its child (nor UIParent's): the
	-- window fades to 0.3 while a demo plays, the Fading UI demo fades
	-- UIParent; the notice stays whole. Its scale is the window's, so it
	-- moves and sizes with it.
	-- Cost: one OnUpdate, only while it shows (a demo's few seconds): the
	-- line's width set only when it moves a whole pixel, the Tint line's
	-- text at most 10 times a second and only on a change. No garbage a frame.
	local NOTICE_STOP_W, NOTICE_X = 64, -40 -- (clear of the X at -8)
	local SWEEP_NAMES = { "Dawn", "Morning", "Midday", "Afternoon", "Evening", "Dusk", "Night", "Day",
		"Golden hour" }
	local function NoticeSize(n)
		local w = n.title:GetStringWidth()
		-- (The Tint line's widest, not its text now: the box held one size
		-- through the demo, the user 2026-12-08 "keep the box from resizing".)
		if n.tint:IsShown() then w = math.max(w, 10 + 6 + (n.tint.widest or n.tint.text:GetStringWidth())) end
		n:SetSize(math.floor(14 + w + 16 + NOTICE_STOP_W + 10 + 0.5), n.tint:IsShown() and 52 or 40)
		n.barW = nil -- (the line measured again on its next frame)
	end
	local function TintFill(n, elapsed)
		local r = n.tint
		r.wait = r.wait - elapsed
		if r.wait > 0 then return end
		r.wait = 0.1
		local d = ns.tintDrawn
		if d and not d.none and d.r then
			-- (Its hue at full strength: drawn at 40% it read white, run qddff.)
			local k = 1 / math.max(d.strength or 1, 0.15)
			local cr, cg, cb = math.max(0, 1 - (1 - d.r) * k), math.max(0, 1 - (1 - d.g) * k),
				math.max(0, 1 - (1 - d.b) * k)
			-- Saturated, its hue kept (the user 2026-12-08, run q089c: the
			-- true color, 0.95 0.84 0.83, read white): the channels pushed
			-- down from the brightest till the spread is 60% of it. A color
			-- with next to no hue (spread under 0.01) left as it is.
			local mx, mn = math.max(cr, cg, cb), math.min(cr, cg, cb)
			local spread = mx - mn
			if spread > 0.01 and spread < 0.6 * mx then
				local f = 0.6 * mx / spread
				cr, cg, cb = mx - (mx - cr) * f, mx - (mx - cg) * f, mx - (mx - cb) * f
			end
			r.sr, r.sg, r.sb = cr, cg, cb
		else
			r.sr, r.sg, r.sb = 0.5, 0.5, 0.5
		end
		r.swatch:SetVertexColor(r.sr, r.sg, r.sb)
		-- The line's widest, measured once (r.widest, kept): every name
		-- the sweep can show (Tint.lua's DAY_SWEEP_STOPS and its quiet
		-- stops) with a two-digit clock and 100%. The box keeps that width
		-- for the whole demo, from its first frame. (Ten SetTexts once.)
		if not r.widest then
			r.text:SetText(L["Tint %d%%"]:format(100))
			local widest = r.text:GetStringWidth()
			for _, name in ipairs(SWEEP_NAMES) do
				r.text:SetText(L["%s · %s · Tint %d%%"]:format(L[name], "00:00", 100))
				widest = math.max(widest, r.text:GetStringWidth())
			end
			r.widest = math.ceil(widest) + 2
			r.said = nil -- (the text set again below)
			NoticeSize(n)
		end
		-- (Not "ns.DaySweepStop and ns.DaySweepStop()": an and keeps only the first value.)
		local stop, minutes
		if ns.DaySweepStop then stop, minutes = ns.DaySweepStop() end
		local pct = d and not d.none and math.floor((d.strength or 0) * 100 + 0.5) or 0
		local key = (stop or "") .. "|" .. math.floor((minutes or 0) / 10) .. "|" .. pct
		if key == r.said then return end
		r.said = key
		local clock = minutes and ("%d:%02d"):format(math.floor(minutes / 60), math.floor(minutes % 60)) or ""
		r.text:SetText(stop and L["%s · %s · Tint %d%%"]:format(L[stop], clock, pct) or L["Tint %d%%"]:format(pct))
	end
	local function NoticeUpdate(n, elapsed)
		local left = ns.ShowMeLeft and ns.ShowMeLeft() or 0
		local full = n:GetWidth() - 12
		local w = math.floor(full * left + 0.5)
		if w ~= n.barW then
			n.barW = w
			n.bar:SetShown(w >= 1)
			if w >= 1 then n.bar:SetWidth(w) end
		end
		if n.tint:IsShown() then TintFill(n, elapsed) end
	end

	local function UpdatePlaying()
		local key = ns.ShowMeNow and ns.ShowMeNow()
		local name
		for _, row in pairs(rows) do
			if key and row.def.demo == key then name = L[row.def.label] end
			if row.play then row.play:Update() end
		end
		if not (name and UI.window and UI.window:IsShown()) then
			if UI.notice then
				UI.notice:Hide()
				UI.notice.tint:Hide() -- (shown again only for the Tint)
			end
			return
		end
		local n = UI.notice
		if not n then
			n = CreateFrame("Frame", nil, nil, BackdropTemplateMixin and "BackdropTemplate")
			n:SetFrameStrata("FULLSCREEN_DIALOG")
			n:SetPoint("TOPRIGHT", UI.window, "TOPRIGHT", NOTICE_X, -12)
			Round(n, { BG[1], BG[2], BG[3], 0.96 }, { GOLD[1], GOLD[2], GOLD[3], 0.55 })
			n.title = Text(n, "GameFontNormal", "", WHITE)
			n.title:SetPoint("TOPLEFT", 14, -13)
			n.stop = FlatButton(n, L["Stop"], "box", function() ns.StopShowMe() end)
			n.stop:SetSize(NOTICE_STOP_W, 24)
			n.stop:SetPoint("RIGHT", -10, 0)
			-- (The Tint's line: a round swatch, its time of day and strength.)
			local r = CreateFrame("Frame", nil, n)
			r:SetPoint("TOPLEFT", n.title, "BOTTOMLEFT", 0, -6)
			r:SetSize(1, 12)
			r.swatch = r:CreateTexture(nil, "ARTWORK")
			r.swatch:SetSize(10, 10)
			r.swatch:SetPoint("LEFT", 0, 0)
			-- (A dot: the round portrait mask every client has, drawn as the
			-- texture itself and colored by SetVertexColor, so its edge is
			-- the art's smooth one. A 9 px color square under that mask read
			-- jagged, the user 2026-12-08; Rounded's icon mask left a
			-- rounded square, run q2ec4. Not snapped to the pixel grid.)
			r.swatch:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
			if r.swatch.SetSnapToPixelGrid then
				r.swatch:SetSnapToPixelGrid(false)
				r.swatch:SetTexelSnappingBias(0)
			end
			r.text = Text(r, "GameFontHighlightSmall", "", SOFT)
			r.text:SetPoint("LEFT", r.swatch, "RIGHT", 6, 0)
			r.wait = 0
			r:Hide()
			n.tint = r
			-- (Time left: inside the rounded edge, clear of its corners.)
			n.bar = n:CreateTexture(nil, "OVERLAY")
			n.bar:SetHeight(2)
			n.bar:SetPoint("BOTTOMLEFT", 6, 2)
			n.bar:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.85)
			n:SetScript("OnUpdate", NoticeUpdate)
			UI.notice = n
		end
		n:SetScale(UI.window:GetEffectiveScale())
		n.title:SetText(L["Playing %s"]:format("|cffffd100" .. name .. "|r"))
		n.tint:SetShown(key == "tint")
		if key == "tint" then
			-- (Filled at once: not a blank line till its first frame.)
			n.tint.said, n.tint.wait = nil, 0
			TintFill(n, 0)
		end
		NoticeSize(n)
		n:Show()
		NoticeUpdate(n, 0)
	end

	-- (Page 0: the agree page, a new player's first; 1 and 2 the switches.)
	local PAGE_SUB = { [0] = "Before you start, here's what Cinematic changes in your game.",
		"Bring Azeroth to life", "See things differently" }
	local PAGE_BUTTON = { [0] = "Agree", "Next", "Done" }
	-- The word "Visions" in the trailer's colors (Tools/video/cut.py ACCENT:
	-- magenta, violet, cyan), a color per letter. Built once, at the first
	-- page 2; UTF-8 letters so a translated word keeps whole letters.
	local ACCENT = { { 255, 90, 200 }, { 160, 100, 255 }, { 70, 220, 255 } }
	local function VisionsWord()
		if UI.visionsWord then return UI.visionsWord end
		local letters = {}
		for ch in L["Visions"]:gmatch("[%z\1-\127\194-\244][\128-\191]*") do letters[#letters + 1] = ch end
		local out, last = {}, math.max(#letters - 1, 1)
		for i, ch in ipairs(letters) do
			local t = (i - 1) / last * (#ACCENT - 1)
			local k = math.min(math.floor(t), #ACCENT - 2)
			local a, b, f = ACCENT[k + 1], ACCENT[k + 2], t - k
			out[i] = ("|cff%02x%02x%02x%s|r"):format(math.floor(a[1] + (b[1] - a[1]) * f + 0.5),
				math.floor(a[2] + (b[2] - a[2]) * f + 0.5), math.floor(a[3] + (b[3] - a[3]) * f + 0.5), ch)
		end
		UI.visionsWord = table.concat(out)
		return UI.visionsWord
	end
	local function ShowPage(n)
		UI.page = n
		for i, page in ipairs(UI.pages) do page:SetShown(i == n) end
		UI.agree:SetShown(n == 0)
		-- (Every page: the addon's name alone, bigger, the user 2026-12-08:
		-- "have it stand out"; no "Welcome to". Page 2 too, the user
		-- 2026-12-08: "keep the Cinematic text on each page".)
		UI.title:SetFont(UI.titleFont, UI.titleBig, UI.titleFlags)
		UI.title:SetText("Cinematic")
		-- (Page 1: the tagline, the user 2026-12-08, "as simple as possible".
		-- Page 2: "Visions: See things differently", Visions in the trailer's
		-- gradient, the user 2026-12-08.)
		if n == 2 then
			UI.sub:SetText(VisionsWord() .. ": " .. L[PAGE_SUB[n]])
		else
			UI.sub:SetText(L[PAGE_SUB[n]])
		end
		-- (The tooltip over what names the page: the title, page 2's Visions line.)
		UI.titleHover:ClearAllPoints()
		UI.titleHover:SetAllPoints(n == 2 and UI.sub or UI.title)
		UI.primary:SetLabel(L[PAGE_BUTTON[n]])
		UI.back:SetShown(n > 1)
		UI.later:SetShown(n == 0)
		Refresh()
		-- (The controller's cursor onto this page: handed over again.)
		if padIn and not InCombatLockdown() then
			local m = Manager()
			if m and m.FrameHidden then pcall(m.FrameHidden, m, UI.window) end
			padIn = false
			PadJoin()
		end
	end

	-- Closed: what's shown is kept. Parts with nothing on are left out from
	-- the next login (no reload asked); one brought back asks to reload.
	local afterClose2
	local function Part(part, want)
		if not (ns.MODULE_KEYS and ns.MODULE_KEYS[part] and ns.SetModuleWanted) then return false end
		if ns.ModuleWanted(part) ~= want then ns.SetModuleWanted(part, want) end
		return want and not ns.ModuleLoaded(part)
	end
	local function OnClose()
		if ns.StopShowMe then ns.StopShowMe() end
		if UI.notice then UI.notice:Hide() end
		-- (The Shoulder Cam's question goes with the window: answered after the
		-- close it turned the Shoulder Cam on with Cameras already left out.
		-- The welcome audit 2026-12-09.)
		if ns.HidePopup then ns.HidePopup("CINEMATIC_WELCOME_SHOULDER") end
		PadLeave()
		-- (Closed on page 0, not agreed: nothing picked or changed, as the old
		-- box's Cancel. Back at the next login.)
		if UI.page == 0 then
			ns.Log("state", "welcome closed on the agree page: nothing changed")
			ns.Print(L["nothing changed: no profile picked yet."])
			-- (What waited for the window runs on this close too, as the old
			-- window's: the Addon Conflicts login window was lost for that
			-- login. The checkup 2026-12-09, fix card
			-- Tools/audits/2026-12-09-welcome-after-close.md.)
			if afterClose2 then
				local fn = afterClose2
				afterClose2 = nil
				C_Timer.After(0.2, fn)
			end
			return
		end
		local any = false
		for _, v in ipairs(VISION_ROWS) do
			if S.vis[v.key] and rows[v.key] then any = true end
		end
		-- (Visions only if one was switched here, or a new player's start set
		-- them all off, as Cameras and Atmosphere: opening and closing leaves
		-- the part as it was. And a Vision with no row here (Quest Vision,
		-- Range Vision) on keeps it: the welcome audit 2026-12-09,
		-- the X alone left Quest Vision out. Cost: one walk of ns.VISION_LIST
		-- (about ten) per close.)
		local reload = false
		if S.touched.visions then
			if not any and ns.ModuleWanted("visions") then
				for _, v in ipairs(ns.VISION_LIST or {}) do
					if v.part == "visions" and not S.vis[v.key] and ns.db[v.setting] == true then any = true end
				end
			end
			reload = Part("visions", any)
		end
		-- (Cameras and Atmosphere only if a row of theirs was switched here:
		-- opening and closing leaves a part as it was, Camera Wheel and all.)
		if S.touched.cameras then reload = Part("cameras", S.cams) or reload end
		if S.touched.atmosphere then reload = Part("atmosphere", S.atmo) or reload end
		ns.Log("state", ("welcome closed: visions %s, cameras %s, atmosphere %s, reload %s"):format(
			tostring(any), tostring(S.cams), tostring(S.atmo), tostring(reload)))
		if reload and ns.AskModulesReload then ns.AskModulesReload() end
		if not ns.db.enabled then
			ns.Print(L["turned off. /cine welcome brings this window back."])
		else
			ns.Print(L["your setup is in your profile %s. /cine welcome brings this window back."]
				:format(ns.ProfileLabel(ns.ActiveProfile())))
		end
		if afterClose2 then
			local fn = afterClose2
			afterClose2 = nil
			C_Timer.After(0.2, fn)
		end
	end

	-- A new player's start: "My setup" from the defaults, page 1 on but the
	-- Shoulder Cam, Auto Cams with every camera on, every Vision off but Teleport
	-- and Death Vision, Quality of Life
	-- left out from the next login. (Agreed to first on the window's opening
	-- page, page 0, below: what Cinematic changes in the game.)
	local function StartNewPlayer()
		local db = ns.db
		db.gameSettingsNoticeSeen = true
		local name, n = OWN, 1
		while ns.ProfileExists(name) do
			n = n + 1
			name = OWN .. " " .. n
		end
		db.profiles[name] = {}
		db.profileNotes[name] = L["Made in the welcome window."]
		db.profileIcons[name] = ns.UnusedProfileIcon()
		if not ns.SetProfile(name) then
			db.profiles[name], db.profileNotes[name], db.profileIcons[name] = nil, nil, nil
			return false
		end
		for _, v in ipairs(VISION_ROWS) do db[v.setting] = false end
		-- (And the Visions with no row here, Quest and Range:
		-- every Vision off, then the two below on.)
		for _, v in ipairs(ns.VISION_LIST or {}) do
			if v.part == "visions" then db[v.setting] = false end
		end
		-- (But Teleport and Death Vision: on for a new install, the user
		-- 2026-12-10. Only here, so a player who installed before keeps theirs.)
		db.teleportVision, db.deathScreen = true, true
		db.shoulderCam = false
		-- (The letterbox fades in fights: the Cinematic layout starts off, and
		-- only with it are the bars up through fights, LetterboxInFights. The
		-- user 2026-12-09, replacing 2026-12-08's Always for everyone.)
		db.letterboxAlways = false
		-- (Every camera on, the chat camera too: the user 2026-12-10, in place of
		-- Sometimes, which left fish, RP walk, auto-run and quest off.)
		ns.ApplyPart("camera", "all")
		-- (Quality of Life: no longer left out here. A new install starts
		-- without it (Modules.lua's OFF_FOR_NEW); a player who installed before
		-- and never picked a profile keeps it, since it ran for them all along.
		-- The user 2026-12-09.)
		ns.Log("state", "welcome: a new player's start on " .. name)
		return true
	end

	local ROWS1 = {
		-- (No card switch: its two rows are the switches, 2026-12-07.)
		{ title = "Interface", tip = "How your UI shows: what fades, and where your bars sit.", rows = {
			{ key = "fade", label = "Auto-hide UI", demo = "fadeUI",
				tip = "Keep your screen clear while you play. Your UI fades between fights and comes back when you " ..
					"need it: a fight, a quest, a look with the mouse."},
			-- (Its demo outlines where it puts things, on or off: ShowMe.lua.)
			{ key = "layout", label = "Cinematic layout", layout = true, demo = "layout",
				-- (The user 2026-12-09: "a focus on a clean UI so you can better focus on the world".)
				-- (Cinema's frames with it since 2026-12-09: buffs and most frames down in fights.)
				tip = "A clean UI, so you can focus on the world. Bars centered, menus in a corner, Cinematic's " ..
					"nameplates, and no buffs or minimap in fights.",
				retailTip = "A clean UI, so you can focus on the world. Fights bring up the Cooldown Manager, not " ..
					"your bars, buffs or minimap." },
		} },
		{ title = "Cameras", state = "cams", tip = "Cinematic's cameras take over the view at " ..
			"quiet moments.", rows = {
			{ key = "shoulder", label = "Shoulder Cam", demo = "shoulder",
				tip = "For the feel of a third-person action game. The camera sits over your shoulder, with you to " ..
					"one side of the screen.",
				-- (Only till it's agreed to: a player who agreed before read it, 2026-12-07.)
				-- (Asked as its switch goes on, not at the close, since 2026-12-08.)
				ask = "It uses an experimental Blizzard camera setting: you're asked to agree as you turn it on." },
			{ key = "auto", label = "Auto Cams", demo = "camera",
				tip = "Sit back and watch your adventure. The camera moves on its own on flights, AFK, " ..
					"quests, fishing, cozy moments, death and more." },
		} },
		{ title = "Atmosphere", state = "atmo", tip = "Screen effects that set the mood.", rows = {
			{ key = "tint", label = "Tint", demo = "tint",
				tip = "Gives every zone and hour its own mood. The world's colors shift with the time of day and " ..
					"the zone, with darker edges and weather to match." },
			{ key = "letterbox", label = "Letterbox", demo = "bars",
				tip = "Makes your game look like a movie. Black bars sit at the top and bottom of the screen, fights too, and some cards and messages show in them." },
		} },
	}
	-- Page 1's cards, then page 2's.
	local function BuildCards()
		for i, info in ipairs(ROWS1) do
			local card = Card(UI.pages[1], info.title)
			card:SetPoint("TOPLEFT", (i - 1) * (CW + GAP), 0)
			card.part = info.state
			local title = L[info.title]
			-- (No "both off" line, the user 2026-12-08: players don't care.)
			Hover(card, function() return title, L[info.tip] end)
			-- (A card with a play button on any row: every name after its spot.)
			local indent = false
			for _, def in ipairs(info.rows) do
				if def.demo and ns.ShowMeAvailable and ns.ShowMeAvailable(def.demo) then indent = true end
			end
			for _, def in ipairs(info.rows) do
				if not (def.layout and not LayoutRow()) then
					-- (Retail's Cinematic layout: no layout of ours, so no demo of
					-- one (it outlines Forever's), and its own words.)
					if def.layout and not HasLayout() then
						def = { key = def.key, label = def.label, layout = true, tip = def.retailTip }
					end
					local row = Row(card, def, indent)
					function row.Tip()
						local words = L[def.tip] .. ((def.ask and not Agreed()) and (" " .. L[def.ask]) or "")
						-- (What the pair does with the display: yours only, ApplyLayout.)
						if def.key == "shoulder" and LayoutRow() and GetCVar("nameplateShowSelf") ~= nil then
							words = words .. " " .. L["With the Cinematic layout, your UI is built around the Personal "
								.. "Resource Display if you already have it on."]
						end
						if def.key == "layout" and PadLayoutLine() then
							words = words .. " " .. L["In the gamepad UI the Edit Mode layout is the one picked on the "
								.. "Gamepad Frames page; this layout comes back with mouse and keyboard."]
						end
						return L[def.label], words
					end
					card.rows[#card.rows + 1] = row
				end
			end
			UI.cards1[i] = card
		end
		for i, title in ipairs(VISION_CARDS) do
			local card = Card(UI.pages[2], title)
			card:SetPoint("TOPLEFT", (i - 1) * (CW + GAP), 0)
			for _, v in ipairs(VISION_ROWS) do
				if v.card == i and not (v.needsRoll and not ns.hasRollWindow) then
					local row = Row(card, v)
					function row.Tip()
						return L[v.label], L[v.tip]
					end
					card.rows[#card.rows + 1] = row
				end
			end
			UI.cards2[i] = card
		end
		-- (Both pages' card titles one size, and their row names one size.)
		local titles, names = {}, {}
		for _, cards in ipairs({ UI.cards1, UI.cards2 }) do
			for _, card in ipairs(cards) do
				titles[#titles + 1] = card.title
				for _, row in ipairs(card.rows) do names[#names + 1] = row.name end
			end
		end
		FitTogether(titles, "GameFontNormal", "GameFontNormalSmall")
		FitTogether(names, "GameFontHighlightSmall")
	end
	-- The buttons, under the cards. (Page 0's Agree, page 1's Next, page 2's Done.)
	local Agreed0 -- (below)
	local function BuildFooter(window)
		UI.bottom = 16 + 30 + PAD
		UI.primary = FlatButton(window, L["Next"], "main", function()
			if UI.page == 0 then
				Agreed0()
			elseif UI.page == 1 then
				ShowPage(2)
			else
				window:Hide()
			end
		end)
		UI.primary:SetPoint("BOTTOMRIGHT", -PAD, PAD)
		-- (Rounded as the cards are, the user 2026-12-08: FlatButton's square
		-- backdrop off, the Round art in its gold, lighter while pointed at:
		-- 18 colors set a hover. Only here: FlatButton stays square for the
		-- old window and the Profiles page.)
		local primary = UI.primary
		primary:SetBackdrop(nil)
		Round(primary, BUTTON, BUTTON)
		primary:SetScript("OnEnter", function(self) if self:IsEnabled() then Round(self, BUTTON_LIT, BUTTON_LIT) end end)
		primary:SetScript("OnLeave", function(self) if self:IsEnabled() then Round(self, BUTTON, BUTTON) end end)
		-- (No Turn off button: players who want Cinematic gone turn it off in
		-- their AddOns list, the user 2026-12-08.)
		UI.back = FlatButton(window, L["< Back"], nil, function() ShowPage(1) end)
		UI.back:SetPoint("BOTTOMLEFT", PAD - 3, PAD + 5)
		-- (Page 0's way out where Back sits: closes, nothing changed.)
		UI.later = FlatButton(window, L["Not now"], nil, function() window:Hide() end)
		UI.later:SetPoint("BOTTOMLEFT", PAD - 3, PAD + 5)
	end

	-- Page 0, the window's opening page for a new player (none picked, not
	-- agreed before): what Cinematic changes in the game, asked before
	-- anything is (the old window's Agree box, ns.GameSettingsAgreed, which the
	-- new window had dropped; the user 2026-12-08: "a nice looking 1st page
	-- for this"). Three cards as page 1's, each with an icon: the game
	-- settings, the Edit Mode layout, and Reset EVERYTHING before removing it.
	-- Agree starts the new player (StartNewPlayer) and goes on to page 1; Not
	-- now, the X or Escape close it with nothing changed, and it comes back at
	-- the next login (the login watcher above: no profile picked yet).
	-- Cost: built with the window, once; nothing per frame.
	-- (Short and simple words on the card, the details in its tooltip: the
	-- user 2026-12-08, "too long for some".)
	local AGREE_CARDS = {
		-- (Its Shoulder Cam's experimental setting too: Agree agrees to it, no
		-- second box when its switch goes on, the user 2026-12-08.)
		{ title = "Game settings", icon = "Interface\\Icons\\Trade_Engineering",
			text = "Cinematic changes some game settings, like nameplates. Yours come back when you log out.",
			tip = "Cinematic turns some game settings on or off for its features, like nameplates and names. " ..
				"They go back to yours when you log out. The Shoulder Cam uses one of Blizzard's experimental " ..
				"camera settings. The game would warn about it every time you log in, so Cinematic keeps that " ..
				"warning away while the Shoulder Cam is on. Agree covers it too." },
		{ title = "Edit Mode layout", icon = "Interface\\Icons\\INV_Misc_EngGizmos_20",
			text = "Some features add a layout of Cinematic's own. Yours stay as they are.",
			tip = "Cinematic layout and the Shoulder Cam use an Edit Mode layout of Cinematic's own. Your own " ..
				"layouts stay as they are.",
			-- (Where there's no Cinematic layout row (retail): nothing here makes
			-- a layout, retail's Shoulder Cam keeps yours (ProfileChoices.lua's
			-- ownprd). The welcome audit 2026-12-09: the card said it did.)
			noRowText = "Cinematic leaves your Edit Mode layouts as they are.",
			noRowTip = "Nothing here changes your Edit Mode layout. If you pick one of Cinematic's layouts later, " ..
				"it's a layout of its own, and yours stay as they are." },
		{ title = "Removing it", icon = "Interface\\Icons\\Spell_Nature_TimeStop",
			text = "Before you remove Cinematic, click Reset addon, then Reset EVERYTHING.",
			tip = "Before you remove Cinematic, click Reset addon on its main settings page, then Reset " ..
				"EVERYTHING. That deletes any layouts it made and puts your game settings back." },
	}
	local AGREE_ICON = 36
	local function BuildAgree(window)
		local page = CreateFrame("Frame", nil, window)
		page:SetPoint("TOPLEFT", PAD, -UI.top)
		page:SetPoint("TOPRIGHT", -PAD, -UI.top)
		page:SetHeight(1)
		page:Hide()
		UI.agree, UI.agreeCards = page, {}
		for i, info in ipairs(AGREE_CARDS) do
			local card = CreateFrame("Frame", nil, page, BackdropTemplateMixin and "BackdropTemplate")
			card:SetWidth(CW)
			card:SetPoint("TOPLEFT", (i - 1) * (CW + GAP), 0)
			Round(card, RAISED, SOFT_EDGE)
			-- (The icon's drawn frame trimmed off, its corners rounded as the
			-- cards': the old window's level cards' mask.)
			card.icon = card:CreateTexture(nil, "ARTWORK")
			card.icon:SetSize(AGREE_ICON, AGREE_ICON)
			card.icon:SetPoint("TOPLEFT", 14, -14)
			card.icon:SetTexture(info.icon)
			card.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			Rounded(card, card.icon)
			card.title = Text(card, "GameFontNormalLarge", L[info.title], GOLD)
			card.title:SetPoint("LEFT", card.icon, "RIGHT", 10, 0)
			-- (Two lines beside the icon before a smaller font: 2 x 16 is
			-- under its 36.)
			card.title:SetWordWrap(true)
			card.title:SetMaxLines(2)
			card.title:SetWidth(CW - 14 - AGREE_ICON - 10 - 12)
			card.title.fitW, card.title.fitLines = CW - 14 - AGREE_ICON - 10 - 12, 2
			-- (No layout row on this client: the words that say so. HasLayout once
			-- per card at Build.)
			local noRow = info.noRowText and not HasLayout()
			card.text = Text(card, "GameFontHighlight", L[noRow and info.noRowText or info.text], SOFT, CW - 28)
			card.text:SetSpacing(3)
			card.text:SetPoint("TOPLEFT", card.icon, "BOTTOMLEFT", 0, -12)
			-- (Pointing at the card, its header with it: the details. Dragging it
			-- still moves the window. Cost: a tooltip per enter, nothing per frame.)
			local title, tip = L[info.title], L[noRow and info.noRowTip or info.tip]
			function card.Tip() return title, tip end
			card:EnableMouse(true)
			card:RegisterForDrag("LeftButton")
			card:SetScript("OnDragStart", function() window:StartMoving() end)
			card:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
			Hover(card, card.Tip)
			UI.agreeCards[i] = card
		end
		local titles = {}
		for _, card in ipairs(UI.agreeCards) do titles[#titles + 1] = card.title end
		FitTogether(titles, "GameFontNormal", "GameFontNormalSmall")
	end
	-- The agree cards all as tall as the tallest's words; the page's height.
	function LayAgree()
		local tallest = 0
		for _, card in ipairs(UI.agreeCards) do
			tallest = math.max(tallest, 14 + AGREE_ICON + 12 + math.ceil(card.text:GetStringHeight()) + 16)
		end
		for _, card in ipairs(UI.agreeCards) do card:SetHeight(tallest) end
		return UI.top + tallest + UI.bottom
	end
	-- Agree: never asked again (as the old box's), the new player's start,
	-- then page 1's switches. (Not in a fight: it switches profiles.)
	function Agreed0()
		if InCombatLockdown() then ns.ProfileSwitchBlocked() return end
		ns.db.gameSettingsNoticeSeen = true
		if not StartNewPlayer() then return end
		-- (The Game settings card says the Shoulder Cam's setting: agreed too.)
		ns.db.shoulderCamNoticed = true
		if ns.ShoulderCamAgree then ns.ShoulderCamAgree() end
		ns.Log("state", "welcome: game settings and Shoulder Cam agreed, started on " .. tostring(ns.ActiveProfile()))
		Read()
		S.touched.visions = true -- (every Vision set off: the close decides the part)
		ShowPage(1)
	end

	local function Build()
		-- (Its own name: the window above is CinematicWelcome, still the one
		-- players get till this one's released.)
		local window = CreateFrame("Frame", "CinematicWelcomeNew", UIParent, BackdropTemplateMixin and "BackdropTemplate")
		UI.window = window
		window:SetWidth(W)
		window:SetPoint("CENTER", 0, 60)
		-- (HIGH, under the game's boxes: a box opens over it and it stays put.)
		window:SetFrameStrata("HIGH")
		window:SetToplevel(true)
		window:SetClampedToScreen(true)
		window:EnableMouse(true)
		window:SetMovable(true)
		window:RegisterForDrag("LeftButton")
		window:SetScript("OnDragStart", window.StartMoving)
		window:SetScript("OnDragStop", window.StopMovingOrSizing)
		Round(window, { BG[1], BG[2], BG[3], 0.97 }, SOFT_EDGE)
		tinsert(UISpecialFrames, "CinematicWelcomeNew") -- Escape closes it, as the X does
		UI.closeX = CloseX(window)
		UI.closeX:SetPoint("TOPRIGHT", -8, -8)
		UI.title = Text(window, "GameFontNormalHuge", "", GOLD)
		UI.title:SetPoint("TOPLEFT", PAD, -PAD)
		UI.titleFont, UI.titleSize, UI.titleFlags = UI.title:GetFont()
		UI.titleBig = math.floor(UI.titleSize * 1.4 + 0.5)
		UI.title:SetFont(UI.titleFont, UI.titleBig, UI.titleFlags)
		-- (The line under the title as big as the cards' headings on every
		-- page, the user 2026-12-08: "visions seems kind of small... header
		-- level", then "the sub heading size here does not match" of page 1's.)
		UI.sub = Text(window, "GameFontNormalLarge", "", SOFT)
		UI.sub:SetPoint("TOPLEFT", UI.title, "BOTTOMLEFT", 0, -6)
		-- The title's tooltip as you point at it (TitleTip: what Cinematic is,
		-- what a Vision is). Dragging it still moves the
		-- window. Cost: a tooltip per enter, nothing per frame.
		UI.titleHover = CreateFrame("Frame", nil, window)
		UI.titleHover:SetAllPoints(UI.title)
		UI.titleHover:EnableMouse(true)
		UI.titleHover:RegisterForDrag("LeftButton")
		UI.titleHover:SetScript("OnDragStart", function() window:StartMoving() end)
		UI.titleHover:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
		Hover(UI.titleHover, TitleTip)
		UI.top = PAD + 56
		UI.pages, UI.cards1, UI.cards2 = {}, {}, {}
		for i = 1, 2 do
			local page = CreateFrame("Frame", nil, window)
			page:SetPoint("TOPLEFT", PAD, -UI.top)
			page:SetPoint("TOPRIGHT", -PAD, -UI.top)
			page:SetHeight(1)
			UI.pages[i] = page
		end
		BuildCards()
		BuildFooter(window)
		BuildAgree(window)
		window:SetScript("OnHide", OnClose)
		if ns.ShowMeListen then ns.ShowMeListen(function() if window:IsShown() then UpdatePlaying() end end) end
		-- (A fight greys the play buttons; its end brings them back.)
		window:RegisterEvent("PLAYER_REGEN_DISABLED")
		window:RegisterEvent("PLAYER_REGEN_ENABLED")
		-- (UI.fight from the event: InCombatLockdown is still false as
		-- PLAYER_REGEN_DISABLED fires.)
		window:SetScript("OnEvent", function(_, event)
			UI.fight = event == "PLAYER_REGEN_DISABLED"
			if window:IsShown() then Refresh() end
		end)
	end

	-- WoW Forever's and retail's welcome window since 2026-12-08 (the user:
	-- "make the new welcome screen the default in wow forever", then "lets
	-- work in this in retail too actually"): a new install, /cine welcome and
	-- the minimap button open it (ns.ShowWelcome, ns.AfterWelcome and
	-- ns.WelcomeCards point here, at the end). Classic Era keeps the window
	-- above till its own release; /cine welcome demo opens this one there
	-- (Slash.lua).
	local showAfterFight = CreateFrame("Frame")
	showAfterFight:SetScript("OnEvent", function(self)
		self:UnregisterEvent("PLAYER_REGEN_ENABLED")
		ns.ShowWelcomeNew()
	end)
	function ns.ShowWelcomeNew()
		-- (Not in a fight: a new player's start switches profiles; after it.)
		if InCombatLockdown() then
			showAfterFight:RegisterEvent("PLAYER_REGEN_ENABLED")
			return
		end
		local old = _G.CinematicWelcome
		if old and old:IsShown() then old:Hide() end
		-- (A new player who hasn't agreed: page 0 first, nothing changed till
		-- Agree. Agreed before (an account's other character, Reset Settings):
		-- started at once, as the old box wasn't asked twice.)
		local ask = not ns.ProfileChosen() and not ns.db.gameSettingsNoticeSeen
		local started = not ask and not ns.ProfileChosen()
		if started and not StartNewPlayer() then return end
		if not UI.window then Build() end
		if not ask then Read() end
		if started then S.touched.visions = true end -- (every Vision set off: the close decides the part)
		UI.window:Show()
		UI.shownAt = GetTime() -- (the tests: shown this session, closed since or not)
		ShowPage(ask and 0 or 1)
		PadJoin()
	end
	-- (For the tests: the rows by key, the state, the pages.)
	ns.WelcomeForever = {
		Show = function() ns.ShowWelcomeNew() end,
		Rows = function() return rows end,
		State = function() return S end,
		Window = function() return UI.window end,
		ShownAt = function() return UI.shownAt end,
		Cards = function(page) return page == 2 and UI.cards2 or UI.cards1 end,
		Page = function() return UI.page end,
		ShowPage = function(n) ShowPage(n) end,
		Sub = function() return UI.sub end,
		Title = function() return UI.title, UI.closeX end,
		TitleTip = function() return UI.titleHover, TitleTip end,
		Eye = EYE, EyeHover = EYE_HOVER.atlas, EyeLoop = EYE_LOOP.atlas,
		Buttons = function() return UI.primary, UI.back end,
		Agree = function() return UI.agree, UI.agreeCards, UI.later end, -- (page 0)
		PadIn = function() return padIn end,
		Notice = function() return UI.notice end,
		Visions = VISION_ROWS,
		Default = false, -- (true: the one every player gets, below)
	}
	-- (WoW Forever and retail: Classic Era keeps the old window.)
	if not ns.isClassicEra then
		ns.WelcomeForever.Default = true
		ns.ShowWelcome = ns.ShowWelcomeNew
		function ns.AfterWelcome(fn)
			if not (UI.window and UI.window:IsShown()) then return false end
			afterClose2 = fn
			return true
		end
		function ns.WelcomeCards() return {} end -- (switches, no profile cards)
		-- Open at a reload (the Cinematic layout's Reload box, a part brought
		-- back, your own /reload): back after it, from the login watcher above
		-- (the old window's mark). It didn't come back, so the Visions page
		-- was lost (the user 2026-12-08, q5047). Marked at the reload itself,
		-- so a window closed before it stays closed. (The secure /reload
		-- button on Forever calls ReloadUI too: QoL/Reload.lua's Save.)
		local function MarkBack()
			if UI.window and UI.window:IsShown() and CinematicDB then
				CinematicDB.welcomeAfterReload = { at = time() }
			end
		end
		if ReloadUI then hooksecurefunc("ReloadUI", MarkBack) end
		if C_UI and C_UI.Reload then hooksecurefunc(C_UI, "Reload", MarkBack) end
	end
end
