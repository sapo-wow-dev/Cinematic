-- The Style hub's General tab: a switch for every Style page at once (off:
-- each shows the game's look) and which pages follow it or have a setting of
-- their own, a tab per band, under a preview of several pages' parts in turn.
-- Its Themes tab: the theme and the settings the pages share (bar texture,
-- font, outline: StylePages.lua's ns.StyleLook).

local _, ns = ...
local CreateFrame = ns.TimedFile("Style/GeneralStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

-- Every page's look again (General's settings changing).
local REFRESH_NAMES = { "personal", "tooltip", "bubble", "quest talk", "quest item", "roll", "plate cast", "unit",
	"raid", "target arrows", "plate name", "action bar", "minimap", "quest tracker", "recolor", "plate health", "combat text" }
local function RefreshAll()
	-- (Each page's time, in the log when the whole takes long: a theme pick's hitch.)
	local times, total = {}, debugprofilestop()
	for i, refresh in ipairs({ ns.RefreshPersonalStyle or false, ns.RefreshTooltipStyle or false,
		ns.RefreshBubbleStyle or false, ns.RefreshQuestTalkStyle or false, ns.RefreshQuestItemStyle or false,
		ns.RefreshRollStyle or false, ns.RefreshPlateCastStyle or false, ns.RefreshUnitStyle or false,
		ns.RefreshRaidStyle or false, ns.RefreshTargetArrows or false, ns.RefreshPlateNameStyle or false,
		ns.RefreshActionBarStyle or false, ns.RefreshMinimapStyle or false, ns.RefreshQuestTrackerStyle or false,
		ns.RefreshInterfaceRecolor or false, ns.RefreshPlateHealthStyle or false,
		ns.RefreshCombatTextStyle or false }) do
		if refresh then
			local started = debugprofilestop()
			-- (Kept going past a page's error, but said: a page that fails here just
			-- looks unstyled, with nothing else to show why.)
			local ok, err = pcall(refresh)
			if not ok then ns.Log("style", "refresh failed: " .. tostring(err)) end
			times[#times + 1] = { REFRESH_NAMES[i], debugprofilestop() - started }
		end
	end
	total = debugprofilestop() - total
	if total > 20 then
		table.sort(times, function(a, b) return a[2] > b[2] end)
		local slow = {}
		for i = 1, math.min(5, #times) do slow[i] = ("%s %.0f"):format(times[i][1], times[i][2]) end
		ns.Log("style", ("refresh all: %.0f ms; slowest %s"):format(total, table.concat(slow, ", ")))
	end
end
ns.RefreshAllStyles = RefreshAll

-- A nameplate, for the preview: an enemy's name in General's font and
-- outline, its health bar in General's texture and border (the game's
-- nameplate fill and its dark ground with General at the game's), and a
-- cast bar under it as the Cast bars page dresses it.
local PLATE_FILL, PLATE_GROUND = "UI-HUD-CoolDownManager-Bar", "UI-HUD-CoolDownManager-Bar-BG"
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]

local function HasAtlas(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

function ns.MakeGeneralPlatePreview(parent, width)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 200)
	if holder.SetClipsChildren then holder:SetClipsChildren(true) end
	local caption = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetPoint("TOPLEFT", 6, -5)
	caption:SetText(L["Preview"])
	caption.searchSkip = true
	local plate = CreateFrame("Frame", nil, holder)
	plate:SetSize(140, 40)
	plate:SetScale(1.6)
	plate:SetPoint("CENTER", holder, "CENTER", 0, 10)
	local health = CreateFrame("StatusBar", nil, plate)
	health:SetSize(140, 10)
	health:SetPoint("TOP", plate, "TOP", 0, -14)
	health:SetMinMaxValues(0, 1)
	health:SetValue(0.7)
	local ground = health:CreateTexture(nil, "BACKGROUND")
	ground:SetPoint("TOPLEFT", -2, 2)
	ground:SetPoint("BOTTOMRIGHT", 2, -2)
	local back = health:CreateTexture(nil, "BACKGROUND", nil, -1)
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.6)
	local border = ns.MakeStyleEdges(health)
	local name = plate:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	name:SetPoint("BOTTOM", health, "TOP", 0, 3)
	name:SetText(L["Gnoll Brute"])
	name.searchSkip = true
	local own = { name:GetFont() }
	local cast = ns.MakePlateCastSample and ns.MakePlateCastSample(plate)
	-- (As wide as the plate's bar: the game's cast bar spans the plate.)
	if cast then
		cast:SetPoint("TOP", health, "BOTTOM", 0, -3)
		cast:SetWidth(health:GetWidth())
	end
	-- (The game's own plate where it can be built (PlateCopy.lua), dressed as
	-- your plates are: the plate theme (General's while it follows it), the
	-- Default row's look, the plates' cast bar. Else the drawn one above.)
	local game = ns.MakeGamePlate and ns.MakeGamePlate(holder)
	if game then
		game:SetScale(1.3)
		game:SetPoint("CENTER", holder, "CENTER", 0, 0)
	end
	function holder:Refresh()
		ns.StyleScene(self, 0.55, 0.85)
		-- (Built the first time it's drawn with the game's options complete.)
		local live = game and ns.GamePlateReady(game)
		plate:SetShown(not live)
		if game then game:SetShown(live and true or false) end
		if live then
			local look = ns.PlateRowLookFor and ns.PlateRowLookFor("others") or nil
			if ns.PlateNameLook then ns.PlateNameLook(game.UnitFrame.name, look) end
			ns.SetGamePlateUnit(game, "hostile", L["Gnoll Brute"])
			ns.SetGamePlateLevel(game, not (look and look.level == false))
			ns.SetGamePlateStates(game, { target = true, casting = true })
			if ns.StylePlateBar then ns.StylePlateBar(game, look) end
			return
		end
		local db = ns.db
		local on = db and db.styleGeneral
		local general = on and db or ns.DEFAULTS
		-- (Its fill: General's texture, or the game's nameplate fill.)
		if not ns.SetBarTexture(health, on and general.styleTexture or "game", true) then
			local game = HasAtlas(PLATE_FILL) and PLATE_FILL or "Interface\\TargetingFrame\\UI-StatusBar"
			health:SetStatusBarTexture(game)
			health:GetStatusBarTexture():SetDesaturated(false)
		end
		health:SetStatusBarColor(0.85, 0.12, 0.1)
		-- (A full-color fill in its own colors, red on a strip under it, as real plates.)
		local hr, hg, hb = ns.ThemeReactionColor("hostile")
		ns.DressPlateFullColor(health, on and ns.StyleTextureFull(general.styleTexture), hr or 0.85, hg or 0.12, hb or 0.1)
		ns.DressThemeVeil(health, "plate")
		-- (Its border: General's, or the game's ground with its outline.)
		local kind, size, r, g, b = ns.StyleBorder(general, "styleBorder")
		local game = kind == "game"
		-- (The game's: its art copied off a real plate, PlateRowLook.lua; with
		-- none on the screen yet, its dark ground.)
		local trim = game and ns.GamePlateTrim and ns.GamePlateTrim(health)
		for _, piece in ipairs(health.cineGameTrim or {}) do piece:SetShown(game) end
		ground:SetShown(game and not trim)
		if game and not trim then
			if HasAtlas(PLATE_GROUND) then ground:SetAtlas(PLATE_GROUND) else ground:SetColorTexture(0, 0, 0, 0.7) end
		end
		back:SetShown(not game)
		border:SetShown(kind == "line")
		if kind == "line" then ns.DressStyleEdges(border, size, r, g, b, 1, true) end
		-- (Its name: General's font and outline.)
		local file, height, flags = own[1], own[2], own[3]
		if file and height then
			local font, outline = general.styleFont, tonumber(general.styleOutline) or -1
			if ROMAN then
				file = ns.StyleFontFile(font) or file
			end
			if outline >= 0 and ns.OutlinedFlags then flags = ns.OutlinedFlags(flags, outline) end
			ns.SetTextFont(name, file, height, flags)
			name:SetText(L["Gnoll Brute"])
		end
		name:SetTextColor(1, 0.25, 0.2)
		if cast then cast:Refresh() end
	end
	holder:SetScript("OnShow", holder.Refresh)
	return holder
end

-- The preview: one big screen showing the pages' own previews in turn, in
-- this order, a new one every few seconds fading in over the last; arrows
-- step back and forth (and start the wait again). Each is held to one size
-- (what's past it clipped). (The Visions hub's Style page shows its own
-- list: ns.MakeStyleJumbotron.)
local CELLS = {
	{ "Unit frames", "MakeUnitStylePreview" },
	{ "Raid frames", "MakeRaidStylePreview" },
	{ "Nameplate", "MakeGeneralPlatePreview" },
	{ "Personal Resource Display", "MakePersonalPreview" },
	{ "Tooltips", "MakeTooltipPreview" },
	{ "Chat bubbles", "MakeBubblePreview" },
	-- (The Visions' own are on the Visions hub's Style page. sized: a cell
	-- given the screen's height, as Card Vision's there.)
}
local ROTATE_SECONDS, FADE_SECONDS = 6, 0.6
local NAME_H = 24 -- (the page's name over the screen; the screen as high as every Style preview's)

-- (fixed: the preview held to that width, its screen the screen's shape at
-- it, in place of the page's whole width: ns.StyleScreenHeight.)
local function MakePreview(parent, width, list, fixed)
	local holder = CreateFrame("Frame", nil, parent)
	holder.fixedWidth = fixed
	if fixed then width = fixed end
	holder:SetSize(width, NAME_H + ns.StyleScreenHeight(holder))
	local name = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	name:SetPoint("TOPLEFT", 0, -5)
	name.searchSkip = true
	local count = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	count:SetPoint("LEFT", name, "RIGHT", 6, 0)
	count.searchSkip = true
	local cells = {}
	for _, info in ipairs(list or CELLS) do
		-- (info.make: a maker of its own, in place of one named on ns: Card
		-- Vision's, a card type each.)
		local make = info.make or ns[info[2]]
		if make then
			local cell = make(holder, width, info.sized and ns.StyleScreenHeight(holder) or nil)
			cell:SetScript("OnShow", nil) -- (drawn by holder:Refresh)
			cell:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -NAME_H)
			cell:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, -NAME_H) -- (as wide as the page makes it)
			if cell.SetClipsChildren then cell:SetClipsChildren(true) end
			-- (Held to the screen's size after each drawing, its own too: Roll
			-- Vision's sizes itself to its cards as they tick.)
			local own = cell.Refresh
			function cell:Refresh(...)
				if own then own(self, ...) end
				local height = ns.StyleScreenHeight(holder)
				if math.abs(self:GetHeight() - height) > 0.5 then
					self:SetHeight(height)
				end
				ns.RecutStyleScene(self) -- (its shape: the screen's width may have changed too)
				-- (Its samples grown to fill it when small: StylePages.lua.)
				if ns.ApplyPreviewFit then ns.ApplyPreviewFit(self) end
			end
			cell:Hide()
			cells[#cells + 1] = { frame = cell, name = L[info[1]], key = info.key }
		end
	end
	local current, waited, fading = 1, 0, nil -- (fading: the one going, under the one coming in)
	local function ShowOnly(index)
		for i, other in ipairs(cells) do
			other.frame:SetShown(i == index or (fading and i == fading.index))
		end
	end
	function holder:Refresh()
		local cell = cells[current]
		if not cell then return end
		ShowOnly(current)
		name:SetText(cell.name)
		count:SetText(("%d / %d"):format(current, #cells))
		cell.frame:Refresh()
	end
	local function EndFade()
		if not fading then return end
		cells[fading.index].frame:Hide()
		fading = nil
		local cell = cells[current]
		if cell then cell.frame:SetAlpha(1) end
	end
	-- (now: straight to it, the one showing gone at once (its card cut, not
	-- fading under the new one): the arrows and Jump, 2026-11-18.)
	local function Step(by, now)
		if #cells < 2 then return end
		EndFade()
		local was = current
		current = (current - 1 + by) % #cells + 1
		waited = 0
		-- (holder.onStep(key): told as it turns, by itself or an arrow: Card
		-- Vision's type tiles follow it.)
		if holder.onStep then holder.onStep(cells[current].key) end
		if now then
			cells[was].frame:Hide()
			cells[current].frame:SetAlpha(1)
			holder:Refresh()
			return
		end
		-- (The new one over the old, from clear.)
		local base = holder:GetFrameLevel()
		cells[was].frame:SetFrameLevel(base + 1)
		cells[current].frame:SetFrameLevel(base + 10)
		cells[current].frame:SetAlpha(0)
		fading = { index = was, time = 0 }
		holder:Refresh()
	end
	-- Straight to the cell with that key (info.key), fading in as a step
	-- does; the wait starts again.
	function holder:Jump(key)
		for i, cell in ipairs(cells) do
			if cell.key == key then
				if i ~= current then Step(i - current, true) end
				waited = 0
				return
			end
		end
	end
	-- (The arrows, in the screen's top right as the other previews' buttons,
	-- over the pages fading in.)
	for _, side in ipairs({ { 30, "Prev", -1 }, { 6, "Next", 1 } }) do
		local arrow = CreateFrame("Button", nil, holder)
		arrow.zoomSkip = true -- (not drawn bigger with the screens: StylePages.lua's zoom)
		arrow:SetSize(24, 24)
		arrow:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -side[1], -NAME_H - 4)
		arrow:SetFrameLevel(holder:GetFrameLevel() + 30)
		local art = "Interface\\Buttons\\UI-SpellbookIcon-" .. side[2] .. "Page-"
		arrow:SetNormalTexture(art .. "Up")
		arrow:SetPushedTexture(art .. "Down")
		arrow:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		arrow:SetScript("OnClick", function() Step(side[3], true) end)
		if side[3] < 0 then holder.prevArrow = arrow end
	end
	-- (A lock left of them: the screen stays on the one showing, the arrows still step.
	-- Not saved: a reload or login starts it turning again.)
	local locked = false
	local lock = CreateFrame("Button", nil, holder)
	lock.zoomSkip = true
	lock:SetSize(22, 22)
	lock:SetPoint("RIGHT", holder.prevArrow, "LEFT", -2, 0)
	lock:SetFrameLevel(holder:GetFrameLevel() + 30)
	lock.icon = lock:CreateTexture(nil, "ARTWORK")
	lock.icon:SetPoint("CENTER")
	lock.icon:SetSize(16, 16)
	lock.icon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
	lock:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	local function ShowLock()
		lock.icon:SetDesaturated(not locked)
		lock.icon:SetAlpha(locked and 1 or 0.45)
	end
	local function LockTip()
		GameTooltip:SetOwner(lock, "ANCHOR_TOP")
		GameTooltip:SetText(locked and L["Locked"] or L["Lock"], 1, 1, 1)
		GameTooltip:AddLine(locked and L["The preview stays on this screen. Click to let it turn again."]
			or L["Keeps the preview on this screen."], nil, nil, nil, true)
		GameTooltip:Show()
	end
	lock:SetScript("OnClick", function()
		locked = not locked
		waited = 0
		ShowLock()
		LockTip()
	end)
	lock:SetScript("OnEnter", LockTip)
	lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ShowLock()
	holder.lockButton = lock
	-- (Locked from code: Card Vision's Events tab holds it on the type picked.)
	function holder:SetLocked(on)
		locked = on and true or false
		waited = 0
		ShowLock()
	end
	holder:SetScript("OnShow", function(self) EndFade(); waited = 0; self:Refresh() end)
	ns.SetOnUpdate(holder, function(_, elapsed)
		if fading then
			fading.time = fading.time + elapsed
			local cell = cells[current]
			if fading.time >= FADE_SECONDS then
				EndFade()
			elseif cell then
				cell.frame:SetAlpha(fading.time / FADE_SECONDS)
			end
		end
		waited = waited + elapsed
		if waited >= ROTATE_SECONDS and not locked then Step(1) end
	end)
	return holder
end

-- A page's rotating preview of the given cells ({ name, maker, sized = },
-- or make = function(parent, width, height) and key = for holder:Jump),
-- with Pop out left of its arrows, on the page's stack. fixed: held to that
-- width (MakePreview's).
function ns.MakeStyleJumbotron(kit, content, stack, width, list, fixed)
	local preview = MakePreview(content, width, list, fixed)
	preview.headHeight = NAME_H -- (its name over the screen: StylePages.lua)
	stack:Add(preview, "label")
	local pop = ns.StylePopout(preview, kit.Tooltip) -- (StylePages.lua)
	-- (left of the arrows and the lock, not over them)
	pop:ClearAllPoints()
	pop:SetPoint("RIGHT", preview.lockButton, "LEFT", -6, 0)
	kit.AddControl(preview)
	return preview
end

-- "<" over a page opened from the Style page (StylePage.lua): Interface Recolor and Overrides (its Fonts, bars,
-- shapes), Your themes there too, and All Visions (a row of its list). title: the page's, put under it.
function ns.StyleTabs(content, title, page)
	local back = CreateFrame("Button", nil, content)
	back.searchSkip = true
	back:SetPoint("TOPLEFT", 8, -8)
	local arrow = back:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	arrow:SetPoint("LEFT", 4, 0)
	arrow:SetText("<")
	local words = back:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	words:SetPoint("LEFT", 20, 0)
	words:SetText(page == "Visions Style" and L["Style"] or L["Fonts, bars, shapes"])
	back:SetSize(24 + words:GetStringWidth(), 24)
	back:SetScript("OnEnter", function() words:SetTextColor(1, 0.82, 0) end)
	back:SetScript("OnLeave", function() words:SetTextColor(1, 1, 1) end)
	back:SetScript("OnClick", function() ns.OpenOptions(page == "Visions Style" and "Style General" or "Style Quick") end)
	content.styleBack = back -- (the checks')
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 8, -10)
end

-- Your themes: the theme picker, for making, sharing and changing your own (the themes themselves are on the
-- Style page's strip too). Over it, a rotating preview; Interface Recolor and Overrides show it as well.
function ns.CreateStyleThemesPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Your themes"])
	ns.StyleTabs(content, title, "Style Themes")
	local intro = kit.PageIntro(content, title,
		L["A whole look for the addon, and your changes to it."])

	local function Changed()
		RefreshAll()
		ns.ApplyMenuSkin()
		if ns.themesStylePreview then ns.themesStylePreview:Refresh() end
	end

	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small. Its hub tiles make it first.)
	local function MakeBody()
	local stack = kit.Stack(intro, "label")
	local preview = ns.MakeStyleJumbotron(kit, content, stack, 480)
	ns.themesStylePreview, ns.generalStylePreview = preview, preview -- (the second name: ns.SharePreview's)
	-- (The whole look in one pick: StyleThemes.lua.)
	stack:Header(content, L["Theme"])
	stack:Help(content, L["A whole look for the addon that you can still change after you pick it."])
	stack:Add(ns.MakeThemePicker(kit, content, 600, function() Changed() end), "label")

	-- (Reset page: the theme's palette and art as the profile has them; every
	-- other page's own settings stay theirs.)
	kit.OnReset(content, function()
		ns.GetDB().styleTheme = ns.ResetBase().styleTheme
		Changed()
	end)

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
	end, content))
	end
	ns.MakeStyleGeneralPage = ns.LazyPageBody(canvas, "Style Themes", MakeBody) -- (made first by who shares its preview)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Style Themes", L["Your themes"])
end
end) -- (ns.Module "style")
