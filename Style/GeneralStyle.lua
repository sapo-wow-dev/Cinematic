-- The Style hub's General tab: a switch for every Style page at once (off:
-- each shows the game's look) and which pages follow it or have a setting of
-- their own, a tab per band, under a preview of several pages' parts in turn.
-- Its Themes tab: the theme and the settings the pages share (bar texture,
-- font, outline: StylePages.lua's ns.StyleLook).

local _, ns = ...
local CreateFrame = ns.TimedFile("Style/GeneralStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

-- The list on the Pages tab, in the hubs' order: name, the page to open
-- (ns.OpenOptions), its shared settings. fixed: what it says instead, for a
-- page with no shared settings of its own. group: a heading over it. visions:
-- it follows the Visions hub's Style page first. part: the part of a theme
-- it's in (StyleThemes.lua's THEME_PARTS), for its Theme switch.
local PAGES = {
	{ "Unit Frames", part = "Frames", "Unit Style", { "ufTexture", "ufFont", "ufOutline", "ufShadow", "ufBorder" }, group = "Interface" },
	{ "Raid Frames", part = "Frames", "Raid Style", { "rfTexture", "rfFont", "rfOutline", "rfShadow", "rfBorder" } },
	{ "Action Bars", part = "Bars", "Action Style", {}, fixed = "Its own settings" },
	{ "Interface Recolor", "Interface Recolor", {}, fixed = "Follows General" },
	{ "Minimap", "Minimap Style", {}, fixed = "Follows General" }, -- (MinimapStyle.lua, 2026-11-23)
	{ "Personal Resource Display", part = "Frames", "Personal Style", { "prdTexture", "prdBorder" } },
	{ "Tooltips", part = "Panels", "Tooltip Style", { "tooltipBarTexture", "tooltipFont", "tooltipOutline", "tooltipShadow", "tooltipEdge" } },
	-- (These two go by their plate and name themes: PlateThemes.lua, NameThemes.lua.
	-- Names kept since Name Style left Style (2026-12-06): its Theme tick, whether
	-- a theme picked changes the name theme, is Style's.)
	{ "Nameplates", part = "Plates", "Nameplate Style", {}, fixed = "Its plate theme" },
	{ "Names", part = "Names", "Name Style", {}, fixed = "Its name theme" },
	{ "Cast Bars", part = "Casts", "Cast Bar Style", { "plateCastFill", "plateCastFont", "plateCastOutline", "plateCastShadow", "plateCastBorder" } },
	{ "Chat Bubbles", part = "Panels", "Bubble Style", { "bubblesFont", "bubblesOutline", "bubblesEdge" } },
	{ "Visions Style", part = "Visions", "Visions Style", { "visionStyleTexture", "visionStyleFont", "visionStyleOutline", "visionStyleShadow",
		"visionStyleBorder" }, group = "Visions" },
	{ "Damage Vision", part = "Visions", "Damage Vision Look", { "damageVisionTexture", "damageVisionFont", "damageVisionOutline",
		"damageVisionShadow" }, visions = true },
	{ "Range Vision", part = "Visions", "Range Hint Style", { "rangeHintFont" } },
	{ "Dialogue", part = "Visions", "Quest Talk Style", { "questTalkFont", "questTalkOutline", "questTalkShadow" }, visions = true },
	{ "Quest Item Button", part = "Visions", "Quest Item Style", { "questItemFont", "questItemOutline", "questItemShadow", "questItemFrame" },
		visions = true },
	{ "Roll Vision", part = "Visions", "Roll Style", { "rollBarTexture", "rollFont", "rollOutline", "rollShadow" }, visions = true },
	{ "Card Vision", part = "Visions", "Card Styles", { "cardFont", "cardOutline", "cardShadow" }, visions = true },
	{ "Emote Vision", part = "Visions", "Emote Vision Style", { "emoteFont", "emoteOutline", "emoteShadow", "emoteBorder" }, visions = true },
}
local KIND_NAMES = { texture = "Texture", font = "Font", outline = "Outline", shadow = "Shadow", border = "Border" }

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

-- The pages list: each page, whether it follows General, and a button to
-- put it back on General. Gives what's the page's own, and whether any of it
-- is as the theme set it (that isn't yours: the themes' raid names, say).
local function PageStatus(keys)
	local db = ns.GetDB()
	local own, themed = {}, false
	for _, key in ipairs(keys) do
		if db and not ns.IsGeneralStyle(db[key]) then
			local theme = ns.ThemeSetting(key)
			if theme ~= nil and db[key] == theme then
				themed = true
			else
				local entry = ns.SHARED_STYLE[key]
				own[#own + 1] = L[KIND_NAMES[entry and entry.kind] or "Texture"]
			end
		end
	end
	return own, themed
end


-- General's folder tabs (2026-11-18): General (Enable Style, the preview and
-- the theme you're using), Pages (every Style page as a card, two a row, its
-- Theme tick: 2026-12-06, the user: "style in the new menu layout is not
-- great. its like a mile long", then "maybe two columns on a different
-- page?", "Tab next to General") and Themes. Themes has a row of its own
-- under them: Themes (the picker), Quick Settings, Interface Recolor and
-- Overrides. page: the page these are on (its English name). title: the
-- page's, put under them. Gives Show(i): another tab picked, of the Themes
-- row on a Themes page, of the top row on General's (General and Pages, one
-- page).
local TOP_TABS = {
	{ "General", "Style General", "The switch for every Style page, the preview and the theme you're using." },
	{ "Pages", "Style Pages", "Every Style page: whether a theme picked changes it, and whether it's on." },
	{ "Themes", "Style Themes", "The theme, your changes to it, the game's interface in its color, and overrides." },
	-- (The look every Vision shares (VisionsStyle.lua), 2026-12-11: Visions General's Style
	-- tab that morning, the user: "i dont think i like it here". Only with Visions loaded.)
	{ "All Visions", "Visions Style", "The look every Vision shares.", visions = true },
}
local THEMES_AT = 3 -- (TOP_TABS' Themes)
local THEME_TABS = {
	{ "Themes", "Style Themes", "A whole look for the addon in one pick." },
	{ "Quick Settings", "Style Quick", "Make a theme your own: fonts, bars, shapes, outline and border." },
	{ "Interface Recolor", "Interface Recolor", "The game's quest tracker, windows and the rest in your theme's color." },
	{ "Overrides", "Style Overrides", "Hide or show parts of unit frames, nameplates and action bars, no matter what their rows say." },
}
local function StyleTabs(content, title, page)
	local top, sub = 1, nil
	for i, each in ipairs(TOP_TABS) do
		if each[2] == page then top = i end
	end
	for i, each in ipairs(THEME_TABS) do
		if each[2] == page then sub = i end
	end
	if sub then top = THEMES_AT end
	-- (Themes opens its page even from one of its own tabs: [4].)
	local list = {}
	for i, each in ipairs(TOP_TABS) do
		if not each.visions or ns.ModuleLoaded("visions") then
			list[#list + 1] = { L[each[1]], each[2], L[each[3]], i == THEMES_AT or nil }
		end
	end
	local panel, TopShow = ns.PageTabs(content, list, top)
	local below = panel
	local Show = TopShow or function() end
	if sub then
		-- (The Themes row, under the line of the first: each its own hub page as
		-- the tabs over it, a right-click flipping its switch.)
		local tabs = {}
		for i, each in ipairs(THEME_TABS) do
			tabs[i] = { L[each[1]], L[each[3]], quietOff = true,
				off = function() return ns.PageSwitchOff and ns.PageSwitchOff(each[2]) or false end }
		end
		local current = sub
		local subPanel, frames, ShowTab, base = ns.FolderTabs(content, tabs, function(i)
			if i ~= current then ns.ShowHubPage(THEME_TABS[i][2]) end
		end, nil, nil, function(i) ns.FlipPageSwitch(THEME_TABS[i][2]) end)
		frames.shotSkip = true
		for i, tab in ipairs(frames) do
			tab.switchPage = THEME_TABS[i][2]
			tab:HookScript("OnEnter", function(self) ns.PageSwitchTip(self, THEME_TABS[i][2]) end)
		end
		base:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, -(ns.FOLDER_TAB_HEIGHT + 12))
		subPanel:SetPoint("TOPLEFT", base)
		subPanel:SetPoint("RIGHT", content, "RIGHT", -8, 0)
		subPanel:SetHeight(1)
		Show = function(i)
			if not frames[i] then return end
			current = i
			ShowTab(i)
		end
		Show(sub)
		-- (Both rows kept over the page's off card, the card under the second;
		-- the title, dropped, under it too: ns.DropPageHeader.)
		local tabSet = content.pageTabs
		local all = {}
		for _, tab in ipairs(tabSet.frames) do all[#all + 1] = tab end
		all[#all + 1] = tabSet.panel
		for _, tab in ipairs(frames) do all[#all + 1] = tab end
		content.pageTabs = { panel = subPanel, frames = all, height = 2 * ns.FOLDER_TAB_HEIGHT + 34 }
		below = subPanel
	end
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 8, -14)
	return Show
end

ns.StyleTabs = StyleTabs -- (StyleOverrides.lua, InterfaceRecolor.lua)

-- Every look in one place (2026-12-11, the user: "a style per page design but a
-- master page that shows all the styles"; mock https://claude.ai/artifact/18ERo9ng4AqobT6ebqe3gz):
-- each look a Style tab on its own page now (ns.STYLE_PAGES), here a card each,
-- under where it lives, opening that tab. { group, { look, its page } ... } each,
-- in the hubs' order. Its note: where it lives (Interface > Nameplates).
local GALLERY = {
	{ "Interface", {
		-- ([3]: its card's name, where its tab's (Cast Bars) is another's too)
		{ "Unit Style", "HUD:units" }, { "Unit Cast Style", "HUD:units", "Unit Frame Cast Bars" },
		{ "Player Cast Style", "HUD:units" },
		{ "Personal Style", "HUD:prd" }, { "Raid Style", "HUD:party" }, { "Action Style", "HUD:bars" },
		{ "Cooldown Manager Style", "HUD:cdm" }, { "Combat Text Style" }, { "Self Text Style", "Combat Text Style" },
		{ "Nameplate Style", "Nameplates" }, { "Cast Bar Style", "Nameplates", "Nameplate Cast Bars" },
		{ "Name Style", "Nameplate Names" },
		{ "Bubble Style", "HUD:chat" }, { "Tooltip Style", "Mouseover groups" }, { "Minimap Style", "HUD:minimap" },
	} },
	{ "Visions", {
		{ "Visions Style", "Style General" }, { "Damage Vision Look", "Damage Vision" }, { "Vitals Style", "Vitals Vision" },
		{ "Range Hint Style", "Range Vision" }, { "Quest Talk Style", "Quest Vision" }, { "Quest Item Style", "Quest Vision" },
		{ "Roll Style", "Roll Vision" }, { "Emote Vision Style", "Emote Vision" }, { "Card Styles", "Card Vision" },
	} },
	{ "Atmosphere", {
		{ "Letterbox Style", "Letterbox" }, { "Weather Style", "Weather" }, -- (the Tint's look is the Color tint page, no Style page, 2026-12-18)
	} },
}
-- The gallery's cards (ns.MakeCardList, opts its), made once as the Pages tab is
-- first made: only the looks this session has (ns.PageMade), their dots by their
-- switches. Gives the holder, its Refresh painting the dots (as the page shows,
-- never per frame), or nil with none.
local function MakeGallery(parent, width, opts)
	local groups, dots = {}, {}
	for _, group in ipairs(GALLERY) do
		local entries = {}
		for _, each in ipairs(group[2]) do
			local look, home = each[1], each[2]
			if ns.PageMade(look) then
				-- (All Visions lives in this hub: "Style > General", not its group's name.)
				local where = home and ((ns.PageHub(home) == "Style" and L["Style"] or L[group[1]]) .. " > "
					.. ns.PageTileLabel(home)) or L[group[1]]
				entries[#entries + 1] = { label = each[3] and L[each[3]] or ns.PageTileLabel(look),
					texture = ns.PagePath(look).icon, open = look, note = where, tabs = {},
					state = not ns.PageSwitchOff(look) }
			end
		end
		if #entries > 0 then groups[#groups + 1] = { L[group[1]], entries } end
	end
	if #groups == 0 then return end
	opts.dots = dots
	local holder
	opts.onFlip = function() holder.Refresh() end
	holder = ns.MakeCardList(parent, groups, width, opts)
	-- (Kept as the Style hub's cards were, for the checks: Tools/offline/hubcards.lua, styletabs.lua.)
	holder.dots, holder.hub, holder.key = dots, "Style", "Style"
	ns.hubCardsMade = ns.hubCardsMade or {}
	ns.hubCardsMade.Style = holder
	function holder.Refresh()
		for page, dot in pairs(dots) do dot:SetTexture(ns.HUB_DOTS[not ns.PageSwitchOff(page)]) end
		holder.PaintHeads()
	end
	return holder
end

-- The General tab: Enable Style, and the pages list: which pages follow the
-- theme, a tab for each of the hub's bands (Interface, Visions).
function ns.CreateGeneralStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["General"])
	local ShowTop = StyleTabs(content, title, "Style General")
	local intro = kit.PageIntro(content, title,
		L["One switch for every Style page, and which pages follow the theme."])
	local pageRows = {}
	local function Changed()
		RefreshAll()
		ns.ApplyMenuSkin() -- (Style off or on: the theme's menu colors go or come back)
		if ns.generalStylePreview then ns.generalStylePreview:Refresh() end
		if ns.themesStylePreview then ns.themesStylePreview:Refresh() end
		for _, row in ipairs(pageRows) do row:Refresh() end
	end

	local switch = kit.PageSwitch(content, "styleGeneral", L["Enable Style"],
		L["Turns all Style pages on or off."], intro, Changed)
	-- Load Style (2026-11-22, Modules.lua): its top line's Load button
	-- (Options.lua ns.LoadPartButton), as every part's General page.
	ns.LoadPartButton(content, "style")

	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small. Interface Recolor and Overrides
	-- show its preview: their builds make it first, ns.MakeStyleGeneralPage.)
	local PickPart -- (made with the body)
	local function MakeBody()
	-- (Only the pages this client has: one it lacks, like Roll Vision with no
	-- loot history, never set its defaults.)
	local pages, byPage = {}, {}
	for _, page in ipairs(PAGES) do
		-- (Nor one left out this session, ns.PageGone: Bubble Style under DaylightUI's bubbles.)
		if (not page[3][1] or ns.DEFAULTS[page[3][1]] ~= nil) and not (ns.PageGone and ns.PageGone(page[2])) then
			pages[#pages + 1] = page
			byPage[page[2]] = page
		end
	end
	-- General: the preview, the theme picked now under it (StyleThemes.lua: a
	-- click opens the Themes tab).
	local stack = kit.Stack(switch, "check")
	local preview = ns.MakeStyleJumbotron(kit, content, stack, 480)
	ns.generalStylePreview = preview -- (ns.SharePreview; the Themes tab's settings draw it again)
	local strip = ns.MakeCurrentThemeStrip(kit, content, 480)
	stack:Add(strip, "label")
	-- Two parts, picked by the top row (General, Pages), its tabs not drawn
	-- here: General's on the page (the preview, the strip), Pages' on its
	-- frame. The preview hidden on Pages, unless popped out (its window kept).
	local hosts, Pick, PartsShown = ns.PageTabsBelow(content, switch, {
		{ L["General"], L["The preview and the theme you're using."] },
		{ L["Pages"], L["Every Style page: whether a theme picked changes it, and whether it's on."] },
	}, "Style General/part", nil, nil, nil, function(i)
		local general = i == 1
		if not ns.StylePreviewIsPopped(preview) then preview:SetShown(general) end
		if preview.stackSpot then preview.stackSpot:SetShown(general) end
		strip:SetShown(general)
		ShowTop(i)
	end, true)
	PickPart = Pick

	-- Pages: the hub's pages as cards, two a row, under each band's heading and
	-- its groups' (Interface: Combat, Nameplates, Info; Visions; Atmosphere),
	-- with what the old list under the preview had (2026-11-18 till
	-- 2026-12-06): its part's Theme tick at the card's left, a turn-back
	-- arrow left of its dot while it has settings of its own, what it follows
	-- in its hover tip. Cast Bars, Names and Quest Item Button: no icon of the
	-- hub (tabs of Nameplate Style and Dialogue; Name Style in the Interface
	-- hub), cards here for their ticks and arrows.
	local TICK_W, BACK_W = 22, 22
	local function Status(page)
		local own, themed = PageStatus(page[3])
		if #own > 0 then return L["Its own:"] .. " " .. table.concat(own, ", ") end
		local follows = page.visions and L["Follows Visions Style"] or L["Follows General"]
		return page.fixed and L[page.fixed] or themed and L["From the theme"] or follows
	end
	local cards = MakeGallery(hosts[2], 524, {
		columns = 2, leadWidth = TICK_W, rightRoom = BACK_W,
		-- (Worked out as a card's hovered, not kept: PageStatus reads a few keys.)
		tip = function(entry)
			local page = byPage[entry.open]
			return page and Status(page)
		end,
	})
	if cards then
		cards:SetPoint("TOPLEFT", hosts[2], "TOPLEFT", 0, 0)
		hosts[2]:SetSize(cards.layoutWidth, cards.layoutHeight)
	end
	for _, card in ipairs(cards and cards.cards or {}) do
		local page = byPage[card.entry.open]
		-- (Its part's Theme switch: the same for each page of a part.)
		if page and page.part then
			local reachKey = "styleThemeReach" .. page.part
			local reach = kit.Check(card, reachKey, "", L["When ticked, picking a theme changes this part."], function(value)
				ns.GetDB()[reachKey] = value
				Changed()
				kit.Refresh()
			end)
			reach:ClearAllPoints()
			reach:SetPoint("LEFT", card, "TOPLEFT", 2, -card.mid)
			reach.searchLabel = L[page[1]] .. " - " .. L["Theme"]
			card.themeTick = reach -- (the checks')
		end
		if page and #page[3] > 0 then
			local back = CreateFrame("Button", nil, card)
			back:SetSize(18, 18)
			back:SetPoint("RIGHT", card, "TOPRIGHT", -(card.right - BACK_W), -card.mid)
			back:SetNormalTexture("Interface\\Buttons\\UI-RotationLeft-Button-Up")
			back:SetPushedTexture("Interface\\Buttons\\UI-RotationLeft-Button-Down")
			back:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
			kit.Tooltip(back, L["Use General"] .. ": " .. L["This page's shared settings back on General, or as the theme set them."])
			back:SetScript("OnClick", function()
				local db = ns.GetDB()
				for _, key in ipairs(page[3]) do
					local theme = ns.ThemeSetting(key)
					if theme ~= nil then db[key] = theme else db[key] = ns.DEFAULTS[key] end
				end
				Changed()
				kit.Refresh()
			end)
			card.useGeneral = back -- (the checks')
			-- (Shown while the page has settings of its own: as the page shows
			-- and after a change, never per frame.)
			pageRows[#pageRows + 1] = { Refresh = function() back:SetShown(#(PageStatus(page[3])) > 0) end }
		end
	end
	ns.stylePagesCards = cards -- (Tools/offline/hubcards.lua, /cine debug stylepages)

	-- (Reset page: the pages listed back on General, as the profile has them.)
	kit.OnReset(content, function()
		local db, base = ns.GetDB(), ns.ResetBase()
		for _, page in ipairs(pages) do
			for _, key in ipairs(page[3]) do db[key] = base[key] end
		end
		Changed()
	end)

	canvas:SetScript("OnShow", kit.PageShown(function()
		for _, row in ipairs(pageRows) do row:Refresh() end
		kit.Refresh()
		if cards then cards.Refresh() end
		PartsShown()
	end, content))
	end
	local MakeGeneral = ns.LazyPageBody(canvas, "Style General", MakeBody)
	ns.MakeStyleGeneralPage = MakeGeneral
	-- Each part a hub tile, Pages hidden under General's (tabOf), opened by its
	-- name too (own: ns.OpenOptions("Style Pages")), picked by the top row.
	local function PickTab(i)
		if MakeGeneral("its tab picked") and PickPart then PickPart(i) end -- (false: its build stopped partway)
	end
	canvas.hubTabs = {
		{ name = "Style General", icon = "Interface\\Icons\\INV_Misc_Gear_08", label = "General",
			onSelect = function() PickTab(1) end },
		{ name = "Style Pages", icon = "Interface\\Icons\\INV_Misc_Gear_08", label = "Pages", own = true,
			tabOf = "Style General", onSelect = function() PickTab(2) end },
	}
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Style General", L["General"])
end

-- The Themes tab (2026-11-18: once General's): the theme picker and Quick
-- Settings, one page, each picked by the Themes row over the title (its
-- Interface Recolor and Overrides: pages of their own). Over both, General's
-- rotating preview, one of its own (user 2026-11-20): a theme picked shows in it.
function ns.CreateStyleThemesPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Themes"])
	local ShowStyleTab = StyleTabs(content, title, "Style Themes")
	local intro = kit.PageIntro(content, title,
		L["A whole look for the addon, and your changes to it."])

	-- (Both previews drawn again as each setting changes: this page's and General's.)
	local function Changed()
		RefreshAll()
		ns.ApplyMenuSkin()
		if ns.generalStylePreview then ns.generalStylePreview:Refresh() end
		if ns.themesStylePreview then ns.themesStylePreview:Refresh() end
	end

	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small. Its hub tiles make it first.)
	local ShowPart -- (made with the body)
	local function MakeBody()
	local stack = kit.Stack(intro, "label")
	-- (The rotating preview, General's screens, under the intro: over the theme
	-- picker and Quick Settings both.)
	local preview = ns.MakeStyleJumbotron(kit, content, stack, 480)
	ns.themesStylePreview = preview
	-- (Its place under the Themes row as far down as the page's sections are:
	-- under the title, which a page under tabs empties and pulls up to the tabs,
	-- its name sat right on their line, user 2026-11-20. Its spot, kept when popped out.)
	local spot = preview.stackSpot or preview
	local tabLine = content.pageTabs and content.pageTabs.panel
	if tabLine then
		spot:ClearAllPoints()
		spot:SetPoint("TOPLEFT", tabLine, "BOTTOMLEFT", 8, -14)
	end
	local rows = ns.StyleRows(kit, content, stack, Changed, "styleGeneral")

	-- Two parts (ns.PageTabsBelow, its tabs not drawn: the Themes row over the
	-- title picks them): Themes and Quick Settings, each at its top, under the preview.
	local hosts, PickPart, TabsShown, AdoptTab = ns.PageTabsBelow(content, spot, {
		{ L["Themes"], L["The theme."] },
		{ L["Quick Settings"], L["Make a theme your own."] },
	}, "Style General/page", nil, nil, 1, nil, true)

	-- (The whole look in one pick: StyleThemes.lua.)
	local themeHeader = stack:Header(content, L["Theme"])
	stack:Help(content, L["A whole look for the addon that you can still change after you pick it."])
	stack:Add(ns.MakeThemePicker(kit, content, 600, function() Changed() end), "label")

	-- (The theme onto the General part, at its top; what's made from here on
	-- onto Quick Settings, at the end.)
	AdoptTab()
	themeHeader:ClearAllPoints()
	themeHeader:SetPoint("TOPLEFT", hosts[1], "TOPLEFT", 0, 0)
	local made = {}
	for _, object in ipairs({ content:GetChildren() }) do made[object] = true end
	for _, object in ipairs({ content:GetRegions() }) do made[object] = true end

	-- (On top of whichever theme's picked: each shows as the theme's "with your changes".)
	local quickHeader = stack:Header(content, L["Quick settings"])
	stack:Help(content, L["Make the theme your own."])
	local titleFont = ns.ThemeTitleFontField()
	rows.Font(ns.ThemeQuickField("styleFont"), L["The text font for pages that follow General."], nil, nil, L["Text font:"])
	rows.Font(titleFont, L["The big title font on cards."],
		nil, nil, L["Title font:"])
	rows.Font(ns.ThemeSmallFontField(), L["The font for names on unit and raid frames."], nil, nil, L["Small names font:"])
	rows.Texture(L["Bar texture:"], ns.ThemeQuickField("styleTexture"), L["The bar texture for pages that follow General."], nil,
		{ 0.25, 0.75, 0.3 })
	rows.Dropdown(L["Panel shape:"], ns.ThemeQuickField("stylePanel"), function()
		return { { value = "square", text = L["Square"] }, { value = "round", text = L["Rounded"] },
			{ value = "chamfer", text = L["Chamfered"] }, { value = "blade", text = L["Blade"] },
			{ value = "notch", text = L["Notched"] }, { value = "sigil", text = L["Sigil"] },
			{ value = "veil", text = L["Veil"] },
			{ value = "plate", text = L["Plate"] }, { value = "leaf", text = L["Leaf"] },
			{ value = "facet", text = L["Faceted"] }, { value = "soft", text = L["Soft"] },
			{ value = "frame", text = L["Slightly rounded"] } }
	end, L["The outline of tooltips, chat bubbles, dialogue and roll panels."])
	rows.Dropdown(L["Bar shape:"], ns.ThemeQuickField("styleBarShape"), function()
		return { { value = "square", text = L["Square"] }, { value = "capsule", text = L["Capsule"] },
			{ value = "chisel", text = L["Chiseled"] }, { value = "soft", text = L["Soft"] },
			{ value = "bevel", text = L["Beveled"] } }
	end, L["The shape of unit frame and resource bar ends."])
	-- (The Action Bars page's Shape row, ActionBarStyle.lua.)
	rows.Dropdown(L["Button shape:"], ns.ThemeQuickField("abShape"), function()
		return { { value = "game", text = L["The game's"] }, { value = "square", text = L["Square"] },
			{ value = "round", text = L["Round"] } }
	end, L["The shape of the action buttons."])
	-- (The game's own nameplate Style, retail's Options > Nameplates: held while
	-- one's picked, yours back after, PlateHealthStyle.lua. Only where the client
	-- has it: the classic clients keep the CVar, 6 there, with no such option.)
	local styles = ns.GamePlateStyles()
	if styles then
		rows.Dropdown(L["Nameplate style:"], "stylePlate", function()
			local list = { { value = "game", text = L["The game's"], tip = L["Whatever the game's own Options have."] } }
			for _, choice in ipairs(ns.GamePlateStyleChoices(ns.db and ns.db.stylePlate) or {}) do list[#list + 1] = choice end
			return list
		end, L["The size and shape of the game's nameplates."])
	end

	rows.Look(L["Outline and border:"], L["Shared look"], {
		texture = false,
		font = false,
		outline = { "styleOutline", L["A black outline around the letters on pages that follow General."], names = { [0] = L["None"], L["Thin"], L["Thick"] },
			own = L["The game's"] },
		outlineColor = false, -- (most pages' text is the game's: its outline is always black)
		shadow = { "styleShadow" },
		-- (Each page's own: its colors and sizes mean its own parts.)
		barColor = false, ground = false, textSize = false, textColor = false,
		border = { "styleBorder", L["The border around bars, panels and buttons that follow General."],
			opts = { game = true } },
	})

	-- (Reset page: the theme's palette and art as the profile has them; every
	-- other page's own settings stay theirs.)
	kit.OnReset(content, function()
		ns.GetDB().styleTheme = ns.ResetBase().styleTheme
		Changed()
	end)

	-- (Quick settings onto their part, the heading at its top.)
	for _, set in ipairs({ { content:GetChildren() }, { content:GetRegions() } }) do
		for _, object in ipairs(set) do
			if not made[object] then object:SetParent(hosts[2]) end
		end
	end
	quickHeader:ClearAllPoints()
	quickHeader:SetPoint("TOPLEFT", hosts[2], "TOPLEFT", 0, 0)
	-- Each part a hub tile, both hidden under the Style hub's icon (tabOf),
	-- picked by the Themes row over the title.
	ShowPart = function(i)
		PickPart(i)
		ShowStyleTab(i)
	end

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		TabsShown()
	end, content))
	end
	local MakeThemes = ns.LazyPageBody(canvas, "Style Themes", MakeBody)
	local function Pick(i)
		if MakeThemes("its tab picked") and ShowPart then ShowPart(i) end -- (false: its build stopped partway)
	end
	canvas.hubTabs = {
		{ name = "Style Themes", icon = "Interface\\Icons\\INV_Misc_Gear_08", label = "Themes",
			onSelect = function() Pick(1) end },
		{ name = "Style Quick", icon = "Interface\\Icons\\INV_Misc_Gear_08", label = "Quick Settings", own = true,
			tabOf = "Style General", onSelect = function() Pick(2) end },
	}
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Style Themes", L["Themes"])
end
end) -- (ns.Module "style")
